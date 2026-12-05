# 01 · 初级：先把 OpenSpec 用起来

> 目标不是研究源码，而是先把它当工具用顺手。如果第一反应是"改个功能干嘛这么折腾"——很正常，这一篇先帮你把这股别扭解开。

> **宿主入口提示。** OpenSpec 统一以 **skills**（技能）向 AI 工具投递工作流。本章以 `/openspec-*` 作为示例写法（Claude Code、Cursor、Zed 等均如此；Codex 使用 `$openspec-*`，也可直接用自然语言唤起，或使用统一路由入口 `/openspec` / `$openspec`）。无论用哪款宿主，背后驱动的都是同一套 `openspec` CLI 与仓库内的 `openspec/` 文件。

---

## 先别急着写代码——想想装修

你大概头一回听说 OpenSpec。第一反应很可能是："我就改个功能，让 AI 直接写代码不就行了？干嘛要搞这么多文件、这么多步骤？"

这个别扭很正常。先放下命令，看一个生活里的类比。

想想装修。你不会让装修队一进门就抡起锤子砸墙——

- 先得有**方案**：哪堵墙拆、隔成几间、水电走哪儿
- 再排**施工单**：先水电、后泥瓦、最后刷漆，一步步来
- 干完**验收结案**，把新房的样子记进档案

少了任何一环都会出乱子：没方案就砸墙，砸完才发现承重墙动不得；没施工单，泥瓦工和水电工撞到一起；验收没记录，过两年漏水都说不清当初怎么做的。

**改代码是一模一样的事。** 直接让 AI 动手，你迟早会撞上这几种疼：

| 直接让 AI 写 | 会怎样 |
|---|---|
| 你说"加个按钮" | 越做越多，AI 顺手重构了半个系统，刹不住车 |
| 做完之后 | 说不清这次到底改了什么、系统现在该是什么样 |
| 过几个月回头看 | 忘了当初为什么这么改，对着代码发呆 |
| 多人一起改 | 各改各的，一合并就打架 |

OpenSpec 做的事，就是给"改代码"也加上装修那套**"先想清楚，再动手"**的节奏：花两三分钟把"这次到底改什么"说清楚，省掉后面反复返工和扯皮。它不让你写更多代码，只是让每次改动都带一份简短的"施工说明"。

带着这个感觉往下看，那些命令和文件就不是"麻烦"，而是装修该有的那几步。

---

## 一张图看整体

在记任何命令之前，先用一张图把"直接让 AI 写"和"用 OpenSpec"的差别看个大概：

```text
  直接让 AI 写                        用 OpenSpec
  ──────────                          ─────────
  一句话需求                          发起一个 change
    → AI 直接开写                       → 先写清楚：改什么/怎么做
    → 越写越多，刹不住车                 → 照着干，逐项推进
    → 做完说不清改了什么                 → 验收归档，更新系统底账
```

右边这条路多出来的，不是"工作量"，而是"让 AI 别跑偏、让改动留得下痕迹"的几道关卡。下面讲的三个命令，就是右边这条路上的三个关键动作。

---

## 先记一句话

**OpenSpec 是一个"先把 change 讲清楚，再去写代码"的协作层。**

它不是模型，不替你思考；它做的事是把一次改动拆成几份能讨论、能验证、能 archive 的文件。

如果你是第一次接触它，先不用记 `schema`、skill、adapter。
先记这三步就够了：

```text
/openspec-propose  →  /openspec-apply-change  →  /openspec-archive-change
```

这里的 `/openspec-*` 是 agent 对话里的**工作流技能**，不是终端命令；你在终端里运行的是 `openspec ...` CLI。

> **记不住具体技能名？先用 `/openspec` 统一入口。** 如果一时忘了该调哪个 `/openspec-*`、想直接问一句“我这个 change 现在做到哪了？”，或者想一次串跑多步（例如“帮我实现完再归档”），直接输入 `/openspec`（Codex 用 `$openspec`）即可——它会自动帮你查进度、路由到对应技能，或按顺序串联多步执行。心里先把 `propose → apply → archive` 这三步主线记住就够了。

---

## 你日常最常用的 3 个动作

先看一张全景图，把 `/openspec` 统一入口、核心工作流动作和 `openspec/` 三个目录的对应关系一次看明白：

