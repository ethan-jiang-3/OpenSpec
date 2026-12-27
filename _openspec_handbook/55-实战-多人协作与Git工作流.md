# 55 · 实战：多人协作与 Git 工作流

> **多人用 OpenSpec + Git 时，绝大多数冲突都来自打破两条基本纪律：一个 change 对应一个 Git 分支（PR 合并后及时 archive），以及把并行边界锚定在 capability path 而不是分支名**（适用 openspec 2.4.2；该纪律是推荐团队约定而非 CLI 硬锁，同 capability path 并行仍需提前 sync 或重基线）。这一篇把团队技能作用域、`/openspec-sync-specs` 的真实方向与 4 个 BuildFlow 典型协作场景一次讲透。

---

## 为什么多人协作需要明确纪律

OpenSpec 天然适合多人协作，但团队一旦跳过边界约定，最常见四类摩擦：

| 问题 | 典型表现 | 后果 |
|---|---|---|
| **并行改同一 spec** | 两个 change 同时修改同一 capability path | 后者归档时与最新主 spec 冲突，必须先重基线 delta |
| **依赖顺序不清** | change B 依赖 change A 的基线结果 | B 抢先开工或归档，导致基线不一致 |
| **分支与 change 混用** | 多条 change 塞在同一条 Git 分支 | 代码评审与回滚时无法独立拆分 specs 与代码 |
| **合并后忘了 archive** | PR 进了 `main`，但 delta 仍留在 `changes/` | 同事拉 `main` 看不到已合入的新能力基线 |

---

## 协作基线：分支映射、技能作用域与并行边界

### 一个 change = 一个 Git 分支

在 BuildFlow 仓库里，每条活跃 change 都一一映射到独立分支，保证代码、delta spec 与 PR 评审、回滚严格同步：

```text
Git 分支                                 OpenSpec change
─────────────────────────────────────    ───────────────────────────────────
feature/add-quality-photo-check      ←→  changes/add-quality-photo-check/
feature/add-audit-export             ←→  changes/add-audit-export/
bugfix/fix-approval-status-guard     ←→  changes/fix-approval-status-guard/
```

### 团队技能作用域：`global`（默认推荐）vs `--scope project`

除了 `openspec/` 本身，团队还要先对齐一件事：`openspec-*` 工作流技能装在个人机器还是提交进 Git？

| 维度 | `global` 作用域（默认推荐） | `--scope project`（仓库内共享） |
|---|---|---|
| **Git 提交内容** | 仅提交 `openspec/`（`config.yaml`、`specs/`、`changes/`） | 提交 `openspec/`（建议写入 `skillsScope: project`）+ `.agents/skills/` 及各工具链接/拷贝 |
| **适用场景** | 绝大多数本地 CLI / IDE 多工具混用团队 | 需配合读不到个人主目录的云端托管 coding agent，或要求仓库级锁死技能文本 |
| **新成员接入** | `git pull` 后跑 `openspec update`（交互询问本机安装技能默认 `No`，需显式选 `Yes`），或脚本化跑 `openspec init --tools <ids>` | `git pull` 即自带技能文件；升级 CLI 后由一人跑 `openspec update` 并提交 |

三条落地要点（完整配置细节见 [50](50-实战-claude-code-里的-openspec-到底怎么落地.md)）：

- **项目级 `openspec update` 严格隔离**：只要仓库持有项目内技能或声明了 `skillsScope: project`，在该仓库内运行 `openspec update` 只更新仓库自身技能，绝不改动个人全局技能（若本机全局技能已过期，CLI 只打印一行提醒，让你在项目外单独更新）。
- **自动持久化 `skillsScope: project`**：在真实规划仓运行 `openspec init --scope project`（且安装至少一个工具、非 pointer-only 指针仓的 `integrationsOnly` 场景）时，CLI 会**自动将 `skillsScope: project` 写入项目 `openspec/config.yaml`**（fresh checkout 即使尚无技能文件也会被识别为 project scope）；提交该行即可让全队后续 `openspec update` 免重复询问（本机记录已知项目的 `projects.json` 属纯本地元数据，绝不入库）。
- **Windows 协同注意**：若仓库使用 `--scope project` 且由 macOS/Linux 提交了相对符号链接，Windows 成员 clone 前需开启 `git config --global core.symlinks true` 与系统开发者模式（未开启时后续运行 `openspec update` 会自动替换为普通文件拷贝）。

### 并行的真正边界是 capability path，不是 Git 分支名

