# 02 · 起步：Claude Code、Codex 与 DSH 多工具落地

> 这一篇解决的不是抽象概念，而是把 OpenSpec 放进 **Claude Code**、**Codex** 或 **DSH（DeepSeek Harness）**（乃至三者同仓混用）后，本机目录、项目目录、技能投递、调用拼法与宿主钩子边界到底长什么样（适用 openspec 2.4.2，`skills@1.10.1`）。

---

## 先把最容易想错的地方说透

很多团队第一次在 Claude Code、Codex 或 DSH 里接入 OpenSpec，容易掉进四个直觉误区：

- 以为 `.claude/skills/`、`.codex/` 或 `.dsh/` 里的文件就是 OpenSpec 本体
- 以为 `CLAUDE.md` 或 `AGENTS.md` 会被 OpenSpec 接管或塞满工作流提示词
- 以为跑完 `openspec init` 后，业务仓库工作树里一定会多出一堆隐藏技能目录
- 以为团队同时用 Claude Code、Codex 和 DSH，就得在仓库里维护三份互不兼容的 spec 与技能副本

其实都不对。**无论团队使用哪款 coding agent，OpenSpec 始终坚持把工程资产拆成彻底解耦的两层：项目事实永远留在仓库的 `openspec/`（所有工具唯一共享真相），而各工具入口层只是一组由 `.agents/skills/` 单一真身投递出来、随时可重建升级的 `openspec` / `openspec-*` skills。**

### 三款工具一屏对照总表

底层由 `skills@1.10.1` 从已安装的 `@fission-ai/openspec` 内置模板离线写入（无需联网或 Git clone）。三款主力工具在 OpenSpec v2.4.2 里的真实运行时行为如下：

| 对比维度 | Claude Code | Codex | DeepSeek Harness（DSH） |
|---|---|---|---|
| **`--tools` ID** | `claude`（映射 `claude-code`） | `codex`（映射 `codex`） | `dsh`（映射 `universal` 通用目标） |
| **工具分类** | **skill-linked**（需独立目录链接） | **universal**（直读共享目录） | **universal**（直读共享目录） |
| **`global` 默认落盘** | `~/.agents/skills/` 真身 + 软链至 **`~/.claude/skills/`** | 直接读取 **`~/.agents/skills/`**（无额外链接） | 直接读取 **`~/.agents/skills/`**（DSH 第 5 级默认发现根） |
| **`project` 落盘**（`--scope project`） | `.agents/skills/` 真身 + 相对软链至 **`.claude/skills/`**；`.openspec-target` 记 **`claude own-files`** | 直读 **`.agents/skills/`**（无 `.codex/skills/`）；`.openspec-target` 记 **`codex`** | 直读 **`.agents/skills/`**（无 `.dsh/skills/`）；`.openspec-target` 记 **`dsh`** |
| **技能调用写法** | **`/openspec-propose`**、`/openspec`（或自然语言） | **`$openspec-propose`**、**`$openspec`**、`/skills` 或 Desktop 侧栏（**不认 `/openspec-*`**） | **`/openspec-propose`**、`/openspec` 或自然语言自动匹配 |
| **宿主项目指令文件** | `CLAUDE.md`（OpenSpec 绝不创建或改写） | `AGENTS.md` 与 `~/.codex/AGENTS.md`（OpenSpec 绝不改写） | 原生同时读取 **`AGENTS.md` & `CLAUDE.md`**（OpenSpec 绝不改写） |
| **宿主硬门禁 / 钩子** | `.claude/settings.json` / `~/.claude/settings.json`（`exit 2` 阻断） | `.codex/hooks.json`（`exit 2` 阻断 + `/hooks` 哈希信任）+ `~/.codex/config.toml` | `cordis.patch.yml` 挂载 `dsh-hook-protocol` 或 **`dsh-hooks-claude-code` / `dsh-hooks-codex`** 桥接包 |
| **旧版历史目录迁移** | `update` 按指纹清理 1.x `.claude/commands/opsx/*` | `update` 自动迁移旧 `.codex/skills/` 至 `.agents/skills/`（并按指纹清理旧 `~/.codex/prompts/`） | **旧 `.dsh/skills/` 优先级高于 `.agents/skills/`**；`update` 自动清理未改动旧副本并报告手改文件 |

---

## 双作用域投递拓扑与「三工具同仓共处」

