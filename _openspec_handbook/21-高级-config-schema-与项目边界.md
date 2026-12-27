# 21 · 高级：Config、Schema 与项目边界

> 这一篇默认你已经理解了 `specs`、`changes`、artifact 和 delta spec，重点把 OpenSpec 里最容易混在一起的四类结构边界彻底切开。

---

## 这一层为什么容易乱

到了项目级配置与自定义工作流阶段，你会同时遇到几类“看起来都像约定”的对象：

- `openspec/specs/`
- `openspec/config.yaml`
- `openspec/schemas/<name>/schema.yaml`
- `openspec/changes/<name>/.openspec.yaml`
- `core` / `custom` profile

如果这些边界没分开，团队很快就会把项目纪律、工作流骨架、行为合同与单次迭代说明全揉成一个大杂烩。

---

## 先一句话钉死 4 个对象

![四大结构对象边界与 Schema / Preset 解析优先级链](figures/21-four-objects-and-preset-resolution.svg)

| 对象 | 它真正管什么 | 类比 |
|------|--------------|------|
| `openspec/specs/` | 项目当前已经成立的行为合同 | 代码库的“当前版本” |
| `openspec/config.yaml` | 项目级提示背景、规则、检查点动作与默认 schema | 项目的“README + 编码规范” |
| `openspec/schemas/<name>/schema.yaml` | change 的结构骨架、artifact DAG 与模板绑定 | 工作流的“模板定义” |
| `openspec/changes/<name>/.openspec.yaml` | 这次 change 最终绑定哪套 schema 与单次元数据 | 这次工作的“配置文件” |

整章最重要的一句话先钉在这里：

> **`config.yaml` 改的是提示层，`schema` 改的是结构层。**

---

## `config.yaml` 的职责边界

`openspec/config.yaml`（也兼容 `config.yml`，同目录并存时 `.yaml` 优先）只负责承载**稳定、跨 change、高价值**且读代码难以直接推断的项目级提示与检查点指令——例如业务领域边界、质量优先级、测试与回归基线、兼容性约束，以及按 artifact 或工作流阶段分流的团队纪律。

OpenSpec 共识别 **10 个顶层字段**，按边界分为四组：

| 分组 | 顶层字段 | 职责边界 |
|------|----------|----------|
| **工作流与提示注入**（日常手写） | `schema`、`context`、`rules`、`operations`、`lifecycle` | 默认 schema 选择、全局项目背景（50 KB 上限）、按 artifact ID 分流的结构化规则、Apply/Archive 轻量静态提示，以及绑定到 `create`/`apply`/`archive` 前后或 `custom.*` 的命名检查点动作 |
| **跨仓库 store 关联**（多仓可选） | `references`、`store` | `references` 声明只读引用的上游 store；`store` 仅在无本地 `specs/`/`changes/` 的 config-only 目录下作为规划 root 指针（详见 [24](24-高级-多仓协作.md)） |
| **跨项目配置复用**（多仓可选） | `presets` | 声明 link 哪些 preset（schema/context/rules/operations/lifecycle 的可版本化打包）；严格读取，写错即报错。详见 [24](24-高级-多仓协作.md) |
| **工具与技能投递偏好**（多由 CLI 维护） | `skillsScope`、`githubCopilot` | `skillsScope`（`project` / `global`）记录技能存放作用域（`init --scope project` 自动写回，pointer 仓与 `--tools none` 除外）；`githubCopilot.cloudAgent` 记录是否生成 GitHub Copilot 云端 coding-agent 文件 |

其中 `lifecycle:` 与 `presets:` 均采用**独立严格解析（fail-closed）**边界：弹性配置解析器不会静默放行它们的格式或键名错误。`lifecycle:` 写错时不会拖垮 `list`、`status`、`instructions <artifact>` 等普通命令，但在 `openspec lifecycle actions`、`openspec validate --all` 与 `openspec instructions create|apply|archive`（返回 `lifecycleError`）中直接报错；`presets:` 坏链则会在所有预装 preset 的命令（包括 `list`/`validate`/`archive`）中直接阻断。另外，仅声明 `store: <id>` 的 pointer-only 仓库**禁止在本地声明 `lifecycle:` 与 `presets:`**（分别报 `lifecycleError` 与 `preset_link_invalid`）——Store 自己的 `openspec/config.yaml` 是唯一权威，不做 repo + store 合并；其中 `openspec doctor` 目前仅对指针仓的 `references:` 报 `pointer_declarations_inert`，其余 `schema`/`context`/`rules` 会被静默忽略。

