# 23 · 高级：`config.yaml` 怎么写到真正好用

> 到了这一步，问题已经不是“全局约束该放哪”，而是更现实的一层：
> **就算我知道它们该放进 `openspec/config.yaml`，到底该怎么写，才不会写成一堆“正确但无用”的空话？**

> **配置路由速记**：`context` 进入所有 artifact instructions 与 Create / Apply / Archive；`rules.<artifact>` 只进入同名 artifact；Apply / Archive 专属的短稳定提示写进 `operations.{apply,archive}.guidance`；需要在 `create` / `apply` / `archive` 前后按序触发的命名检查点动作写进 `lifecycle.{actions,triggers}`。`openspec init --language` 只是创建新 config 时写入语言 `context` 的快捷入口。

本章聚焦 **`openspec/config.yaml` 的写法心法（弱→强改写）、5 类消费者路由、可复制 YAML 范本与验证闭环**；10 个顶层字段的解析器宽严差异、边界值与易错对照参考卡统一维护在 [`_faq_on_digested/13` · `config.yaml` 顶级字段全览与写法指南](../_faq_on_digested/13_how_to_design_maintain_config_yaml/03-config-yaml-fields-reference.md)；若还不确定某条信息是否该进入项目层，先看 [22 · 项目级全局约束到底放哪](22-高级-项目级全局约束到底放哪.md)。

---

## 为什么大多数 `config.yaml` 写了等于没写

很多团队第一次写 `openspec/config.yaml`，容易掉进两种极端：

- **写得太少**：只放一行 `schema: spec-driven`，不算错，但没有给项目提供任何工程约束。
- **写得太空**：在 `rules` 里堆满 `Keep code clean`、`Follow best practices`、`Write good tests`——谁都不会反对，但谁也不知道具体怎么判断，AI 也无法据此做出稳定取舍。

真正好用的 `config.yaml` 不是产品需求文档，也不是口号板，而是**项目级长期背景、工程宪法与工作流检查点清单**。动笔前最该问的不是“还有什么能往里塞”，而是：**哪些信息长期稳定地写在这里，会显著提高后续所有 change 的质量？**

一份高信号 `config.yaml` 通常同时具备三个特征：

| 特征 | 核心含义 | 正例 | 反例（不该进 `config.yaml`） |
|------|----------|------|------------------------------|
| **高杠杆** | 写进去一次，持续约束后续大量 change | 目录按能力域组织；用户可见行为变更补 unhappy path | 只对单个 change 有意义的临时要求 |
| **可判断** | 有作用对象、触发条件与判断方向 | “审批相关改动必须守住授权回归覆盖” | “要有完善测试”“注意代码质量” |
| **长期稳定** | 跨多个 change 长期成立 | 模块边界纪律、向后兼容原则、审计底线 | “这次加一个异步 worker”“这次补 3 个集成测试” |

---

## 五层骨架、10 个顶层字段与 5 类消费者路由

大多数项目都可以从这套五层分工清晰的标准骨架起步：

```yaml
schema: spec-driven

context: |
  Project: BuildFlow
  Domain: Construction work inspection request and approval platform
  Priority: correctness of approval decisions, auditability of critical actions

rules:
  proposal:
    - Identify authorization and rollout risks before drafting specs.
  specs:
    - Include happy-path and unhappy-path scenarios for user-visible behavior.
  design:
    - Explain database migration and rollback risks when schema changes.

operations:
  apply:
    guidance:
      - Run the relevant checks before marking a task complete.
  archive:
    guidance:
      - Confirm required release evidence before archive.

lifecycle:
  actions:
    check-approval-scope:
      title: 核查审批与审计边界
      instructions: |
        Verify whether the change touches approval transitions or audit logs before editing code.
  triggers:
    - on: change.apply.before
      action: check-approval-scope
      mode: auto
```

五层各司其职：`schema` 管默认 change 骨架，`context` 管全局背景，`rules` 管单个 artifact 的长期写作/审查纪律，`operations` 管 Apply/Archive 轻量静态提示，`lifecycle` 管带前后检查点与执行节奏的命名动作。

> **注意 `rules` 的格式**：`rules` 必须是按 artifact ID 分类的结构化对象。若写成纯文本或数组，CLI 不会崩溃，而是静默忽略并在 stderr 输出 `Invalid 'rules' field in config (must be object)` 告警——配置看着写进去了，实际一条也没注入。

### `openspec/config.yaml` 全部 10 个顶层字段总表

CLI 探测配置文件时严格按 **`openspec/config.yaml` > `openspec/config.yml`** 优先级（同目录并存时只读 `.yaml`）。OpenSpec 共识别以下 **10 个顶层字段**：

