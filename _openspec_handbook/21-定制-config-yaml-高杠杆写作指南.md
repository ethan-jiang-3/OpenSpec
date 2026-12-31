# 21 · 定制：`config.yaml` 高杠杆写作指南

> 定制阶梯 **Level 1**：已经知道哪些约束该进 `openspec/config.yaml` 后，本章专注解决一个最现实的问题——**怎么把 `config.yaml` 从“写了等于没写”的空口号，写成真正能改变 agent 判断的高杠杆强配置？**（适用 openspec 2.5.0）

> **章节分工**：10 个顶层字段的职责总览与对象归位见 [20 · 架构边界与约束归位](20-定制-架构边界与约束归位.md)；检查点钩子 `lifecycle:` 专章见 [22 · 工作流钩子与扩展注入](22-定制-工作流钩子与扩展注入.md)；多仓 `store`/`references`/`presets` 见 [32 · 多仓协作](32-规模化-多仓协作-store-presets-与并行-checkout.md)（解析器校验以 `src/core/project-config.ts` 为准）。

---

## 一、为什么大多数 `config.yaml` 写了等于没写？

常见两个极端：**写太少**（只留 `schema: spec-driven`）或**写太空**（堆满 `Keep code clean`、`Follow best practices`、`Write good tests`——谁都同意，但 AI 无法据此做取舍）。

一份高信号 `config.yaml` 必须同时满足三条标准：**高杠杆**（写一次持续约束大量 change）、**可判断**（带作用对象、触发条件与取舍方向）、**长期稳定**（跨多轮迭代成立，非单次任务）。

### 五层骨架与 5 类消费者路由

CLI 优先读取 `openspec/config.yaml`（覆盖同目录 `.yml`）。大多数项目从五层清晰骨架起步：`schema`（默认骨架）+ `context`（全局背景）+ `rules`（按 artifact ID 分流）+ `operations`（Apply/Archive 短提醒）+ `lifecycle`（检查点钩子）。CLI 自己写入 `skillsScope`、`githubCopilot` 或默认 `schema` 时，新键落在示例注释上方，其余原文保持不动。

**必须看清 5 类消费者各自拿到什么**——把规则写进错误槽位等于没写：

![config.yaml 10 顶层字段与 5 消费者路由](figures/21-config-injection-map.svg)

| 消费者阶段 | 自动拿到什么 | 极易误解的边界 |
|---|---|---|
| **① Create**（`instructions create`） | 可选 `preset` + `context` + `root` + `change.create.*` `lifecycle` / `lifecycleError` | **无 `operationGuidance`，无 `references`** |
| **② Artifact 生成**（`proposal`/`specs`/`design`/`tasks`） | `context` + **仅同名 artifact** 的 `rules` + 上游依赖 + 跨仓 `references` 摘要 | 不会收到 `operations` 或 `lifecycle`；`rules` 必须为对象而非数组/纯文本 |
| **③ Apply**（`instructions apply`） | `context` + `operations.apply.guidance` + `change.apply.*` `lifecycle` / `lifecycleError` + `contextFiles` + `trackingFiles` + `progress` + `references` 摘要 | **不会收到 `rules.tasks`**；`tasks[]` 已 deprecated；循环结束才重跑 apply，`blocked` 忽略 `lifecycle` |
| **④ Archive**（`instructions archive`） | `changeName` + 可选 `preset` + `context` + `operations.archive.guidance` + `root` + `change.archive.*` `lifecycle` / `lifecycleError` | **无 `references`、无 tasks/delta**（内联 `sync-specs` 时再单独拉取 `rules.specs`） |
| **⑤ Verify**（`/openspec-verify-change`） | 复用 `instructions apply` 的上下文、任务与路径 | 纯只读核验消费端，**显式忽略 `lifecycle` 与 `lifecycleError`** |

> **另注（Explore 与语法门禁）**：`/openspec-explore` 会话中读配置时直接从磁盘只读当前 root 的 `openspec/config.yaml`（消费 `context` 与 `rules`，**没有 `operations.explore`**，且严禁编辑配置）。确认要写规划文件时改走 `instructions`，此时会套用 linked preset 合并后的 `context`/`rules`。确认新建 change 时才调 `instructions create`。普通命令遇到坏 YAML 仅告警跳过，但 **`openspec validate` 会直接以退出码 `1` 硬失败**（`unreadable_config` / `unparseable_config`），防止配置损坏导致全部规则在 CI 静默失效。

---

## 二、`context` 怎么写：高信号背景 + 多语言 SSOT

`context` 注入所有 artifact 与 `create`/`apply`/`archive` 指令，硬上限 **50 KB（按 UTF-8 字节计，中文约 1.7 万字；超限整段丢弃而非截断；与 `presets` 拼接时双方各自校验、拼接后无联合 50 KB 上限）**。只装**读代码推断不出的长期约束**——领域定位、质量优先级、兼容/审计红线与输出语言；**绝不要抄录 agent 读 `package.json` 就能推导的常规技术栈清单，也不要把几十份 main specs 抄成第二目录**（薄导航放 `openspec/specs/README.md`）。

