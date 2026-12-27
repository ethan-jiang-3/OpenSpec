# 答案：Archive-Ready 如何走到 Archived

## 一句话

`archive` 是 change 生命周期的收束动作：把已完成的增量 change 校验、合并进正式主 `specs/`，并移到 `openspec/changes/archive/YYYY-MM-DD-<name>/`。**它有两条路径：AI agent 走 `/openspec-archive-change`（智能合并 + `change.archive.*` lifecycle 检查点 + `operations.archive.guidance`）；人类/脚本直接跑 `openspec archive`（确定性合并，自 v2.3.0 `#2326` 起 `--help` 已标为维护模式）。**

![Archive-ready 到 archived 的流程](figures/archive-ready-to-archived.svg)

### 先选路径：你走哪一条归档？

![OpenSpec 归档双路径对照](figures/archive-dual-paths.svg)

| 你是谁 | 走哪条路径 | 核心特点 |
|---|---|---|
| **AI agent（日常推荐）** | `openspec-archive-change` skill（Claude `/openspec-archive-change`、Codex `$openspec-archive-change`） | **不调 `openspec archive` CLI**；消费 `context` + `operationGuidance` + `change.archive.{before,completed}` lifecycle 检查点；遇 `lifecycleError` 停下；inline 智能同步主 specs 后再 `mv` |
| **人类 / CI 脚本** | `openspec archive [change-name]`（**v2.3.0 `#2326` 起 `--help` 标为维护模式 `#2033`**） | 纯 TypeScript 确定性合并（`RENAMED → REMOVED → MODIFIED → ADDED`）；无 `lifecycle` 钩子；带写前全量校验、快照与尽力回滚 |

> **下文主讲 `ArchiveCommand.execute()` 的确定性合并与安全回滚机制**（这是理解“为什么归档不会半途损坏主 specs”的硬核底层）；skill 路径详见 [`answer-arc-opsx.md`](answer-arc-opsx.md)。capability 支持嵌套相对路径（如 `identity/session`），根级 `changes/<change>/specs/spec.md` 会被直接拒绝。

图中编号说明：

| 编号 | 名称 | 在流程里做什么 |
|---|---|---|
| ARC-01 | select change | 用户传入 change name，或 CLI 交互选择 active change。 |
| ARC-02 | verify change dirs | 检查 `<changesDir>` 和目标 change 目录存在。 |
| ARC-03 | validation pass | 验证 `proposal.md` 和 delta specs；delta spec ERROR 会阻塞 archive。 |
| ARC-04 | task progress warning | 通过 `getTaskProgressForChange` 按 schema `apply.tracks` 统计 checkbox；未完成 tasks 会 warning 并要求确认。 |
| ARC-05 | precheck & find specs | 先调用 `assertArchiveDestinationAvailable()` 预检归档目标目录未冲突，再扫描 `change/specs/<capability-path>/spec.md` 映射到主 `openspec/specs/<capability-path>/spec.md`。 |
| ARC-06 | prepare rebuilt specs | 在提问确认前对全部 delta specs 先调用 `buildUpdatedSpec()` 完成内存预构建与丢弃内容告警收集。 |
| ARC-07 | apply delta operations | 按 RENAMED → REMOVED → MODIFIED → ADDED 在内存中合并 requirement blocks。 |
| ARC-08 | confirm spec updates | 预演完成后（除 `--yes` 外）询问是否应用主 specs 更新；确认后复核输入 fingerprint 未变。 |
| ARC-09 | validate all rebuilt | 写任何文件前，遍历全部待写 rebuilt specs 调用 `validateSpecContent()`；任一失败全部不写。 |
| ARC-10 | claim dest & snapshots | 首次写主 spec 前再次 `assertArchiveDestinationAvailable()` + `claimArchiveDestination()`，并调 `captureSpecSnapshots()` 留快照。 |
| ARC-11 | write / retire specs | 把 rebuilt 内容写回 `openspec/specs/<capability-path>/spec.md` 或按授权退役删除；任一后续失败由 `restoreSpecSnapshots()` 回滚。 |
| ARC-12 | move change dir | 移动 active change 到归档目录；EPERM/EXDEV 时走复制回退（复制后删源），复制窗口内的写入中断由 fingerprint 检测并可用 snapshots 回滚。 |
| ARC-13 | archive summary | 输出 change 已归档和 spec update totals。 |
| ARC-14 | archived handoff | change 不再 active；主 specs 成为新的 formal baseline。 |

