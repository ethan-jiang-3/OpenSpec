# FAQ on Digested · 基于消化材料的二次研究

这个目录不是面向学习者的 FAQ（那些已经在 `_digested/` 各子目录的 FAQ 文件里了）。这里的每一个问题是我们在阅读消化材料、翻源码的过程中**自己产生的困惑**，答案需要跨越多个 `_digested/` 条目、甚至结合源码才能综合出来。

简单说：**一子目录 = 一个探究过的问题，答案是自己综合出来的，不是从某一份材料里直接抄的。**

> **当前研究基线**：涉及运行时行为的结论以 [`../_digested/README.md`](../_digested/README.md) 声明的「当前源码基线」为准（SSOT，只有一处）；旧版本仅用于变更史解释，不能替代当前源码验证。

### 版本约定

- **基线只写在这里**：各 `question.md`/`answer.md` 不再声明"本文以某版本为基线"或"核验于某版本"。升级基线只改本 README 一行。
- **正文与版本解耦**：正文描述当前行为，不标"本文适用版本"。
- **历史溯源保留但不可变**：`v1.11.0 起` / `v1.12.0 新增` 这类是历史事实，不随发版变化，可留在正文且升级时无需改动。
- 若某问题整体只对特定版本有效，登记在下表。

| 文件 | 适用版本 |
|------|----------|
| （暂无） | — |

## 和 `_digested/` 内置 FAQ 的区别

| | `_digested/` 内 FAQ | `_faq_on_digested/` |
|---|---|---|
| 读者 | 学习者 | 我自己（产出者） |
| 答案来源 | 单一消化材料的整理 | 跨多份消化材料 + 源码的综合推断 |
| 本质 | 文档的一部分 | 研究过程的归档 |

## 目录结构

```
_faq_on_digested/
├── README.md              # 你正在看的文件
├── <question-slug>/       # 一个问题 = 一个子目录
│   ├── question.md        # 问题描述 + 背景
│   └── answer.md          # 答案 / 分析 / 结论
```

子目录内自由组织，可以是 `question.md` + `answer.md` 两张，也可以合在一起，也可以带代码示例。关键是**引用来源要标注清楚**。

## 命名约定

子目录用英文 slug，简短描述问题主题，例如：

- `agent-vs-human-workflow/`
- `config-schema-boundary/`
- `openspec-vs-opsx-prefix/`

`NN_` 数字前缀按创建时间排序（01 最早），方便了解问题是按什么次序产生和探究的。

## 已有问题