| 字段 | 类型 | 必填 | 消费者、边界与上限 |
|------|------|------|--------------------|
| `schema` | `string` | 推荐（缺省回退 `spec-driven`） | 新建或解析未显式指定 schema 的 change 时用作项目默认工作流名 |
| `context` | `string` | 否 | 注入每个 artifact 生成指令及 `instructions create` / `apply` / `archive`；文本输出包裹在 `<project_context>...</project_context>`（artifact）或 `### Project Context`（operation）中，`--json` 直接返回字符串。**硬上限 50 KB**（与 `references` 索引共享额度；`context` 超限会整段丢弃并告警） |
| `rules` | `Record<artifactId, string[]>` | 否 | 按 artifact ID 精确分流，仅注入同名 artifact 的生成指令（文本模式包裹在 `<rules>` 中）；所有可用 schema 都不认识的 key 会告警 |
| `operations` | `{ apply?: { guidance?: string[] }, archive?: { guidance?: string[] } }` | 否 | 仅支持 `apply` 与 `archive`，各自的 `guidance` 分别注入 `instructions apply` 与 `instructions archive`（`instructions create` 没有 `operationGuidance`） |
| `lifecycle` | `{ actions?: Record<kebabId, { title?, description?, instructions }>, triggers?: Array<{ on, action, mode }> }` | 否 | 由独立严格解析器读取，按检查点注入 `instructions create` / `apply` / `archive`（`/openspec-verify-change` 显式忽略），由 `openspec lifecycle actions` 与 `openspec validate --all` 严格校验；pointer-only 仓库禁止本地声明 |
| `references` | `Array<string \| { id: string, remote?: string }>` | 否 | 声明跨仓库只读引用的已注册 store ID（及可选克隆源 `remote`），供 `openspec context`、`doctor` 与 `instructions <artifact>` / `instructions apply` 组装引用索引（`instructions create` 与 `instructions archive` 不返回 `references`，详见 [24](24-高级-多仓协作.md)） |
| `store` | `string \| { id: string, checkout?: 'shared' \| 'dedicated' }` | 否 | 仅当本地 `openspec/` 是不含 `specs/`、`changes/` 的 config-only 指针目录时，指向外部已注册 store（支持 `checkout: dedicated` 为每个 worktree 绑定独立 checkout）；本地已有规划目录时忽略并告警（详见 [24](24-高级-多仓协作.md)） |
| `presets` | `Array<{ repo, sha, use } \| { path, use }>` | 否 | 声明 link 哪些 preset collection。**严格读取**：结构/URL/sha/路径任一不合法即报错，不像其它字段那样「警告并丢弃」；pointer-only 仓同样禁止本地声明，且值无法来自 preset 自身（preset 不能 link preset）。详见 [24](24-高级-多仓协作.md) |
| `githubCopilot` | `{ cloudAgent?: boolean }` | 否 | 记录是否生成 GitHub Copilot 云端 coding-agent 工作流与 agent 文件（需配合仓库内 `project` 技能作用域） |
| `skillsScope` | `'project' \| 'global'` | 否 | 记录本项目 skills 存放作用域；在真实规划仓运行 `openspec init --scope project`（且安装至少一个工具、非 pointer-only 的 `integrationsOnly` 场景）时自动写入 `skillsScope: project`，fresh checkout 即使尚无技能文件也会被 `init` 与 `update` 共同识别，不再重复询问 |

> **语法损坏时的 CI 硬门禁**：普通命令（如 `list`、`status`、`instructions`）遇到不可读或 YAML 语法损坏的 `config.yaml` 时只打警告并忽略该文件继续运行；但 **`openspec validate` 会直接以退出码 `1` 失败**（`--json` 诊断码为 `unreadable_config` 或 `unparseable_config`），防止配置写坏导致全部规则静默失效却在 CI 里绿灯放行。
>
> **逐字段完整规格与例子**：10 个顶级字段的三大解析器宽严差异、逐字段最小 YAML / 易错对照、3 张路由与合并 SVG 图解及 3 份组合范本，统一维护在 [`../_faq_on_digested/13_how_to_design_maintain_config_yaml/03-config-yaml-fields-reference.md`](../_faq_on_digested/13_how_to_design_maintain_config_yaml/03-config-yaml-fields-reference.md)。

### 5 类消费者路由图与对照表

`config.yaml` 不是所有阶段共享的万能 prompt；把正确内容放进错误 consumer，效果等价于没写。

![config.yaml 10 顶层字段与 5 消费者路由](figures/23-config-injection-map.svg)

| 阶段 / 消费者 | 自动拿到什么 | 关键边界 |
|---------------|--------------|----------|
| **Explore** | 探索阶段直接读取生效 root 的 `openspec/config.yaml`（`context` 与 `rules`）；确认 capture 新 change 时调用 `instructions create` 与 `instructions <artifact>` | 没有 `operations.explore`；复杂探索步骤放 workflow skill、`AGENTS.md` 或 playbook |
| **Create**（`instructions create`） | `context` + `root` + `lifecycle`（`change.create.before` / `change.create.completed`）或 `lifecycleError` | **没有 `operationGuidance`，也不返回 `references`**；供 `new` / `propose` / `explore`（确认 capture 时）/ `ff` / `onboard` 在建 change 前后消费，建单时可通过 `--preset <name>` 绑定共享 preset |
| **Artifact 生成**（`proposal` / `specs` / `design` / `tasks`） | `context` + 当前 artifact ID 的 `rules` + schema 依赖 artifacts + 跨仓 `references` 摘要索引 | rule key 必须是当前 schema 的真实 artifact ID，不会收到 `operations` 或 `lifecycle` |
| **Apply**（`instructions apply`） | `context` + `operations.apply.guidance` + `lifecycle`（`change.apply.before` / `change.apply.completed`）+ 当前落盘 `contextFiles` + 跨仓 `references` 摘要索引 | 不会收到 `rules.tasks` 等 artifact rules；**`/openspec-verify-change` 虽会调用 `instructions apply` 读取规划上下文，但显式忽略 `lifecycle` 与 `lifecycleError`** |
| **Archive**（`instructions archive`） | `changeName` + 可选 `preset` + `context` + `operations.archive.guidance` + `root` + `lifecycle`（`change.archive.before` / `change.archive.completed`）或 `lifecycleError` | **不返回 `references`、task 清单或 delta 内容**（这些由技能另通过 `status --json` 与 `instructions apply --json` 获取）；也不返回 artifact rules，但 `/openspec-archive-change` 在内联运行 `openspec-sync-specs` 同步主 spec 时，会主动拉一次 `openspec instructions specs --change <name> --json` 仅用其中的 `rules.specs` 约束合并结果；AI agent 应优先走 `/openspec-archive-change` 而非处于维护模式的 CLI 确定性合并 |