“每人各拉一条分支”只能隔离文件修改，不能保证两份 delta 基于兼容的行为基线。开工前先按完整 capability path 分类：

| 两个 change 的关系 | 能否并行实施 | archive 前必须做什么 |
|---|---|---|
| **不同 path，且无跨域耦合** | 可以自由并行 | 各自 `openspec validate --strict` 后正常 archive |
| **不同 path，但共享角色、状态或事件语义** | 可有限并行 | `proposal.md` 写明影响矩阵，彼此核对关联主 spec |
| **同一 path，或改动同一 requirement** | 实现可并行，spec 基线必须串行对齐 | 约定先后顺序；前者 sync/archive 后，后者拉 `main` 重基线并重新校验 |
| **taxonomy 重构（拆分/合并/移动 path）** | 不应与普通 feature 并行 | 单独发起 rebaseline，先盘点全部 active changes |

![多人协作：异路径并行 vs 同路径同步重基](figures/55-multi-dev-capability-coordination.svg)

团队可在 PR 描述里固定一张协调表，让同域碰撞在评审前就暴露出来：

```markdown
| capability path | action | coordination |
|---|---|---|
| approvals/decision | MODIFIED | archive after #128; rebaseline against updated main spec |
| notifications/decision-events | verify only | confirm rejection rework payload does not break event schema |
```

### `/openspec-sync-specs`：把 spec 合并提前到 archive 之前

标准流程是 `propose → apply → archive`，即代码全写完归档时才把 delta 合并进 `openspec/specs/`。但在多人协作里，等一整周代码写完才更新主 spec 往往太晚——同事早已基于旧主 spec 开工了。

**`/openspec-sync-specs` 的唯一方向，是把当前 change 的 delta specs 推向 `openspec/specs/`（同时保持该 change 继续活跃，不归档、不移动目录）。** 记住它的五个核心行为：

- **方向永远是 `changes/<id>/specs/` → `openspec/specs/`**：它把你的已定稿行为合同提前合入主线供同事基于最新基线开工；**它绝不会把主线 `openspec/specs/` 拉回并更新你的 change delta**。
- **语义合并而非整文件覆盖**：`MODIFIED` 只更新被提到的 requirement，其余段落原样保留；在 sync 工作流中，若 `ADDED` 的 requirement 同名条目已存在，会按隐式 `MODIFIED` 更新（注意：处于维护模式的 CLI 确定性合并路径遇到同名且正文不同的 `ADDED` 会直接报错中止）。
- **支持子集同步**：一个多 capability change 里如果只有 `approvals/decision` 已定稿，可以只同步这一份 delta spec，不必把尚未稳定的其他 capability 一起推回主线。
- **幂等且不阻断后续归档**：相同 delta 重复执行 sync 结果一致；当已同步的 delta 与主 spec 完全一致时，最终 archive 阶段会自动跳过重复写入（no-op）。

| 当前场景 | 要不要先跑 `/openspec-sync-specs` |
|---|---|
| 你的 spec 变更已定稿，同事马上要改同一个 capability | **要**——先 sync 并提交到 `main`，让同事基于新主 spec 开工 |
| 你的 spec 已稳定，但代码实现还需几天 | **要**——行为合同先落地主线，实现继续留在 active change 里 |
| 代码与 spec 都已完成并验证通过 | 不必单独 sync，直接 `/openspec-archive-change` |
| 你的 change delta 已经落后于最新 `main` | **绝对不要**——先 `git pull` 再用 `/openspec-update-change` 重基线，绝不可拿过期 delta 反向覆写主线 |

---

## 四个典型协作场景

### 场景 1：异路径独立并行（`quality/inspections` 与 `audit/history`）

- **Alice**：开发现场质检照片核验（`add-quality-photo-check`），修改 `specs/quality/inspections/spec.md`。
- **Bob**：开发审计日志导出（`add-audit-export`），修改 `specs/audit/history/spec.md`。

两条 change 触及完全不同的 capability path，无共享语义耦合，两人可彻底并行、archive 顺序任意：

```bash
# Alice 的完整流（Bob 对 add-audit-export 执行相同节奏）
git checkout -b feature/add-quality-photo-check
/openspec-propose add-quality-photo-check
/openspec-apply-change add-quality-photo-check

git add openspec/changes/add-quality-photo-check/ src/
git commit -m "Add quality photo check"
git push -u origin feature/add-quality-photo-check
gh pr create --title "Add quality photo check"

# PR 合并后立即在 main 上归档
git checkout main && git pull
/openspec-archive-change add-quality-photo-check
git add openspec/specs/ openspec/changes/archive/
git commit -m "Archive add-quality-photo-check"
git push
```

