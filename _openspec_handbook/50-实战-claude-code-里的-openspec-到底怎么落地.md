# 50 · 实战：Claude Code 里的 OpenSpec 到底怎么落地

> 这一篇解决的不是抽象概念，而是把 OpenSpec 放进 Claude Code 后，本机目录、项目目录、技能投递与调用链路到底长什么样（适用 openspec 2.4.2）。

---

## 先把最容易想错的地方说透

很多人第一次在 Claude Code 里接入 OpenSpec，容易产生三个误解：

- 以为 `.claude/skills/` 里的技能文件就是 OpenSpec 本体
- 以为 `CLAUDE.md` 会被 OpenSpec 接管或塞满工作流提示词
- 以为跑完 `openspec init --tools claude` 后，仓库工作树里一定会多出 `.claude/skills/`

其实都不对。**在 Claude Code 里，OpenSpec 始终拆成互不耦合的两层：项目事实永远留在仓库的 `openspec/`，而 Claude Code 入口层只是一组可随时重建或升级的 `openspec` / `openspec-*` skills。**

### 为什么坚持拆成两层？

把项目事实与宿主入口拆开，是为了让工程资产不被绑死在单一 coding agent 上：

| 如果混在一层（如全塞进 `.claude/`） | 后果 |
|---|---|
| 换工具就要搬家 | 团队有人用 Claude Code、有人用 Codex 或 Cursor，`specs/` 无法直接共用 |
| 长期资产与临时入口混杂 | Git 历史里分不清哪些是业务行为基线，哪些只是工具侧提示词 |
| 升级 CLI 时不敢覆盖 | 工具工作流模板升级时，容易误伤项目自己的业务规范 |

---

## 第一层：项目事实层（`openspec/`）

无论你选择哪种作用域安装技能，项目根目录下的 `openspec/` 结构都完全一致（以 BuildFlow 仓库为例）：

```text
buildflow/openspec/
├── config.yaml      # 项目级背景、artifact 规则、lifecycle 与可选 skillsScope
├── specs/           # 当前正式行为基线（capability specs）
├── changes/         # 进行中的增量工作区
│   └── archive/     # 已结案归档的历史 change
└── schemas/         # 可选：项目自定义工作流 schema
```

这层保存正式基线、进行中的 change 及其 `proposal.md` / `specs/` / `design.md` / `tasks.md`，随代码提交进 Git，是全团队与多工具共享的唯一真相。

---

## 第二层：Claude Code 入口层与双作用域投递

在 Claude Code 中，OpenSpec 以 **skill** 作为唯一工作流入口。默认的 `core` profile 安装 **7 个技能**——6 个核心工作流技能（`propose`、`explore`、`apply-change`、`update-change`、`sync-specs`、`archive-change`），加上任意非空 profile 自动附带的 `/openspec` 统一路由技能（携带 `references/answers.md`、`references/where-things-stand.md` 与 `references/project-config.md` 三份按需速查文件——任何对 `openspec/config.yaml` 的编辑、哪怕改一条规则，都路由到 `project-config.md`）。所有技能均从已安装的 `@fission-ai/openspec` npm 包内置模板离线写入，无需联网或 Git clone，且正文与当前 CLI 版本严格一致。

先用一张架构图把双作用域投递拓扑与后文的协作钩子边界钉死：

![Claude Code 投递拓扑与双钩子分层](figures/50-claude-code-delivery.svg)

运行 `openspec init` 时，这 7 个技能落盘到哪里，取决于你选择的**作用域（scope）**。

### 方式 1：默认全局作用域（`global` scope，推荐大多数团队）

在全新项目里直接运行：

```bash
cd buildflow
openspec init --tools claude
```

默认采用 **`global` 作用域**——技能在本机只装一份，所有本地仓库共用；业务仓库保持干净，只新增 `openspec/`：

```text
buildflow/                           # 仓库内：进 Git 的只有 openspec/
├── CLAUDE.md                        # 你自己的 Claude Code 指令（OpenSpec 不改写）
├── src/ & tests/
└── openspec/
    ├── config.yaml
    ├── specs/
    └── changes/archive/

~/.agents/                           # 本机全局真身（每台机器一份，不入项目 Git）
├── .skill-lock.json                 # 记录已安装的全局技能与哈希（或 $XDG_STATE_HOME/skills/）
└── skills/
    ├── openspec/                    # 统一路由入口（SKILL.md + references/）
    └── openspec-*/SKILL.md          # 6 个 core 工作流技能真身（详见上图 Part 1）

~/.claude/skills/openspec* -> ../../.agents/skills/openspec*
```

