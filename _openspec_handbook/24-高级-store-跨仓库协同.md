# 24 · 高级：Store（可选的跨仓库 OpenSpec 引用）

> **Store 是可选的跨仓库 OpenSpec 引用机制（适用 openspec ≥ 1.5，当前对齐 2.3.0，Stores 当前为 beta 能力）：声明哪些已 checkout 的 OpenSpec root 与当前项目相关，并给人或 agent 一个按需读取它们的入口。** 它不是多仓库协调层，也不是本地 main specs 变大后的默认解法；单仓库项目通常不需要它。
>
> **Root 解析总纲。** `defaultStore` 只是机器级低优先级兜底，不会覆盖已解析的本地 root，也不会让 referenced specs 自动内联或同步；specs artifact 指令显式返回 `planningHome.root`，agent 必须以它定位 main spec。

## 为什么需要 Store 与双模式选型

先做一个反向判断：下面这些情况**不该**先来本章。

| 你遇到的问题 | 先用什么 | 为什么不是 store |
|---|---|---|
| 一个仓库的 main specs 太多，agent 不知道该读哪份 | [26](26-高级-治理边界与漂移维护.md) 的 taxonomy、薄 catalog、候选 path discovery | store 不会替你挑本仓库相关 capability，也不自动注入正文 |
| 一个 change 跨身份、权限、事件等多个本地 domain | proposal/design 的 impact matrix | 这是一个 repo-local change 的范围判断，不是跨仓库规划 home |
| 想让一条 change 同时修改多个 repo | 各 repo 保持自己的 change，并用明确的跨 repo 协作/PR 纪律 | store 不创建跨 repo change，不管理依赖顺序或 archive |

只有当当前 repo 确实需要**把规划外置到独立 Store 仓库**，或者需要**发现另一个已 checkout repo 的正式 specs** 并给人或 agent 一个工作集与按需读取入口时，store 才有价值。明确四条它**不是**什么：

- **不是 monorepo**：不合并代码、不统一构建。
- **不是 workspace 协调视图**：不创建新的多仓规划 home，不管理 initiative。
- **不是自动同步**：不 clone、不 pull、不自动更新 checkout。
- **不是写操作**：store reference 只读，不会往 referenced repo 写任何东西。

### 双模式选型：外置规划 Store vs 本地只读引用

在动手配置之前，先把 OpenSpec Store 的两种正交模式分开——它们的 `openspec/` 形态、配置归属和诊断边界完全不同：

| 模式 | 代码仓库里的 `openspec/` | 规划资产（`specs/`、`changes/`）住在哪 | 典型用途 |
|---|---|---|---|
| **模式 A：外置规划 Store** | 无 `openspec/`，或仅有 config-only pointer（`openspec/config.yaml` 里写 `store: <id>`），或靠机器级 `defaultStore` / `--store <id>` 选中 | 住在独立注册的 Store 仓库 | 多个代码仓库共享一个集中规划仓库，或不想把规划文件放进业务仓库 |
| **模式 B：本地规划 + 只读跨仓引用** | 完整的本地 `openspec/`（含 `specs/` / `changes/`），在 `config.yaml` 中声明 `references: [<store-id>]` | 仍留在当前代码仓库本地 | 各仓库自治管理自己的 specs/changes，但需要按需查阅关联仓库的正式 specs |

![Store 双模式协同与诊断边界](figures/24-store-two-patterns.svg)

这张图划清了边界：模式 A 决定**规划的归属 root**，模式 B 的 `references:` 只声明**已知的只读上游 root**，`openspec context` 只报告工作集；真正读取哪份行为合同仍由人或 agent 根据当前 change 的 scope 决定。例如产品需求同时落在 API、Web、Mobile 三个 repo 上，每个 repo 各自的 spec-driven 流程仍管好自己的代码，而 agent 在做 API 的 change 时可以按需查阅 Web 与 Mobile 的正式 specs。

## 注册、引用与诊断命令流

Store 与 workset 的物理落盘结构如下：

