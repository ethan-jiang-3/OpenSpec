# 03 · presets：把配置搬出项目

> 补偿的是墙二：**十二个项目想共用同一套 AI 规矩，却只能靠复制粘贴、半年后全漂移**。
>
> 一句话类比：如果说 `store` 是在共享「文档/规划本身」，那 `presets` 就像共享一套 **按 commit SHA 锁死的团队 ESLint / Claude Plugin 配置包**——它移动的是**配置**，和 `store` 完全正交。

## 先把三个常见误解拆掉

| 容易有的误解 | 真实情况 |
|---|---|
| “preset 是 store 的配套配置” | **完全独立**。最普通的单仓项目照样可以直接 link preset |
| “link 了 preset，多个项目的规划就共享了” | **不会**。preset 只带 `schema` / `context` / `rules` / `operations` / `lifecycle`，不带 `specs/` 和 `changes/` |
| “preset 只是远程自定义 schema” | **不止**。schema 只是 preset 五个字段之一，它把团队规范、执行指导和生命周期钩子一起打包 |

```text
store   → 规划文件（specs / changes）住在哪
preset  → 规划时 Agent 遵守的那套规矩（schema / context / rules / operations / lifecycle）从哪来
```

二者可以组合：**store 仓库自己的 `openspec/config.yaml` 可以 link preset**（但指向该 store 的代码指针仓不可以，写进去会直接报错）。

---

## 概念：preset 与 preset collection

### 1. preset 文件：和 `config.yaml` 同格式，但严格 Fail-Closed

```yaml
# openspec-presets/presets/strict-tdd.yaml
schema: tdd                       # 必填：指向本 collection 里的 schema 或内置 schema
context: |
  所有面向用户的文案必须给出中英双语版本
rules:
  proposal:
    - 必须写清楚 out of scope
  tasks:
    - 每个任务不超过 2 小时
operations:
  apply:
    guidance:
      - 每次实现前先写失败测试，测试摘要保持简洁
lifecycle:
  actions:
    acme-security-review:         # 建议带团队前缀，避免与项目本地 action 撞名
      instructions: |
        检查所有新增 API 端点是否都有权限校验
  triggers:
    - on: change.apply.before
      action: acme-security-review
      mode: suggest
```

**硬契约**：
- **只允许这五个键**：`schema`（必填）、`context`、`rules`、`operations`、`lifecycle`。
- **其他任何键一律报错**（`preset_invalid`）：包括 `store`、`references`、`githubCopilot`、`skillsScope`、`presets`（禁止套娃：preset 不能再 link preset），以及拼错的 `rule`。
- **值类型非法也直接报错**，绝不降级警告。

> **设计思想：为什么同一批字段，在 `config.yaml` 里宽容，在 `preset` 里却严格 Fail-Closed？**
> 因为爆炸半径不同。项目本地 `config.yaml` 写错一个键，坏的只是你眼前这一个项目；而 `preset` 写错一个键，一旦宽容忽略，团队的某条安全规则会从 12 个项目的所有 change 里**悄悄蒸发**且无人察觉。

### 2. preset collection：装 preset 与自定义 schema 的仓库

```text
openspec-presets/                  ← preset collection（Git 仓库或本地目录）
├── presets/
│   ├── strict-tdd.yaml            ← 文件名即 preset 名（kebab-case，只认 .yaml 不认 .yml）
│   └── lightweight-tdd.yaml
└── schemas/                       ← 可选：仅当 preset 用到自定义 schema 时需要
    └── tdd/
        ├── schema.yaml
        └── templates/
            ├── proposal.md
            └── tasks.md
```

**schema 隔离边界**：当一个 change 使用该 collection 的 preset 时，它的 `schema:` **只查两个地方**——先查 `collection/schemas/<name>/`，再查 OpenSpec 内置 schema。项目本地 `openspec/schemas/` 和用户级 schema 目录**都不参与**。

这条隔离带来两个精妙的好处：
1. **防上游破坏**：你的 collection 可以放一个同名自定义 schema 覆盖内置行为，OpenSpec 升级不会意外改掉团队模板；
2. **不污染常规路径**：没有使用该 preset 的普通命令或 `--schema` 永远够不到 collection 里的 schema，避免每次 `openspec list` 都要去扫外部目录。

---

## 核心设计取舍：为什么长成这样

### 1. 只读快照 → 工具自动下载，且彻底锁死安全边界

对照 `store`（可写工作副本 → 用户自己 clone）：`preset collection` 是**只读的**，所以同事拉下你的代码仓后，跑下一条 OpenSpec 命令时工具会**自动下载**它（缓存到 `<globalDataDir>/presets/<repo名>-<URL哈希12位>/<sha>/`，删了随时重下）。