OpenSpec 用 **`profile`** 控制安装多少工作流技能（默认 **`core` profile** 安装 **7 个技能**，另有可选 `custom` profile 最多 13 个技能，详见 [20](20-定制-架构边界与约束归位.md)）：`core` 包含 6 个核心工作流技能（`explore`、`propose`、`apply-change`、`update-change`、`sync-specs`、`archive-change`），加上任意非空 profile 自动附带的统一入口路由技能 `openspec`（携带 `references/answers.md`、`references/where-things-stand.md`、`references/project-config.md` 三份按需速查）。

先用一张架构图把双作用域投递拓扑与后文的四方钩子分工钉死：

![Claude Code、Codex 与 DSH 三工具投递拓扑与双层钩子分工](figures/02-three-agents-delivery.svg)

一条命令即可让三款工具在同一仓库里**零重复共处**：

### 方式 1：默认全局作用域（`global` scope，推荐绝大多数团队）

```bash
cd buildflow
openspec init --tools claude,codex,dsh
```

默认采用 **`global` 作用域**——技能在本机只落盘一份，跨所有本地仓库共享；业务仓库保持极度干净，提交进 Git 的只有 `openspec/`：

```text
buildflow/                           # 仓库内：进 Git 的只有 openspec/
├── CLAUDE.md / AGENTS.md            # 团队自己的宿主指令（OpenSpec 不创建也不改写）
├── src/ & tests/
└── openspec/
    ├── config.yaml
    ├── specs/
    └── changes/archive/

~/.agents/                           # 本机全局唯一真身（三工具共用，不入项目 Git）
├── .skill-lock.json                 # 全局技能锁与内容哈希（或 $XDG_STATE_HOME/skills/）
└── skills/
    ├── openspec/                    # 统一路由入口（SKILL.md + 3 份 references/）
    └── openspec-*/SKILL.md          # 6 个 core 工作流技能真身（Codex & DSH 直接读取）

~/.claude/skills/openspec* -> ../../.agents/skills/openspec*   # 仅 Claude Code 需要软链
```

### 方式 2：项目作用域（`--scope project`，随仓库版本化共享）

当团队需要按仓库锁死技能版本，或接入了读不到开发者主目录的云端代理（如 GitHub Copilot coding agent）时，显式指定 `--scope project`：

```bash
cd buildflow
openspec init --scope project --tools claude,codex,dsh
```

此时技能唯一真身落在仓库 `.agents/skills/`，仅 Claude Code 在 `.claude/skills/` 建立相对软链（Windows 自动降级为文件拷贝），Codex 与 DSH 直接读取 `.agents/skills/`，**不生成 `.codex/skills/` 或 `.dsh/skills/`**：

```text
buildflow/
├── openspec/
│   ├── config.yaml                  # 真实规划仓自动写入 skillsScope: project
│   ├── specs/
│   └── changes/
├── .agents/skills/
│   ├── .openspec-target             # 记录 3 行：claude own-files / codex / dsh
│   ├── openspec/                    # 统一路由入口（SKILL.md + 3 份 references/）
│   └── openspec-*/SKILL.md          # 6 个 core 工作流技能真身
└── .claude/skills/openspec* -> ../../.agents/skills/openspec*
```

两条工程细节务必记准：

- **`.agents/skills/.openspec-target`**：告诉后续 `openspec update` 本仓启用了哪些工具——带独立目录链接的记为 `claude own-files`（删掉 `.claude/skills/` 后重跑 `update` 会自动移除该工具），直读共享目录的仅记工具名 `codex`、`dsh`。
- **`skillsScope: project` 自动持久化与严格隔离**：在常规规划仓运行 `openspec init --scope project`（且安装至少一个工具；多仓纯指针仓除外，见 [32](32-规模化-多仓协作-store-presets-与并行-checkout.md)）时，CLI 自动把 `skillsScope: project` 写入 `openspec/config.yaml`；已有项目级技能的仓库在交互运行 `openspec update` 并选择 **Keep in this project** 时同样会写入该字段。队友 fresh checkout 后跑 `openspec update` 会直接沿用项目作用域，且**严格只刷新本项目、绝不触碰本机全局技能**。机器级默认作用域可用 `openspec config set skillsScope project|global` 设定，单次命令可用环境变量 `OPENSPEC_SKILLS_SCOPE=project|global` 覆盖。