```text
<OpenSpec 全局数据目录>/stores/
  registry.yaml                 ← 全局 store 注册表

<store-checkout>/
  .openspec-store/
    store.yaml                  ← store 身份（id, remote）
  openspec/
    specs/                      ← store 自身的 specs（供其他项目 reference）

<OpenSpec 全局数据目录>/worksets/
  worksets.yaml                 ← 个人保存的多仓库打开视图
```

全局数据目录遵从 `XDG_DATA_HOME/openspec`；未设置时，macOS/Linux 默认为 `~/.local/share/openspec`。它与机器级配置目录不是同一个位置，不应手工假定为 `~/.openspec/`。

项目通过 `openspec/config.yaml` 声明只读引用：

```yaml
# openspec/config.yaml
references:
  - platform-api
  - shared-schemas
```

**`openspec context` 与 `openspec instructions` 的引用索引分工**：

- **`openspec context`** 只输出当前 root 与引用 store 的工作集：store ID、本地路径、诊断信息（含不可用引用的 clone 修复建议），以及通用的 `Fetch: openspec show <spec-id> --type spec --store <id>` 入口——它**不枚举每份 spec**，也不做相关性检索。
- **`openspec instructions`**（artifact 生成面与 `apply` 执行面）在运行时为每个可用 referenced store 组装一份实时的 **per-spec 单行摘要索引**（仅扫描该 store 的正式 `openspec/specs/`，不包含其活跃 `changes/`），并与项目 `context:` 共享 **50 KB 预算**；agent 看到摘要后，再按需调用 `openspec show <spec-id> --type spec --store <id>` 读取完整 spec 正文。

### `store`：注册与创建仓库

```bash
openspec store register /path/to/checkout --id platform-api          # 注册已有 checkout
openspec store setup platform-api --path /path/to/new                # 从零创建并注册（默认 git init + 首提）
openspec store setup platform-api --remote git@github.com:org/s.git  # 记录克隆源到 store.yaml
openspec store setup platform-api --no-init-git                      # 在已有 Git 仓库（如 dotfiles）内创建
openspec store list
openspec store unregister platform-api                               # 取消注册，保留本地文件
openspec store remove platform-api --yes                             # 取消注册并删除本地文件夹
```

几条关键边界：

- `register` 指向已有目录，不 clone、不 init；若目标目录已含 `.openspec-store/store.yaml`，省略 `--id` 时会自动从中推断 store ID。`setup` 创建新目录并同时注册。
- `setup --remote <url>` **只把克隆地址写入 `.openspec-store/store.yaml`**（供引用方在 `openspec context` / `doctor` 缺失提示里展示 clone 命令），**绝不会运行 `git remote add origin`**。如果目标目录已有 `.openspec-store/store.yaml`，传 `--remote` 会以 `store_remote_requires_hand_edit` 拒绝覆盖，要求手动编辑 `store.yaml` 并提交。
- `setup` 默认初始化 Git 仓库并生成首提，因此拒绝嵌套在已有 Git 仓库内；确实要在 dotfiles 等现有仓库里放 store 时显式传 `--no-init-git`。
- `unregister` 只忘掉注册表项，`remove` 连本地目录一起删除；但若目标目录下嵌套了其他已注册的 store，`store remove` 会直接拒绝并点名需要先 `openspec store unregister` 的子 store。
- 命名边界：即使把 store 放在推荐路径 `~/openspec/specs` 或 `~/openspec/changes`（即 store ID 叫 `specs` 或 `changes`），只要里面带有 `.openspec-store/store.yaml`，父目录判别器就不会把它误当成 `$HOME/openspec/` 的本地规划子目录。

### `context` 与 `workset`：工作上下文与个人视图

```bash
openspec context                                                            # human
openspec context --json                                                     # JSON
openspec context --code-workspace ./related-specs.code-workspace            # 写出 VS Code 多根文件（已存在时需加 --force）
```

