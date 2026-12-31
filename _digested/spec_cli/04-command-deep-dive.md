# 命令深挖

这一篇把 CLI 命令按“命令族”来消化，不重复帮助文本，而强调边界、本质和相互关系。

## 一、引导与安装类

### `init`

- 角色：工作流投递器。
- 核心对象：AI 工具目录（87 个可选工具）、global config（`profile` / `skillsScope`）、skills 模板（1.x 另有 commands，v2.0.0 起不再生成）。新项目默认装到本机全局 `~/.agents/skills/`，传 `--scope project` 才装入项目 `.agents/skills/` + 工具链接。
- 改变项目状态：会。
- 改变工具状态：会（全局或项目侧 skills）。
- 主要风险：误以为只是在本地建目录，实际上它会生成全局/项目工具侧技能并按指纹清理未修改的旧产物。
- `--language` 边界：flag 只负责 greenfield config seed；生成的三行 context 才是后续 artifact instructions 的输入，结构约束仍由 schema 提供。已有 config 不覆盖，应手工编辑 `context`。
- v2.4.1 起的三个行为变化（`f3909b9` #2413、`2f2ca62` #2418）：
  - **scope 选择会记入项目配置**：显式 `--scope project` 时把 `skillsScope: project` 写入 `openspec/config.yaml`（无配置则创建含 `schema: spec-driven` 的最小 config）；保存失败不阻断安装，提示手改；成功则提示 commit 该文件让队友免问。切回全局时先清该键，失败则保留项目技能（fail-closed）。`skillsScope` 若用了 YAML 锚点/别名，拒绝自动编辑。config 指向外部 store（integrationsOnly）时跳过保存。
  - **welcome 收敛**：welcome 界面只对“用 project skills 的新项目”显示；`openspec/` 已存在即跳过，直达工具选择。
  - **全局技能编辑保护**：替换/删除被编辑过或无法验证的全局技能文件前询问（默认 No；`--force` 批准且不改变所选 scope；`--tools` 单独传入不算批准；拒绝/取消/无法交互 → 全局与项目技能不变、exit 1）。

### `update`

- 角色：工作流同步器。
- 核心对象：已配置工具、OpenSpec 版本、`profile` 与 `skillsScope` 差异（本机已安装全局 skills 时无需当前目录存在 `openspec/` 即可刷新全局 skills；1.x 的 `delivery` 已退役）。
- 改变项目业务内容：通常不会（交互选择留在项目内时会在 `openspec/config.yaml` 记录 `skillsScope: project`）。
- 改变工具工作流外壳：会（同步 skills，并按内容指纹清理未编辑的 1.x command 文件与退役工具残留）。
- 主要风险：用户以为不会删除内容，但它会清理被取消选中的 workflow 产物与未编辑的历史命令文件。
- v1.10.0 的 restart 提示是条件性的：只有本次实际影响了 registry 中标记 `requiresIdeRestart` 的 IDE surface 才显示；仅更新 CLI/即时加载 skills 的工具不提示。
- v1.15.0 起支持 `--dry-run`（只报告计划）与 `--json`（仅配 dry-run）；预演与真实更新共用同一条 `UpdateFileOps` 写入路径，报告含 `add/update/delete`、`notes`、`failures`。
- v2.4.1 起的三个行为变化（`2f2ca62` #2418、`f3909b9` #2413）：
  - **全局技能编辑保护**（同 init）：替换/删除被编辑的全局技能文件前询问，`--force` 才动；拒绝→技能不变、exit 1；转投 init 时不再透传 `--tools`，让编辑确认照常发生。
  - **dry-run 另出独立 `globalSkills` 段**：`write: definite|possible` + 逐文件 `edit: clean|edited|unknown`；首次 setup 未选工具时只查共享目录（`toolSelectionPending`）。
  - **不再重复问 scope**：项目配置已记 `skillsScope: project` 时直接沿用，不再弹询问；fresh checkout 只带该键也能识别。
  - 升级到 2.5.0 后跑一次 `openspec update` 刷新已装技能（七个工作流技能再瘦身，Explore 护栏回补）；被编辑过的全局技能会先被问到——这正是编辑保护的预期行为。

### `install [version]`

- 角色：安装形态切换器（v1.15.0 新增）。
- 核心对象：当前安装形态、官方安装脚本、目标目录、PATH 顺序。
- 改变项目业务内容：不会。
- 改变本机安装：会——装 standalone 单文件，不自动删旧包管理器副本。
- 主要风险：以为它会顺带清理旧副本；它只给移除命令。单文件运行不需要 Node.js。

