---
title: "openspec/config.yaml 全字段参考（10 个顶级字段格式、例子与边界）"
document_kind: "reference-guide"
applies_to:
  - "all OpenSpec projects using openspec/config.yaml or config.yml (single-repo, store, pointer-only, presets)"
read_when:
  - "想一次性看清 openspec/config.yaml 当前支持的全部 10 个顶级字段、合法格式、上限和可直接复制的例子。"
  - "不确定某个字段写错了是静默告警还是直接报错，或不确定它到底会被哪个命令/技能消费。"
focus:
  - "10 个顶级字段的完整规格、三大解析器宽严差异、精确消费端路由、合法/错误写法对照与三套组合范本。"
not_for:
  - "不要用本文判断一段团队知识该归位到 context、rules 还是 schema；先读 01-design-config-yaml.md。"
  - "不要用本文做线上故障排查步骤；按症状排错看 02-diagnose-maintain-config-yaml.md。"
next_read:
  - "设计归位与 rule 写作质量：01-design-config-yaml.md"
  - "修改后验证与症状排查：02-diagnose-maintain-config-yaml.md"
  - "多仓 store / presets / dedicated checkout 实战：../19_multi-repo-in-practice/answer.md"
---

# `openspec/config.yaml` 全字段参考（10 个顶级字段）

> **本文定位**：本专题库的 `openspec/config.yaml` 字段规格单点真相（SSOT）。同库其他文档（如 [`../08_config-yaml-growth/`](../08_config-yaml-growth/answer.md)）只做入门引导或导航，不重复维护全量字段规格。

很多人用不好 `openspec/config.yaml`，不是因为不会写 YAML，而是卡在三件事上：**不知道现在一共有哪 10 个顶级字段、不知道写错了会被谁静默吞掉、也不知道写了之后到底哪一步会读它**。这篇文档用三张图、一张总表和 10 组「合法例 vs 常见错误」把这三件事一次性讲透。

---

## 1. 先看全景：10 个顶级字段分属三大解析器

![openspec/config.yaml 10 个顶级字段全景与三大解析器分流图](figures/01-config-ten-fields-map.svg)

源码里没有一个“包打天下”的大 schema。10 个顶级字段按**写错了会怎样**分成三组：

| 解析组 | 包含字段 | 解析器源码 | 写错了会怎样 |
|---|---|---|---|
| **组 A · 宽容解析**（7 个） | `schema`、`context`、`rules`、`operations`、`references`、`githubCopilot`、`skillsScope` | `readProjectConfig()`（`src/core/project-config.ts`；其中 `references` 故意不写进 `ProjectConfigSchema`，由手写 `parseDeclarationList()` 解析防漂移） | **warn & drop**：打印告警、丢掉坏字段，合法兄弟字段照常生效 |
| **组 B · 双轨解析**（1 个） | `store` | 常规读取走 `readProjectConfig()`（宽容）；**根解析与 `init` 走 `readStorePointer()`（严格）** | 根解析阶段多余键/非法值直接报 `invalid_store_pointer`，绝不静默切回错误仓库 |
| **组 C · 独立严格**（2 个） | `lifecycle`、`presets` | `src/core/lifecycle.ts`、`src/core/presets/links.ts` | **fail-closed**：未知键、重复键、非法 SHA/路径/hook 直接报错，绝不静默放行 |

### 两条必须先记住的全局硬规则

1. **文件优先级：`openspec/config.yaml` > `openspec/config.yml`（不合并）**。两者并存时 `resolveConfigFilePath()` 只读 `.yaml`，改 `.yml` 没有任何效果。整个文件 YAML 语法损坏或不可读时，普通命令会告警忽略，但 **`openspec validate` 会直接退出 `1`**（诊断码 `unreadable_config` / `unparseable_config`）。
2. **Pointer-only 仓库红线**：当仓库 `openspec/` 里**没有 `specs/` 和 `changes/`**、只靠 `store:` 指向外部 Store 时，Store 自己的 `openspec/config.yaml` 是唯一权威——指针仓本地写的 `schema`/`context`/`rules`/`operations`/`references` 都会被忽略（其中 **`openspec doctor` 目前只对 `references` 报 `pointer_declarations_inert`**，其余四个静默失效），本地写 `lifecycle:` 或 `presets:` 会**直接报错**。另外 `presets` 禁止套娃（preset 文件里不能再写 `presets`、`store`、`references`、`githubCopilot`、`skillsScope`）。

---

## 2. 再看去向：写了之后，到底谁会读、谁不会读？

