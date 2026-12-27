# Agent Contract 与工具投递

## 一句话

OpenSpec 和 coding agent 的契约不是“OpenSpec 直接调用模型”，而是：

```text
OpenSpec 生成 agent 可读的入口文件
agent 触发入口后调用 openspec CLI
CLI 返回结构化状态和执行包
agent 用自己的 LLM 推理并写文件
```

这一层叫工具投递层更准确：OpenSpec 把同一套 workflow 投递成各 coding agent 可自动发现的标准 skills（1.x 曾同时投递工具私有的 command 文件，v2.0.0 起已全面退役）。

## profile 决定装哪些 workflow

当前 profile 逻辑在 `src/core/profiles.ts`：

```text
core   → propose / explore / apply / update / sync / archive
custom → 用户配置的 workflows
```

`getProfileWorkflows()` 只回答“启用哪些 workflow”。它不决定这些 workflow 以什么文件格式交给 agent。

## 投递：v2.x 只剩 skills

**v2.0.0 起 `delivery` 退役**（#2223），配置里不再有这一项，一律投递 skills。下面是 1.x 的形态，保留用于读旧项目：

1.x 时期 `delivery` 从 global config 读（类型定义仍留在 `src/core/global-config.ts` 以兼容旧配置读取，但不再改变安装行为）：

```text
both
skills
commands
```

repo-local `init/update` 曾根据 delivery 分流：

- `skills`：生成 skill 目录。
- `commands`：生成 command 文件。
- `both`：两者都生成。

**现在只有两个问题要回答**：
1. **装到哪一层作用域（`skillsScope`）**：v2.1.0 起新项目 `init` 默认装到本机全局（`~/.agents/skills/` + 各工具全局目录）；传 `--scope project`、已有项目级技能或（v2.4.1 起）`openspec/config.yaml` 已写 `skillsScope: project` 的项目才装在仓库内。显式 `init --scope project`（装了 ≥1 个工具且非外部 store 指针）也会自动把 `skillsScope: project` 原子写回项目 config。仅 `eve`、`promptscript` 两个工具不支持全局技能（外加 `--copilot-cloud` 需要项目作用域）。
2. **工具怎么读 skills**：项目作用域下 `.agents/skills/` 是唯一真身；33 个 `universal` 工具直接读 `.agents/skills/`，其余 54 个工具（`SKILL_LINKED_TOOL_IDS`）在各自目录下放指向真身的相对链接（Windows 或 `eve` 退化为拷贝）。

Codex 从来没有 command surface：它接收 `.agents/skills/openspec-*/SKILL.md`（早期为 `.codex/skills/`），并以 `$openspec-*` skill 调用；旧的托管 Codex prompts 会在有 replacement skill 时由 `update` 清理，`.codex` 旧 skill 树会原地迁移到 `.agents` 并保留用户定制。不要把 `/opsx:*` 当成 Codex 的调用语法。

**v1.x 的共享根**（历史）：`.agents/skills/` 曾由 `agents`（vendor-neutral）、`codex`、`zed`、`antigravity`、`amp`、`gsd` 六方共享，写入权由 `resolveSharedSkillWriters()` 仲裁（skills-native 渲染器优先；已有 `.openspec-target` marker 的 owner 优先；新根默认 Codex）。Command Code 的 skills 在 `.commandcode/skills/`、commands 在 `.commandcode/commands/opsx-<id>.md`。

**v2.0 起不再有「多方共享、互相仲裁」的问题**：`.agents/skills/` 就是唯一真身，任何工具都不再往那里写第二份内容；写入/比对由 `shared-skill-install.ts` 和 `skill-links.ts` 负责，安装动作交给运行时依赖 `skills` 包。详见 `mechanisms/02-tool-delivery.md`。

custom profile 还有 dependency expansion：只要选择 `archive` 或 `bulk-archive` 而列表中没有 `sync`，resolver 会把 `sync` 插在第一个依赖者前；已有 `sync` 不重复、不重排，返回的 profile 仍是 custom，不降级为 core。

