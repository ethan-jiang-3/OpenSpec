# 文档断言的机械校验台账

三套文档（`_digested/`、`_faq_on_digested/`、`_openspec_handbook/`）里有些断言**不需要人读**就能验伪：commit sha 是否存在、PR 编号是否对得上、版本归因是否落在正确的 tag、`文件:行号` 是否指到该行、相对链接是否可解析。这些错误肉眼极难发现（多为一位字符错位），但可以全量机械核对。

本文件记录校验口径、当前结果和复跑方法。它不是专题正文，是维护用索引。

## 为什么需要它

按目录逐轮审读能保证**深度**，但覆盖不了**横向传播的同一错误**。实测例子：

- 一个转录错误的 sha（`f2812f62`，真值 `f2812f6d`）散播在 4 个文件、3 个目录里，按目录审只会在遇到的那个目录里修掉。
- skill 名 `$openspec-propose-change` 在 handbook 修正后，`_digested` 里仍有 3 处残留——因为这两套是分开审的。

所以每轮打磨结束后，必须再跑一遍不设目录边界的全库扫描。

## 校验项与口径

> **v1.15.0 增量（2026-10-28）**：本轮新增/改写的 0013、FAQ、handbook 断言已抽查——`8e0288df`、`6d04a1b5`、`c794978f`、`5bc2cc04` 均有效，三套资料的相对链接 0 失效。
>
> **v1.17.0 增量（2026-11-20）**：本轮新增/改写的 0014、`_digested` 各页断言已抽查。commit sha 全部 `git cat-file -t` 命中：`579fcac5`、`8e0288df`、`1f8df1ec`、`1bcdf1b0`、`3312af47`、`3a34ea30`、`5f5914e7`、`72bf7600`、`7de2404`、`d9e1a28c`（10/10 有效）。PR 编号与提交主题配对核对：`#2213`、`#2079`、`#2207`、`#2127`、`#2131`、`#2133`、`#2205`、`#2204`、`#2206`、`#2172`、`#2159`、`#2223` 全部命中。**两个例外是预期的，不是错误**：`#2087` / `#2089` 是**关闭未合并**的 PR（内容折叠进 `#2213`，见 PR 正文 "Replaces #2087 and #2089 (closed, folded in here)"），因此没有对应提交主题；`#258` 是模板注释里的历史 issue 引用。下表仍是 v1.14.3 轮的全量基线数字；全库复跑留到下一轮统一扫描。
>
> **口径反转（v2.1.1 轮）**：上面那条「不得写已移除」是 **v1.17.0 轮**的口径，**已经作废**。v2.0.0 起 command 文件真的不再生成，所以现行口径相反：`_digested`、`_faq_on_digested`、handbook 里凡以现在时描述 command 文件，必须写「**已移除 / 不再生成**」；只有明确标注为历史溯源（「v1.17.0 起标记弃用」）的语句可以写「弃用」。
>
> **v2.1.1 增量与二轮全库精校（2026-11-21）**：对比区间为 `579fcac5`（v1.17.0）→ `0c737dc1`（v2.1.1），共 23 提交。继 [plan-13](./../_change_log/_plan-13-v2.1.1-full-sync.md) / [plan-14](./../_change_log/_plan-14-v2.1.1-doc-complete-sync.md) 首轮回填后，按 `v2.1.1` 真实源码对三套资料共 243 个 Markdown 与 24 个 SVG 做全量逐行核验，清零全部批量替换残留、跨目录断链、越界行号与过期实测数字。下表已刷新为全库实测值。
>
> **v2.4.0 增量（2026-12-13）**：对比区间 `1cd87c4e`（v2.3.0）→ `ba2f20bb`（v2.4.0），共 7 提交（含 `v2.4.0`；tag 后 `05124771` 为发版基建，不纳入）。本轮结构性改动最大的是**多仓叙事收口**：新增 `_digested/multi-repo/` 八篇、`system/03` 与 `mechanisms/01` 降为跳转、手册 24 章改名并扩写。断言口径新增三条可机械核验项，供下轮复跑：
>
> 1. **指针仓红线**：`src/core/lifecycle.ts:181-196` 与 `src/core/presets/project.ts:90-108` 必须仍对 pointer-only 仓库的 `lifecycle:` / `presets:` 抛错——这是「写在这里会被静默忽略所以我们直接拒绝」的两条断言出处。
> 2. **`--store` 三段顺序**：`src/core/root-selection.ts:667-695` 依次为「外层 checkout → `checkout: dedicated` 绑定 → 注册表」。若这段顺序变更，`multi-repo/05` 需同步更新（三套独立消化目录各自按源码校验，互不挂靠章号）。
> 3. **`recovery` 只在三个 dedicated 错误上**：`grep -c "recovery:" src/core/root-selection.ts` 应为 3；新增可恢复错误属于 #2393 的范围，届时同步 `multi-repo/04`。
>
> 本轮实测：`_digested`/`_faq_on_digested`/`_openspec_handbook` 相对链接 **0 断链**；`_digested` 126 篇 21785 行、`_faq` 109 篇 14694 行、handbook 20 篇 7819 行。下表 #1/#2/#3/#4 的计数是 v2.1.1 轮全量基线，尚未重跑，**不应视为本轮结论**。