细节展开：

- [`answer-arc03.md`](answer-arc03.md) — `ArchiveCommand.execute()` 的主流程和 flags。
- [`answer-arc07.md`](answer-arc07.md) — delta spec merge 算法。
- [`answer-arc-opsx.md`](answer-arc-opsx.md) — `/openspec-archive-change` 与 CLI 的区别。
- [`answer-arc-guards.md`](answer-arc-guards.md) — 停止、warning、跳过和风险条件。

另外，从 MD/TS 交替协作的视角重新组织了整个流程，含双路径（CLI + OPSX）Mermaid 时序图：[`answer-sequence.md`](answer-sequence.md)。

## Step 1：选择 active change

CLI 可以直接接收 change name：

```bash
openspec archive add-oauth-login
```

如果没有传 name，`ArchiveCommand.execute()` 会进入交互选择：

```text
Select a change to archive
```

选择列表来自 `openspec/changes/` 下的目录，排除 `archive/`。这意味着 archived change 不会再作为 active change 被选中。

## Step 2：确认目录存在

CLI 首先确认：

```text
openspec/changes/             存在
openspec/changes/<change>/    是目录
```

如果没有 OpenSpec changes 目录，会报：

```text
Change '<name>' not found. Available changes: <ids>   （root 下没有任何 active change 时是 ... No active changes exist in this root.）
```

如果指定 change 不存在，会报：

```text
Change '<name>' not found.
```

这一层还没有合并 spec，也没有移动目录，只是确认 active change 容器存在。

## Step 3：验证 proposal 和 delta specs

默认 archive 会验证 change 内容，除非传：

```bash
openspec archive <name> --no-validate
```

验证分两类。

### proposal 验证

如果有 `proposal.md`，CLI 调 `Validator.validateChange()`。

proposal validation 是信息性的：不通过会打印 warning，但不会阻止 archive。

### delta spec 验证

如果 change 下存在 delta-formatted specs：

```text
openspec/changes/<change>/specs/<capability-path>/spec.md
```

并且内容里有：

```text
## ADDED Requirements
## MODIFIED Requirements
## REMOVED Requirements
## RENAMED Requirements
```

CLI 会调用 `Validator.validateChangeDeltaSpecs()`。这里如果有 ERROR，会停止 archive：

```text
Validation failed. Please fix the errors before archiving.
```

这很重要：archive 是把 delta spec 写进正式 baseline 的入口，所以 delta spec 的结构错误不能被静默吸收。v1.8.0 额外把 archive 会拒绝的两种问题前置到 `validate`：① MODIFIED requirement 省略了主 spec 仍有的 scenario（在 authoring 阶段就失败，信息指名要抄回的 scenarios）；② main spec 中存在重复 canonical requirement 名时 archive 直接拒绝，避免 reconciliation 压掉重复块之一。v1.9.0 起 ① 的计数认 requirement 下任何 `#### ` 子标题（不只是字面 `#### Scenario:`）。

## Step 4：检查 tasks 完成度

archive 会通过 `getTaskProgressForChange()`（`src/utils/task-progress.ts:171-177` `findTrackedTasksArtifact()`）按该 change 绑定的 schema `apply.tracks` 解析跟踪任务文件（默认 `openspec/changes/<change>/tasks.md`，也支持自定义文件名或 glob，并非硬编码 `tasks.md`），再用共享的 `TASK_LINE_PATTERN` 统计复选框进度：

```text
- [x] / - [X] 完成（支持 -/*/+ 与 1./1) 及缩进子任务）
- [ ] / - [~] / - [-] / - [] 等其他复选框标记均计为未完成
```

如果没有配置或没有找到对应的跟踪任务文件（或文件中无复选框），进度是 `No tasks`，不会阻止 archive。

如果还有未完成 tasks：

```text
Warning: N incomplete task(s) found. Continue?
```