不带 `--code-workspace` 时，输出只是 working set（不写文件，也不枚举每份 spec）；带 `--code-workspace <path>` 时写出多根 workspace 文件，若目标文件已存在默认拒绝覆盖，必须显式传入 `--force`。

```bash
openspec workset create my-session \
  --member app=. \
  --member platform-api=/path/to/platform-api \
  --tool code
openspec workset open my-session
openspec workset list
openspec workset remove my-session --yes
```

workset 是手工选择的任意目录视图，不从 `references:` 推导，也不要求成员都是 store；第一个 `--member` 是主目录。它纯本地、不共享、不提交，保存在全局数据目录的 `worksets/worksets.yaml`。两条安全护栏必须清楚：

- **CLI agent opener 默认关闭**：内置 opener 分 IDE 类 `workspace-file`（`code`、`cursor`，打开生成的 `.code-workspace`）和终端类 `attach-dirs`（`claude`、`codex`，以 `--add-dir` 挂载各目录）。因 CLI agent 在单一主目录启动时容易混淆变更落点，`claude` 与 `codex` opener **默认禁用**（报 `workset_cli_opener_disabled`），仅在设置环境变量 `OPENSPEC_ENABLE_CLI_AGENT_OPENERS=1` 时才启用。
- **`workset open` 不支持 `--json`**：`open` 会接管当前终端或拉起外部 IDE，传入 `openspec workset open <name> --json` 直接返回 `workset_open_json_unsupported` 诊断并以非零退出。

### `openspec doctor` vs `openspec store doctor`

两条体检命令视角不同，都是纯只读检查（从不自动 clone、同步或改写文件）：

```bash
openspec doctor [--store <id>] [--json]
openspec store doctor [id] [--json]
```

| 命令 | 检查视角 | 具体查什么 |
|---|---|---|
| `openspec doctor` | **当前工作 root 的关系健康度** | 当前解析出的 root 是否完整、是否存在指针误配（如本地已有 `specs/`/`changes/` 却写了被忽略的 `store:`，或在 pointer 配置里写了不会生效的 `references:` 触发 `pointer_declarations_inert`）；**仅当当前 root 本身是 store-backed root（`root.storeId` 有值）时**，额外检查该当前 store 的 `store_remote_divergence`（`store.yaml` 的 `remote` 与本机 checkout 的 Git `origin` 不一致）与 `store_checkout_drift`（当前 checkout 落后于 upstream tracking branch）；对 `references:` 列表中的各个上游 store，检查是否已注册、本机可用与根结构健康（**不**逐个跑 `store_remote_divergence` / `store_checkout_drift`） |
| `openspec store doctor [id]` | **本机 store 注册表与仓库本体** | 遍历全部（或指定 `id`）已注册 store，核对注册表项、`.openspec-store/store.yaml` 身份一致性、`openspec/` 目录完整性，以及 Git 仓库是否有提交、未提交改动与 `origin` |

## 根解析顺序与指针仓红线

### Root 解析的完整 5 步优先级

`new change`、`status`、`instructions`、`list`、`show`、`validate`、`view`、`archive`、`lifecycle actions`、`doctor`、`context`、`schemas` 等命令统一按以下 **5 步顺序**解析唯一生效的 OpenSpec root（传已废弃的 `--store-path` 会直接报 `store_path_not_supported`）：

1. **显式 `--store <id>`**（`source: "store"`）：直接选中该已注册 store 的 root，优先级最高。
2. **最近祖先中的合格 `openspec/` 目录**：
   - 若含有真实的 `specs/` 或 `changes/` 规划目录，本地 root 直接胜出（`source: "nearest"`）；即使该目录的 `config.yaml` 同时写了 `store:`，也会被忽略并在 `stderr` 打警告。
   - 若只是不含 `specs/`、`changes/` 的 config-only 指针目录且声明了合法 `store: <id>`，则解析到该已注册 store（`source: "declared"`）。