![openspec/config.yaml 字段到消费端的精确路由矩阵](figures/02-config-consumer-routing.svg)

最容易让人困惑的三个“不是”：

- **Apply 和 Archive 不读 `rules`**——`rules.tasks` 写得再细，实施阶段也不会注入，必须放到 `operations.apply.guidance` 或 `tasks.md`。
- **Verify 显式忽略 `lifecycle`**——验证阶段只核对实现与 specs/artifacts 一致性，不会运行 `change.apply.*` 检查点。
- **Explore 不读 `presets` 里的规则**——进入 `/openspec-explore` 时还没选定 change，直接读项目 `config.yaml` 的 `context`/`rules`（且 Explore 严禁修改 `config.yaml`）。

---

## 3. 10 个顶级字段逐项规格与例子

### 3.1 `schema` — 默认工作流骨架

| 属性 | 说明 |
|---|---|
| 类型 / 必填 | `string`（非空）/ 推荐填写，缺省回退 `spec-driven` |
| 解析宽严 | 宽容（非法时告警并忽略，回退默认值） |
| 谁消费 | 新建 change 的默认 schema；无 `.openspec.yaml` 时作为解析回退（**已有 change 始终以 `.openspec.yaml` 记录的为准**）；当 change 使用 `preset` 时，以 preset 自带 schema 为准 |

```yaml
# 内置工作流
schema: spec-driven

# 或项目自定义 schema（放在 openspec/schemas/<name>/）
schema: article-pipeline
```

> **易错对照**：
> - ✕ `defaultSchema: spec-driven` — 早期遗留键，**静默无效**。重跑 `openspec schema init --default` 会写 `schema` 并清理它。
> - ✕ 改完 `schema` 以为已建好的活跃 change 会跟着切换 — 不会，既有 change 的 `.openspec.yaml` 优先级更高。

---

### 3.2 `context` — 全局项目约束背景

| 属性 | 说明 |
|---|---|
| 类型 / 必填 | `string` / 可选 |
| 硬上限 | **50 KiB**（`MAX_CONTEXT_SIZE = 50 * 1024`，UTF-8 字节数；**超限整段丢弃并告警**） |
| 解析宽严 | 宽容（非字符串或超限均 warn & drop） |
| 谁消费 | **全部 5 个主消费面**：`Explore`、`instructions create`、`instructions <artifact>`、`instructions apply`、`instructions archive`（artifact 文本包裹在 `<project_context>` 中，operation 文本在 `### Project Context` 下）；使用 `preset` 时按 `preset.context + "\n\n" + 项目.context` 拼接 |

```yaml
context: |
  Product: Multi-tenant billing API (macOS, Linux, Windows).
  Language: Write artifact prose in Simplified Chinese; keep headings and SHALL/MUST in English.
  Red lines:
  - Always use path.join/resolve; never hardcode path separators.
  - Breaking API changes require a deprecation window documented in design.md.
```

> **写作原则 & 易错对照**：
> - ✓ **只写 agent 读代码看不出来的约束**（语言偏好、兼容红线、审批/发布硬要求、领域术语边界）。
> - ✕ **不要写代码事实或项目百科**（目录树、框架版本、依赖清单）——既白耗每个阶段的窗口，又容易与代码漂移。
> - ✕ `context: ["line 1", "line 2"]` — 必须是字符串（用 YAML `|` 多行块），写成数组会直接告警并整段丢弃。
> - 提示：超过半屏通常就该瘦身了，否则一旦超过 50 KiB 会**整段消失**。

---

### 3.3 `rules` — 按 artifact ID 分流的长期规则

| 属性 | 说明 |
|---|---|
| 类型 / 必填 | `Record<string, string[]>` / 可选 |
| 解析宽严 | 宽容（空字符串项被过滤并告警；非对象或某 key 值非字符串数组则仅忽略该组） |
| 谁消费 | 仅 `Explore` 与对应 `<artifact-id>` 的 `instructions`（包裹在 `<rules>` 中）；**绝不进入 `instructions apply` 或 `instructions archive`**（注：`/openspec-archive-change` 内联 `sync-specs` 时会另调 `instructions specs` 读取 `rules.specs`）；使用 `preset` 时按 `preset.rules[id]` + `项目.rules[id]` 顺序追加 |
| 键名校验 | 按**所有可用 schema（内置 + 项目本地）的 artifact ID 并集**核对；未知 ID 仅在跑 `instructions` 时向 stderr 打 warning，`validate --all` 不报 |

