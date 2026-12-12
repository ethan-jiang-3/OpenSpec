# 02 · store：把规划搬出代码仓

> 补偿的是墙一：**一个 feature 横跨多个代码仓库**。
>
> 读这篇只记住一条：store 不是"多个仓库的集合"，而是**一个装 `openspec/` 的仓库**。它解决的问题是"规划放哪"，不是"仓库怎么协作"。

## 概念：store 就是一个仓库

先把名字的误导性去掉。`store` 的英文联想是"仓库/存储"，容易以为是一堆仓库的集合。在 OpenSpec 里它非常具体：

```text
team-plans/                     ← 这个仓库就是一个 store
├── .openspec-store/
│   └── store.yaml              ← 它的身份：id + remote
└── openspec/                   ← 和单仓项目一模一样的规划本体
    ├── config.yaml
    ├── specs/
    └── changes/
```

**store = 一个普通的 Git 仓库，它恰好整个仓库都是 OpenSpec 的 `openspec/`。** 没有新格式，没有数据库。你和同事共享它的方式就是 commit / push / pull —— 和共享代码完全一样。

这一点必须钉死：store 里 `openspec/specs/` 和 `openspec/changes/` 的结构、schema 语义、archive 行为，**和单仓项目逐字节相同**。多出来的只有 `.openspec-store/store.yaml` 这一个身份文件。

## 三种 setup

引入 store 之后，项目形态从一种变成三种。上游文档用的名字值得直接沿用，因为它们精准：

![三种项目形态：repo-local、store-only、store-optional](figures/02-three-setups.svg)

### 1. repo-local（默认，也是单仓）

```text
web-app/
└── openspec/          ← 规划在这里，和代码一起提交
```

和 `01` 讲的完全一样。**绝大多数项目停在这里**。

### 2. store-only

```text
team-plans/                 web-app/  (代码仓)
└── openspec/               └── openspec/
    ├── specs/                  └── config.yaml     ← 只有这一行内容
    └── changes/                    store: team-plans
          ▲                              │
          └──────────────────────────────┘
```

代码仓里的 `openspec/` **只有 config.yaml**，没有 specs 也没有 changes。这就是 `00` 里说的**指针仓**：它的 `openspec/` 是一根指针，指向真正的规划。

适用于"一个团队所有仓库都在一个地方规划"。

### 3. store-optional

```text
team-plans/                 web-app/
└── openspec/               └── openspec/
    ├── specs/                  ├── config.yaml
    └── changes/                ├── specs/       ← 自己也有
                                └── changes/
```

项目**自己有一套**，同时能通过 `--store <id>` 够到 store 里那套共享的。适用于"仓库早就在用 OpenSpec，偶尔参与跨仓工作"。

> 这三种形态不是三种功能，是**同一个 root 解析逻辑在不同配置下的三种结果**。理解这一点，后面所有行为都能推出来。

## 为什么是"独立仓库"，不是 submodule 或共享目录

三个方案都试过，store 赢在**它没有任何新机制**：

| 方案 | 具体问题 |
|---|---|
| 复制 `openspec/` 到每个代码仓 | 立刻漂移（就是墙一的原症状） |
| git submodule 指到共享规划仓 | 每个代码仓都有一份"指针提交"，任何一方更新都要手动 bump；新人 clone 要 `--recursive`；CI 经常忘 |
| 软链接到共享目录 | Git 不能跟踪软链接指向的内容；跨机器完全不成立 |
| **store** | 规划就是一个仓库。每个代码仓只需要**一行配置**说明"我用哪个 store"，不需要持有它的任何副本 |

关键在于最后一行：**代码仓不持有 store 的内容，只持有它的名字。** 这和 submodule 有本质区别——submodule 是"我引用某个外部内容的具体版本"，store 是"我的规划在别处"。

## OpenSpec 从不替你 clone 一个 store

这是第一次接触 store 时最容易搞错的地方。

`openspec store setup` / `store register` 做的是：

- `setup`：**在本地新建**一个目录、初始化 git、写 `store.yaml`、登记到注册表。它**不 clone 任何远端**。`--remote <url>` 只是把团队约定的 clone 地址写进 `store.yaml` 作为元数据，**不会**执行 `git remote add`。
- `register`：把**已经存在的**一个本地 checkout 登记到注册表。它不检查远端、不拉取、不改任何文件内容。

