# 答案：config.yaml 怎么搞——先看你是谁

## 一句话

`openspec/config.yaml` 共支持 **10 个顶层字段**：`schema`、`context`（所有 artifact 的背景，也进入 Apply/Archive）、`rules`（按 artifact ID 的约束）、`operations`（`apply`/`archive` 的专属 guidance）、`lifecycle`（v2.3.0 生命周期动作与触发器，由 `src/core/lifecycle.ts` 严格解析）、`presets`（v2.4.0 可共享配置集引用，由 `src/core/presets/` 严格解析）、`references`（跨仓库 store 引用）、`store`（纯配置目录的默认 store 指针）、`githubCopilot`（`cloudAgent` 偏好）与 `skillsScope`（`project` | `global`，记录团队把 OpenSpec skills 留在项目仓还是放本机全局）。**v2.4.1（`d9dd5d39` `#2414`）起，`/openspec` 路由技能新增 `references/project-config.md` 专管编辑 `openspec/config.yaml`**；此外 OpenSpec 本身没有交互式收集一般 `context`/`rules`/`operations` 的向导（`openspec init` 只写最小 stub 或 `--language` 种子），所以**怎么搞取决于你是谁**——下面按读者类型分四条路。从“用别人的 config”到“借 agent 长 config”到“自己精通 config（提示层）”再到“重塑 schema（结构层）”，操作对象一层比一层深。

## 四条路：你是哪种读者？

![怎么把 config.yaml 写起来：四档读者递进阶梯图](figures/01-four-paths-ladder.svg)

先读对应的那条，不用都看。四条路是**操作对象的递进**——从拿来用，到借力生成，到亲手精修提示层，到改工作流结构层本身。

| 你是 | 去哪 |
|---|---|
| 普通人（不熟 SDD，想最小干预、撞墙再升级） | [`answer-beginner.md`](answer-beginner.md) |
| 能人（懂项目、会指挥 agent，非 SDD 专家） | [`answer-intermediate.md`](answer-intermediate.md) |
| 专家（SDD 熟手，spec-driven 内精通 config） | [`answer-expert.md`](answer-expert.md) |
| guru（spec-driven 不够用，要改 artifact / 依赖 / 模板） | [`answer-guru.md`](answer-guru.md) |

> 全部源码与文档引用集中在一个文件：[`sources.md`](sources.md)。