用户确认后仍可继续。也就是说，task completion 在 CLI archive 中是 warning gate，不是绝对 hard gate。正常 workflow 下 apply 已经把 tasks 全部勾完；archive 这里是最后一道防误操作提示。

## Step 5：查找需要合并的 delta specs

如果没有 `--skip-specs`，CLI 调用：

```text
findSpecUpdates(changeDir, mainSpecsDir)
```

它扫描：

```text
openspec/changes/<change>/specs/<capability-path>/spec.md
```

并映射到：

```text
<planningHome.root>/openspec/specs/<capability-path>/spec.md
```

这里的 `planningHome.root` 来自 status/instructions JSON；CLI 自身也使用 resolved planning home。它可能是 repo-local root 或 store root，不能在 agent workflow 中硬编码 cwd 下的 `openspec/specs/`。

每个 `SpecUpdate` 记录：

```text
source  change delta spec
target  main baseline spec
exists  target 是否已存在
```

如果没有 change specs，archive 仍然可以完成，只是不会更新主 specs。v1.7.0 还允许 metadata 明确声明 `skip_specs: true` 来表达“没有 spec-level 行为变化”；它不得与非隐藏 delta spec 文件共存，不能拿来跳过真实行为变更。

## Step 6：内存预构建 rebuilt specs（先算完、收集告警，再提问！）

在弹确认框**之前**，CLI 已经对所有 pending spec 调用了 `buildUpdatedSpec(update, changeName)` 完成内存预构建与丢弃内容告警收集（所以那些 `"not carried into the main spec"` 的告警会**先于**提问出现）：

```text
buildUpdatedSpec(update, changeName) -> { rebuilt content, operation counts, warnings }
```

只要其中任何一个 spec 在构建阶段失败，CLI 会输出 `Aborted. No files were changed.`，并且不会移动 change。这一步提供了关键安全边界：多 spec change 中，如果第二个 spec 合并失败，第一个 spec 不会先被写入。

## Step 7：确认是否更新主 specs（默认值 Yes）

预构建完成后，CLI 显示待更新清单与告警：

```text
Specs to update:
  user-auth: update
  billing: create
```

没有 `--yes` 时询问 **`Proceed with spec updates? (Y/n)`**（默认值是 **Yes**，回车即继续，拒绝需显式输入 `n`）。确认后 CLI 会复核输入 fingerprint 未在等待期间变化。

如果用户拒绝，CLI 打印 `Skipping spec updates. Proceeding with archive.` 后仍会移动 change 到 archive。**切记：archived 不必然意味着主 specs 被更新**——拒绝确认或使用 `--skip-specs` 时，delta specs 只会留在归档目录里。

## Step 8：合并 delta operations

`buildUpdatedSpec()` 的核心语义是：

```text
读取 change delta spec
读取或创建 main spec baseline
解析 ADDED / MODIFIED / REMOVED / RENAMED
在内存里更新 requirement blocks
重建完整 spec.md
```

操作顺序固定：

```text
RENAMED -> REMOVED -> MODIFIED -> ADDED
```

这个顺序不是实现细节，而是语义保证：

- rename 先发生，后续 modify 才能引用新名字。
- remove 先删掉不再存在的 requirement。
- modify 替换保留的完整 requirement block。
- add 最后加入新 requirement，避免和 rename target 冲突。

注意：CLI 的 `MODIFIED` 是完整替换，不是智能 patch。delta spec 里必须放完整 requirement block，包括 scenarios。

## Step 9：验证 rebuilt spec

构建完所有 rebuilt specs 后，CLI 先遍历完整 prepared 列表，对每个需要写回的 rebuilt spec 调用：

```text
Validator.validateSpecContent(specName, rebuilt)
```

如果验证失败，CLI 会提示：

```text
Validation errors in rebuilt spec for <specName> (will not write changes)
Aborted. No files were changed.
```

这条提示对所有 rebuilt validation 都成立：validation 全部完成后才捕获 main-spec snapshots，并进入写入/退役和 change move。后续 I/O、retirement 或 move 失败时，CLI 会用 snapshots 恢复已尝试 mutation 的主 specs；若 change 已移动，也会尝试移回 active 目录。