不要生造 `operations.explore`、`apply_rules`、`stage_context` 或顶层 `guidance`——解析器不会把它们变成运行时能力。

---

## `context` 到底该怎么写

`context` 最常见的问题不是少，而是乱。很多人会把 `context` 写成产品 PRD 摘要、当前 sprint 的临时目标，或一堆频繁变动的实现细节——这些都不适合长期注入每一次工作流。

`context` 真正适合装的是**无法直接从代码推导出的长期稳定约束**：项目定位、核心领域、最看重的质量属性、兼容性/审计性/可靠性底线，以及输出语言约定。**不要把 agent 读一眼 `package.json` 或代码树就能确认的常规技术栈清单、完整 README 或架构文档塞进 `context`**——那些事实只会消耗 50 KB 预算，不增加判断力。

### 弱 `context` vs 强 `context`

弱写法太空，提供不了任何判断锚点：

```yaml
context: |
  This project is a web app.
```

强写法用 9 行就把项目领域、质量重心和兼容底线交代清楚：

```yaml
context: |
  Project: BuildFlow
  Domain: Construction work inspection request and approval platform
  Quality priorities:
  - correctness of approval decisions
  - auditability of critical actions
  - maintainable domain boundaries
  Compatibility:
  - avoid breaking existing public APIs once published
```

这段背景会同时塑造后续的 `specs`、`design` 和 `tasks`：这是高审计审批系统而非一次性活动页，因此权限正确性、审计留痕和模块边界天然享有更高权重。

### `context` 不是 capability 总目录

项目积累几十份 main specs 后，不要把所有 capability path、摘要和依赖关系抄进 `context`——nested path 不会因此自动检索，反而会制造一份很快过期的“第二基线”。正确三层分离如下：

```text
config.context = 跨所有 change 的短原则（兼容性、安全、path 稳定性）
catalog        = path + Purpose + keywords 的薄导航表（如 openspec/specs/README.md）
main spec      = 完整 requirements / scenarios，唯一行为真相
```

因此 `context` 只需写稳定原则，引导 agent 在 propose 前按需查阅 catalog：

```yaml
context: |
  Capability paths follow the project convention in AGENTS.
  Treat a capability path as stable identity; structural migrations require an explicit rebaseline.
  Main specs are the behavior source of truth. The catalog is navigation only.
```

### 多语言：greenfield 用 flag，brownfield 手改 `context`

本节是手册中多语言配置的单一事实源，做法只取决于 `openspec/config.yaml` 是否已经存在：

| 项目状态 | 做法 | 原因 |
|----------|------|------|
| 尚无 `openspec/config.yaml` | `openspec init --language "Portuguese (pt-BR)"` | CLI 创建 config 并写入标准三行语言 `context` |
| 已有 config，尚未写语言约束 | 手工合并进现有 `context: \|` | `--language` 会拒绝覆盖已有文件，避免丢掉原有项目背景 |
| 已有完全相同的三行语言 `context` | 可重复运行 init，不会改写内容 | 已满足同一语言种子 |
| 想把结构 heading 或 `SHALL`/`MUST` 也翻译 | 不要这样做 | 正文可本地化，但 parser 契约词必须保持英文 |

greenfield 初始化命令及生成的 `config.yaml`：

```bash
openspec init --tools none --language "Portuguese (pt-BR)"
```

```yaml
schema: spec-driven
context: |
  Language: Portuguese (pt-BR)
  All artifacts must be written in Portuguese (pt-BR).
  Keep OpenSpec structural headings and SHALL/MUST keywords in English.
```

brownfield 项目保留既有背景，直接把三行语言约定并入 `context`：

```yaml
schema: spec-driven
context: |
  Project: BuildFlow
  Domain: Construction work inspection request and approval platform
  Language: 简体中文
  All artifacts must be written in 简体中文.
  Keep OpenSpec structural headings and SHALL/MUST keywords in English.
```

合法的本地化 delta spec 保持英文结构标题与 `SHALL`/`MUST`、中文业务描述：

```markdown
## ADDED Requirements

### Requirement: 导出任务
系统 SHALL 允许有权限的用户导出当前筛选结果。

#### Scenario: 导出当前筛选结果
- **WHEN** 用户点击导出
- **THEN** 系统返回与筛选条件一致的 CSV
```

