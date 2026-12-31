# 面向机器的 CLI

这一篇专门解释：如果把 `openspec` 当成本地 runtime API，它究竟提供了哪些接口。

核心观点只有一句话：

OpenSpec 里的 OPSX 工作流并不是“纯 prompt 魔法”，而是反复调用 `openspec` CLI 来读取结构化状态、编译上下文，再把这些结果转成后续行动。

## 机器为什么偏爱这些命令

面向机器的命令通常有四个特征：

- 可以稳定地从项目目录推导结果。
- 支持 `--json`，便于程序消费。
- 结果不是最终业务内容，而是工作流决策材料。
- 其输出会直接影响 AI 下一步怎么做。

## 错误与恢复契约

机器消费 JSON 时，最容易被忽略的是**失败形状**。OpenSpec 的失败 payload 通常带：

```ts
{
  severity: 'error',
  code: 'store_checkout_unbound',   // 稳定标识，按前缀分组
  message: '…',                     // 给人看的一句话
  target?: 'store.checkout',        // 出错的位置
  fix?: '…',                        // 可直接执行的修复指引
  recovery?: 'agent' | 'user'       // v2.4.0 新增
}
```

三条规则：

1. **`recovery` 缺失 ≠ 可以自行行动。** 它只表示"这个问题没有预设的责任方"，调用方按原有分支处理。目前只有 dedicated checkout 的三个错误设了它。
2. **`recovery: agent` 表示可以自己修**：照 `fix` 做、告知用户实际做了什么、重试失败的命令；修不动或需要没有的权限就停下报告。`recovery: user` 表示**必须停下**，把 `message` + `fix` 原样交给用户。
3. **非零退出码也要读 JSON。** "这里没有根"本身就是通过 `exit != 0` + `root: null` 表达的，不是 CLI 坏了。

`code` 的稳定前缀（便于调用方分流，不必逐个匹配）：

| 前缀 | 含义 |
|---|---|
| `store_*` | store 注册/身份/绑定/checkout 相关的状态问题 |
| `preset_*` | preset 链接、下载、文件契约、lifecycle 冲突 |
| `invalid_store_pointer` | `config.yaml` 的 `store:` 写坏了 |
| `no_openspec_root` / `no_root_with_registered_stores` | 找不到根；后者会列出本机已注册的 store |
| `unknown_store` / `no_registered_stores` | 指定的 store 不存在 |

> 错误消息会被加前缀来标明来源：项目声明导致的加 `Declared in <file>: `，机器级默认导致的加 `Global defaultStore '<id>': `。看到这两个前缀，就知道问题不在 `--store` 而在配置。

---

## 机器最依赖的命令

### `openspec list --json`

作用：

- 发现当前项目有哪些 active changes；v1.14.0 起 `--archived`（只看 archive）与 `--all`（active + archived）还能浏览 `changes/archive/` 子目录。
- 提供轻量的索引信息，例如任务完成度和最后修改时间。
- 启用归档浏览时，每个条目带 `archived: true/false`，文本与 JSON 都按 active/archived 区分；archived 条目的 mtime 取 symlink 自身的 `lstat`。`--specs` 模式不接受这两个 flag（直接报错）。

对机器的意义：

- 在不知道 change 名称时做候选发现。
- 为选择“当前最相关 change”提供第一层线索。
- v1.9.0 起：没有 OpenSpec root 时失败，不再返回空数组冒充“项目里什么都没有”。这避免 CI / agent 把“跑在错误目录”当成通过。

限制：

- 它并不理解 artifact 依赖。
- 它不能替代 `status`。

> **别和已弃用的 `openspec change list --json` 混用——两者 JSON 结构完全不同。** 名词优先的 `change ...` / `spec ...` 命令仍有实现，但会往 stderr 打 `Warning: The "openspec change ..." commands are deprecated. Prefer verb-first commands`（`src/cli/index.ts:551-553` 的 `preAction` 钩子，退出码不受影响），而且返回的是**另一种形状**：
>
> | | `openspec list --json`（推荐） | `openspec change list --json`（已弃用） |
> |---|---|---|
> | 顶层 | 信封对象 `{ changes, warnings?, root? }` | **裸数组** `[ ... ]` |
> | 条目标识 | `name` | `id` + `title` |
> | 任务计数 | 扁平 `completedTasks` / `totalTasks` | 嵌套 `taskStatus: { total, completed }` |
> | 其它字段 | `lastModified`、`status`、`archived?`、`nested?` | `deltaCount` |
> | 排序 | 默认按 mtime（`--sort name` 可切） | 按 id |
>
> 依据：`src/core/list.ts:198-220`（推荐形状，含 `status` 三态 `no-tasks`/`complete`/`in-progress`）与 `src/commands/change.ts:423` 注释「JSON: array of `{ id, title, deltaCount, taskStatus }`, sorted by id」。**照 `change list` 的字段写解析器，换成 `list` 会全部读不到。**