![OpenSpec 新手工作流与 /openspec 路由全景](figures/01-workflow-and-router.svg)

如果动手前心里还没谱，可以先用 `/openspec-explore` 调研摸底（只看代码与基线，不直接改业务代码）；目标清晰时，直接走下面 3 个核心动作即可。整个流程随时可以回头修改规划，不会被阶段锁死。

### 1. `/openspec-propose`

用来**发起一个 change**，并把规划类文件先搭起来。

你可以把它理解成：

- 给这次改动起名字
- 让 AI 帮你先把"为什么改、改什么、怎么做、做哪些任务"写出来

**关键边界**：`/openspec-propose` 只写规划类 artifacts，写完就会**停下来等你审阅**，不会在同一轮里直接动手改项目代码——确认计划没问题后，再明确进入下一步实现。

典型例子：

```text
/openspec-propose add-dark-mode
```

通常会得到这样一组文件：

```text
openspec/changes/add-dark-mode/
├── proposal.md
├── design.md
├── tasks.md
└── specs/
    └── ui-theme/
        └── spec.md
```

### 2. `/openspec-apply-change`

用来**按 `tasks.md` 真正实现代码**。

它会围绕任务清单逐项推进，做完的任务会被打勾。

任务全部勾完时它会告诉你 **"All tracked tasks are complete. Review or verify the change as appropriate before archiving."**——注意这是"跟踪的任务做完了"，不是"可以归档了"。归档前值得花两分钟看一眼 diff 或跑一次 verify。

顺带一个写 `tasks.md` 的小习惯：OpenSpec 只把带 `- [ ]` / `- [x]` 复选框的行计入任务进度（带复选框的子项同样会计数，普通项目符号不计入）。所以**只有归档之后才能做的事**（部署验证、清理临时开关、回填指标之类）不要写成 checkbox，把它们列在 `tasks.md` 末尾的 `## Workflow follow-up` 段里，用普通 `- ` 项目符号即可——否则写成了 `- [ ]` 照样算未完成任务，"任务全完成"就会永远差一步。

你可以把它理解成：

- 现在不是"讨论要做什么"
- 而是"拿着已经形成的 change 文件，开始干活"

### 3. `/openspec-archive-change`

用来**收尾**。

它做两件很关键的事：

1. 把这次 change 里的 delta spec 合并回主 `specs/`
2. 把这次 change 挪到 `changes/archive/`，保留历史

所以 archive 不是"删掉"，而是"结案归档"。

两个新手常困惑的点：

- **归档前它会先检查 delta spec 同步状态，再让你选下一步**：有未同步改动时会给出 `Sync now (recommended)` / `Archive without syncing` / `Cancel`；如果之前已经同步过，则给出 `Archive now` / `Sync anyway` / `Cancel`。正常结案选 `Sync now (recommended)`，agent 就会先把 delta spec 合并进 `openspec/specs/`，再把这次 change 挪进 `changes/archive/`；只有归档废弃或纯探索的 change 时，才选 `Archive without syncing`。
- **delta spec 里的散文不会进主 spec**。写在 `## Notes` 这类非标准段落里的说明不会被搬进主 spec，运行 `openspec validate` 时会给出 `... is not carried into the main spec by archive` 的 WARNING。看到这条提醒，把该保留的行为约定挪进 requirement，背景说明挪进 `proposal.md` 或 `design.md`。

### 别把三个动作误解成三条终端命令

`propose / apply / archive` 是宿主 agent 的工作流动作。Claude 可能把它们显示为 `/openspec-*`，Codex 则显示为 `$openspec-*` skill；它们会按步骤读取和写入文件。终端 CLI 是你随时可以拿来核对状态的确定性工具。

| 你想确认什么 | 先用什么 | 它不会替你做什么 |
|---|---|---|
| 这次 change 还缺哪些 artifacts | `openspec status --change <name> --json` | 不会替 agent 写内容 |
| 某个 capability 现在承诺了什么 | `openspec show <path> --type spec --json --requirements` | 不会猜本次到底该改哪一个 path |
| archive 前结构是否有效 | `openspec validate <name> --type change --strict` | 不会证明实现和需求语义已经完全一致 |
| 真正推进 proposal / 实现 / 收尾 | 宿主 workflow | 不同宿主的调用名不相同 |

