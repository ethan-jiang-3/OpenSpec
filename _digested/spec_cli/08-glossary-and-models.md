# 术语与模型

这一页给整套 CLI 建统一词汇表。很多概念如果不先对齐，后面很容易混淆。

## change

一个 change 是一次待推进的 change 实例。

它通常有：

- 一个唯一名称。
- 一个目录 `openspec/changes/<change>/`。
- 若干 artifact 输出，例如 `proposal.md`、`design.md`、`tasks.md`。
- 可能还带有 schema 元数据。

不要把 change 理解成“单个 markdown 文件”。它更像一个change 工作区。

## spec

spec 是正式规范空间里的 capability 定义，位于 `openspec/specs/<capability-path>/spec.md`。支持任意深度路径，例如 `identity/session`；capability ID 就是 `specs/` 下的相对路径，而不只是末级目录名。

不要把 spec 和 change 混为一谈：

- change 是正在进行中的 change 实例。
- spec 是较稳定、已纳入主规范库的正式结果。

## schema

schema 是 workflow 模型定义。

它通常声明：

- artifacts 有哪些。
- 它们的依赖关系。
- 每个 artifact 生成什么路径。
- 每个 artifact 用哪个 template。
- apply 阶段依赖哪些 artifacts、跟踪哪个文件、给什么 instruction。

schema 决定了“这条 change 生命周期长什么样”。

## artifact

artifact 是 change 生命周期中的一个产物节点。

典型 artifact 可能有：

- `proposal`
- `spec`
- `design`
- `tasks`

每个 artifact 通常会有：

- `id`
- `description`
- `template`
- `generates`
- `requires`
- 可选 `instruction`

artifact 不是抽象步骤，而是有明确输出路径的产物节点。

## artifact graph

artifact graph 是 artifact 及其依赖关系构成的有向图。

它回答的问题包括：

- 当前 workflow 顺序是什么。
- 哪些 artifact 被谁阻塞。
- 哪些 artifact 在某个节点完成后会解锁。

这是 `status` 和 `instructions` 的基础结构。

## completed set

completed set 是当前 change 已完成 artifact 的集合。

它通常通过”artifact 对应输出文件是否存在”推导，而不是通过数据库字段标记。

## change context

change context 是运行时打包后的上下文对象，通常包含：

- changeName
- schemaName
- changeDir
- graph
- completed
- projectRoot

它是 workflow 命令计算状态与 instructions 的核心输入之一。

## template

template 是某个 artifact 的输出骨架。

它不是最终内容，而是：

- 节结构模板
- 输出形状约束
- 生成时的起始框架

`instructions <artifact>` 会把 template 内容放入输出包里。

## context

这里的 context 往往指项目级背景信息，可能来自配置。

它的用途是：

- 告诉 AI 这个项目有哪些额外背景。
- 补充 artifact 生成时不可从模板本身得知的约束。

## rules

rules 通常是对具体 artifact 的额外限制。

例如：

- 输出时必须覆盖哪些内容。
- 不得包含哪些内容。
- 需要遵守哪些团队约束。

rules 不是模板本身，而是模板之上的行为约束。

它只注入同名 artifact 的生成说明。不要把 `rules.apply` 或 `rules.archive` 当作 operation 配置。

## operations / operation guidance

`operations.apply.guidance` 和 `operations.archive.guidance` 是为实施、归档 workflow 准备的 operation input；二者与项目级 `context` 一起分别进入 `openspec instructions apply` 和 `openspec instructions archive`。Explore 读取项目 `context` / artifact `rules`，但没有 `operations.explore`。

## skipped

`skip_specs: true` 是 change metadata 的显式声明：本 change 没有 spec-level 行为变化，因此 specs artifact 的 status 可以为 `skipped`，不会阻塞 tasks/apply。它不能和任何非隐藏 delta spec 文件共存，也不是绕过真实行为变化的快捷方式。

## apply phase

apply phase 指从文档产物进入实现执行的阶段。

它通常需要：

- 某些 artifacts 已完成。
- 某个 tracking file 已存在。
- tracking file 中存在任务。

`instructions apply` 暴露的就是这个阶段的入口状态和工作单。

## tracking file

tracking file 是 apply 阶段用于跟踪任务进度的文件，通常类似 `tasks.md`。

它的作用不是描述需求，而是记录实施任务及勾选进度。

## profile

profile 决定启用哪些 workflows。

它回答的是“系统装哪些工作流”。

> 注意：`openspec config profile [name]` 的参数在 v2.4.0 之前叫 `[preset]`，与今天说的 **preset（可共享的配置集）** 毫无关系，已改名以免撞车。旧写法 `openspec config profile core` 用法不变。

## delivery（v2.0.0 已退役）

1.x 时期的全局配置项（`skills` / `commands` / `both`），曾决定把 workflow 以哪种文件形态安装到 AI 工具目录。**v2.0.0（#2223）起该配置项已退役**，OpenSpec 一律只投递标准 skills；旧 `config.json` 中残留的 `delivery` 字段读取时不报错，但不再改变任何安装行为。

## skillsScope

控制 OpenSpec 技能安装在哪一层作用域（`'global'` 或 `'project'`）：