### `version`

- 角色：安装自述端点（v1.14.0 新增，v2.1.1 `#2264` 补齐 `homebrew` / `nix`）。
- 核心对象：当前版本、安装形态（`location` / `packageManager`: `npm|pnpm|bun|yarn|volta|homebrew|nix|null` / `scope`）、可选的 registry 更新检查。
- 输出语义：`--json` 输出 `{ schemaVersion: 1, version, install, update? }`；`update.status` 为 `available/current/disabled/offline`。只要跑过 `--check`，`update` 对象就**恒带** `command` 与 `canSelfUpgrade` 两个键——`command` 仅在 `status === "available"` 且有单一确定升级命令时非 `null`（例如 `homebrew` 给 `"brew upgrade openspec"`，而 **`nix` 恒为 `null`** 并在文本输出提示按 Nix 原方式升级；`project`/`temporary`/`source` 或非 `available` 状态也为 `null`，见 `src/core/version-check.ts:605-652,712-716,793-795`），`canSelfUpgrade` 仅在 `available` 时按 `canSelfUpgrade(location, cwd)` 计算（否则为 `false`）。所以别把"键不存在"当成判断依据，要看值。
- 边界：只读；不做升级动作，也不改项目状态。默认不访问网络，`--check` 才查 registry。

## 二、发现与浏览类

### `list`

- 角色：项目索引视图。
- 核心对象：change/spec 列表。
- 输出语义：概览。
- 是否适合做 workflow 决策：有限。
- v1.9.0：项目外不再 silent pass；仅遗留 `openspec/project.md` 项目保留 cwd fallback。
- v1.13.0：嵌套在 namespace 子目录里的 change 会被报告而非静默忽略（`09a999bb`，`src/utils/nested-change.ts`）。
- v1.14.0：`--archived`（只看 archive）与 `--all`（active + archived）读 `changes/archive/`；archived 条目 mtime 用 symlink 自身 `lstat`；`--specs` 模式下两 flag 报错；JSON 条目在归档浏览时带 `archived: true/false`；空输出文案三态（all/archived/active）。
- 主要边界：知道“有什么”，但不知道“下一步怎么走”。

### `view`

- 角色：交互式仪表盘；v1.7.0 按 resolved root 读取，并支持 `--store`，不是硬编码当前 cwd 的 specs。
- 核心对象：聚合浏览。
- active change 行下有 `└─ [schemaName]` workflow status 行，逐 artifact 标 done/ready/blocked/skipped（workflow 加载不出时保留任务进度）。
- v1.14.0 曾在末尾加过灰色的 "Archived Changes" 分区；**v1.14.1 起仅移除了该归档分区**（#2031），dashboard 仍完整展示 **Draft Changes**（无任务项，`src/core/view.ts:29`）、**Active Changes**（任务进行中，`:38`）、**Completed Changes**（任务全勾完但尚未归档，`:63`）与 **Specifications**（`:73`）。看已归档 change 用 `list --archived`/`--all`。
- 更偏人类，不偏自动化。

### `show`

- 角色：对象查看器。
- 核心对象：单个 change 或 spec。
- 输出语义：对象内容与解析结果。
- 主要边界：展示已有内容，不做工作流编排。
- v1.11.0 新增 `--diff`：对 MODIFIED requirement 输出彩色 unified diff（增量行绿色、删除行红色），ADDED 输出全文，REMOVED 输出 Reason/Migration，RENAMED 输出 FROM/TO。`--json --diff` 保留既有 payload 形状，MODIFIED delta 增补 `diff` 和 `warning` 字段。`--store <id>` 解析 main spec 指向该 store。
- v1.14.0：`--json` 的 requirement 与 scenario 带 `name`（`normalizeRequirementName`：去 `Requirement:` 前缀与收尾 `#` run），即 archive 匹配 MODIFIED/REMOVED/RENAMED 用的名字；requirement 契约 `{ name, text, scenarios: [{ name, rawText }] }`。

## 三、校验与治理类

### `validate`

