# 答案：Propose 如何走到 Apply-Ready

## 一句话

`propose` 不是“写一份 `proposal.md`”这么窄，而是**创建 change → 由 CLI 解释 DAG 状态 → 由 agent 循环写出每个 artifact → 直到满足 apply 门槛（required set）**。**CLI 只管容器、状态与操作包，内容创作全由 agent 完成。**

![Propose 到 apply-ready 的流程](figures/propose-to-apply-ready.svg)

> **v2.3 / v2.4 两个关键细节**：① 创建前首选 `openspec instructions create --json` 预检权威 `root.path` 与 `lifecycle` 的 `change.create.{before,completed}` 钩子（`context --json` 仅作旧 CLI 无 `root` 字段时的回退）；② 使用 `preset` 时，`.openspec.yaml` 记录的是 `preset:` 而非 `schema:`。无 spec-level 变化时可声明 `skip_specs: true`（若 schema 不生成 `specs/` 则自动写入）；`instructions apply` 在缺 delta 且未标 `skip_specs` 时告警，前置缺失时给出完整 `missingPrerequisites` 链。

图中编号说明：

| 编号 | 名称 | 在流程里做什么 |
|---|---|---|
| PRP-01 | change input | 用户或 Explore 给出 change name/description，propose 从已收敛的目标开始。 |
| PRP-02 | new change | agent 运行 `openspec new change "<name>"` 创建 change 容器。 |
| PRP-03 | metadata/schema | CLI 写 `.openspec.yaml`，记录 resolved schema、created date 和可选 metadata。 |
| PRP-04 | status DAG | agent 运行 `openspec status --change "<name>" --json`，CLI 构建 artifact DAG 状态。 |
| PRP-05 | ready artifact | agent 从 status JSON 找到当前 `ready` 的 artifact，例如 `proposal`。 |
| PRP-06 | instructions JSON | agent 运行 `openspec instructions <artifact> --change "<name>" --json` 获取操作包。 |
| PRP-07 | read dependencies | agent 按 `dependencies` 读取已完成 artifact 作为上下文。 |
| PRP-08 | write artifact | agent 用 `template`、`instruction`、`context`、`rules` 生成内容并写到 `resolvedOutputPath`。 |
| PRP-09 | status loop | 写完后重新运行 `status --json`，让 CLI 重新解释哪些 artifacts done/ready/blocked。 |
| PRP-10 | required set gate | 检查 `applyRequires` 及其沿 `requires` 边的传递闭包（required set）是否全部为 `done`、`skipped` 或已记录条件跳过。 |
| PRP-11 | final status | apply gate 满足后显示最终 `openspec status --change "<name>"` 给人看。 |
| PRP-12 | apply instructions | 宿主 apply workflow 会调用 `openspec instructions apply --change "<name>" --json`。 |
| PRP-13 | contextFiles/tasks | apply instructions 返回 artifact context files、project `context`、`operations.apply.guidance`、task progress 和 pending tasks。 |
| PRP-14 | apply-ready handoff | agent 可以开始实施 tasks；propose 阶段到此结束。 |

PRP-04、PRP-06、PRP-10 的细节分别展开在：

- [`answer-prp04.md`](answer-prp04.md)
- [`answer-prp06.md`](answer-prp06.md)
- [`answer-prp10.md`](answer-prp10.md)

如果关心 `apply` 能否低改造用于 agent、Markdown、skill、command 等非代码产物，见三种借用路径总览：[`answer-agent-md-apply.md`](answer-agent-md-apply.md)。

另外，从 MD/TS 交替协作的视角重新组织了整个流程，含完整 Mermaid 时序图：[`answer-sequence.md`](answer-sequence.md)。

## Step 1：从已收敛目标得到 change name

`propose` 的输入必须是：

```text
change name（kebab-case）
或
用户想 build/fix 什么的描述
```

如果输入不清楚，`propose` skill 要求 agent 追问：

```text
What change do you want to work on? Describe what you want to build or fix.
```