### 方式 2：项目作用域（`--scope project`，随仓库提交共享）

如果团队希望把技能文件随仓库版本化，或者仓库接入了只读仓库文件、读不到开发者主目录的云端代理（如 GitHub 托管的 Copilot coding agent），显式指定 `--scope project`：

```bash
cd buildflow
openspec init --scope project --tools claude
```

此时技能真身落在项目内的 `.agents/skills/`，`.claude/skills/` 下生成逐技能的相对符号链接（Windows 或无法建链接时自动退化为文件拷贝）：

```text
buildflow/
├── CLAUDE.md
├── openspec/
│   ├── config.yaml                  # init --scope project 会自动写入 skillsScope: project（规划仓）
│   ├── specs/
│   └── changes/
├── .agents/skills/
│   ├── .openspec-target             # 项目已配置工具清单，此处为：claude own-files
│   ├── openspec/                    # 统一路由入口（SKILL.md + references/）
│   └── openspec-*/SKILL.md          # 6 个 core 工作流技能真身（已剥离易变生成行）
└── .claude/skills/openspec* -> ../../.agents/skills/openspec*
```

这里有两个值得留意的工程细节：

- **`.agents/skills/.openspec-target`**：记录当前仓库已配置的工具清单（带自有链接或文件的工具记为 `claude own-files`），供后续 `openspec update` 识别需要同步维护的工具入口。
- **`skillsScope: project` 的自动持久化**：在真实规划仓运行 `openspec init --scope project`（且安装至少一个工具、非 pointer-only 指针仓的 `integrationsOnly` 场景）时，CLI 会**自动将 `skillsScope: project` 写入 `openspec/config.yaml`**（保存失败不阻断初始化，仅提示手改）；fresh checkout 即使尚无技能文件，只要保留这一行就会被后续 `init` 与 `update` 识别为项目级作用域、不再重复询问。在已有项目级技能的仓库里运行交互式 `openspec update` 并选 **Keep in this project** 同样会写入该字段；机器级默认作用域可用 `openspec config set skillsScope project|global` 设定，单次命令可用环境变量 `OPENSPEC_SKILLS_SCOPE=project|global` 覆盖。

### 团队怎么选 `global` 还是 `project`？

| 判断条件 | 推荐作用域 | 原因 |
|---|---|---|
| 日常本地多仓库开发、希望仓库零工具噪音 | `global`（默认） | 本机一份真身跨仓库共享，Git 里只保留 `openspec/` |
| 团队需按仓库锁死技能版本，或接入云端编码代理（如 Copilot coding agent） | `project`（`--scope project`） | 技能随代码入库，云端/容器环境无需读取开发者主目录 |
| 同一机器同时参与开源/内部多项目，部分仓库已锁项目级技能 | 两者并存即可 | 在项目级仓库跑 `openspec update` 严格只更新本项目，绝不触碰本机全局技能 |

---

## Claude Code 里四个常见文件层分别管什么

把日常在 Claude Code 项目里会见到的四层放在一张表里对照，职责边界最清楚：

| 层次 | 典型位置 | 谁拥有 | 作用 |
|---|---|---|---|
| **Claude 项目指令层** | `CLAUDE.md` | 你与团队 | 写通用工程习惯、构建命令、代码风格。OpenSpec 绝不创建或改写它 |
| **OpenSpec 技能入口层** | `~/.claude/skills/openspec*` 或 `.claude/skills/openspec*`（链接到 `.agents/skills/`） | `openspec init` / `update` 生成 | 告诉 Claude Code 何时自动选用某条工作流，同时提供 `/openspec` 路由与 `/openspec-propose` 等斜杠入口 |
| **OpenSpec CLI 运行时** | `openspec status --json`、`openspec instructions --json`、`openspec lifecycle actions`、`openspec validate` | `@fission-ai/openspec` | 计算 artifact 依赖图、组装模板与 `config.yaml` 规则/lifecycle 动作、执行确定性校验 |
| **OpenSpec 项目事实层** | `openspec/specs/`、`openspec/changes/`、`openspec/config.yaml` | 你与团队（Git 版本化） | 保存系统正式行为合同、每次变更的规划产物与历史归档 |

---

## 在 Claude Code 里怎么用 `/openspec` 统一路由入口

