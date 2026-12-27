# 01 · 选型与架构判断（Q1–Q5）

[← 返回总览](answer.md) ｜ 下一篇：[02 · Store 全流程 →](02-store-git-and-team-workflow.md)

> 本篇回答最关键的起手问题：**到底要不要上多仓？五套词怎么组合？** 选错架构比不会敲命令贵十倍。

---

## Q1：什么时候根本不该上 `store`？Monorepo 要用 `store` 吗？

**直接答案：Monorepo 绝大多数情况不应该用 `store`；单仓库 specs 太大、模块太多，也不是上 `store` 的理由。**

先做反向排除：

| 你遇到的症状 | 为什么别上 `store` | 应该用什么 |
|---|---|---|
| **Monorepo**（前后端/多服务都在同一个 Git 仓） | 单仓四条前提里的 P1（一份代码一份规划）和 P2（规划跟分支走）**本来就成立**！硬拆出 store 反而丢掉“代码和 spec 同一个 PR 一起审”的最大红利 | 保持 `repo-local`，在 `openspec/specs/` 下按域/服务做二级嵌套目录（如 `specs/api/...`、`specs/web/...`） |
| **单仓 `specs/` 太多，Agent 不知道读哪份** | `store` 只回答“去哪个仓库的 `openspec/`”，**不做相关性检索、不替 Agent 挑 capability** | 看 [`14_main_specs_context_scaling`](../14_main_specs_context_scaling/answer.md) 与 [`15_nested_capability_migration`](../15_nested_capability_migration/answer.md)（嵌套 taxonomy + 薄 catalog） |
| **一个 change 跨越本地多个业务模块** | 这只是单仓 change 的影响面问题，不是跨仓库规划归属 | 在 `proposal.md` / `design.md` 里列 impact matrix |
| **12 个独立小项目只是想复用同一套 rules / schema / lifecycle** | 这些项目彼此没有共同的 feature 规划，上 `store` 只会制造无谓的 Git 同步负担 | **`repo-local` + `presets`**（完全不需要 store！） |

**真正值得上 `store` 的两个硬信号**：
1. 你的代码物理上拆在**多个 Git 仓库**里（如 `web-app` + `api-server`，或 `ios` + `android` + `web`），且一个产品需求经常要同时改它们，**必须有一份唯一的规划源**；
2. 你的各仓库独立规划，但下游仓库的 Agent 在做设计时需要**按需查阅上游仓库的正式行为合同（specs）**（此时只需把上游仓 `store register`，下游用 `references:`，无需把规划搬出去）。

---

## Q2：`repo-local`、`store-only`、`store-optional` 三种形态怎么选？能中途切换吗？

三种形态本质上是 `src/core/root-selection.ts:555-585` 对目录形态（是否含 `specs/` 或 `changes/`）的三种分支：

| 形态 | 适用团队 | 优点 | 代价 |
|---|---|---|---|
| **`repo-local`**（默认） | 单仓、Monorepo、独立微服务 | 规划跟代码同分支同 PR，零额外本机状态 | 无法原生共享跨仓单份 proposal |
| **`store-only`**（指针仓） | 前后端分仓但同一团队迭代、多端共享一套产品行为规格 | 全端只有一份 specs/changes 真相源；日常命令不用敲 `--store` | 失去“规划跟代码分支自动同步”；全员本机要维护 store checkout；指针仓不能写项目级 rules |
| **`store-optional`** | 老项目早就在单仓跑 OpenSpec，只偶尔参与跨仓项目，或主要用 `references:` 读上游 | 保留本仓单仓顺滑体验；需要写共享规划时再显式加 `--store <id>` | 容易忘传 `--store`，导致偶发跨仓 change 写进本地仓 |