如果输入是描述，agent 从描述导出 kebab-case name：

```text
"add user authentication" -> add-user-auth
```

change name 需要通过 `validateChangeName()`：

```text
^[a-z0-9]+(?:-[a-z0-9]+)*$
```

也就是：只含小写字母、数字和连字符；不能有空格、下划线、大写、首尾连字符或连续连字符。**首字符可以是数字**——源码注释明写这个口子是为排序约定留的（`change-utils.ts:60-62`："A leading digit is allowed so ordering conventions like `100-add-feature` or `00001-add-auth` work"），实测 `openspec new change 100-add-feature` 直接成功。

另外长度上限是 200 字符（`change-utils.ts:81`，超了报 `Change name is too long (200 characters max)`），避免变成一个裸的 `ENAMETOOLONG`。

## Step 2：预检项目上下文与创建 change 容器，而不是直接创建 artifacts

在创建目录前，`propose` skill 首选运行 **`openspec instructions create --json`**（`src/core/templates/workflows/propose.ts:59-65`；显式选中独立注册 store 时加 `--store "<store-id>"`）：
- 若返回 `lifecycleError`，原样报告 `issues` 与 `fix` 并**停在创建文件之前**；若返回 `lifecycle`，按 `lifecycle.handling` 依次执行 `before` / `completed` 动作；
- 仅当返回 JSON 没有 `root` 字段（旧 CLI）时才回退到 `openspec context --json`；
- 若返回 `no_openspec_root` 则立即停止（绝不自动执行 `openspec init` 或回退到当前目录）；成功则读取 `<root.path>/openspec/config.yaml`（或 `.yml`）中 ≤51,200 字节 UTF-8 的 `context` 作为探索与规划约束。

随后 agent 运行：

```bash
openspec new change "<name>"
```

CLI 的实际行为是（`src/commands/workflow/new-change.ts`；支持 `--store` 的现代 CLI 命令统一走 `resolveRootForCommand(...)` + `toPlanningHome(root)`，见 `src/core/root-selection.ts:873` / `:836`，而纯本地同步 helper `resolveCurrentPlanningHomeSync()` 仍保留在 `src/core/planning-home.ts:74` 并由 `src/core/index.ts` 重导出）：

```text
resolveRootForCommand() -> toPlanningHome(root)
validateChangeName()
validateSchemaExists()     # 如果显式传了 --schema
createChange()
```

`createChange()` 会：

1. 解析 schema：显式 `--schema` -> project config -> planning home default schema。
2. 创建 change 目录。
3. 判断 resolved schema 是否生成 specs artifact；不生成时自动设置 `skip_specs: true`。
4. 写 `.openspec.yaml`（使用 preset 时写 `preset:` 而非 `schema:`，`src/utils/change-utils.ts:210`；否则写 `schema:`，无 specs 时补 `skip_specs: true` `:212`）。

`.openspec.yaml` 类似：

```yaml
schema: spec-driven
created: "2026-06-14"
```

no-spec schema 的 metadata 则类似：

```yaml
schema: docs-only
created: "2026-06-14"
skip_specs: true
```

`./specs/`、`specs/` 与 Windows separator 会先归一化再判断。这个自动 marker 是 schema 形状的推导结果，不要求作者伪造一个 specs artifact。

重要边界：`openspec new change` **不创建** `proposal.md`、`design.md`、`specs/**/*.md` 或 `tasks.md`。它只创建容器和 metadata。artifact 文件由 agent 后续按 instructions 写入。

## Step 3：用 status 读取 schema DAG 和当前文件状态

刚创建 change 后，agent 运行：

```bash
openspec status --change "<name>" --json
```

status JSON 会告诉 agent：

```text
schemaName
planningHome
changeRoot
artifactPaths
actionContext
artifacts
applyRequires
nextSteps
```

对默认 `spec-driven` schema，DAG 是：

```text
proposal
  -> specs
  -> tasks

proposal
  -> design
  -> tasks
```

刚创建目录时通常是：

