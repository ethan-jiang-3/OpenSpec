# `/openspec-repair` 深度探究：从上游 Issue #821 到我们已有的研究

> 这是对 `answer.md` 中 "社区呼声最高的 Feature Request — `/openspec-repair`" 一条的展开。
> 来源：GitHub Issue #821、#684、upstream docs（commands.md, reviewing-changes.md）、`openspec-verify-change` / `openspec-update-change` 源码实现（`src/core/templates/workflows/verify-change.ts`、`update-change.ts`），
> 以及本专题库已有的 [`11_keep-specs-aligned/`](../11_keep-specs-aligned/answer.md) 与 [`17_review-and-validation-surface/`](../17_review-and-validation-surface/answer.md)。
> （注：下文引述 Issue 时保留当时的 `/openspec-*` 叫法；当前唯一分发形态为 skill，Claude 等宿主写作 `/openspec-*`、Codex 写作 `$openspec-*`，且 `openspec/config.yaml` 的 `context` 与 `operations.{apply,archive}.guidance` 已分别作为 Apply/Archive 的原生输入生效。）

---

## 一、Issue #821 到底在说什么

**标题**：Feature Request: Add `/openspec-repair` command to support spec-consistent repair after `/openspec-apply-change`

**核心痛点**：当前标准工作流 `/openspec-propose` → `/openspec-apply-change` → test → `/openspec-archive-change` 中间有一个**手工黑洞**。apply 之后本地测试发现 bug 或不一致，开发者必须**手动**指挥 AI 做四件事：

1. 修代码
2. 如果 spec 写错了 → 更新 `spec.md`
3. 如果架构变了 → 更新 `design.md`
4. 更新 `tasks.md`

每一步都是重复的口头指令（"把 spec 里那条也改一下""tasks 那个 checkbox 还没勾"），而且**四者之间没有自动一致性保证**。修了代码忘了改 spec？下次 apply 读到旧 spec，agent 又被带偏。

**提出的方案**：一个 `/openspec-repair` 命令，由 agent 自动执行：

```
发现问题
  ├── 分析根因：是 implementation 错了，还是 specification 不完整/不正确？
  │
  ├── 如果 implementation 错 → 只修代码，spec 不动
  │
  └── 如果 specification 不完整/不正确 →
       更新 spec.md（如果需要）→ 更新 design.md（如果需要）
       → 更新 tasks.md → 更新 implementation
       → 验证一致性 → change 保持 archive-ready
```

**期望的工作流变化**：

```
Before:  /openspec-propose → /openspec-apply-change → test → (手工修复循环) → /openspec-archive-change
After:   /openspec-propose → /openspec-apply-change → test → /openspec-repair → /openspec-archive-change
```

**当前状态**：Feature request，open，尚未实现。

---

## 二、但上游维护者和社区指出了什么——这不是孤立的

Issue #821 的讨论中，维护者和社区成员指出 `/openspec-repair` 的需求**已经被三个已有命令部分覆盖**。这不是"应该做一个新命令还是不做"的二元问题，而是**三个现有命令各自覆盖了 repair 的一部分，但拼起来仍然有缝**。

### 2.1 `/openspec-verify-change` — 发现问题，但不修

v0.20.0 引入，属于 **`custom` profile**（OpenSpec 的 profile 只有 `core` 与 `custom` 两种，`core` 默认只含 `propose`/`explore`/`apply`/`archive`，`verify` 需切到 `custom` 勾选启用）。在 apply 之后、archive 之前运行。按三个维度检查：

| 维度 | 检查什么 | 严重度分级 |
|------|---------|-----------|
| **Completeness** | 所有 tasks 是否完成、所有 requirements 是否实现、所有 scenarios 是否覆盖 | CRITICAL / WARNING |
| **Correctness** | 实现是否匹配 spec 意图、边界情况是否处理、错误状态是否匹配 spec 定义 | CRITICAL / WARNING |
| **Coherence** | 设计决策是否反映在代码中、命名约定是否一致、模式是否匹配 design.md | WARNING / SUGGESTION |

技术实现：agent 先运行 `openspec status --change "<name>" --json` 与 `openspec instructions apply --change "<name>" --json`（`verify-change.ts:50`），直接消费 CLI 按 schema `apply.tracks` 聚合好的顶层 `tasks` 与 `progress`、按 `artifactPaths.<id>.outputPath` 落在 `specs/` 下的输出路径发现 delta specs（对 `REMOVED`/`RENAMED` 还会先从 `<planningHome.root>/openspec/specs/<capability-path>/spec.md` 按精确规范化名称读取主 spec 基线），再搜索代码库寻找实现与 `#### Scenario:` 测试覆盖证据。

**关键限制**：verify 只诊断不治疗。它产出报告（CRITICAL / WARNING / SUGGESTION），但**不修任何东西**。发现 spec 和代码不一致时，它只能说"这里有问题"，不会自动判断是改 spec 还是改代码，更不会执行修复。