除了直接点名 `/openspec-propose`、`/openspec-apply-change` 这类具体工作流技能（保留 Tab 补全的快捷方式），任意非空 profile 都会自动附带统一入口技能 `/openspec`。它本身不写工作流步骤，只做**路由、状态问答与多步串联**，有四种高频用法：

| 你在对话框里怎么说 | `/openspec` 实际做什么 |
|---|---|
| **不确定该用哪个 skill**：`/openspec 帮我给 BuildFlow 施工任务加 CSV 导出` | 按内置路由表识别意图，直接转交 `/openspec-propose` 并按其步骤执行 |
| **问项目现状与下一步**：`/openspec 现在进度到哪了？下一步该做什么？` | 按需读取 `references/where-things-stand.md`，调用 `openspec list --json`、`openspec status --change "<name>" --json` 汇总现状，点名下一步建议与对应 skill，**等你确认后才动手** |
| **问配置与用法**：`/openspec 怎么给项目配 lifecycle 检查点或跨仓 store？` | 按需读取 `references/answers.md`，给出配置结构与校验命令（如 `openspec lifecycle actions`、`openspec doctor`），并在引用 flag 前对照 `openspec <cmd> --help`；**要写/改 `openspec/config.yaml` 时改读 `references/project-config.md`**（共享约束进 `context`、单 artifact 进 `rules`、apply/archive 指引进 `operations.*.guidance`，并在外置 store 场景下先确认目标 `<store_id>` 范围） |
| **一次下达多步串联**：`/openspec 把 add-task-csv-export 实现完，然后帮我归档` | 按顺序逐个执行 `/openspec-apply-change` → `/openspec-archive-change`；遇到需要用户输入或中途阻塞就停在当前步并说明剩余事项 |

> **缺失 skill 的严格边界**：如果请求触达了当前 profile 尚未安装的 skill（例如还没在 `custom` profile 开启 `/openspec-verify-change`），`/openspec` 路由会**停在该步**并告知你运行 `openspec config profile` + `openspec update` 安装对应 skill，**绝不私自用终端 CLI 步骤或其他工作流替代**（除非你显式要求替代方案）。

---

## 协作钩子与宿主门禁：`lifecycle:` vs Claude Code Hooks

Claude Code 用户常会同时碰到两套“钩子”：OpenSpec 在 `openspec/config.yaml` 里提供的 **`lifecycle:`**，以及 Claude Code 自己在 `.claude/settings.json`（或 `~/.claude/settings.json`）里提供的 **Hooks**。对照上方架构图 Part 2，用一张表把两者的机制差异钉死：

| 对比维度 | OpenSpec `lifecycle:`（`openspec/config.yaml`） | Claude Code Hooks（`.claude/settings.json` / `~/.claude/settings.json`） |
|---|---|---|
| **触发粒度** | OpenSpec 工作流业务检查点：`change.{create,apply,archive}.{before,completed}` 以及 `custom.*` | Claude Code 底层工具与会话事件：`PreToolUse`、`PostToolUse`、`Stop`、`UserPromptSubmit` 等 |
| **跨工具可移植性** | **跨工具共享**：写在项目 `openspec/config.yaml` 中，Claude Code / Cursor / Codex / Gemini 等所有宿主通用 | **Claude Code 专属**：绑定在 Claude Code 宿主配置里，不会随 skills 自动迁移到其他 coding agent |
| **强制力度** | **软约束（Soft）**：agent 读取 `openspec instructions` 返回的 `lifecycle` 清单，在自身正常权限下执行（`suggest` 暂停询问 / `auto` 自动继续）；OpenSpec CLI 本身不执行任何命令 | **硬约束（Hard）**：由 Claude Code 宿主进程确定性执行 Shell 命令，返回非零退出码即可强行阻断工具调用、文件写入或会话结束 |
| **最适合放什么** | 工作流级评审（如 apply 前安全/权限核查）、更新工单状态、归档前发布清单核对、PR 准备 | 确定性代码格式化、Lint / 类型检查阻断、敏感密钥扫描、禁止修改受保护目录的硬写守卫 |

**一句话分工**：`lifecycle:` 管跨工具的工作流协作节奏，Claude Code Hooks（以及 CI）守本机与仓库的确定性安全底线——两者互补，不要把硬安全门禁寄托在软引导上，也不要把跨工具的团队评审流程锁死在单个 IDE 的私有配置里（完整工作流钩子体系、触发边界与四类钩子横评见 [23 · 工作流钩子与扩展注入](23-高级-工作流钩子与扩展注入.md)）。

---