```yaml
rules:
  proposal:
    - State explicitly what is out of scope.
    - Note affected capability owners when crossing domains.
  specs:
    - Include both happy-path and failure scenarios for user-visible behavior.
    - Keep each requirement concise; split distinct behaviors into separate requirements.
  design:
    - Document database migration and rollback steps whenever schema changes.
  tasks:
    - Add cross-platform test verification for any file-path change.
```

> **易错对照**：
> - ✕ `rules: { apply: ["run tests"] }` / `rules: { general: [...] }` — `apply` 不是 artifact ID，`general` 也不是合法键；这些规则**永不注入**。Apply 指导请写到 `operations.apply.guidance`。
> - ✕ `- ## Headings must be English` — 行首未加引号的 `#` 在 YAML 里会被当成注释或语法坑；含 `#`、`: `、开头的 `*`/`&` 的规则请用双引号包裹：`- "## Headings must be English"`。
> - ✕ `rules: ["always test"]` — `rules` 必须是映射对象，写成数组会触发 `Invalid 'rules' field in config (must be object)` 整组丢弃。

---

### 3.4 `operations` — Apply / Archive 专属轻量指引

| 属性 | 说明 |
|---|---|
| 类型 / 必填 | `{ apply?: { guidance?: string[] }, archive?: { guidance?: string[] } }` / 可选 |
| 解析宽严 | 宽容（未知 operation ID 会告警跳过；目前只支持 `apply` 和 `archive`） |
| 谁消费 | `operations.apply.guidance` → `instructions apply` 的 `operationGuidance`；`operations.archive.guidance` → `instructions archive` 的 `operationGuidance`；**不改变 CLI 确定性合并逻辑**（`src/core/archive.ts` 不读它） |

```yaml
operations:
  apply:
    guidance:
      - Run targeted unit tests before checking off each implementation task.
      - Never modify files outside the approved change scope without asking.
  archive:
    guidance:
      - Verify CI checks and manual review notes are attached before moving to archive/.
```

> **和 `lifecycle` 怎么选？**
> - 只是给 Apply/Archive 补一两句**静态提醒**（每次都一样）→ 写 `operations.*.guidance`。
> - 需要**具名动作 + 前/后检查点（`before`/`completed`）+ `suggest`/`auto` 执行节奏 + 严格校验** → 写 `lifecycle`。
> - ✕ `operations: { explore: { guidance: [...] } }` — 不支持 `explore`，会告警并忽略。

---

### 3.5 `references` — 只读跨仓上游 Store 引用

| 属性 | 说明 |
|---|---|
| 类型 / 必填 | `Array<string \| { id: string, remote?: string }>` / 可选 |
| 解析宽严 | 宽容（手写 `parseDeclarationList()`，非法项丢弃告警；`remote` 若非非空字符串只丢 `remote`、保留 `id`） |
| 去重规则 | 按 `id` 去重并**保留首次出现位置**；首个带 `remote` 的条目生效，后续重复项**只补缺不覆盖** |
| 谁消费 | `openspec context`、`openspec doctor`，以及 `instructions` 自动注入的 `<referenced_stores>` 摘要索引（仅扫上游 `specs/`，绝不扫 `changes/`；**索引渲染上限同样是 50 KiB**） |

```yaml
references:
  # 简写：只声明已注册的 store id
  - platform-auth
  # 对象式：附带克隆源，方便团队缺仓时拿到可粘贴 clone + register 命令
  - id: billing-api
    remote: git@github.com:my-org/billing-api.git
```

> **易错对照**：
> - ✕ 在 pointer-only 仓的 `config.yaml` 里写 `references:` — 会被忽略并被 `openspec doctor` 报 `pointer_declarations_inert`（`src/commands/doctor.ts:93`、`src/core/relationship-health.ts:99`）；请写到 Store 自己的 `config.yaml` 里。
> - ✕ 以为写完 `references:` 会自动 `git pull` 或自动把对方全文塞进窗口 — 都不会，它始终读本机注册表 checkout，先给单行摘要索引，再由 agent 按需 `openspec show <spec> --type spec --store <id>` 深读。

---

### 3.6 `githubCopilot` — Copilot 云端 Coding Agent 开关

| 属性 | 说明 |
|---|---|
| 类型 / 必填 | `{ cloudAgent?: boolean }` / 可选（缺失表示“尚未决定”） |
| 解析宽严 | 宽容（目前只识别 `cloudAgent` 布尔键；非对象或非布尔均告警忽略） |
| 谁消费 | `openspec init` / `openspec update`（控制是否生成云端 Copilot workflow 与 agent 文件） |

