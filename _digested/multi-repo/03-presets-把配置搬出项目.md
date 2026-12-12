# 03 · presets：把配置搬出项目

> 补偿的是墙二：**十二个项目想用同一套规矩，却只能复制粘贴**。
>
> 一句话：preset 是一个**装着配置的 YAML**，collection 是**装着一堆 preset 的仓库**，项目用 `presets:` 声明自己 link 哪一个。它移动的是**配置**，和 store 移动的**规划**是两回事。

## 先分清它不解决的问题

初学者最容易有的误解：

| 误解 | 实际 |
|---|---|
| "preset 是 store 的一种配置" | 两者独立。单仓项目照样能 link preset |
| "link 了 preset，规划就共享了" | 不会。preset 只带 schema/context/rules/operations/lifecycle，不带 specs 和 changes |
| "preset 就是自定义 schema" | 不等价。schema 只是 preset 五个字段里的一个 |

一句话对照：

```text
store   → 规划文件（specs / changes）住在哪
preset  → 规划时用的那套规矩（schema / context / rules / operations / lifecycle）从哪来
```

## 概念：preset 与 collection

### preset 是什么

一个 preset 就是一个 YAML 文件，**格式和 `config.yaml` 相同**：

```yaml
# openspec-presets/presets/strict-tdd.yaml
schema: tdd                       # 必填
context: |
  所有面向用户的文案必须给出三种语言的版本
rules:
  proposal:
    - 必须写清楚 out of scope
  tasks:
    - 每个任务不超过 2 小时
operations:
  apply:
    guidance:
      - 测试摘要保持简洁
lifecycle:
  actions:
    security-review:
      instructions: |
        检查所有新增 API 端点是否都有权限校验
  triggers:
    - on: change.apply.before
      action: security-review
      mode: suggest
```

规则非常硬：

- **只有这五个键**：`schema`（必填）、`context`、`rules`、`operations`、`lifecycle`。
- **其他任何键都报错**，而且会点名字。包括 `store`、`references`、`githubCopilot`、`skillsScope`、`presets`（preset 不能 link preset），以及拼错的 `rule`。
- **值非法也报错**，不是警告。

最后一条值得停一下。`config.yaml` 对写错的东西是**宽容**的：不认识的字段忽略、非法的 `rules` 忽略并警告。`preset` 反过来，**严格 fail-closed**。

为什么同一个字段在两处待遇不同？因为后果不同：

- `config.yaml` 写坏了，坏的是**你自己**这个项目，你能立刻发现。
- `preset` 写坏了，坏的是**所有 link 它的项目**。如果宽容处理，一个团队的 `rules` 会从十二个项目的每个 change 上悄悄消失，而且没人知道。

## collection 是什么

```text
openspec-presets/                  ← preset collection
├── presets/
│   ├── strict-tdd.yaml
│   └── lightweight-tdd.yaml
└── schemas/
    └── tdd/
        ├── schema.yaml
        └── templates/
            ├── proposal.md
            └── tasks.md
```

- `presets/` 装 preset，**文件名就是 preset 名**（`strict-tdd.yaml` → `strict-tdd`），只认 `.yaml` 不认 `.yml`。
- `schemas/` 是可选的，只有当某个 preset 用了自定义 schema 时才需要。
- collection 可以是个 Git 仓库，也可以是你本地的一个普通文件夹（还在写的时候用）。

**schema 的解析只看两个地方**：先看 `collection/schemas/<name>/`，再看 OpenSpec 内置 schema。项目自己的 `openspec/schemas/` 和你机器上的用户级目录**都不参与**。

这条限制是刻意的，它换来两个好处：

1. **collection 可以用内置 schema 的名字重定义它**。你的 collection 里有个 `tdd`，内置的 `tdd` 将来怎么改都影响不到你。
2. **反过来，项目里任何地方都够不到 collection 的 schema**。`config.yaml` 的 `schema:` 和命令行的 `--schema` 都不行——只有"用了某 preset 的 change"才拿得到。否则一个 `openspec list` 就要去读一堆外部目录。

## 设计取舍：为什么这样而不是那样

### 只读，且由工具下载

对比 store：

| | store | preset collection |
|---|---|---|
| 性质 | 你要**编辑**的工作副本 | **只读**快照 |
| 谁来获取 | **你自己** clone + register | **OpenSpec 自己**下载 |
| 会联网吗 | 不会 | 会（仅当本地没有该 commit） |

