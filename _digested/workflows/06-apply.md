# Workflow · apply

## 源文件

`src/core/templates/workflows/apply-change.ts` → `getApplyChangeSkillTemplate()` + `getOpsxApplyCommandTemplate()`

> **调用方式**：技能 `openspec-apply-change` [change-name]——Claude Code 等工具里 `/openspec-apply-change` [change-name]，Codex 用 `$openspec-apply-change` [change-name]。1.x 写作 `/opsx:apply`；v2.0.0 起命令文件已移除，`/opsx:` 只用于历史解释。
> **agent 看到的名字**：`openspec-apply-change`（skill）/ `OPSX: Apply`（command）
> **独立 CLI 命令**：无——apply 没有对应的 `openspec apply` CLI 命令，它是纯 agent 模板，消费 `openspec instructions apply --json` 的运行时输出。
> **profile**：core（大多数用户默认可见）

## 一句话

apply 是**唯一真正修改业务代码的 workflow**。它消费 `openspec instructions apply --json` 的 runtime 输出，在 `trackingFiles` 列出的任务文件里逐项实施并勾选 checkbox。它是 "actions on a change" 模型的核心——可以在任何时候被调用，不强制 phase lock。当前投递形态是 skill；保留的 1.x command 模板仍按 `sourcePath`/`line` 定位，与 skill 版分叉。

## CLI 命令调用序列

```text
1. [可选] openspec list --json              # 选择 change
2. openspec status --change "<name>" --json  # 确认 schema 和 scope
3. openspec instructions apply --change "<name>" --json  # 获取 apply runtime 包（含可选 lifecycle/lifecycleError）
   → ready 且编辑前：lifecycleError 阻断；lifecycle.before 按 handling 执行一次
4. [agent 读 contextFiles 与 trackingFiles + 逐项实施 task + 在任务文件里勾选 checkbox；循环结束后重跑一次 apply instructions 取 progress/state（循环重读忽略 lifecycle）]
5. [全部完成（all_done 或无任务追踪完成）后：执行一次 lifecycle.completed；中途 paused 不执行]
```

## 时序图

```mermaid
sequenceDiagram
    actor User as 用户
    participant MD as Agent（MD 层）
    participant TS as CLI（TS 层）
    participant FS as 文件系统

    User->>MD: /openspec-apply-change [change-name]
    MD->>MD: 选择 change：<br/>显式传入 > 上下文推断 ><br/>唯一 active > 列表选择

    rect rgb(240, 248, 255)
        Note over MD,FS: Step 2-3 · gate 检查
        MD->>TS: openspec status --change X --json
        TS-->>MD: schemaName, changeRoot, actionContext
        MD->>TS: openspec instructions apply --change X --json
        TS-->>MD: state, contextFiles, trackingFiles, progress,<br/>deprecated tasks, optional context + operationGuidance
    end

    alt state = "blocked"
        MD-->>User: "Apply blocked：展示缺失产物链路与<br/>CLI instruction 中的 openspec instructions <artifact> 恢复命令"
    else state = "all_done"
        MD-->>User: "所有跟踪任务已完成。<br/>建议归档前先复核或 verify 改动。"
    else state = "ready"
        rect rgb(255, 250, 240)
            Note over MD,FS: Step 4 · 读上下文
            MD->>FS: 读所有 contextFiles<br/>（proposal/specs/design/tasks）
        end

        rect rgb(255, 240, 255)
            Note over MD,FS: Step 6 · task 实施循环
            loop 每个 pending task
                MD->>MD: 宣布当前 task
                MD->>FS: 读相关源码
                MD->>FS: 做最小代码修改
                opt 有验证
                    MD->>TS: 跑测试/lint
                end
                MD->>FS: 在 trackingFiles 对应任务文件勾选 - [ ] → - [x]
            end
            MD->>TS: 循环结束后重跑一次 instructions apply --json
            TS-->>MD: 用返回的 progress 与 state 汇报
            end
        end

        rect rgb(255, 248, 248)
            Note over MD,FS: pause 条件
            alt task 不清 → 暂停问用户
            else 设计被代码推翻 → 建议更新 artifacts
            else 测试失败原因不清 → 暂停
            else 用户中断 → 停止并汇报
            end
        end

        rect rgb(240, 255, 240)
            Note over MD,FS: Step 7 · 完成
            MD->>TS: openspec instructions apply --change X --json
            TS-->>MD: state: "all_done"
            MD-->>User: "所有跟踪任务已完成。<br/>请先复核或验证改动，再请求归档该 change。"
        end
    end
```

## apply runtime 包的三个 state

template 规定 agent 必须先检查 state，不是所有情况都能直接开始写代码：

