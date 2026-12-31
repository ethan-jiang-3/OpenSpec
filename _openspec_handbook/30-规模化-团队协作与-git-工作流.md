# 30 · 规模化：团队协作与 Git 工作流

> **多人用 OpenSpec + Git 时，绝大多数冲突都来自打破两条基本纪律：一个 change 对应一个 Git 分支（PR 合并后及时 archive），以及把并行边界锚定在 capability path 而不是分支名**（适用 openspec 2.5.0；该纪律是团队约定而非 CLI 硬锁，同 capability path 并行仍需提前 sync 或重基线）。这一篇把团队多工具技能作用域、`/openspec-sync-specs` 的真实方向与 4 个 BuildFlow 协作场景一次讲透。

---

## 一、协作基线：分支映射、多工具作用域与并行边界

### 1. 一个 change = 一个 Git 分支

每条活跃 change 一一映射到独立分支，让代码、delta spec、PR 评审与回滚严格绑定：

```text
Git 分支                                 OpenSpec change
─────────────────────────────────────    ───────────────────────────────────
feat/request-attachments             ←→  changes/add-request-attachments/
feat/quality-checklist               ←→  changes/add-quality-checklist/
bugfix/fix-approval-status-guard     ←→  changes/fix-approval-status-guard/
```

### 2. 多工具团队的技能作用域（`global` vs `--scope project`）

团队同时使用 Claude Code、Codex 与 DSH 时，所有人共享仓库内同一份 `openspec/` 事实层；技能作用域按下面规则选型（三工具落盘细节见 [02](02-起步-claude-code-codex-与-dsh-多工具落地.md)）：

| 维度 | `global` 作用域（默认推荐） | `--scope project`（仓库内共享） |
|---|---|---|
| **Git 提交内容** | 仅提交 `openspec/`（`config.yaml`、`specs/`、`changes/`） | 提交 `openspec/`（含自动写入的 `skillsScope: project`）+ `.agents/skills/` 与各工具链接/拷贝 |
| **适用场景** | 绝大多数本地多工具混用团队 | 接入读不到开发者主目录的云端托管 agent，或按仓锁死技能文本 |
| **新成员接入** | `git pull` 后跑 `openspec init --tools <ids>`；若跑交互式 `openspec update`，询问是否本机安装技能时**默认 `No`**，需显式选 `Yes` | `git pull` 即自带技能；升级 CLI 后由一人跑 `openspec update` 提交 |

两条关键隔离与跨平台细节：
- **项目级 `openspec update` 严格隔离**：只要仓库有项目级技能或声明了 `skillsScope: project`，在项目内跑 `openspec update` 只刷新当前仓、绝不动个人全局技能。
- **Windows 协同**：若仓库采用 `--scope project` 并由 macOS/Linux 提交了 `.claude/skills/` 相对软链，Windows 队友 clone 前应开启 `git config --global core.symlinks true` 与开发者模式（否则 `openspec update` 会自动降级为文件拷贝）。

### 3. 并行的真正边界是 capability path，不是分支名

| 两条 change 的关系 | 能否并行实施 | archive 前必做动作 |
|---|---|---|
| **不同 path 且无跨域耦合** | 自由并行 | 各自 `openspec validate <change> --type change --strict` 后任意顺序 archive |
| **不同 path 但共享角色/状态/事件** | 有限并行 | `proposal.md` 写影响矩阵，彼此核对关联主 spec |
| **同一 path 或改同一 requirement** | 实现可并行，spec 须串行对齐 | 先定稿方提前 sync/archive；后方拉 `main` 用 `/openspec-update-change` 重基线 |
| **taxonomy 重构（拆/合/移 path）** | 禁与普通 feature 并行 | 单开受控 rebaseline（见 [33](33-治理-硬软能力边界与长期防漂移.md)） |

![多人协作：异路径并行 vs 同路径同步重基](figures/30-multi-dev-capability-coordination.svg)

### 4. `/openspec-sync-specs`：单向推入主 spec，绝不反向拉取