## `init` 与 `update` 在日常维护中具体做什么

当你升级了 OpenSpec CLI，或者通过 `openspec config profile` 增删了工作流（例如在 6 个 `core` 工作流之外按需开启 `verify`、`continue`、`ff`、`bulk-archive`、`new`、`onboard`），在终端运行：

```bash
openspec update --dry-run   # 先预演会新增、更新或删除哪些文件，不落盘
openspec update             # 正式刷新技能并保持与当前 CLI 版本同步
```

日常维护中有六条工程行为值得记准：

1. **空目录写 `.gitkeep`**：`openspec init` 会给空骨架目录写入 `.gitkeep`，保证刚初始化的 `openspec/` 提交进 Git 后目录结构不丢失；重跑不会覆盖已有文件，也不会跨符号链接乱写。
2. **明确提示未启用的可选工作流**：`init` / `update` 结束时会点名未启用的可选工作流，提示可通过 `openspec config profile` 按需开启，避免误以为漏装文件。
3. **整目录刷新内置 `openspec-*` 技能**：`.agents/skills/openspec-*/` 属于受管内置目录，`update` 会将其整体刷新以对齐当前 CLI 版本。不要直接手改内置 `SKILL.md`——项目定制请写进 `openspec/config.yaml` 的 `context` / `rules`，或自建不同名的独立 skill（如 `.agents/skills/team-review/`）。
4. **全局技能编辑保护**：在 `global` 作用域下，如果检测到本机全局 `openspec*` 技能文件被手工改动过，`openspec init` / `update` 在覆盖或删除前会先征询确认（默认 `No`，仅 `--force` 强制覆盖；非交互模式拒绝覆盖并退出 `1`）。升级前可先跑 `openspec update --dry-run --json` 查看 `globalSkills` 字段定位 `edited` 文件。
5. **项目级更新与全局技能严格隔离**：若项目已配置项目级 skills（或 `openspec/config.yaml` 写有 `skillsScope: project`），在项目内跑 `openspec update` 只会刷新本项目，绝不会连带修改本机全局 skills；若全局技能也已过期，只提醒到项目目录外另跑 `openspec update`。
6. **按需提示重启宿主**：只有本次实际写入了需要重载窗口的 IDE 工具（如 Cursor、Cline、Kiro）时，CLI 才会提示重启 IDE；Claude Code CLI 如未看到技能列表更新，重开当前会话即可。模型切换、API Endpoint 等均属 Claude Code 自身环境配置，切勿把密钥写进 `openspec/config.yaml`。（完整两步升级与变更清单见 [`_faq_on_digested/16` · CLI 与项目升级指南](../_faq_on_digested/16_upgrade-openspec-cli-and-projects/answer.md) 及 [`v2.2–v2.4` 发布变化](../_faq_on_digested/16_upgrade-openspec-cli-and-projects/releases/v2.2-v2.4.md)，快速排障见 [99 FAQ](99-FAQ-常见问题.md)。）

---

## Claude Code 里敲下 `/openspec-propose` 背后发生了什么

在 Claude Code 对话框输入 `/openspec-propose add-task-csv-export`（或直接用自然语言说“帮我为 BuildFlow 施工任务 CSV 导出发起一个 OpenSpec change”），背后并不是调一条不存在的 `openspec propose` 子命令，而是由 skill 驱动多步 CLI 交互：

```mermaid
sequenceDiagram
    participant User as 用户
    participant Claude as Claude Code
    participant CLI as openspec CLI
    participant Files as openspec/

    User->>Claude: /openspec-propose add-task-csv-export
    Claude->>CLI: openspec instructions create --json
    CLI->>Files: 读取 config.yaml（context 与可选 lifecycle）
    CLI-->>Claude: 返回权威 root、context 与 create lifecycle 清单

    opt 若配置了 change.create.before
        Claude->>Claude: 按 suggest/auto 执行创建前 lifecycle 动作
    end

    Claude->>CLI: openspec new change add-task-csv-export
    CLI->>Files: 创建 changes/add-task-csv-export/ 与 .openspec.yaml
    CLI-->>Claude: 返回新 change 路径与 schema

    opt 若配置了 change.create.completed
        Claude->>Claude: 写入任何 artifact 前执行创建后 lifecycle 动作
    end

    Claude->>CLI: openspec status --change add-task-csv-export --json
    CLI->>Files: 解析 schema DAG 与已完成 artifact
    CLI-->>Claude: 返回 applyRequires 与当前 ready 的 artifact 列表

    Claude->>CLI: openspec instructions proposal --change add-task-csv-export --json
    CLI->>Files: 读取模板 + config.yaml 的 context/rules
    CLI-->>Claude: 返回结构化写作任务单（含绝对输出路径）

    Claude->>Claude: 结合真实代码库推理并起草各份 artifact
    Claude->>Files: 依次写入 proposal.md / specs / design.md / tasks.md
    Claude-->>User: 汇报规划结果，停在规划边界等待审查（不直接改代码）
```

