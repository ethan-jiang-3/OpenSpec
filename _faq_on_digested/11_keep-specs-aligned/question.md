# 问题

`openspec/specs/` 里的 main specs 号称是 source of truth、反映项目现状。但用着用着就发现它和真实代码对不上了——要么 spec 里还在说"有这个功能"，代码里早删了；要么代码里新上了一块能力，specs 里只字未提。这种失真会直接坑 coding agent：它把 specs 当事实，结果基于过时或残缺的前提去 propose change。

问题就三个，都是平时最常碰到的：

1. **平时该怎么养成习惯**，别让它一开始就对不上？
2. **怎么"感觉"到一个 main spec 需要修了**——出现什么信号？
3. **真要修的时候**，最常见的做法是什么？

不需要面面俱到，我自己平时照着做的那几条就够。

## 背景

主 specs 失真的根源在 OpenSpec 的核心数据模型上：

- 主 `specs/` 是 delta 经 `archive` 累加出来的，requirement 没有稳定 ID、身份是标题文本；**capability 身份是 `specs/` 下的相对 path**（支持嵌套，无独立 rename 操作）。
- `openspec validate` 是结构 linter，不跨文件对账业务源码；长期演进中一旦跳过归档、手改标题或遗留废弃 change，就会形成持续漂移。

边界：本篇只给**通俗、平时视角的日常习惯、漂移信号与最常见的四招修法**，不和 [`../07_archive-ready-to-archived/question.md`](../07_archive-ready-to-archived/question.md)（讲 archive 那一刻 delta 怎么并进 specs）、[`../17_review-and-validation-surface/question.md`](../17_review-and-validation-surface/question.md)（讲归档前审阅与校验工具面）或 [`../18_context-rot-and-direction-drift/question.md`](../18_context-rot-and-direction-drift/question.md)（讲硬/软能力边界）混为一谈。