> **完整字段规格与写作指南**：10 个顶层字段的完整规格、宽严解析差异与避坑对照表统一维护在 [`_faq_on_digested/13/.../03-config-yaml-fields-reference.md`](../_faq_on_digested/13_how_to_design_maintain_config_yaml/03-config-yaml-fields-reference.md)；面向日常的「弱→强」写法与多场景可复制范本见 [23 · `config.yaml` 怎么写到真正好用](23-高级-config-yaml-怎么写到真正好用.md)；不确定某条约束该放哪一层先看 [22 · 项目级全局约束到底放哪](22-高级-项目级全局约束到底放哪.md)。

### `config.yaml` vs `schema`

| 维度 | `config.yaml` | `schema` |
|------|---------------|----------|
| **改的是什么层** | 提示层（告诉 AI 项目背景与检查点动作） | 结构层（定义 change 骨架与依赖图） |
| **典型内容** | 领域与质量重心、测试约定、artifact rules、operation guidance、lifecycle actions | artifact 种类、DAG 依赖关系、模板路径、apply 前置条件 |
| **影响范围** | 所有 change 的写作与执行质量 | change 的产物形态与推进顺序 |
| **修改频率** | 偶尔（项目栈或长期工程纪律演进时） | 很少（工作流阶段模型变化时） |
| **类比** | 项目的 README + 团队规范 | 项目的 Makefile 或构建流水线定义 |

### 不适合塞进 `config.yaml` 的内容

不要把下面五类东西硬塞进 `config.yaml`：

- 某一次 change 的临时说明或一次性任务
- 项目当前完整能力清单、完整 taxonomy 或 main spec 正文
- artifact 依赖关系与强制前置门禁
- 模板正文
- 宿主工具的底层入口配置

### capability catalog、AGENTS 与 `config.yaml` 的四层边界

当 main specs 变多后，常见误区是把所有 capability path、完整 Purpose 和 requirement 摘要塞进 `context`。这会在每次生成时注入一份会过期的“第二基线”，既浪费上下文，又和真正的 `specs/` 争夺权威。

正确分层如下：

| 内容 | 推荐位置 | 谁消费 | 不能替代什么 |
|------|----------|--------|--------------|
| 当前行为合同与 scenarios | `openspec/specs/<path>/spec.md` | 人、agent、archive | catalog 或 config 不是行为真相 |
| path、Purpose、关键词、边界的薄索引 | `openspec/specs/README.md` 或独立 catalog | Explore / Propose 的 discovery | 不复制完整 requirements |
| 命名约定、先查 catalog、何时可迁移 | `AGENTS.md` | 项目中的 agent 与 reviewer | 不替代 schema / validator |
| 跨全部 change 的短原则 | `config.yaml` 的 `context` / artifact `rules` | artifact 生成；operation guidance 另给 Apply / Archive | 不放全量 capability 列表 |

团队真正需要写进 `config.yaml` 的不是全量能力清单，而是“capability path 遵循 `AGENTS.md` 约定；main spec 是行为真相，catalog 只用于导航；结构迁移必须单独 rebaseline”这类长期稳定的原则。catalog 的最小格式与 discovery 流程详见 [26](26-高级-治理边界与漂移维护.md)。

---

## `schema` 与 `template` 的边界

`schema` 不是数据库 schema，也不只是文档模板。更准确地说，它是：

> **一次 change 应该长成什么样的工作流骨架。**

它定义了有哪些 artifact、各自生成什么文件、谁依赖谁、用哪个 template、配什么 instruction，以及 apply 追踪哪份文件。默认的 `spec-driven` schema 骨架如下（其中 capability 身份由 `specs/` 下的相对 path 决定，支持嵌套目录，详见 [26](26-高级-治理边界与漂移维护.md)）：

```yaml
artifacts:
  - id: proposal
    generates: proposal.md
    requires: []

  - id: specs
    generates: specs/**/*.md
    requires: [proposal]

  - id: design
    generates: design.md
    requires: [proposal]

  - id: tasks
    generates: tasks.md
    requires: [specs, design]
```

`schema` 说的不是“项目用 React 还是 Vue”，而是“这类 change 必须先有哪些产物，它们怎么依赖”。

`template` 则是**单个 artifact 的文本骨架**。比如 `spec-driven` 的 `proposal` template 只约束文档内部的标题骨架：

```markdown
# Proposal
## Why
## What Changes
## Capabilities
### New Capabilities
### Modified Capabilities
## Impact
```

而有没有 `proposal` 这个 artifact、它依赖谁、生成到哪里、关联哪份 template 与 instruction，全部由 `schema` 决定：

- **template** 是单份文档的写法骨架
- **schema** 是整套 change 的结构与依赖图定义

---

## `.openspec.yaml` 为什么关键