`--language` 的值会先做 trim，空值、多行、控制字符或双向/不可见格式字符都会直接报错，序列化后的总长度同样受 50 KB 上限约束。该 flag 不会翻译已有 artifacts，也不修改 schema/template，只把语言提示写入新 config 供后续 instructions consumer 传递。

---

## `rules` 到底该怎么写

`rules` 最容易沦为口号墙。写好它的关键只有一条：**把“抽象正确”改写成“有对象、有条件、有方向的可执行约束”。**

### 弱规则 vs 强规则

弱规则没有作用对象和判断方向：

```yaml
rules:
  proposal:
    - Write clean code
  specs:
    - Test carefully
  tasks:
    - Avoid bugs
```

强规则把目录边界、spec 同步、TDD 与回归底线直接落到具体 artifact 上：

```yaml
rules:
  design:
    - Keep code organized by domain capability first, not by technical layer only
    - Do not bypass published domain interfaces with cross-module internal imports
  specs:
    - Reflect new user-visible behavior in OpenSpec artifacts before or during implementation
  tasks:
    - Core approval logic should be developed test-first when feasible
    - Approval-related changes must preserve authorization regression coverage
```

针对 capability discovery，还可以加上两条高杠杆规则：

```yaml
rules:
  proposal:
    - Classify every affected capability as New or Modified and record discovery evidence.
  specs:
    - Use the exact capability path declared in the proposal.
    - Do not create a near-duplicate capability without checking the catalog and existing main specs.
```

再次强调边界：artifact rules 只注入同名 artifact 生成阶段，**Apply 不会重新收到 `rules.tasks`**；Apply / Archive 的稳定检查放 `operations.{apply,archive}.guidance` 或 `lifecycle:`，不可绕过的红线交给测试和 CI。

### 条件化知识不要靠长 `context` 猜，先在 `proposal` 留一张 Context Card

风险等级、合规 policy、runtime owner 或跨域影响往往只命中部分 change。把所有条件规则塞进 `context` 会拖累不相关的 change；只写一句短 rule 又容易让后续阶段漏掉关键结论。

正确做法是在 `rules.proposal` 里要求**先分类并留痕**，把本次命中的上下文沉淀为 `proposal.md` 里的一张 Context Card：

```markdown
## Change Context Card

- Change class: <domain / risk class>
- Affected capabilities and authority owners: ...
- Applicable policies / canonical sources read: ...
- Excluded domains and why: ...
- Required verification evidence: ...
```

随后沿着 DAG 逐层落地：`specs` 与 `design` 直接读取 `proposal`，分别将行为合同、技术 owner、风险和证据要求写实；`tasks` 只直接读取 `specs` 与 `design`，因此必须把要执行的分类结论具体化到这两份文档中，不要指望 Context Card 自动穿透 DAG。Apply 最终直接读取已落盘 artifacts，比反复从全局 `context` 猜测可靠得多。如果团队要求每个 change 必带这张卡片，写进 proposal template；若需要独立审批状态或新增依赖节点，再升级为自定义 schema artifact。

### 极易踩中的 YAML 语法坑：未加引号的 `": "`

写 `rules:` 时最隐蔽的坑，是在列表项里写了带冒号加空格（`": "`）的句子却忘了加引号：

```yaml
# ❌ 错误：YAML 会把第 0 项解析成 mapping { Note: "must pass tests" }，而不是字符串
rules:
  tasks:
    - Note: must pass tests
    - Approval-related changes must preserve authorization regression coverage
```

因为解析器对单个 artifact 的规则数组做严格字符串数组校验，**只要其中有一条被 YAML 解析成 mapping，整个 `rules.tasks` 的全部规则都会被整组丢弃**！CLI 会在 stderr 打印带具体下标的精准告警：

```text
Rules for 'tasks' must be an array of strings, ignoring this artifact's rules. rules.tasks[0] is a mapping — an unquoted ": " makes YAML read the item as a key/value pair; quote the whole scalar to keep it a string.
```

修法非常简单——把整条标量用引号包起来即可：

```yaml
# ✅ 正确：整条标量加引号，YAML 按纯字符串解析
rules:
  tasks:
    - "Note: must pass tests"
    - Approval-related changes must preserve authorization regression coverage
```

### 把“空规则”改写成“强规则”的 3 个公式与 4 个小类

遇到泛泛口号时，直接套用下面三种句式改写：

- `Changes affecting <对象> must <约束>.`
- `Do not <危险行为> unless <例外条件>.`
- `Keep <结构对象> organized by <组织原则>.`

| 弱规则（口号） | 强规则（可判断约束） | 强在哪里 |
|----------------|----------------------|----------|
| `Write good tests` | `Changes affecting approval decisions must preserve authorization regression coverage.` | 明确作用对象（审批决策）与具体要求（授权回归） |
| `Keep code clean` | `Keep code grouped by domain capability first, and avoid cross-module imports that bypass published interfaces.` | 把“clean”落地为可审查的目录与 import 边界 |
| `Document changes properly` | `New user-visible behavior should be reflected in OpenSpec artifacts before or during implementation.` | 明确文档对象（OpenSpec artifacts）与触发时机 |
| `Avoid breaking things` | `Public API behavior must remain backward compatible unless the change explicitly documents and approves a breaking contract update.` | 指明保护对象（public API）与例外审批条件 |

