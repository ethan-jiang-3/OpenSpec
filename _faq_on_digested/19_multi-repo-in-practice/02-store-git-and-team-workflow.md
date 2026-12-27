# 02 · Store 端到端落地与 Git 协同（Q6–Q11）

[← 返回总览](answer.md) ｜ 上一篇：[01 · 选型与架构](01-selection-and-architecture.md) ｜ 下一篇：[03 · Presets 治理 →](03-presets-rollout-and-governance.md)

> 本篇把 `store` 从“建仓 → 全员接入 → 老仓迁移 → 跨仓 PR/Archive 节奏 → Agent 编辑边界”的完整操作链路说透。

---

## Q6：从零搭建一个团队 `store` 到全员接入，精确步骤和容易漏掉的点是什么？

整个过程分 **建仓人（一次）** 和 **每位队友（每台机器一次）**，最容易踩的坑是**以为 `store setup` 会自动建 Git 远端或自动 clone**。

### Step 1：建仓人创建并推送 store（一次）
```bash
# 1. 本地创建并注册（默认建议放在 ~/openspec/<name>）
#    注意：--remote 只写入 .openspec-store/store.yaml 给队友看，绝不执行 git remote add！
openspec store setup team-plans \
  --path ~/openspec/team-plans \
  --remote git@github.com:acme/team-plans.git

# 2. 先在 GitHub/GitLab 建好空仓库 acme/team-plans，再手动绑 remote 并推送
cd ~/openspec/team-plans
git remote add origin git@github.com:acme/team-plans.git
git push -u origin main
```

> **边界提示**：如果你要把 store 放在一个**已有的 Git 仓库**里（比如 `dotfiles`），默认 `store setup` 会拒绝嵌套 Git 仓库，必须显式传 `--no-init-git`（`src/core/store/operations.ts`）。另外，如果目标目录已有 `.openspec-store/store.yaml`，再传 `--remote` 会报 `store_remote_requires_hand_edit`，需要手改 `store.yaml` 并提交。

### Step 2：在每个业务代码仓提交指针（一次）
```yaml
# web-app/openspec/config.yaml（注意：该仓 openspec/ 下不要建 specs/ 和 changes/）
store: team-plans
```
把 `openspec/config.yaml` 提交并推送到 `web-app`、`api-server` 等业务代码仓。

### Step 3：每位队友在新机器接入（每台机器一次，仅 `shared` 模式需要）
```bash
# 1. 自己 clone（OpenSpec 绝不替你 clone store）
git clone git@github.com:acme/team-plans.git ~/openspec/team-plans

# 2. 注册到本机 registry（自动读取 .openspec-store/store.yaml 里的 id）
openspec store register ~/openspec/team-plans

# 3. 切进任意业务代码仓验证（不带 --store 也应自动路由到 team-plans）
cd ~/work/web-app
openspec doctor
openspec status
# 期望首行打印：Using OpenSpec root: team-plans (/Users/you/openspec/team-plans)
```

> **如果启用了 `checkout: dedicated`**：队友甚至不需要在机器上注册全局 store（详见 [`04`](./04-parallel-agents-and-worktrees.md)），但保留一份本机注册副本能让 `store_checkout_unbound` 的 `fix` 提示带上现成的本地参考路径与 remote。

---

## Q7：已有单仓项目（攒了很多 `specs/` 和 `changes/`），怎么无损迁移成 `store-only`？

因为 OpenSpec 判定规划根的优先级是 **本地 `specs/`/`changes/` 永远压过 `store:`**（`src/core/root-selection.ts:562-569`），迁移必须确保**搬完即删本地空目录**：

1. **先把未完成的活跃 change 清账或同步盘点**：最好在活跃 change 较少、工作树干净时迁移；若已有活跃 change 正在开发，一起搬过去后其 `.openspec.yaml` 和路径语义保持兼容（注意避免与 store 中已有同名的 capability/change 冲突）。
2. **拷贝规划本体进 store**：
   - 将 `<repo>/openspec/specs/*` 合入 `<store>/openspec/specs/`（如有多个代码仓合并进一个 store，建议提前按业务域或仓库前缀规划好二级目录，避免同名 capability 撞车）；
   - 将 `<repo>/openspec/changes/*` 移入 `<store>/openspec/changes/`；
   - 将 `<repo>/openspec/config.yaml` 里的 `context` / `rules` / `operations` / `lifecycle` / `presets` / `references` 整合进 `<store>/openspec/config.yaml`。