更重要的是它的**供应链与并发安全设计**（`src/core/presets/git.ts`、`download.ts`）：
- **零交互、禁执行**：强制 `GIT_TERMINAL_PROMPT=0`、SSH `BatchMode`、禁 askpass；**禁用 Git hooks、submodules 和 Git LFS**；单条 Git 命令 2 分钟超时（`GIT_TIME_LIMIT_MS = 120_000`）；
- **协议与凭证闸门**：只允许 `https://` 和 SSH URL，拒绝 `-` 开头（防参数注入），**URL 里带用户名或密码（`@` 前有内容）直接拒绝**（且报错信息刻意不回显 URL，防止泄露 token）；
- **无锁原子落盘**：先下到临时 `.tmp-` 目录 → 删掉 `.git`（变纯快照）→ `fs.rename` 原子移入目标 `<sha>` 目录。如果两个并发命令同时下同一个 SHA，后到者看到目标目录已存在就直接复用先到者的副本。

### 2. 钉死完整 Commit SHA，绝不跟分支

```yaml
# web-app/openspec/config.yaml
presets:
  - repo: https://github.com/acme/openspec-presets
    sha: 3f9c2e1a7b5d4c0e9f8a1b2c3d4e5f6a7b8c9d0e   # 必须完整 40 位 sha1 或 64 位 sha256
    use: [strict-tdd, lightweight-tdd]            # 列表第一个成为新 change 的默认 preset

  - path: ../../my-presets                        # 本地草稿：相对 config.yaml 目录，就地读取不下载
    use: [experimental]
```

- 为什么钉 SHA？为了**可复现与可审计**。规则前移必须是一次显式的 `openspec preset update` + PR review（尤其考虑到 preset 里能带 `auto` 模式的 `lifecycle` action，Agent 会不询问直接执行——**改 preset 等于改 Agent 的可执行指令**）。
- `path` 形态只适合本地试写草稿，团队共享前应推到 Git 仓并改用 `repo` + `sha`。

### 3. 一个 change 最多一个 preset，且 `.openspec.yaml` 只存名字

当你新建 change：
- `openspec new change add-login` → 默认选 `presets:` 列表里的**第一个**（即使 `config.yaml` 也写了 `schema:`）；
- `openspec new change add-login --preset lightweight-tdd` → 显式指定另一个已 link 的 preset；
- `openspec new change add-login --schema spec-driven` → 显式跳过 preset，只用项目自身配置。

它的 `.openspec.yaml` 只写 `preset: strict-tdd`，**不写 `schema:`**。原因很直接：当项目执行 `openspec preset update` 前移 collection 时，如果 preset 换了新版 schema，只存 preset 名就不会发生两字段打架——**所有正在进行的 change 会跟着 collection 一起平滑前移**。反过来，首次 `preset add` **不会**改动已经存在的旧 change。

### 4. 深层重构：schema 从“按名字寻址”改成“按目录寻址（`schemaDir`）”

单仓时代，全代码库只传 `schemaName` 就够了。但引入 preset 后，同一个项目里两个 change 可能都叫 `tdd`——一个来自 preset collection，一个来自项目本地 `openspec/schemas/tdd/`。

因此 v2.4.0 把核心管线（`instruction-loader`、`instructions`、`task-progress`、`nested-change`、`validator`、`change-metadata`）全部升级为携带**`schemaDir`**（名字给人看，目录给代码读模板/建 DAG/算缓存键）。没有 preset 的旧 change 走原来的三层查找，行为零回归。

---

## 配置怎么合并：preset 在前，项目在后

![preset 与项目配置如何合并成一个 change 实际读到的设置](figures/03-presets-merge.svg)

源码实现非常干净（`src/core/presets/settings.ts:10-42`）：

| 字段 | 合并规则 | 顺序 |
|---|---|---|
| `schema` | preset **覆盖**项目 | — |
| `context` | 各自 `trim()` 后用空行 `\n\n` **拼接** | preset 在前，项目在后 |
| `rules` | 按 artifact ID **合并数组** | preset 在前，项目在后 |
| `operations` | **只合并 `apply`/`archive` 下的 `guidance`** | preset 在前，项目在后 |
| `lifecycle` | `actions` 合并、`triggers` 拼接；**同名 action 直接报错（即使内容一字不差）** | preset 在前 |
| `store` / `references` / `githubCopilot` / `skillsScope` | 原样来自项目（preset 禁止声明） | — |