### 场景 2：有前置依赖与 Change Stacking（`quality/inspections` → `approvals/decision`）

把大需求拆成多层串联的 change（Change Stacking）时，OpenSpec 不会自动计算 change 依赖图，必须靠**明确串行顺序 + 在 `proposal.md` 与 PR 中显式声明依赖**来守住基线。

以 BuildFlow 的“先建质检核对清单，再做审批质检门禁”为例：

- **上游 change（Alice）**：`add-inspection-checklist`，在 `specs/quality/inspections/spec.md` 建立结构化核对清单能力。
- **下游 change（Bob）**：`add-quality-gate-approval`，在 `specs/approvals/decision/spec.md` 增加“未完成核对清单禁止批准”的门禁规则。

#### 正确串联步骤

1. **Alice 先走完闭环**：完成 `feature/add-inspection-checklist` → PR 合并 → 在 `main` 上执行 `/openspec-archive-change add-inspection-checklist` 并推送。
2. **Bob 拉取新基线后开工**：

```bash
git checkout main && git pull
git checkout -b feature/add-quality-gate-approval
/openspec-propose add-quality-gate-approval
```

3. **在下游 `proposal.md` 与看板显式写明依赖与阻塞顺序**：

```markdown
## Dependencies
- `add-inspection-checklist` must be archived on `main` first.
- Assumes `openspec/specs/quality/inspections/spec.md` defines required checklist completion states.

## Conflicts
- Coordinate with `add-approval-delegation` if both changes touch manager approval preconditions.
```

并在 PR 或团队看板固定归档次序（例如 `1. add-inspection-checklist → 2. add-quality-gate-approval → 3. add-rejection-rework-items`），约定下游分支在前序 change 未进入 `main` 基线前不得归档。

4. **Review 人工核对语义冲突**：`openspec validate --strict` 检查结构、格式与最低内容门槛，但不会替你判断两个并行 change 的业务语义是否打架——评审时必须核对 delta 修改了哪些 requirement，以及这些 requirement 是否正被另一条 active change 触碰。

#### 正确串行 vs 抢跑失控

```mermaid
sequenceDiagram
    participant Main as main 分支
    participant Alice as Alice
    participant Bob as Bob

    Note over Alice: 开始 add-inspection-checklist
    Alice->>Main: PR: add-inspection-checklist
    Main->>Main: 合并 PR
    Alice->>Main: archive add-inspection-checklist
    Main->>Main: specs/quality/inspections 更新

    Note over Bob: 等待 Alice 归档完成
    Bob->>Main: git pull（获取最新主 spec）
    Note over Bob: 开始 add-quality-gate-approval
    Bob->>Main: PR: add-quality-gate-approval
    Main->>Main: 合并 PR
    Bob->>Main: archive add-quality-gate-approval

    Note over Main: 基线一致，无冲突
```

如果 Bob 不等 Alice 归档就抢跑基于旧主 spec 开工：

```mermaid
sequenceDiagram
    participant Main as main 分支
    participant Alice as Alice
    participant Bob as Bob

    Note over Alice,Bob: 同时基于旧基线开工
    Alice->>Main: PR: add-inspection-checklist
    Bob->>Main: PR: add-quality-gate-approval（旧 specs）
    Main->>Main: 合并并归档 Alice 的 change
    Main->>Main: specs/quality/inspections 更新
    Main->>Main: 合并 Bob 的 PR
    Bob->>Main: archive add-quality-gate-approval

    Note over Main: Bob 的 delta 缺少 Alice 的基线变更<br/>主 spec 基线不一致
```

### 场景 3：同路径并行修改（`approvals/decision` 同步与重基线）

假设两位工程师都要修改同一个 capability `approvals/decision`（`openspec/specs/approvals/decision/spec.md`）：

- **Alice**：`add-approval-delegation`（为项目经理新增临时审批代理权）；
- **Bob**：`add-rejection-rework-items`（细化驳回动作，要求附带整改清单项）。

**默认首选依然是错开时间**：Alice 先合并并归档，Bob 再拉取最新 `main` 开工。

**若因工期紧张必须并行，按“上游主动 sync/archive → 下游拉主线后用 `/openspec-update-change` 重基线”配合**：

