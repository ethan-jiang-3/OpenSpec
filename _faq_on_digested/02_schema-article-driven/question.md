# 问题

OpenSpec 的 schema 系统能不能脱离代码实现，用来管理内容/文章生产流水线？如果可以，一个 article-driven schema 长什么样？需要避开哪些坑？

## 背景

阅读 `_digested/` 中关于 schema、change/apply/archive 的材料时产生的疑问 —— OpenSpec 的 artifact 管线看起来很通用（定义 artifact → 声明依赖 → apply 按序生成），但它到底是为代码实现设计的还是可以泛化到其他生产流程？

## 答案摘要

可以。本目录就是一个概念验证：定义了一套 `article-driven` schema，把 OpenSpec 的流水线套用在文章生产上：

- **7 个 artifact**（注意是 DAG，不是一条直线）：`brief` 同时分出 `outline` 与 `research`；两者都齐了才解锁 `tasks` 与 `draft`（这两个是**兄弟**）；然后 `draft → edit → publish`。`apply` 门槛是 `[tasks, draft]`，`tracks: tasks.md`
- **兼容策略**：沿用默认 `tasks.md` 文件名与 `apply.tracks: tasks.md`（OpenSpec 的 `list` / `status` / `archive` 均通过 `findTrackedTasksArtifact()` 读取 `schema.apply.tracks`，并非硬编码 `tasks.md`，沿用默认名只是少维护一处精确匹配），不做源码改动

详见 `answer.md`（综合回答）和 `schema-package/`（schema 定义 + 各阶段模板）。