### `openspec status --change <name> --json`

作用：

- 读取某个 change 在特定 schema 下的 artifact 完成状态。
- 把结果组织成 `done` / `ready` / `blocked` 等可决策状态。

对机器的意义：

- 它是“下一步该生成哪个 artifact”的主要判断依据。
- 它让 AI 不必自己扫目录推导依赖状态。

为什么重要：

- AI 不擅长可靠地自己做文件系统状态判断。
- `status` 把这件事收敛成一个稳定端点。

**v1.13.1**：text 输出结尾新增 `Next:` 行（仅 text，`--json` 不变），直接给出推进 change 的下一条命令。`new change` 自 v1.5.0 起就有同样的收尾行，本次将 status 补齐为一致体验。

**v1.14.0 — store 的 edit roots**：JSON 携带的 `actionContext.allowedEditRoots` 会把声明该 store 的当前路径项目列入列表（root 是 store 且能确定 declaring project 时，implementation root 与当前路径项目都在里面）。store-only 场景的 apply 因此不再被 edit scope 卡住；constraints 文案同时要求 agent 编辑其他仓库前先问用户。

### `openspec instructions <artifact> --change <name> --json`

作用：

- 为某个 artifact 编译执行说明包。

这个包通常包含：

- artifact 基本信息。
- 变更名、schema 名、change 目录。
- 输出路径。
- artifact 描述和 instruction。
- 项目级 context。
- artifact 级 rules。
- 依赖 artifact 及其路径和完成状态。
- template 内容。
- 当前 artifact 完成后会解锁哪些 artifact。

对机器的意义：

- 这是生成 proposal/spec/design/tasks 的直接输入。
- AI 模板不需要自己知道 schema 如何存储模板，也不需要自己去算依赖和 unlocks。
- 它把“生成这个 artifact 所需的一切”都编译好了。

### `openspec instructions apply --change <name> --json`

作用：

- 为 apply 阶段编译实施工作单。

这个结果通常包含：

- `state`: `blocked` / `ready` / `all_done`
- `contextFiles`: 可作为实施上下文的 artifact 输出文件集合
- `progress`: 任务总数、已完成、剩余
- `trackingFiles`: 已存在的任务文件绝对路径列表；当前 skill 读这些文件并在其中勾选，计数取 `progress`
- `tasks`: 从 tracking file 解析出来的任务项；v1.14.0 起每项带 `sourcePath` 与 1-based `line`。**已 deprecated**，本 major 仍返回，下一 major 删除
- `context` 与 `guidance`：项目 `context` 以及 `operations.apply.guidance`（如有）。它们是 operation input，不是 artifact rules。
- `missingArtifacts`: 缺少哪些 prerequisite artifacts
- `instruction`: 当前阶段应执行什么

对机器的意义：

- 这是代码实现阶段最关键的桥接接口。
- 它把文档阶段产物转换成实施阶段输入。
- 它还负责在不满足前置条件时明确阻止进入 apply。

**v1.13.0 新增警告字段**：change 无任何 spec delta 时（tasks 存在但 specs 缺失），text 与 `--json` 都会警告，并指明两条出路——写 specs 或声明 `skip_specs: true`。机器消费者应把该 warning 视为「ready 不可信」信号。

### `openspec instructions create --json`

v2.3.0 新增：为创建新 change 编译项目上下文与 Create 阶段的 lifecycle actions（当且仅当未传 `--change` 与 `--schema` 时命中该分支，不与自定义 schema 中名为 `create` 的 artifact 冲突）。返回 `{ context?, lifecycle?, lifecycleError?, root }`，`explore`、`propose`、`new`、`ff` 与 `onboard` 均用它作创建前检查与 `change.create.{before,completed}` 动作来源。

### `openspec instructions archive --change <name> --json`

作用：为 archive workflow 提供只读 operation input，包括已解析的 project `context`、`operations.archive.guidance` 以及 v2.3.0 起附加的 `lifecycle`（`change.archive.{before,completed}`）或 `lifecycleError`。它不执行 archive；人类/脚本的确定性合并与移动由 CLI `openspec archive` 完成，而宿主 `openspec-archive-change` 技能本身不调用 `openspec archive`，而是由 agent inline 合并主 specs 后用 `mkdir -p` + `mv` 移动目录。