> **v2.3.0 增量（2026-12-05）**：对比区间为 `0c737dc1`（v2.1.1）→ `1cd87c4e`（v2.3.0），共 23 提交（含 `v2.2.0`、`v2.3.0`）。继 [plan-15](./../_change_log/_plan-15-v2.3.0-full-sync.md) 完成源码同步与三套资料对齐、并将 `_plan-01`–`_plan-09` 统一两位数命名后，复跑全库 SHA 与相对链接/锚点校验：`无效 sha: 0`、`失效链接: 0`。

> **v2.4.2 增量与二次深校（2026-12-27）**：对比区间 `ba2f20bb`（v2.4.0）→ `4f28a56a`（tag `f90c4279`，v2.4.2），共 16 提交（跨 `v2.4.1` `28818247` / tag `2b93533c`）。本轮二次复核清掉了首轮漏执行项（`_coverage/`、`mechanisms/`、`system/`、`spec_cli/05`、`internal-spec-driven/01`、router SVG）、修正了 `explore.ts` 行数（**608→416 行**、`+60/−252`）、tag vs commit SHA 混用、config 只读快路径归因、`removed-skills` note 去重、以及跨版本存量漂移（`config.yaml` 顶层键统一 10 个、FAQ08/03 失效行号、FAQ14 旧基线引用）。新增三条可机械核验项：
>
> 1. **Skill 静态产物哈希**：`skills/openspec/SKILL.md` 的 `metadata.references` 应为 `0d38a532e6f8`；`skills/openspec-explore/SKILL.md` 当前应为 `4855701395ca`（v2.4.2 为 `ca4737a31c3c`）。v2.5.0 其余带 references 的技能哈希见 `check-assertions.py` 的 `KNOWN_NON_COMMIT`。
> 2. **config 只读依赖隔离**：`src/cli/commands/config.ts` 的 `path`/`list`/`get` 三个 action 必须只 `import('../../commands/config-read.js')`，`config-read.ts` 不得 import `config-schema.ts`。
> 3. **项目 scope 双向契约**：`src/core/init.ts` 的 `resolveSkillScope()` 必须含 `projectHasOwnSkills(projectPath) || keepsProjectSkills(projectPath)`；`removeProjectSkills()` 必须在删除任何项目文件之前先调用 `forgetProjectSkills()`。
>
> 同时 `check-assertions.py` 的 `#1` 现支持校验 **annotated tag 对象**（要求 `git cat-file -t <sha>^{commit}` 为 `commit`），`#2/#3` 同步跳过 `KNOWN_NON_COMMIT`。