#### 1. Alice 的主动路径：提前推入主 spec（或先完成归档）

Alice 的审批代理 delta 一旦评审定稿，哪怕代码还没写完，就先把 `approvals/decision` 推回主线（若已完成全部实现，则直接走 `/openspec-archive-change`）：

```bash
# Alice 在审批代理 delta 定稿后提前同步进 openspec/specs/
/openspec-sync-specs add-approval-delegation
git add openspec/specs/approvals/decision/spec.md openspec/changes/add-approval-delegation/
git commit -m "Sync approvals/decision delta for approval delegation"
# 通过 PR 合并到 main，让团队立刻看到最新主 spec
```

#### 2. Bob 的重基线路径：拉最新主 spec → 用 `/openspec-update-change` 重写自己的 delta

Alice 的更新进入 `main` 后，Bob 不要继续拿着旧 delta 硬跑 archive，更不要对自己的过期分支跑 `/openspec-sync-specs`：

```bash
# 1. 拉取 main，获取 Alice 更新后的 openspec/specs/approvals/decision/spec.md
git checkout feature/add-rejection-rework-items
git pull origin main

# 2. 阅读最新主 spec，再用 /openspec-update-change 基于新基线重基线自己的 delta
#    例如：Alice 刚在 approvals/decision 中新增了「受托代理审批人」条款，
#    Bob 在自己的 MODIFIED delta 里保留该代理审批人语义，再叠加「驳回必须附带整改清单项」，
#    同时联动核对 changes/add-rejection-rework-items/ 下的 design.md 与 tasks.md
/openspec-update-change add-rejection-rework-items

# 3. 严格校验重基线后的 change
openspec validate add-rejection-rework-items --type change --strict

# 4. 提交重基线结果，继续完成实现并在 PR 合并后归档
git add openspec/changes/add-rejection-rework-items/
git commit -m "Rebaseline approvals/decision delta against approval delegation"
# ... PR 合并后在 main 上执行：
/openspec-archive-change add-rejection-rework-items
```

> **高危反模式警告：绝不要在过期 delta 上执行 `/openspec-sync-specs`！** `/openspec-sync-specs` 的方向是把当前 change 的 delta **推送写入** `openspec/specs/`。Bob 如果在未重基线的过期分支上运行它，会把基于旧基线写的 `MODIFIED` 块推回主 spec，轻则覆盖掉 Alice 刚刚合入的条款，重则制造隐蔽漂移。正确工具永远是：**先 `git pull` 读取最新主 spec，再用 `/openspec-update-change` 修订自己的 change delta**。

同路径协作还需记住三条边界：

- **优先用 `/openspec-archive-change` 归档**：多人改同一 capability 时，优先使用工作流技能 `/openspec-archive-change`（由 agent 做语义合并并执行 `change.archive.before` / `change.archive.completed` 检查点），而不要依赖处于维护模式的终端 CLI `openspec archive`。若需按顺序收尾多条已完成且有局部重叠的 change，可启用 custom profile 的 `/openspec-bulk-archive-change`，它会先核对代码库实际落地状态再逐条合并与触发检查点。
- **能力退役（retire）与在途修改冲突**：若某条 PR 要退役整个 capability，必须先盘点同 path 的全部 active changes 并完成/取消/重基线，否则在途分支要到归档时才发现目标消失；即使声明了 `retire_capabilities: true`，主 spec 里遗留的 `## Notes` 或未归属段落也会阻止删除，须经团队评审迁出或显式清理。
- **不要用 symlink 共享 `openspec/specs/` 企图绕开冲突**：符号链接布局不受官方支持（`openspec archive` 会直接拒绝归档符号链接 change 目录），且两人改的仍是同一份文件、反而破坏可追溯性；跨仓库共享正式 spec 请使用 Store（见 [25](25-高级-多仓协作.md) 与 [26](26-高级-治理边界与漂移维护.md)）。

### 场景 4：开发中途插队紧急 bugfix

Bob 正在开发 `feature/add-audit-export`，线上突然爆出审批状态守卫漏洞，需要立刻修复 `approvals/decision`：