```json
{
  "applyRequires": ["tasks"],
  "artifacts": [
    { "id": "proposal", "status": "ready" },
    { "id": "specs", "status": "blocked", "missingDeps": ["proposal"] },
    { "id": "design", "status": "blocked", "missingDeps": ["proposal"] },
    { "id": "tasks", "status": "blocked", "missingDeps": ["design", "specs"] }
  ]
}
```

这一步让 agent 知道：当前先写 `proposal`。

## Step 4：对 ready artifact 调 instructions

对每个 ready artifact，agent 运行：

```bash
openspec instructions <artifact-id> --change "<name>" --json
```

返回的是一个 artifact 操作包，核心字段包括：

| 字段 | agent 怎么用 |
|---|---|
| `resolvedOutputPath` | 写入 artifact 的目标路径。 |
| `existingOutputPaths` | 该 artifact 当前已经存在的具体输出文件。 |
| `dependencies` | 写当前 artifact 前应该读取的依赖 artifacts。 |
| `template` | 输出文件的结构骨架。 |
| `instruction` | schema 对该 artifact 的语义指导。 |
| `context` | project config 注入的背景，约束 agent，不写入文件。 |
| `rules` | artifact-specific 规则，约束 agent，不写入文件。 |
| `unlocks` | 完成当前 artifact 后会解锁哪些 artifact。 |

agent 要做的是：

```text
读 dependencies
按 template 组织输出
遵守 instruction/context/rules
写到 resolvedOutputPath
```

agent 不应该把 `context`、`rules` 或 `<project_context>` 标签复制进 artifact 文件里。

## Step 5：按 spec-driven 顺序创建 artifacts

默认 `spec-driven` 通常生成四类 artifacts。

### proposal

`proposal` 是 DAG 根节点，`requires: []`，一开始就是 ready。

它回答：

```text
为什么做？
做什么变化？
涉及哪些 capabilities？
影响哪些代码/API/依赖/系统？
```

`Capabilities` 是关键契约：它告诉后续 `specs` 要创建或修改哪些 capability spec 文件。

### specs

`specs` 依赖 `proposal`。

它回答：

```text
系统行为应该怎样变化？
新增、修改、删除、重命名哪些 requirements？
每个 requirement 有哪些 scenario？
```

`specs` 的输出路径是 glob：

```text
specs/**/*.md
```

因此一个 change 可以创建多个 capability delta specs。capability 是 `specs/` 下的相对 path，允许 `identity/session/spec.md` 这样的嵌套路径；delta 必须使用同一相对 path，根级 `changes/<change>/specs/spec.md` 无效。

创建 **MODIFIED** delta 前，主 spec 的当前版本必须从 instructions/status JSON 的 `planningHome.root` 解析：

```text
<planningHome.root>/openspec/specs/<capability-path>/spec.md
```

不要硬编码当前 repo 的 `openspec/specs/`。这是 store-aware instruction 修复，不代表 OpenSpec 新增了自动检索相关 main spec 的能力。

### design

`design` 也依赖 `proposal`，和 `specs` 并行。

它回答：

```text
怎么实现？
有哪些技术决策？
有哪些目标/非目标、风险、迁移和 open questions？
```

schema instruction 说 design 不是流水账；它应该用于跨模块、新依赖、数据模型、安全/性能/迁移复杂度，或需要提前消除技术歧义的情况。

### tasks

`tasks` 依赖 `specs` 和 `design`。

它回答：

```text
实施时按什么顺序做？
每一步怎么确认完成？
```

默认 apply 阶段会解析 checkbox：

```markdown
- [ ] 1.1 Implement session storage — verify: run the focused storage tests
- [ ] 1.2 Add integration tests — verify: run the new integration test file
```

schema instruction 要求**每条 checkbox task 自带 verification**，形式可以是 test、command、observable behavior 或 artifact inspection；只有跨多个实现 task 的验证才适合另列 `Integration Verification`。这是生成契约，不是 `openspec validate` 新增的硬校验。

