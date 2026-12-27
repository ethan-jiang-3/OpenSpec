# 02 · store：把规划搬出代码仓

> 补偿的是墙一：**一个 feature 横跨多个代码仓库，规划不能切两半**。
>
> 读这一篇只抓两个锚点：① **store 就是个装着 `openspec/` 的普通 Git 仓库**；② **指针仓只是纯指针，千万别往里面塞规划配置**。

## 概念：store 不是“仓库集合”，就是一个独立 Git 仓

先把英文词 `store` 带来的误导彻底擦掉。它不是数据库、不是 monorepo 工具，也不是“把一堆代码仓打包起来的 workspace”。在磁盘上它非常简单：

```text
team-plans/                     ← 这个普通 Git 仓库就是一个 store
├── .openspec-store/
│   └── store.yaml              ← 唯一多出来的文件：身份（id + 可选 remote）
└── openspec/                   ← 和单仓项目逐字节同构的规划本体
    ├── config.yaml
    ├── specs/
    └── changes/
```

**store 的全部秘密就在这三行目录里**：
- 它的 `specs/`、`changes/`、`config.yaml`、schema 与 archive 逻辑，和单仓项目**一模一样**；
- 你和队友共享它的方式就是普通的 `git commit` / `git push` / `git pull` / PR review；
- 唯一多出来的 `.openspec-store/store.yaml` 只声明两件事：“我叫什么（`id`）”以及“新同事去哪 clone 我（可选 `remote`）”。

---

## 三种项目形态：不是三套功能，是同一根解析的三种结果

引入 `store` 后，一个业务代码仓只有三种形态（上游文档用的名字非常准确，建议直接沿用）：

![OpenSpec 的三种项目形态：repo-local、store-only、store-optional](figures/02-three-setups.svg)

| 形态 | 代码仓里的 `openspec/` 长什么样 | 规划读写落在哪 | 适用场景 |
|---|---|---|---|
| **`repo-local`**（默认） | 完整：`config.yaml` + `specs/` + `changes/` | 就在本仓库 | 单仓项目；**绝大多数项目应停在这里** |
| **`store-only`**（指针仓） | **只有 `config.yaml`**，里面写 `store: <id>` | 全部路由到独立 store 仓 | 前后端/多端分仓，但由同一团队统一规划 |
| **`store-optional`** | 完整（自己有 `specs/` 或 `changes/`） | 默认本仓；显式传 `--store <id>` 时去 store | 老项目本身有单仓规划，偶尔参与跨仓项目 |

判断一个仓库属于哪种，规则只有一条：**看 `openspec/` 下有没有 `specs/` 或 `changes/`（源码里叫 planning shape）**。有，它就是规划本体；没有且带 `store:`，它就是**指针仓（pointer repo）**。

---

## 设计思想：为什么做成这样，而不是那样？

### 1. 为什么不用复制、submodule 或软链接？

| 方案 | 为什么被放弃 |
|---|---|
| 复制 `openspec/` 到每个代码仓 | 立刻漂移，这正是墙一的原症状 |
| Git submodule 指到共享规划仓 | 每个代码仓持有具体 commit 指针，规划一更新所有代码仓都要 bump；忘 `--recursive` 就炸 |
| 软链接到共享目录 | Git 无法跟踪目标内容，跨机器彻底不成立 |
| **`store`（按名字声明指针）** | **代码仓不持有规划内容，也不持有规划版本，只持有一行 `store: <id>`** |

这就是 store 与 submodule 的本质区别：**submodule 引用的是“某个外部仓库的某个 commit”，store 声明的是“我的规划根在别处，按名字找”。**

### 2. 为什么 OpenSpec 绝不替你 clone / pull / push？

初次上手最容易踩的预期差：以为 `openspec store setup` 或 `register` 会顺手帮你把远端仓库拉下来。**不会。**

- `openspec store setup`：在本地**新建**目录、`git init`、写 `.openspec-store/store.yaml`、登记到本机注册表。即使传了 `--remote <url>`，它也**只把 URL 写进 `store.yaml` 当作元数据**（给别人报错时生成 clone 提示），**绝不执行 `git remote add`**。
- `openspec store register <path>`：把你**已经 clone 到本地的**目录登记到注册表。不联网、不检查远端、不改文件。

所以新同事接入一个团队 store 的标准动作永远是两步：