这是尽力事务式回滚，不是数据库事务。若并发进程在 archive 期间改了同一目标，CLI 会拒绝覆盖不匹配的 fingerprint；若这同时阻止安全恢复，会显式报告 `Rollback also failed` 并保留现场供人工处理。

## Step 10：生成并独占声明 archive 目标（先于主 spec 写入！）

CLI 生成 archive 名（已有 `YYYY-MM-DD-` 前缀时不重复叠加）：

```text
YYYY-MM-DD-<changeName>
```

例如 `2026-06-14-add-oauth-login`，目标路径为 `<changesDir>/archive/YYYY-MM-DD-<changeName>/`。

注意执行时序：`ArchiveCommand.execute()` 在查找/合并 specs **之前**（`archive.ts:1685`）就先调用一次 `assertArchiveDestinationAvailable()`，并在全部 rebuilt specs 内存校验通过后、**写入任何主 spec 之前**（`archive.ts:1983-1985`）再次调用 `assertArchiveDestinationAvailable()` + `claimArchiveDestination()`，紧接着才执行 `captureSpecSnapshots()`（`:2011`）与主 spec 写入/退役。因此如果目标归档目录已存在，archive 会在**动任何主 spec 之前**直接中止：

```text
Archive 'YYYY-MM-DD-<changeName>' already exists.
```

绝不会留下“主 specs 已写、change 却因目标冲突没移走”的半截状态。

## Step 11：写回或退役主 specs

目标目录独占声明与快照捕获完成后，CLI 才遍历 prepared 列表写回：

```text
openspec/specs/<capability-path>/spec.md
```

并输出每个 capability 的统计：

```text
Applying changes to openspec/specs/user-auth/spec.md:
  + 2 added
  ~ 1 modified
  - 0 removed
  -> 1 renamed
```

多 capability change 会输出 totals。

这一步之后，`openspec/specs/` 代表新的 formal baseline。对新 capability，delta 中可读的 `## Purpose` 会随 archive 写入新 main spec（v2.1.1 `#2267` 起 `buildSpecSkeleton()` 在 `## Purpose` 标题后固定输出一个空行，与标准 Markdown 排版一致）；只有缺失或不可读时才回退 TBD placeholder，既有 main spec 的 Purpose 不会被 delta 覆盖。

**v1.11.0 起**：`openspec validate` 会检测 placeholder（`TBD - created by archiving change ...`），默认 WARNING、`--strict` 报 error。**v1.8.0–v2.1.1 关于退役、非 TTY 与幂等同步的细节见文末「硬核细节与源码依据」。**

## Step 12：移动 change 目录

最后 CLI 创建 `archive/` 目录，并移动：

```text
openspec/changes/<change>/
  -> openspec/changes/archive/YYYY-MM-DD-<change>/
```

移动优先使用 `fs.rename()`。如果遇到 `EPERM` 或 `EXDEV`，会 fallback 到 copy directory 后删除源目录。

`.openspec.yaml`、`proposal.md`、`specs/`、`design.md`、`tasks.md` 都会随着整个 change 目录一起移动。

## Step 13：archived 的精确定义

archive 完成后，文件系统状态是：

```text
openspec/specs/<capability>/spec.md
  已成为新的正式 baseline

openspec/changes/<change>/
  不再存在

openspec/changes/archive/YYYY-MM-DD-<change>/
  保存原 change artifacts 和 metadata
```

如果用户跳过 spec updates，则第一条不成立：主 specs 没有被更新，但 change artifacts 仍被移到了 archive。

## Step 14：为什么 `/openspec-archive-change` 看起来不一样

Claude 的 `/openspec-archive-change`（Codex 写作 `$openspec-archive-change`）是宿主 skill 操作手册，**绝不调用 `openspec archive` CLI**，而是独立跑完一套 agent 驱动流程：

```text
1. 选择 change + openspec instructions archive --change "<name>" --json（读取 context / operationGuidance）
2. openspec status --change "<name>" --json（检查 artifact 完成度）
3. openspec list --json（读取 schema-aware 的 totalTasks / completedTasks 检查未完任务）
4. 先预检 <planningHome.changesDir>/archive/<target-name> 不存在（v2.1.1 #2277，写主 spec 前硬拦冲突！）
5. delta spec sync assessment → 用户确认后拉取 instructions specs 规则快照 → inline 同步主 specs 并全量校验
6. mkdir -p "<planningHome.changesDir>/archive" + 再次检查目标不存在 + mv "<changeRoot>" ...
```