**为什么同名 lifecycle action 连内容相同都报错？** 因为“现在碰巧内容一样”不能保证未来语义不分裂。给 preset 的 action 加团队前缀（如 `acme-security-review`）是最省心的实践。不同命令对冲突的反应也不同：`preset add` / `update` 和 `validate --all` 直接失败阻断；`instructions create|apply|archive --json` 返回 `lifecycleError` 但不阻断 exit 0；`lifecycle actions` 将该 preset 标为 error 而照常列出其余项。

---

## 三个命令与 `extract` 的可回滚搬迁

| 命令 | 做什么 | 核心保证 |
|---|---|---|
| `openspec preset add <preset...> <repo-or-path>` | 链接 preset（支持一次多个） | 下载并跑完所有检查（含 lifecycle 同名校验）**才**改 `config.yaml`；失败一字不动 |
| `openspec preset update [<repo>]` | 把 `repo` 形态的 collection 前移到默认分支最新 commit | 不动 `path` 形态；因缓存已删 `.git`，内部用 `git diff --no-index` 对比新旧目录并打印可贴进 PR 的摘要 |
| `openspec preset extract <preset> <path>` | 把当前项目的配置抽离成一个 preset | **搬 `rules`、`operations`、`lifecycle` 和默认 schema；把 `context` 留在项目里**（项目专属背景不该共享）；自动把在用该 schema 的活跃 change 改成 `preset: <name>`；最后才删本地 schema 目录 |

`extract` 是唯一带搬迁副作用的命令，因此内置了**逐步逆序回滚**与**保注释文本替换**（`src/core/presets/edit-yaml.ts`，不丢失原有注释和未知字段）：中途任何一步失败，都会恢复 `config.yaml` 和 `.openspec.yaml` 原文、清理新建文件；极端情况连回滚都失败时，策略是**宁留勿删**（报 `preset_extract_incomplete`），绝不让你两边都丢。若进程在中途被强杀（`SIGKILL`），文件也不会丢（删除永远在复制之后）：只需看 `config.yaml` 是否已写入新 preset 链接——未写入则删掉新建的 preset/schema 目录重来，已写入则手工把剩余活跃 change 改成 `preset:` 并删旧本地 schema。

### 跨平台与技能侧三条易忽略边界（源码 / `design.md`）

1. **文件名大小写严格校验**：即使在大小写不敏感的 macOS / Windows 上，CLI 也会对照 `presets/` 目录的实际文件名做精确大小写匹配，避免本机能跑而 Linux CI 失败。
2. **`Explore` 的读写分界**：会话中读配置时，`/openspec-explore` 只读项目自身 `config.yaml` 的 `context`/`rules`。一旦确认要写规划文件，它改走 `openspec instructions`，此时会套用 linked preset 合并后的 `context`/`rules`。
3. **`Bulk Archive` 混批边界**：批量归档会读取其中一个 change 的输入供整批使用——如果同一批里混了不同 preset 的 change，整批会沿用那一个 change 的 preset `context` 与 `lifecycle` actions。
4. **坏 metadata 不再静默忽略**：`.openspec.yaml` 能看出写了 `preset` 但 YAML 损坏 → `preset_unreadable`。
5. **`preset add` 下载期间 config 被改** → `preset_config_changed`，重跑即可。
6. **`openspec/` 为符号链接**时，相对 folder link 仍按 config 文件所在目录解析回 collection。

---

## ⚠️ 不可绕过的硬门控：先全员升级，再 link preset

> **在项目里 link preset 之前，团队所有成员以及 CI 环境都必须先升级到 v2.4.0+。**

老版本 CLI 遇到新配置不会优雅拒绝，而是**静默降级**：

| 老版本 CLI 上的行为 | 危险后果 |
|---|---|
| `config.yaml` 里的 `presets:` 段 | **静默忽略，零警告** |
| 含 `preset:`、无 `schema:` 的 change 上跑 `status` / `instructions` | 报 `Invalid metadata` 停下 |
| `openspec list` | 能列出，但看不到 preset |
| `openspec archive` / 非严格 `openspec validate` | 只警告“未识别的键”，然后**不带 preset 把活干完** |

最后一行最危险：**它用错的规矩把归档跑完了还不报错**。v2.4.0+ 里所有依赖 preset 的命令都会先调用 `preparePresetsForRoot()` 预装校验，任一 link 断掉连 `openspec list` 都会在动手前直接停下（例外：`preset add` / `preset update` 用来修断链，以及 `init` / `update` / `doctor` 不做预装）。

完整的 `preset_*` 错误码速查表见 [`appendix`](./appendix-对象与命令速查.md#七错误码速查)。

---

**下一步**：[`04` dedicated checkout —— 并行的代价](./04-dedicated-checkout-并行的代价.md)