```bash
git clone git@github.com:acme/team-plans.git ~/openspec/team-plans   # 你自己 clone
openspec store register ~/openspec/team-plans                        # 告诉 OpenSpec 它在哪
```

**背后的铁律**：store 是你要**编辑、切分支、提 PR 的可写工作副本**。放在磁盘哪儿、停在哪个分支、有没有未提交改动，必须由人掌控。对比下一篇的 `presets`——preset collection 是**只读快照**，所以 OpenSpec 会自动下载。**可写的交给人，只读的交工具**，这条哲学贯穿整个多仓设计。

### 3. 四类持久状态：团队契约 vs 本机映射

| 状态对象 | 磁盘位置 | 进 Git？ | 谁负责维护 |
|---|---|---|---|
| **store 身份** | `<checkout>/.openspec-store/store.yaml` | ✅ 进 store 仓 | `store setup` 创建，全队共享 |
| **项目指针** | `<code-repo>/openspec/config.yaml` 的 `store:` | ✅ 进代码仓 | 人手写并提交，全队共享 |
| **本机注册表** | `<globalDataDir>/stores/registry.yaml`（macOS：`~/.local/share/openspec/stores/registry.yaml`） | ❌ 机器级 | `store setup` / `register` / `unregister` / `remove` |
| **checkout 绑定** | `<code-repo>/openspec/.local/store-checkout.yaml` | ❌ 自我 `.gitignore` | `store bind` / `unbind`（仅 `dedicated` 模式，见 [`04`](./04-dedicated-checkout-并行的代价.md)） |

因为“项目指针进 Git，而本机注册表不进 Git”，新同事刚 clone 代码仓跑命令时一定会看到 `unknown_store`——这不是 bug，而是提醒他“这台机器还没告诉 OpenSpec `team-plans` 在哪”。

---

## 必须分清：`store:` 与 `references:` + 指针仓配置真值表

这两个键都写在 `openspec/config.yaml` 里、都指向一个 store ID，但方向和权限完全相反——**再加上指针仓的字段红线，是初学者最容易写错的两处地方**：

![store: 与 references: 的方向对比，以及指针仓 config.yaml 各字段的真实命运](figures/02b-store-vs-references.svg)

### `store:` vs `references:` 对比

| 维度 | `store: <id>` | `references: [<id>, ...]` |
|---|---|---|
| **语义方向** | “**我的规划根在那边**”（写入转移） | “**我还想按需读那边的正式 specs**”（只读上下文） |
| **是否改变 root** | ✅ 改变（前提是当前目录没有自己的 `specs/`/`changes/`） | ❌ 不改变 |
| **权限** | 可读可写 | **纯只读**（始终读该 store 的注册表 checkout，即使本项目是 dedicated） |
| **实际作用面** | 所有 OpenSpec 读写命令 | **两处都生效**：① `openspec context` 输出工作集与缺失 clone 修复命令；② `openspec instructions`（artifact/apply 面）向 Agent 注入 `<referenced_stores>` per-spec 单行摘要索引（仅扫正式 `specs/`、不扫活跃 `changes/`，与 `context:` 各自独立 **50KB** 上限，`src/core/references.ts:46, 207, 514`），Agent 看摘要后按需 `openspec show <spec-id> --type spec --store <id>` |

### 源码实测：在“指针仓”里写各字段到底会怎样？

> **重点纠偏**：不要把“指针仓 + store”误以为像“项目 + preset”那样会合并配置！
> 在指针仓模式下，运行时调用 `readProjectConfig(root.path)`（`src/commands/workflow/instructions.ts:101`、`src/core/artifact-graph/instruction-loader.ts:392`），而 `root.path` 是 **store 目录**，OpenSpec **根本不会把指针仓的 `context`/`rules` 合并进去**。

指针仓（只有 `config.yaml`、无 `specs/` 与 `changes/`）里写入各字段的真实行为：

