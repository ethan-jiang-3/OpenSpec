# OpenSpec 专题研究库（`_faq_on_digested`）

这里沉淀的是**跨源码、跨手册、直击真实工程难题的深度专题解答**（19 个专题，覆盖从安装启动、核心工作流、`config.yaml` 定制、漂移与上下文治理、到多仓实战与升级维护）。

> **三层资料怎么选？**
> - 想**快速学会用** → 先去 [`../_openspec_handbook/README.md`](../_openspec_handbook/README.md)（20 篇体系化教程，20 张图）
> - 卡在**某个具体工程难题 / 想一次看懂机制边界** → **留在当前目录**，从下面导航表直接进
> - 想**逐模块啃透 TypeScript 源码** → 去 [`../_digested/README.md`](../_digested/README.md)（源码机制剖析）
>
> **当前研究基线**：运行时行为一律以 [`../_digested/README.md`](../_digested/README.md) 声明的「当前源码基线」为准（SSOT，只有一处）。历史版本溯源（如 `v1.15.0 起`）作为演变事实保留，不代表现在仍需按旧版操作。

![OpenSpec 三层资料分工与 FAQ 五大主题域知识地图](figures/00-faq-knowledge-map.svg)

---

## 一、5 秒定位：你此刻遇到什么问题？

| 你现在的问题 / 场景 | 直达专题 | 建议先看 |
|---|---|---|
| 刚装完，不知道 `openspec` 命令怎么跑起来 / standalone 怎么选 | [`01` 安装与启动链路](01_openspec-executable/answer.md) | 两条路径对比图 |
| 要升级 CLI 或批量升级老项目，怕覆盖手工改过的技能 | [`16` 升级与迁移](16_upgrade-openspec-cli-and-projects/answer.md) | 两段式升级决策图 |
| `config.yaml` 顶级字段变多了，搞不清格式、严格/宽容和谁会读 | [`13/03` `config.yaml` 全字段参考](13_how_to_design_maintain_config_yaml/03-config-yaml-fields-reference.md) | 10 字段全景 + 路由矩阵 |
| 新手不知道怎么把 `config.yaml` 养起来，规则写在哪才生效 | [`08` 怎么上手写 config](08_config-yaml-growth/answer.md) → [`13` 设计与诊断](13_how_to_design_maintain_config_yaml/README.md) | 分人群 4 条路 |
| 归档前想确认 delta 没写错、实现没跑偏，不知道该跑哪个命令 | [`17` 审阅与校验工具面](17_review-and-validation-surface/answer.md) | 归档前速查图 |
| 主 `specs/` 和真实代码越来越对不上 | [`11` 防漂移闭环](11_keep-specs-aligned/answer.md) | 防漂移闭环图 |
| 项目 capability 太多，担心塞爆上下文，想迁成二级目录 | [`14` 上下文缩放](14_main_specs_context_scaling/answer.md) → [`15` 嵌套目录迁移](15_nested_capability_migration/answer.md) | 分级读取图 + 四阶段迁移图 |
| 担心规格堆积腐化、迭代方向越走越偏，想知道自带哪些硬闸门 | [`18` 上下文腐化与方向漂移](18_context-rot-and-direction-drift/answer.md) | 6 张硬/软能力边界图 |
| 多个仓库 + 多 Agent / `git worktree` 并行协作 | [`19` 多仓库实战全指南](19_multi-repo-in-practice/answer.md) | 选型决策树（27 问） |
| 想用 OpenSpec 管非代码流程（写文章 / AI Agent / 需求工程） | [`02` 文章生产](02_schema-article-driven/answer.md) · [`09` Agent 开发](09_schema-agent-dev/answer.md) · [`10` 需求工程](10_schema-requirement/answer.md) | 自定义 schema PoC |
| 想了解上游规划、高频坑点与社区常见争议 | [`12` 上游路线图与问题](12_upstream-roadmap-and-issues/answer.md) | 版本演进表 |

---

## 二、五大主题域全景索引（19 个专题）

> 类型标签：**`深挖`**（机制剖析） · **`实操`**（可直接照做的步骤/速查） · **`PoC`**（自定义 schema 概念验证） · **`运维`**（安装/升级/演进）

### 域 A · 核心工作流链路（Explore → Archive 全周期）

把一次 change 从模糊想法走到正式归档的 5 段式源码级拆解（配有 11 张流程/守卫 SVG）。

| # | 专题 | 类型 | 配图 | 一句话看点 |
|---|---|---|---|---|
| 03 | [`03_explore-to-propose-change/`](03_explore-to-propose-change/answer.md) | 深挖 | 3 SVG | Explore 如何依据意图、状态和代码决定要不要 propose、提一个还是多个 |
| 04 | [`04_propose-to-apply-ready/`](04_propose-to-apply-ready/answer.md) | 深挖 | 2 SVG | Propose 如何建 change、生成 artifact 并走到 apply-ready |
| 05 | [`05_iterate-to-apply-ready/`](05_iterate-to-apply-ready/answer.md) | 深挖 | 1 SVG | 产出的 artifacts 如何用 Explore 审视、对代码校验、补缺再审 |
| 06 | [`06_apply-ready-to-archive-ready/`](06_apply-ready-to-archive-ready/answer.md) | 深挖 | 2 SVG | `apply` 阶段如何读上下文、实施 tasks、更新进度并满足前置守卫 |
| 07 | [`07_archive-ready-to-archived/`](07_archive-ready-to-archived/answer.md) | 深挖 | 3 SVG | `archive` 如何校验、合并 delta 到主 specs、处理退役并移动目录 |

