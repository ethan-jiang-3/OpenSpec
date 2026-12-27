# 多仓 OpenSpec · 读法与全景图

> **写给谁看**：你已经很熟悉 AI Coding / AI Agent（Claude Code、Codex、Cursor、`CLAUDE.md`、`git worktree` 多 Agent 并行），只是对 OpenSpec 还不熟——尤其没搞懂它为什么在多仓库这件事上突然长出 `store`、`presets`、`dedicated checkout` 一大串概念。
>
> 这一系列按**三层递进**讲透这件事：**① 通俗共鸣 + 图解 → ② 背后的设计思路与演进 → ③ 硬核源码级拆解**。

## 30 秒进入状态：如果你还不熟 OpenSpec，先看这四行翻译

用你熟悉的 AI Coding 日常来映射 OpenSpec，就这四个最小概念（不需要先去啃完整个文档库）：

| OpenSpec 里的词 | 你可以先把它理解成 | 放在哪 |
|---|---|---|
| **`openspec/specs/`** | 系统的「活行为合同」（给 Agent 看的权威事实源，比散落的 README 更结构化） | 规划根目录下 |
| **`openspec/changes/<name>/`** | 一次需求改动的「工作区」（proposal、specs delta、design、tasks，做完 `archive` 合进 `specs/`） | 规划根目录下 |
| **`openspec/config.yaml`** | 项目的「Agent 规则与上下文入口」（类似结构化的 `CLAUDE.md` + 工作流配置：`schema` / `context` / `rules` / `operations` / `lifecycle`） | 规划根目录下 |
| **root（规划根）** | OpenSpec 每条 CLI 命令的第一步都是找「这次操作对着哪个 `openspec/`」——那个目录就是 **root** | 动态解析出来 |

在**单仓库**时代，这四件事毫无存在感：`openspec/` 就躺在代码旁边，跟代码同一个分支、同一次 commit、同一个 PR。

**多仓库真正引爆的，不是“仓库数量变多了”，而是单仓时代那套默认前提同时在三个方向断掉了。**

---

## 一图看懂全景：四个物理空间，三个正交机制

![多仓 OpenSpec 全景地图：四块物理空间、Git 归属与只读/可写边界](figures/00-multi-repo-landscape.svg)

先把最容易把人绕晕的误解拆掉：**`store`、`presets`、`dedicated checkout` 不是同一个功能的三个部件，它们回答的是三个完全不同的问题**，只是碰巧都发生在“多仓库 / 多项目 / 多 Agent”的日常里：

| # | 你在 AI Coding 里遇到的真实痛点 | 对应机制 | 它真正移动/解决的是 | 和另外两个的依赖 |
|---|---|---|---|---|
| **1** | 一个需求要改前端 + 后端两个仓，两个 Agent 各写半份规划立刻打架 | **`store`**（v1.5 起） | **规划文件（`specs/` + `changes/`）住在哪** | 基础层 |
| **2** | 12 个项目想共用同一套 `schema` / 评审规则 / 安全检查，不想靠复制粘贴 | **`presets`**（v2.4.0 新增） | **工作规矩（配置包）从哪来** | **完全独立**，单仓项目照样能用 |
| **3** | 开了两个 Claude Code / Codex 在两个 `git worktree` 里并行干活，却同时写同一份 store checkout | **`dedicated checkout`**（v2.4.0 新增） | **这个目录用哪一份本地 store 副本** | 必须叠在 `store` 之上 |

如果整系列只带走一句话，记住这句：

> **`store` 改变“根（root）在哪”，`presets` 改变“根里读到什么规矩”，`dedicated checkout` 改变“根指向哪一份本地副本”。**
>
> 以及贯穿全套设计的铁律：**可写的工作副本交给人（store / checkout，自己 Git clone & push），只读的规则快照交给工具（preset collection，OpenSpec 按 commit SHA 自动下载）。**

---

## 三层阅读路径（按需直达）