| 团队场景 | 推荐作用域 | 原因 |
|---|---|---|
| 日常本地多仓库研发、多人混用 Claude / Codex / DSH | **`global`（默认）** | 本机一份真身跨仓共用，业务仓库零工具噪音 |
| 需按仓库锁死技能文本、容器隔离或接入云端 coding agent | **`project`（`--scope project`）** | 技能随代码入 Git，无个人主目录的环境也能直接读取 |
| 同机同时参与全局仓库与项目级仓库 | 两者自然并存 | 项目级仓跑 `openspec update` 绝不误动全局技能 |

---

## 逐工具落地要点与专属细节

### 1. Claude Code（`--tools claude`）

- **链接与 Windows 协同**：项目作用域下 `.claude/skills/openspec*` 是指向 `../../.agents/skills/openspec*` 的相对软链；Windows 本机 `init --scope project` 会自动退化为普通文件拷贝，如果由 macOS/Linux 提交了软链进 Git，Windows 队友 clone 前需开启 `git config --global core.symlinks true` 与系统开发者模式（否则 `openspec update` 会自动把文本指针替换为文件拷贝）。
- **`CLAUDE.md` 与 `openspec/` 分工**：`CLAUDE.md` 写通用开发习惯、构建命令与仓库结构导航；项目级 OpenSpec 长期规范写 `openspec/config.yaml`；正式系统行为合同归 `openspec/specs/`。OpenSpec 永不触碰 `CLAUDE.md`。
- **硬门禁落点**：不可绕过的安全红线（禁改 `.env`、写后自动格式化/typecheck、拦截高危 Bash 命令）放进 `.claude/settings.json` 或 `~/.claude/settings.json` 的 `PreToolUse` / `PostToolUse` / `Stop` Hooks。**特别注意退出码语义**：Claude Code 中**仅退出码 `2`** 会物理阻断工具调用并把 `stderr` 反馈给模型；`exit 1` 等其余非零退出码默认属于**非阻断错误（fail-open）**，安全脚本务必显式 `exit 2`。

### 2. Codex（`--tools codex`）

- **最易踩的调用拼法差异**：在 Codex CLI 与 IDE 扩展里，**必须使用 `$openspec-propose`、`$openspec-apply-change`、`$openspec` 或运行 `/skills` 选择器**；Codex **不识别 `/openspec-propose`**。在 Codex Desktop 中则从侧栏 **Skills** 面板点选对应技能。OpenSpec 技能内部互引使用裸技能名（如 `openspec-apply-change`），Codex 会自动按 `$` 语法承接。
- **共享直读与旧路径迁移**：Codex 属于 `universal` 工具，全局直读 `~/.agents/skills/`、项目直读 `.agents/skills/`。旧版 OpenSpec 曾写入的 `.codex/skills/` 与全局 `~/.codex/prompts/opsx-*.md` 等历史文件，运行 `openspec update` 时会自动按指纹迁移或清理未改动副本。
- **指令文件与硬门禁**：通用指令放在项目根 `AGENTS.md` 或 `~/.codex/AGENTS.md`（OpenSpec 绝不改写）；沙箱与审批策略配置在 `~/.codex/config.toml`；事件级硬钩子配置在 `.codex/hooks.json` 或 `~/.codex/hooks.json`（支持 `SessionStart`、`PreToolUse`、`PostToolUse`、`Stop`，脚本返回退出码 **`2`** 强行阻断）。**特别注意**：Codex 为防恶意仓库自动执行脚本，新增或修改项目级 `hooks.json` 后**必须在交互界面通过 `/hooks` 完成密码学哈希信任确认**，钩子才会真正生效。

### 3. DeepSeek Harness · DSH（`--tools dsh`）

DSH 基于 **Cordis 插件架构**，技能由 `@deepseek-ai/dsh-tool-skill` 与 `@deepseek-ai/dsh-client-ui-skill` 驱动，支持直接输入空格分隔的 **`/openspec-propose`**、**`/openspec`** 或自然语言自动触发，并原生同时读取项目里的 **`AGENTS.md` 与 `CLAUDE.md`**。落地 DSH 必须吃透三条专属机制：