```bash
# 1. 暂存当前分支工作（或先提交 WIP；经常并行处理插队或同时跑多个 agent 时，更推荐 `git worktree add` 开独立工作树，免去 stash 切分支损耗；若使用外置 Store，配合 `checkout: dedicated` + `openspec store bind`，见 25 篇）
git stash

# 2. 基于最新 main 开独立 bugfix 分支与 change
git checkout main && git pull
git checkout -b bugfix/fix-approval-status-guard
/openspec-propose fix-approval-status-guard
/openspec-apply-change fix-approval-status-guard
git add openspec/ src/
git commit -m "Fix approval status transition guard"
git push -u origin bugfix/fix-approval-status-guard
gh pr create --title "Fix approval status transition guard"

# 3. PR 合并后立刻归档
git checkout main && git pull
/openspec-archive-change fix-approval-status-guard
git add openspec/
git commit -m "Archive fix-approval-status-guard"
git push

# 4. 切回原 feature 分支并同步最新 main 基线
git checkout feature/add-audit-export
git rebase main
git stash pop
```

---

## Git 分支模型与常见故障处置

### Feature Branch + PR 主线模型

```mermaid
gitGraph
    commit id: "initial"
    branch feature/add-quality-photo-check
    checkout feature/add-quality-photo-check
    commit id: "propose quality-photo-check"
    commit id: "implement quality-photo-check"
    checkout main
    merge feature/add-quality-photo-check tag: "PR merged"
    commit id: "archive quality-photo-check"

    branch feature/add-audit-export
    checkout feature/add-audit-export
    commit id: "propose audit-export"
    commit id: "implement audit-export"
    checkout main
    merge feature/add-audit-export tag: "PR merged"
    commit id: "archive audit-export"
```

标准节奏始终是五步：从 `main` 拉分支 → 分支内 `propose` + `apply` → 代码与 delta spec 同 PR 评审 → 合并到 `main` → 立即在 `main` 上执行 archive 并提交。

### 常见故障速查

#### Q1：两人同时归档产生了 Git 冲突怎么办？

先区分两类失败：如果是 delta 与最新主 spec 不匹配，archive 本身会中止而不落盘，按场景 3 重基线即可；如果是**两条已经各自完成 archive 的提交**在推送 `main` 时发生 Git 冲突，后推送者拉取并手工合并冲突标记：

```bash
git pull
# 打开冲突的 openspec/specs/approvals/decision/spec.md
# 保留双方已验证通过的 requirement 与 scenario，删除冲突标记
openspec validate --specs --strict
git add openspec/specs/approvals/decision/spec.md
git commit -m "Resolve archive conflict on approvals/decision"
git push
```

预防方式很简单：归档前一律先 `git pull`，并尽量通过串行 PR 节奏完成归档。

#### Q2：忘了 archive `change-a` 就开工了 `change-b`

先回到 `main` 补做 `/openspec-archive-change change-a` 并推送；然后拉取最新 `main` 到 `change-b` 分支，若 `change-b` 刚起步可直接重新 `/openspec-propose`，若已写了不少内容则用 `/openspec-update-change change-b` 对照最新主 spec 更新 delta 并重跑 `openspec validate change-b --type change --strict`。

#### Q3：快速判断两条 change 能否并行

| 关系条件 | 能否并行 | 处理策略 |
|---|---|---|
| 修改不同 capability spec 文件 | 可以 | 各自独立分支推进，归档顺序任意 |
| 修改同一 spec 的不同 requirement | 谨慎并行 | 约定先合并方提前 `/openspec-sync-specs`，后方拉 `main` 用 `/openspec-update-change` 重基线 |
| 修改同一 requirement | 不建议 | 错开时间串行执行，避免语义覆写 |
| 存在明确前后依赖 | 不能 | 按场景 2 串行推进，上游归档后下游再开工 |

---

## 团队落地规范与 3 人周协作节奏

### Do's & Don'ts、命名规范与 PR 模板

| 推荐做法 | 避免做法 |
|---|---|
| 一个 change 对应一个独立 Git 分支 | 多条 change 混在同一分支里打包提交 |
| PR 合并后立即在 `main` 上 archive | 合并后把已上线 change 长期遗留在 `changes/` |
| 每天开工前 `git pull` 对齐最新 `openspec/specs/` | 基于数天前的旧主 spec 盲写 delta |
| 在 `proposal.md` 与 PR 中写清依赖与触及 path | 不沟通、不声明，等归档撞车才发现改了同一条 |

推荐分支与 change 命名对齐：

```text
功能类：feature/<name>  →  add-<feature>
修复类：bugfix/<name>   →  fix-<issue>
重构类：refactor/<name> →  refactor-<component>
```

在仓库内放置 `.github/pull_request_template.md`，强制每次评审把代码、delta spec 与归档状态放在同一屏核对：