逻辑很一致：**可写的交给用户决定，只读的交给工具自动做。** preset 下载到 `<globalDataDir>/presets/<repo名>-<URL哈希12位>/<sha>/`，一个 commit 一份副本，删掉随时可以重新下。

下载过程不碰你的仓库，也不碰你的 Git 配置：它用临时目录 + rename 保证原子性，不带锁（并发时后到者直接采用先到者的副本），并且**关掉一切交互**——`GIT_TERMINAL_PROMPT=0`、SSH `BatchMode`、禁用 askpass、只允许 `https` 和 `ssh` 协议、禁 hooks / submodule / LFS、2 分钟超时。URL 里带用户名或密码直接拒绝（token 可能以任意一种形式出现）。

### 钉 commit，不跟分支

repo 形态的链接**必须写完整 sha**（40 位 sha1 或 64 位 sha256）：

```yaml
presets:
  - repo: https://github.com/acme/openspec-presets
    sha: 3f9c2e1a7b5d4c0e9f8a1b2c3d4e5f6a7b8c9d0e
    use: [strict-tdd, lightweight-tdd]
```

因为**可复现**：今天能跑的构建，三个月后必须还是同一套规则。前移是显式动作（`openspec preset update`），不是自动漂移。

本地文件夹形态用 `path`，就地读取，不下载：

```yaml
  - path: ../../my-presets        # 相对 config.yaml 所在目录
    use: [experimental]
```

`path` 形式的代价是**只在这台机器有效**——所以它适合"还没定稿的草稿"，定稿后应该转成 repo 形式。

### 一个 change 最多一个 preset，且只记名字

change 的 `.openspec.yaml` 里写：

```yaml
preset: strict-tdd      # 而不是 schema: tdd
```

**只存 preset 名，不存 schema 名。** 因为 collection 会前移：如果同时存了 schema，collection 把 preset 的 schema 换掉之后，两个字段就打架了。

这也带来一个重要行为：**collection 前移会带着所有用它的 change 一起走。** 你今天在 `strict-tdd` 下写的 proposal，明天 collection 换了一版 schema，那个 change 的后续 artifact 就按新版走。这是有意为之——"用同一套规矩"本来就该是活的。

反过来，**link 一个 preset 不会影响已经在进行的 change**，只有 `preset update`（前移 collection）才会。

### 按目录定位 schema，而不是按名字

这是 v2.4.0 最深的一处结构性改动，也最能说明"多仓会渗透到代码里"。

在单仓世界里，schema 用一个名字就够了：`schema: tdd` → 去查 `tdd` 在哪。但有了 preset，同一个项目里两个 change 可能都用名为 `tdd` 的 schema——一个来自 preset collection，一个来自项目自己。

所以 v2.4.0 把 schema 从"一个名字"改成"**名字 + 目录**"：

```text
schema 的名字   → 给人看的
schema 的目录   → 实际读模板、建 DAG、解析 apply 指令用的
```

`instruction-loader`、`instructions`、`task-progress`、`nested-change`、`validator`、`change-metadata` 全部改成用目录；`task-progress` 的缓存键也从 schema 名改成了目录。**没有 preset 的 change 走原来的查找，结果一模一样**——这是这次改动能落地的关键。

![preset 与项目配置的合并结果](figures/03-presets-merge.svg)

## 现实：设置是怎么合并的

用了 preset 的 change，拿到的是 **preset 的设置 + 项目自己的设置**。逐字段规则：

| 字段 | 合并方式 | 谁在前 |
|---|---|---|
| `schema` | preset **覆盖**项目 | — |
| `context` | 两个**拼接**（各自 trim，空行分隔） | preset 在前，项目在后 |
| `rules` | 按 artifact ID **合并成数组** | preset 在前，项目在后 |
| `operations` | **只合并 `guidance`**，按 operation 分别拼 | preset 在前，项目在后 |
| `lifecycle` | `actions` 合并、`triggers` 拼接 | preset 在前 |
| `store` / `references` / `githubCopilot` / `skillsScope` | 原样来自项目（preset 不能设） | — |

`lifecycle` 有个特例：**同名 action 冲突直接报错，即使两边内容完全一样。** 理由和 preset 的严格读取一致——名字相同意味着语义相同，而"内容碰巧一样"是巧合，不是保证。报错会点名两个文件，让你改名或删一个。

冲突在哪报？