1. **5 级技能发现优先级与 `.git` 根陷阱**：DSH 按以下顺序扫描技能（先命中者覆盖同名后序技能）：
   ```text
   1. <gitRoot>/.dsh/skills/        ← 最高优先（历史旧副本会遮蔽 .agents/skills/！）
   2. <gitRoot>/.agents/skills/     ← OpenSpec --scope project 写入位置
   3. customSkillDirs               ← 额外声明的自定义目录（用于嵌套子项目）
   4. ~/.dsh/skills/                ← 用户级 DSH 专属技能
   5. ~/.agents/skills/             ← OpenSpec global 默认写入位置
   ```
   **嵌套子项目必配 `customSkillDirs`**：DSH 永远以**最近的 `.git` 祖先目录**作为项目根（非 Git 目录才退回当前工作目录）。如果你的 OpenSpec 位于大型 Git 仓库的某个子目录（如 `packages/buildflow/`），在该子目录跑 `--scope project` 写出的 `packages/buildflow/.agents/skills/` 不会被 DSH 自动扫到——必须把它的**绝对路径**加进 DSH 的 `customSkillDirs`（且若 `.git` 根下存在同名技能，根级仍优先）。
2. **旧版 `.dsh/skills/` 遮蔽风险（勿手动软链 `.dsh/skills/`）**：因为 `<gitRoot>/.dsh/skills/` 优先级高于 `.agents/skills/`，如果仓库里残留了 OpenSpec 2.0 之前写入的 `.dsh/skills/openspec-*`，DSH 会一直加载过期的旧技能——跑一次 `openspec update` 即可自动清理未改动旧副本并报告手改残留。同时注意：`openspec init --tools dsh` 因底层复用 `universal` 通道，结束时会打印一句通用的“若工具需要自有目录请参考软链文档”提示——**DSH 用户切勿据此手建 `.dsh/skills/` 软链**，它本身已原生读取 `.agents/skills/`。
3. **配置分层与 Claude / Codex Hooks 零成本桥接**：DSH 运行时 profile 位于 `$DSH_HOME/profiles/<name>/`——其中的 **`cordis.yml` 属于自动管理文件，切勿直接手改**；所有自定义插件与覆盖项应写入同级 **`cordis.patch.yml`**（全局偏好在 `~/.dsh/settings.yaml`），排查生效配置直接跑 **`dsh --dump-config`**。更实用的是，DSH 官方提供了 **`@deepseek-ai/dsh-hooks-claude-code`** 与 **`@deepseek-ai/dsh-hooks-codex`** 两个兼容桥接插件：在 `cordis.patch.yml` 挂载后，DSH 可以直接执行团队仓库里现有的 `.claude/settings.json` 或 `.codex/hooks.json` 硬钩子，**多工具团队不必维护两套安全拦截脚本**。

---

## `/openspec` 统一路由入口与背后的 CLI 调用链

三款工具共享同一套路由入口（Claude Code / DSH 输入 `/openspec`，Codex 输入 `$openspec`），用于四种高频场景：

| 你在对话框里怎么说 | `/openspec`（`$openspec`）实际做什么 |
|---|---|
| **拿不准该用哪个 skill**：`/openspec 帮我给 BuildFlow 施工任务加 CSV 导出` | 按内置路由表识别意图，转交 `openspec-propose` 执行 |
| **盘点项目现状**：`/openspec 现在进度到哪了？下一步做什么？` | 按需读 `references/where-things-stand.md`，跑 `openspec list --json` / `status --json` 汇总现状，**等你确认才动手** |
| **问配置或改 `config.yaml`**：`/openspec 给 tasks 加一条必须含验收命令的规则` | 问答读 `references/answers.md`；凡写/改 `openspec/config.yaml` 一律改读 `references/project-config.md`（多仓外置 store 场景会先确认目标 `<store_id>`，见 [32](32-规模化-多仓协作-store-presets-与并行-checkout.md)） |
| **一次串跑多步**：`/openspec 把 add-task-csv-export 实现完，然后归档` | 依次执行 `apply-change` → `archive-change`；遇到需确认或阻塞立刻停步汇报 |

> **缺失技能严停契约**：如果请求触发了当前 profile 未安装的技能（例如 `core` 下想跑 `verify`），路由会**停在该步**并提示你运行 `openspec config profile` + `openspec update` 补装，绝不私自用零散 CLI 硬替。

*(以下时序图供想了解幕后机制的读者按需速览——初学阶段只需知道三款工具驱动同一条 CLI 链路即可；其中 `lifecycle:` 为可选的工作流检查点机制，详见 [22](22-定制-工作流钩子与扩展注入.md)。)*

无论你在 Claude Code / DSH 里输入 `/openspec-propose add-task-csv-export`，还是在 Codex 里输入 `$openspec-propose add-task-csv-export`，底层驱动的都是**完全一致的多步 CLI 交互链路**（并没有一条 `openspec propose` 子命令）：