组织大量规则时，建议在脑中按四个小类核查覆盖面，避免遗漏或重复：

1. **结构类**（`design`）：目录组织、模块边界、import 纪律。
2. **artifact 类**（`proposal` / `specs` / `design`）：用户可见行为进 spec、补 unhappy path、说明迁移与回滚风险。
3. **测试类**（`tasks`）：核心域 test-first、高风险域回归底线。
4. **风险类**（`proposal` / `specs` / `tasks`）：禁止静默改行为、禁止绕过授权、审计记录 append-only。

---

## 弱配置 vs 强配置：BuildFlow 完整对照

这一组对照最直观地展示了同样是 `spec-driven`，空泛配置与可落地配置的差距。

### 弱配置

```yaml
schema: spec-driven

context: |
  TypeScript project

rules:
  proposal:
    - Keep code clean
  specs:
    - Write tests
  design:
    - Follow best practices
```

问题一目了然：`context` 只有两个词，`rules` 全是口号，看不出项目领域、风险重心、模块边界或测试底线。

### 强配置（BuildFlow 基准范本）

```yaml
schema: spec-driven

context: |
  Project: BuildFlow
  Domain: Construction work inspection request and approval platform
  Quality priorities:
  - correctness of approval decisions
  - auditability of critical actions
  - maintainable domain boundaries
  Compatibility:
  - avoid breaking existing public APIs once published

rules:
  proposal:
    - Identify authorization checks, audit evidence, and user-visible behavior changes requiring approval before archive.
    - Prefer additive changes over hidden behavioral rewrites.
  specs:
    - New user-visible behavior should be reflected in OpenSpec artifacts before or during implementation
    - Changes affecting role-sensitive behavior should include explicit happy-path and unhappy-path scenarios in specs
  design:
    - Keep code organized by domain capability first; shared UI belongs in src/ui/
    - Avoid cross-module imports that bypass published domain interfaces
    - Explain migration or rollout risks when behavior changes existing workflows
  tasks:
    - Core approval logic should be developed test-first when feasible
    - Approval-related changes must preserve authorization regression coverage
    - Notification-related changes must verify decision-triggered notification flow
    - Audit-related changes must verify append-only lifecycle events are still emitted

operations:
  apply:
    guidance:
      - Run targeted domain and authorization checks before marking tasks complete.
  archive:
    guidance:
      - Confirm migration, rollback, and audit verification evidence before archive.
```

这份配置之所以强，不在于字数多，而在于**每一行都能在真实评审与生成中改变判断**：领域定位、结构边界、artifact 质量门槛、测试回归重点和 Apply/Archive 操作提醒全部各归其位。

---

## `context` 和 `rules` 最常见的 6 个坏味道

1. **太像 PRD**：往 `context` 里写用户画像、季度 OKR、详细功能清单——这些属于 `proposal.md` 或 `specs/`。
2. **太像标语**：写满 `be professional`、`write maintainable code`、`focus on quality`——毫无判断力。
3. **太像一次性任务**：把 `add three tests for export`、`implement queue worker` 写进全局配置——这些属于单次 change 的 `tasks.md` / `design.md`。
4. **太像 capability 清单**：在 `config.yaml` 里罗列 `system supports approval / notifications`——系统当前行为合同属于 `specs/`。
5. **太像 schema 说明**：在 `rules` 里写 `every change must include proposal/specs/design/tasks`——产物结构与依赖属于 `schemas/`。
6. **太长但信息密度极低**：写满 80 行却充斥“尽量、注意、保持、认真、合理”这类无判断力的修饰词——`config.yaml` 越能帮助判断越强，不是越长越强。

---

## `lifecycle` 到底怎么写（工作流检查点动作）

如果某条团队纪律需要**绑定到具体工作流检查点**（创建前/后、实施前/后、归档前/后），并要求按声明顺序执行、明确区分“先征求用户确认（`suggest`）”还是“在常规权限内直接执行（`auto`）”，就写进 `lifecycle:`。

### 一份可直接复制的 BuildFlow `lifecycle:` 配置

```yaml
lifecycle:
  actions:
    link-project-ticket:
      title: 关联 BuildFlow 工单
      description: 在建好 change 目录后，询问是否把本次 change 关联到对应工程工单。
      instructions: |
        Ask the user for the BuildFlow ticket ID if not already provided.
        Record it in the change's .openspec.yaml under an `x-ticket` key without dropping existing keys.
    check-approval-scope:
      title: 核查审批与审计边界
      description: 实施代码前确认审批权限与审计事件要求已对齐。
      instructions: |
        Before editing code, verify whether the change touches approval transitions or audit logs.
        If so, confirm the affected authorization checks and append-only audit tests are listed in tasks.md.
    draft-release-note:
      title: 起草发布变更摘要
      description: 归档完成后整理面向项目经理与监理的简短变更说明。
      instructions: |
        Summarize the archived user-visible changes in 3-5 bullet points for the BuildFlow release log.
    security-signoff-check:
      title: 安全评审复核（自定义 hook 示例）
      description: 供外部编排器或自定义技能在安全评审节点查询。
      instructions: |
        Verify threat-model checklist items and attach sign-off notes before release.

  triggers:
    - on: change.create.completed
      action: link-project-ticket
      mode: suggest
    - on: change.apply.before
      action: check-approval-scope
      mode: auto
    - on: change.archive.completed
      action: draft-release-note
      mode: suggest
    - on: custom.security-review.completed
      action: security-signoff-check
      mode: suggest
```