| state | 含义 | agent 行为 |
|---|---|---|
| `blocked` | 缺 required artifact、缺 tracking file、或无有效 checkbox | 暂停实施：跳过 lifecycle actions；若 `missingArtifacts` 非空，展示缺失产物与 CLI `instruction` 字段给出的恢复步骤（即 **`openspec instructions <artifact> --change <name>`**，绝不推荐默认 core 不安装的 `openspec-continue-change`）；否则按 CLI 指令基于既有规划产物创建或修复追踪文件 |
| `ready` | 一切就绪，有 pending tasks（或 schema 未配置追踪文件） | 编辑前若 `lifecycleError` 报停，若 `lifecycle.before` 按 `handling` 执行一次；读 contextFiles → 开始 task loop（循环内重读忽略 lifecycle）；全部完成且未暂停时执行 `lifecycle.completed` |
| `all_done` | 全部 checkbox 已勾 | 报「跟踪任务已完成」，建议**在归档前按需复核或 verify 改动**（`Review the completed work, then ask to archive this change.`）。跳过 `lifecycle.before`；若 `lifecycle.completed` 存在则先读完 `contextFiles` 再执行一次（有 `lifecycleError` 则报告结束） |

## 任务文件：`trackingFiles`；`tasks[]` 已弃用

当前 skill 的主契约是 `trackingFiles`：CLI 列出每个已存在的任务文件绝对路径。agent 读这些文件、在文件里勾选，计数取 `progress`。解析后的 `tasks[]`（含 v1.14.0 起的 `sourcePath` 与 1-based `line`）本 major 仍返回，但已标记 deprecated，下一 major 删除。

`tasks[]` 仍由 `src/utils/task-progress.ts` 的 **`parseLocatedTaskLines()`** 解析，供旧技能与脚本过渡：

- **多行折行任务完整读取（v2.0.0 #2228）**：`parseLocatedTaskLines()` 读取任务列表项的**完整首段落**——后续凡未触发段落中断（空行、标题、代码块、引用、HTML 注释/声明、分隔线、新列表项）的折行都会剥去尾部奇数个 `\` 硬换行符后以单空格拼入 `description`，解决了按列宽换行的长任务在首个换行符处被截断成半句话的问题（续行本身不重复计数）。
- **宽容单字符未完成标记（#1761）**：全 CommonMark 列表标记（`-`/`*`/`+` 与 `1.`/`1)`）下的方括号内，只有 `x`/`X` 算 `done: true`；其余任意单非空白字符（`[~]`、`[-]`、`[?]`）与空框 `[]` 全部计入 `progress` 总数并标为 `done: false`。

当前 **skill** 把 task loop 规定为：

1. 读 `trackingFiles` 里的待办；
2. 每完成一项，立刻在对应任务文件里把 `- [ ]` 勾成 `- [x]`，再开始下一项；
3. 循环结束后**只重跑一次** `instructions apply`，用返回的 `progress` 与 `state` 汇报，不靠自己数。

保留的 **command** 模板仍走旧节拍：核对 `sourcePath:line` → 在该位置勾选 → 每项完成后重跑 apply instructions。

## operation inputs 不等于 artifact rules

`openspec instructions apply --change X --json` 除了 `contextFiles`、`trackingFiles`、`progress` 和 state，还可返回：

- `context`：来自 selected root 的项目背景，agent 必须作为实施期 prompt input 考虑；
- `operationGuidance`：`config.yaml` 的 `operations.apply.guidance`，逐条作为适用时遵守的 advisory guidance。

它们不替代任何 CLI state、task、完成判定或 schema instruction。`rules.tasks` 只在生成 `tasks.md` 时使用；`rules.apply` 没有消费者。若要给 Apply 写长期提醒，正确位置是 `operations.apply.guidance`，强制约束仍应落在 tests、lint 或 CI。

## apply 不再假装「ready to implement」是完整的

apply 的门控只按 schema 的 `apply.requires` 判定——`tasks.md` 先于 specs 写好的 change，之前读作 ready to implement，但 `openspec validate` 本就拒绝这种状态。`instructions apply` 会：

1. **无 spec delta 时警告**（text + `--json` 的 warning 字段），点名两条出路：先写 specs，或声明 `skip_specs: true`（该 change 真的不改任何 spec 化行为时）。
2. **报完整缺失链**：被阻塞的 apply 之前只报第一跳（`Missing artifacts: tasks`），而 tasks 依赖的 specs 也缺时读起来像「直接写 tracking 文件」。现在按 build order 报 `missingPrerequisites`（文本 `Not created yet, in build order: ...`，`--json` 数组），补救命令是 `openspec instructions <artifact> --change <name>`——不再引用 `openspec-continue-change` skill（core profile 不装它）。

有 specs、声明 `skip_specs`、或仍被自己的必需 artifact 挡住的 change 不受影响。

## Fluid Workflow Integration

apply template 明确写了它不是 phase lock：

```text
- Can be invoked anytime: Before all artifacts are done (if tasks exist),
  after partial implementation, interleaved with other actions
- Allows artifact updates: If implementation reveals design issues,
  suggest updating artifacts - not phase-locked, work fluidly
```

这意味着 agent 在 apply 中发现 design 问题时，可以直接建议更新 artifacts，然后继续 apply——不需要先 archive 再新建 change。

## 任务完成 ≠ 可以归档

`all_done` 说的是**跟踪任务都勾完了**，不是"这个 change 可以归档"。CLI 的 `instruction` 字段与模板三处输出都按这个口径改写（#1791）：