### `openspec lifecycle actions [--at <hook>] --json`

v2.3.0 新增只读端点：读取并严格校验 `openspec/config.yaml`（或已选 Store）中的 `lifecycle:` 块，按触发顺序返回所有 hook 或指定 `--at <hook>` 的动作列表（传入 `--at <hook>` 时包含完整 `instructions`）。CLI 自身**不执行**任何 action；若配置非法则以退出码 1 返回结构化错误（`invalid_lifecycle_config` / `invalid_lifecycle_hook`）。

### `openspec schemas --json`

作用：

- 枚举当前项目可见的 schemas 及其来源和 artifact 顺序。

对机器的意义：

- 让上层工作流知道有哪些 workflow 模型可以选。
- 让自定义 schema 的工具或模板具备发现能力。

### `openspec templates --schema <name> --json`

作用：

- 告诉上层：某个 schema 下每个 artifact 对应哪个 template 文件，来源于 project/user/package 哪一层。

对机器的意义：

- 调试 template 覆盖。
- 排查为什么一个 artifact 指向了某个模板。
- 帮助更高级的 tooling 构建 schema 解释视图。

### `openspec new change <name>`

作用：

- 创建一个新的 change 目录实例。

对机器的意义：

- 让工作流从“抽象意图”进入“可落地 change 上下文”。
- 许多宿主 workflow（技能名 `openspec-*`；Claude Code 按 `/openspec-*` 调用，Codex 按 `$openspec-*`）先要确保 change 存在，后续状态与文档生成才有挂载点。

### `openspec version [--check] --json`

v1.14.0 新增的自述端点。JSON 契约：

```json
{
  "schemaVersion": 1,
  "version": "<installed>",
  "install": { "location": "...", "packageManager": "npm|pnpm|bun|yarn|volta|homebrew|nix|null", "scope": "global|project|temporary|source|standalone|null" },
  "update": { "status": "available|current|disabled|offline", "latest": "...|null", "command": "...|null", "canSelfUpgrade": false }
}
```

（上面的 `update` 只是**形状示意**：不带 `--check` 时该键整体不存在；且 `latest` / `command` 都可能为 `null`，`canSelfUpgrade` 也常常是 `false`——别把 `true` 当默认值。）

- `install` 描述当前安装的形态（`getCliInstallInfo`，`src/core/version-check.ts:605-709`）；standalone 安装时 `packageManager` 为 `null`、`scope` 为 `standalone`；v2.1.1（`#2264`）新增 `homebrew`（Cellar 路径）与 `nix`（`/nix/store`）识别，避免二者内部的 `lib/node_modules/` 布局被误判为 npm 全局安装。`update` 只在 `--check` 时出现——不带 `--check` 完全不发网络请求。
- `update.command` 仅在 `status: "available"` 且有单一确定升级命令时非空：standalone 给 `openspec install`（PATH 上第一个副本不同时给带全路径的重装命令）；`homebrew` 给 `"brew upgrade openspec"`；**`nix` 的 `update.command` 恒为 `null`**（人类输出打印 `Update OpenSpec through Nix, the way you installed it.`，因具体命令取决于 `nix profile` / flake / home-manager / NixOS 配置，`version-check.ts:642-652,793-795`）；`canSelfUpgrade` 由 `canSelfUpgrade()` 判定（仅 npm 归属明确且默认 registry 的全局安装可能为 `true`）。
- `disabled`/`offline` 是显式状态而非错误，agent 应按“无法确认更新”处理而不是重试。

对机器的意义：

- agent / 安装器可以据此决定是否提示升级、能不能原地升级，而不必自己猜安装方式。

## 机器接口的共同模式

### 模式 1：从文件系统恢复状态

这些命令大量依赖项目目录作为事实来源：

- 哪些文件存在。
- schema 定义如何声明 artifact 和依赖。
- 某个 change 目录内目前有哪些产物。
- tasks 文件中勾选到了哪一步。

也就是说，CLI 不是依赖数据库，而是依赖“项目目录 + schema + 文档结构”。

### 模式 2：输出结构化的中间语义

它们通常不直接返回“请你写一篇 proposal”这类自然语言结论，而是返回中间语义：

- 当前状态
- 依赖关系
- 缺失项
- 输出位置
- 模板
- 规则
- 任务
- 可用 schema

上层模板/agent 再根据这些中间语义采取动作。

### 模式 3：CLI 负责确定性，AI 负责生成性

这里的职责分工非常清楚：

- CLI 负责确定性推导。
- AI 负责生成文档、修改代码、执行人类友好交互。

例如：

