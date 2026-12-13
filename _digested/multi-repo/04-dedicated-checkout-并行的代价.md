# 04 · dedicated checkout：并行的代价

> 补偿的是墙三：**你开了两个 Claude Code / Codex 在各自的 `git worktree` 里并行开发，却因为共用一份 store checkout 互相踩踏**。
>
> 一句话：允许每个项目目录绑定一份**属于它自己的 store checkout**，并引入 `recovery: agent | user` 协议，让并行 Agent 既能“缺了自动建”，又在“坏了时立刻停手保数据”。

## 问题现场：为什么共享 store 在多 Agent 并行时会撞车？

你已经上了 `store-only`，平时单窗口干活很顺。直到你像大多数 AI Coding 重度用户一样，用 `git worktree` 拉出两个工作目录并行跑两个 Agent：

```text
web-app-auth/     (worktree: feat/auth)     ─┐
                                              ├──→  ~/openspec/team-plans/   ← 全机器只有这一份！
web-app-billing/  (worktree: feat/billing)  ─┘
```

表面上 `changes/add-auth/` 和 `changes/add-billing/` 是不同子目录，但撞车发生在 **Git 工作树本身**：
1. **分支打架**：代码仓各自停在 `feat/auth` 和 `feat/billing`，但 `team-plans/` 只有一个工作树，同一刻只能停在一个分支上——Agent A 一切分支，Agent B 眼前的规划文件瞬间全变；
2. **脏工作树污染**：Agent A 刚写完 proposal 还没 commit，Agent B 跑 `git pull` 或提交时把两人的改动搅在一起；
3. **并发归档冲突**：两人如果先后执行 `archive`，等于在同一棵 `specs/` 树上并发合主 spec。

根因就是 `01` 里的 **P4（一份检出 = 一个写入者）** 断掉了。

![shared 与 dedicated 两种 store checkout 归属，以及绑定文件的作用](figures/04-dedicated-binding.svg)

---

## 概念：checkout 与 binding（绑定）

先把两个词分干净：
- **checkout**：store 仓库在磁盘上的某一份 Git 工作副本（一个真实目录）。
- **binding（绑定）**：写在 `<repo>/openspec/.local/store-checkout.yaml` 里的一条本地记录——**“当前这个项目目录，认领那一份 checkout”**。

开启方式：在代码仓的 `openspec/config.yaml` 把 `store:` 从字符串改成 map 形式（并提交到 Git）：

```yaml
# web-app/openspec/config.yaml
store:
  id: team-plans
  checkout: dedicated
```

| 写法 | 用哪份 checkout |
|---|---|
| `store: team-plans` | 机器注册表里那份（共享） |
| `store: { id: team-plans, checkout: shared }` | 同上（`shared` 与省略完全等价） |
| `store: { id: team-plans, checkout: dedicated }` | **当前目录绑定的那份专属 checkout** |

> **底线原则：绝不悄悄回退到共享 checkout。**
> 一旦项目声明 `checkout: dedicated`，找不到或读坏绑定时直接报错停止，**永远不会**降级去读写注册表里那份共享副本——因为“你以为在改自己的副本，实际污染了别人的工作树”比直接报错危险十倍。

---

## 设计思想：绑定文件为什么长成这样？

绑定文件落在 `<repo>/openspec/.local/store-checkout.yaml`：

```yaml
version: 1
store: team-plans
path: /Users/you/openspec/team-plans-auth
project: /Users/you/work/web-app-auth
```

这里面有四处非常克制的工程设计：

1. **为什么存 `project` 路径（防复制炸弹）？**
   因为 `openspec/.local/` 是项目目录下的普通子目录。如果你把整个 `web-app-auth/` 用 `cp -r` 复制成 `web-app-auth-2/`，绑定文件会跟着被拷过去，导致两个目录悄悄共用同一份 checkout。因此解析时必须把记录里的 `project` 与当前 canonical 项目路径比对——**不符立刻报 `store_checkout_binding_invalid`**。
2. **为什么自带 `.local/.gitignore`（内容 `*`）？**
   “用哪个 store（`config.yaml`）”是**团队契约**，要进 Git；“我这台机器这个 worktree 用哪份本地副本（`store-checkout.yaml`）”是**本机状态**，必须自我忽略、绝不进 Git。
3. **为什么 `store bind` 只校验和记录，不帮你 clone / 建分支？**
   和 `02` / `03` 同一条铁律——**可写的交给人/Agent 显式控制，只读的才交工具自动管**。`bind` 用 `wx`（独占创建）写文件，防并发竞态：两个并发 `bind` 若三字段一致则幂等返回 `changed: false`，否则报 `store_bind_already_bound`。