它还可能调用 `openspec-sync-specs` 做 agent-driven sync。v2.3.0 起该 skill 还在入口消费 `lifecycleError`（停下，`archive-change.ts:147`）、`lifecycle.before`（写前执行一次，`:22`），并在 `mv` 完成后执行 `lifecycle.completed`（`:219`）。sync 必须 **inline** 执行、遇 stop/blocking 立即停止且成功后全量校验主 spec 结构（严禁委托后台）。

所以读源码时要分层：

| 路径 | 负责什么 |
|---|---|
| `openspec archive` CLI（维护模式 `#2033`） | 程序化 validate、merge、move（无 `lifecycle`）。 |
| `openspec-archive-change` skill 模板 | 指导 agent 做 `lifecycle`、archive instructions、status/sync assessment/user confirmation/move。 |
| `openspec-sync-specs` 模板 | agent-driven spec merge，可独立于 archive 调用。 |

本 FAQ 的主线是 CLI；skill 路径差异见 [`answer-arc-opsx.md`](answer-arc-opsx.md)。

## 三方分工

| 角色 | 在 archive 中负责什么 |
|---|---|
| OpenSpec CLI | 验证 change、统计 tasks、合并 delta specs、移动 change 目录。 |
| 用户 / Agent | 选择 change，确认 warnings，决定是否跳过 spec updates 或 validation。 |
| 文件系统 | 保存正式 `openspec/specs/` baseline 和 archived change 记录。 |

## 常见误区

### 误区 1：archive 会继续改业务代码

不会。业务代码应该在 apply 阶段完成。archive 只处理 OpenSpec 文件状态：主 specs 和 change 目录。

### 误区 2：tasks 没全完成，CLI 一定拒绝 archive

不会。CLI 会 warning 并要求确认。正常流程应先完成 tasks，但 CLI 允许用户显式继续。

### 误区 3：archived 一定代表 specs 已合并

不一定。`--skip-specs` 或用户拒绝 spec updates 时，change 仍会 archive，但主 `openspec/specs/` 不会吸收 delta。

### 误区 4：CLI archive 和 `openspec-archive-change` 是同一个东西

不是。CLI 是程序执行路径（维护模式 `#2033`）；`openspec-archive-change` 是 agent 操作技能。它们目标相近，但内部步骤和合并方式不同。

### 误区 5：archive 是可逆操作

没有内置 unarchive。archive 后 active change 消失，恢复需要手工移动目录或重建 change。

### 误区 6：空 capability 失败时加 marker 总能解决

不能。marker 只授权删除一个已经能被 merge/validator 完整解释的空 capability。若 `## Notes`、orphan 文本或残余 heading 会随文件一起丢失，archive 必须 hard stop 并列出 blocking lines；先处理内容，不能靠 marker 绕过。

## 参考来源

源码引用以 [`../../_digested/README.md`](../../_digested/README.md) 声明的「当前源码基线」为准：

| 来源 | 用到的结论 |
|---|---|
| `src/core/archive.ts` | `ArchiveCommand.execute()` 主流程、validation、task warning、spec updates、move directory |
| `src/core/specs-apply.ts` | `findSpecUpdates()`、`buildUpdatedSpec()`、`writeUpdatedSpec()` 和 delta merge 顺序 |
| `src/core/validation/validator.ts` | proposal/delta/main spec validation 语义 |
| `src/core/parsers/requirement-blocks.ts` | delta spec parsing、requirement block parsing、name normalization |
| `src/core/parsers/spec-structure.ts` | main spec 结构错误检查 |
| `src/utils/task-progress.ts` | archive 阶段 task checkbox 统计 |
| `src/utils/change-metadata.ts` | retirement marker 是否可 honor 及安全 reason |
| `test/core/archive.test.ts` | marker-only、blocked-content、invalid-marker 三分支与 bounded output |
| `src/cli/index.ts` | `archive [change-name]` command 和 flags |
| `src/core/templates/workflows/archive-change.ts` | `/openspec-archive-change` 模板层行为 |
| `src/core/templates/workflows/sync-specs.ts` | agent-driven sync 模板 |
| [`../../_digested/internal-spec-driven/04-archive-归档合并.md`](../../_digested/internal-spec-driven/04-archive-归档合并.md) | archive validate/merge/move 机制消化 |
| [`../06_apply-ready-to-archive-ready/answer.md`](../06_apply-ready-to-archive-ready/answer.md) | archive-ready 的前置状态 |