### 域 B · 配置与自定义 Schema（让 OpenSpec 贴合你的团队）

| # | 专题 | 类型 | 配图 | 一句话看点 |
|---|---|---|---|---|
| 08 | [`08_config-yaml-growth/`](08_config-yaml-growth/answer.md) | 实操 | 2 SVG | 按入门/中级/专家/架构师四档，讲清怎么逐步把 `config.yaml` 写起来 |
| 13 | [`13_how_to_design_maintain_config_yaml/`](13_how_to_design_maintain_config_yaml/README.md) | 实操 | 4 SVG | 基线选型、信息归位、症状诊断，及 [**`03` 全 10 字段规格与组合范本**](13_how_to_design_maintain_config_yaml/03-config-yaml-fields-reference.md) |
| 02 | [`02_schema-article-driven/`](02_schema-article-driven/answer.md) | PoC | 1 SVG | 不改源码，用 7-artifact 自定义 schema 跑通文章内容生产流水线 |
| 09 | [`09_schema-agent-dev/`](09_schema-agent-dev/answer.md) | PoC | 1 SVG | 沿用 `spec-driven` 骨架、仅改指令，服务 AI Agent 开发 |
| 10 | [`10_schema-requirement/`](10_schema-requirement/answer.md) | PoC | 1 SVG | 用 `proposal → specs → tasks` 承载 PRD 需求工程与打磨循环 |

### 域 C · 规模化、校验与长期治理（管得住大型项目）

| # | 专题 | 类型 | 配图 | 一句话看点 |
|---|---|---|---|---|
| 11 | [`11_keep-specs-aligned/`](11_keep-specs-aligned/answer.md) | 实操 | 1 SVG | 防止 main specs 与代码越走越远的日常习惯、漂移信号与四招修法 |
| 14 | [`14_main_specs_context_scaling/`](14_main_specs_context_scaling/answer.md) | 深挖 | 1 SVG | specs 堆积后怎么分级按需读取；OpenSpec 现有积木与尚缺的检索能力 |
| 15 | [`15_nested_capability_migration/`](15_nested_capability_migration/answer.md) | 实操 | 2 SVG | 把 flat capability 迁到嵌套二级目录的五阶段受控流程与 8 个大坑 |
| 17 | [`17_review-and-validation-surface/`](17_review-and-validation-surface/answer.md) | 实操 | 1 SVG | 归档前用 `show --diff` / `status --all` / `validate --report findings` 早抓失真 |
| 18 | [`18_context-rot-and-direction-drift/`](18_context-rot-and-direction-drift/answer.md) | 深挖 | 7 SVG | 区分硬能力（代码）与软能力（prompt），划清上下文腐化与方向漂移边界 |

### 域 D · 多仓协作实战

| # | 专题 | 类型 | 配图 | 一句话看点 |
|---|---|---|---|---|
| 19 | [`19_multi-repo-in-practice/`](19_multi-repo-in-practice/answer.md) | 实操 | 5 SVG | 27 问讲透 `store`、`presets`、`dedicated checkout`、`references`、`workset` 与真实暗坑 |

### 域 E · 安装、升级与生态演进

| # | 专题 | 类型 | 配图 | 一句话看点 |
|---|---|---|---|---|
| 01 | [`01_openspec-executable/`](01_openspec-executable/answer.md) | 运维 | 2 SVG | npm 全局 `bin` 链路与 standalone 单文件二进制的启动原理对比 |
| 16 | [`16_upgrade-openspec-cli-and-projects/`](16_upgrade-openspec-cli-and-projects/answer.md) | 运维 | 2 SVG | 两段式升级（CLI → 项目）、全局技能编辑保护、`releases/` 逐版变更档案 |
| 12 | [`12_upstream-roadmap-and-issues/`](12_upstream-roadmap-and-issues/answer.md) | 运维 | 1 SVG | 上游路线图、关键版本演进表（至 v2.4.2）、结构性局限与社区高频问题 |

---

## 三、维护与写作约定

1. **目录结构**：一个主题 = 一个 `NN_<slug>/` 子目录，保留编号不变以免破坏外部链接；`question.md` 写困惑，`answer.md` 给结论与导航。
2. **先讲人话，再摆源码**：顶部先给「一句话结论 + 30 秒速查表或总图」，源码路径与历史 PR 号后置或折叠进证据表，不把正文写成 changelog 堆叠。
3. **SSOT 原则**：基线版本只写在 [`../_digested/README.md`](../_digested/README.md)；`config.yaml` 10 字段全量规格只写在 [`13/03`](13_how_to_design_maintain_config_yaml/03-config-yaml-fields-reference.md)；其他篇只链接不复抄。
4. **引用与校验**：跨目录一律使用相对路径；新增 Markdown 或 SVG 后必须跑 `python3 _digested/_coverage/check-assertions.py` 确保 7 条断言全绿。