`tasks.md` 完成后，默认 `apply.requires: [tasks]` 被满足。

如果 change 只是重构、工具或文档等不改变 spec-level 行为的工作，则可在 metadata 写 `skip_specs: true`，status 会将 specs 标为 `skipped` 而不是要求写一份虚假的零 delta spec；no-spec schema 会由 `new change` 自动写 marker。真实行为变化不能用它绕过 specs。

## Step 6：每写完一个 artifact，都重新解释状态

agent 写完 artifact 后，不应该靠记忆判断下一步。它应该重新运行：

```bash
openspec status --change "<name>" --json
```

CLI 会重新扫描 change 目录：

```text
artifactOutputExists(changeDir, artifact.generates)
```

完成判定不是“agent 说写完了”，而是文件系统中有符合 `generates` 的输出文件：

- 普通路径：必须是 `statSync(...).isFile()`。
- glob：至少一个文件匹配才算 done（底层引擎细节见文末硬核依据）。

所以 propose 的循环是：

```text
status -> 找 required set 中尚未满足的 ready artifact
instructions -> 读依赖和模板（并结合真实代码做只读核查）
write -> 写 artifact
status -> 重新判断 done/skipped/ready/blocked
```

直到 **required set（`applyRequires` 及其沿 `requires` 边的传递闭包）** 中的每个 artifact 都为 `done`、`skipped`（`skip_specs: true`）或因其自身 `instruction` 标明可选而被显式条件跳过（`propose.ts:139-147`；如 `spec-driven` 的 `design.md`）。仅凭 `applyRequires` 自身 `done` 不能提前停下——因为 `status` 只看文件是否存在，若提前写了 `tasks.md` 会把 `tasks` 标成 `done` 而漏掉 `specs`。

## Step 7：Apply-Ready 的精确定义

apply-ready 不是所有 artifact 一定都完整，也不是所有任务都完成。它的精确定义来自 schema：

```yaml
apply:
  requires: [tasks]
  tracks: tasks.md
```

对默认 `spec-driven` 来说：

```text
tasks artifact done
  -> apply.requires 满足
  -> 宿主 apply workflow 可以读取 apply instructions
```

`tasks artifact done` 的意思是：

```text
resolveArtifactOutputs(changeDir, "tasks.md").length > 0
```

也就是 `tasks.md` 是一个真实文件。

注意：`tasks.md` 存在但没有 checkbox task 时，`instructions apply` 会返回 `state: "blocked"`，因为 apply 阶段没有可跟踪任务。这是 apply instructions 的检查，不是 propose 的 DAG done 判定。

## Step 8：进入 apply 前会发生什么

当用户运行宿主 apply workflow（Claude 示例为 `/openspec-apply-change`），它会：

```bash
openspec status --change "<name>" --json
openspec instructions apply --change "<name>" --json
```

`instructions apply` 返回（核心字段）：

```text
contextFiles               # proposal/specs/design/tasks 等已存在 artifact 文件
context                    # project config context
operationGuidance          # operations.apply.guidance（如配置）
progress                   # total / complete / remaining
tasks                      # checkbox task list
state                      # blocked / ready / all_done
instruction                # apply 阶段动态指令
missingPrerequisites       # blocked 时缺失的前置链
warnings                   # 缺失 delta 且未标 skip_specs 等告警
preset?                    # 使用 preset 时返回名称
lifecycle? / lifecycleError? # lifecycle 钩子与配置错误
taskTrackingConfigured     # schema 是否配置 apply.tracks
unavailableTrackingFiles?  # tracking 文件不可读时列出
references?                # 外部 store 摘要索引（如配置）
```

如果 state 是 `ready`，agent 才开始实施 tasks。它会先读 `contextFiles`，然后按 pending tasks 修改代码，并把 `tasks.md` 中的 checkbox 从 `- [ ]` 改成 `- [x]`。

所以 propose 的终点不是“代码开始改了”，而是：

```text
planning artifacts 已经足够让 apply skill 读取上下文和任务清单
```