```text
All tracked tasks are complete.
Review or verify the change as appropriate before archiving.
```

| 位置 | 旧口径 | 现在 |
|---|---|---|
| `instructions apply --json` 的 `instruction` | `All tasks are complete! This change is ready to be archived.` | `All tracked tasks are complete.` + 先复核/验证的提示 |
| 模板 state 分支 | "congratulate, suggest archive" | 报跟踪任务已完成，视情况建议复核或 verify |
| 模板完成输出块 | `All tasks complete!` + archive handoff | `All tracked tasks are complete...` + archive handoff |

原因在 tasks instruction 的配套改动：只能发生在归档**之后**的步骤（归档、验证归档结果）不再写成跟踪任务。它们写成纯项目符号放在 tasks.md 末尾可选的 `## Workflow follow-up` 段里。这样"什么算完成"与"归档前还要做什么"解耦——否则归档步骤本身会把任务完成度永远卡在 N-1。

```markdown
## Workflow follow-up

- Archive the change after the project's review requirements are satisfied.
- Verify the archived result.
```

这些 bullets 不参与跟踪进度：`list`、`view`、`instructions apply`、`archive` 都只数 checkbox。

## 三种输出格式

template 硬编码了三种输出格式：

| 场景 | 格式 |
|---|---|
| 实施中 | `## Implementing: <name> (schema: <schema>)` + 逐 task 进度 |
| 完成 | `## Implementation Complete` + progress + completed list |
| 暂停 | `## Implementation Paused` + progress + issue + options |

进度计数与 `instructions apply` 的 task 列表共享同一个 parser（`src/utils/task-progress.ts`），并按**缩进子任务**计数：`list`、`view`、`instructions apply`、`archive` 对同一 tasks 文件的判断一致；checkbox 即使出现在 code fence / HTML comment / 缩进块里也会被计数（把示例清单当展示的 tasks 文件，可能被算成待办）。

## Guardrails

| Guardrail | 含义 |
|---|---|
| Keep going until done or blocked | 不无故停 |
| Always read context files before starting | 不凭记忆 |
| Task ambiguous → pause and ask | 不猜 |
| Implementation reveals issues → suggest artifact updates | 不硬写 |
| Task needs work beyond the spec → surface added scope and pause | 不默默缩小/推迟指定行为 |
| Keep changes minimal and scoped | 不夹带 |
| Update checkbox immediately after each task | 不拖延 |
| Tick each task in its task file (`trackingFiles`) as soon as it is done | 勾选落在 CLI 点名的任务文件里，不猜路径 |
| Only mark a task `- [x]` when its specified behavior is fully implemented | 部分完成/推迟不算完成 |
| Use contextFiles from CLI, don't assume file names | 不硬编码 |
| Read context / consider operation guidance, but preserve CLI gate | config 是 prompt input，不能绕过 blocked/all_done |

## 和 FAQ 的衔接

FAQ `06_apply-ready-to-archive-ready/` 从工程视角分析了 task loop、checkbox 机制、guard 分支。本文件从 "template 源码给了 agent 什么指令" 的视角补充。

## 源码锚点

| 内容 | 行号范围（`apply-change.ts`，共 316 行） |
|---|---|
| Skill 模板 `getApplyChangeSkillTemplate()` | 前半；skill 与 command 正文已分叉 |
| Command 模板 `getOpsxApplyCommandTemplate()` | 后半；仍用 `sourcePath`/`line` |
| Step 4: 读 `contextFiles` 与 `trackingFiles` | skill 路径 |
| Step 6: task loop（skill：在任务文件勾选，循环结束重跑一次；command：逐项 `sourcePath`/`line`） | 见模板 Step 6 |

## v1.13.0 行为更新

**无 delta spec 的 change 会被 apply 警告**（`8ba4ac1b`）：之前只要 tasks 存在，apply 就报 ready，哪怕完全没有 spec delta（这正是 validate 拒绝的状态）。现在 text 和 `--json` 都警告，并给出两条出路：补写 specs，或显式声明 `skip_specs: true`。

## v1.14.x 行为更新

- **完成语义**（`7056a580`，#1791）：`all_done` 不再等同"可归档"；新增 `## Workflow follow-up` 约定，归档之后的步骤用纯项目符号表达，不进 checkbox 进度。
- **glob 路径边界**（`276d0150`，#2104）：propose/ff/continue/explore 的 `instruction` 委托都要求「先定输出路径、再做任何创建」，且路径在 resolve symlink 后必须仍在 `changeRoot` 内；代理的 skill/command 写不到该校验过的路径时停下告知用户，而不是换个地方写。**apply 不在 #2104 的改动范围内**（`276d0150` 只改 explore/continue/ff/propose/update）——apply 只负责勾选既有 checkbox，不新建 artifact，所以不涉及选路径。
- **任务源定位**：v1.14.0 引入的 `sourcePath`/`line` 仍留在 deprecated 的 `tasks[]` 里；当前 skill 不再靠它勾选。