3. **清空业务代码仓里的本地规划目录**：删除 `<repo>/openspec/specs/` 和 `<repo>/openspec/changes/`（**哪怕是空目录也要删干净**，否则 `classifyOpenSpecDir` 仍会把它判为 planning shape！）。
4. **改写代码仓 `openspec/config.yaml` 为纯指针**：
   ```yaml
   store: team-plans
   ```
5. **三步验收**：
   ```bash
   cd /path/to/repo
   openspec list --json          # 核对 root.source === "declared" 且 root.path === <store>
   openspec doctor               # 核对无 bothShapesPointer / pointer_declarations_inert 告警
   openspec validate --all       # 核对搬入 store 后的 specs 与 changes 结构完整
   ```

---

## Q8：一个跨仓 Feature（如改前端 + 后端），多仓库的 Git 分支、PR 与 Archive 怎么对齐？

> **诚实标注**：OpenSpec CLI 不做跨仓库 Git 事务，也不强锁分支名。下面是一套基于源码契约推导出的**高可落地工程节奏**（未经过我们自身长期多仓生产压测，团队可按发布策略裁剪）。

![跨仓 Feature（store-only）从 Propose 到 Archive 的完整 Git 协作时间线](figures/02-multi-repo-pr-lifecycle.svg)

按四个阶段走，最不容易乱：

1. **阶段 ① 统一规划（Propose）**：
   - 在 `team-plans` 切规划分支（如 `plan/add-discounts`），创建**一个**跨仓 change：`openspec new change add-discounts`；
   - 在 `proposal.md` 明确列出受影响代码仓；在 `specs/` 写统一行为合同（描述行为而非单仓实现细节）；在 `tasks.md` 按仓库分组（如 `## api-server`、`## web-app`）；
   - **关键建议**：先提 store 仓的 Planning PR，让前后端评审把接口与行为口径对齐并合入 `team-plans/main`（或至少推到共享分支），再启动分仓编码。
2. **阶段 ② 分仓实施（Apply）**：
   - `api-server` 切 `feat/add-discounts`，`web-app` 切 `feat/add-discounts`；
   - 两个仓的 Agent 都读取同一份 `team-plans/openspec/changes/add-discounts/`；如果本地同时跑两个 Agent 并行编码，务必开启 `checkout: dedicated`（见 [`04`](./04-parallel-agents-and-worktrees.md)），防止两边勾选 `tasks.md` 或切分支互踩；
   - 实施中若发现契约要改，先改 store 里的 delta spec/design 并 push，再继续写代码。
3. **阶段 ③ 代码 PR 合并**：
   - 每个代码仓的 PR 标题/正文统一引用 `Change: add-discounts`；
   - 按依赖顺序合入（通常是向后兼容的后端 API 先合，再合前端；或双方走 Feature Flag 并行合）。
4. **阶段 ④ 统一归档（Archive）**：
   - **黄金纪律：等所有受影响代码仓都合并/验收后，再在 store 仓跑 `openspec archive add-discounts` 并提 Archive PR**；
   - 切忌后端刚合完、前端还没写完就提前 `archive`——否则主 `specs/` 会提前宣称该功能已存在，误导下一个接手前端的 Agent。

---

## Q9：在指针仓里写 `context` / `rules` / `presets` / `lifecycle` / `references` 各自会怎样？

这是最容易踩的“改了半天不生效”陷阱。**根本原因**：指针仓只决定 root 在哪；运行时 `readProjectConfig(root.path)` 读取的是 **store 自己的 `openspec/config.yaml`**（`src/commands/workflow/instructions.ts:101`、`src/core/artifact-graph/instruction-loader.ts:392`），**不做“指针仓 + store”配置合并**！