```yaml
githubCopilot:
  cloudAgent: true
```

> **前提注意**：云端容器只能看到仓库内的技能文件，因此开启 `cloudAgent: true` 必须配合仓库内 `skillsScope: project`。后续想切到全局技能时，`openspec update` 会先询问是否关闭云端托管。

---

### 3.7 `skillsScope` — 团队级技能存放位置标记

| 属性 | 说明 |
|---|---|
| 类型 / 必填 | `'project' \| 'global'` / 可选 |
| 解析宽严 | 宽容（其他值告警忽略） |
| 谁消费 | **`openspec init` 和 `openspec update` 共同读取**（v2.4.1 起，`init --scope project` 在装入 ≥1 个工具且非外部 store 指针时**自动原子写入** `skillsScope: project`；fresh checkout 即使尚无 `.agents/skills/` 目录也会优先沿用 project scope，不再反复询问团队成员） |

```yaml
skillsScope: project
```

> **维护细节与易错对照**：
> - 切回全局时，`init --scope global` 会**先清除该键再删项目技能**（fail-closed：清键失败就保留项目技能，防止“全局已装、配置仍说 project”）。
> - 若该键使用了 YAML **anchor/alias**，CLI 会拒绝自动编辑并提示先分离，防止连带改写别处或丢注释。
> - 不要与**机器级全局配置** `~/.config/openspec/config.json` 里的 `skillsScope` 混淆：那个是本机默认偏好；这里的是**随仓库提交的团队选择**。

---

### 3.8 `store` — Pointer-only 仓库的默认规划根指针

| 属性 | 说明 |
|---|---|
| 类型 / 必填 | `string \| { id: string, checkout?: 'shared' \| 'dedicated' }` / 可选 |
| 解析宽严 | **双轨**：`readProjectConfig()` 宽容丢弃；**`readStorePointer()`（根解析与 `init`）严格 fail-closed** |
| 谁消费 | `root-selection.ts`、`openspec init` pointer 守卫、`openspec doctor` |

```yaml
# 形态 1：共享 checkout（使用本机全局注册表里的同一份 store 目录）
store: product-specs

# 形态 2：对象式，为每个 worktree / 项目目录绑定专属 checkout（v2.4.0）
store:
  id: product-specs
  checkout: dedicated
```

> **易错对照**：
> - ✕ **既在本地留了 `openspec/specs/` 或 `changes/`，又写了 `store:`** — 本地 planning shape 必然胜出，`store:` 被忽略并告警。`store:` 只用于 **config-only 指针目录**。
> - ✕ `store: { id: product-specs, branch: main }` — 对象式是 `.strict()` 校验，任何多余键直接报 `invalid_store_pointer`（只认 `id` 和可选 `checkout: 'shared' | 'dedicated'`）。
> - ✕ 写了 `checkout: dedicated` 但没绑定本地 checkout — 需配合 `openspec store bind <path>`（错误 JSON 会带 `recovery: agent | user` 指引）。

---

### 3.9 `lifecycle` — 具名检查点动作与触发器（v2.3.0）

| 属性 | 说明 |
|---|---|
| 类型 / 必填 | `{ actions?: Record<kebabId, Action>, triggers?: Trigger[] }` / 可选 |
| 解析宽严 | **独立严格 fail-closed**（`src/core/lifecycle.ts`，`uniqueKeys: false` 严禁任何重复键；先由 `parseConfigYaml()` 剥离，避免拖垮 `list`/`status` 等普通命令） |
| 键与值规则 | `action` 键只认 `instructions`（必填字符串）、`title?`、`description?`；`trigger` 键只认 `on`、`action`（必须引用已定义 action）、`mode`（`'suggest' \| 'auto'`） |
| 合法 `on` 钩子 | 6 个内置：`change.create.before`、`change.create.completed`、`change.apply.before`、`change.apply.completed`、`change.archive.before`、`change.archive.completed`；或自定义 `custom.<kebab>(.<kebab>)*` |
| 谁消费 | `openspec lifecycle actions [--at <hook>]`、`openspec validate --all`、`openspec instructions {create,apply,archive}`（**`verify` 显式忽略**） |

![lifecycle 检查点与 presets 叠加合并机制](figures/03-config-lifecycle-and-presets.svg)

