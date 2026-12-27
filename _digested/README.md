# _digested — OpenSpec 源码消化

这个目录是对 OpenSpec 源码的**消化分析**：从 TypeScript 源码出发，理解机制、架构和设计意图。它不是用户指南——想学怎么用 OpenSpec 去 `_openspec_handbook/`。

> **当前源码基线**：本文档集以 OpenSpec `v2.4.2`（upstream/release tag `v2.4.2` = `f90c4279`）为准。版本演进和旧行为只记录在 [`_change_log/`](./_change_log/README.md)；正文中的机制结论描述当前 release。

### 版本约定

- **基线只写在这里**：各文件正文不再声明"本文适用/核验于某版本"。要升级基线，只改本 README 的「当前源码基线」一行。
- **正文与版本解耦**：正文用现在时描述当前行为。机制结论以本 README 的基线为准，不随文件内的版本号变化。
- **历史溯源保留但不可变**：`v1.11.0 起支持 X` 这类是历史事实，不随发版变化，可留在正文；它们**不需要**在升级时改动。
- **版本敏感文件**：若某文件整体只对特定版本范围有效，登记在下表，而不是写在文件里。
- **`/opsx:*` 的读法（v2.1.1 起）**：正文里出现的 `/opsx:propose` 这类写法，**默认指 1.x 的 command 文件形态**，用于解释历史或新旧对照。**当前唯一形态是 skill**：Claude Code 等工具里 `/openspec-propose`，Codex 里 `$openspec-propose`，也可以直接用自然语言让 agent 自己选。v2.0.0 起 command 文件不再生成（#2223）。凡以现在时描述「命令文件」的语句，都应写成「已移除 / 不再生成」。

| 文件 | 适用版本 |
|------|----------|
| `internal-spec-driven/07-config-yaml-上下文路由源码深挖.md` | config 注入边界自 v1.8.0 起未变 |
| `spec-driven-capability/` | capability 身份/discovery 模型自 v1.7.0 起未变 |
| `specs_truth/_research-*.md` | 日期化研究快照，固定在其标注的 release |
| `spec-driven-capability/_research-long-term-capability-governance.md` | 固定 v1.7.0 |

更准确地说，`_digested/` 面向已熟悉 SDD、AI Coding、CLI/agent 工程，但尚未建立 OpenSpec 概念体系的读者。这里先带你抓住 OpenSpec 的思想主轴，再进入源码机制——而不是把源码目录平铺成分类货架。

## 与同级目录的关系

| 目录 | 本质 | 受众 |
|------|------|------|
| **`_digested/`** | 源码消化，机制剖析 | 想彻底搞懂背后发生了什么的人 |
| `_openspec_handbook/` | 按工程成长五部曲组织的学习手册 | 想用好 OpenSpec 的开发者 |
| `_faq_on_digested/` | 跨消化材料的二次研究 | 我自己（产出者） |
| `_digested_v1.3/` | v1.3.0 时代的初代消化材料（已归档） | 历史参考 |

## 子目录

| 目录 | 聚焦 | 一句话 |
|------|------|--------|
| `system/` | 总体系统专题 | repo-local planning、tool delivery、agent runtime API 的整体模型（多仓部分已迁至 `multi-repo/`） |
| `multi-repo/` | 多仓主叙事 | 单仓模型的四条前提如何在多仓下断裂，store / presets / dedicated checkout 各自补偿哪一条，以及根解析的源码级语义 |
| `spec_cli/` | CLI 架构解读 | CLI 作为"本地运行时 API"的设计意图和命令 IO 模型 |
| `schema/` | schema 系统专题 | schema 概念、内置 schema 详解、自定义实战 |
| `spec-driven-capability/` | capability 规划与治理 | 把系统组织成可独立演化的行为合同切片，并解释 nested path、catalog 与长期演进 |
| `internal-spec-driven/` | 核心命令源码剖析 | spec-driven 下 explore/propose/apply/archive 的精确机制 |
| `workflows/` | 工作流模板逐篇剖析 | `src/core/templates/workflows/` 下全部 12 个工作流模板及 `/openspec` router 技能的拆解 |
| `mechanisms/` | 补充机制库 | store、tool delivery、spec model、workflow templates、CLI infra 等工程追问 |
| `specs_truth/` | 主 specs 源真相治理 | specs 怎么被 delta 构造、为什么会和代码失真、七种修法与问题→方法决策矩阵 |
| `_coverage/` | 覆盖矩阵 | 维护用索引，按源码、OpenSpec 自身 specs、测试目录追踪 digest 覆盖状态 |
| `_change_log/` | 上游同步记录 | 每次 upstream 版本同步的变更摘要 |

## 阅读路径

- **熟悉 SDD/AI Coding，但不熟 OpenSpec** → `system/00-map.md` → `system/07-OpenSpec-工程思想.md` → `system/08-对照常见-SDD-与-AI-Coding.md`
- **想先建立整体系统模型** → `system/`，从 `00-map.md` 开始
- **只想理解 CLI 设计** → `spec_cli/`，从 `00-map.md` 开始
- **想自定义工作流** → `schema/`，从 `00-map.md` 开始
- **想规划 capability、采用 nested path 或治理增长中的 specs** → `spec-driven-capability/`，从 `00-map.md` 开始
- **要在多仓下用 OpenSpec，或搞不清 store / preset / checkout 的区别** → `multi-repo/`，从 `00-map.md` 开始（这是多仓的唯一叙事主线）
- **想彻底搞懂每条命令** → `internal-spec-driven/`，从 `00-四条命令的共有机制.md` 开始
- **想逐篇读透工作流模板** → `workflows/`，从 `00-overview.md` 开始
- **读完主干后还有工程追问** → `mechanisms/`，从 `00-map.md` 开始
- **想搞清楚 specs 为什么和代码对不上、怎么修** → `specs_truth/`，从 `00-map.md` 开始
- **想检查源码覆盖缺口** → `_coverage/`。这是维护索引，不是新人阅读入口
- **想跟踪上游变更** → `_change_log/`

推荐主干顺序：

```text
system/
  → system/07 + system/08（概念桥梁）
  → schema/ 或 spec_cli/
  → internal-spec-driven/
  → mechanisms/（按问题跳读）
```

`_digested_v1.3/` 只作为历史覆盖清单和旧版思路参考；当前机制结论以 `_digested/` 内这些专题和当前源码为准。
