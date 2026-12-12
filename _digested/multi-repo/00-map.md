# 多仓 OpenSpec · 读法

> 这一系列回答一个问题：**当代码不再只住在一个仓库里，OpenSpec 原来那套"仓库内规划"的假设在哪里失效，它又用什么补上。**

## 为什么单独立一系列

`_digested/` 的其余篇目都建立在一个默认前提上：**代码和规划在同一个仓库**。

`openspec init` 在你仓库里建 `openspec/`，specs 和 changes 跟代码一起提交、一起分支、一起 review。这个模型从 v0 到 v1.x 一直成立，我们也只在这个模型下消化过它。

v2.x 之后这个前提开始分叉：

- **v1.x 就有的 `store`**：把 `openspec/` 搬到独立仓库，多个代码仓共享。
- **v2.4.0 的 `presets`**：把"一套 OpenSpec 配置"从项目里抽出来，跨项目复用。
- **v2.4.0 的 dedicated checkout**：让同一个 store 在不同工作目录下有各自的 checkout。

这三样东西**不是同一个功能的三个部分**。它们回答的是三个不同的问题，只是碰巧都需要"多仓"这个词。混在一起的直接后果是：读到"store 的 checkout"和"dedicated checkout"以为是同一件事，读到 `presets` 以为是 store 的配置。

## 三个问题，三个机制

| # | 问题（用一句话问出来） | 机制 | 它移动的是 |
|---|---|---|---|
| 1 | 一个 feature 要改三个仓库，规划文件该住在哪？ | **store** | **规划文件的位置** |
| 2 | 十二个项目想用同一套 schema / 规则 / 检查，怎么不靠复制粘贴？ | **presets** | **配置的位置** |
| 3 | 两个 agent 各在自己的 worktree 里干活，凭什么不能同时写同一份规划？ | **dedicated checkout** | **checkout 的归属** |

三者的关系可以这样记：

```text
            ┌─ store ──────────── 规划住在哪个仓库
多仓问题 ───┼─ presets ────────── 配置从哪里来
            └─ dedicated checkout ─ 你用的是这份副本，还是那份副本
```

**store 和 presets 可以一起用**（store 仓库里的 `config.yaml` 可以 link preset）；**dedicated checkout 只能用在 store 之上**（没有 store 就没有 checkout 可分配）。反过来，presets **完全不依赖 store**——单仓项目照样可以 link preset。

## 一句话模型

如果只记一句：

> **store 改变"根在哪"，presets 改变"根里读到什么"，dedicated checkout 改变"根指向哪一份副本"。**

三件事都作用在同一个对象上——**root（根）**。OpenSpec 的每条命令第一步都是解析 root，所以理解多仓 = 理解 root 是怎么被选出来的。这也是本系列最后一篇要拆到源码级的原因。

## 阅读路径

- **从没在多仓下用过 OpenSpec** → 从 [`01`](./01-单仓模型的边界.md) 顺序读到 [`06`](./06-演进史-为什么长成这样.md)。`01` 会用你熟悉的单仓模型做对照，不需要任何多仓背景。
- **想先知道"它为什么长这么绕"** → 直接读 [`06`](./06-演进史-为什么长成这样.md)，再回头按需读机制篇。那篇讲了三代叠加的因果，能省掉很多"这也太奇怪了"的疑问。
- **只想搞清楚 store 怎么配** → [`02`](./02-store-把规划搬出代码仓.md) + [`05`](./05-硬核-根解析与失败语义.md) 的失败语义部分。
- **被 presets 或 dedicated checkout 的报错卡住了** → 先看 [`05`](./05-硬核-根解析与失败语义.md) 的错误码表，再回到对应机制篇读"它为什么要这样设计"。
- **只想查字段、命令、路径** → [`appendix`](./appendix-对象与命令速查.md)。
- **想评审我们的理解对不对** → [`05`](./05-硬核-根解析与失败语义.md) 全部是源码级断言，每条都能指回 `src/`；[`06`](./06-演进史-为什么长成这样.md) 末尾还有一节"哪些结论是源码推导、哪些有实战"。

## 与既有篇目的关系

跨仓相关内容已经**收口到本目录**。原来散在两处的两篇现在是纯跳转：

| 篇目 | 现状 |
|---|---|
| `system/03-planning-home-与-store-模型.md` | **已迁出**，只剩跳转表（保留编号与旧链接兼容） |
| `mechanisms/01-store-模型与仓库协同.md` | **已迁出**，同上 |
| `spec_cli/` | 不变。本系列只讨论 root 解析与多仓配置，不重复命令矩阵 |
| `_openspec_handbook/24-高级-store-跨仓库协同.md` | 手册侧的用户视角，Phase D 再对齐；机制口径以本系列为准 |

对象字段、store CLI、workset、历史边界修复这些**查表内容**集中在 [`appendix`](./appendix-对象与命令速查.md)——正文里不再重复。

## 术语约定（先把最容易混的四个词钉死）

| 词 | 在这套体系里指什么 | 容易误会成 |
|---|---|---|
| **store** | 一个独立仓库，里面有一个完整的 `openspec/`（specs + changes） | "一堆仓库的集合"、"项目组" |
| **checkout** | store 仓库在磁盘上的某一份工作副本 | "分支"、"clone 出来的项目" |
| **绑定（binding）** | 一条记录：**这个项目目录**使用**那个 checkout** | "注册"、"配置" |
| **preset** | 一个 YAML 文件，装着 schema + context + rules + operations + lifecycle | `openspec config profile [preset]` 里的那个 preset（v2.4.0 已把后者改名为 `[name]`） |
| **preset collection** | 装着多个 preset 和它们用的 schema 的仓库或文件夹 | 一个 preset |
| **指针仓（pointer repo）** | 只放 `openspec/config.yaml`、用 `store:` 指向 store 的代码仓 | 一个真正的 store |

最后一行值得展开：`store: team-plans` 写在 `web-app/openspec/config.yaml` 里时，`web-app` 的 `openspec/` **只有 config.yaml**，没有 specs 也没有 changes。这种仓库我们叫**指针仓**——它的 `openspec/` 是一根指针，不是规划本体。能不能分清"这是规划本体还是指针"，是读懂后面所有行为的分水岭。

---

**下一步**：[`01` 单仓模型的边界](./01-单仓模型的边界.md) —— 先把单仓那套讲全，才知道多仓到底多了什么。