**`/openspec-sync-specs` 的唯一方向是 `changes/<id>/specs/` → `openspec/specs/`**（保持该 change 继续活跃、不归档目录）：
- 语义合并而非整文件覆盖，支持多 capability 中只同步已定稿子集，幂等且不阻断后续 archive；注意同步工作流中若 `ADDED` 条目在主 spec 已存在会按隐式 `MODIFIED` 更新（而维护模式的终端 CLI `openspec archive` 遇同名且正文不同的 `ADDED` 会直接报错中止）；
- **高危反模式警告**：**绝不要在落后于 `main` 的过期分支上执行 `/openspec-sync-specs`**——它不会把主 spec 拉进你的 change，反而会拿旧基线 delta 反向覆盖同事刚合入的新条款！落后时必须先 `git pull`，再用 **`/openspec-update-change`** 重基线自己的 delta。

| 当前场景 | 要不要先跑 `/openspec-sync-specs` |
|---|---|
| 你的 spec 已定稿，同事马上要改同一 capability，或代码还需数天 | **要**——提前推入主线并提交 PR，让队友基于最新主 spec 开工 |
| 代码与 spec 都已完成并验证通过 | 不必单独 sync，直接 `/openspec-archive-change` |
| 你的分支 delta 已经落后于最新 `main` | **绝对不要**——先 `git pull`，再用 `/openspec-update-change` 重基线 |

---

## 二、四个 BuildFlow 典型协作场景

### 场景 1：异路径独立并行（`requests/submission` 与 `quality/inspections`）

与上图左侧一致：Alice 在 `feat/request-attachments` 改 `specs/requests/submission/spec.md`，Bob 在 `feat/quality-checklist` 改 `specs/quality/inspections/spec.md`，两者零重叠、任意顺序归档：

```bash
git checkout -b feat/request-attachments
# 对话里执行 /openspec-propose 与 /openspec-apply-change（Codex 用 $openspec-*）
git add openspec/changes/add-request-attachments/ src/
git commit -m "Add request attachments" && git push -u origin feat/request-attachments
gh pr create --title "Add request attachments"

# PR 合并后立刻在 main 上归档沉淀
git checkout main && git pull
# 执行 /openspec-archive-change add-request-attachments
git add openspec/specs/ openspec/changes/archive/
git commit -m "Archive add-request-attachments" && git push
```

### 场景 2：前置依赖与 Change Stacking（`quality/inspections` → `approvals/decision`）

OpenSpec 不自动计算跨 change 依赖图。当 Bob 的 `add-quality-gate-approval` 依赖 Alice 的 `add-inspection-checklist` 基线时：
1. Alice 先合并 PR 并在 `main` 完成归档；
2. Bob `git checkout main && git pull` 获取最新主 spec 后再开分支 `propose`；
3. 在下游 `proposal.md` 与 PR 中显式声明 `## Dependencies` 与 `## Conflicts`，人工评审时核对重叠 requirement。

```mermaid
sequenceDiagram
    participant Main as main 分支
    participant Alice as Alice（上游）
    participant Bob as Bob（下游）

    Alice->>Main: PR + 合并 add-inspection-checklist
    Alice->>Main: archive（更新 specs/quality/inspections）
    Bob->>Main: git pull 获取最新主 spec
    Note over Bob: 基于新基线 propose & apply add-quality-gate-approval
    Bob->>Main: PR + 合并 + archive（基线一致，无冲突）
```

### 场景 3：同路径并行修改（`approvals/decision` 提前 Sync + 重基线）

Alice（`add-approval-delegation`）与 Bob（`add-rejection-rework-items`）必须同时改 `approvals/decision`：

1. **先定稿方（Alice）主动推主 spec**：在 delta 评审定稿后提前跑 `/openspec-sync-specs add-approval-delegation`，经 PR 合入 `main` 让全队看到最新基线；
2. **后方（Bob）拉 `main` 重基线**：

```bash
git checkout feature/add-rejection-rework-items
git pull origin main                                                # 拿到 Alice 更新后的主 spec
# 在对话里运行 /openspec-update-change add-rejection-rework-items
# 保留 Alice 的代理审批条款，再叠加自己的驳回整改清单项，并联动核对 design/tasks
openspec validate add-rejection-rework-items --type change --strict
git add openspec/changes/add-rejection-rework-items/
git commit -m "Rebaseline approvals/decision delta"
```