- “proposal 模板在哪”这种问题交给 CLI。
- “proposal 内容怎么写”这种问题交给 AI。
- “当前是否允许 apply”这种问题交给 CLI。
- “apply 时如何组织修改步骤”这种问题交给 AI。

## 对机器最关键的不是文本，而是语义稳定性

从 OPSX 的角度看，真正重要的不是 CLI 文本输出漂亮不漂亮，而是这些输出是否稳定表达了：

- item identity
- schema identity
- artifact dependency
- readiness
- context package
- implementation gate

正因如此，`--json` 输出和内部 graph / instruction loader 层才如此重要。

**v1.3.1 重要修复**：此前 `--json` 模式下，spinner 的进度文本仍会泄漏到 stderr，导致 agent 在合并 stdout+stderr 时 JSON 解析失败。v1.3.1 修复了这个问题 —— `--json` flag 传入后，完全抑制 spinner 输出，agent 可以安全合并 stdout/stderr。

## 为什么说 workflow 命令像本地 API

如果从调用方式上看，`status` 和 `instructions` 的体验像普通命令；但从系统角色看，它们更像本地 API：

- 参数就是请求。
- JSON 结果就是响应。
- schema 和文件系统就是数据源。
- AI 模板是客户端。

所以理解 OpenSpec CLI 时，不应只视其为”终端工具”，还应视其为”工作流内核暴露出的本地协议”。

## store 级机器接口

### `openspec store list --json`

- 列出已注册 store 及其 backend 的结构化信息。
- 帮助 agent 发现可用的跨仓库上下文。

### `openspec context --json`

- 输出 working set（root + referenced stores 的 spec 索引）。
- agent 可据此了解当前项目还关心哪些仓库的 specs。

### root / `--store <id>`

- root 由配置和当前路径解析；`defaultStore` 只是机器级的低优先级 fallback，不能替代项目级 root。
- `openspec view` 已明确支持 `--store <id>` 并按解析后的 root 展示内容。不要据此推断每一个 workflow runtime 命令都接受同一组 `--store` 参数。

### 历史 guardrail（非当前主结论）

v1.4.0 的 workspace guardrail（`actionContext.mode = "workspace-planning"` 阻止 sync/archive）在 v1.5.0 中不再需要——因为 `actionContext.mode` 始终为 `repo-local`，不存在 workspace 级 change。跨仓库操作自然被 store reference 的只读语义保护。

## v1.12.x–v1.13.x 机器面增量

- `validate --report findings`（bulk scope 专用）：JSON 标识 report 与 scope，仅含 error/warning/information 条目；完整统计与退出码不变。默认全量报告不受影响。
- `show --json --diff`：MODIFIED delta 增补 `diff` 与 `warning` 字段（v1.11.0，见 `04`）。
- artifact 模板以顶层标题开头（v1.13.1）：`show --json` 与 `change list --json`（已弃用别名，形状见上面 `list --json` 小节的对照）对以模板裸标题 `# Proposal` 开头的 proposal 仍按 change id 命名，不受影响。

## v1.14.0–v2.3.0 机器面增量

- `version [--json] [--check]` 新端点：契约见上文；`--check` 才查 registry（v2.1.1 起识别 `homebrew` 与 `nix`）。
- `list --json`：`--archived`/`--all` 启用归档浏览，条目带 `archived: true/false`；`--specs` 模式下两 flag 报错。
- `show --json` / `spec --json`：requirement 与 scenario 新增 `name` 字段（`normalizeRequirementName`：去 `Requirement:` 前缀与收尾 `#` run）——就是 archive 匹配 MODIFIED/REMOVED/RENAMED 用的名字；requirement 契约 `{ name, text, scenarios: [{ name, rawText }] }`。
- `status --json`：`actionContext.allowedEditRoots` 把声明 store 的当前路径项目列入（见 `status` 一节）。
- `instructions apply --json`：v2.5.0 起新增 `trackingFiles`；`tasks[]`（含历史 `sourcePath`/`line`）本 major 仍返回但已 deprecated。
- `.openspec.yaml` 未知键：`status`/`validate`/archive 告警；`validate --strict` 下失败。
- `instructions {create,apply,archive} --json`（v2.3.0）：按需附加 `lifecycle`（`{ before?, completed?, handling }`）或 `lifecycleError`（`{ message, issues, fix }`）；其中 `instructions create` 为 v2.3.0 新增分支（无 `--change`/`--schema` 时生效）。
- `lifecycle actions [--at <hook>] --json`（v2.3.0）：只读列出配置好的生命周期动作或严格校验错误；`validate --all --json` 新增 `type: 'config'`（`id: 'lifecycle'`）检查项。