## 根检查与 recovery 契约（v2.4.0 重构）

技能是**每台机器装一次、在任何仓库里都会被 agent 看到**的。所以每个 workflow skill 开头都有一段"这个项目到底用不用 OpenSpec"的检查。v2.4.0 把这段从"每个技能各写一遍"改成了"一处生成、全部共用"。

### 一个模板，两种语气

`src/core/templates/workflows/project-root.ts` 的 `buildProjectRootGuard()` 生成两段文本：

| 常量 | 给谁 | 语气差异 |
|---|---|---|
| `PROJECT_ROOT_GUARD` | 11 个常规 workflow skill（v2.4.2 起 `openspec-explore` 改用自有精简版 `EXPLORE_PROJECT_CHECK` + `references/project-recovery.md`） | "在第一次写之前确认根"，`stopAction` = *Stop before writing* |
| `ROUTER_PROJECT_ROOT_GUARD` | `openspec` router | "在回答项目相关问题、判断是否适用、选工作流之前确认"，`stopAction` = *Stop*；但通用帮助/安装/排障**不检查** |

改动前后：router 净增 21 行（从"末尾一段简短说明"升级为完整入口判定），workflow skill 改为统一文本（v2.4.2 瘦身后 `explore` 单独抽成短句 + 按需加载 reference，语义同源）。

### 判定顺序（五步）

```text
1. 错误里有 recovery: agent？ → 照它的 fix 做，告知用户实际做了什么，然后重试失败的命令
                                （修复失败或需要你没有的权限 → 停下报告）
   recovery: user？            → 停下，把 message 和 fix 原样给用户
   （没有这个字段 ≠ 可以自行行动）

2. root 是对象？ → 继续

3. "root": null？ → 先看 status 里的错误，别急着当成"没 init"
                     （openspec new change 这类命令本身会顺手创建根）

4. "root": null 且 status 错误以 Declared in / Invalid store declaration in 开头、
   且点名本项目的 openspec/config.yaml（或 .yml）？
   → 项目用了 OpenSpec，但声明的 store 解析不了：停下，展示 message + fix

5. 否则按"这个技能是怎么被唤起的"分两支：
   自动选中 → 收起 OpenSpec、正常回答，不提示装东西、不主动提 OpenSpec
   显式要求 → 停下并问：init / --store <id> / 不用 OpenSpec
```

第 1 步之所以排在最前，是这条设计的关键：**技能只学一条规则，不学每个错误码。** 这样将来新增一个可恢复错误，改的是 CLI 的 `recovery` 赋值，而不是 13 个技能文件。

第 4 步是 v2.4.0 修掉的一个真实坑（#2365）：在此之前，一个声明了**无法解析的 store** 的项目，会被 router 当成"这个项目没用过 OpenSpec"直接跳过——用户看到的是 agent 什么都没做，而不是一条错误。

### 还有一条硬约束

两个分支都**禁止把创建根当成副作用**：用户没要求就不跑 `openspec init`、不手写 `openspec/` 文件、不让任何命令顺手创建它。

因为 `openspec new change` 在没有根时会退化成"在当前目录隐式建根"。技能装在本机、在任意仓库里都可能被触发，这条不加就会在别人的仓库里凭空长出一个 `openspec/`。

### 检查用什么

统一是 `openspec list --json`（有 store 时带 `--store <id>`），并且**即使命令退出码非零也要读 JSON**——"没有根"这个答案本身就是通过非零退出码 + `root: null` 表达的，不是 CLI 坏了。

## skills 与 commands 的区别（command 已退场）