```yaml
# ❌ 弱 context：无任何判断锚点
context: |
  This project is a web app.

# ✅ 强 context：9 行定住领域、质量重心与兼容红线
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

### 多语言配置（全手册唯一事实源）

| 项目状态 | 正确做法 | 边界 |
|---|---|---|
| 尚无 `config.yaml`（greenfield） | `openspec init --language "简体中文"` | 自动写入三行标准语言指令；空值/多行/控制字符会报错 |
| 已有 `config.yaml`（brownfield） | 手工把三行语言约定合入现有 `context: \|` | `--language` 拒绝覆盖已有配置（除非现有 `context` 已包含这三行语言种子，此时幂等跳过） |

```yaml
context: |
  Project: BuildFlow
  Language: 简体中文
  All artifacts must be written in 简体中文.
  Keep OpenSpec structural headings and SHALL/MUST keywords in English.
```

合法的双语 delta spec 示范（中文业务正文 + 英文结构词与规范关键词）：

```markdown
## ADDED Requirements
### Requirement: 导出施工任务
系统 SHALL 允许有权限的项目成员导出当前筛选结果。

#### Scenario: 导出当前筛选结果
- **WHEN** 有权限成员点击导出 CSV
- **THEN** 系统返回与当前筛选条件一致的 CSV 文件
```

---

## 三、`rules` 怎么写：改写公式、Context Card 与 YAML 引号坑

### 1. 把空口号改写成强规则的 3 个句式

套用下面三种结构，立刻把模糊形容词变成可执行边界：
- `Changes affecting <对象> must <约束>.`
- `Do not <危险行为> unless <例外条件>.`
- `Keep <结构对象> organized by <组织原则>.`

| 弱规则（口号） | 强规则（可判断约束） |
|---|---|
| `Write good tests` | `Changes affecting approval decisions must preserve authorization regression coverage.` |
| `Keep code clean` | `Keep code grouped by domain capability first; do not bypass published interfaces with cross-module imports.` |
| `Avoid breaking things` | `Public API behavior must remain backward compatible unless a breaking contract update is explicitly approved.` |

### 2. 条件化知识：用 `proposal` Context Card 代替冗长 `context`

合规等级、风控 policy 或跨域影响往往只命中部分 change。不要全塞进 `context` 拖累所有请求，而是在 `rules.proposal` 要求先分类并沉淀成 `proposal.md` 的一张 **Change Context Card**：

```markdown
## Change Context Card
- Change class: <domain / risk class>
- Affected capabilities & authority owners: ...
- Applicable policies / canonical sources read: ...
- Excluded domains & why: ...
- Required verification evidence: ...
```

**关键 DAG 边界**：`specs` 与 `design` 直接读 `proposal`，而 **`tasks` 只直接读 `specs` 与 `design`（不直读 `proposal`）**，因此必须把卡片里的分类与验收要求具体化进 `specs`/`design`，切勿指望它自动穿透 DAG。

### 3. 极易踩中的 YAML 坑：列表项里未加引号的 `": "`

*(若 `rules:` 写成非对象会触发 `stderr` 告警 `Invalid 'rules' field in config (must be object)`；某条列表项含裸 `": "` 会报 `rules.tasks[0] is a mapping — an unquoted ": " ...` 并整组丢弃该 artifact 规则。)*

```yaml
# ❌ 错误：YAML 把第 0 项解析为 mapping { Note: "run tests" }，导致整组 rules.tasks 全部被丢弃！
rules:
  tasks:
    - Note: run unit tests before marking done
    - Approval-related changes must preserve authorization regression coverage

# ✅ 正确：含冒号加空格（": "）的标量整条加引号
rules:
  tasks:
    - "Note: run unit tests before marking done"
    - Approval-related changes must preserve authorization regression coverage
```

---

## 四、BuildFlow 强配置基准范本与 6 个常见坏味道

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
    - Classify every affected capability as New, Modified, verify only, or excluded.
  specs:
    - Use the exact capability path declared in the proposal; check main specs before adding a new path.
    - Role-sensitive behavior changes must include explicit happy-path and unhappy-path scenarios.
  design:
    - Keep code organized by domain capability first; shared UI belongs in src/ui/.
    - Avoid cross-module imports that bypass published domain interfaces.
    - Explain migration and rollback risks when modifying persisted workflows.
  tasks:
    - Core approval logic should be developed test-first when feasible.
    - Approval-related changes must preserve authorization regression coverage.
    - Audit-related changes must verify append-only lifecycle events are still emitted.

operations:
  apply:
    guidance:
      - Run targeted domain and authorization checks before marking tasks complete.
  archive:
    guidance:
      - Confirm migration, rollback, and audit verification evidence before archive.
```