**字段要点**：

- `actions.<kebab-id>`：键名必须是 kebab-case（如 `check-approval-scope`）。`instructions` 为必填非空字符串；`title`（缺省回退为动作 ID）与 `description` 为可选非空字符串。
- `triggers[]`：按列表顺序生效。每条必须包含 `on`（hook 名）、`action`（引用 `actions` 中已定义的 ID）、`mode`（仅支持 `suggest` 或 `auto`）。
- **`custom.*` 自定义 hook**：`on` 除 6 个内置 hook 外，还支持 `custom.<segment>(.<segment>)*`（每段均为 kebab-case，如 `custom.security-review.completed`）。内置技能不会自动调用 `custom.*`，但外部编排器或自定义技能可通过 `openspec lifecycle actions --at custom.security-review.completed --json` 按需查询。

### 四路分流表：别把 `lifecycle` 和其他三层写串

| 字段 | 谁消费 / 消费时机 | 区分前后检查点与交互模式？ | 最适合写什么 | 边界提醒 |
|------|-------------------|----------------------------|--------------|----------|
| `context` | 所有 artifact instructions + `create` / `apply` / `archive` | 否（始终注入） | 技术栈、领域背景、质量重心、语言要求 | 上限 50 KB；不放临时任务或全量 spec 列表 |
| `rules.<artifact>` | 仅同名 artifact 的 `instructions <artifact>` | 否（按 artifact ID 静态分流） | 单类文档的写作与审查约束（如 `rules.specs` 要求 unhappy path） | `apply` 不收 `rules.tasks`；未加引号的 `": "` 会丢弃整组 rules |
| `operations.{apply,archive}.guidance` | `instructions apply` / `instructions archive` | 否（轻量静态提示） | 实施或归档时的简短通用提醒（如“标完成前跑相关测试”） | 仅支持 `apply` 与 `archive`，**不支持 `create` 或 `explore`** |
| `lifecycle.{actions,triggers}` | `instructions create` / `apply` / `archive`（`verify` 显式忽略） | **是**（`before` / `completed` + 顺序 + `suggest` / `auto`） | 需在特定节点按序执行的命名动作（建单后关联工单、实施前核查边界、归档后起草摘要） | 仍属 prompt 级 agent 指导，CLI 从不跑脚本；硬红线仍归 tests / lint / CI |

### 精确检查点时机与执行边界

6 个内置检查点分别为 `change.create.before`、`change.create.completed`、`change.apply.before`、`change.apply.completed`、`change.archive.before`、`change.archive.completed`。落地时务必记住六条精确契约：

1. **`change.create.completed` 发生在规划文档落盘之前**：它在 `openspec new change` 成功后立刻触发一次，此时**还没有写入任何 planning artifact**；如果用户在继续一个既有 change，则 `change.create.before` 与 `change.create.completed` 都会被跳过。
2. **`apply` 的状态分流与单任务重跑例外**：遇到 `lifecycleError` 时立刻停步；change 处于 `blocked` 时跳过全部 `lifecycle` 钩子；处于 `ready` 时在开始实施前触发一次 `change.apply.before`；若进入时任务已 `all_done`，跳过 `before`、读完 `contextFiles` 后直接触发一次 `change.apply.completed`；**针对单个任务重跑（per-task rerun）时忽略 `lifecycle` 与 `lifecycleError`**；实施中途暂停（`pause`）永不触发 `completed`。
3. **`archive` 钩子与是否同步 spec 无关**：遇到 `lifecycleError` 时立刻停步；`change.archive.before` 在完成“是否同步 spec”的确认停顿之后触发一次——**无论用户选择同步还是跳过同步都会触发**；`change.archive.completed` 在 `mv` 把目录移入 `archive/` 后触发一次（同样与是否同步无关）。处于维护模式的终端 CLI `openspec archive` 不消费也不执行 `lifecycle`。
4. **顺序与确认节奏**：同一检查点下多个动作按 `triggers` 声明顺序执行。`suggest` 会先展示 `title` 与 `description`，停下来等待用户回答，未获同意前不继续后续动作也不改任何文件；`auto` 无需再次询问即可按 `instructions` 执行，但仍受宿主常规工具权限约束。
5. **`/openspec-verify-change` 显式忽略 `lifecycle`**：verify 虽然调用 `openspec instructions apply --json` 读取规划上下文，但明确忽略 `lifecycle` 与 `lifecycleError`，绝不触发 Apply 生命周期动作。
6. **CLI 永不替你跑动作**：`openspec lifecycle actions` 与 `openspec instructions {create,apply,archive}` 均为只读解析/投递命令，真正执行的是宿主 coding agent 或外层编排器。