```yaml
lifecycle:
  actions:
    check-approval-scope:
      title: 核查审批与审计边界
      description: 在改代码前确认是否触及权限模型或审计日志。
      instructions: |
        Verify whether this change touches approval transitions or audit logs.
        If yes, list impacted tables and stop for maintainer confirmation.
    notify-release-channel:
      title: 提醒发布频道
      instructions: |
        Draft a short summary of user-visible changes for the release channel.
  triggers:
    - on: change.apply.before
      action: check-approval-scope
      mode: auto
    - on: change.archive.completed
      action: notify-release-channel
      mode: suggest
```

> **重要边界与易错对照**：
> - **CLI 不执行任何脚本**：它只解析应该给 agent 投递哪些 `instructions`；`auto` 在正常工具权限内直接做，`suggest` 先问用户。
> - **Explore 模式下仍不可写代码或改 `config.yaml`**：即使 `change.create.before/completed` 配了 `mode: auto`，也不得突破 Explore 的只读边界。
> - ✕ **重复写两个顶层 `lifecycle:` 或嵌套重复 key** — 直接报错拒收（不同于普通 YAML 后者覆盖前者）。
> - ✕ **action ID 用大写或下划线**（如 `checkScope`、`check_scope`）— 必须是 kebab-case。
> - ✕ **与 linked preset 的 action ID 同名** — `combineLifecycleConfigs()` 会直接报错要求改名，不做静默覆盖。

---

### 3.10 `presets` — 跨项目可共享配置集引用（v2.4.0）

| 属性 | 说明 |
|---|---|
| 类型 / 必填 | `Array<RepoPresetLink \| FolderPresetLink>` / 可选 |
| 解析宽严 | **独立严格 fail-closed**（`src/core/presets/links.ts`）：任一字段错、URL 错、SHA 非全长、重复 preset 名均直接报错 |
| 二选一形状 | ① Git 仓：`{ repo, sha, use }`（`sha` 须为 **40 位 SHA-1 或 64 位 SHA-256 完整 commit hash**，纯数字 SHA 记得加引号）；② 本地目录：`{ path, use }`（**不能带 `sha`**；相对路径相对于 `config.yaml` 所在目录；禁 `~` 和 `C:relative`） |
| `use` 规则 | 非空字符串数组，每项为 kebab-case（对应集合目录里的 `<name>.yaml`），单条内不能重复，跨条目也不能重名（报 `preset_name_conflict`） |
| 合并规则 | **preset 在前，项目 `config.yaml` 在后**：`schema` 取 preset；`context` 用空行拼接；`rules` / `operations.*.guidance` 列表追加；`lifecycle` 顺序追加但禁同名 action ID |

```yaml
presets:
  # 来源 1：Git 仓库（钉死完整 commit SHA，团队可复现）
  - repo: https://github.com/my-org/openspec-presets.git
    sha: "0123456789abcdef0123456789abcdef01234567"
    use:
      - ts-service
      - security-baseline

  # 来源 2：本机或 monorepo 相邻目录（不能写 sha、不能用 ~）
  - path: ../shared-presets
    use:
      - docs-review
```

> **易错对照**：
> - ✕ `repo: ...` + `sha: "0123abc"`（短 SHA）— 必须写满 40 位或 64 位。
> - ✕ `path: ~/my-presets` — 不做 shell 展开，直接拒收；改写绝对路径或相对 `config.yaml` 的路径。
> - ✕ 同时写 `repo` 和 `path`，或给 `path` 加 `sha` — 直接报错。
> - ✕ 在 preset 文件里声明 `store`、`references`、`githubCopilot`、`skillsScope`、`presets` — 直接报 `preset_invalid`（禁止套娃与越界接管项目边界）。

---

## 4. 三份直接可抄的完整组合范本

### 范本 A：单仓标准项目（日常 80% 场景）

```yaml
schema: spec-driven

context: |
  Language: Write artifact prose in Simplified Chinese; keep headings and SHALL/MUST in English.
  Compatibility: Preserve existing CLI flags and JSON output fields unless a migration is approved.

rules:
  proposal:
    - Explicitly list non-goals and impacted users.
  specs:
    - Cover both success and error scenarios with observable outcomes.
  design:
    - Explain rollback and failure-handling behavior for stateful changes.
  tasks:
    - Include targeted automated tests for every behavior change.

operations:
  apply:
    guidance:
      - Run the smallest relevant test suite before marking a task complete.
  archive:
    guidance:
      - Confirm validation passes before moving the change to archive/.

skillsScope: project
```

### 范本 B：带 `lifecycle` 检查点的严谨工程仓