这层区别很实用：workflow 帮你把多步工作跑顺，CLI 帮你检查“现在磁盘上究竟是什么”。遇到 agent 输出不对、多人并行或 archive 前心里没底时，先看 `status` / `show` / `validate`，而不是再让 agent 凭记忆继续写。

---

## 先看目录，别先看机制

一个最典型的项目，大概长这样：

```text
my-project/
├── src/
├── tests/
└── openspec/
    ├── specs/
    ├── changes/
    └── config.yaml
```

这一层先只要这样理解：

- `openspec/specs/`：记录项目当前已经成立的 spec（行为基线）
- `openspec/changes/`：记录你现在正在做的变更
- `openspec/config.yaml`：补一些项目级背景和默认设置

到这里就够了。

在 `openspec/specs/` 下，每个独立的功能行为切片叫一个 `capability`，放在 `openspec/specs/<capability>/spec.md`（比如前面的 `ui-theme`）。关于更细的目录分层与纯重构场景的免 spec 标记，详见 [10](10-中级-把核心概念真正串起来.md)。

### 新手最常问：openspec init 之后会发生什么？

运行 `openspec init` 后，仓库内会搭好 `openspec/` 骨架，同时默认把工作流 skills 装到你这台机器的**全局目录**（`~/.agents/skills/` 及所选工具的全局技能目录，以后本机其他项目可以直接共用；如果团队希望把技能一起提交进当前仓库，初始化时加 `--scope project` 即可）：

```text
my-project/
└── openspec/
    ├── specs/              ← 空的，等第一个 change archive 后才有内容
    ├── changes/            ← 存放当前活跃的 change
    │   └── archive/        ← 已就绪，留给后续 archive 的历史 change
    └── config.yaml         ← 有一个最基础的配置
```

**重点**：
- `specs/` 一开始是空的，这是正常的！
- 第一个 change archive 后，specs/ 才会有内容
- 不需要手动写 specs/，它是 archive 自动生成的

> **想让 AI 用中文写文档？** 新项目初始化时直接加 `--language` 即可，例如 `openspec init --language "简体中文"`。它会在新建的 `openspec/config.yaml` 里写入语言指令，同时保持 `SHALL` / `MUST` 和结构标题为英文供校验器识别（已有配置的项目直接把语言指令加进 `context` 即可）。无论 `--tools` 选 Claude Code、Cursor 还是 Zed，安装的都是同一套工作流 skills（完整列表见 `openspec init --help`），更多多语言与配置细节见 [23](23-高级-config-yaml-怎么写到真正好用.md)。

### 新手最常问：为什么要有这么多文件？

很多人第一次看到 proposal/specs/design/tasks 会觉得"太复杂了"。

还记得前面装修的比方吗？这四份文件，就是装修里的那几样东西——方案、验收标准、施工方案、施工单，各管一摊，少一样都会乱。对应一下：

