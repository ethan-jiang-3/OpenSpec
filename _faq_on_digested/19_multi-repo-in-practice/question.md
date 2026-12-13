# Question · OpenSpec 多仓库到底怎么做？方方面面怎么落地才不踩坑？

## 提问背景

很早之前 OpenSpec 就有多仓库相关机制（`store`、`references`、`workset`），但一直觉得概念绕、没看懂；最近更新又引入了 **`presets`** 和 **`dedicated store checkouts`**（配套 `recovery: agent | user` 与 router 根检查收口），明显说明多仓库与跨项目协作已经变成 OpenSpec 非常核心的一块。

假设读者已经很熟练使用 AI Coding / AI Agent（Claude Code、Codex、Cursor、`git worktree` 并行），平时都在单仓用 OpenSpec，现在真的要面对多仓库场景，**方方面面到底该怎么做**？

---

## 本 FAQ 要彻底回答的 27 个核心问题

### 一、选型与架构判断（[`01-selection-and-architecture.md`](./01-selection-and-architecture.md)）
- **Q1**：我到底什么时候**根本不该上 `store`**？Monorepo 要用 store 吗？
- **Q2**：`repo-local`、`store-only`、`store-optional` 三种形态怎么选？可以中途切换吗？
- **Q3**：`store`、`presets`、`dedicated checkout`、`references`、`workset` 五个词到底怎么组合，哪些互斥、哪些叠加？
- **Q4**：一个团队应该建一个大 store，还是按业务域拆多个 store？
- **Q5**：`store-only` 下，为什么代码仓里还要跑 `openspec init`？装的是什么、装在哪里？

### 二、Store 端到端落地与 Git 协同（[`02-store-git-and-team-workflow.md`](./02-store-git-and-team-workflow.md)）
- **Q6**：从零搭建一个团队 `store` 到全员接入，精确命令和容易漏掉的步骤是什么？
- **Q7**：已有单仓项目（里面已经攒了很多 `specs/` 和 `changes/`），怎么无损迁移成 `store-only`？
- **Q8**：一个跨仓 feature（比如改前端 + 后端）从 `propose` → `apply` → 代码 PR → `archive`，多仓库的 Git 分支与 PR 怎么对齐？
- **Q9**：在指针仓里写 `context` / `rules` / `presets` / `lifecycle` / `references` 各自会怎样？为什么改了半天不生效？
- **Q10**：`store-only` 下跑 `apply` 时，Agent 怎么知道该改代码仓还是改 store 仓（`allowedEditRoots`）？修改 `MODIFIED` delta 时为什么容易读错路径（`planningHome.root`）？
- **Q11**：多人同时改 store 仓，specs / changes 冲突或 checkout 落后远端怎么发现与处理？

### 三、Presets 跨项目配置复用与治理（[`03-presets-rollout-and-governance.md`](./03-presets-rollout-and-governance.md)）
- **Q12**：什么时候用 `openspec preset extract` 从现有项目抽 preset，什么时候手写 preset collection？为什么 `extract` 故意把 `context` 留在项目里？
- **Q13**：preset 和项目自身的 `config.yaml` 怎么分工才不打架？同名 `lifecycle` action 冲突怎么避开？
- **Q14**：私有 preset 仓库、CI 流水线、以及**不能联网的沙盒 Agent**怎么拿到 preset？本地草稿怎么过渡到正式 Git 链接？
- **Q15**：为什么上线 preset 前必须先全员+CI 升级 CLI？怎么安全灰度上线与批量更新（`preset update`）？
- **Q16**：以后不想用 preset 了，或者想在同一个项目里按任务类型切换不同规矩，怎么做？

### 四、多 Agent + Git Worktree 并行实战（[`04-parallel-agents-and-worktrees.md`](./04-parallel-agents-and-worktrees.md)）
- **Q17**：我在不同 `git worktree` 里并行跑两个 Claude Code / Codex，不配 `dedicated` 到底会撞什么车？
- **Q18**：开启 `checkout: dedicated` 的完整全生命周期：从配置、首次 Agent 自动触发 `recovery: agent` 自愈绑定，到日常复用怎么做？
- **Q19**：dedicated checkout 目录放在 `openspec/.local/<id>` 还是项目外部（如 `~/openspec/`）更好？删除 `git worktree` 前怎么防止把未 push 的规划一起删掉？
- **Q20**：遇到 `store_checkout_unbound`、`store_checkout_binding_invalid`、`store_checkout_project_mismatch` 三种报错分别怎么救？

### 五、只读跨仓上下文（`references:`）与多仓视图（`workset`）（[`05-references-and-worksets.md`](./05-references-and-worksets.md)）
- **Q21**：`references:` 到底怎么帮 Agent 读别的仓库的 specs？`openspec context` 和 `openspec instructions`（50KB 摘要预算）分别做了什么？
- **Q22**：`references:` 指向的 store 还没 clone、落后远端，或者本身也在用 `dedicated`，运行时会怎样？
- **Q23**：`workset` 到底有没有用？怎么配合 VS Code / Cursor 或 Claude Code / Codex 打开多个仓库？

### 六、真实红线、暗坑、排错与诚实边界（[`06-pitfalls-and-honest-limits.md`](./06-pitfalls-and-honest-limits.md)）
- **Q24**：多仓里最容易咬人的 6 个真实暗坑是什么（`store remove` 误删已绑定目录、老 CLI 静默忽略、指针仓静默忽略等）？
- **Q25**：卡住或结果不对时，通用的 5 分钟排错口诀是什么？
- **Q26**：说实话，OpenSpec 多仓**明确不帮你做什么**？哪些还得靠团队工程纪律补？
- **Q27**：本 FAQ 里哪些结论是源码铁证，哪些是未经长期多仓实战压测的推导建议？
