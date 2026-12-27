# 问题

`openspec/config.yaml` 这个文件定义了项目背景（`context`）和各 artifact 的规则（`rules`）。熟悉 SDD 的人可以直接手动编辑它——他懂细节，知道该写什么、`rules` 的 key 该用哪个 artifact ID、`context` 该放什么不该放什么。

但**普通程序员不熟这些细节**。他怎么调整这个 config.yaml？是靠自然语言跟 agent 说一声让 agent 帮忙，还是 openspec 自己有什么辅助的工具？

更具体地说：

- `openspec init` 会不会交互式地引导我把 `context` 和 `rules` 填进去？`--language` 能替代到什么程度？
- 有没有 `openspec config` 之类的命令能加规则、改背景？
- 如果都没有，我让 AI agent（比如 Claude Code）帮我写行不行——openspec 有没有引导 agent 去做这件事？
- 一句话：对不懂细节的普通用户，config.yaml 到底怎么"自然地"长出来？

## 背景

关于 `openspec/config.yaml`，[`../13_how_to_design_maintain_config_yaml/`](../13_how_to_design_maintain_config_yaml/README.md) 已经系统梳理了 10 个顶层字段规格、信息归位模型、高杠杆 `context`/`rules` 写法、多行业项目范本以及诊断维护方法。

但还有一个很实际的问题尚未正面拆开：**不熟细节的普通程序员，第一步该怎么把 config.yaml 弄出来、之后怎么一点点长——有没有工具或 agent 帮他？**

这篇 FAQ 补这一层：现状到底有没有辅助（交互式命令？诊断命令？agent 引导？），如果没有，缺口在哪、最小改进是什么。

边界：不重复展开全 10 字段解析规格与行业设计范本（见 [`../13_how_to_design_maintain_config_yaml/`](../13_how_to_design_maintain_config_yaml/README.md)），专注回答"不同水平的用户怎么把 config.yaml 养起来"。