| 类型 | 本质 | 生成入口 | 状态 |
|------|------|----------|------|
| skill | agent 自动发现的能力说明书 | `getSkillTemplates()`、`generateSkillContent()` | **唯一形态**。真身在 `.agents/skills/openspec-*/SKILL.md` |
| command | 用户可触发的 slash/prompt 入口 | `getCommandContents()`、`generateCommands()` | **v2.0.0 起不再生成**；`generateCommands` 仍存在，但只服务于清理与漂移检测 |

skill 和 command 内容都来自 workflow template。区别在于外壳和触发方式，不在于底层 workflow 语义——所以移除 command 不改变任何 workflow 行为，只是少了一层包装。

## adapter 解决什么（1.x 生成，v2.0+ 仅用于旧文件清理）

1.x 时期，不同 coding agent 对 command 文件的位置、命名、frontmatter、正文格式要求不同，OpenSpec 把这些差异放在 `src/core/command-generation/adapters/` 的 34 个 command adapter 里：

```text
tool-agnostic CommandContent
  → CommandAdapterRegistry.get(toolId)
  → generateCommands() → adapter.getFilePath(id) + adapter.formatFile(content)
```

**v2.0.0 起 `init` 和 `update` 不再写入任何 command 文件**。这 34 个 adapter 之所以保留在源码里，是为了提供“旧版曾经把文件写在哪里、原样内容长什么样”的路径与格式知识，供 `reconcileCommandFiles()`、`released-output-sweep.ts`、`migration.ts`、`tool-detection.ts` 在升级时安全删除未改动的 1.x 命令文件（用户手工改过的会保留并提示），以及供 `resolveCommandInvocation()` 解析旧命令拼写。

## init 做什么

`InitCommand.execute()` 的系统职责可以概括成：

1. 校验目标目录和写权限，拒绝已退役工具（如 `amazon-q` → 指路 `kiro`）。
2. 处理旧版 OpenSpec 管理文件的清理和迁移。
3. 检测或交互式选择 AI 工具（87 个可选工具，支持 `--tools`）。
4. 创建 `openspec/` 基础目录（`specs/`、`changes/`、`config.yaml`）。
5. 确定技能作用域（`--tools none`、`--scope`、已有项目技能或 `openspec/config.yaml` 的 `skillsScope: project`、`OPENSPEC_SKILLS_SCOPE`、全局 `config.json` `skillsScope`、或默认 `global`），按当前 `profile` 安装标准 `SKILL.md`（全局写入 `~/.agents/skills/` 及工具全局目录前经 `global-skill-changes.ts` 保护用户编辑，并记入 `.skill-lock.json`；项目写入 `.agents/skills/` + 工具相对链接/拷贝，显式 `--scope project` 且非 `integrationsOnly` 时自动把 `skillsScope: project` 写回 `openspec/config.yaml`）。存量项目（`openspec/` 已存在）跳过交互 welcome 屏。
6. 将项目路径记入 `<globalDataDir>/projects.json`（仅供后续迁移参考，失败静默忽略）。

所以 `init` 不是单纯 mkdir。它同时建立 repo-local OpenSpec 状态根，并把 workflow skills 投递到全局或项目目录。

## update 做什么

`UpdateCommand.execute()` 的系统职责是“把已装 skills 同步到当前版本与 profile，并清扫历史遗留”：