```mermaid
sequenceDiagram
    participant User as 用户
    participant Agent as Claude Code / Codex / DSH
    participant CLI as openspec CLI
    participant Files as openspec/

    User->>Agent: /openspec-propose 或 $openspec-propose add-task-csv-export
    Agent->>CLI: openspec instructions create --json
    CLI->>Files: 读取 config.yaml（context 与可选 lifecycle）
    CLI-->>Agent: 返回权威 root、context 与 create lifecycle 清单

    opt 配置了 change.create.before
        Agent->>Agent: 按 suggest/auto 执行创建前动作
    end

    Agent->>CLI: openspec new change add-task-csv-export
    CLI->>Files: 创建 changes/add-task-csv-export/ 与 .openspec.yaml
    CLI-->>Agent: 返回新 change 路径与 schema

    opt 配置了 change.create.completed
        Agent->>Agent: 写入任何 artifact 前执行创建后动作
    end

    Agent->>CLI: openspec status --change add-task-csv-export --json
    CLI->>Files: 解析 schema DAG 与已完成 artifact
    CLI-->>Agent: 返回 applyRequires 与当前 ready 列表

    Agent->>CLI: openspec instructions proposal --change add-task-csv-export --json
    CLI->>Files: 读取模板 + config.yaml 的 context/rules
    CLI-->>Agent: 返回结构化写作任务单（含绝对输出路径）

    Agent->>Agent: 结合真实代码库起草各份 artifact
    Agent->>Files: 依次写入 proposal.md / specs / design.md / tasks.md
    Agent-->>User: 汇报规划结果，停在规划边界等待审查（不直接改代码）
```

*(若面对旧版 CLI 返回的 `instructions create --json` 缺 `root` 字段，技能会自动回退至 `openspec context --json` 定位规划根。)*

---

## 协作钩子与三宿主硬门禁分工速览

对照开篇架构图 Part 2，先建立一个顶层直觉：OpenSpec 在 `openspec/config.yaml` 中提供的 **`lifecycle:`** 用于在建单、实施、归档前后挂接跨工具的业务检查点（软引导），而零容忍的安全底线与格式化拦截下沉到各宿主原生 Hooks 与 CI（硬阻断）——完整检查点契约与配置范本见 [22 · 工作流钩子与扩展注入](22-定制-工作流钩子与扩展注入.md)。

| 维度 | OpenSpec `lifecycle:` | Claude Code Hooks | Codex Hooks & 沙箱 | DSH Cordis Hooks |
|---|---|---|---|---|
| **配置落点** | `openspec/config.yaml` | `.claude/settings.json` | `.codex/hooks.json` + `config.toml` | `cordis.patch.yml` |
| **作用范围** | **全工具共享** | Claude Code 专属 | Codex 专属 | DSH 原生 + **可桥接复用 Claude/Codex Hooks** |
| **强制力度** | 配置校验 Hard，动作执行 **Soft** | **Hard**（`exit 2` 阻断，其余非零默认非阻断） | **Hard**（`exit 2` 阻断 + `/hooks` 哈希信任） | **Hard**（Cordis 钩子协议 + 桥接执行） |

---

## 日常维护（`init` / `update`）与三工具高频踩坑表

升级 OpenSpec CLI 或用 `openspec config profile` 增删工作流后，按两步安全刷新：

```bash
openspec update --dry-run   # 先预演新增、更新与清理清单，不落盘
openspec update             # 正式刷新技能并与当前 CLI 版本对齐
```

六条必知维护行为：
1. **空目录自动写 `.gitkeep`**：`init` 给空目录放 `.gitkeep` 防 Git 丢结构，重跑不覆盖已有文件。
2. **受管 `openspec-*` 目录整目录刷新**：`update` 会整体覆盖内置 `SKILL.md` 对齐新版本；项目定制一律放进 `openspec/config.yaml` 或新建独立命名的自定义 skill。
3. **全局技能编辑保护**：`global` 作用域检测到手改过的内置技能时，覆盖或删除前默认询问确认（默认 `No`，仅 `--force` 强制；非交互模式拒覆并退出 `1`）；升级前可用 `openspec update --dry-run --json` 检查 `globalSkills` 字段。
4. **项目级与全局严格隔离**：在项目级仓库运行 `openspec update` 绝不触碰本机全局技能；全局过期时只提醒到项目外单跑 `openspec update`。
5. **按需提示重启与可选工作流提醒**：仅实际写入需要重载窗口的 IDE（如 Cursor、Kiro）时 CLI 才提示重启，终端 CLI 重开会话即可；`init` / `update` 结尾会列出未启用的可选工作流，提示按需用 `openspec config profile` 开启。切勿把模型密钥或代理写进 `openspec/config.yaml`。
6. **完整升级流程参考**：两段式升级与逐版变化见 [`_faq_on_digested/16` · CLI 与项目升级指南](../_faq_on_digested/16_upgrade-openspec-cli-and-projects/answer.md)。