```markdown
## OpenSpec Change
- Change ID: `<change-name>`
- Change Path: `openspec/changes/<change-name>/`

## Dependencies
- [ ] No dependencies
- [ ] Depends on archived change: `<upstream-change>`

## Capabilities Modified
- [ ] No spec changes
- [ ] Modified paths: (e.g., `approvals/decision`, `quality/inspections`)

## Archive Checklist
- [ ] `openspec validate <change-name> --type change --strict` passed
- [ ] Tests passing and ready to archive immediately after merge
```

### BuildFlow 三人团队两周协作示例

- **Alice**：负责工序申请与质检核对（`requests/submission`、`quality/inspections`）
- **Bob**：负责审批流（`approvals/decision`）
- **Carol**：负责通知与审计（`notifications/decision-events`、`audit/history`）

**第 1 周（全员异路径并行）**：

```text
Alice: feature/add-request-filters   → 修改 specs/requests/submission/spec.md
Bob:   feature/add-decision-history  → 修改 specs/approvals/decision/spec.md
Carol: feature/add-decision-notify   → 修改 specs/notifications/decision-events/spec.md
```

三人分别改不同 capability path，独立 PR、独立归档，零碰撞。

**第 2 周（含前置依赖的协同）**：

```text
Alice: feature/add-inspection-checklist  → 修改 specs/quality/inspections/spec.md
Bob:   feature/add-quality-gate-approval → 依赖 Alice 的核对清单状态，修改 specs/approvals/decision/spec.md
Carol: feature/add-audit-export          → 修改 specs/audit/history/spec.md
```

1. **周一站会**：三人宣布本周触及的 capability path；Bob 登记对 `add-inspection-checklist` 的前置依赖。
2. **周三**：Alice 的核对清单规格定稿后执行 `/openspec-sync-specs`（或完成合并与 `/openspec-archive-change`）并通知团队；Bob `git pull` 拉取最新 `specs/quality/inspections/spec.md` 后切出分支启动 `add-quality-gate-approval`。
3. **周五评审与收尾**：每个 PR 同时评审代码与 delta spec；合并后立即在 `main` 归档，保证下周一全队从干净一致的主基线出发。

### 跨仓库协同提示（Store / Presets / 并行 checkout）

本文聚焦单仓多开发协作；若系统拆成多个代码库并需共享规划仓库、跨仓引用 specs、跨项目复用配置或双 worktree 并行写规划，请使用 OpenSpec 的 Store、`presets:` 与 `checkout: dedicated`（完整选型见 [25](25-高级-多仓协作.md)，27 问生产排错与 PR-before-archive 实战见 [`_faq_on_digested/19` · 多仓协作实践](../_faq_on_digested/19_multi-repo-in-practice/answer.md)）。

注意两条硬边界：当业务仓库的 `openspec/config.yaml` 仅作为指针指向外部 Store（配置了 `store: <id>` 且本地无独立 `specs/`/`changes/`）时，**`lifecycle:` 与 `presets:` 都必须写在 Store 仓库自身的 `openspec/config.yaml` 中**——写在指针仓库里会按 fail-closed 直接报错（`lifecycleError` / `preset_link_invalid`）；而在指针仓里声明 `references:` 会在 `openspec doctor` 中触发 `pointer_declarations_inert` 警告（其余 `schema`/`context`/`rules`/`operations` 在指针仓静默忽略）。

---

## 压缩结论

1. **一个 change = 一个 Git 分支**，PR 合并后及时在 `main` 上执行 `/openspec-archive-change` 完成基线闭环。
2. **团队默认采用 `global` 技能作用域**，只提交 `openspec/`；仅当云端托管 agent 需要时选 `--scope project` 并提交 `skillsScope: project`。
3. **并行的真实边界是 capability path**：异路径自由并行，同路径优先错开，确需并行时由先定稿方执行 `/openspec-sync-specs` 推入主 spec，后方拉取 `main` 后用 **`/openspec-update-change`** 重基线并严格校验。
4. **切勿在过期 delta 上运行 `/openspec-sync-specs`**：它的方向永远是把 change 推向主 spec，而非把主 spec 拉进 change。
5. **跨 change 依赖必须在 `proposal.md` 与 PR 中显式声明**，上游归档进 `main` 后下游再开工或归档。
6. **Code Review 同时审代码与 delta spec**，合并前跑通 `openspec validate --strict`。