**和我们的研究对照**：[`11_keep-specs-aligned/`](../11_keep-specs-aligned/answer.md) 与 [`17_review-and-validation-surface/`](../17_review-and-validation-surface/answer.md) 均已指出 `openspec validate` 是结构 linter、抓不出 specs↔代码漂移。`/openspec-verify-change` 比 `openspec validate` 更进一步（agent 驱动的语义检查 vs 纯结构 lint），但它仍然只是**诊断层**。

### 2.2 `/openspec-update-change` — 修 artifacts，但假设实现是对的

v1.6.0 引入（PR #1278）。当你想修改 planning artifacts（proposal/specs/design/tasks）而**不碰代码**时使用。它修改 artifacts 并自动调和依赖产物之间的不一致。

**场景**：propose 产出的 spec 不够好 → `/openspec-update-change` 修改 spec → 自动更新 design 和 tasks 里受影响的部分 → change 保持内部一致。

**关键限制**：update 的隐含前提是"修改 artifacts 去更好地描述**已经确定的**需求"，而不是"实现中发现了 spec 的错误并需要双向修复"。它不分析代码实现，也不判断"到底是代码错了还是 spec 错了"——它假设你在调 artifacts。

### 2.3 `/openspec-continue-change` — 补建未完成的 `ready` 工件，但不重写已有工件或做修复决策

在创建空 change scaffold 后，每次调用按 DAG 顺序**只创建尚未落盘的下一个 `status: "ready"` 工件**（以及补齐半写完的 glob 工件缺口）；当规划工件已全部存在（`isPlanningComplete: true`）时，它会直接交棒给 apply 并停止（`#2274`），**不会重新生成已为 `done` 的工件**（修订已有工件归 `openspec-update-change` 负责）。

**关键限制**：continue 只按 schema 推进缺失的构建前沿（build frontier），不执行"对比 spec 和代码 → 判断谁错了 → 修复"这个决策循环。

### 2.4 三个命令的覆盖矩阵

| 能力 | `/openspec-verify-change` | `/openspec-update-change` | `/openspec-continue-change` | 理想的 `/openspec-repair` |
|------|:---:|:---:|:---:|:---:|
| 发现 spec↔代码不一致 | ✅ 诊断 | ❌ | ❌ | ✅ |
| 判断根因（spec 错还是代码错） | ❌ | ❌ | ❌ | ✅ |
| 修 spec | ❌ | ✅ 但假设 spec 是主动要改的 | ❌ | ✅ 自动判断是否需要 |
| 修代码 | ❌ | ❌ | ❌ | ✅ |
| 更新关联 artifacts（design/tasks） | ❌ | ✅ 自动调和 | ❌ | ✅ |
| 保持 archive-ready | ❌ | ✅ | ❌ | ✅ |

**结论**：三者拼起来覆盖了 repair 的很多子任务，但缺少核心的一块——**根因判断 + 双向修复的自动决策**。这正是 Issue #821 要解决的。

---

## 三、Issue #684：同一个问题的另一个入口

**标题**：How to update specifications during the apply phase?

在 #821 之前，社区已经通过 #684 问过类似问题：apply 中途发现 spec 不够细，怎么办？

**官方回答**：
1. 暂停 apply
2. 手动编辑 change 目录下的 artifact 文件（`proposal.md`、`specs/<capability>/spec.md`、`design.md`、`tasks.md`）
3. 重新运行 `/openspec-apply-change`（它每次调用都会通过 `generateApplyInstructions()` 重新读取所有 `contextFiles` 并重算状态与警告——源码 `src/commands/workflow/instructions.ts:546, 600-604, 717`）
4. 或者用 `/openspec-update-change`（v1.6.0+）来自动调和关联产物

**核心态度**：OpenSpec 是"fluid, not phase-locked"——没有阶段锁，随时可以编辑 artifacts 再重新 apply。哲学上是灵活的，但**实操上仍然是手工的**。#821 的 `/openspec-repair` 就是要把这个手工循环自动化。

**关联 issues**：#673（dedicated "clarify" command）、#618（fixing mistakes in completed changes）、#264、#119、#141——都在不同角度描述同一个 gap：**apply 之后的修复循环缺少工具支持**。

---

## 四、和本专题库独立发现的对照

这是我们自己的研究**超前于社区平均水平**的又一个证据：

### 4.1 [`11_keep-specs-aligned/answer.md`](../11_keep-specs-aligned/answer.md) 的四招修复原语

我们自己总结的四招修复法（内容失准→propose 改再 archive、漏能力→ADDED 补、噪声 change→挪走、archive not found→grep 对齐）**本质上就是手工版 `/openspec-repair`**。Issue #821 想做的就是把"招一"（发现 spec 说错了→改 spec→改代码→改关联产物→验证）从**人工编排**变成**一条命令**。

