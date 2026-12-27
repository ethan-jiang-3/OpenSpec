# 06 · 真实红线、暗坑、排错与诚实边界（Q24–Q27）

[← 返回总览](answer.md) ｜ 上一篇：[05 · References 与 Workset](05-references-and-worksets.md)

> 把最容易踩的雷、最快的排查路径，以及 OpenSpec 多仓**明确不帮你做的事**全部摊在明面上。

---

## Q24：多仓里最容易咬人的 6 个真实暗坑是什么？

| # | 暗坑 | 真实后果（源码已核实） | 防御做法 |
|---|---|---|---|
| **1** | **`openspec store remove <id>` 不查 dedicated 绑定** | 连本地目录一起 `rm -rf`；虽然会拦嵌套注册的子 store，但**完全不检查有没有 `dedicated` 项目正绑定在该目录**（`src/core/store/operations.ts:986-1044`） | 只想取消注册一律用 `openspec store unregister <id>`；真要 `remove` 前先跑 `openspec store list` 核对路径 |
| **2** | **老 CLI（`< v2.4.0`）静默忽略 `presets:`** | `archive` 与非严格 `validate` 只打警告就**不带 preset 把活干完**，用错规矩还不报错 | 上线 `presets:` 前，全员 + CI 必须先升到 `v2.4.0+` |
| **3** | **往指针仓 `config.yaml` 写 `context` / `rules`** | 既不报错也不合并，**被静默忽略**（运行时只读 `readProjectConfig(storeRoot)`，`instructions.ts:101`） | 指针仓只留 `store:` 一行；共享配置全写进 `<store>/openspec/config.yaml`，单仓工程说明写进该仓 `AGENTS.md`/`CLAUDE.md` |
| **4** | **删 `git worktree` 时连带删掉 `openspec/.local/<id>`** | `recovery: agent` 默认建议把 dedicated checkout 建在 `openspec/.local/<id>`；删 worktree 若没先 push，未推送规划永久消失 | 删任何 worktree 前先跑 `openspec doctor` 找到 `Bound checkout`，检查 `git status` & 未 push 提交 |
| **5** | **用 `cp -r` 复制整个 `dedicated` 项目目录** | `openspec/.local/store-checkout.yaml` 被一起拷走，触发 `store_checkout_binding_invalid`（防双目录误共享同一 checkout） | 不要 `cp -r` 带 `.local/` 的目录，用标准 `git worktree add` 或在新目录 `unbind` + 绑新 checkout |
| **6** | **迁移 `store-only` 时留了空的 `openspec/specs/` 或 `changes/`** | 只要本地存在空目录就被判为 planning shape，本地永远压过 `store:`，所有新 change 仍落在本仓 | 迁移完务必连空目录一起删掉，再用 `openspec list --json` 确认 `root.source === "declared"` |

---

## Q25：卡住或行为不对时，通用的 5 分钟排错口诀是什么？

按顺序跑这 5 步，95% 的多仓疑难都能在两分钟内定位：

```bash
# Step 1：确认 CLI 到底选中了哪个 root（最核心！）
openspec list --json
# 重点看：
# - root.source: "nearest" | "declared" | "store" | "global_default" | "implicit"
# - root.path / root.store_id / root.binding
# - 若 root === null，立刻读 status[0].code / message / fix / recovery

# Step 2：体检关系健康度、指针仓失效字段与 store 漂移
openspec doctor

# Step 3：检查本机注册表与各 store 仓库本体
openspec store list
openspec store doctor

# Step 4：排查“改了 config / preset / lifecycle 为何没生效”
openspec instructions proposal --change <change-name> --json
openspec lifecycle actions --json

# Step 5：验证是不是 macOS 符号链接 / /tmp ↔ /private/tmp 导致的路径比对错位
# OpenSpec 内部全部走 canonical 路径，绑定与嵌套 .git 检查均以真实物理路径为准
```