3. **机器级全局 `defaultStore`**（`source: "global_default"`）：仅当前两步均未命中时，作为本机低优先级兜底查询全局配置中的 `defaultStore`。
4. **已注册 store 候选提示（报错不自动选）**：无本地 root 且无 `defaultStore`、但本机注册表非空时，抛出 `no_root_with_registered_stores`。若当前仓库 Git `origin` 的仓库名（转 kebab-case 后）恰好匹配某个已注册 store ID，错误信息会点名该候选并给出 `--store <id>` 与 `store: <id>` 两种选中写法——但**绝不按名字自动选中**，因为不同组织的仓库完全可能重名。
5. **隐式当前目录或无 root 报错**：本机未注册任何 store 时，允许隐式 root 的命令回退到当前目录（`source: "implicit"`）；而显式要求真实 root（`allowImplicitRoot: false`）的命令——包括 `doctor`、`context`、`instructions create`、批量 `validate --all/--changes/--specs`，以及当前目录不存在遗留 `openspec/project.md` 时的 `list`——直接报 `no_openspec_root` 并退出 1。

用 `view` 可以直观验证当前到底落在了哪个 root：

```bash
openspec view                     # 按上述 5 步解析出的当前 root 查看
openspec view --store platform-api # 显式查看指定 store
```

当"改了 config 但 `instructions` / `view` 没看到变化"时，先确认 root，而不是往 `context` 追加内容：

| 情形 | 优先相信什么 | 下一步 |
|---|---|---|
| 项目内存在带 `specs/` 或 `changes/` 的 `openspec/` | 项目的 local root（`nearest`） | 检查该 root 的 `config.yaml` / `references:` |
| 项目只是 config-only pointer 或没有 local planning shape | 已声明的 `store:` 或全局 `defaultStore` | 用 `doctor` 或 `view --store <id>` 显式核对 |
| 想看其他仓库的行为合同 | 被引用 store 的 main specs | `context` 取得 store id/路径，再 `show <spec-id> --type spec --store <id>` 按需读取 |

### `store:` pointer 仓库红线、`lifecycle:` 隔离与编辑范围

`openspec/config.yaml` 里的 `store:` 不是"把本地 config 和远端 config 合并"的开关。它只有在当前 `openspec/` 是**config-only** 目录、没有 `specs/` 和 `changes/` planning shape 时，才作为 pointer 选择已注册 store。pointer 目录里的 `context`、`rules`、`references` 不会成为被选中项目的有效 guidance——真正的项目配置必须写在最终被解析为 planning root 的 store 里。

**`lifecycle:` 在 Store 下的严格 fail-closed 边界**：

- `lifecycle:` 只从最终解析出的 Store 自身的 `openspec/config.yaml` 读取，**绝不做 repo + store 合并**。
- 与 pointer 仓库写 `references:` / `context` / `rules`（`openspec doctor` 仅发 `pointer_declarations_inert` warning）不同，**在 config-only pointer 仓库的 `openspec/config.yaml` 中写 `lifecycle:` 属于 fail-closed ERROR**（由 `readLifecycleConfigForRoot` 判定）：
  - `openspec lifecycle actions`、`openspec validate --all` 直接报错拒绝；
  - `openspec instructions create`、`instructions apply`、`instructions archive` 均在输出中附带 `lifecycleError`，明确要求把 `lifecycle:` 移入 Store 自身的 `openspec/config.yaml`。
- 需要显式检查某个 Store 的生命周期钩子时，直接传 `--store`：

```bash
openspec lifecycle actions --store platform-api --json
```

遇到"改了 config，`instructions` 没变化"时，按这四步排查：

1. 确定最终生效的 planning root，而不是只看当前工作目录。
2. 同一 root 同时存在 `config.yaml` 与 `config.yml` 时，确认改的是优先的 `.yaml`。
3. 用代表性 change 运行 `openspec instructions <artifact-id> --change <change> --json`，确认 `context`/`rules` 是否出现。
4. 需要检查 operation guidance 或 `lifecycle` 时，分别查看 `instructions create` / `instructions apply` / `instructions archive` 与 `openspec lifecycle actions`；artifact `rules` 不会自动进入这些 operation。