- 角色：结构守门器。
- 核心对象：change delta specs 与正式 specs；`--archived` 则是 archive 目录的 tasks 完成度。
- 输出语义：是否合法、有哪些 issues、下一步修复建议。
- 典型边界：它不管代码是否编译，不管测试是否通过，它主要管 OpenSpec 文档结构。`--archived` 不重验已应用的 delta。bulk 标志（`--all/--changes/--specs`）在项目外非零退出。
- v1.12.0 新增 `--report findings`：配合 bulk scope 只输出 findings 列表（错误/警告/信息），保留完整统计与退出码。同版起（#1710）validate 将 delta 内 merge-conflict 标记报告为 informational findings（不改退出码），并区分文件系统读取错误与 spec 缺失。
- v1.14.0：`.openspec.yaml` 未知键（白名单 `schema/created/goal/affected_areas/initiative/skip_specs/retire_capabilities` 之外）以 WARNING 报告（status/archive 同样告警）；`--strict` 下该 WARNING 升级为失败。v1.14.2 起顶层小写 `x-` 开头的键属于使用者，不算未知键（`X-`、裸 `x-`、含空白仍报；`initiative:` 内仍严格）。

### `archive`

- 角色：生命周期收束器。
- 核心对象：change、delta specs、正式 specs、archive 目录。
- 输出语义：变更被吸收到 specs，并从 active change 迁移到 archive。
- 系统重要性：极高，因为它会改变主 specs。
- 归档前若 main specs 已被正确 early-sync，完全一致的 ADDED/MODIFIED/REMOVED/RENAMED 会是幂等 no-op；大小写或空白等近似命中仍会报错，不能把 no-op 误解成放宽校验。

## 四、workflow runtime 类

### `new change`

- 角色：实例化器。
- 边界：创建 change 语境，不生成具体 artifact 内容。

### `status`

- 角色：状态投影器。
- 边界：告诉你“到哪一步”，不告诉你具体该写什么内容。
- v1.11.0 新增 `--all`：一个进程返回全部 active change 状态。JSON envelope 含 `{ "changes": [<status>, ...], "root" }`，按 change name 排序。单 change 加载失败贡献 diagnostic 而非中止全扫，部分失败 exit 1。与 `--change <name>` 互斥。
- v1.13.1 起 `status` 结尾输出 `Next:` 行，直接命名推进 change 的下一条命令。
- v1.14.0：`--json` 的 `actionContext.allowedEditRoots` 把声明 store 的当前路径项目列入（有 implementation root 时两者都在），store-only apply 不再被 edit scope 卡住。

### `instructions <artifact>`

- 角色：artifact 指令编译器。
- 边界：编译说明，不直接写输出文件。

### `instructions apply`

- 角色：apply 工作单编译器。
- 边界：决定能否实施并给出实施上下文，但不直接执行代码修改。
- v1.14.0：`--json` 的任务项带 `sourcePath` 与 1-based `line`（`LocatedTask`），apply workflow 在该位置勾选 → 标记完成 → 重查进度。

### `instructions archive`

- 角色：archive operation input 编译器。
- 核心对象：change、project `context`、`operations.archive.guidance`。
- 边界：只读；不合并 specs、不移动 archive 目录。

### `templates`

- 角色：模板解析可视化接口。
- 边界：用于发现和调试，不参与业务内容推进。

### `schemas`

- 角色：schema 发现接口。
- 边界：暴露流程定义空间，不负责具体 change 生命周期。v1.9.0 起走 canonical root selection，接受 `--store <id>`，拒绝 `--store-path`。

## 五、配置与定制类

### `config`

- 角色：全局工作流配置器。
- 核心对象：`profile`、`workflows`、`skillsScope`、`defaultStore`、`openers`、`telemetry`（1.x 的 `delivery` 已在 v2.0.0 退役）。
- 影响：下次 `init` / `update` 如何生成工具侧 skills 及本机默认行为。
- v2.4.1 性能拆分（`01ceb8f` #2417）：`config path`/`list`/`get` 改走新只读模块 `src/commands/config-read.ts`，不再连带 schema 校验与工具发现——非法配置也能 `path`/`list`/`get`（错误报告职责留给会写配置的命令）；`list` 标注 explicit/default（`profile`/`delivery`（退役，ignored）/`workflows`），`get` 缺 key exit 1。

### `feedback`

- 角色：低敏感度反馈提交器。
- title 将空白归一化并按 72 字符上限截断；GitHub issue body 的 Summary 始终保留用户完整原 message，可选 details 另放一节。
- `gh` 不可用、未认证或提交失败时回显同一完整 body 和预填 URL，不把 title 截断误传导到正文。

### `schema`