| 文件 | 装修里的对应物 | 解决什么问题 | 如果没有它会怎样 |
|------|---------------|-------------|----------------|
| **proposal.md** | 装修方案（改成什么样） | 防止 scope 失控 | AI 会不断加功能，永远做不完 |
| **specs/*.md** | 验收标准（怎样算合格） | 防止行为不清晰 | 做完了也不知道系统承诺了什么 |
| **design.md** | 施工方案（水电墙怎么走） | 防止技术选型随意 | 后人不知道为什么这样做 |
| **tasks.md** | 施工单（先干哪步） | 防止实现无序 | AI 不知道从哪开始，容易乱改。有了 tasks.md，可以逐项推进，还能追踪进度 |

**一句话**：这些文件不是为了"仪式感"，而是为了"让 AI 和人都能对齐"。

---

## 一次最小工作流

假设你要给系统加深色模式。

### 第一步：发起 change

```text
/openspec-propose add-dark-mode
```

这时 AI 会围绕这次 change 生成几类文件：

- `proposal.md`：为什么做
- `specs/ui-theme/spec.md`：行为上要改什么
- `design.md`：技术上怎么做
- `tasks.md`：具体任务拆解

**生成的 proposal.md 大概长这样：**

```markdown
# Proposal

## Why

用户反馈在夜间使用时界面太亮，长时间操作容易疲劳。

## What Changes

- 新增右上角主题切换按钮，支持 light / dark 两种主题
- 将用户的主题偏好持久化到 localStorage
- 不包含系统级主题自动跟随与自定义配色（留给后续 change）

## Capabilities

### New Capabilities
- `ui-theme`: 管理界面主题切换与用户主题偏好持久化

### Modified Capabilities
<!-- 本次没有修改已有 capability 的 requirement -->

## Impact

- 影响全局样式变量、顶部导航栏组件与前端本地存储读取逻辑
```

### 第二步：实现

```text
/openspec-apply-change add-dark-mode
```

这一步才开始真正改代码。

### 第三步：archive

```text
/openspec-archive-change add-dark-mode
```

这一步结束后，这次 change 的结果会变成项目正式 spec 的一部分。

---

## 第一次用 OpenSpec 的常见误区

| 误区 | 实际情况 |
|------|---------|
| "要先把整个系统的 spec 都写完才能开始" | 不需要。第一个 change 只需要描述"这次要改的那一块" |
| "proposal 写完了就不能改了" | 随时可以改。Actions, not phases |
| "archive 是删除 change" | 不是。是把 delta spec 合并回 specs/，并把 change 移到 archive/ 保留历史 |
| "specs/ 是我手动维护的文档" | 不是。它是 archive 后自动更新的正式基线 |
| "不用 archive 也没关系" | 不 archive 的话，specs/ 基线不会更新，下一个 change 就没有正确的基线可以参考。**后果**：你会不知道系统现在到底是什么样的，多人协作时会乱套 |

---

## 初级阶段最重要的 5 个认知

### 1. OpenSpec 管的是 change，不是纯聊天

它不是让 AI 随便聊聊需求，而是把一次改动沉淀成文件。

### 2. 你不用一开始就理解全部内部结构

先会用 `propose / apply / archive`，已经能完成大部分日常场景。

### 3. `changes/` 是工作区，不是垃圾堆

每个 change 都是一个完整工作单元，有自己的规划、spec、任务和历史。

### 4. `specs/` 很重要，但初学时不用一次想透

你只要先知道：archive 以后，change 会沉淀回正式 spec。

### 5. 不要一开始就被 Claude Code、skills 吓住

那些是"宿主工具怎么接 OpenSpec"的问题，不是"你怎么用 OpenSpec"的第一步问题。

---

## 两个顺手小命令

这两个终端命令跟 change 生命周期无关，但能明显减少日常操作摩擦：

- **`openspec completion install`**：给 zsh / bash / fish / powershell 装上 Tab 自动补全（自动补全子命令、活跃 change 名、capability 路径与 schema 名，比反复 `ls` 顺手得多；可用 `uninstall` 移除，若不想在终端看到首次补全提示可设 `OPENSPEC_NO_COMPLETIONS=1`）。
- **`openspec feedback "<摘要>" [--body "<细节>"]`**：直接在终端提交结构化 GitHub issue（自动附带 OpenSpec 版本与系统环境，未装或未登录 `gh` 时会返回预填好的表单链接），遇到问题无需离开命令行。

---

## 初级阶段先别纠结什么

你刚才在命令或文件里可能已经瞥见了这些词：

- `schema`
- `.openspec.yaml`
- `lifecycle`
- `workflow profile`
- `skillsScope`
- `instructions JSON`

现在只要知道它们由工具自动管理（或属于进阶团队定制）就够了，不用急着深究自定义写法。先把主流程跑顺，后面自然会逐个接上。

---

## 最该带走的 5 句话

1. **先把改动讲清楚再动手**：OpenSpec 管的是一个个增量 `change`，不是让 AI 在聊天框里盲目改代码。
2. **日常先抓牢 3 个动作**：发起规划（`propose`）→ 按任务实现（`apply`）→ 合并基线归档（`archive`）。
3. **两个目录各司其职**：`openspec/changes/` 是当前施工区，`openspec/specs/` 是每次 `archive` 后沉淀下来的正式行为底账。
4. **`specs/` 一开始为空很正常**：不需要先把老系统全写成 spec，每做完并归档一个 change，基线就自然长出一块。
5. **拿不准状态就查终端 CLI**：agent 对话里的技能负责推进工作流，`openspec status` / `show` / `validate` 随时帮你核对磁盘上的真实状态。