**按症状快速跳转**：
- 看到 `Declared in <file>: ...` 或 `Invalid store declaration in ...` → 代码仓声明的 `store:` 解析不了（本机没注册、目录坏了、或 `store:` 语法错），不是“没初始化”；
- 看到 `preset_download_failed` → 检查本机 Git 凭证 / 是否在离线沙盒（离线先在宿主机跑 `openspec list` 预热缓存）/ URL 是否误塞了用户名或密码；
- 看到 `preset_lifecycle_conflict` → 跑 `openspec lifecycle actions` 看哪两个 action 撞名，给 preset 的 action 加团队前缀；
- 看到 `no_root_with_registered_stores` → 当前目录没 `openspec/` 但机器注册过 store；OpenSpec 刻意不按仓库名自动猜，显式加 `--store <id>` 或在项目里写 `store:` / `openspec init`。

---

## Q26：说实话，OpenSpec 多仓明确不帮你做什么？

把边界说透，才不会对工具产生不切实际的幻想：

| OpenSpec **不**负责的事 | 为什么不做 | 你得靠什么补 |
|---|---|---|
| **不自动 `clone` / `pull` / `push` store** | store 是可写工作副本，分支与提交节奏必须由人掌控 | 团队养成 `propose`/`archive` 前 `git pull` 习惯 + `openspec doctor` 定期查漂移 |
| **不做跨仓库原子事务或自动合并多仓 PR** | 各代码仓和 store 仓是独立的 Git 历史 | 靠工程纪律：同一 change 名串起多仓 PR + 所有代码仓合完再在 store 执行 `archive` |
| **不做跨仓库依赖编排 / 跨 store 级联解析** | v1.4 尝试过 `workspace` + `initiative` 重概念后已推倒放弃 | 在 `proposal.md` / `tasks.md` 里手工分仓排序与标注发布依赖 |
| **不帮 `store-only` 合并指针仓的 `context`/`rules`** | 保持单一事实源，防止“规划到底读哪份 config”变模糊 | 代码仓局部工程信息放 `AGENTS.md`/`CLAUDE.md`，跨仓规划配置放 store `config.yaml` |
| **不自动清理废弃的 dedicated checkout** | 防止工具误删用户未提交的规划改动 | 删代码 worktree 前手工检查并清理绑定的 checkout |
| **Store 仍带 Beta 标记** | 命令参数与状态格式在后续版本仍有演进空间（`docs-lab/multi-repo/stores.md:418-422`） | 升级 CLI 前先看发布说明与 [`16_upgrade-openspec-cli-and-projects`](../16_upgrade-openspec-cli-and-projects/answer.md) |

---

## Q27：本 FAQ 里哪些是源码铁证，哪些是未经实战压测的推导？

延续 [`_digested/multi-repo/06-演进史-为什么长成这样.md`](../../_digested/multi-repo/06-演进史-为什么长成这样.md) 的透明口径：

- **100% 源码铁证（核对于提交 `4a0c7f0d` / `v2.4.0`）**：
  - 根解析全顺序（`--store` A1/A2/A3、无 `--store` B1–B5、5 个 `source` 取值与 `root.binding`）；
  - 指针仓五类配置字段命运（`store:` 生效、`presets:`/`lifecycle:` 报错、`references:` 由 `doctor` 告警、`context`/`rules`/`operations`/`schema` 静默忽略）；
  - `openspec init` 在 `shared` vs `dedicated` 指针仓的校验差异（`src/core/init.ts:230-232`）；
  - `presets` 的合并顺序、同名 `lifecycle` 冲突、`extract` 逆序回滚、非交互安全下载边界、老 CLI 静默忽略风险；
  - `dedicated checkout` 的绑定字段、`wx` 独占写、嵌套 `.git` 判定、`recovery: agent | user` 与 router `#2365` 守卫；
  - `references:` 在 `instructions` 的 50KB `<referenced_stores>` 摘要注入与 `store remove` 不查绑定的真实缺口。
- **基于源码与上游设计推导的工程实践建议（尚未经历我们自身长期多仓生产实战）**：
  - Q4 的 store 拆分粒度建议；
  - Q8 的四阶段跨仓 PR 与延迟 `archive` 节奏；
  - Q19 的 `openspec/.local/<id>` vs 外部 `~/openspec/` 目录摆放取舍。

> 一旦你真的在多仓库团队里跑起来，欢迎拿真实踩坑体感回来直接迭代 Q4 / Q8 / Q19 的实践建议！
