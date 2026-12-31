# Workflow Templates

## 模板是 agent 操作手册源码

OpenSpec CLI 负责保存和解释状态，但真正执行“读用户意图、调用命令、写 artifact、修改代码”的是宿主 coding agent。workflow templates 就是 agent 的操作手册源码。

这点很容易误解。`apply`、`sync`、`verify` 等模板不是 TypeScript 里的硬编码执行流程；它们由 init/update 投递到不同 agent 的指令文本。agent 读到这些指令后，调用 `openspec status --change "<name>" --json`、`openspec instructions <artifact> --change "<name>" --json`、`openspec validate` 等 runtime API；然后由模型和工具执行实际写入。

所以 workflow templates 位于两层之间：

```text
OpenSpec CLI runtime API
  → status/instructions/validate/new change
workflow template
  → 告诉 agent 如何串这些 API
宿主 coding agent
  → 推理、写文件、跑测试、报告结果
```

## 当前 profile workflows

下面这些 workflow id 来自 `src/core/profiles.ts` 的 `ALL_WORKFLOWS`（共 12 个），会被 `profile` 机制选择并投递成标准 skill（1.x 曾同时经 `delivery` 投递成 command，v2.0.0 起已移除）。v2.2.0 起另新增不属于 `ALL_WORKFLOWS` 的统一入口技能 **`router`**（`ROUTER_WORKFLOW = 'router'`，技能名 `openspec`，见 `router.ts`），只要 `profile` 非空就通过 `withRouter()` 自动随行安装（`SKILL_WORKFLOWS` 共 13 个）。`router` 附带三个 `references/`：`answers.md`、`where-things-stand.md`，以及 v2.4.1 新增的 `project-config.md`（来自 `project-config.ts`，专门承接对 `openspec/config.yaml` 的编辑指引）。

| workflow | 模板文件 | 角色 |
|----------|----------|------|
| `explore` | `explore.ts` | 探索和澄清（SKILL.md 1,029 词，另附 `references/create-change.md` 与 `references/project-recovery.md`；v2.5.0 回补创建失败即停、自定义 schema 路径、写文件时套用 preset context/rules） |
| `propose` | `propose.ts` | 一次性创建 change 并生成规划 artifact |
| `new` | `new-change.ts` | 只创建 change scaffold |
| `continue` | `continue-change.ts` | 创建下一个 ready artifact |
| `ff` | `ff-change.ts` | fast-forward 生成剩余 artifact |
| `apply` | `apply-change.ts` | 按 tasks 实施 |
| `sync` | `sync-specs.ts` | agent-driven 同步 delta specs 到主 specs |
| `verify` | `verify-change.ts` | 验证实现与 artifacts 一致 |
| `archive` | `archive-change.ts` | 收尾归档 |
| `bulk-archive` | `bulk-archive-change.ts` | 批量归档 |
| `onboard` | `onboard.ts` | 引导式端到端体验 |
| `update` | `update-change.ts` | 修订已有 planning artifacts，保持一致性 |

`profile` 只决定安装哪些 workflow；模板本身定义 agent 的动作顺序和 guardrails。

## planning 模板：动作而非阶段

`propose` 是默认 quick path：创建 change，并持续生成 artifact，**直到 `applyRequires` 及其整个 `requires` 依赖闭包都存在**（`propose.ts:130` 明确写着 "not just `apply.requires`"；保留的 1.x command 模板对应 `:296`）——只满足 apply 的前置不够，因为 `status` 只看文件是否存在。它适合用户已经有比较明确意图，想快速得到完整规划。

`new` 只创建 change scaffold，不生成 artifact 内容。它把“创建实例”和“生成内容”拆开，适合先占位、手动推进或显式选择 schema（注：早期 `--initiative` 选项已在 v1.5.0 移除，传入会报 `initiative_option_removed`）。

`continue` 是 incremental path：每次只推进一个 ready artifact。它体现 artifact DAG 的增量工作流：先 `status --json` 找 ready artifact，再 `instructions <artifact> --json` 获取执行包。

`ff` 是 fast-forward path：批量生成剩余 artifact。它和 `propose` 相似，但语义更偏“已有 change，快速补齐剩余规划”。

| workflow | 创建 change | 生成 artifact | 粒度 |
|----------|-------------|---------------|------|
| `propose` | 会 | 会，直到 `applyRequires` + 依赖闭包齐备 | 快速完整 |
| `new` | 会 | 不会 | scaffold |
| `continue` | 不一定 | 一次一个 | 增量 |
| `ff` | 可用于已有 change | 多个 | 批量推进 |