## 三方分工

| 角色 | 在 propose 中负责什么 |
|---|---|
| Agent | 理解 change 目标，调用 CLI，读取 dependencies，生成 proposal/specs/design/tasks 内容，写文件。 |
| OpenSpec CLI | 创建 change 容器，解析 schema，计算 artifact DAG，返回 instructions 和 apply readiness。 |
| Schema | 声明 artifact 列表、输出路径、依赖关系、模板、instructions、apply gate。 |
| 文件系统 | 保存 `.openspec.yaml` 和 artifacts；文件存在性就是状态事实源。 |

## 常见误区

### 误区 1：`openspec new change` 会生成完整 artifacts

不会。它只生成 change 目录和 `.openspec.yaml`。proposal/specs/design/tasks 都由 agent 通过 `instructions` 操作包写入。

### 误区 2：agent 可以按自己喜欢的顺序写 artifacts

不应该。顺序来自 schema DAG。agent 每轮都应该看 `status --json` 的 ready/blocked 状态。

### 误区 3：`instructions` 是普通帮助文本

不是。它是 agent 的操作包：包含路径、依赖、模板、schema instruction、config context/rules。

### 误区 4：apply-ready 等于实现完成

不是。apply-ready 只是“可以开始 implementation”。实现完成发生在 `/openspec-apply-change` 逐项完成 tasks 后。

### 误区 5：`context` 和 `rules` 应该写进 artifact

不应该。它们是对 agent 的约束，不是 artifact 内容。

## 参考来源

源码引用以 [`../../_digested/README.md`](../../_digested/README.md) 声明的「当前源码基线」为准：

| 来源 | 用到的结论 |
|---|---|
| `src/core/templates/workflows/propose.ts` | propose skill 的 `openspec instructions create --json` 预检（`context --json` 为旧 CLI 回退）、传递闭包 required set 循环、guardrails 和输出要求 |
| `src/commands/workflow/new-change.ts` | `openspec new change` 的 CLI 行为和 JSON/human 输出 |
| `src/utils/change-utils.ts` | change name 校验、schema 解析优先级、目录创建和 `.openspec.yaml` 写入 |
| `test/commands/artifact-workflow.test.ts` | no-spec schema 的 `new change` 自动 marker |
| `test/core/artifact-graph/outputs.test.ts` | `./specs/`、`specs/` 与 Windows separator 归一化 |
| `test/core/templates/main-spec-paths.test.ts` | MODIFIED 主 spec 路径使用 `planningHome.root` |
| `src/commands/workflow/status.ts` | `status --json` 如何加载 change context 并输出 status |
| `src/commands/workflow/instructions.ts` | artifact instructions 和 apply instructions 的生成与输出 |
| `src/core/artifact-graph/instruction-loader.ts` | `formatChangeStatus()` 和 `generateInstructions()` 的核心字段 |
| `src/core/artifact-graph/graph.ts` | artifact DAG 的 build order、ready、blocked 判定 |
| `src/core/artifact-graph/outputs.ts` | artifact 完成判定：普通文件和 glob 输出 |
| `schemas/spec-driven/schema.yaml` | 默认 proposal/specs/design/tasks DAG 和 apply gate |
| `src/core/templates/workflows/apply-change.ts` | apply skill 如何消费 apply instructions、contextFiles 和 tasks |
| [`../../_digested/internal-spec-driven/02-propose-提案生成.md`](../../_digested/internal-spec-driven/02-propose-提案生成.md) | propose 主流程和 artifact 细节 |

<details>
<summary>硬核依据：glob 展开引擎细节（outputs.ts）</summary>

- `src/core/artifact-graph/outputs.ts`：先由 `brace-expansion` 展开花括号（嵌套深度 ≤16、展开条数预算 ≤1024），再结合 `picomatch`（逐段目录匹配与 symlink 边界校验）与 `tinyglobby` 在 `changeDir` 下匹配 `onlyFiles: true`；至少命中一个文件才算 `done`。

</details>