| # | 断言类型 | 判定方法 | 当前 |
|---|---------|---------|------|
| 1 | commit / tag sha | 后引号内的 7–40 位十六进制，逐个 `git cat-file -t` 必须返回 `commit`（或 peel 到 `commit` 的 annotated `tag`） | 243 个唯一值，0 无效（排除 8 个合法例外，见下） |
| 2 | sha ↔ PR 配对 | 形如 `` `sha`（#NNNN） ``，`git log -1 --format=%s%n%b <sha>` 必须含该 PR | 33 组，0 不符 |
| 3 | 版本归因 | 形如 `` `sha`（vX.Y.Z） ``，`git tag --contains` 的**最小** tag 必须等于 X.Y.Z | 15 处，0 不符 |
| 4 | 行号锚点 | `` `(src\|schemas\|scripts\|test)/...:N` `` 的 N 不得超过文件行数 | 46 处，0 越界 |
| 5 | 相对链接 | 剥掉围栏代码块后匹配 markdown 链接语法，按文件所在目录解析，须存在 | 265 文件 / 841 条，0 失效 |
| 6 | 锚点 fragment | `#frag` 需存在于目标文件的标题 slug 集合中（slug = 小写、去标点、空格转 `-`） | 13 个，0 失效 |
| 7 | 代码围栏与 SVG | **只统计行首** ``` 的配对（正文里描述围栏的 ``` 不算）；`.svg` 通过 XML 解析 | 267 MD / 105 SVG，0 异常 |
| 8 | 跨目录隔离 | 三套独立消化目录（`_digested` / `_faq_on_digested` / `_openspec_handbook`）之间不得存在跨目录 Markdown 链接、跨目录图片嵌入，且正文（`.md` / `.svg`，排除历史台账 `_digested/_change_log/` 与 `_digested/_coverage/`）不得提及另外两个目录名 | 0 跨目录链接/嵌图，0 正文跨目录引用 |

**#1 的合法例外**（不是错误，别"修"）：

| 值 | 为什么不是 commit |
|---|---|
| `eac6a9f83d3b`、`e3c17f7c3bc4`、`0d38a532e6f8`、`ca4737a31c3c`、`4855701395ca`、`e49c6c064d54`、`8d7133c6fe3a`、`b6ce419c4a62`、`a5b313975c28`、`3205fb803703`、`1a73ae295515`、`43aa10857a1d` | `SKILL.md` frontmatter 里 `metadata.references` 的 SHA-256 前缀（router、explore 及 v2.5.0 其余带 references 的工作流技能），不是 Git 对象 |
| `6e62b5d5`、`db560a63`、`f2812f62`、`e7a951d` | 本节「历史修复记录」表里**故意保留的错误值**，真值分别是 `6e62b1d5` / `db560ae3` / `f2812f6d` / `e7a9512d` |

**本轮修复**（v2.4.0 轮，除新增内容外还清了 2 处存量缺陷）：

- `0011` 把 Windows EPERM/EXDEV 回退归因到了错误的提交 `ba0f5087`（该提交实际是 #1792 的 retirement 清理文案）；真正的回退提交是 `f2812f6d`，属 #1926、首发于 v1.13.2。
- `99-FAQ` 重编号后，`52` 指向的 `#q42-…` 锚点失效，已改为 `#q45-…`；另有 `11` 指向 ch26 的一个不存在锚点、`multi-repo` 两处指向 appendix 的短锚点，一并修正。

### 误判排除

扫描会命中大量**合法的历史引用**，不要当成错误：

- **已删除的路径**：`src/commands/context-store.ts`、`src/commands/initiative.ts` 在 v1.5.0 被 `a0decbe3` 删除，文档引用它们是在讲历史。
- **`docs-lab/` 下的路径**：如 `docs-lab/reference/schemas/spec-driven/index.md`，是合入的上游文档树，不是本仓库的 `schemas/`。
- **示例代码路径**：`src/orders/`、`src/auth/`、`src/routes/oauth.ts` 等是教学用的虚构项目，不对应本仓库。
- **范围端点**：台账写的 “hash 范围 `5956a8e` → `60f720c`” 中，端点通常晚于该版本 tag，文档会显式注明“不是 release 本身”。

## 复跑方法

八条断言已经固化成脚本，**不再手工贴命令**：

```bash
python3 _digested/_coverage/check-assertions.py
# 全绿输出 "8 条断言全部通过"，退出码 0；有异常时逐条打印并退出 1
```

脚本只依赖 `git` 与标准库，在任何 checkout 上都能跑。三条容易踩的实现细节写在脚本注释里，这里重述：