<details>
<summary>硬核细节与源码依据（退役三分支、回滚边界、CRLF、frontmatter、symlink 与版本演进）</summary>

- **维护模式声明（v2.3.0 `#2326` / `src/cli/index.ts:630`）**：`openspec archive` 的确定性合并处于维护模式（`#2033`），日常建议 AI agent 走 `openspec-archive-change`。
- **幂等 sync 与非 TTY（v1.8.0–v1.9.0）**：完全一致的 early-synced `ADDED`/`MODIFIED`/`REMOVED`/`RENAMED` 视为幂等 no-op（大小写/空白近似命中仍报错）；无交互 TTY 时打印可重跑命令并以 exit 1 退出；重建 spec 保留 `## Requirements` 周围空行与单一末尾 LF；已有 `YYYY-MM-DD-` 前缀不重复叠加。
- **退役三分支（v1.10.0 + v2.1.1 `#2266`）**：REMOVED 清空最后一个 requirement 时：① 仅缺授权 marker → 建议写 `retire_capabilities: true`；② 存在 `unaccounted content`（`## Notes` / orphan 文本 / 真 HTML 块 / 残余 `###` heading）→ marker 无效，必须先清理（`#2266` 放行普通文本中 `<50ms`、`<capability>` 续行）；③ marker 不可 honor → 报告 reason 且不授权删除。`--no-validate` 永不触发退役。
- **parser 正确性大修（v1.13.0–v1.13.1）**：支持 `*`/`+` 列表标记与多段重复 delta section；拒绝仅大小写不同的 requirement 名、畸形 `RENAMED` 与不可读 delta；fence 内空行不再被改写。
- **Windows 回退、CRLF 与剪裁（v1.13.2–v1.14.0）**：staging rename 遇 `EPERM`/`EXDEV` 改走 `copyThenRemoveDirectory`（fingerprint 防复制窗口并发写入）；回滚仅剪裁本次自建的 capability 目录；`matchLineEnding(rebuilt, previous)` 保留既有文件 CRLF。
- **归档已成功但退役清理失败（v1.14.1 `#1792`）**：错误码 `archive_retirement_cleanup_failed`（`src/core/archive.ts:350`）——此时 `changeRoot` **已经移走**，切勿重跑 archive，应按诊断列出的所有 recovery path 逐一清理残留备份。
- **delta 丢弃文本与顶部 YAML frontmatter（v1.14.2 `#2054` + v2.1.1 `#2273`）**：首个 `## ` 前正文、首个 requirement 前散文与额外 `## ` 段不会进主 spec（`validate` 告警，`--strict` 报错）；第 1 行顶部 YAML frontmatter 在 `validate --strict` 下豁免，`archive` 仅提示留在 change。
- **symlink 边界（v1.14.2 `#2052` + v1.14.3）**：`openspec/`、`changes/`、`specs/` 本身与单条 `spec.md` 可为 symlink（`spec-path-containment.ts` 判定），但 `archive/` **不允许**是 symlink。
- **默认确认 Yes**：`Proceed with spec updates? (Y/n)` 回车即继续，拒绝需显式输入 `n`。
- **`openspec-archive-change` skill 加固（v1.6.0 / v1.14.0 / v2.1.1 / v2.3.0）**：写主 spec 前预检归档目标冲突（`#2277`）；sync 必须 inline（严禁后台），遇 stop/blocking 立即停止且成功后全量核验主 spec 结构；`lifecycleError` 停下（`:147`）、`lifecycle.before`（`:22`）、`mv` 后 `lifecycle.completed`（`:219`）。

</details>