- **全局配置 `~/.config/openspec/config.json` 的 `skillsScope`**：新项目跑 `openspec init` 时的机器级默认偏好（未设置且未传 `--scope` 时，新项目默认采用 `'global'`，装入 `~/.agents/skills/` 及各工具全局目录供本机所有项目共享）。
- **项目配置 `openspec/config.yaml` 的 `skillsScope: project`**：记录团队将该项目的技能保留在仓库内（`.agents/skills/`），供 `openspec update` 与（v2.4.1 起）`openspec init` 共同读取而不再重复询问团队成员。**v2.4.1 起 `init --scope project` 会自动写入该键**（无配置则创建含 `schema: spec-driven` 的最小 config；保存失败不阻断，提示手改；YAML 锚点/别名拒编；fresh checkout 只带此键即识别为 project scope；切回全局时先清键，失败则保留项目技能）。

## skill

OpenSpec 当前**唯一**的工作流投递文件形态（遵循 Agent Skills 规范的标准 `SKILL.md`）。每个工作流无论在何种 `profile` 下都产出同一份恒定文本：全局作用域离线装入 `~/.agents/skills/` 及工具全局目录；项目作用域在 `.agents/skills/openspec-<workflow>/SKILL.md` 保存唯一真身，33 个 `universal` 工具直读该目录，其余 54 个工具在各自目录下建相对链接（Windows 或 `eve` 退化为拷贝）。

## command（v2.0.0 已移除）

1.x 时期生成的工具私有斜杠命令或提示词文件（如 `.claude/commands/opsx/<id>.md`，通常写作 `/opsx:*`）。它与 skill 表达相同的 workflow 语义，仅外壳不同。**v2.0.0 起不再生成任何 command 文件**；源码保留 34 个 command adapter 仅用于在 `openspec update` 时按内容指纹识别并清理未编辑过的历史命令文件。

## ready / blocked / done

这是 workflow 状态里最重要的几个词：

- `done`: 当前 artifact 输出已存在。
- `ready`: 依赖满足，可以开始创建。
- `blocked`: 依赖未满足，不应直接推进。

这些状态不是人工标记，而是 CLI 根据 schema 和文件系统推导出的运行时语义。

## globalDataDir

本页多处出现的 `<globalDataDir>` 由 `getGlobalDataDir()`（`src/core/global-config.ts` 的 `getGlobalDataDir()`）解析，**不是 `~/.openspec`**：

| 平台 | 路径 |
|---|---|
| 任意平台，若设了 `XDG_DATA_HOME` | `$XDG_DATA_HOME/openspec` |
| macOS / Linux 默认 | `~/.local/share/openspec` |
| Windows（有 `LOCALAPPDATA`） | `%LOCALAPPDATA%\openspec` |

## store

store 是全局注册的仓库 checkout。数据保存在 `<globalDataDir>/stores/registry.yaml`。每个 store 有一个 id（kebab-case）、一个 git backend（local_path + optional remote/branch），以及 checkout 下的 `.openspec-store/store.yaml` 身份文件。

## reference

项目通过 `openspec/config.yaml` 的 `references:` 字段声明"我还关心这些 store 的 specs"。agent 可以通过 `openspec context` 获取参考 store 的 spec 索引。reference 是名称声明，不是路径映射。

## working set

`openspec context` 的输出——root + referenced stores 的 spec 索引。纯查询，不 clone、不 sync、不写任何 repo。

## workset

个人本地的多仓库打开视图。保存在 `<globalDataDir>/worksets/worksets.yaml`。不共享、不提交、不写入 member 目录。

## PlanningHome

`PlanningHome` 只有 `kind: 'repo'`。它从 cwd 向上搜索 `openspec/` 目录来判定 repo root。

## community schema

社区贡献的 schema 定义，可以通过 schema 搜索路径被发现和复用。

## auto-detection

`openspec init` 现在会自动扫描项目目录中已有的 AI 工具目录（`.claude/`、`.cursor/` 等），预选检测到的工具，而不是要求用户手动指定 `--tools`。

## 本项目里最重要的模型关系

用户/AI 通过 workflow 选择一个 change，`PlanningHome` 判定 repo root，change 使用 `spec-driven` schema，schema 定义 artifact graph，CLI 根据 graph 和文件状态推导 completed/readiness，再通过 instructions 把 template/context/rules 编译成下一步执行包。

跨仓库上下文通过 store registry → references → working set 获取，不进入 change 生命周期。

---

## 多仓术语（v2.4.0）

这一组词经常被混用，完整解释见 [`../multi-repo/00-map.md`](../multi-repo/00-map.md)。

| 词 | 一句话 |
|---|---|
| **root** | 本次命令操作的那个 `openspec/`。每条命令第一步都在解析它 |
| **store** | 一个仓库，整个仓库就是 OpenSpec 的 `openspec/`；多个代码仓可共享它 |
| **指针仓（pointer repo）** | 只放 `openspec/config.yaml`、用 `store:` 指向 store 的代码仓 |
| **checkout** | store 仓库在磁盘上的一份工作副本 |
| **binding（绑定）** | 一条本地记录：**这个项目目录**用**那份 checkout**（仅 `checkout: dedicated`） |
| **preset** | 一个 YAML，装着 schema + context + rules + operations + lifecycle，可跨项目复用 |
| **preset collection** | 装着多个 preset 与它们所用 schema 的仓库或文件夹 |
| **repo-local / store-only / store-optional** | 三种项目形态：规划在自己仓里 / 只有指针 / 两者都有 |

两个最容易混的对照：

- `store:` 决定 **root 在哪**；`references:` 只决定 **context 里额外列出谁**（只读）。
- `store` 是**可写**的工作副本，OpenSpec 不替你 clone；`preset collection` 是**只读**快照，OpenSpec 自己下载。