这四个模板共同解释了 agent workflow “动作而非阶段”的体验：用户可以从不同粒度切入同一条 artifact DAG。技能名统一为 `openspec-*`；Claude Code 等按 `/openspec-*` 调用，Codex 按 `$openspec-*`（1.x 的 `/opsx:*` 命令文件已在 v2.0.0 移除，不是通用入口）。

## update：修订而非推进

`update` 是 planning artifact 修订器，**绝不改代码**。它和规划类四个模板的职责不同——那些模板推进 build frontier（创建新 artifact），`update` 在已有 frontier 内修订已有文件。

关键约束：
- 只编辑 `existingOutputPaths` 中的已有文件，不创建新 artifact、不在 glob 下新增文件
- 每次修改前必须经用户确认
- 修订后双向检查所有已有 artifact 的一致性（改 proposal → check specs/design/tasks，反过来也成立）
- 如果修改改变了 change 的意图而非精炼细节，建议用 `/openspec-new-change` 重新开始

`update` 填补了两个重要场景的官方 workflow 空白：① Explore 中做了决策 → 需要更新 artifacts；② Apply 中发现 design 问题 → 需要回修 artifacts。详见 `../workflows/12-update.md`。

## implementation 与 closeout 模板

`apply` 模板消费 `openspec instructions apply` 的结果。它关注 apply gate 是否 blocked、`trackingFiles` 是否可读、implementation 时是否需要更新 artifacts；同时读取项目 `context` 与 `operations.apply.guidance`。当前 skill 在任务文件里勾选，循环结束后重跑一次 apply；`tasks[]` 已 deprecated。artifact `rules.*` 只服务 artifact 生成，不会成为 Apply 的 operation 指令。具体 apply gate 源码机制见 `../internal-spec-driven/03-apply-实施执行.md`。

`sync` 是 agent-driven spec merge，不是 CLI archive。模板要求 agent 选择 change、用 `status` 获取 delta spec path、读取 delta spec 和主 spec、智能应用 ADDED/MODIFIED/REMOVED/RENAMED，并保留 change active。main spec root 按 store-aware root selection 解析；不要再把已废止的 `workspace-planning` gate 当作当前 guardrail。

`verify` 用来检查实现是否与 proposal/specs/design/tasks 一致。它从 `trackingFiles` 读任务与 checkbox，计数取 `progress`。它不是 `validate` 的替代：`validate` 检查 OpenSpec 文档结构，`verify` 让 agent 审查代码实现、测试、任务完成度和 artifact coherence。

`archive` 模板（`src/core/templates/workflows/archive-change.ts`）是 agent 层的收尾操作手册——**它绝不调用 `openspec archive <name>` CLI 命令**，而是由 agent 串联查询、智能合并与目录移动：

1. 调用 `openspec instructions archive --change "<name>" --json`（advisory 读取项目 `context` 与 `operationGuidance`，失败不阻塞归档）。
2. 调用 `openspec status --change "<name>" --json` 检查 artifact 完成度，拿到 `planningHome`、`changeRoot`、`artifactPaths`。
3. 调用 `openspec list --json` 核验 schema 追踪任务的 `totalTasks` / `completedTasks`。
4. **在写入任何主 spec 之前**预检 `<planningHome.changesDir>/archive/<target-name>` 是否已存在（v2.1.1 `#2277`；冲突则立即停止，不写主 specs、不移动 `changeRoot`），并基于 `artifactPaths.specs.existingOutputPaths` 评估每个 capability 的 delta 同步状态（移除某 capability 最后一个 requirement 时需 `.openspec.yaml` 声明 `retire_capabilities: true`）。
5. 如用户选择同步：先再次检查归档目标目录未冲突，调一次 `openspec instructions specs --change "<name>" --json` 获取 `specs` 规则快照，随后 inline 执行 `openspec-sync-specs` 技能或由 agent 自行做智能 delta 合并（若因未安装 sync 技能而 inline 自合并，须遵守其退役护栏并在合并后跑 `openspec validate --specs`，`#1977`），再逐个 capability 复核主 spec 结构与同步完整性。
6. 最终在再次确认目标目录不存在后，用 shell `mkdir -p "<planningHome.changesDir>/archive"` + `mv "<changeRoot>" "<planningHome.changesDir>/archive/<target-name>"` 完成移动。