### 按项目形态选轻重（五类重心速查）

| 项目形态 | `context` 核心重点 | 最关键的 `rules` 落点 |
|---|---|---|
| **高审计业务平台（如 BuildFlow）** | 审批正确性、审计不可变、领域边界 | `rules.proposal`（权限/审计评估）+ `rules.tasks`（授权回归）+ `lifecycle:` |
| **对外 API 平台** | 90 天废弃窗口、向后兼容、可观测性 | `rules.specs`（成功/错误码场景 + BREAKING 显式审批）+ `rules.design`（迁移回滚） |
| **前端 SaaS 控制台** | WCAG 2.1 AA 可访问性、交互一致性 | `rules.design`（`src/ui/` vs `src/features/<f>/`）+ `rules.tasks`（键盘/焦点回归） |
| **异步编排 / 数据管道** | at-least-once 幂等容错、重试安全 | `rules.specs`（失败与重试场景）+ `rules.design`（幂等键）+ `rules.tasks`（重复消费回归） |
| **早期轻量原型** | 3–5 行领域定位与优先级（短而不空） | 只保留 3 条底线：新可见行为入 spec、共享 UI 归位、核心流保回归 |

### 自查 6 个坏味道（见一条删一条）

1. **太像 PRD**（写用户画像/季度 OKR）→ 移回 `proposal` / `specs`；
2. **太像标语**（`be professional` / `focus on quality`）→ 删除或按公式重写；
3. **太像一次性任务**（`add 3 tests for export`）→ 移回单次 `tasks.md`；
4. **太像 capability 总清单** → 留给 `specs/` 与薄 catalog `specs/README.md`；
5. **太像 schema 说明**（`every change must include 4 files`）→ 那是 `schema.yaml` 的事；
6. **充斥无判断力修饰词**（尽量/注意/认真/合理）→ 删到每一行都能改变评审决策。

---

## 五、提示层 vs 钩子层分流与 7 步验证闭环

别把静态提示和检查点钩子写串：

| 字段 | 区分前后时机与 `suggest`/`auto`？ | 最佳用途 |
|---|---|---|
| `context` | 否（全量注入） | 跨 change 领域背景、质量重心、语言要求 |
| `rules.<artifact>` | 否（按 artifact ID 分流） | 单类文档的写作与审查约束 |
| `operations.{apply,archive}.guidance` | 否（轻量静态提示） | Apply/Archive 常驻短提醒（不支持 `create`/`explore`） |
| `lifecycle.{actions,triggers}` | **是**（6 内置点 + `custom.*`） | 需在节点按序触发的命名检查点动作（详见 [22](22-定制-工作流钩子与扩展注入.md)） |

### 写完必跑的 7 条真实投递验效命令

YAML 语法合法不代表配置落进了正确阶段。选一条代表性活跃 change 跑通验证闭环：

```bash
openspec validate --all                                                              # 硬检查 config 语法与 lifecycle
openspec status --change <name> --json                                               # 核对最终命中的 schema / preset
openspec instructions create --json                                                  # 核对 context 与 create lifecycle（无 operationGuidance）
openspec instructions proposal --change <name> --json | jq '{context, rules}'        # 核对 context + 仅 proposal rules
openspec instructions apply --change <name> --json | jq '{operationGuidance, lifecycle}'
openspec instructions archive --change <name> --json | jq '{operationGuidance, lifecycle}'
openspec lifecycle actions                                                           # 若配了 lifecycle，核对全量清单
```

若改了配置却没生效，按固定排查链逐级定位：**生效 root → `.yaml` 是否压过 `.yml` → `.openspec.yaml` 绑定的 schema/preset → 目标 consumer → rendered instructions**。最后记住：**好配置不是限制创造力，而是固定工程底线、释放高价值决策**——不可妥协的红线仍必须落到 `tests / 宿主 Hooks / CI`。

---

## 压缩结论

1. **强配置的三条标尺**：高杠杆、可判断（对象 + 条件 + 约束）、长期稳定；把 `clean` / `best practices` 全部删掉。
2. **写对消费者槽位**：`rules.tasks` 不会进 `apply`，`operations` 仅支持 `apply`/`archive`，`instructions archive` 不返回 `references` 或 tasks。
3. **`context` 保持精简（≤50 KB）**：不抄技术栈清单或全量 spec 目录；多语言 greenfield 用 `--language`，brownfield 手工并入并保持英文结构词。
4. **防住 YAML 隐蔽坑**：`rules:` 中含 `": "`（冒号加空格）的列表项必须加引号，否则整组 rules 被静默丢弃。
5. **条件化知识走 Context Card，改完必走验证闭环**：用 `openspec validate --all` 与 `instructions --json` 实测真实注入，不靠肉眼猜测。