所以一份 store 要在你机器上可用，标准流程是：

```bash
git clone git@github.com:acme/team-plans.git ~/openspec/team-plans   # 你自己 clone
openspec store register ~/openspec/team-plans                        # 告诉 OpenSpec 它在哪
```

**为什么不做自动 clone？** 因为 store 是**你要编辑的工作副本**，不是只读依赖。谁 clone、clone 到哪、在哪个分支上、要不要带未提交改动——这些是人的决定。对比一下 v2.4.0 的 preset：preset collection **是**只读的，所以 OpenSpec 会自己下载（见 [`03`](./03-presets-把配置搬出项目.md)）。**可写的交给用户，只读的交给工具**，这条规律贯穿整个多仓设计。

## 四类状态对象

store 体系里只有四类持久状态，全都很小：

| 对象 | 位置 | 作用 | 谁写 |
|---|---|---|---|
| **registry（注册表）** | `<globalDataDir>/stores/registry.yaml`（macOS：`~/.local/share/openspec/stores/registry.yaml`） | 这台机器上 id → 本地路径的映射 | `store setup` / `register` / `unregister` / `remove` |
| **store metadata** | `<checkout>/.openspec-store/store.yaml` | 这个 checkout 的身份（id、remote） | `store setup`；随仓库提交，全队共享 |
| **pointer（指针）** | `<repo>/openspec/config.yaml` 的 `store:` 一行 | 这个项目用哪个 store | 人（或 agent）手写 |
| **binding（绑定）** | `<repo>/openspec/.local/store-checkout.yaml` | 这个**目录**用哪一份 checkout（仅 dedicated 模式） | `openspec store bind` |

前两个是"store 是什么、在哪"，后两个是"谁在用它"。`binding` 是 v2.4.0 才有的，见 [`04`](./04-dedicated-checkout-并行的代价.md)。

注册表**是机器级的、不进版本控制**：同事 clone 了项目，不代表他机器上注册过那个 store —— 这正是 `00` 里提醒的"注册表引入了一份需要显式维护的状态"。

## root 解析：多仓的全部复杂度都在这里

命令的第一步永远是"根在哪"。有 store 之后，这一步变成一棵判断树。这里只给**形状**，精确顺序和源码位置见 [`05`](./05-硬核-根解析与失败语义.md)：

```text
1. 命令行给了 --store <id>？
   ├─ 是 → 我在某个 store checkout 里面吗？        → 用这个
   │       该项目声明了 dedicated checkout 吗？     → 用绑定的
   │       否则                                     → 用注册表里的
   └─ 否 ↓

2. 往上找到的 openspec/ 里有没有 specs/ 或 changes/（planning shape）？
   ├─ 有 → 就是它（单仓行为，注意：此时若还写了 store:，会被忽略并警告）
   └─ 没有 → 它是指针仓，看它的 store:
        ├─ checkout: dedicated → 走绑定（见 04）
        └─ 否则                 → 走注册表

3. 都没有 → 看机器级 defaultStore（低优先级 fallback）

4. 还没有 → 报错，并列出这台机器上注册过的 store（绝不会替你挑一个）
```

三个要点：

- **planning shape 优先**。一个仓库如果既有自己的 `specs/`/`changes/`，又写了 `store:`，OpenSpec 用**自己的**，只发一句警告。这就是 store-optional 形态的实现方式。
- **`--store` 的中间那一层只认 `checkout: dedicated`**。`store: <id>`（共享模式）的声明不参与 `--store` 的选择——因为共享模式下"用哪个 checkout"本来就只有一个答案，没什么好选的。
- **绝不按名字猜**。OpenSpec 不会因为你的仓库叫 `api-server` 就自动用叫 `api-server` 的 store（不同组织可以有同名仓库）。它只会在报错信息里**建议**。

## 必须分清：`store:` 与 `references:`

这两个键都在 `config.yaml` 里，都和 store 有关，但解决相反方向的问题：

| | `store: <id>` | `references: [<id>, ...]` |
|---|---|---|
| 方向 | **我的规划在那边** | **我还关心那边的 specs** |
| 权限 | 可读可写（它就是 root） | **只读** |
| 作用 | 改变 root | 不改变 root，只影响 `openspec context` |
| 典型场景 | store-only 项目 | store-optional 项目想看一眼别的 store 的 spec |

