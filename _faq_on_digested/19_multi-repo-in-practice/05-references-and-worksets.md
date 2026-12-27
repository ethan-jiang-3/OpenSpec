# 05 · 只读跨仓上下文（`references:`）与多仓视图（`workset`）（Q21–Q23）

[← 返回总览](answer.md) ｜ 上一篇：[04 · 多 Agent 并行](04-parallel-agents-and-worktrees.md) ｜ 下一篇：[06 · 红线与暗坑 →](06-pitfalls-and-honest-limits.md)

> 很多团队其实**不需要**把规划集中到一个 store 仓，而是各仓自治规划，只希望 Agent 在改 A 仓时能读懂 B 仓已经定稿的行为合同。这就是 `references:` 的主场。

![references: 跨仓只读上下文的两段式数据流与 50KB 预算](figures/04-references-50kb-flow.svg)

---

## Q21：`references:` 到底怎么帮 Agent 读别的仓库的 specs？`context` 和 `instructions` 各做了什么？

在**规划根**的 `openspec/config.yaml` 里声明（注意：不能写在指针仓里！）：

```yaml
# web-app/openspec/config.yaml（本仓有自己的 specs/ 和 changes/）
references:
  - api-server
  - { id: design-system, remote: "git@github.com:acme/design-system.git" }
```

> **强烈推荐带 `remote` 的对象写法**：当新同事机器上还没 clone `design-system` 时，`openspec context` 和 `openspec doctor` 会直接吐出一条可复制粘贴的一键修复命令：`git clone -- <remote> '<路径>' && openspec store register '<路径>' --id design-system`。

写完之后，`references:` 在**两个层面**协同生效（全只读，不改 root，不自动 clone）：

### 层面 1：`openspec context`（工作集清单）
- 输出当前 root + 所有 referenced stores 的 ID、本机路径、诊断告警以及通用的拉取指令 `openspec show <spec-id> --type spec --store <id>`；
- 它**不枚举每一份 spec**，也不把 spec 正文倒进终端；
- 可选 `--code-workspace ./related.code-workspace` 一键生成 VS Code / Cursor 多根工作区文件（文件已存在时需加 `--force`）。

### 层面 2：`openspec instructions`（给 Agent 的实时 50KB 摘要索引）
- 当 Agent 生成 artifact（如 `proposal` / `specs` / `design` / `tasks`）或执行 `apply` 时，`openspec instructions` 会实时扫描每个可用 referenced store 的**正式 `openspec/specs/`**（**不包含**对方尚未归档的活跃 `changes/`！），在指令里注入一段结构化索引（`src/core/references.ts:46, 207, 513`）：
  ```xml
  <referenced_stores>
  <!-- Read-only upstream context. Fetch what you need; cite what you use. -->
  Store api-server (/Users/you/workspace/api-server):
    - payments: Rules for charging and refunding customers.
    Fetch: openspec show <spec-id> --type spec --store api-server
  </referenced_stores>
  ```
- **50KB 预算控制**：渲染出的索引受 `MAX_RENDERED_INDEX_SIZE = MAX_CONTEXT_SIZE`（50KB）约束；超出时会按 store 截断并附明确提示（如 `index truncated at the 50KB budget (X of Y specs listed)`）；
- **两段式按需读取**：Agent 只在需要时根据摘要里的 `<spec-id>` 调用 `openspec show <spec-id> --type spec --store <id>` 拉取完整正文——既避免把别的仓库几百份 spec 全塞爆上下文窗口，又能精准引用上游正式契约。

---

## Q22：`references:` 指向的 store 没 clone、落后远端，或者本项目用了 `dedicated`，运行时会怎样？

逐条对照源码与上游文档的真实行为：

1. **目标 store 还没在本机注册 / 目录不存在**：
   - **不阻断命令！** 不会让你的 `openspec list` 或 `instructions` 崩溃，而是输出 `reference_unresolved` 警告并附修复命令（`appendix` 第四节）；
   - 这与 `store:`（规划根）的 fail-closed 截然不同——规划根没了没法干活，上游只读参考缺一个仍应允许本地继续开发。
2. **目标 store 的本地 checkout 落后远端（数据陈旧）**：
   - OpenSpec **直接读磁盘上现有的内容**，绝不自动 `git pull`；
   - ⚠️ 注意一个容易忽略的细节：`openspec doctor` **只对当前 store-backed root** 检查 `store_checkout_drift`（落后 upstream）与 `store_remote_divergence`，**不会**对 `references:` 列表里的每个上游 store 逐个跑漂移检查！想确认上游 store 最新，需要人自己 `git pull` 或跑 `openspec store doctor`。
3. **本项目用了 `checkout: dedicated`，同时又声明了 `references:`**：
   - `references:` **始终从本机注册表读取目标 store 的共享 checkout**，不会走 dedicated 绑定（`docs-lab/multi-repo/stores.md:386`）。
4. **如何把一个普通单仓（如 `api-server`）变成可被别的仓引用的上游 store？**
   - 直接对已有代码仓运行 `openspec store register /path/to/api-server --id api-server`（如果它里面没有 `.openspec-store/store.yaml`，按提示或用 `store setup --no-init-git` 补齐身份即可）——**原仓库仍可继续用自己的 `repo-local` 流程，丝毫不受影响**。

---

## Q23：`workset` 到底有没有用？怎么配合 IDE 或 Claude Code / Codex 一起开多仓？

一句话定性：**`workset` 和规划根（root）、`specs/`、`references:` 没有任何逻辑依赖关系**，它只是一个**纯本地、不进 Git 的“多目录快捷启动器”**，保存在 `<globalDataDir>/worksets/worksets.yaml`。

什么时候有用？当你频繁需要同时打开“业务代码仓 A + 业务代码仓 B + `team-plans` store 仓”，不想每次手拖文件夹：

```bash
# 创建一个多目录视图（第一个 --member 是主目录）
openspec workset create shop-dev \
  --member web-app=~/work/web-app \
  --member api-server=~/work/api-server \
  --member plans=~/openspec/team-plans \
  --tool cursor

# 一键打开（为 code/cursor 生成 .code-workspace 并拉起编辑器）
openspec workset open shop-dev
```

两条必须知道的源码护栏：
1. **CLI Agent opener（`claude` / `codex`）默认禁用**：虽然内置了通过 `--add-dir` 挂载多目录的 `attach-dirs` opener，但因为终端 Agent 在单一主目录启动时容易写错目录落点，默认直接报 `workset_cli_opener_disabled` 拒绝；只有显式设置环境变量 `OPENSPEC_ENABLE_CLI_AGENT_OPENERS=1` 才放行。
2. **`workset open` 拒绝 `--json`**：因为它要把终端交给外部工具，传 `--json` 直接报 `workset_open_json_unsupported`。

> 如果你只想要编辑器打开 `references:` 里的所有仓，其实直接用 `openspec context --code-workspace ./dev.code-workspace` 更省事，还不用单独维护一份 `workset`。