*(多人改同 capability 优先走 `/openspec-archive-change`，多条重叠 change 收尾可开 custom profile 的 `/openspec-bulk-archive-change`；若某 PR 要用 `retire_capabilities: true` 退役整个 capability，须先排空同 path 下队友的所有活跃 change 再归档；切勿用 symlink 共享 `openspec/specs/` 企图绕开冲突。)*

### 场景 4：开发中途插队紧急 Bugfix

Bob 正在做 `feat/quality-checklist`，线上突发审批状态守卫漏洞：
- **推荐用 `git worktree add` 开独立工作树**处理紧急 bugfix，零 stash 损耗（若用外置 Store，配 `checkout: dedicated` + `openspec store bind`，见 [32](32-规模化-多仓协作-store-presets-与并行-checkout.md)）；
- 或 `git stash` 后从 `main` 切 `bugfix/fix-approval-status-guard` → `propose` / `apply` / PR 合并 → `main` 上立刻 `archive` → 切回原分支 `git rebase main && git stash pop`。

---

## 三、Git 分支模型、故障速查与 PR 模板

```mermaid
gitGraph
    commit id: "initial"
    branch feat/request-attachments
    checkout feat/request-attachments
    commit id: "propose & implement"
    checkout main
    merge feat/request-attachments tag: "PR merged"
    commit id: "archive request-attachments"

    branch feat/quality-checklist
    checkout feat/quality-checklist
    commit id: "propose & implement"
    checkout main
    merge feat/quality-checklist tag: "PR merged"
    commit id: "archive quality-checklist"
```

### 常见故障速查

- **两人各自 archive 后推送 `main` 产生 Git 冲突**：后推者 `git pull`，手工合并 `openspec/specs/<path>/spec.md` 冲突标记保留双方已验证条款，随后跑通 `openspec validate --specs --strict` 再提交推送（预防：归档前必先 `git pull`）。
- **忘了 archive `change-a` 就开工了 `change-b`**：先在 `main` 补做 `archive change-a` 并推送，再拉 `main` 到 `change-b` 分支用 `/openspec-update-change` 对齐新主 spec。

### 团队 PR 模板与多仓提示

在仓库放 `.github/pull_request_template.md`，让代码、delta spec 与受影响 path 在同一屏接受审查：

```markdown
## OpenSpec Change
- Change ID: `<change-name>` (`openspec/changes/<change-name>/`)

## Dependencies & Coordination
- [ ] No upstream change dependency (or depends on archived `<upstream-change>`)
- Capabilities touched: e.g. `approvals/decision` (MODIFIED), `notifications/decision-events` (verify only)

## Archive Checklist
- [ ] `openspec validate <change-name> --type change --strict` passed
- [ ] Ready to archive on `main` immediately after merge
```

> **多仓库协同提示**：本篇聚焦单仓多人协作；若系统跨多个代码库需共享规划仓、跨仓只读引用 specs、分发共享配置集或双 worktree 并发写规划（含指针仓配置红线），详见 [32 · 多仓协作](32-规模化-多仓协作-store-presets-与并行-checkout.md)。

---

## 压缩结论

1. **一个 change = 一个 Git 分支**，PR 合并后立刻在 `main` 上执行 `/openspec-archive-change` 刷新全队基线。
2. **多工具团队默认用 `global` 作用域**，仓库只提交 `openspec/`；仅需云端代理或锁版本时用 `--scope project` 并提交 `skillsScope: project`。
3. **并行的真实边界是 capability path**：异路径自由并行，同路径由先定稿方提前 `/openspec-sync-specs`，后方拉 `main` 用 `/openspec-update-change` 重基线。
4. **绝不对过期分支跑 `/openspec-sync-specs`**：它的方向永远是把 change 推向主 spec，不是拉主 spec 回 change。
5. **跨 change 依赖写进 `proposal.md` 与 PR 模板**，评审时同步核对代码与 `openspec validate <change> --type change --strict`（或 `--all --strict`）结果。