`openspec/changes/<name>/.openspec.yaml` 是单次 change 的元数据文件，把“本次工作包”与工作流骨架（或 `preset`）绑定在一起。官方白名单共 **8 个键**（另豁免顶层 `x-*` 扩展键）：

| 字段 | 必填 | 用途 |
|------|------|------|
| `schema` | 与 `preset` 二选一 | 本次 change 绑定到哪套工作流 schema（使用 preset 时**不写** `schema`） |
| `preset` | 与 `schema` 二选一 | 本次 change 绑定到项目已 link 的哪个 preset（schema 由该 preset 决定，避免 collection 升级后漂移） |
| `created` | 否 | 创建日期（`YYYY-MM-DD`） |
| `goal` | 否 | 一句话描述这次 change 的目标 |
| `affected_areas` | 否 | 涉及的代码区域列表 |
| `initiative` | 否 | 关联的 initiative（`{store, id}`） |
| `skip_specs` | 否 | 声明本次无 spec 级行为变更（纯重构/工具/文档），设为 `true` 时 validator 接受零 delta |
| `retire_capabilities` | 否 | 设为 `true` 时，允许 `REMOVED` 拿掉某 capability 的最后一个 requirement 后删除整个主 spec |
| `x-*` | 否 | **用户扩展键**：小写 `x-` 开头（如 `x-jiraKey`、`x-ticket`），值可为任意 YAML。OpenSpec 不读、不写、不校验、不报未知键，`validate --strict` 照常通过 |

### 扩展键边界

`x-` 前缀必须**小写**（`X-Tracker` 仍会被当作未知键告警），前缀后至少一个字符且不能含空白（裸 `x-` 或 `x- tracker` 均不合法）。扩展键只在**顶层**受豁免——`initiative:` 内部仍是严格 schema，多写未知键就会报错。

任何重写既有 `.openspec.yaml` 的脚本或 agent 都必须先从原始 YAML 合并保留既有的 `x-*` 键，否则按标准元数据 schema 重新序列化时会把未知扩展键静默裁掉。

### schema 与 preset 解析优先级

`.openspec.yaml` 最核心的作用是让单次 change 可以合法地偏离项目默认配置。对已有 change 解析 schema 时，CLI 按以下优先级回退：

```text
CLI 参数（--schema）
  → change 的 .openspec.yaml（若写 preset: 则从该 preset 取 schema；若写 schema: 则直接按名解析）
  → 项目 config.yaml（若 link 了 presets: 则默认取首个 preset；否则取 config.yaml 的 schema）
  → 硬编码默认（spec-driven）
```

不存在所谓“planning home 默认 schema”这一中间层——状态输出里的 `planningHome.defaultSchema` 仅用于展示摘要，从不参与 schema 解析，因此不存在项目 `config.yaml` 与 planning home 争抢优先级的问题。

创建新 change 时同样遵循该优先级：传 `--preset <name>` 或项目已 link `presets:`（且未显式传 `--schema`）时，CLI 会在 `.openspec.yaml` 写入 `preset: <name>`（而非 `schema:`）；否则写入 `schema: <name>`。钉住后即使修改了项目默认配置，也不会悄悄改变已有 change 的绑定对象。

此外，当当前 schema 根本不产生 `specs` artifact 时，`openspec new change` 会在 `.openspec.yaml` 中自动写入：

```yaml
schema: docs-only
skip_specs: true
```

CLI 会将 `./specs/`、`specs/` 以及 Windows 路径分隔符归一后再判断，因此自定义无 specs schema 的作者不必为了通过 validator 伪造一个 specs artifact，也不必手工补写 marker。反过来，若 schema 包含 specs 输出而本次 change 确实无行为变化，仍应由作者显式声明 `skip_specs: true`；有真实行为变化时则绝不能借此绕过 delta spec。

---

## `profile` 与 `schema` 的边界

`profile` 和 `schema` 是完全正交的两个维度：

- **`profile` 管入口多少**：决定你安装了哪些工作流技能（skills）。只要 profile 非空，CLI 都会自动附带统一入口路由技能 `/openspec`（`/openspec` 本身不在 `openspec config profile` 的可选项中）：
  - `core`：6 个核心工作流技能（`propose` / `explore` / `apply` / `update` / `sync` / `archive`）+ `/openspec` 路由技能 = **7 个技能**。
  - `custom`：从全部 12 个工作流技能中自选（可额外启用 `new` / `continue` / `ff` / `verify` / `bulk-archive` / `onboard` 等）+ `/openspec` 路由技能，最多 **13 个技能**。
- **`schema` 管 change 长相**：决定一次 change 内部有哪些 artifact、模板以及依赖关系。