我们的 `answer.md` 里的"修复原语"（招一～招四）和 Issue #821 的 automated repair loop 描述的是**同一个工作流，只是自动化程度不同**——Issue #821 希望把这些操作原语封装成一个 **agent 可执行的决策树**，让 agent 自动判断该改代码还是改 spec、该用 `MODIFIED` 还是 `ADDED`。

### 4.2 漂移成为默认状态的结构性根因

> specs 只在 archive 那一刻被写入；requirement 没有稳定 ID（标题即身份）；而且没有任何工具持续对账。⇒ 漂移是默认状态

Issue #821 可以被理解为：**社区终于意识到"手工对账"的负担太重了，要求工具化**。而我们在 [`11_keep-specs-aligned/`](../11_keep-specs-aligned/answer.md) 与 [`18_context-rot-and-direction-drift/`](../18_context-rot-and-direction-drift/answer.md) 的源码分析中已经指明：根因不只是缺一个命令，而是 requirement 身份模型、archive 唯一写入点与零自动对账三者叠加导致的结构性漂移。

---

## 五、关键判断：`/openspec-repair` 为什么还没做

综合上游讨论和我们的研究，可以推断几个原因：

1. **设计难度高**：不像 verify（只读诊断）或 update（假设 artifacts 是主动要改的），repair 需要 agent 做出**根因判断**——代码错了还是 spec 错了？这个判断在不理解业务语义的情况下容易出错。修错了方向（spec 本来对的但 agent 把它改成匹配错误代码）比不修更糟糕。

2. **三个现有命令已经降低了痛点**：verify 能发现问题、update 能修订已有 artifacts、continue 能补齐缺失的 `ready` 工件——虽然拼起来有缝，但缝已经比 v1.0 时代小得多。维护者可能认为优先级不如 initiative/workspace 等架构级工作。

3. **和 OpenSpec 的哲学张力**：OpenSpec 的核心哲学是"specs 是人 + 纪律 + 巡检的责任"。做一个自动判断"spec 对还是代码对"的工具，某种程度上是把人类的决策责任外包给 agent——和 OpenSpec "spec 是人类意图的表达"的定位有张力。

4. **`/openspec-verify-change` + `/openspec-update-change` 的组合已经覆盖了 80% 的场景**：verify 告诉你哪里不对，update 让你改 artifacts——剩下 20% 是"我不确定该改 spec 还是改代码"的场景。对很多用户来说，这 20% 可以靠 `/openspec-explore`（和 agent 讨论）来解决。

---

## 六、对我们自己的启示

1. **`_faq_on_digested/11_keep-specs-aligned/` 的价值被上游验证了**：Issue #821 描述的问题和我们"怎么别让 main specs 和代码对不上"回答的是同一件事。我们的四招修复法可以直接映射到 `/openspec-repair` 期望的自动化流程。

2. **结构性漂移分析超前于社区**：我们在上游 issue 提出之前就已经从源码层面系统梳理了漂移机理（身份模型脆弱性、archive 是唯一写入点、无对账基础设施）与硬/软能力边界（见 [`11_keep-specs-aligned/`](../11_keep-specs-aligned/answer.md) 与 [`18_context-rot-and-direction-drift/`](../18_context-rot-and-direction-drift/answer.md)）。Issue #821 是一个具体 feature request，与我们的机理分析互补。

3. **修复自动化是 SDD 工具的必答题**：如果 OpenSpec 不做 `/openspec-repair`，竞品（SpecKit 的 clarify/review phase、Kiro 的 Spec Check）会在这个维度拉开差距。我们跟踪这个问题可以作为判断 OpenSpec 竞争力的一个指标。

---

## 参考来源

- [Issue #821 — `/openspec-repair` feature request](https://github.com/Fission-AI/OpenSpec/issues/821)
- [Issue #684 — How to update specifications during apply](https://github.com/Fission-AI/OpenSpec/issues/684)
- [upstream `docs/commands.md` — `/openspec-verify-change` 定义](https://github.com/Fission-AI/OpenSpec/blob/main/docs/commands.md)
- [upstream `docs/reviewing-changes.md`](https://github.com/Fission-AI/OpenSpec/blob/main/docs/reviewing-changes.md)
- [`../11_keep-specs-aligned/answer.md`](../11_keep-specs-aligned/answer.md) — 我们自己的手工修复四招
- [`../17_review-and-validation-surface/answer.md`](../17_review-and-validation-surface/answer.md) — 归档前审阅与校验工具面边界
- [`../18_context-rot-and-direction-drift/answer.md`](../18_context-rot-and-direction-drift/answer.md) — 硬能力与软能力边界分析
- `src/core/templates/workflows/verify-change.ts`、`src/core/templates/workflows/update-change.ts`、`src/core/validation/validator.ts`、`src/core/specs-apply.ts` — verify / update / validate / archive 合并源码