| 写在指针仓 `openspec/config.yaml` | 真实结果 | 源码证据 | 应该放哪 |
|---|---|---|---|
| `store:` | ✅ 正常生效 | `src/core/root-selection.ts:555-585` | 留在指针仓 |
| `presets:` | 🛑 **直接报错** `preset_link_invalid` | `src/core/presets/project.ts:90-108` | 搬进 store 的 `config.yaml` |
| `lifecycle:` | 🛑 **直接报错** `lifecycleError` | `src/core/lifecycle.ts:196` | 搬进 store 的 `config.yaml` |
| `references:` | ⚠️ 运行时不生效，`openspec doctor` 报 `pointer_declarations_inert` | `src/commands/doctor.ts:89-102`、`src/core/relationship-health.ts:99` | 搬进 store 的 `config.yaml` |
| `context` / `rules` / `operations` / `schema` | ⚪ **静默忽略**（既不报错也不合并） | `instructions.ts:101`、`instruction-loader.ts:392` | 搬进 store 的 `config.yaml` |

> **如果不同业务代码仓确实需要各自不同的仓库级背景说明（`context`）怎么办？**
> - 把代码仓自己的工程说明（目录结构、构建/测试命令、本地编码约定）写在代码仓的 **`AGENTS.md` / `CLAUDE.md`** 里（Agent 在该代码仓干活时天然会读）；
> - 把**跨仓共享的产品背景、规划规则、工作流约束**写在 `store/openspec/config.yaml` 里（或由 store link 的 `preset` 提供）。
> - **v2.4.1 `#2414` 补充**：用 `/openspec` 路由器显式修改配置时，`references/project-config.md` 会要求先确认目标是当前仓还是 `<store_id>` 对应的 store 仓，避免再把规则误写进指针仓。

---

## Q10：`store-only` 下跑 `apply` 时，Agent 怎么区分“改代码仓”还是“改 store 仓”？`MODIFIED` delta 为何常读错文件？

两个源码级机制需要清楚：

1. **编辑边界保护（`allowedEditRoots`）**：
   当你站在声明了 `store: team-plans` 的代码仓里运行 `openspec status --change <name> --json`，CLI 产出的 `actionContext.allowedEditRoots` 会同时列出 **`[当前代码仓根, store 根]`**，明确指引 Agent：业务实现写进当前代码仓，规划与 checkbox 写进 store 根；若要改其他未在范围内的代码仓，必须先询问用户。如果 CLI 无法确定对应的代码仓，则只列 `[store 根]` 并要求先跟用户确认。
2. **`MODIFIED` delta 必须按 `planningHome.root` 寻址主 spec**：
   在单仓里，Agent 习惯读 `./openspec/specs/<cap>/spec.md`；但在 store 模式下，当前目录根本没有 `specs/`。必须以 `openspec instructions specs --change <name> --json` 返回的 **`planningHome.root`** 拼路径：
   ```text
   ❌ <当前代码仓>/openspec/specs/discounts/spec.md
   ✅ <instructions JSON 里的 planningHome.root>/openspec/specs/discounts/spec.md
   ```
   写 `MODIFIED` 块前，务必先从该绝对路径复制完整原 Requirement（含所有 Scenario）再修改，防止归档时丢 Scenario。

---

## Q11：多人同时改 store 仓，checkout 落后远端或冲突怎么发现与处理？

因为 OpenSpec **绝不自动 `git pull` / `git push` store**，你的本机 store 可能会悄悄过期：

- **日常体检**：在项目里跑 `openspec doctor`（注意：仅当当前 root 是 store-backed root 时，才会自动检查当前 store 的 `store_checkout_drift` 落后 upstream tracking branch 以及 `store_remote_divergence` remote 与 `store.yaml` 漂移），或者直接跑 `openspec store doctor` 检查全机已注册 store 的 Git 状态（是否有未提交改动、是否配置 `origin`）。
- **降低多人冲突的三个习惯**：
  1. 不同 feature 天然落在 `openspec/changes/<change-id>/` 下互不干扰，尽量不要两个人同时编辑同一个 `change` 文件夹；
  2. 每次开始 `propose` 或 `archive` 之前，先在 store checkout 里 `git pull --rebase`（尤其是 `archive` 前，因为 `archive` 会写共享的 `openspec/specs/`）；
  3. 本机并行跑多 Agent 时不要共用一份 store checkout——直接用 [`04`](./04-parallel-agents-and-worktrees.md) 的 `checkout: dedicated`。
