# 04 · dedicated checkout：并行的代价

> 补偿的是墙三：**两个 agent 在各自的 worktree 里干活，却写同一份规划**。
>
> 一句话：让每个项目目录可以绑定**属于它自己**的 store checkout，而不是共用一个全局注册的那份。

## 先看清问题出在哪

你已经用了 store。项目形态是 store-only：

```text
team-plans/  (store checkout，全机器唯一)
└── openspec/specs, changes

web-app/     (代码仓)
└── openspec/config.yaml → store: team-plans
```

现在两个 agent 并行：

```text
web-app/ (worktree feat/auth)     ─┐
                                    ├──→  team-plans/     ← 只有这一份
web-app/ (worktree feat/billing)  ─┘
```

冲突不发生在"不同 change 之间"（`changes/add-auth/` 和 `changes/add-billing/` 是不同目录），而发生在**规划仓的 Git 状态**上：

- A 写完 proposal 后 `team-plans` 里出现未提交改动，B 此时 `git pull` 或切分支就打架。
- 更要命的是分支：两个 agent 在代码仓里各切了 `feat/auth` / `feat/billing`，但 store 只有一个工作树，**只能停在一个分支**上。A 切到 `feat/auth`，B 的规划立刻跟着换了。
- archive 会改 `specs/`，两个 agent 同时 archive 就是在同一个工作树上做两次 merge。

根因是 `01` 里的 **P4：一份检出，一个写入者**。原来一条配置（`store: team-plans`）只能映射到**一份** checkout，一对一是写死的。

![shared 与 dedicated 两种归属，以及绑定文件的作用](figures/04-dedicated-binding.svg)

## 概念：checkout 与绑定

先把两个词分开：

| 词 | 指什么 |
|---|---|
| **checkout** | store 仓库在磁盘上的**某一份工作副本**（一个目录） |
| **binding（绑定）** | 一条记录：**这个项目目录**用**那份 checkout** |

原来只有 checkout（机器上注册的那一份），现在多了一个"目录 → checkout"的映射层。这就是全部新意。

声明方式变了——`store:` 从字符串变成可以带 `checkout` 的对象：

```yaml
# web-app/openspec/config.yaml
store:
  id: team-plans
  checkout: dedicated
```

| 写法 | 用哪份 checkout |
|---|---|
| `store: team-plans` | 注册表里那份（共享） |
| `store: {id: team-plans, checkout: shared}` | 同上（`shared` 是默认值） |
| `store: {id: team-plans, checkout: dedicated}` | **绑定的那份** |

**没有绑定就直接失败，绝不回退到共享 checkout。** 这一条是整个设计的底线：dedicated 项目永远不读、也不写注册的那份。如果允许回退，A 以为在用自己那份、实际写到了别人的工作树上，比直接报错危险得多。

## 为什么 OpenSpec 不帮你创建 checkout

`store bind <path>` 只做一件事：**校验这个路径是一个健康的、属于该 store 的 checkout，然后记下来。**

它不 clone、不建分支、不移动目录、不删任何东西。`store unbind` 也只是删那条记录。

理由和 store 一样：**可写的交给用户**。哪个分支、放在哪、要不要保留未提交改动，是人的决定。OpenSpec 只负责"记住你选了哪个"。

（对比 preset：只读，所以工具自己下载。这条规律在 [`02`](./02-store-把规划搬出代码仓.md) 和 [`03`](./03-presets-把配置搬出项目.md) 各出现一次，这里是第三次。）

## 绑定的细节

### 它长什么样

```yaml
# web-app/openspec/.local/store-checkout.yaml
version: 1
store: team-plans
path: /Users/you/openspec/team-plans-auth
project: /Users/you/work/web-app-auth
```

三个字段都是必要信息，其中 `project` 特别值得说。

### 为什么记录"项目路径"

因为 `openspec/.local/` **会跟着项目目录一起被复制或移动**（它是项目里的普通目录）。如果你把整个 `web-app-auth` 复制成 `web-app-auth-2`，那份绑定文件也会跟着过去，于是两个目录会**悄悄共用一个 checkout**——正是 dedicated 模式要避免的事。

所以解析时会把记录里的 `project` 与当前目录比较，不符就报 `store_checkout_binding_invalid`（"这个目录看起来被复制或移动过"）。想故意共用？在那个目录里再 `bind` 一次。

### 它会自我忽略

`openspec/.local/` 下有一个内容为 `*` 的 `.gitignore`，由绑定写入时创建。所以绑定文件**不会进版本控制**——它是"这台机器上这个目录的选择"，不是团队契约。

这一点和 `store:` 相反：`store:` 在 `config.yaml` 里，会提交、会共享；绑定是本地状态，不提交。**"用哪个 store"是团队约定，"用哪份 checkout"是本机选择。**

### 写入是独占的

绑定文件用 `wx`（独占创建）写入。并发时第二个 `bind` 会拿到 `EEXIST`，然后**重读**：

- 如果三个字段完全相同 → 幂等成功（`changed: false`）。
- 否则报 `store_bind_already_bound`。

不会出现"两个 bind 同时写、其中一个静默赢"的情况。

## 三种失败，两种责任

