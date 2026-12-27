# Answer · OpenSpec 多仓库实战全指南（总览与导航）

> **先说总结论**：OpenSpec 没有“一套一键托管多仓的魔法中台”，它提供的是**三个彼此解耦的乐高块**——**`store`**（搬规划）、**`presets`**（搬配置）、**`dedicated checkout`**（拆并行副本），外加只读上下文 **`references:`** 和本地开窗工具 **`workset`**。
>
> **能不能用顺，取决于两件事**：① 先用决策树选对组合（**大多数团队根本不需要上 `store-only`**）；② 记住贯穿全系统的底线规律——**可写的归人（Git 自己 clone/branch/push），只读的归工具（preset 自动下载，references 只读摘要）**。

---

## 一、先选对方案：一张决策树决定你的落地方案

![OpenSpec 多仓库选型总决策树](figures/01-multi-repo-decision-tree.svg)

| 你的真实场景 | 推荐组合 | 最小改动面 | 避坑提醒 |
|---|---|---|---|
| 单仓太大 / Monorepo / 单仓多模块 | **`repo-local`（别上 store）** | 零多仓配置 | 用嵌套 capability 目录 + catalog，见 [`14`](../14_main_specs_context_scaling/answer.md) / [`15`](../15_nested_capability_migration/answer.md) |
| 多个独立项目想共享 schema / rules / lifecycle | **`repo-local` + `presets`** | 1 个 preset collection 仓 + 各仓 `config.yaml` 加 `presets:` | **先全员 + CI 升级 CLI 再 link**，否则老 CLI 静默忽略 |
| 各仓库自治规划，但要按需读上游仓库 specs | **`store-optional` + `references:`** | 上游仓 `store register` + 本仓写 `references:` | `references:` 只读正式 `specs/`，不读活跃 `changes/` |
| 单个 feature 常跨多仓，必须一份规划管全端 | **`store-only`（独立 store + 指针仓）** | 1 个 store 仓 + 各代码仓仅留 `store: <id>` | 指针仓**不能**写 `presets`/`lifecycle`，`context`/`rules` 会被静默忽略 |
| `store-only` + 多 Agent 在多 `git worktree` 并行 | **`store-only` + `checkout: dedicated`** | 代码仓改 `store: { id, checkout: dedicated }` | 删 worktree 前务必确认内部 checkout 已 commit & push |
| `store-only` + 多团队还要共享规矩 | **在 store 仓里 link `presets:`** | 写在 `<store>/openspec/config.yaml` | 绝不能写在代码指针仓里 |

---

## 二、六个专题深挖导航（覆盖 Q1–Q27）

| 专题文件 | 覆盖问题 | 一句话核心结论 |
|---|---|---|
| [`01-selection-and-architecture.md`](./01-selection-and-architecture.md) | **Q1–Q5** 选型与架构 | Monorepo 别上 store；`presets` 与 `store` 独立；`store-only` 的 `openspec init` 只装技能集成、不建本地规划 |
| [`02-store-git-and-team-workflow.md`](./02-store-git-and-team-workflow.md) | **Q6–Q11** Store 全流程与 Git 协同 | `setup` 不 clone、`--remote` 不加 git remote；代码 PR 合完再 archive；指针仓里除 `store:` 外其余规划字段均不生效或报错 |
| [`03-presets-rollout-and-governance.md`](./03-presets-rollout-and-governance.md) | **Q12–Q16** Presets 治理与灰度 | `extract` 故意保留 `context` 在项目内；沙盒无网 Agent 先在宿主机跑 `openspec list` 预热缓存或用 `path`；全员升级是硬门控 |
| [`04-parallel-agents-and-worktrees.md`](./04-parallel-agents-and-worktrees.md) | **Q17–Q20** 多 Agent + Worktree 并行 | `dedicated` 永不回退共享副本；`unbound` 允许 Agent 按 `recovery: agent` 自愈，`binding_invalid` 必须停手保数据 |
| [`05-references-and-worksets.md`](./05-references-and-worksets.md) | **Q21–Q23** 只读引用与多仓视图 | `references:` 同时喂给 `context` 和 `instructions`（`<referenced_stores>` 50KB 摘要）；`workset` 纯本地、CLI Agent opener 默认关闭 |
| [`06-pitfalls-and-honest-limits.md`](./06-pitfalls-and-honest-limits.md) | **Q24–Q27** 暗坑、排错与诚实边界 | 警惕 `store remove` 不查 dedicated 绑定；OpenSpec 不做跨仓事务与自动同步；明确区分源码铁证与未实战推导 |

---

## 三、30 秒通用排错口诀（卡住时直接照做）

```bash
# 1. 先看 OpenSpec 到底把哪儿当成了 root（必看 root.source / root.path / root.binding / status）
openspec list --json

# 2. 全面体检当前 root、指针仓失效声明、store 漂移与 references 健康度（纯只读）
openspec doctor

# 3. 检查本机注册表里所有 store 路径与 Git 状态（删目录前必看！）
openspec store list
openspec store doctor

# 4. 改了 config.yaml 却没在 Agent 指令里生效？直接看实际注入的 JSON
openspec instructions proposal --change <name> --json
openspec lifecycle actions --json
```

看到 JSON 里的关键信号立刻对号入座：
- `recovery: "agent"` → 允许 Agent 按 `fix` 自动补齐（目前仅 `store_checkout_unbound`），汇报后重试；
- `recovery: "user"` → **立刻停手问人**（防误删未提交规划）；
- 错误以 `Declared in` / `Invalid store declaration in` 开头 → 这是声明了坏 store 的项目，不是未初始化项目；
- `pointer_declarations_inert` / 配置没生效 → 你把规划配置错写进了指针仓，搬回 `<store>/openspec/config.yaml`。

---

## 四、引用与原理溯源

- 体系化原理读本（通俗图解 → 设计思想 → 源码级状态机）：[`../../_digested/multi-repo/00-map.md`](../../_digested/multi-repo/00-map.md)
- 对象、路径、CLI 与错误码速查：[`../../_digested/multi-repo/appendix-对象与命令速查.md`](../../_digested/multi-repo/appendix-对象与命令速查.md)
- 用户手册操作章：[`../../_openspec_handbook/32-规模化-多仓协作-store-presets-与并行-checkout.md`](../../_openspec_handbook/32-规模化-多仓协作-store-presets-与并行-checkout.md)
- 升级门控与跨版本升级清单：[`../16_upgrade-openspec-cli-and-projects/answer.md`](../16_upgrade-openspec-cli-and-projects/answer.md)
- 上游行为变更记录（含 `presets`、`dedicated checkout`、v2.4.1–v2.4.2 补丁）：[`../../_digested/_change_log/0017-v2.3.0-to-v2.4.0.md`](../../_digested/_change_log/0017-v2.3.0-to-v2.4.0.md)、[`0018-v2.4.0-to-v2.4.2.md`](../../_digested/_change_log/0018-v2.4.0-to-v2.4.2.md)
- 源码验证锚点：以 [`../../_digested/README.md`](../../_digested/README.md) 基线（当前 `v2.4.2` / `4f28a56a`）为准；本专题核心多仓机制落于 `v2.4.0`，v2.4.1–v2.4.2 增量（`project-config.md` 对 `store_id` 的确认提醒、`globalSkills` 编辑保护、Explore `project-recovery.md`）已补注于各节。