| 写在指针仓 `openspec/config.yaml` 里 | 真实运行时结果 | 源码证据 | 正确放法 |
|---|---|---|---|
| `store:` | ✅ **生效**（决定 root 与 shared/dedicated） | `src/core/root-selection.ts:555-585` | 就写在这里 |
| `lifecycle:` | 🛑 **Fail-Closed 报错**（`only points at store '<id>', so its lifecycle: block would be ignored`） | `src/core/lifecycle.ts:196` | 移进 store 的 `openspec/config.yaml` |
| `presets:` | 🛑 **Fail-Closed 报错**（`preset_link_invalid`，提示搬进 store） | `src/core/presets/project.ts:90-108` | 移进 store 的 `openspec/config.yaml` |
| `references:` | ⚠️ **运行时失效**，`openspec doctor` 专门回查指针仓并发出 `pointer_declarations_inert` 警告 | `src/commands/doctor.ts:89-102` | 移进 store 的 `openspec/config.yaml` |
| `context` / `rules` / `operations` / `schema` | ⚪ **静默忽略**（不报错也不合并，因为只读 store 的 config） | `instructions.ts:101`、`instruction-loader.ts:392` | 移进 store 的 `openspec/config.yaml` |

另外三条指针仓硬边界：
- **`openspec store register` 拒绝指针仓**：报 `store_root_pointer_declared`——指针仓不是 store。
- **`openspec init` 在指针仓只装 AI 工具集成**：必须从仓库根目录运行（子目录直接拒绝），原样保留 `config.yaml` 逐字节不变、不建 `specs/`/`changes/`，拒绝 `--language`。注意一个细微差别（`src/core/init.ts:230-232`）：`shared` 指针仓跑 `init` 会**先校验**目标 store 是否已注册且健康；而 `dedicated` 指针仓跑 `init` 会**跳过根解析**（因为绑定是之后按目录发生的）。
- **代码仓的编辑范围提示（`allowedEditRoots`）**：当你在声明了同一 `store:` 的指针仓里跑 `openspec status --change <name> --json`，`actionContext.allowedEditRoots` 会同时列出 `[代码仓根, store 根]`，提醒 Agent 业务代码改回本代码仓、规划改在 store 里。

---

## 根解析直觉版（精确状态机见 `05`）

有 store 之后，每条命令第一步“找 root”的骨架如下：

```text
1. 命令行显式给了 --store <id>？
   └─ 是 → ① 当前就在该 store 的某个 checkout 里？ → 用脚下这份
           ② 当前项目声明了同 id 的 dedicated 绑定？ → 用绑定的那份
           ③ 否则 → 查本机注册表
2. 没给 --store：往上找最近的合格 openspec/（有 specs/、changes/ 或 config 文件）
   ├─ 有 specs/ 或 changes/（planning shape） → 就是它（若同时写了 store:，仅警告并忽略）
   └─ 只有 config.yaml 且写了 store: → 指针仓（dedicated 走绑定，否则走注册表）
3. 都没有 → 看机器级 defaultStore（低优先级兜底）
4. 还没有 → 如果机器注册过 store，报错并列出候选（若 git origin 仓库名恰好命中某 store，只建议、绝不自动猜）；否则按命令决定隐式根或报错
```

---

## 常见失败与一个必须记住的危险洞

| 报错码 / 现象 | 含义 | 怎么修 |
|---|---|---|
| `unknown_store` / `no_registered_stores` | 本机注册表里没有这个 id | `git clone` 后 `openspec store register <path>` |
| `store_identity_mismatch` | 目录存在，但缺 `.openspec-store/store.yaml` 或 id 不符 | 检查路径是否指错了目录 |
| `unhealthy_store_root` | checkout 在，但内部 `openspec/` 不完整 | `openspec store doctor <id>` |
| `invalid_store_pointer` | `config.yaml` 里 `store:` 写坏（形态错、多余键、非法 `checkout`） | 按报错点名的字段修正 |
| `Declared in <file>: ` 前缀 | 项目声明了 store 但解析失败（不是“没用 OpenSpec”） | v2.4.0（#2365）起 router 会停下直接展示 fix，不再静默跳过 |

> ⚠️ **源码级真实暗坑**：`openspec store remove <id>` 会**连本地目录一起 `rm -rf`**。虽然 v1.13 补上了“目录内嵌套其他已注册 store 时拒绝删除”，但它**完全不检查有没有 `dedicated` 项目正通过绑定文件指向这个目录**（`src/core/store/operations.ts:986-1044`）。删除前务必先 `openspec store list` 看清路径，只想取消注册请用 `openspec store unregister <id>`。

---

**下一步**：[`03` presets —— 把配置搬出项目](./03-presets-把配置搬出项目.md)
