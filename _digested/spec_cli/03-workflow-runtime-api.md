# Workflow Runtime API

这是整套 CLI 里最关键的一层。这里专门讲几个 workflow 命令背后的核心思想。

## 总体认识

workflow 命令不是围绕“文本文件操作”设计的，而是围绕“change 生命周期推进”设计的。

它们背后统一处理的是几个运行时对象：

- schema
- artifact graph
- completed set
- change context
- apply phase config
- archive operation config

其中最重要的逻辑是：

1. 用 schema 声明 artifact、依赖、输出路径、模板和 apply 配置。
2. 用 graph 把 artifact 关系组织起来。
3. 用文件存在性检测当前 change 已经完成了哪些 artifact。
4. 把这些状态编译成 status 或 instructions，供人和 AI 决策。

## 1. `openspec new change`

> **两个容易漏的输入**：`--schema <name>` 决定用哪个 schema（并把它写进该 change 的 `.openspec.yaml` 钉住）；`--goal <text>` 把一句目标直接写进 `.openspec.yaml` 的 `goal` 字段，不必手改文件：
>
> ```bash
> openspec new change add-csv-export --goal "让用户能导出订单 CSV"
> # → .openspec.yaml: schema: spec-driven / created: <date> / goal: 让用户能导出订单 CSV
> ```

### 本质想干什么

把一个抽象的“我要开始做这件变更”转成一个具体的 change 实例目录。

### 输入

- change 名称。
- 可选 schema 名称。
- 可选简短描述。
- 项目根目录。

### 输出

- `openspec/changes/<name>/` 目录。
- change metadata，供后续自动检测 schema。
- 当前命令实现里，如果传入描述参数，会额外写入 `README.md`。

### 它影响什么

- 它创建了一个新的运行实例。
- 从这之后，`status`、`instructions`、`apply` 都有了上下文载体。
- 没有 change 目录，workflow 只能停留在抽象层。

### 它不负责什么

- 不负责生成 proposal/spec/design/tasks 内容。
- 不负责判断下一步该做什么。

### 它的系统意义

`new change` 的意义不是“建个文件夹”，而是“为一个 schema 驱动的生命周期实例化上下文”。

## 2. `openspec status`

### 本质想干什么

把一个 change 当前在 artifact 生命周期里的位置解释成状态图，而不是让用户自己读目录猜。

### 输入

- `changeName` —— **CLI 上是必填的**：`--change <name>`，或用 `--all` 一次性要全部活跃 change 的状态。两者互斥。项目里有 ≥1 个活跃 change 时，裸跑 `openspec status --json` 会以退出码 1 失败：`Missing required option --change (or --all for every active change). Available changes:`；只有**零**活跃 change 时它才返回 `{"changes": []}`。所以"空项目里试通了"不等于写法对。
- 可选 `schema`
- project root
- schema 中声明的 artifacts
- change 目录中当前已经存在的输出文件

### 内部处理

它背后大体做四件事：

1. 校验 change 是否存在。
2. 解析 schema，构建 `ArtifactGraph`。
3. 通过输出文件存在性检测 completed artifacts。
4. 把 graph + completed set 格式化成状态对象。

### 输出

文本模式下，人看到的是：

- `Change: <name>` / `Schema: <schema>`
- `Warning: <...>`（每个 status warning 一行，可能 0 到多行）
- `Change root: <path>`（只在状态对象带 `changeRoot` 时打印）
- `Progress: n/m artifacts complete`（有 skipped 时附 ` (k skipped)`）
- 每个 artifact 的状态行
- 哪些 artifact 被哪些依赖阻塞

文本模式结尾（v1.13.1 起）在条件满足时多一行 **`Next: <command>`**——把「下一步该跑哪条命令」直接写出来，恢复搁置的 change 不再需要背工作流。**注意它不是无条件出现**：只有存在 `nextStep`（有 `ready` 的 artifact）时才打印；若全部 planning artifact 已完成，则先打印 `All planning artifacts complete!`。该行仅存在于 text 输出，`--json` 的 envelope 不变。

JSON 模式下，本质上输出的是一个结构化 `ChangeStatus`。v1.8.0 起，`ChangeStatus` 同时携带 **`isPlanningComplete`**（所有非 skipped planning artifact 都存在；skipped artifact 视为已满足而不必写出）与兼容别名 **`isComplete`**；状态文案也不再在 change 实现前就暗示"已完成"。语义见 `src/core/artifact-graph/instruction-loader.ts` 的 `ChangeStatus` 类型。