- 角色：workflow 定义管理器。
- 核心对象：schema.yaml、template 文件、来源优先级、shadowing。
- 影响：workflow 运行时如何解释 artifact 与 apply phase。

## 六、store / context / workset / doctor 命令族


### `store setup` / `store register`

- 角色：创建并注册本地新 store（`setup`），或把已有本地 checkout 注册进全局表（`register`）。
- 核心对象：store id、本机注册表 backend（git `type` + `local_path` + 可选 `remote` / `branch`）与仓库内身份元数据 `.openspec-store/store.yaml`。**务必区分两份 YAML 的严格边界**：`src/core/store/foundation.ts:41` 的 `branch` 属于本机 `<globalDataDir>/stores/registry.yaml` 里的 `StoreGitBackendConfig`（`GitBackendConfigSchema`，`:140-145`），**绝不属于 `.openspec-store/store.yaml`**！`MetadataStateSchema`（`foundation.ts:159-163`）带 `.strict()`，只允许 `{ version: 1, id, remote? }`——一旦手工往 `store.yaml` 加 `branch` 字段，会直接抛 `invalid_store_metadata`。（同时也没有任何 `store` 子命令带 `--branch` 选项。）
- 选项边界：`store setup [id]` 接受 `--path <path>`、`--init-git`/`--no-init-git`、`--remote <url>`、`--json`（只初始化本地目录并将 `remote` 写入 `store.yaml`，**绝不执行 `git clone`**）；`store register [path]` 只接受 `--id <id>`、`--yes`、`--json`。
- 产出：在 `<globalDataDir>/stores/registry.yaml` 中写入条目，必要时在 store 根下创建 `.openspec-store/store.yaml`。

### `store list` / `unregister` / `remove` / `doctor`

- 角色：store 发现、注销（`unregister` 保留文件，`remove` 连本地文件夹一起删）与健康检查（`doctor`）。
- 边界：纯 registry 操作，不改 store checkout 内容（`remove` 除外）。
- **没有 `store info` 子命令。**

### `store bind` / `store unbind`（v2.4.0）

- 角色：把一份 store checkout 绑定到**当前项目目录**，让 `checkout: dedicated` 的项目知道该用哪份副本。
- 核心对象：`openspec/.local/store-checkout.yaml`（`version` / `store` / `path` / `project`），同目录的 `.gitignore`（内容 `*`）让它自我忽略；**`project` 字段是防"目录被复制后两个项目悄悄共用一个 checkout"的关键**。
- 边界：只记录，**从不创建、移动或删除 checkout**；拒绝绑定已注册的共享 checkout（`store_bind_registered_checkout`）；拒绝在嵌套 Git checkout 里操作（`store_checkout_project_mismatch`）；绑定文件用独占创建，并发第二个 bind 报 `store_bind_already_bound`。`unbind` 宽容：即使 config 已不再声明 dedicated，也能清掉绑定，且绝不删 checkout。
- 选项：`bind <path> [--json]`、`unbind [--json]`。相对路径按 **cwd** 解析，不是项目根。

### `preset add` / `update` / `extract`（v2.4.0）

- 角色：管理"跨项目复用的一套配置"（preset）。三者**都没有 `--json` / `--store`**，错误走文本 `Error:` + `Fix:` 与 exitCode 1。
- 共同边界：**所有检查在写盘之前完成**，失败时 `config.yaml` 一字不改。
- `add <preset...> <repo-or-path>`：最后一个参数是来源，前面全是 preset 名。repo 形态钉到默认分支最新 commit（已在本地则复用原 commit，不取最新）；folder 形态不联网。
- `update [<repo>]`：只处理 repo 形态（`path` 链接不动）。前移到最新 commit、打印旧/新 preset 文件的可粘贴 diff；写回前会做一次并发一致性检查（`preset_config_changed`）。
- `extract <preset> <path>`：把项目的 `rules`/`operations`/`lifecycle` 与默认 schema 搬进 preset，**`context` 留在项目里**；逐步可回滚，失败时报 `preset_extract_failed`（"Nothing was changed."）；回滚本身失败则保留新文件并报 `preset_extract_incomplete`。

### `context`

- 角色：working set 查看器。
- 核心对象：root + referenced stores 的 spec 索引。
- 产出：human listing、JSON brief、或 `--code-workspace` 文件。
- 边界：纯查询，不 clone、不 sync、不写任何 repo。

### `workset create` / `open` / `list` / `remove`