| 细节 | 为什么 |
|---|---|
| #1 豁免 8 个值 | 四个是 `metadata.references` 的 SHA-256 前缀，四个是本文件「历史修复记录」里**故意保留的错误值** |
| #7 只数**行首** ``` | 正文里描述围栏的写法（如 `` ` ``` ` ``）会被朴素计数误判成不配平——本轮就误判过 2 个文件 |
| #6 slug 规则：小写、去标点、空格转 `-`、保留 CJK | 与 GitHub 的锚点算法对齐；中文标题的锚点很容易写错 |

### 本轮（v2.4.0）的复跑结论

255 个 Markdown / 61 个 SVG 全量跑完，**7 条全过**：sha 218 个、sha↔PR 33 组、版本归因 12 处、行号锚点 36 处、相对链接 812 条、锚点 12 个、围栏与 SVG — 全部 0 异常。

顺带清掉 2 处存量缺陷：`0011` 的一处版本归因错误（见下）、以及 4 个失效锚点（`52`→`99-FAQ` 重编号后未跟上、`11`→ch26 的不存在锚点、`multi-repo` 两处短锚点）。

## 历史修复记录

| 轮次 | 修掉 | 提交 |
|------|------|------|
| 0012 收尾 | 5 个转录错误的 sha（跨 7 文件 4 目录）、`$openspec-propose-change` 残留 3 处、虚构子命令 `workset save` | `e5f66e0f`、`10c62a4e` |
| 0015 二轮全库精校 | 批量替换导致的 `/opsx:*`→`/openspec-*` 反义污染与步骤重编号误伤（`第 50..54 步` / `00–26 / 50–19`）、`0015` 漏记第 9 组修复 `#2266`、`#2265` 增长判据误译、`10_schema-requirement` 占用 `specs/` 导致 `validate` 硬败、`53-实战` 4 份 delta spec 误用 `## Requirements`、`18_` 过期 `v1.17.0` 实测数字与缺失 CLI/config 字段、`_coverage/*` 14 个源文件与 7 个 capability 缺口、`_runbook/upgrade-all.sh` 非交互挂起与 `--clean` 指纹误删风险；另为 `_digested/` 全部 8 个核心子目录补齐 `figures/*.svg`（新增 18 张架构/流转 SVG，总计 42 张） | `a316b45c` + 图解提交 |

已知的 sha 更正对照：

| 文档原值 | 真值 | PR | 备注 |
|---------|------|----|------|
| `6e62b5d5` | `6e62b1d5` | #1806 | 拒绝畸形 RENAMED 对 |
| `db560a63` | `db560ae3` | #1858 | 拒绝无正文 scenario header |
| `f2812f62` | `f2812f6d` | #1926 | Windows EPERM 复制；同时引入 `deepestExistingAncestor`（回滚剪裁） |
| `e7a951d` | `e7a9512d` | #1994 | apply 任务源定位 |

## 升级版本时的用法

1. 先按目录逐个打磨（事实核验 → 修正 → 链接校验 → 提交）。
2. 每轮结束跑上面的全库扫描；**新增的 sha/PR/版本断言必须全绿**。
3. 有新发现就追加到「历史修复记录」，并把复跑脚本里新增的判定类型补进「校验项与口径」表。

### 补做部分（同日收尾）

- **配图**：`_digested/multi-repo/figures/` 新增 5 张（三堵墙、三种项目形态、presets 合并、dedicated 绑定、根解析顺序）；`_openspec_handbook/figures/24-three-setups.svg` 复用其中一张。手册图解索引从 13 张更新为 14 张。
- **存量图修正**：`internal-spec-driven/figures/06-config-routing.svg` 由「八大字段」扩为九行（补 presets），标题/desc/分组标题同步；`_openspec_handbook/figures/23-config-injection-map.svg` 加了一条 v2.4.0 注记（presets 不新增消费端，只改变来源），画布高度相应加 48px。
- **runbook**：`_runbook-machine-upgrade.md` 新增「如果哪天要用 presets：先升级，再 link」一节，写清老 CLI 的三种降级表现与 `asks` 用法。
- **口径统一**：`config.yaml` 顶层键的计数在 `_digested` 与 `_openspec_handbook` 曾各算各的（前者不含 lifecycle、后者不含 presets）。现统一为**共十个顶层键**，`lifecycle` 与 `presets` 都由独立严格读取器处理。