1. **检查全局 skills 与当前目录**：若本机已安装全局 skills，**`openspec update` 不要求当前目录存在 `openspec/`**——在任意目录运行都会刷新全局 skills（在家目录运行也只刷新全局 skills，不把家目录当独立项目）；若本机尚未装全局 skills 且目标目录没有 `openspec/`，才报错提示先 `init`。
2. 在含 `openspec/` 的项目内：若检测到旧项目级 skills 且未声明 `skillsScope: project`，交互模式下询问保留在项目内（`rememberProjectSkillsAndReport()`，失败不阻断）还是迁移到全局（转投 `InitCommand({ scope: 'global' })`，不透传 `--tools` 以便编辑保护询问照常生效）。
3. 读取全局 `profile` / `workflows`（`delivery` 字段即使残留在旧 `config.json` 中也不再分流）。
4. 按当前目录是否保留项目级技能**二选一**刷新（绝不同时刷新两边）：非项目级仓刷新本机全局 skills（持 `<globalDataDir>/global-skills.lock` 锁，经 `global-skill-changes.ts` 检查用户编辑：有 `edited`/`unknown` 时默认 No 询问，`--force` 批准，拒绝/非交互则保留不动并 `exit 1`）；项目级仓仅同步本项目 `.agents/skills/` 与各工具链接，绝不触碰本机全局 skills。`--dry-run --json` 除 `asks`（v2.4.0）外另附 `globalSkills` 独立段（v2.4.1）。
5. 移除当前 profile 未选中的托管 skills，按内容指纹比对清理未修改的 1.x command 文件（`reconcileCommandFiles`）、旧版本残留文件（`findStaleReleasedFiles`）以及退役工具目录（`cleanUpRetiredTools`）。

所以 `update` 是投递层同步与清理命令（支持 `--dry-run [--json]` 预览计划）。它不负责修改 change 内容，也不负责合并 specs。

## agent runtime contract

投递文件只是入口，真正稳定的是 agent 运行时需要调用的 CLI 契约：

| agent 想知道 | 应调用 |
|--------------|--------|
| **这个项目到底用不用 OpenSpec** | **`openspec list --json`，读 `root`（非零退出码也要读）** |
| **这个错误我能不能自己修** | 看错误里的 `recovery` 字段；缺失时按技能原有分支处理 |
| 当前有哪些 change | `openspec list --json` |
| 某个 change 到哪一步 | `openspec status --change "<name>" --json` |
| 该写某个 artifact 时需要什么 | `openspec instructions <artifact> --change "<name>" --json` |
| apply 阶段该怎么做 | `openspec instructions apply --change "<name>" --json` |
| archive 阶段的项目 context / operation guidance | `openspec instructions archive --change "<name>" --json` |
| 可用 schema/templates | `openspec schemas --json`、`openspec templates --json` |

这组命令比具体 slash command 前缀更稳定。前缀只是工具交互习惯，runtime contract 是 CLI JSON。

## 和其他专题的边界

- 想看每个 CLI JSON 字段：去 `../spec_cli/`。
- 想看 schema 如何影响 instructions：去 `../schema/`。
- 想看默认 spec-driven 下某条 workflow 如何执行：去 `../internal-spec-driven/`。

## 源码入口

| 主题 | 入口 |
|------|------|
| profile | `src/core/profiles.ts` |
| **技能共用的根检查文本** | `src/core/templates/workflows/project-root.ts`（`buildProjectRootGuard()`、`PROJECT_ROOT_GUARD`、`ROUTER_PROJECT_ROOT_GUARD`） |
| **`recovery` 的产生处** | `src/core/root-selection.ts` 的三个 dedicated 错误（详见 `../multi-repo/04`） |
| global config | `src/core/global-config.ts`、`src/core/config-schema.ts`、`src/core/config-values.ts`、`src/commands/config-read.ts`（v2.4.1 只读快路径） |
| init | `InitCommand` in `src/core/init.ts` |
| update | `UpdateCommand` in `src/core/update.ts`、`src/core/update-plan.ts` |
| skill 安装、编辑保护与作用域 | `src/core/skill-installer.ts`、`src/core/global-skills.ts`、`src/core/global-skill-changes.ts`（v2.4.1）、`src/core/project-skills-scope.ts` |
| skill 模板与链接 | `src/core/shared/skill-generation.ts`、`src/core/shared/shared-skill-install.ts`、`src/core/shared/skill-links.ts` |
| workflow templates | `src/core/templates/workflows/` |
| 旧 command adapters（清理用） | `src/core/command-generation/`、`src/core/shared/command-reconcile.ts` |
| tool registry | `AI_TOOLS` in `src/core/config.ts` |