这是本版最值得理解的一处设计（也是 `recovery` 协议诞生的地方）：

| code | 什么时候 | `recovery` | 谁该动手 |
|---|---|---|---|
| `store_checkout_unbound` | 声明了 dedicated，但没有绑定文件 | **`agent`** | agent 可以**新建**一份 checkout 再 bind |
| `store_checkout_binding_invalid` | 有绑定文件，但读不了 / store 名不符 / 项目路径不符 / 那个 checkout 不健康 | `user` | **停手**，等用户确认 |
| `store_checkout_project_mismatch` | 在一个没有自己 `openspec/` 的嵌套 Git checkout 里运行 | `user` | 用户处理（例如把 `config.yaml` 带进那个分支） |

差别在哪？

- **unbound 是"还没有"**。新建一份 checkout 不会破坏任何已有的东西，所以 agent 可以自己动手——错误里的 `fix` 会告诉它：这是本目录**自己的** checkout、不许复用已存在的、机器上有已注册 checkout 时给出路径与 remote 作参考、建议克隆到 `openspec/.local/<id>`，最后 `openspec store bind <new-path>`。
- **binding_invalid 是"有了但不对"**。旧的那份 checkout 里**可能躺着没提交的规划工作**。这时候 agent 自作主张新建一份，就等于把那些工作遗弃了。所以必须停下来问人。

**"缺"可以自动补，"坏"不能自动补** —— 这条判断构成了 `recovery: agent | user` 的语义。

`store_checkout_project_mismatch` 的判定很轻：从当前目录往上走到项目根，途中只要遇到 `.git`（文件或目录都算），就说明你在**别人的 checkout** 里。不启动 Git 进程，也不解析内容。它覆盖 worktree、clone、submodule 三种情况。

检查顺序上，它发生在**读绑定之前**——所以一个还没绑定的项目，如果你在错误的目录里跑命令，先看到的是 mismatch 而不是 unbound。

## `--store` 在 dedicated 项目里的行为

`--store <id>` 的完整优先级是：

```text
1. 我所在目录的外层 store checkout（往上找 .openspec-store/store.yaml）
2. 项目声明的绑定 —— 仅当 store: 是 checkout: dedicated 且 id 匹配
3. 注册表里那个 id 的 checkout
```

第 1 步存在的理由：agent 经常会 `cd` 进 store 里干活，此时"你在哪个 checkout 里"是比"项目绑了哪个"更强的信号。但它只在该 checkout 的 id 匹配、且健康时才生效，否则静默跳过。

第 2 步**只对 dedicated 生效**。`store: <id>`（共享模式）不参与这个选择——因为共享模式下本来就只有一个答案。

> 注意第 2 步是 v2.4.0 的行为变更：此前从 store checkout 内部跑 `--store` 会用注册的那份，现在会用外层 checkout（#2336）。

## 相关的两个边角

### `openspec init` 会跳过解析

在 "声明了 dedicated 但还没绑定" 的项目里，解析根**必然失败**。而 `init` 恰恰是用来在这种项目里装 AI 工具集成的。所以 `init` 只判断"这是个指针仓"，不解析根。

### `openspec doctor` 会显示绑定

人类可读输出里会多两行：`Bound checkout` 和 `Binding file`。JSON 里，根对象会多一个 `binding` 字段（仅在 dedicated 解析成功时出现）。

## 红线与坑

| 情况 | 行为 |
|---|---|
| 把一个**已注册的**共享 checkout 拿来 bind | 拒绝（`store_bind_registered_checkout`），否则 dedicated 就名存实亡了 |
| 在嵌套 Git checkout 里 bind | 拒绝（`store_checkout_project_mismatch`），防止写到外层项目的绑定 |
| 项目不再是 dedicated 了，还想清掉绑定 | `unbind` **宽容**：不管 config 现在写什么，都删最近的绑定 |
| 绑定文件损坏 | `unbind` 照样删（返回 `path: null`） |
| `store remove <id>` | ⚠️ **会删目录，且不检查有没有项目绑定在它上面**。见 [`02`](./02-store-把规划搬出代码仓.md) 末尾 |
| 两个项目 bind 同一个 checkout | 允许（"故意共用"是合法场景） |
| 绑定路径不在项目内 | 允许，不校验 |

最后一条是取舍：技术上完全可以要求 checkout 必须放在项目里，但那会禁掉"所有人共用 `~/openspec/` 下的集中布局"。所以只校验"它是该 store 的健康 checkout"，不校验位置。

## 它和 presets 的交界

两者都会在 root 解析完成后触发一次"准备工作"，但顺序和失败语义不同：

```text
解析 root
  → 若是 dedicated，解析到绑定那份
  → 预装 linked presets（若 store 的 config.yaml link 了 preset）
  → 跑命令
```

所以一个 dedicated + preset 的项目，失败点有两个：**绑定坏**（先停）或 **preset 断链**（后停）。前者是 `recovery: user`，后者是 `preset_*` 错误，没有 recovery 字段——需要人去看 `config.yaml` 里的链接。

---

**下一步**：[`05` 硬核：根解析与失败语义](./05-硬核-根解析与失败语义.md)