务必区分两条归档路径：`openspec archive <name>`（`src/core/archive.ts`）是人类/脚本直接运行的确定性 CLI 命令（v2.3.0 `#2326` 起 `--help` 明确声明其合并逻辑处于维护模式，AI agent 应走 `archive` 技能；原本唯一调用该 CLI 的 `onboard.ts` Phase 10 亦已在 `#2328` 改为委托 `/opsx:archive` 技能）；`archive-change.ts` 正文提到 `openspec archive` 仅用于说明日期前缀与空 capability 规则同 CLI 对齐。真正做程序化 requirement-block 解析、分析空 capability 的 orphan/Notes、列 blocking lines 的是 `src/core/archive.ts`（详见 `../internal-spec-driven/04-archive-归档合并.md`）。

`bulk-archive` 面向多个 completed changes。它的风险不在单个 merge 算法，而在选择和确认：哪些 changes 完成、哪些跳过、是否逐个验证、失败时如何报告 partial results。

## onboard 与 feedback 的特殊性

`onboard.ts` 不是普通业务命令，而是引导式端到端体验。它同时包含教学叙述和实际 workflow 操作，目标是带用户走完一次真实工作流，并解释 proposal/spec/design/tasks 的角色。维护它时要把它当 prompt 和产品 onboarding 文案的组合体。

`feedback.ts` 是特殊的 workflow template module，但它当前不在 `ALL_WORKFLOWS` / profile selection 里，不随 core/custom workflow profile 一起安装。它和 `src/commands/feedback.ts` 的 CLI 实现不同：template 指导 agent 收集、整理、匿名化反馈；CLI feedback command 用 GitHub CLI 或 manual URL 提交 issue。它更适合和 `../mechanisms/05-cli-infra.md` 一起理解。

## 工程洞察

- CLI 提供 deterministic runtime API，template 提供 agent 操作策略，两者分层让行为可解释但不完全硬编码。
- expanded workflows 不是新状态机，而是围绕同一套 status/instructions API 的不同操作粒度。
- template 是跨工具复用的 workflow 语义；tool delivery 再把它投递成不同 agent 的 skill 外壳（1.x 另有 command 外壳，已于 v2.0.0 移除）。
- 修改 template 会改变 agent 行为，即使 TypeScript 源码没有变化，也应当视为产品行为变更。
- **当前模板契约**：① propose/continue/ff 写完 artifact 后从磁盘重读依赖文件；② 同级 ready artifact 的推荐顺序由 schema 声明顺序决定（内置为 specs 后 design，二者仍可并行）；③ schema artifact `instruction` 是生成时的权威指令；④ `skip_specs: true` 会把 specs 设为显式 skipped，不再把无 spec-level 变化的 change 卡住（①②③④）；⑤ propose 聚焦 planning，澄清 material ambiguity 后再建 change，实现交给 apply。
- **引导补强**：propose/ff 起草 artifact 前先检查相关项目代码、测试、文档——计划反映现有实现，而不是把发现推迟成实施任务；explore 的提问依赖感知（先查代码库，再问 repo 自己答不了的事实，并推荐默认值）。
- **spec-inventory guidance**：`openspec list --specs` 此前没有出现在任何生成的 skill/artifact 指令里——agent 被要求「先读现有 specs」时却枚举了 changes。现在 explore 模板（含 skill 与保留供清理比对的 1.x command 模板）同时列出 spec inventory 与 change list 并区分二者；proposal/specs 指令里「研究现有能力」「delta 路径匹配现有 spec」两步带 `--store "<id>"`；capability 读取用 `openspec show "<spec-id>" --type spec --json --no-scenarios`。filtered read 只是概览——agent 决策前仍需读完整 spec（含 scenarios）。

## 源码锚点

| 机制 | 路径 |
|------|------|
| workflow 模板（含 `update-change.ts`） | `src/core/templates/workflows/` |
| skill template facade（及旧 command 模板兼容导出） | `src/core/templates/skill-templates.ts` |
| template 类型 | `src/core/templates/types.ts` |
| router 入口、config 编辑指引与 Create 检查点 | `src/core/templates/workflows/router.ts`、`src/core/templates/workflows/project-config.ts`、`src/core/templates/workflows/create-checkpoint.ts` |
| template 到 skill content（及旧 command 比对） | `src/core/shared/skill-generation.ts` |
| workflow profile | `src/core/profiles.ts` |
| runtime API | `src/commands/workflow/` |

## 测试锚点

- `test/core/templates/`
- `test/core/shared/`
- `test/commands/artifact-workflow.test.ts`