- 角色：个人本地多仓库视图管理。
- 核心对象：workset（`name` + `members` + optional `tool`）与 opener 表（`src/core/openers.ts`）。
- 产出：`workset create` 写入 `<globalDataDir>/worksets/worksets.yaml`；`workset open <name>` 每次运行时重新生成 `<globalDataDir>/worksets/<name>.code-workspace` 后拉起外部工具。
- 边界：纯本地，不共享，不提交。`workset open` 因把当前终端交给外部工具而显式拒绝 `--json`（报 `workset_open_json_unsupported`）；内置 `workspace-file` opener（`code`、`cursor`）默认启用，而 CLI-agent `attach-dirs` opener（`claude`、`codex`）默认被门禁关闭，需设 `OPENSPEC_ENABLE_CLI_AGENT_OPENERS=1` 才可打开。

### `doctor`

- 角色：store reference 健康检查。
- 核心对象：项目 `references:` 中的 store id 到实际 checkout 的对应。
- 边界：诊断 report，不自动修复。

## 七、旧命令与兼容层

### `change ...`

- 角色：旧 noun-based 入口。
- 状态：已废弃，保留兼容。
- 作用：减少老用户迁移成本。

为什么重要：

- 它说明 CLI 正在演进，从”名词对象入口”转向”动词优先入口”。
- 这也意味着 OpenSpec 更强调任务流而不是对象菜单。

## 八、命令之间的边界关系

### `list` vs `status`

- `list` 看总览。
- `status` 看单个 change 的流程状态（`--all` 时看全部 active change）。

### `show` vs `instructions`

- `show` 看已有内容。
- `instructions` 生成下一步执行包。

### `validate` vs `archive`

- `validate` 负责发现结构问题。
- `archive` 负责收尾并更新 specs，但内部也会再跑验证守门。

### `config` / `schema` vs `status` / `instructions`

- 前者定义工作流系统的配置和模型。
- 后者运行这些模型并暴露当前实例状态。

## 九、从”命令百科”到”系统理解”

如果只逐条看命令，你会得到很多零散功能。如果按角色来看，会更清楚：

- `init` / `update` 负责装配系统。
- `config` / `schema` 负责定义系统。
- `list` / `show` / `view` / `doctor` 负责观察系统。
- `validate` / `archive` 负责治理系统。
- `new change` / `status` / `instructions` 负责驱动系统。
- `store` / `context` / `workset` 负责跨仓库上下文引用系统。

这才是 OpenSpec CLI 的整体结构。

## CLI 入口的分层（v1.14.1 #2025）

早期 `src/cli/index.ts` 是一个巨型文件：所有命令的注册、选项、帮助文本和**实现**都在同一份模块图里，于是 `openspec --help` 也要把 archive、init、update、workflow 的全部实现加载一遍。v1.14.1 把它拆成三层：

| 层 | 位置 | 职责 |
|---|---|---|
| program 装配 | `src/cli/index.ts` | 建 program、公共 flag、错误出口、退出码 |
| 命令注册 | `src/cli/commands/{config,context,doctor,schema,spec,store,workset}.ts` | 名字、选项、help 文本；action 里 `await import()` |
| 命令实现 | `src/commands/*.ts` | 真正的逻辑，只在执行该命令时加载 |

两处细节值得记：

- **默认 schema 要能被 help 显示，但不能拖进实现**：抽成单独模块 `src/commands/workflow/default-schema.ts`，只导出 `DEFAULT_SCHEMA`。
- **barrel 是隐形拖累**：`completion-provider.ts` 的 `listSchemas` 改为直接 import `artifact-graph/resolver.js`，绕过那个会把 `tinyglobby` 一并拉进来的 barrel；`failWithError` 的 ora 与 `shared-output` 也延后到真正需要时。

对使用者的意义：`--version`/`--help` 从 485 个模块降到 **24** 个；`config list`、`store list`、`doctor` 只加载自己用到的。**输出、帮助文本、补全结果、退出码、遥测行为全部不变**——这是纯加载时机重构。

配套的 v1.14.2（#2064）另有一处：Tab 补全走的 `__complete` 路径除跳过补全提示外，现在**也完全跳过遥测**。补全 changes/specs 时的模块数从 344 降到 **48**，且一次按键不再等遥测请求，也不会在没人看得见的地方消耗掉首次运行的遥测提示。

回归防线是 `test/cli-e2e/startup-modules.test.ts` + `test/helpers/record-loaded-modules.mjs`：记录并断言启动时加载的模块集合，按需加载被无意退回会直接红。