JSON 还携带 **`actionContext`**。v1.14.0 起，当 root 是 store 时，`actionContext.allowedEditRoots` 会把声明该 store 的当前路径项目一并列入（能确定 implementation root 时两者都在列表里）——store-only 场景的 apply 不再被 edit scope 卡住；`constraints` 文案同时要求 agent 编辑其他仓库前先问用户。

### 状态语义

最关键的不是 done 数量，而是 artifact 状态分类：

- `done`: 输出已存在。
- `ready`: 依赖已满足，可以开始创建。
- `blocked`: 依赖未满足，暂时不应创建。
- `skipped`: change metadata 里 `skip_specs: true` 时，**`generates` 路径落在 `specs/` 下的 artifact**（按路径前缀判定，**不是按 artifact id 叫 `specs`**）被显式跳过。该标记只适用于没有 spec-level 行为变化的 change，且不得与任何非隐藏 delta spec 文件共存（validate 会报错，`validation/constants.ts:39`）。

`skip_specs` 有两种来源：作者为纯重构/工具/文档 change 手工声明；或 v1.10.0 在 `new change` 解析到一个不产生 specs artifact 的 schema 时自动写入。后者的判定就是「该 schema 没有任何 artifact 的 `generates` 落在 `specs/` 下」（`change-utils.ts:171-173`），`isSpecsArtifactPath()` 本身容得下 `./specs/`、`specs/` 与 Windows 分隔符——**并没有一个单独的"归一化"步骤**；两种来源进入 status 后的 `skipped` 语义相同。

### 它影响谁

- 人类用户会据此决定下一步该写 proposal、spec、design 还是 tasks。
- 宿主 workflow 会据此决定下一步该推进哪个 artifact（例如技能 `openspec-continue-change`；Claude Code 按 `/openspec-continue-change`，Codex 按 `$openspec-continue-change`）。
- apply 阶段的入口判断也依赖这个状态背景。

### 它帮助什么

- 避免 out-of-order 乱写 artifact。
- 让 workflow 具有确定的推进顺序。
- 把“目录现状”翻译成“流程状态”。

### 核心思想

`status` 不是做展示，它是在做“状态投影”：

把文件系统里的事实投影为工作流层的 readiness / blockedness。

## 3. `openspec instructions <artifact>`

### 本质想干什么

为一个具体 artifact 编译出一份 AI 可执行说明包。

### 输入

- `changeName` —— **CLI 上是必填的**：`--change <name>`。即使仓库里只有一个 change 也不会自动推断，不传直接以退出码 1 失败。文本模式渲染为 `✖ Error: Missing required option --change. Available changes:`（换行后跟候选列表）；`--json` 时同一句话在 `status[].message` 里（`code: "change_error"`），没有 `✖ ` 前缀。
- `artifactId`
- 可选 schema
- schema 里的 artifact 定义
- template 文件
- 已完成 artifacts
- 项目 config 中的 context 与 rules

### 内部处理

它内部主要做这些事情：

1. 加载 change context。
2. 在 graph 中找到目标 artifact。
3. 读取 artifact 对应 template。
4. 计算依赖列表及其完成状态。
5. 计算当前 artifact 完成后会解锁哪些 artifact。
6. 读取项目 config 里的公共 context 和该 artifact 对应 rules。
7. 拼装成 `ArtifactInstructions`。

### 输出包含什么

- artifact 基础身份信息
- 输出路径
- artifact 描述与 instruction
- project context
- artifact rules
- dependencies
- template 内容
- unlocks

文本输出采用了标签化结构，例如：

- `<artifact>`
- `<warning>`
- `<task>`
- `<project_context>`
- `<rules>`
- `<dependencies>`
- `<output>`
- `<instruction>`
- `<template>`
- `<unlocks>`

### 它影响谁

- 直接影响 AI 如何生成 proposal/spec/design/tasks。
- 也影响人工撰写时的结构和边界。

### 它帮助什么

- 把“文档模板 + 依赖上下文 + 项目规则”一次性打包。
- 降低 AI 自己到处读文件、猜顺序、猜格式的需要。

### 它不做什么

- 它不直接写文件。
- 它不负责验证最终内容是否合规。

### 核心思想

`instructions <artifact>` 不是查看器，而是编译器。

它把零散的 workflow 资源编译成一个“单步执行包”。