- `preset add` / `preset update`：操作时直接拒绝，不让你制造这个冲突。
- `instructions create|apply|archive --json`：返回 `lifecycleError`，**不阻断**（exit 0）。
- `validate --all`：作为一条 `config/lifecycle` 失败项报出。
- `lifecycle actions`：该 preset 显示为 error，其它照常列出。

## 三个命令

| 命令 | 干什么 | 关键语义 |
|---|---|---|
| `preset add <preset...> <repo-or-path>` | link preset | 所有检查通过**才**写 `config.yaml`；失败时配置一字不改 |
| `preset update [<repo>]` | 把 collection 前移到最新 commit | 只处理 repo 形态（`path` 不动）；会打印可贴进 PR 的 diff |
| `preset extract <preset> <path>` | 把当前项目的配置**搬成**一个 preset | 逐步回滚：失败时说"什么都没改" |

### `extract` 值得单独说

它是唯一一个"破坏性"操作，因为它要**搬东西**：

1. 把 `rules`、`operations`、`lifecycle` 和项目默认 schema **搬进** preset 文件。
2. **`context` 留在项目里**（`context` 通常是"这个项目特有的事实"，不该共享）。
3. 把正在用该 schema 的 change 改成 `preset: <name>`。
4. 最后才删除项目里的 schema 目录。

每一步都能撤销自己，失败时按**逆序**回滚：恢复 `config.yaml` 和所有 `.openspec.yaml` 的原文（原本不存在的就删掉）、删掉新建的 preset 和 schema 目录、删掉因此变空的目录。

极端情况下（回滚本身也失败）它会**保留新文件**，因为"留着"比"两边都没有"安全。此时报 `preset_extract_incomplete` 并告诉你保留了什么。

> 它**不覆盖进程被杀**。那种情况下不会丢文件（删除永远在复制之后），但重跑会因目标已存在而停下，需要人工收尾。

## 升级门控：这一条会咬人

CHANGELOG 里那句警告值得原样记住：

> **link preset 之前，项目里所有人（以及它的 CI）都必须先升级 OpenSpec。老版本会静默忽略链接，没有任何警告。**

具体到每个命令：

| 老 CLI 上的行为 | 后果 |
|---|---|
| `presets:` 这一段 | 静默忽略 |
| 有 `preset`、没有 `schema` 的 change 上跑 `status` / artifact instructions / apply instructions | 报 "Invalid metadata" 并停下 |
| `list` | 能列出，但看不到 preset |
| `archive` / 不带 `--strict` 的 `validate` | 只警告"未识别的键"，然后**不带 preset** 继续跑 |

最后一行最危险：它会**用错误的配置把活干完**。所以这不是"建议升级"，是**门槛**。

在新版本（当前代码）里这种降级已经不存在了：`archive` 和 `validate` 一样会先加载 preset，失败即停。

## 失败模式

| code | 含义 | 修法 |
|---|---|---|
| `preset_link_invalid` | `presets:` 结构/URL/sha/`use`/路径写错 | 按点名的字段改 |
| `preset_name_conflict` | 同一个 preset 名被 link 了两次（跨 collection） | 去掉一个，或改名 |
| `preset_collection_missing` | 该 commit 还没下载到本机 | 跑任意一条 OpenSpec 命令（会自动下载），或 `presets add` |
| `preset_not_linked` | change 用的 preset 没在 `config.yaml` 里 link | 补 link |
| `preset_invalid` | preset 文件本身不合规（未知字段、值非法、schema 找不到） | 按消息里的 preset 名和字段改 |
| `preset_lifecycle_conflict` | preset 与项目定义了同名 lifecycle action | 改名或删一个 |
| `preset_download_failed` | Git 不可用 / 超时 / 离线 / 写权限 | 看错误里的 reason |
| `preset_commit_missing` | 该 sha 在远端已不存在 | `openspec preset update` |

一个重要行为：**任一 link 不可用，所有会预装 preset 的命令都停**，包括 `openspec list`（于是 bulk archive 在开始前就停）。只有"单个 change 自身的问题"（它的 preset 没 link、它有 lifecycle 冲突）才只停那一个 change。

例外是 `preset add` / `preset update`：它们本来就用来修断链，所以不做预装，只下载自己需要的那一个。`openspec init` / `update` / `doctor` 也不预装。

---

**下一步**：[`04` dedicated checkout —— 并行的代价](./04-dedicated-checkout-并行的代价.md)