在范本 A 基础上追加（不放宽 `operations`，各司其职）：

```yaml
lifecycle:
  actions:
    pre-apply-boundary-check:
      title: 实施前边界核查
      instructions: |
        Confirm whether the change alters public APIs, DB migrations, or security boundaries.
        Summarize the blast radius before writing code.
    post-archive-changelog:
      title: 归档后整理变更摘记
      instructions: |
        Propose a concise release-note entry summarizing user-visible outcomes.
  triggers:
    - on: change.apply.before
      action: pre-apply-boundary-check
      mode: auto
    - on: change.archive.completed
      action: post-archive-changelog
      mode: suggest
```

### 范本 C：多仓协作（业务仓 vs Pointer-only 仓）

**① 自治业务仓**（本地有 `specs/` 与 `changes/`，叠加团队 `presets` 并只读引用上游 `references`）：

```yaml
schema: spec-driven

presets:
  - repo: https://github.com/my-org/openspec-presets.git
    sha: "0123456789abcdef0123456789abcdef01234567"
    use:
      - backend-standard

context: |
  Service-specific rule: All webhook handlers must be idempotent.

references:
  - id: billing-api
    remote: git@github.com:my-org/billing-api.git

skillsScope: project
```

**② Pointer-only 仓**（`openspec/` 里**没有** `specs/` 和 `changes/`，只指向外部 Store）：

```yaml
store:
  id: product-specs
  checkout: dedicated   # 若不需要 worktree 并行隔离，直接写 store: product-specs

skillsScope: project    # 可选：技能作用域仍属本代码仓；其余规范/lifecycle/presets/references 一律写在 Store 仓里
```

---

## 5. 改完怎么验证 + 让 Agent 帮你写的便捷入口

```bash
openspec validate --all                              # 必跑：语法错误、lifecycle 严格错误会直接 exit 1
openspec lifecycle actions                           # 查看解析后的全部检查点与触发器
openspec instructions proposal --change <c> --json   # 检查 context、rules 与 <referenced_stores>
openspec instructions apply --change <c> --json      # 检查 operationGuidance 与 apply lifecycle
openspec instructions archive --change <c> --json    # 检查 archive guidance 与 archive lifecycle
openspec doctor                                      # 检查 store 指针、inert 声明与 references 健康度
openspec context                                     # 检查工作集与缺失参考仓克隆指引
openspec preset add ... / openspec preset update     # 管理已链接的 presets 集合
```

**v2.4.1 起的便捷入口**：只要跑过 `openspec update` 刷新技能，在日常对话里直接对 `/openspec` 路由器说「把这条项目规则长期写进 `openspec/config.yaml`」即可——它会按 `references/project-config.md` 的三分法自动落到 `context`、`rules` 或 `operations.{apply,archive}.guidance`（且跳过可从代码读出的事实、保留无关设置）。*注意：`/openspec-explore` 模式下禁止改配置，先退出再写。*

---

## 6. 源码依据与延伸阅读

- **常规与双轨解析**：[`src/core/project-config.ts`](../../src/core/project-config.ts)（`ProjectConfigSchema`、`MAX_CONTEXT_SIZE`、`parseDeclarationList`、`parseSettings`、`parseStoreDeclaration`、`readStorePointer`、`resolveConfigFilePath`）
- **严格 `lifecycle`**：[`src/core/lifecycle.ts`](../../src/core/lifecycle.ts)（`LIFECYCLE_HOOKS`、`readLifecycleConfigForRoot`、`combineLifecycleConfigs`）
- **严格 `presets` 与合并**：[`src/core/presets/links.ts`](../../src/core/presets/links.ts)、[`src/core/presets/settings.ts`](../../src/core/presets/settings.ts)
- **`skillsScope` / `githubCopilot`**：[`src/core/project-skills-scope.ts`](../../src/core/project-skills-scope.ts)、[`src/core/github-copilot/cloud-agent.ts`](../../src/core/github-copilot/cloud-agent.ts)
- **Router 编辑指引**：[`src/core/templates/workflows/project-config.ts`](../../src/core/templates/workflows/project-config.ts)
- **本系列其他篇**：[`00-initial-config-baselines.md`](00-initial-config-baselines.md) · [`01-design-config-yaml.md`](01-design-config-yaml.md) · [`02-diagnose-maintain-config-yaml.md`](02-diagnose-maintain-config-yaml.md)
- **多仓深入**：[`../19_multi-repo-in-practice/answer.md`](../19_multi-repo-in-practice/answer.md)