## 4. `openspec instructions apply`

### 本质想干什么

把文档阶段的产物编译成实施阶段的工作单，并判断当前能否进入 apply。

### 输入

- `changeName`
- schema.apply 配置
- required artifacts
- tracking file 路径
- 当前已存在的 artifact 输出文件
- tasks 文件内容
- project `context` 和 `operations.apply.guidance`

### 内部处理

它主要做七件事：

1. 读取 schema 的 apply 配置，以及 operation 层的 `context` / `operations.apply.guidance`。
2. 确认 apply 前置要求需要哪些 artifacts。
3. 检查这些 prerequisite artifacts 是否已经产生输出。
4. 收集所有现存 artifact 输出文件作为 context files。
5. 如果配置了 tracking file，则解析 tasks 内容和完成状态（计数器为 `src/utils/task-progress.ts` 的 `parseTaskLines` / `parseLocatedTaskLines`，与 `list`/`view`/`validate --archived`/archive 共享；v1.13.1 起认所有 CommonMark 列表标记——`+` 与有序标记 `1. [ ]`、`1) [ ]` 与 `-`/`*` 同等计数，未识别的标记算未完成）。v1.14.0 起，解析出的每个任务项还带 `sourcePath` 与 1-based `line`——但注意 `LocatedTask`/`parseLocatedTasks` **不在** `task-progress.ts` 里，而是 apply instruction 构造器的本地实现（`src/commands/workflow/instructions.ts:358`/`:364`），它内部调用 `parseLocatedTaskLines` 附加 `sourcePath`，不改任务解析本身。当前 skill 不再靠 `sourcePath`/`line` 勾选，而是读 `trackingFiles` 并在任务文件里勾选；`tasks[]` 本 major 仍返回但已 deprecated。
6. v1.13.0 起，change 无任何 spec delta 时在结果中附带警告（写 specs 或 `skip_specs: true`），text 与 `--json` 均有。
7. 归纳当前 apply state，并给出 instruction。

### 输出包含什么

JSON 是 `{ ...instructions, root }`（`instructions.ts:759`），`instructions` 里固定带：

- `changeName` / `changeDir` / `schemaName`
- `contextFiles`
- `progress`（`{ total, complete, remaining }`）
- `trackingFiles`（已存在的任务文件绝对路径；读不到的仍列入）
- `tasks`（v1.14.0 起每项含 `sourcePath` 与 1-based `line`；**deprecated**，下一 major 删除）
- `taskTrackingConfigured`（schema 是否配了 tracking file）
- `state`
- `instruction`

条件出现的字段：

- `missingArtifacts` —— `apply.requires` 里仍缺的那些（**就是阻塞门**）
- `missingPrerequisites` —— 按 build order 展开的**传递闭包**，通常比 `missingArtifacts` 长，只用于诊断提示
- `unavailableTrackingFiles` —— 配了却读不出来的 tracking 文件
- `warnings` / `references`
- `context` / `operationGuidance` —— 来自 config 的 operation 层输入
- `lifecycle` / `lifecycleError` —— v2.3.0 起附加的 `change.apply.{before,completed}` 动作或配置校验错误（仅首次进入时消费，任务循环中的重读忽略）

### 典型状态

#### `blocked`

触发条件可能有：

共有四条触发路径（`instructions.ts:634-664`）：

- apply 依赖的 artifacts 还没生成（`missingArtifacts` 非空）。
- schema 要求 tracking file 存在，但文件还不存在。
- tracking file 存在但**读不出来**，且解析不到任何任务 → instruction 为 `No readable task descriptions are available.`
- tracking file 存在可读，但里面没有可解析的任务项。

意义：

- 现在不能进入代码实施，应该先补前置文档或任务清单。

#### `ready`

触发条件：

- 必需 artifacts 已齐备。
- 如果需要 tracking file，则也已存在并含有任务，或者 schema 根本不要求 tracking file。

`ready` 的 `instruction` 有两套默认文案，且都**优先采用 schema 里配置的 `apply.instruction`**：

| 情形 | schema 未配置时的默认文案 |
|---|---|
| schema 不要求 tracking file | `All required artifacts complete. Proceed with implementation.` |
| 有 tracking file 且还有未完成任务 | `Read context files, work through pending tasks, mark complete as you go.` … |

意义：

- 可以开始基于上下文文件实施改动。

#### `all_done`

触发条件：

- tracking file 中任务全部完成。

