# 52 · 实战：如何正确修改 Artifacts

> 这一篇解决新手最困惑的问题：**活跃 change 里的 artifacts 到底该怎么改？** OpenSpec 采用弱约束设计——artifacts 归你所有，可以手改、可以让 AI 联动修订，改完跑 `openspec validate` 验证闭环（适用 openspec 2.4.2）。

**OpenSpec 的所有 artifacts 都是受结构化规则保护的普通文本文件：只要守住各文件的语法骨架并在改后跑通 `openspec validate`，手改、`/openspec-update-change` 联动修订与删档重建可以随时切换。**

> **阅读前提**：下文默认使用 `core` profile（含 `/openspec` 路由与 `/openspec-update-change` 等 7 个技能；只读查询用 `openspec config list` 或 `openspec config get profile`，切换与技能安装见 [01 初级篇](01-初级-先把-openspec-用起来.md) 与 [50 Claude Code 实战篇](50-实战-claude-code-里的-openspec-到底怎么落地.md)）。升级 CLI 后请先运行 `openspec update`（可先 `--dry-run` 预演；项目级仓库更新不会误改本机全局技能；升级后首次校验报新错见 [99 FAQ](99-FAQ-常见问题.md#q45-升级后-openspec-validate-突然报错了是回归吗)）。改 spec 前务必先核准 capability path，完整治理边界见 [26 高级篇](26-高级-治理边界与漂移维护.md)。

---

## 为什么需要这一篇

跑通 `/openspec-propose`、`/openspec-apply-change` 和 `/openspec-archive-change` 之后，日常开发中最常卡壳的其实是如何安全地修改进行中的文档：

| 常见困惑 | 典型问题 |
|---|---|
| **`proposal.md` 怎么改？** | 直接手改、让 AI 联动改，还是推倒重来？增删 capability 会影响哪些文件？ |
| **`specs/` 怎么调才不坏格式？** | delta spec 的操作标题、scenario 结构和退役授权有哪些硬门禁？ |
| **`design.md` / `tasks.md` 怎么同步？** | 实现中发现方案反咬原设计，如何改完还不和 proposal / specs 打架？ |
| **`.openspec.yaml` 能动吗？** | 哪些键合法，哪些键会让 `validate --strict` 直接报错？ |
| **`config.yaml` 改了会影响现有 change 吗？** | 哪些字段立刻对活跃 change 生效，改坏了怎么第一时间发现？ |

本文围绕活跃 change 中的五类 artifact 展开安全修改方法，并在文末补充修改项目级 `openspec/config.yaml` 的影响与验证速查。

---

## 修改 Artifacts 的四条路径与选择决策

面对一份需要修订的 artifact，先按改动范围与跨文件影响选择路径，再动手：

![修改 Artifacts 的四条路径决策树](figures/52-artifact-editing-decision-tree.svg)

| 路径 | 适用场景 | 优点 | 注意事项 |
|---|---|---|---|
| **路径 1 · 直接手动编辑** | 细小文字、单点明确修改（补 `Out of Scope`、勾选或微调单条 task） | 零模型开销、最快、落点精准 | 需自守格式骨架；一旦波及其他 artifact 立刻转路径 2 |
| **路径 2 · `/openspec-update-change`（推荐主路径）** | 改了方案或需求范围，需要跨 `proposal` / `specs` / `design` / `tasks` 保持自洽 | 自动做双向一致性检查，先出草案经你确认再落盘 | 只修订已有 planning artifacts，不改业务代码 |
| **路径 3 · 对话让 AI 定向修改** | 明确知道要改哪一份具体文件（重写单段、按规则补多个 scenarios） | 保持格式规范，限制修改面不乱扩散 | 落盘后人工逐行复核 diff，确认不与 proposal / tasks 矛盾 |
| **路径 4 · 废弃旧 change + 新建（或删档重建）** | 方向/目标彻底推翻，或单份 artifact 格式严重损坏 | 重开干净上下文，避免历史噪音污染 | 选 `Archive without syncing` 保留审计痕迹或直接删目录，再重开新 change |

### 何时废弃重开 vs 单文件删除重生成（唯一标准做法）

微调措辞、补背景、调 `Out of Scope` 都不需要推倒重来；只有在两类极端情况下才重建：

- **整个 change 方向彻底推翻**：用 `/openspec-archive-change` 选择 **`Archive without syncing`** 留存审计痕迹（或直接删除 `openspec/changes/<old-name>/`），再通过 `openspec new change <new-name>` 或 `/openspec-propose <new-name>` 开干净工作区。
- **仅单份 artifact 格式损坏或偏离，其余文件仍有效**：删除该目标文件后按当前 profile 重生成：

```bash
# 1. 删除需要重写的目标 artifact（以 BuildFlow 的 proposal.md 为例）
rm openspec/changes/add-task-csv-export/proposal.md
```

2. 按当前 profile 补齐该文件：
   - **`core` profile（默认）**：运行 `openspec instructions proposal --change add-task-csv-export --json`，让 AI 按最新模板与新需求重写 `proposal.md`。
   - **`custom` profile（已开启 `continue` 工作流）**：直接在对话里运行 `/openspec-continue-change`，它会按依赖图自动补齐缺失的 `proposal.md`。

---

## 主路径：用 `/openspec-update-change` 做跨文件联动修订

手动编辑与单文件 AI 改写最大的隐患是**单向思维**——改了 `design.md` 的同步/异步方案，却忘了 `proposal.md` 的 `Out of Scope` 和 `tasks.md` 的拆解还留着旧假设。`/openspec-update-change` 正是把跨文件修订锁成一次自洽操作的正式入口。

### 它做什么、不做什么

`/openspec-update-change` 会读取当前 change 的全部已有 artifacts，先向你展示起草的修订方案，**经你确认后才落盘写入**，并同步检查其他 artifact 是否仍与改动自洽：

```text
propose 产出初稿 → explore / apply 发现偏差 → /openspec-update-change 联动修订 proposal + specs + design + tasks
                                                              ↓
                                                   全部自洽、validate 通过后再 apply / archive
```

以 BuildFlow 为例：`add-qc-check` 的 `proposal.md` 写“质检员在 App 上打勾即可”，`design.md` 却设计了一套拍照 + GPS 定位验收流程。跑完 `/openspec-explore` 发现矛盾后，执行 `/openspec-update-change add-qc-check` 会同时修实 `proposal.md` 边界、补齐 delta spec 的拍照与定位 scenario，并让 `design.md` 与 `tasks.md` 全部回溯到同一套需求。

| 场景 | 正确动作 |
|---|---|
| `explore` 后发现 proposal / specs / design / tasks 互相打架 | **`/openspec-update-change`** |
| `apply` 途中发现原方案不现实，要回头改 design 与 tasks | **`/openspec-update-change`**（改完再继续 `apply`） |
| 只想做一次跨文档一致性体检（coherence review） | **`/openspec-update-change`** |
| 要创建尚未存在的 `ready` / `blocked` artifact（如补建空白 `design.md`） | 按指令运行 `openspec instructions "<artifact-id>" --change "<name>" --json`（`custom` profile 可用 `/openspec-continue-change`），**不是 update** |
| 整个 change 的核心意图已经彻底变化 | 另起新名称运行 `openspec new change "<new-change-name>"`（或重新 `/openspec-propose`），**不是 update** |

### `specs/` glob 缺文件的双护栏

`specs` 的输出路径是 glob 模式（`specs/**/*.md`），不是固定单文件。`/openspec-update-change` 对此设置了严格护栏：

| 情形 | 规则 |
|---|---|
| 修改已有 delta spec | 只编辑 `artifactPaths.<id>.existingOutputPaths` 中列出的**具体文件路径**，绝不把 glob 模式字符串本身当写入目标 |
| 该 glob artifact 已部分填充（`existingOutputPaths` 非空），但某个新增 capability 确实缺少对应的 `spec.md` | 这是 `/openspec-update-change` 唯一允许新建文件的例外口子，必须走完两道护栏：<br/>① **起草前查指令与依赖**：先调 `openspec instructions "<artifact-id>" --change "<name>" --json` 获取模板与规则；若返回 `skipped: true` 绝不创建；读取磁盘上的上游依赖，若有必需的非 `skipped` 依赖缺失则停下来让用户恢复。<br/>② **确认后写入前二次复核与防覆盖**：展示起草内容并获确认后，真正落盘前**再次刷新 `status` 与 `instructions`**，确认该 artifact 仍未 `skipped` 且仍处于部分填充状态，校验目标路径匹配 `outputPath` 且解析 symlink 后严格落在 `changeRoot` 内，并使用**目标已存在即失败（fail-if-exists）**方式创建，任一项不符立即停止，绝不覆盖已有文件。若 `existingOutputPaths` 本身为空，则交给 `openspec instructions` 或 `/openspec-continue-change`。 |

> **中性归档交接**：当所有规划 artifacts 已就绪且代码任务全部完成时，`/openspec-update-change` 在收口阶段只会提示你审查已完成的工作并发起归档（走 `/openspec-archive-change`），而不再硬推处于维护模式的终端 CLI `openspec archive`。

---

## 逐类修改实战指南

### 1. 修改 `proposal.md`（范围变动、Capabilities 增删）

文件路径：`openspec/changes/<change-name>/proposal.md`。`proposal.md` 定义整个 change 的边界与受影响 capabilities，编辑时必须守住顶层标题（`# Proposal:`）与四大核心段落：

```markdown
# Proposal: Add Construction Task CSV Export

## Why
Project managers and site supervisors need to export filtered construction task records to CSV
for offline milestone reconciliation and weekly progress reviews with client representatives.

## What Changes
- Add an "Export CSV" action on the Construction Tasks page
- Export all construction tasks matching the active filter criteria
- Restrict CSV export to authorized project staff

## Capabilities

### New Capabilities
<!-- None -->

### Modified Capabilities
- `task-tracking`: Add filtered construction task CSV export for authorized project staff

## Impact
- Frontend: `src/tasks/TaskListPage.tsx`, `src/tasks/api/exportTasksCsv.ts`
- Backend: `src/tasks/server/exportTasksCsvHandler.ts`
```

需要防范围蔓延或说明总体路线时，可以自加 `## Out of Scope` 与 `## Approach`（模板未强制，但对控边界极有效）。日常有四类高频改法：

#### 场景 A：补强 `Why` 与细化 `Out of Scope`（手改最快）

把笼统句子改成可核对的业务痛点与具体不做项：

```markdown
<!-- 改前：过于模糊 -->
## Why
Users want to export tasks.

## Out of Scope
- Advanced features

<!-- 改后：明确角色、痛点与排除边界 -->
## Why
Project managers and site supervisors manually copy-paste filtered construction tasks page by page
for weekly client reports (30+ minutes per report) and need a one-click CSV export.

## Out of Scope
- XLSX export (CSV only in this change)
- Scheduled/automated exports and email delivery
- Custom column selection (fixed column set)
```

#### 场景 B：增删 `## Capabilities` 或遇到范围蔓延

- **增删 `## Capabilities`**：`proposal.md` 列出的每个 capability path 都对应一份 `specs/<capability-path>/spec.md`。只要增删了 capability，务必跑 `/openspec-update-change` 同步补齐或清理对应的 delta spec 与 `tasks.md`。
- **需求突然扩大时优先拆新 change**：例如做到一半，业务方提出“顺便支持带签章排版的 PDF 导出”。不要撑爆当前 `What Changes`，保持当前 change 只交付 CSV，另开新 change 推进：

```text
/openspec-propose add-signed-task-pdf-export
```

#### 场景 C：实现途中技术路线转向

发现超大型工地（10k+ 任务）同步生成 CSV 会阻塞 UI，需要改为异步后台任务时，在 `proposal.md` 记录变更原因并立刻用 `/openspec-update-change` 同步刷新 `design.md` 与 `tasks.md`：

```markdown
## Approach
**Updated approach** (discovered during implementation; replaces synchronous on-demand download):
- Run CSV generation as a background job with progress indicator and 5-minute timeout
- Provide a download link once generation completes

**Reason for change**: Synchronous export blocks the UI for mega-project datasets (10k+ tasks).
```

> **常见手改雷区**：① 删掉 `## Why` / `## Capabilities` 等核心标题；② 把库名、事件回调（如 `Use Papa Parse with onClick handler`）塞进 `## What Changes`——`What Changes` 只写“做什么”，实现手段放 `## Approach` 或 `design.md`。

---

### 2. 修改 `specs/`（delta spec 规则、scenario 完整性与 capability 退役）

#### 改 spec 前先定位 capability path

`spec-driven` 把 capability 的完整相对路径作为身份标识：`changes/<change>/specs/<path>/spec.md` 只会同步到 `openspec/specs/<path>/spec.md`。动笔前先核准 path 与现有 requirement 标题：

```bash
openspec list --specs --json
openspec show <candidate-path> --type spec --json --requirements
openspec show <candidate-path> --type spec --json --requirement <n>   # 仅在 MODIFIED/REMOVED/RENAMED 时拉取完整块
```

| 这次实际变化 | 应编辑什么 |
|---|---|
| 已有 capability 的可观察行为改变 | 同 path 下的 delta spec，写完整 requirement contract |
| 新的独立行为合同 | 新 path 下的 delta spec，并写可读的 `## Purpose` |
| 纯重构、换实现、文档/工具链调整 | `.openspec.yaml` 设 `skip_specs: true`，并移除全部 delta spec 文件 |
| 拆分、合并或迁移 capability path | 停止当普通编辑处理；先收敛活跃 changes，按 [26 高级篇](26-高级-治理边界与漂移维护.md) 做受控 rebaseline |

#### delta spec 四类合法操作标题与编辑示范

所有 requirement 必须落在以下四类 H2 标题之一：

- `## ADDED Requirements`
- `## MODIFIED Requirements`（必须携带完整 requirement 与原有 scenarios，避免触发 scenario-loss 拦截）
- `## REMOVED Requirements`（名称必须与主 spec 基线精确匹配，并写明 `**Reason**` 与 `**Migration**`）
- `## RENAMED Requirements`

当某个 requirement 漏了边界场景时，可以直接手补或让 AI 局部补充（例如在对话框里说：“请在 `specs/task-tracking/spec.md` 的 `Filtered Task CSV Export` 下补充空列表、超过 10,000 行上限、以及导出失败提示三个 scenarios，保持 delta spec 格式”）：

```markdown
### Requirement: Filtered Task CSV Export
The system SHALL allow authorized project staff to export all construction tasks matching the active filter criteria as a CSV file.

#### Scenario: Export filtered tasks succeeds
- **WHEN** an authorized project staff user filters the Construction Tasks page and clicks Export CSV
- **THEN** the system downloads a CSV file containing all matching construction tasks

#### Scenario: Export returns header-only CSV when filter matches zero tasks
- **WHEN** an authorized project staff user clicks Export CSV while no tasks match the active filters
- **THEN** the system downloads a CSV containing only the header row and displays an empty-export notice
```

> **禁止自造类操作标题**：写成 `## DEPRECATED Requirements`、`## Add Requirements` 这类像操作段但不合法的标题会被判定为 **ERROR**（`validate` 直接报错、`archive` 拒绝合并）。如需补充说明，使用不含 `Requirements` 的标题如 `## Notes` 或 `## Behavior`（其中孤立 requirement 仅触发 WARNING）。修改已有 capability 时也不要在 delta spec 中写 `## Purpose`，它会被静默忽略。

#### scenario 完整性与严格校验细则

1. **必须包含触发步与结果步**：每条 `#### Scenario:` 正文都必须写明触发条件（`WHEN` 或 `GIVEN`）与可观察结果（`THEN`）。只写 `AND` 或整段散文会触发 **WARNING**——普通 `validate` 仍通过，但 `validate --strict` 会直接失败，主 spec 与 delta spec 走同一套检查。
2. **超长 requirement 正文告警**：`ADDED` requirement 正文超过 500 字符会报 WARNING；`MODIFIED` requirement 正文总长超过 500 字符**且比主 spec 基线更长**时也会报 WARNING，以便 `validate --strict` 拦住不断膨胀的 requirement（缩短已有超长 requirement 不会误报）。
3. **delta spec 顶部 YAML frontmatter 豁免**：合法的 YAML frontmatter 不会在 `validate --strict` 下报错，归档也不会将其算作未应用散文警告，仅打印提示说明 frontmatter 不会带入主 spec。

#### capability 退役（`retire_capabilities: true` 三分支排查）

当 delta `REMOVED` 了某个主 spec 的最后一条 requirement 时，归档会严格审计主 spec 剩余内容。假设待退役的旧主 spec 尾部带有未归属章节：

```markdown
## Requirements

### Requirement: Legacy Task PDF Export
The system SHALL allow authorized project staff to download the current task page as a static PDF snapshot.

#### Scenario: Export current page as PDF
- **WHEN** an authorized project staff user clicks Export PDF
- **THEN** the system downloads a static PDF snapshot of the visible page

## Notes

Owned by the field reporting team.
```

此时归档会按三种分支处理：

| 重建结果 | 正确处理 |
|---|---|
| 只剩标准 `## Purpose` / 空壳，且未声明授权 | CLI 提示在合法 `.openspec.yaml` 中加入 `retire_capabilities: true` |
| 主 spec 仍有 `## Notes`、孤立段落或章节等未归属内容 | 归档列出 blocking lines 并阻断；此时强加 `retire_capabilities: true` 也不会放行 |
| 已写 `retire_capabilities: true`，但 `.openspec.yaml` 校验无效或授权状态变更 | CLI 拒绝删除文件并报告具体原因 |

遇到未归属内容阻断时，按三步清理：

1. 打开 CLI 点名的 **main spec**（`openspec/specs/<path>/spec.md`），而不是只改 delta。
2. 将仍有行为意义的内容迁入 `## Purpose` 或某个正式 requirement，无意义备注经 review 删除（不要靠机械改名 `## Notes` 蒙混）。
3. 重新跑 `validate` 与归档；确认只差删除授权后再添加 `retire_capabilities: true`。

> 阻断输出默认展示前 3 条 blocking lines（替换控制字符、单行截断 200 字符，其余以计数汇总），失败时主 spec 与活跃 change 均保持原样；requirement 或 scenario 折行正文里以 `<` 开头的普通文本（如 `<args> are passed on`）不会被误判为原始 HTML 块，只有真正的 CommonMark HTML 块或独占一行的标签才会触发阻断。

---

### 3. 修改 `design.md`、`tasks.md` 与 `.openspec.yaml`

一条通用的修改分流准则是：**行为承诺变了改 delta spec，技术路径变了改 `design.md`，执行拆解变了改 `tasks.md`，change 元数据变了才碰 `.openspec.yaml`**。

#### 修改 `design.md`：代码现实反咬原设计时当场回修

在 BuildFlow 实现 CSV 导出时，如果发现列表接口默认带 `LIMIT 20` 分页，不能只改后端代码，必须立刻更新 `design.md` 的 `Decisions` 与 `Risks / Trade-offs`（必要时通过 `/openspec-update-change` 联动补一条 task）：

```markdown
### Decision: Use a dedicated non-paginated cursor query for CSV export
Reuse the task filter schema from the list API, but execute a separate streaming query cursor
without the UI's `LIMIT 20` pagination so exported reports include every matching task.

## Risks / Trade-offs
- [Large filter windows increase DB read duration] -> Stream rows via cursor and enforce a 10,000-row safety cap
```

> **行尾保持**：CLI 写回文件时会保持原有行尾（CRLF 文件写回仍是 CRLF，仅新建文件使用 LF），在 Windows 仓库手改或让 AI 重写 artifact 不会产生整文件换行噪声 diff。

#### 修改 `tasks.md`：可追踪不等于可验证

推进实现时及时勾选 checkbox，遇到新任务就地拆细。务必留意两点：

1. **缩进子任务同样计入进度**：无论是顶层 `- [ ] 1.1` 还是缩进子任务 `  - [ ] 1.1.1`，都会被进度解析器计入任务总数，留一个未勾的子任务就会阻止状态显示完成。
2. **每条任务内嵌验收标准**：只写动作名称虽然可追踪，却无法指导验收；每条实现 checkbox 应在同一行写明验证方式（test、command、可观察行为或交付产物），跨多条任务的端到端检查单列到末尾 `Integration Verification`：

```markdown
<!-- 不推荐：只可追踪，不可验证 -->
## 1. Export
- [ ] 1.1 Implement CSV export
- [ ] 1.2 Add tests

<!-- 推荐：每条自带 verify 契约 -->
## 1. Export
- [ ] 1.1 Implement filtered CSV export — verify: API integration test returns only rows matching status/date filters
  - [ ] 1.1.1 Add non-paginated streaming cursor path — verify: integration test exports rows beyond page 1
- [ ] 1.2 Add authorization guard — verify: unauthorized request returns 403 and creates no export

## 2. Integration Verification
- [ ] 2.1 Exercise UI → API → download end to end — verify: `pnpm test:e2e -- --grep "filtered CSV export"` passes
```

#### 修改 `.openspec.yaml`：白名单键、`x-*` 扩展与 `skip_specs`

`.openspec.yaml` 一般不手工改动，只在需要调整 schema/preset 绑定、声明跳过 spec、授权 capability 退役或附带追踪编号时编辑。官方白名单键共有 **8 个**：`schema`、`preset`、`created`、`goal`、`affected_areas`、`initiative`、`skip_specs`、`retire_capabilities`（其中 `schema` 与 `preset` **二选一必填且互斥**——使用共享 preset 时只写 `preset:` 不写 `schema:`，避免 collection 升级时冲突；详见 [21](21-高级-config-schema-与项目边界.md) 与 [24](24-高级-多仓协作.md)）。

```yaml
schema: spec-driven           # 与 preset 二选一必填（绑定共享 preset 时改为 preset: strict-tdd）
created: 2026-11-21
x-tracker: BF-412             # 合法：小写 x-* 自定义扩展键，validate --strict 放行
# X-Tracker: BF-412           # 非法：大写前缀算未知键，status/validate 告警，--strict 失败
# skip_specs: true            # 仅用于纯重构/文档等无行为变更的 change，且必须删除所有 delta spec 文件
# retire_capabilities: true   # 仅在清理完主 spec 未归属内容、确认删除整个 capability 时声明
```

凡白名单之外的键（包括大写的 `X-Tracker`、裸 `x-` 或含空格的 `x- tracker`）都不会被静默忽略，会在 `status`、`validate` 与 `archive` 中点名告警，并在 `validate --strict` 中直接失败。

---

### 4. 改后验证闭环

无论走手改、AI 局部修订、`/openspec-update-change` 还是删档重建，改完后务必跑这两条命令收口：

```bash
openspec status --change add-task-csv-export --json                # 确认 artifact DAG 状态与就绪项
openspec validate add-task-csv-export --type change --strict       # 严格检查 delta spec、scenario 与元数据
```

- **`openspec status`**：确认改完后没有把必需 artifact 删成缺失态，且目标依赖关系正常。
- **`openspec validate --strict`**：一次性拦截非法操作段标题、scenario 缺失 `WHEN`/`THEN`、requirement 超长膨胀、`.openspec.yaml` 未知键以及 `MODIFIED` 丢失原有 scenario 等问题。

两条全部通过，再回到 `/openspec-apply-change` 继续实现，或进入 `/openspec-archive-change` 结案归档。

---

## 补充：修改 `openspec/config.yaml` 的影响与验证速查

`openspec/config.yaml` 是**项目级配置**，不属于单个 change 的 artifact（写作心法见 [23 高级篇](23-高级-config-yaml-怎么写到真正好用.md)，10 个顶层字段的完整规格与解析宽严差异见 [`_faq_on_digested/13` · `config.yaml` 顶级字段全览](../_faq_on_digested/13_how_to_design_maintain_config_yaml/03-config-yaml-fields-reference.md)，近期升级变更见 [`_faq_on_digested/16` · v2.2–v2.4 发布说明](../_faq_on_digested/16_upgrade-openspec-cli-and-projects/releases/v2.2-v2.4.md)）。如果你在推进 change 的中途调整了 `config.yaml`，只需记住三条影响与排查规则：

1. **大部分字段实时生效，仅 `schema:` 与默认 preset 绑定在建 change 时锁定**：`context`、`rules`、`operations.{apply,archive}.guidance` 与 `lifecycle:` 在每次调用 `openspec instructions` 时都是实时直读，改动会立刻作用于所有现存活跃 change；只有 `schema:` 或默认 `presets:` 首项在 `openspec new change` 时写入 `.openspec.yaml`（`schema:` 或 `preset:`），已建好的 change 不会因你修改 `config.yaml` 而自动切换绑定。
2. **`rules:` 里包含 `": "`（冒号加空格）必须整条加引号**：YAML 会把裸写 `": "` 的列表项解析成 key/value mapping 而不是字符串，导致该 artifact 整组 rules 被丢弃并在 stderr 告警：

```yaml
# 错误：裸冒号+空格会被解析成 mapping，整组 tasks rules 被忽略
rules:
  tasks:
    - Note: run unit tests before marking done

# 正确：整条字符串加引号
rules:
  tasks:
    - "Note: run unit tests before marking done"
```

3. **改后三步速查**：`openspec validate --all` 会对不可读、YAML 语法损坏或 `lifecycle:` 非法的配置文件直接以退出码 `1` 硬失败（单项 `validate` 不检查 `lifecycle:`），改完按顺序执行：

```bash
openspec validate --all                                                               # 抓 config.yaml 语法与 lifecycle: 严格错误
openspec lifecycle actions                                                            # 若配了 lifecycle:，核对解析后的动作清单
openspec instructions proposal --change add-task-csv-export --json | jq '.context, .rules'  # 核对实际注入结果
```

（若改过 `schema:`，再运行 `openspec schemas` 与 `openspec schema which <schema-name>` 确认解析层级。）

---

## 常见踩坑对照表

| 踩坑 | 典型现象 | 根因 | 正确做法 |
|---|---|---|---|
| **只手改单份文件不联动** | `design.md` 已改成异步任务，`proposal.md` 与 `tasks.md` 还写着同步下载 | 手改单向思维导致跨 artifact 语义分裂 | 凡涉及范围、行为或方案的实质改动，统一用 `/openspec-update-change` 联动修订 |
| **delta spec 自造标题或写成全量** | `validate` 直接报 ERROR，或审阅时看不出增量变化 | 使用了 `## DEPRECATED Requirements` 等非标操作段，或把主 spec 全文重抄 | 严守 `ADDED` / `MODIFIED` / `REMOVED` / `RENAMED` 四段，改前先 `openspec show` 对齐基线 |
| **Scenario 缺少 `WHEN`/`GIVEN` 或 `THEN`** | 普通 `validate` 过关，一进 CI 的 `validate --strict` 就红灯 | 只写散文或只有 `AND` 行，缺少触发步与结果步断言 | 每条 scenario 显式写出触发步（`WHEN`/`GIVEN`）和结果步（`THEN`） |
| **`tasks.md` 漏看子任务或漏写验收标准** | 顶层任务全勾了，`status` 仍不显示完成；实现后不知如何验收 | 缩进子任务同样计入完成进度；任务只写动作没写 `verify:` | 核对全部缩进 checkbox，并在每条实现任务同行写清 `— verify: ...` |
| **`.openspec.yaml` 键名不合规或强行退役** | `validate --strict` 报未知键；加了 `retire_capabilities: true` 仍被阻断 | 写了 `X-Tracker` 等非小写 `x-*` 键；主 spec 残留 `## Notes` 等未归属内容 | 扩展键严格用小写 `x-*`；退役前先清理 main spec 的未归属内容再加授权 |
| **`config.yaml` 规则含未加引号 `": "` 或语法错** | 某组 `rules` 神秘失效，或团队校验失败 | YAML 把裸 `": "` 列表项解析为 mapping；未跑全量配置校验 | 含 `": "` 的规则整条加引号，改后必跑 `openspec validate --all` 与 `instructions` 抽查 |

---

## 压缩结论

1. **按改动幅度选路径**：小措辞手改，单段重写用 AI 辅助，跨文件实质调整走 `/openspec-update-change`，方向全偏再删档重建。
2. **改 spec 先认准 capability path**：先查 `openspec list --specs` 与 `openspec show <path> --type spec`，再写 `ADDED` / `MODIFIED` / `REMOVED` / `RENAMED` delta spec，严禁自造操作标题。
3. **每条 scenario 与 task 都要可验证**：scenario 必含 `WHEN`/`GIVEN` 与 `THEN`，task 同行写清 `verify:`，并留意缩进子任务同样计入完成度。
4. **退役与元数据宁严勿松**：`.openspec.yaml` 自定义字段只用小写 `x-*`；`retire_capabilities: true` 不是绕过开关，须先清理主 spec 未归属内容。
5. **改完必走验证闭环**：改 change artifact 后跑 `openspec status` 与 `openspec validate <name> --type change --strict`；改 `config.yaml` 后跑 `openspec validate --all` 与 `openspec instructions` 确认实时注入。