4. **为什么 `openspec init` 在 `dedicated` 指针仓里要跳过根解析？**
   刚拉出新 worktree 还没绑定时，解析根必然失败；而 `openspec init` 正是用来在代码仓装技能集成的。因此源码专门放行：`if (pointer.checkout !== 'dedicated') await resolveOpenSpecRoot(...)`（`src/core/init.ts:230-232`）。

---

## 核心思想点睛：`recovery: agent | user` 自愈闭环

这是 v2.4.0 最有意思的 Agent 协议设计，专门为“并行 AI Agent 遇到新 worktree”而生：

![并行 Agent 下的 recovery 协议闭环：缺可自动补，坏必问人](figures/04b-recovery-agent-loop.svg)

三种 dedicated 失败，对应两种截然不同的责任边界：

| 错误码 | 触发场景 | `recovery` | 谁动手 & 为什么 |
|---|---|---|---|
| `store_checkout_unbound` | 声明了 `dedicated`，但当前目录还没有绑定文件 | **`agent`** | **“还没有”→ Agent 可安全自愈**：新建一份独立 checkout（`fix` 会建议放 `openspec/.local/<id>`，并禁止复用已注册的共享副本），再 `openspec store bind`，然后告知用户并重试原命令 |
| `store_checkout_binding_invalid` | 绑定文件存在，但解析失败 / store 名不符 / `project` 路径不符 / 目标 checkout 不健康 | **`user`** | **“有了但不对”→ 必须停手问人**：旧 checkout 里**可能躺着未提交的规划工作**，Agent 私自新建等于把用户心血抛弃 |
| `store_checkout_project_mismatch` | 当前目录位于一个嵌套 Git checkout（worktree / clone / submodule）里，且它自己没有 `openspec/` | **`user`** | **目录错位 → 必须停手问人**：防止把绑定错写到外层父仓库里 |

记住这条极简判断原则：

> **“缺”可以自动补，“坏”绝不能自动补。**
> **且策略归 CLI，规则归 Skill**：12 个工作流技能 + 1 个 router 技能全部由 `buildProjectRootGuard()` 统一生成，只学一条通用规则（读 JSON 的 `recovery` 字段）。未来 CLI 新增任何可自愈错误，不需要改动 13 个 Skill 提示词。

几个关键细节：
- **检测顺序**：先查嵌套 `.git`（轻量向上遍历目录找 `.git` 文件/目录，不启动 git 进程，覆盖 worktree/clone/submodule），再读绑定文件——所以站在错误嵌套目录里先报 `mismatch` 而不是 `unbound`。
- **缺失 `recovery` 不等于可以自由发挥**：只有显式标为 `recovery: agent` 时 Agent 才能自动执行 `fix`。

---

## `--store` 优先级与日常红线

在 `dedicated` 项目里显式传 `--store <id>` 时，v2.4.0 确立了三段优先级（此前直接查注册表，#2336 修复）：

```text
1. 你当前站立的外层 store checkout（往上找 .openspec-store/store.yaml，id 匹配且健康）
2. 当前项目的 dedicated 绑定（仅当项目声明 checkout: dedicated 且 id 匹配；shared 不参与）
3. 本机注册表里的共享 checkout
```

### 红线与防踩坑清单

| 情况 | 真实行为 |
|---|---|
| 把本机**已注册的共享 checkout** 拿来 `store bind` | 🛑 拒绝（`store_bind_registered_checkout`），避免 dedicated 名存实亡 |
| 两个项目目录故意 `bind` 同一个非注册 checkout | ✅ 允许（有意共用属合法场景） |
| 把 dedicated checkout 放在项目外（如 `~/openspec/team-plans-auth`） | ✅ 允许，不强制放在 `openspec/.local/` 内 |
| 删除 `git worktree` 前忘了检查内部 checkout | ⚠️ 若 checkout 建在 `openspec/.local/<id>` 下，**删 worktree 会连带删掉未 push 的规划改动**！务必先 commit/push 再删 worktree |
| `openspec store unbind` | 宽容删除绑定文件（哪怕 config 已改回 shared 或绑定文件已损坏），**绝不删除 checkout 目录** |
| `openspec store remove <id>` | ⚠️ **会删目录且不检查绑定**（详见 [`02`](./02-store-把规划搬出代码仓.md) 末尾与 [`05`](./05-硬核-根解析与失败语义.md)） |
| `dedicated` + `presets` 同时使用 | 先解析 root（含绑定校验），再跑 `preparePresetsForRoot()` 预装 preset——前者失败带 `recovery: user`，后者失败报 `preset_*`（无 `recovery` 字段） |

---

**下一步**：想先看这三代设计是怎么一路演化成今天这样的 → [`06` 演进史](./06-演进史-为什么长成这样.md)；想直接钻进 `src/` 看完整状态机与契约 → [`05` 硬核：根解析与失败语义](./05-硬核-根解析与失败语义.md)。