```yaml
# web-app/openspec/config.yaml
store: team-plans          # 我的规划在 team-plans

references:                # 另外：api-server 的 specs 我也要看
  - api-server
```

`references:` 的产出是 `openspec context` 打印的一份 **working set**：root + 每个 reference 的 spec 索引（id + 摘要 + 修复命令）。它**不内联内容、不克隆、不写任何东西**。可以把它理解成"跨仓的目录"，不是"跨仓的合并"。

> 历史包袱提醒：早期材料里 `store`、`reference`、`working set`、`workset` 经常被并列成"五个核心对象"一起抛出来，导致读者以为是同一层的四件事。实际层次是：`store:` 决定 root，`references:` 决定 context 的附加内容，`workset` 是纯本地的编辑器视图（与规划无关）。

## 红线：指针仓里不能写什么

一个指针仓的 `openspec/` 只有 `config.yaml`。既然规划本体在别处，**任何"属于规划本体"的配置写在这里都会被静默忽略**——所以 OpenSpec 干脆让它报错：

| 写在指针仓里 | 结果 | 正确写法 |
|---|---|---|
| `lifecycle:` | 报错：`only points at store '<id>', so its lifecycle: block would be ignored` | 写进 store 的 `openspec/config.yaml` |
| `presets:` | 报错：`only points to the store '<id>', so its presets would be ignored` | 写进 store 的 `openspec/config.yaml` |
| `context` / `rules` | 允许（作为项目侧补充，与 store 的合并） | — |

另外两条硬边界：

- **`openspec store register` 不接受指针仓**：会报 `store_root_pointer_declared`。指针仓不是 store。
- **`openspec init` 在 store-only 仓库里不会建规划**：它保留 `config.yaml` 逐字节不变，只在代码仓里装 AI 工具集成，**不创建 `specs/`、`changes/`**；并且拒绝从子目录运行（必须仓库根）、拒绝 `--language`（语言属于 store 的 config）。

这两条背后的同一句话：**指针仓不是规划的一半，它是纯指针。** 任何试图让指针仓"也承担一点规划职责"的写法都会让"规划到底在哪"变得不确定。

## 失败模式与含义

| 现象 | 含义 | 该怎么办 |
|---|---|---|
| `unknown_store` | 注册表里没有这个 id | `openspec store register <path>`，或检查 id 拼写 |
| `no_registered_stores` | 这台机器一个 store 都没注册过 | 同上 |
| `store_identity_mismatch` | 目录存在，但 `.openspec-store/store.yaml` 缺失或 id 不符 | 指向正确的 checkout |
| `unhealthy_store_root` | checkout 在，但里面的 `openspec/` 不健康 | `openspec store doctor <id>` |
| `invalid_store_pointer` | `config.yaml` 里 `store:` 写坏了（形态、未知字段、非法 `checkout` 值） | 按报错点名的字段改 |
| `store_root_pointer_declared` | 想注册一个指针仓 | 注册它指向的那个 store |
| 报错信息带 `Declared in <file>: ` 前缀 | 错误来自"某个项目声明的 store"，不是来自 `--store` | 先修那个项目的配置 |

最后一行是 v2.4.0 之前**最坑的一条**：它是"项目用了 OpenSpec，但声明的 store 解析不了"的信号，而 router 技能以前会把它当成"项目没用过 OpenSpec"直接跳过。v2.4.0 修了（`#2365`），现在会明确停下并给出修法。

## 一个容易被忽略的洞

`openspec store remove <id>` 会**连本地目录一起删**，而它**完全不检查有没有项目正绑定在那个目录上**（`src/core/store/operations.ts` 里没有任何 binding 引用）。

也就是说：如果某个 worktree 通过 binding 绑定了 `~/openspec/team-plans`，你执行 `store remove team-plans` 会把那份 checkout 连同未推送的规划提交一起删掉。

> 这是当前版本的真实行为，不是设计文档里的假设。危险操作前先 `openspec store list` 看清路径。

---

**下一步**：[`03` presets —— 把配置搬出项目](./03-presets-把配置搬出项目.md)