- [`01_openspec-executable/`](01_openspec-executable/question.md) — `npm install -g @fission-ai/openspec` 之后，`openspec` 命令是怎么变成系统级可执行文件的；v1.15.0 起的 standalone 单文件（不需要 Node.js）走的是哪条路径。
- [`02_schema-article-driven/`](02_schema-article-driven/question.md) — OpenSpec 的 schema 系统能不能脱离代码实现，用来管理文章内容生产流水线？概念验证：定义一个 article-driven schema，不改源码。
- [`03_explore-to-propose-change/`](03_explore-to-propose-change/question.md) — Explore 如何基于用户意图、OpenSpec 状态和真实代码判断是否应该 propose change，以及应该 propose 一个还是多个。
- [`04_propose-to-apply-ready/`](04_propose-to-apply-ready/question.md) — Propose 动作出现后，OpenSpec 如何创建 change、生成 artifacts，并走到 mechanical apply-ready。
- [`05_iterate-to-apply-ready/`](05_iterate-to-apply-ready/question.md) — Propose 产出了 artifacts 但真的能拿来实施吗？最常见的做法：用 Explore 回头审视 artifacts → 拿真实代码校验 → 发现 gap → 更新 → 再审，直到真正可以 apply。
- [`06_apply-ready-to-archive-ready/`](06_apply-ready-to-archive-ready/question.md) — `/openspec-apply-change` 开始后，agent 如何读取上下文、实施 tasks、更新 checkbox，并走到可以 archive。
- [`07_archive-ready-to-archived/`](07_archive-ready-to-archived/question.md) — Implementation 已完成后，`openspec archive` 如何验证、合并 specs、移动 change，并收束到 archived。
- [`08_config-yaml-growth/`](08_config-yaml-growth/question.md) — 熟悉 SDD 的人能手动调 config.yaml，但普通程序员怎么搞？有没有交互式工具或 agent 辅助——还是现状就是个缺口？
- [`09_schema-agent-dev/`](09_schema-agent-dev/question.md) — OpenSpec 的 schema 能不能用来开发 AI Agent 本身？概念验证：和 spec-driven 同框架（proposal/specs/design/tasks），只改 instruction 内容，不改源码。
- [`10_schema-requirement/`](10_schema-requirement/question.md) — OpenSpec 的 schema 能不能做需求工程？用原生 `proposal → specs → tasks` 承载 PRD 流程，把反复沟通打磨编码进 instruction。
- [`11_keep-specs-aligned/`](11_keep-specs-aligned/question.md) — 怎么别让 main specs 和代码对不上：平时的习惯 / 怎么发现要修 / 最常见的几种修法。
- [`12_upstream-roadmap-and-issues/`](12_upstream-roadmap-and-issues/question.md) — 以 GitHub Issues/Discussions、官方文档、Release Notes 为源，归纳上游项目的 1) roadmap（已交付/近期/workspace 四阶段/context store），2) 最主要问题（结构性限制/高频 bug/迁移痛点），3) 社区最常见问题，并与我们在 `_digested/` 中的研究交叉对照。
- [`13_how_to_design_maintain_config_yaml/`](13_how_to_design_maintain_config_yaml/question.md) — 如何按下游运行时的 Flow owner 选择传统确定性、MD/Agent 控制或程序/Graph 控制的 config 初始基线，让 config.yaml 在正确阶段提供准确指导，并按生效 root、schema、instructions 与 artifacts 诊断“配置没有生效”。
- [`14_main_specs_context_scaling/`](14_main_specs_context_scaling/question.md) — archive 后主 specs 不断增长时，OpenSpec 现有的 capability 分片、按需读取与 external reference index 到底覆盖了什么；本仓库没有的 local spec discovery / retrieval 如何用 catalog、全局 context 内核与显式选择协议补上。
- [`15_nested_capability_migration/`](15_nested_capability_migration/question.md) — 项目 capability 太多（几十个 flat capability），如何从 flat 迁移到嵌套二级目录结构？完整操作指南：taxonomy 设计、受控 rebaseline 流程、active delta 处理、config.yaml 更新、catalog 建设、验证清单、迁移后纪律。
- [`16_upgrade-openspec-cli-and-projects/`](16_upgrade-openspec-cli-and-projects/question.md) — OpenSpec 整体怎么升级？升级完全局 CLI 之后，每个项目里还要做什么（`openspec update` 重投递 skills、迁移 `.codex`→`.agents`、按指纹清理早期版本生成的文件）？**v2.0.0 起命令文件不再生成、`delivery` 退役、Amazon Q 退役**；升级的**爆炸半径**是什么（会不会波及没用过 OpenSpec 的项目）？各安装方式的升级命令分别是什么？主干在 `answer.md`，**逐版本细节拆到 `releases/` 下 7 个文件**。
- [`17_review-and-validation-surface/`](17_review-and-validation-surface/question.md) — v1.11.0–v2.1.1 的审阅/校验工具面（`show --diff`、`status --all`、`validate --report findings`、advisory merge preflight、Purpose 占位符检测、parser 三修复、verify status 契约重写、verify 按输出路径发现工件 + REMOVED 读基线并收紧为精确规范化名称、`.openspec.yaml` 未知键与 `x-` 扩展键、delta unapplied 文本与超长 requirement 的 WARNING，v1.16 的三条收紧：scenario 缺 WHEN/THEN 为 WARNING、未识别 `## ... Requirements` 段为 ERROR 且 archive 拒绝、坏 `config.yaml` 让 `validate` 退出 1，以及 v2.1.1 的五处补齐：`#2265` MODIFIED >500 字符且比主 spec 基线更长时告警、`#2273` delta 顶部 YAML frontmatter 在 `--strict` 下豁免、`#2266` `retire_capabilities` 放行 `<` 开头的续行普通文本、`#2267` 新建主 spec `## Purpose` 后空行、`#2277` `openspec-archive-change` 写主 spec 前预检归档目标目录）各自解决什么？合起来能在 archive 前发现哪些 specs 失真，又没补上哪些？
- [`18_context-rot-and-direction-drift/`](18_context-rot-and-direction-drift/question.md) — **只认自带能力**的前提下，specs 堆积导致的「上下文腐化」与敏捷迭代导致的「方向漂移」分别有哪些预防机制、边界与缺口？引入硬能力（代码判定）vs 软能力（prompt 文字）的分界与证据分级（实测/代码/文档），排除上游仓库自身的项目管理约定、未落地提案、以及它维护自己源码的内部测试。含 6 张手写 SVG 图；正文拆为索引 + 5 章 + 附录。另加第 6 章（口径不同，标为外置，**且限定只用内置 schema、不 fork**，避免跟着 OpenSpec 升级维护自定义 schema）：方向不需要新 artifact，它就在 `proposal.md` 的 `## Why`/`## What Changes` 里而内置能力对其零检查；`config.yaml` 三个面全部是软能力；并可消费 `status --json` 用一个脚本同时补上「方向内容」与「新鲜度」两道硬闸门。
- [`19_multi-repo-in-practice/`](19_multi-repo-in-practice/question.md) — OpenSpec 多仓库到底怎么做？面向熟悉 AI Coding / AI Agent 但对 OpenSpec 多仓不熟的读者，系统回答 27 个实战问题（拆为总览 + 6 个专题 + 4 张手写 SVG 决策/时序/落地/数据流图）：① 选型决策（何时别上 store、Monorepo 判定、五类概念正交组合）；② `store` 建仓/入队/老仓迁移/跨仓 PR 与延迟 `archive` 节奏/指针仓五类字段真值表；③ `presets` 抽取（`extract` 保留 `context`）/私仓+CI+无网沙盒 Agent 预热/全员升级硬门控与退出路径；④ 多 Agent + `git worktree` 并行下的 `dedicated checkout`、`recovery: agent | user` 自愈闭环与删 worktree 防丢改动；⑤ 只读 `references:`（`context` + `instructions` 50KB `<referenced_stores>` 摘要）与 `workset`；⑥ 真实暗坑（含 `store remove` 不查 dedicated 绑定）、5 分钟排错口诀、OpenSpec 明确不负责的边界以及“源码铁证 vs 未实战推导”诚实声明。

## 引用规范

引用 `_digested/` 中的材料时使用相对路径：

```markdown
../_digested/spec_cli/01-human-facing-cli.md
../_openspec_handbook/10-中级-把核心概念真正串起来.md
```

引用源码时标注 commit hash，避免链接随时间失效。

## 一个子目录该长什么样

- **问题要明确** — 不是「OpenSpec 是怎么工作的」，而是「`openspec apply` 的 artifact 生成逻辑和 `openspec archive` 的恢复逻辑到底有什么不同？」
- **答案要综合** — 至少引用到 2 份不同的消化材料或 1 份消化材料 + 源码
- **不追求完备** — 回答自己当时的困惑就够了，不全覆盖，不是百科全书