看清这条链路，你就不会再把 `.claude/skills/` 当成黑盒：Claude Code 负责读代码和写文档，`openspec` CLI 负责提供确定性的状态、路径、模板与校验闸门（若在旧版 CLI 上 `instructions create --json` 缺少 `root` 字段，工作流技能会自动回退到 `openspec context --json` 定位规划根）。从探索到立项的深挖机制见 [`_faq_on_digested/03` · Explore 到 Propose](../_faq_on_digested/03_explore-to-propose-change/answer.md)。

---

## Claude Code 落地最容易踩的 5 个坑

| 坑 | 典型现象 | 原因 | 正确做法 |
|---|---|---|---|
| **脚本断言仓库里有 `.claude/skills/` 失败** | 新项目跑 `openspec init --tools claude` 后工作树里只有 `openspec/` | 默认采用 `global` 作用域，技能装在本机 `~/.agents/skills/` | 若 CI 或云端代理要求技能随库提交，显式加 `--scope project` 并写入 `skillsScope: project` |
| **直接手改 `openspec-propose/SKILL.md`** | 下次跑 `openspec update` 后修改全部消失 | `update` 会整目录刷新受管内置技能以对齐 CLI 版本 | 把团队规范写进 `openspec/config.yaml` 的 `context` / `rules`，或新建独立命名的自定义 skill |
| **把硬安全门禁寄托在 `lifecycle:` 上** | 期待 `lifecycle:` 物理阻断敏感文件写入或未格式化代码提交 | `lifecycle:` 属于软引导，OpenSpec CLI 本身不执行命令 | 密钥扫描、格式化与硬写保护放进 Claude Code Hooks（`.claude/settings.json`）与 CI |
| **用 `/openspec` 调用未开启的可选技能却期待自动兜底** | 在 `core` profile 下要求 `/openspec` 顺手跑 verify，结果停在半路 | 路由遇到当前 profile 未安装的技能会按边界停止，绝不私自替代 | 运行 `openspec config profile` 勾选对应工作流，再跑 `openspec update` 安装 |
| **把业务合同全塞进 `CLAUDE.md`** | `CLAUDE.md` 越写越长，却没法按 capability 做增量合并与校验 | `CLAUDE.md` 是会话级通用提示，不是结构化行为基线 | 通用开发习惯留给 `CLAUDE.md` / `config.yaml`，系统行为合同归入 `openspec/specs/` |

---

## 压缩结论

1. **事实与入口分离**：业务行为与变更历史永远在仓库的 `openspec/`，Claude Code 里的 `openspec` / `openspec-*` 只是触发工作流的薄入口。
2. **默认全局安装（`core` 共 7 个技能）**：新项目跑 `openspec init --tools claude` 只在仓库建 `openspec/`，6 个核心工作流技能加上自动附带的 `/openspec` 统一路由共 7 个技能装在 `~/.agents/skills/` 并链接到 `~/.claude/skills/`。
3. **需要随库共享就加 `--scope project`**：项目级技能真身在 `.agents/skills/`、链接在 `.claude/skills/`；真实规划仓执行 `init --scope project` 会自动在 `openspec/config.yaml` 写入 `skillsScope: project` 供全队识别，且项目内 `openspec update` 绝不误改本机全局技能。
4. **`CLAUDE.md` 仍归你自己**：OpenSpec 不会创建或篡改 `CLAUDE.md`，通用编码约定与正式 spec 各司其职。
5. **`lifecycle:` 管跨工具节奏，Claude Code Hooks 守硬底线**：工作流级评审与收口写进 `config.yaml` 的 `lifecycle:`（软引导、全工具共享），确定性格式化、密钥扫描与写保护交给 Claude Code Hooks（硬拦截、宿主执行）。
6. **不要手改内置 `SKILL.md`**：升级 CLI 后先 `openspec update --dry-run` 再 `openspec update` 刷新技能；项目定制一律放进 `openspec/config.yaml` 或自建独立命名的自定义 skill。