```text
第一层 · 通俗共鸣（建立直觉，不谈源码）
  ├─ 00 · 本篇（全景地图 + AI Coding 视角翻译）
  └─ 01 · 单仓模型的边界（为什么会疼：四条前提 × 三堵墙）

第二层 · 设计思想与演进（为什么长成这样，为什么不那样做）
  ├─ 02 · store：把规划搬出代码仓（三种 setup / store vs references / 指针仓真值表）
  ├─ 03 · presets：把配置搬出项目（严格 fail-closed / 钉 SHA / 合并规则 / 升级门控）
  ├─ 04 · dedicated checkout：并行的代价（绑定语义 / recovery: agent|user 自愈闭环）
  └─ 06 · 演进史：它为什么长成这样（v1.4→v2.4 四代演化 + 未实战诚实声明）

第三层 · 硬核源码与速查（精确到 src/ 行号、状态机与契约）
  ├─ 05 · 硬核：根解析、路由守卫与失败语义（完整调用链 + 全部错误码 + 源码地图）
  └─ appendix · 对象与命令速查（所有磁盘路径 / 字段 / CLI / 历史边界修复）
```

- **第一次接触 OpenSpec 多仓** → 顺着 `01 → 02 → 03 → 04 → 06 → 05` 读完，前四篇图文并茂就能建立完整心智模型。
- **已经决定落地，想直接看“实战方方面面怎么做”** → 配套实战问答见 [`_faq_on_digested/19_multi-repo-in-practice/`](../../_faq_on_digested/19_multi-repo-in-practice/answer.md)。
- **被某个报错码或配置不生效卡住了** → 先看 [`05`](./05-硬核-根解析与失败语义.md) 的排查清单，或看 [`02`](./02-store-把规划搬出代码仓.md) 的指针仓真值表。
- **只想查字段、路径和命令** → 直接翻 [`appendix`](./appendix-对象与命令速查.md)。

---

## 先把最容易混的六个词钉死

| 词 | 在这套体系里到底指什么 | 最常见的误会 |
|---|---|---|
| **store** | 一个独立的 Git 仓库，里面装着完整的 `openspec/`（`specs/` + `changes/` + `config.yaml`）和 `.openspec-store/store.yaml` | 误以为是“一堆仓库的集合”或“某种数据库” |
| **指针仓（pointer repo）** | 代码仓里的 `openspec/` **只有 `config.yaml`**（里面写 `store: <id>`），没有 `specs/` 和 `changes/` | 误以为它“承担一半规划”，往里写 `context`/`rules`/`presets` |
| **checkout** | store 仓库在磁盘上的**某一份 Git 工作副本**（一个具体目录） | 误以为是“分支”或“注册表条目” |
| **绑定（binding）** | 写在 `<repo>/openspec/.local/store-checkout.yaml` 里的一条本地记录：**这个项目目录**用**那份 checkout** | 误以为会进 Git 或全队共享 |
| **preset** | 一个严格校验的 YAML 文件，打包 `schema` + `context` + `rules` + `operations` + `lifecycle` | 误以为是旧版 `openspec config profile [preset]`（v2.4.0 已把后者改名为 `[name]`） |
| **preset collection** | 装着多个 `presets/*.yaml` 和可选 `schemas/` 的 Git 仓库或本地目录 | 误以为等于单个 preset |

> **关键分水岭**：能不能一眼分清眼前的 `openspec/` 是「**规划本体**（含 `specs/` 或 `changes/`）」还是「**纯指针**（只有 `config.yaml`）」，是看懂后面所有行为的第一把钥匙。

---

## 与仓库内其他资料的关系

跨仓原理已统一收口到本目录：

| 篇目 | 定位与现状 |
|---|---|
| `system/03-planning-home-与-store-模型.md` | 已迁出，仅保留兼容跳转表 |
| `mechanisms/01-store-模型与仓库协同.md` | 已迁出，仅保留兼容跳转表 |
| [`_faq_on_digested/19_multi-repo-in-practice/`](../../_faq_on_digested/19_multi-repo-in-practice/answer.md) | 实战落地方方面面的 FAQ（选型、Git 协同、多 Agent 并行、排错） |
| [`_openspec_handbook/32-规模化-多仓协作-store-presets-与并行-checkout.md`](../../_openspec_handbook/32-规模化-多仓协作-store-presets-与并行-checkout.md) | 用户手册侧的操作主章；底层机制口径以本系列为准 |

---

**下一步**：[`01` 单仓模型的边界](./01-单仓模型的边界.md) —— 用你每天都会撞上的三个 AI Coding 真实场景，看看单仓的四条隐含前提是怎么一条条断掉的。