代码仓库采用 config-only pointer 模式时，日常有两件配套能力直接可用：

- **在 pointer 仓库根目录运行 `openspec init` 安装技能**：`openspec init` 会**先解析并校验本地声明的 `store:`**（目标 store 必须已在本机注册且健康，否则 `init` 直接失败）。在代码仓库 root（子目录运行会被拒绝）执行 `openspec init --tools claude`，CLI 原样保留本地 `openspec/config.yaml`（含 `store:` 行），**不会**在本地创建 `openspec/specs/` 或 `openspec/changes/`（同时拒绝通过 `--language` 跨指针改写远端 store）。它只安装 AI 工具的 **skills**（无命令文件），默认安装 **`/openspec` 统一路由技能 + 6 个 core 工作流技能**（共 7 个 skills），默认写入本机 `global` 全局目录（`~/.agents/skills/` 及各工具全局目录）；若需写进当前代码仓库，显式加上 `--scope project`。
- **store-backed 场景下 apply 的编辑范围（`allowedEditRoots`）**：只要当前解析出的 root 是一个 store（无论通过 `--store`、`store:` pointer 还是 `defaultStore` 选中），且当前路径上存在通过 `store:` 声明**同一 store ID** 的 pointer 仓库，`openspec status --change <name> --json` 的 `actionContext.allowedEditRoots` 会同时列出 `[implementationRoot, storeRoot]`，提示实现代码落回该声明项目、跨其他仓库前先询问用户；若无法确定对应实现仓库，则仅含 `[storeRoot]` 并要求先向用户确认。

### MODIFIED delta：以 `planningHome.root` 定位 main spec

当 change 存放在 store 中时，当前 shell 所在的代码仓库与 main spec 所在的 planning root 往往不同，agent 必须以 `instructions` 返回的 `planningHome.root` 定位主 spec：

```text
错误：<当前工作目录>/openspec/specs/identity/session/spec.md
正确：<instructions JSON 的 planningHome.root>/openspec/specs/identity/session/spec.md
```

`<planningHome.root>` 是说明用占位符，不是可直接复制进 shell 的字面目录。排错时先读取 JSON：

```bash
openspec instructions specs --change add-session-expiry --store platform-api --json
```

然后依次核对四步：

1. `planningHome.root` 是否是预期 store checkout。
2. `changeRoot` 是否也位于该 planning home 的 `openspec/changes/` 下。
3. 用 JSON 中的真实 `planningHome.root` 拼出 `openspec/specs/<capability-path>/spec.md`。
4. 对 MODIFIED，先从该文件复制完整 requirement（含全部 scenarios），再编辑 delta。

例如 JSON 返回 `"planningHome":{"root":"/srv/stores/platform-api",...}`，目标路径就是：

```text
/srv/stores/platform-api/openspec/specs/identity/session/spec.md
```

不要回退到当前 repo 的 `./openspec/specs/...`，也不要因此声称 CLI 已自动选择了"相关" capability：root resolution 只回答**去哪个 OpenSpec root 读**，catalog/`list --specs`/`show` 与 change scope 仍负责回答**读哪份 spec**。

## 团队协作与目录边界

Store 只增加发现与只读引用层，不引入专门的跨仓库 schema，也不改变 change 的生命周期模型。在模式 B（本地规划 + `references:`）下，change 留在各自代码仓库内；在模式 A（外置规划 Store）下，change 住在 Store 仓库本身，两种模式都照常使用所属 planning root 配置的任意 schema（默认 `spec-driven`，也兼容自定义 schema）。

三类配置的共享归属严格分开：

| 类型 | 位置 | 共享范围 |
|---|---|---|
| 全局注册 | `<全局数据目录>/stores/registry.yaml` | 每台机器独立，不入 Git |
| 项目声明 | `openspec/config.yaml` 的 `references:` / `store:` | 提交到 Git，团队共享 |
| 个人视图 | `<全局数据目录>/worksets/worksets.yaml` | 纯本地，不共享 |

单仓库与 Store 两种模式的关键差异对照：