### 独立严格校验（fail-closed）契约

`lifecycle:` 的解析与校验刻意采用故障隔离 + 严格 fail-closed 策略：

- **故障隔离**：弹性配置解析器会先把顶层 `lifecycle:` 节点剥离出去，因此 `lifecycle:` 写错字段、重复键或坏 YAML 别名**不会破坏** `openspec list`、`status`、`instructions <artifact>`、`validate --changes`、`validate --specs` 或单项 `validate <item>`。
- **三处严格 fail-closed 入口**：
  1. `openspec lifecycle actions [--at <hook>] [--store <id>] [--json]`：只读列出并严格校验当前 root 的 `lifecycle:` 配置，非法时报错并给出修复指引。
  2. `openspec validate --all`：当配置了 `lifecycle:`（或在 pointer-only 仓非法声明了 `lifecycle:`）时，会额外输出一条 `type: "config", id: "lifecycle"` 的校验项；`--changes`、`--specs`、`--archived` 与单项 `openspec validate <item>` 会跳过该项，避免局部校验被阻塞。
  3. `openspec instructions create|apply|archive`：遇到非法配置时返回 `lifecycleError`（含 `message`、`issues`、`fix`）；所有消费它们的内置工作流技能见到 `lifecycleError` 都会立即报告问题并停在创建文件、修改代码或同步归档之前。
- **会被严格拒绝的典型写法**：
  - 在 trigger 上写 `policy:`（明确报错提示尚未支持，仅允许 `mode: suggest | auto`）；
  - 非 kebab-case 的 action ID 或 `custom.` hook 分段；
  - `lifecycle`、`actions.<id>` 或 `triggers[i]` 下的任何未知键；
  - `lifecycle:` 内部任意位置的重复键（包括重复顶层 `lifecycle:` 块或重复 action ID）；
  - 重复的 `(on, action)` trigger 组合；
  - 缺少非空 `instructions`、`trigger.action` 指向未定义动作、或缺少/非法 `mode`；
  - **在 pointer-only 仓库（`store: <id>`）本地声明 `lifecycle:`**：Store 自己的 `openspec/config.yaml` 是唯一权威，不做 repo + store 合并，本地声明会被直接判错并要求移入 Store 配置。

---

## 6 步落地与 `instructions --json` 验证闭环

从零起草或重构一份 `config.yaml`，按这 6 步走最稳：

1. **先写 4 行 `context`**：只定项目名、核心领域、质量重点和兼容性底线（跳过 agent 可直接从代码读出的技术栈清单），不求一步写满。
2. **列出 5 条跨 change 长期规则**：围绕目录结构、模块边界、artifact 反映要求、测试重点和风险底线筛选，一次性要求直接剔除。
3. **改写成强规则**：删掉 `clean` / `proper` / `enough` / `best practice` 等模糊词，逐条改成“对象 + 条件 + 约束”的清晰句式。
4. **砍掉重复口号**：删去 `write good code`、`maintain quality` 等已被具体规则覆盖的废话。
5. **拿 3 个真实 change 反推**：追问这份配置能否帮人写出更稳的 artifacts、帮 AI 避开常见跑偏、帮 reviewer 形成一致判断标准；答不上来就继续收紧。
6. **用真实 `instructions` 与 `lifecycle actions` 验证投递结果**：YAML 能解析不代表配置落到了正确阶段。选一个代表性 active change，依次运行以下 6 条命令：

```bash
openspec instructions create --json
openspec instructions proposal --change <change> --json
openspec instructions apply --change <change> --json
openspec instructions archive --change <change> --json
openspec lifecycle actions
openspec status --change <change> --json
```

核对预期结果：

- `instructions proposal --json` 只出现 `context` 与 `rules.proposal`（不带 `operations` 或 `lifecycle`）；
- `instructions create --json` 拿到 `context` 与命中的 `lifecycle`（或 `lifecycleError`），**没有 `operationGuidance`**；
- `instructions apply --json` 与 `instructions archive --json` 拿到 `context`、各自的 `operationGuidance` 以及命中的 `lifecycle`（或 `lifecycleError`）；
- `openspec lifecycle actions`（可加 `--at <hook>` 按单检查点过滤）无报错且顺序符合预期；CI 中运行 `openspec validate --all` 会一并覆盖 `config/lifecycle` 与 YAML 语法硬检查；
- `openspec status --change <change> --json` 显示的 schema 与预期一致。

若发现“改了 config 却没生效”，按固定顺序排查：**生效 root → 同目录 `.yaml` 是否覆盖了 `.yml` → active change 的 `.openspec.yaml` 绑定的 schema → 目标 consumer → rendered instructions**，不要盲目往 config 里越塞越多文字。最后记住：“prompt 已出现”只证明 agent 看得到，不可妥协的红线必须交给 `tests / checker / CI`。

---

## 按项目形态选模板：3 类高频场景 + 轻/重取舍

前面已经给出了高审计审批系统（BuildFlow）的完整强配置与 `lifecycle:` 范本；下面再给出三类结构重心截然不同的项目范本，可直接复制裁剪。

### 样例 A：外部 API 平台