意义：

- apply 阶段已经完成，下一步更接近验证和 archive。

### 它影响谁

- `openspec-apply-change` 技能（1.x 写作 `/opsx:apply`）直接依赖这个命令来决定要不要开始编码。
- AI 会根据 `contextFiles` 决定要先读哪些文档。
- 人也能据此理解“为什么 apply 被拦住了”。

### 它帮助什么

- 在文档产物与代码实施之间建立桥梁。
- 防止在缺少 proposal/spec/design/tasks 的情况下直接进入实现。
- 提供一致的 apply 阶段入口检查。

### 核心思想

`instructions apply` 不是“去执行 apply”，而是“编译 apply 的前置条件与实施上下文”。

## 5. `openspec instructions archive` 与 `openspec instructions create`

- `openspec instructions archive`（v1.7.0 新增）遵循“编译而非执行”的边界：它读取当前 change、解析项目 `context`、`operations.archive.guidance` 以及 v2.3.0 起的 `lifecycle`（`change.archive.{before,completed}`）/ `lifecycleError`，交给宿主。它不调用 `archive()`、不写 main specs、也不移动 change。执行动作分别由 CLI `openspec archive <name>`（确定性合并与移动，当前处于维护模式）或宿主 `openspec-archive-change` 技能（agent inline 智能合并主 specs + shell `mv` 移动目录，不调用 `openspec archive`）完成。
- `openspec instructions create`（v2.3.0 新增）：不针对具体 change，只在未传 `--change` 与 `--schema` 时命中（避免与自定义 schema 中的 `create` artifact 冲突）。返回 `{ context?, lifecycle?, lifecycleError?, root }`，供 `new` / `propose` / `explore` / `ff` / `onboard` 在创建目录前检查项目与加载 `change.create.{before,completed}` 动作。

## 6. `openspec templates`

### 本质想干什么

暴露 schema 中每个 artifact 实际会解析到哪个 template 文件。

### 输入

- `--schema <name>`（缺省 `spec-driven`）
- **当前工作目录**：`templates` 用 `process.cwd()` 作为 projectRoot（`templates.ts:44`），**它不参与 root / `--store` 的解析**——这一点和其他 workflow 命令不一样。所以在子目录里跑，或想查某个 registered store 的模板，会得到与预期不同的结果。

### 输出

- 每个 artifact 对应的 template 路径
- 模板来源层级：project / user / package（`--json` 形如 `{ <artifactId>: { path, source } }`）

### 它影响什么

- 帮助调试 schema 覆盖问题。
- 帮助理解为什么某个 artifact 最终使用了这份模板。

### 核心思想

模板系统是 workflow 定义的一部分，而不是隐藏实现细节。`templates` 把它公开了出来，便于观察和诊断。

## 7. `openspec schemas`

### 本质想干什么

列出当前项目可见的 workflow schemas。

### 输入

- schema 搜索路径上的 project/user/package 三层来源。

### 输出

text 形态（`schemas.ts:41-55`）：

- schema 名称，**仅当来自 project 或 user 覆盖时才带来源标注**——` (project)` / ` (user override)`；来自 package 的 schema **没有任何标注**（不要指望"来源信息"一定存在）
- 描述
- `Artifacts: a → b → c`（声明顺序）

`--json` 直接输出 `listSchemasWithInfo()` 的数组本身，**不再包 envelope**（失败时才用 `{ schemas: [], root: null }`）。

### 它影响什么

- 决定工作流有哪些模型可选。
- 对 schema 作者和高级使用者非常重要。

### 核心思想

OpenSpec workflow 不是硬编码的单一流程，而是由 schema 定义驱动的流程族。`schemas` 暴露的是这个“流程定义空间”。

## runtime API 的共同本质

把这些命令放在一起看，会更容易理解：

- `new change` 创建实例。
- `status` 读取实例状态。
- `instructions <artifact>` 编译单步说明。
- `instructions create` / `instructions apply` / `instructions archive` 分别编译创建、实施与归档的上下文及生命周期动作。
- `lifecycle actions` 只读查询配置好的生命周期钩子与动作。
- `templates` 暴露模板解析结果。
- `schemas` 暴露可用流程定义。

它们一起构成了一套本地 workflow runtime API。

正因如此，在整个项目里 workflow 命令远比表面上看起来更重要。它们不是附属功能，而是 OpenSpec 能被 AI 驱动起来的核心接口层。