| | 单仓库 | 模式 A：外置规划 Store | 模式 B：本地规划 + `references:` |
|---|---|---|---|
| Schema | 默认 `spec-driven`（可自定义） | 所属 Store 配置的任意 schema | 各自仓库配置的任意 schema |
| Change 位置 | 当前仓库 `openspec/changes/` | Store 仓库 `openspec/changes/` | 当前仓库 `openspec/changes/` |
| Specs 位置 | 当前仓库 `openspec/specs/` | Store 仓库 `openspec/specs/` | 当前仓库 `openspec/specs/`（只读引用其他 Store） |
| `config.yaml` / `lifecycle:` | 当前仓库 | 仅 Store 自身生效（pointer 写 `lifecycle:` 直接报错） | 当前仓库 |
| 跨仓库上下文 | 无 | 视 Store 自身 `references:` 而定 | `references:` + `openspec context` + `instructions` 摘要索引 |

### 作用范围、限制与适用规模

使用前记住三条硬限制：

- Workset 是纯本地的，不支持团队共享。
- `store.yaml` 里的 `remote` 是可选字段，不保证 clone 可用性。
- 不提供 store 间的依赖解析。

| 场景 | 建议 |
|---|---|
| 单个仓库 | 不需要 store |
| 2–3 个关联仓库，某次 change 需要发现另一个 repo 的正式 spec | 注册 store + 配置 `references:`；先看索引，再按需读取 |
| 3+ 仓库且 specs 互有引用 | 用 store 做跨 repo **发现索引**；每个 repo 的 change、review、archive 仍各自进行 |

不要因为"仓库多"或"spec 多"自动启用 store。store 的收益来自已有 checkout 之间的明确引用；它不会减少本地 capability 的建模成本，也不会取代 catalog、impact matrix 或团队协作纪律。

> **只想在本机挪动单个目录位置？** 本地目录软链只适合单仓临时实验且官方不正式支持，跨仓共享请用 Store；软链边界详表见 [26](26-高级-治理边界与漂移维护.md)。

## 压缩结论

1. Store（beta）分两种模式：**模式 A（外置规划 Store）**把规划资产放在 Store 仓库，代码仓库仅持 pointer 或 `defaultStore`；**模式 B（本地规划 + `references:`）**保留本地 `openspec/`，只对上游 Store 建立只读发现与按需读取通道。两者都不是本地 spec 扩容方案或多仓事务协调层。
2. Root 解析严格按 **5 步顺序**执行（覆盖 `lifecycle actions`、`doctor`、`context`、`schemas` 等命令）：`--store <id>` → 最近合格 `openspec/`（本地规划优先，config-only `store:` 次之）→ 全局 `defaultStore` → 已注册 store 提示（绝不自动选中）→ 隐式 root / `no_openspec_root` 报错（`doctor`、`context`、`instructions create`、批量 `validate` 及无遗留 `project.md` 的 `list` 均禁隐式 root）。
3. `openspec context` 只报工作集与通用 `Fetch` 命令（`--code-workspace` 覆写需 `--force`）；`openspec instructions` 负责为可用 referenced store 实时组装 canonical `openspec/specs/` 的单行摘要索引（与 `context:` 共享 50 KB 预算，排除活跃 changes）。
4. `openspec doctor` 的 `store_remote_divergence` / `store_checkout_drift` 只检查当前 store-backed root（不逐个查 `references:`）；pointer 仓库里的 `references:` 触发 `pointer_declarations_inert` warning，而把 **`lifecycle:`** 写进 pointer 仓库则是 **fail-closed ERROR**，必须写在 Store 自身的 `openspec/config.yaml`。
5. config-only pointer 仓库可在根目录跑 `openspec init`（先校验已注册 store 健康，再安装 `/openspec` 路由 + 6 个 core skills，默认 `global`）；只要解析到 store 且当前路径存在同 ID pointer，`status --json` 的 `allowedEditRoots` 会给出 `[implementationRoot, storeRoot]`。