### 三工具落地最容易踩的 7 个坑

| 坑 | 典型现象 | 根因 | 正确做法 |
|---|---|---|---|
| **在 Codex 里敲 `/openspec-propose` 没反应** | 斜杠输入被当普通文本或报未知命令 | Codex 不认 `/openspec-*` | 改用 **`$openspec-propose`**、`/skills` 或 Desktop 侧栏 |
| **嵌套子项目里 DSH 找不到 OpenSpec 技能** | 子目录跑了 `--scope project`，DSH 里无技能 | DSH 只扫描最近 `.git` 根的 `.agents/skills/` | 把 `<nested>/.agents/skills/` 绝对路径加入 DSH 的 `customSkillDirs` |
| **DSH 升级后一直跑旧版技能指令** | 跑完 `update` 行为仍是老版本 | 仓库残留 1.x `.dsh/skills/`，其优先级高于 `.agents/skills/` | 运行 `openspec update` 清理未改动旧副本，并手工核对手改残留 |
| **脚本断言仓库里有 `.claude/skills/` 失败** | 新仓跑 `init --tools claude` 后工作树只有 `openspec/` | 默认采用 `global` 作用域，技能装在 `~/.agents/skills/` | 需随库提交或配云代理时显式加 `--scope project` |
| **Codex 项目加了 `.codex/hooks.json` 却不触发** | 钩子脚本明明存在但完全没跑 | Codex 强制要求对新/改钩子做哈希审批 | 在 Codex 交互会话里运行 `/hooks` 完成信任确认 |
| **手改 `cordis.yml` 或内置 `openspec-*/SKILL.md`** | 升级 DSH profile 或跑 `openspec update` 后改动全丢 | 两者均为受管自动生成文件 | DSH 覆写进 `cordis.patch.yml`；OpenSpec 定制写进 `config.yaml` 或新建独立 skill |
| **把硬安全底线寄托在 `lifecycle:` 上** | 期待 `lifecycle:` 物理阻断写 `.env` 或漏跑格式化 | `lifecycle:` 是软引导，CLI 零子进程 | 硬拦截交给 Claude `settings.json` / Codex `hooks.json` / DSH 桥接 + CI |

---

## 压缩结论

1. **三工具共享同一份事实层与技能真身**：业务事实永远在仓库 `openspec/`，Claude Code、Codex 与 DSH 共用同一份 `.agents/skills/`（仅 Claude Code 多一层软链），零重复维护。
2. **默认 `global` 保持仓库干净，按需 `--scope project` 随库锁版本**：真实规划仓加 `--scope project` 会自动写入 `skillsScope: project`，且项目内 `openspec update` 绝不误改本机全局技能。
3. **记准三款工具的调用与发现差异**：Claude Code 与 DSH 用 `/openspec-*`，**Codex 必须用 `$openspec-*` 或 `/skills`**；DSH 按最近 `.git` 根扫描，嵌套子项目须配 `customSkillDirs` 并警惕旧 `.dsh/skills/` 遮蔽。
4. **`CLAUDE.md` 与 `AGENTS.md` 仍归你自己**：OpenSpec 绝不创建或篡改宿主指令文件，通用工程习惯与正式 spec 基线各司其职。
5. **钩子双层互补，DSH 还能直接桥接复用**：跨工具业务节点走 `openspec/config.yaml` 的 `lifecycle:`；硬拦截交宿主原生 Hooks（DSH 可通过 `dsh-hooks-claude-code` / `dsh-hooks-codex` 直接复用团队已有配置）。
6. **升级前先 `--dry-run`，绝不手改受管文件**：内置 `openspec-*/SKILL.md` 与 DSH `cordis.yml` 都会被刷新覆盖，所有团队定制分别沉淀进 `openspec/config.yaml` 与 `cordis.patch.yml`。