**可以无损中途切换**：
- `repo-local` → `store-only`：把本地 `specs/`、`changes/` 搬进 store，删掉本地空目录，在 `openspec/config.yaml` 写 `store: <id>`（具体步骤见 [`02` 的 Q7](./02-store-git-and-team-workflow.md#q7已有单仓项目攒了很多-specs-和-changes怎么无损迁移成-store-only)）。
- `store-optional` → `store-only`：同上，因为只要本地 `specs/`/`changes/` 还在，OpenSpec 就会坚持优先用本地（仅警告忽略 `store:`）。
- `store-only` → `repo-local`：把属于本仓的 specs/changes 拷回本地，删掉 `config.yaml` 里的 `store:` 行即可。

---

## Q3：`store`、`presets`、`dedicated checkout`、`references`、`workset` 怎么组合？哪些互斥、哪些叠加？

记住一张**正交组合矩阵**，就不会再把五个词搅成一锅粥：

| 组合 | 能否一起用？ | 正确写法与约束 |
|---|---|---|
| `repo-local` + `presets` | ✅ **极推荐** | 在项目自己的 `openspec/config.yaml` 写 `presets:` |
| `store-only` + `presets` | ✅ 可以 | **`presets:` 必须写在 store 仓的 `openspec/config.yaml`**；写在代码指针仓会直接报 `preset_link_invalid`（`src/core/presets/project.ts:90-108`） |
| `store-only` + `dedicated checkout` | ✅ **多 Agent 并行推荐** | 代码指针仓写 `store: { id: <id>, checkout: dedicated }` |
| `repo-local` + `dedicated checkout` | ❌ **无意义/报错** | 单仓本身就是独立目录，`git worktree` 天然隔离 `openspec/`；在非指针仓运行 `store bind` 会报 `store_bind_not_a_pointer_project`（`src/core/store/bind.ts:60-67`） |
| `store-optional` + `references` | ✅ **推荐** | 在本地 `openspec/config.yaml` 写 `references: [<upstream-store-id>]` |
| `store-only` + `references` | ✅ 可以（但要写对地方） | **`references:` 必须写在 store 仓的 `openspec/config.yaml`**；写在代码指针仓会被忽略并由 `openspec doctor` 报 `pointer_declarations_inert`（`src/commands/doctor.ts:89-102`） |
| `dedicated checkout` + `references` | ✅ 可以 | 注意边界：**`references:` 永远从注册表读共享 checkout**，即使本项目自身是 `dedicated`（`docs-lab/multi-repo/stores.md:386`） |
| 以上任意组合 + `workset` | ✅ 完全独立 | `workset` 是纯本地编辑器/终端开窗列表，不参与 root 解析 |

---

## Q4：一个团队应该建一个大 store，还是按业务域拆多个 store？

**上游建议与工程推导：保持 store 数量尽可能少（Keep the count low）。**

- **按“共享同一批 specs / 频繁跨仓一起改的边界”划 store**，通常是一个产品线 / 一个协作团队 1 个 store（例如 `shop-plans` 覆盖 `storefront` + `api` + `mobile`）。
- **什么时候才需要拆第二个 store？**
  - 两个团队的权限边界不同（例如外包仓不能看核心支付仓的 specs）；
  - 两个业务域几乎从不一起做同一张 feature，只是偶尔单向查契约（此时拆成两个 store，并用 `references:` 建立单向只读引用更干净）。
- **切忌“每个代码仓配一个独立外部 store”**：那既丢了单仓的分支同步，又没换来跨仓统一规划，是两头不靠岸的反模式。

---

## Q5：`store-only` 模式下，为什么业务代码仓里还要跑 `openspec init`？装的是什么？

很多第一次用 `store-only` 的人会疑惑：“我的规划都在 `team-plans` 了，为什么还要在 `web-app` 里跑 `openspec init`？”

因为 `openspec init` 干的本来就是两件事：① 初始化规划目录（`openspec/specs`、`changes`、`config.yaml`）；② **安装 AI 工具技能集成（Skills）**（如 Claude Code、Codex、Cursor 需要的 `/openspec` router 与 6 个核心 workflow skills）。

在 **指针仓（`store-only`）的仓库根目录**运行 `openspec init` 时，源码会自动进入 **`integrationsOnly` 模式**（`src/core/init.ts:217-245`）：

```bash
# 必须在代码仓根目录执行（子目录会直接报错拒绝）
cd /path/to/web-app
openspec init --scope project --tools claude
```

它的四条精确行为：
1. **不动规划**：`openspec/config.yaml`（含 `store:` 行）逐字节原样保留，**绝不创建** `openspec/specs/` 和 `openspec/changes/`；
2. **只装 AI 技能**：不传 `--scope project` 时，新版默认装到本机全局目录（`~/.agents/skills/` 等，全机器生效，其实不必每个仓都跑）；传 `--scope project` 时则把项目级技能写进代码仓；
3. **拒绝 `--language`**：语言属于 store 规划配置，不能跨指针改写远端 store；
4. **`shared` vs `dedicated` 校验差异**（`src/core/init.ts:230-232`）：
   - `shared` 指针仓跑 `init` 会**先校验**声明的 store 是否已在本机注册且健康（不健康则失败）；
   - `dedicated` 指针仓跑 `init` 会**跳过根解析**，允许你在尚未 `store bind` 的新 worktree 里先装好工具集成。