打个比方：**`profile` 像“工具箱里放了哪些工具”，`schema` 像“用这些工具产出的工件长什么形状”。**

当配置 `custom` profile 时，CLI 会自动展开工作流依赖：若勾选了 `archive` 或 `bulk-archive` 却漏选 `sync`，CLI 会在第一个依赖它的 workflow 之前自动插入 `sync`；如果列表里已有 `sync`，则既不重复也不重排。例如 `[verify, archive]` 会解析为 `[verify, sync, archive]`，既不会把 `custom` 降级成 `core`，也不会附带塞进其他核心工作流。

**切换 `profile` 时的实操注意**：

- 切换 `profile` 后，需要运行 `openspec update` 按当前作用域刷新技能目录（默认 `global` 刷新 `~/.agents/skills/` 及各工具全局目录；`project` 刷新仓库内 `.agents/skills/` 及各工具链接）。在保留了项目级本地技能的仓库内运行 `openspec update` 时，它只会严格更新该仓库的项目技能、**绝不触碰本机全局技能**；要刷新全局技能，需在该仓库目录之外运行 `openspec update`。
- 从 `custom` 切回 `core` 会删除新 profile 不再包含的额外技能目录；使用 `project` 作用域提交技能的仓库，建议切换前先保持工作区干净。

---

## 这一层最重要的边界判断力

到了高级阶段，比背诵字段更重要的是这五个边界锚点：

### 什么时候改 `config.yaml`

当你想补充**跨所有 change 稳定生效的项目背景、单类 artifact 写作/审查规则、Apply/Archive 轻量静态提示或默认 schema 选择**时，改 `config.yaml`。

### 什么时候配 `lifecycle:`

当你需要把**命名、有序的 agent 动作**绑定到 `create`、`apply` 或 `archive` 的 `before` / `completed`（或 `custom.*`）检查点，并且要求明确区分 `suggest`（先向用户确认再做）与 `auto`（在常规工具权限内直接执行），同时希望享受 fail-closed 严格校验、防止配置静默失效时，配 `lifecycle:`。如果只是不区分前后时机、无交互确认节奏的静态提醒，留在 `operations.{apply,archive}.guidance` 即可；如果必须不可绕过，交给测试、lint 或 CI。

### 什么时候动 `schema`

当你要改变 **artifact 的增删、DAG 依赖关系、apply 前置条件，或模板与 instruction 的组织结构**（例如强制所有 change 必须先产出 `risk.md` 才能进入 `design`）时，才去定制 `schema`。

### 什么时候换 `profile`

当你觉得当前安装的斜杠命令技能太少（例如需要 `verify`、`ff`、`bulk-archive`）或太多想精简入口，但不想改变 change 内部产出物骨架时，调整 `profile` 并运行 `openspec update`。

### 什么时候用 `store`

当你处于多仓库场景，需要让当前仓库发现另一个**已 checkout**仓库的正式 specs，或把规划目录独立托管在外部 Store 时，才需要引入 store：

- `openspec store register` 全局注册仓库 checkout
- `openspec/config.yaml` 的 `references:` 声明跨仓只读引用（或 config-only 指针目录用 `store:` 指向外部规划 root）
- `openspec context` 查看当前 working set（默认纯查询，只有显式传入 `--code-workspace` 才写 workspace 文件）

store 不改变 change 生命周期：一个 change 既可落在本地仓库，也可直接落在已注册的独立 Store 中，并按其 `.openspec.yaml` 与所在规划 root 的 `config.yaml` 解析 schema。它不是单仓库 specs 变多后的默认解法——单仓库规模治理请先看 [26](26-高级-治理边界与漂移维护.md)，跨仓库协同详解见 [24](24-高级-多仓协作.md)。

---

## 压缩结论

1. **`config.yaml` 管提示层与检查点动作，`schema` 管结构骨架**——改前者补项目常识与节奏，改后者改工作流形态。
2. **`.openspec.yaml` 是 change 级绑定点**，共 8 个白名单键（`schema` 与 `preset` 二选一必填，另支持顶层 `x-*` 扩展键），并按 `--schema` → `.openspec.yaml`（`preset:` / `schema:`）→ `config.yaml`（默认 preset / `schema`）→ `spec-driven` 解析。
3. **`profile` 管入口多少，`schema` 管 change 长相**——两个正交维度，互不干扰。
4. **`specs/` 是行为真相，`specs/README.md` 是薄导航，`AGENTS.md` 是协作纪律，`config.yaml` 是稳定原则**——绝不把全量 specs 抄进 `context`。
5. **`store` 只解决跨仓库引用与外部规划 root**，单仓库治理不需要为此引入额外复杂度。