```yaml
schema: spec-driven

context: |
  Domain: external partner API platform
  Compatibility: published partner endpoints require a 90-day deprecation window
  Priority:
  - backward compatibility
  - observability
  - safe schema evolution

rules:
  proposal:
    - Identify public contract changes and the required observability evidence.
  specs:
    - Public API behavior changes should include happy-path and error-path scenarios in specs
    - Breaking API updates must be explicitly documented and approved
  design:
    - Database migration risk and rollback steps should be explained in design
  tasks:
    - Published endpoints must preserve integration coverage
    - Authorization and rate-limit behavior must remain covered for public APIs
```

#### 适合什么项目

开放平台、B2B 接口服务、对契约稳定性与平滑迁移要求极高的平台型后端。

### 样例 B：前端 SaaS 控制台

```yaml
schema: spec-driven

context: |
  Domain: admin console for SaaS product operations
  Accessibility: WCAG 2.1 AA keyboard and focus navigation required for core admin flows
  Priority:
  - predictable interaction behavior
  - accessible UI flows
  - maintainable feature boundaries

rules:
  proposal:
    - Identify cross-feature coupling and established interaction behavior at risk.
  specs:
    - New user-visible flows should include happy-path and unhappy-path scenarios in specs
  design:
    - Shared UI belongs in src/ui/
    - Feature screens belong in src/features/<feature>/
    - Changes to critical UI flows should explain state and error handling in design
  tasks:
    - Critical admin flows should preserve regression coverage
    - Accessibility-impacting changes should verify keyboard and focus behavior
```

#### 适合什么项目

中后台系统、SaaS 控制台、注重交互一致性与可访问性的管理平台。

### 样例 C：异步数据处理与任务编排系统

```yaml
schema: spec-driven

context: |
  Domain: data processing and workflow orchestration
  Execution model: at-least-once delivery; job handlers must tolerate duplicate runs
  Priority:
  - correctness of job execution
  - retry safety
  - operational observability

rules:
  proposal:
    - Identify idempotency safeguards and observability evidence for background-workflow changes.
  specs:
    - Changes to job behavior should document failure and retry scenarios in specs
  design:
    - Design should explain retry strategy and idempotency considerations
  tasks:
    - Job state transitions should be verified with focused tests
    - Changes affecting scheduling or retries must preserve regression coverage for duplicate execution risks
```

#### 适合什么项目

任务队列、离线调度平台、异步数据管道与事件驱动编排系统。

### 什么时候收紧配置，什么时候保持轻量

不是所有项目都要写满全套 `rules` 与 `lifecycle`：

- **适合收紧（重配置）**：审批/权限敏感系统、对外 API 契约平台、高审计合规系统、多人并行维护大量 change 的中大型仓库——直接参考上文 [BuildFlow 强配置](#强配置buildflow-基准范本) 与 [`lifecycle:` 范本](#一份可直接复制的-buildflow-lifecycle-配置)。
- **适合轻量**：早期探索性原型、单人快速迭代工具、短生命周期内部产品。但**轻量不等于空洞**，哪怕只有十来行也要写实：

```yaml
schema: spec-driven

context: |
  Domain: internal workflow prototype
  Priority:
  - fast iteration
  - predictable user-visible behavior

rules:
  specs:
    - New user-visible behavior should be reflected in OpenSpec artifacts
  design:
    - Shared UI belongs in src/ui/
  tasks:
    - Critical user flows should keep regression coverage green
```

---

## 常见疑问：`config.yaml` 会不会限制团队灵活性

很多团队担心规则写多了会把人绑死。实际上，**好配置不是限制创造力，而是消灭低价值争论**——它锁定的是不该反复扯皮的工程底线（如授权回归不能掉、公开 API 不能静默破坏），绝不锁死单次 change 的技术创造力（如本次导出走同步还是异步队列）。

一句话概括：

> **固定底线，释放高价值决策。**

---

## 压缩结论

1. **`config.yaml` 必须有判断力**：用“对象 + 条件 + 约束”替代“clean / best practices”类空口号。
2. **五层分工、10 个顶层字段、5 类消费者**：别把 `rules` 写成纯文本，别指望 `Apply` 读取 `rules.tasks`，别以为 `instructions archive` 返回 task/delta，也别生造无消费者的字段。
3. **`context` 保持精简稳定（≤ 50 KB）**：不抄全量 capability catalog 或 PRD；多语言 greenfield 用 `init --language`，brownfield 手工合并进 `context` 并保持英文结构词与 `SHALL`/`MUST`。
4. **防住两个隐蔽坑**：`rules:` 中含 `": "` 的句子必须加引号，否则整组丢弃；`lifecycle:` 采用独立 fail-closed 严格解析，pointer-only 仓不得本地声明。
5. **条件化知识走 `proposal` Context Card**：先在 proposal 分类留痕，再由 `specs` / `design` / `tasks` 逐层承接，不要靠冗长 `context` 穿透 DAG。
6. **轻配置可以短但不能空，强配置可以重但不能成垃圾桶**：按项目风险与规模选型，不必千篇一律。
7. **验证闭环不可省略**：改完必须用 6 条 `instructions --json` / `lifecycle actions` / `status` 命令实测注入结果，并在 CI 跑 `openspec validate --all`，把不可绕过的红线交给 `tests / lint / CI`。
