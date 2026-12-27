# 99 · FAQ：常见问题

> 这一篇汇总了新手与进阶用户在落地时最常问的 45 个问题，按六大主题 30 秒速查（适用 openspec 2.4.2）。
> **阅读分工**：本页负责**快速定性与跳回手册章节**；如需带源码锚点、43 张架构/流程 SVG 与生产踩坑深挖的专题解答，请直达 [`_faq_on_digested/README.md`](../_faq_on_digested/README.md)（19 个深度专题）。

![99 · FAQ 45 问六区速查地图与深度专题路由](figures/99-faq-router-map.svg)

---

## 基础概念

### Q1: OpenSpec 到底是什么？

**A**: **OpenSpec 是一个“先把 change 讲清楚，再去写代码，最后把增量行为沉淀回正式基线”的宿主无关协作层。** 它把一次改动拆成几份能讨论、能校验、能归档的文本文件（`proposal.md` / `specs/` / `design.md` / `tasks.md`）。快速上手流程见 [01 初级·先把 OpenSpec 用起来](01-初级-先把-openspec-用起来.md)。

### Q2: OpenSpec 和传统文档有什么区别？

**A**: 传统 PRD 是“写完锁死或迅速腐烂”，OpenSpec 是“边做边修、归档合入基线”。它用 delta spec 只表达本次增量变化（`ADDED` / `MODIFIED` / `REMOVED` / `RENAMED`），不用每次重写整份系统说明书。三层模型详见 [10 中级·把核心概念真正串起来](10-中级-把核心概念真正串起来.md)。

### Q3: 我必须用 AI 工具吗？

**A**: 不是必须的。你可以纯手工编辑 Markdown 并用终端 `openspec` CLI 校验和归档，但配合支持 Agent Skills 的 AI 工具效率最高。当前内置支持 **87 个 AI 工具目标**（含 Claude Code、Codex、Cursor、GitHub Copilot、Zed Agent、OpenCode、Cline、Kiro、Devin Desktop、Antigravity、Amp、GSD、DeepSeek Harness、Warp、Grok Build 以及通用兜底目标 `--tools agents`）。完整列表以 `openspec init --help` 为准，架构详见 [90 附录·给机器看的 Agent 协议](90-附录-给机器看的-agent-协议.md)。

---

## 命令与工作流

### Q4: `openspec` CLI 与 `/openspec-*` 技能是什么关系？

**A**:
- **`openspec` CLI**：终端里的确定性运行时与状态引擎（如 `openspec status`、`openspec instructions`、`openspec validate`、`openspec archive`）；终端里**没有** `openspec propose` 子命令。
- **`openspec-*` 技能**：宿主侧唯一的工作流投递形态（Claude Code、Cursor、Zed 用 `/openspec-propose`，Codex 用 `$openspec-propose`，也可自然语言触发）；背后由 agent 按序调用 `openspec instructions create`、`new change`、`status` 与 `instructions <artifact>` 完成落盘。

分层与机器协议详见 [50 实战·Claude Code 里的 OpenSpec 到底怎么落地](50-实战-claude-code-里的-openspec-到底怎么落地.md) 与 [90 附录·给机器看的 Agent 协议](90-附录-给机器看的-agent-协议.md)；1.x `/opsx:*` 迁移见 [从 1.x 升级到 2.x](#从-1x-升级到-2x)。

### Q5: `/openspec` 路由技能是做什么用的？

**A**: 只要 profile 至少启用 1 个工作流，OpenSpec 就会自动安装统一入口技能 `openspec`（附 `references/answers.md`、`references/where-things-stand.md` 与专管 `openspec/config.yaml` 写入/编辑的 `references/project-config.md`）。当你不确定该用哪个工作流、想问“现在进行到哪一步”或一次下达多步请求（如“实现然后归档”）时，直接调用 `/openspec`（Codex 为 `$openspec`）即可。若请求所需的技能未安装，路由器会停在该步之前并引导你运行 `openspec config profile` 与 `openspec update` 补装，绝不用裸 CLI 硬替。详见 [01](01-初级-先把-openspec-用起来.md) 与 [90](90-附录-给机器看的-agent-协议.md)。

### Q6: 我必须按 propose → apply → archive 的死顺序走吗？

**A**: 不必死板锁阶段。这是推荐主干，但你在 `apply` 写代码时发现原设计不成立，随时可以回头用 `/openspec-update-change` 或手改修正 `proposal.md` / `design.md` / `specs/` / `tasks.md`——这就是 **"Actions, not phases"**。当实现所需范围超出当前 spec 承诺时，apply 工作流要求停下来摊开新增范围，而不是私自缩水或硬塞。详见 [11 中级·定位节奏与边界](11-中级-定位节奏与边界.md)。

### Q7: 什么时候该用 `core` profile，什么时候用 `custom`？

**A**:
- **`core`**（默认，6 个工作流 + 自动附带 `/openspec` 路由 = **7 个技能**）：`propose` / `explore` / `apply` / `update` / `sync` / `archive`，足以覆盖绝大多数个人与团队日常研发。
- **`custom`**（最多 12 个工作流 + `/openspec` = **最多 13 个技能**；选空则装 **0 个**）：按需增选 `new` / `continue` / `ff` / `verify` / `bulk-archive` / `onboard`，适合需要逐个 artifact 推进或独立合规校验的复杂项目。
- **切换方式**：终端运行 `openspec config profile`，再按提示或运行 `openspec update` 刷新技能。详见 [01](01-初级-先把-openspec-用起来.md) 与 [52](52-实战-如何正确修改-artifacts.md)。

### Q8: `custom` profile 只选了 `archive`，为什么还自动装上了 `sync`？

**A**: `archive` 与 `bulk-archive` 在工作流内部依赖 `sync` 的 delta spec 合并能力，CLI 会在第一个依赖项前自动补入 `sync`（已有则不重复、不打乱顺序），确保归档技能完整可用。profile 与工作流边界详见 [21 高级·config、schema 与项目边界](21-高级-config-schema-与项目边界.md)。

---

## specs、changes 与 artifacts

### Q9: `specs/` 一开始是空的吗？

**A**: 是的，完全正常。`openspec init` 后 `openspec/specs/` 为空；完成第一个 change 并执行 `archive`（或 `sync`）后，正式基线才会从 delta spec 自动生长出来，无需预先手写全套 `specs/`。从零建立首版基线见 [53 实战·从零开始设计一个较复杂系统](53-实战-从零开始设计一个较复杂系统.md)。

### Q10: 我要手动直接改 `openspec/specs/` 吗？

**A**: 日常迭代通常不直接手改主 `specs/`，而是在 `changes/<name>/specs/<capability-path>/spec.md` 写 delta spec，再通过 `archive`（或并行开发时的 `/openspec-sync-specs`）合并回 `openspec/specs/`。若改动纯属内部重构、工具链或文档维护且无外部可观察行为变化，在 `.openspec.yaml` 中声明 `skip_specs: true`（此时 `specs/` 下不得存在任何文件）。详见 [10 中级·把核心概念真正串起来](10-中级-把核心概念真正串起来.md)。

### Q11: delta spec 和正式 spec 有什么区别？

**A**:
- **delta spec**：位于 `changes/<name>/specs/<capability-path>/spec.md`，只描述本次增量变化（`## ADDED` / `MODIFIED` / `REMOVED` / `RENAMED Requirements`；仅新建 capability 时首段加不少于 50 字符的 `## Purpose`）。
- **正式 spec**：位于 `openspec/specs/<capability-path>/spec.md`，描述系统当前正式承认的行为合同（`## Purpose` + `## Requirements`）。

正反示例详见 [10 中级·把核心概念真正串起来](10-中级-把核心概念真正串起来.md)。

### Q12: `REMOVED` 标记什么时候用？

**A**: 下线旧功能或废弃行为合同时使用。标题 `### Requirement: <name>` 必须与主 spec 精确一致，并在下方写明 **`**Reason**`**（为何移除）与 **`**Migration**`**（替代方案或迁移路径）。完整案例见 [51 实战·从一个真实 change 走完整条主线](51-实战-从一个真实-change-走完整条主线.md)。

### Q13: `/openspec-verify-change` 怎么核对 `REMOVED` 的基线？

**A**: 先按**精确规范化名称**（大小写敏感；仅剥离前有空白的闭合 `#` 串，保留 `C#` 等名称）在主 spec 里找基线；若主 spec 已不存在该条（如已提前 sync），则回查该 spec 的 Git 历史。两者都拿不到带正文/scenario 的有效基线时，该条 Spec Coverage 标为 **not verified** 并跳过代码搜索，绝不假装通过。详见 [26 高级·治理边界与漂移维护](26-高级-治理边界与漂移维护.md)。

### Q14: 为什么要有 `proposal` / `specs` / `design` / `tasks` 这四份文件？

**A**: 四份 artifact 各守一道边界：`proposal.md` 守立项动机、影响域（`Capabilities`）与不做项；`specs/` 守外部可观察行为合同与验收 scenario；`design.md` 守架构选型、权衡与回滚策略；`tasks.md` 守带验证标准的实施步骤。详见 [10 中级·把核心概念真正串起来](10-中级-把核心概念真正串起来.md)。

### Q15: 怎么判断一句话该放 spec 还是 design？

**A**: 快筛标准：**如果换一种内部实现方式，用户或下游调用方能不能感知到变化？** 能感知到（如“点击导出下载当前筛选结果的 CSV”）放 **spec**（What）；感知不到（如“同步流式输出还是异步队列”）放 **design**（How & Why）。详见 [10](10-中级-把核心概念真正串起来.md) 与 [51](51-实战-从一个真实-change-走完整条主线.md)。

### Q16: `proposal.md` 里的 `Out of Scope` 有什么用？

**A**: 专门给人和 AI 画停火线。内置模板必填的是 `## Why`、`## What Changes`、`## Capabilities`、`## Impact` 四节；在此基础上补一节具体的 `## Out of Scope`，能有效阻止 AI 顺手塞入旁支需求。修改示范见 [52 实战·如何正确修改 Artifacts](52-实战-如何正确修改-artifacts.md)。

---

## archive 与冲突处理

### Q17: archive 是自动的还是手动的？AI 技能和终端 CLI 有什么区别？

**A**: 必须显式触发（`tasks.md` 全勾完时的 `all_done` 只是提醒复核/验证，绝不会自动归档），且分两条路径：
- **AI 助手推荐路径（`/openspec-archive-change`）**：读取 `instructions archive` 并处理 `change.archive.before`、内联调用 `openspec-sync-specs` 合并 delta spec、跑 `openspec validate --specs`、移入 `changes/archive/YYYY-MM-DD-<name>/` 并收尾 `change.archive.completed`；遇未同步 delta 时提供 `Sync now (recommended)` / `Archive without syncing` / `Cancel`。
- **终端 CLI 路径（`openspec archive <name>`）**：CLI 内部确定性 spec merge 处于维护模式，AI agent 应优先走技能路径；终端交互默认 `Proceed with spec updates? (Y/n)` 为 Yes，仅归档不改主 spec 须输 `n` 或加 `--skip-specs`。

详见 [01](01-初级-先把-openspec-用起来.md) 与 [26](26-高级-治理边界与漂移维护.md)。

### Q18: archive 时遇到冲突、告警或 capability 退役失败怎么办？

**A**: OpenSpec 绝不往主 spec 写 `<<<<<<<` 冲突标记——合并预检不过会立即中止并保持文件不动。按最新主 spec 重写 delta、跑通 `openspec validate <change> --type change --strict` 后重新归档即可。若遇 `archive_retirement_cleanup_failed`（须先核查残留路径再手清）、capability 退役被未归属内容阻断、或 delta 散文被 `--strict` 拦截，修复步骤与多人并行冲突解法见 [52 实战·如何正确修改 Artifacts](52-实战-如何正确修改-artifacts.md) 与 [55 实战·多人协作与 Git 工作流](55-实战-多人协作与Git工作流.md)。

### Q19: 代码写完了不 archive 会怎样？

**A**: `openspec/specs/` 会停在旧基线，后续新开的 change 读到过时事实，长期积压在 `changes/` 里的半截工作包也会破坏单一事实源。在途 change 清理与治理姿势见 [11](11-中级-定位节奏与边界.md) 与 [26](26-高级-治理边界与漂移维护.md)。

---

## config、schema 与 lifecycle

### Q20: `config.yaml` 和 schema 有什么区别？

**A**: `openspec/config.yaml` 是项目级配置文件，共支持 **10 个顶层字段**（`schema`、`context`、`rules`、`operations`、`lifecycle`、`presets`、`references`、`store`、`skillsScope`、`githubCopilot`）；**schema** 则定义每个 change 包含哪些 artifact、输出路径与 DAG 依赖（默认 `spec-driven`）。若怀疑“写了 config 但 agent 没听”，按顺序查：生效 root → `config.yaml` 是否压过 `.yml` → `openspec validate --all` → `.openspec.yaml` → `openspec instructions <artifact> --change <name> --json`。详见 [21](21-高级-config-schema-与项目边界.md)、[23](23-高级-config-yaml-怎么写到真正好用.md) 与 [`_faq_on_digested/13` · 10 顶层字段规格全览](../_faq_on_digested/13_how_to_design_maintain_config_yaml/03-config-yaml-fields-reference.md)。

### Q21: profile 和 schema 有什么区别？

**A**: **profile** 控制宿主安装哪些工作流技能（`core` 7 个 vs `custom` 最多 13 个）；**schema** 控制每个 change 内部有哪些规划文件与依赖关系（自定义工作流骨架可 fork 或新建 schema）。详见 [21](21-高级-config-schema-与项目边界.md) 与 [25](25-高级-自定义-schema-创建自己的工作流.md)。

### Q22: `lifecycle:` 钩子是做什么用的？

**A**: 用于在创建、实施或归档的前后插入团队检查或后置指令。你在 `openspec/config.yaml` 中声明 `lifecycle.actions` 与 `lifecycle.triggers`（支持 `suggest` 先征询或 `auto` 直接执行，挂在 `change.{create,apply,archive}.{before,completed}` 或 `custom.*` 钩子上）：其中 `change.create.completed` 在 `openspec new change` 成功之后、写入任何规划 artifact 之前触发；采用外置 `store:` 指针的仓库必须把 `lifecycle:` 写在 **Store 仓库的 `openspec/config.yaml`** 才生效。CLI 只负责随 `openspec instructions` 投递，从不代为执行；排障运行 `openspec lifecycle actions` 或 `openspec validate --all`。详见 [23](23-高级-config-yaml-怎么写到真正好用.md)、[54](54-实战-用-openspec-管理-devops-部署与验证.md) 与 [90](90-附录-给机器看的-agent-协议.md)。

### Q23: `.openspec.yaml` 是什么？能放自定义工单号等元数据吗？

**A**: 每个 `changes/<name>/` 下的 change 元数据文件，官方白名单共 **8 个顶层键**：`schema`、`preset`（二者**二选一必填且互斥**）、`created`、`goal`、`affected_areas`、`initiative`、`skip_specs`、`retire_capabilities`（未知顶层键会触发告警并在 `--strict` 下失败）。需要记录工单号等自定义字段时，使用以**小写 `x-`** 开头且紧跟非空白字符的顶层键（如 `x-tracker: PROJ-12`），`validate --strict` 完全放行且归档时原样保留。详见 [10](10-中级-把核心概念真正串起来.md)、[21](21-高级-config-schema-与项目边界.md) 与 [52](52-实战-如何正确修改-artifacts.md)。

### Q24: 怎样让项目用中文或其他语言写 artifacts？

**A**: 新项目运行 `openspec init --language "简体中文"`，会在新建 `config.yaml` 的 `context` 中写入语言指令（已有配置文件时拒绝覆盖，手工合入 `context` 即可）。正文描述可用中文，但 `## ADDED Requirements`、`### Requirement:`、`#### Scenario:` 与规范词 `SHALL` / `MUST` 必须保持英文。详见 [01](01-初级-先把-openspec-用起来.md) 与 [23](23-高级-config-yaml-怎么写到真正好用.md)。

---

## 演进与协作

### Q25: 怎么处理 change 之间的依赖？

**A**: OpenSpec 不内置跨 change 自动排程引擎。最佳实践是先在 `main` 合并并归档前置 change，再拉取最新 `main` 开启下游 change，并在下游 `proposal.md` 与 PR 描述中显式注明前置依赖。多分支与 Stacked Changes 流程见 [55 实战·多人协作与 Git 工作流](55-实战-多人协作与Git工作流.md)。

### Q26: 怎么回滚一个已经归档的 change？

**A**: 已归档目录是历史账本，不要直接手删 `changes/archive/`。对照归档目录里的原 delta，新开一个反向回滚 change（用 `REMOVED` / `MODIFIED` 恢复行为基线），连同代码回滚一起评审并 archive。完整闭环见 [51 实战·从一个真实 change 走完整条主线](51-实战-从一个真实-change-走完整条主线.md)。

### Q27: 怎么处理 breaking change？

**A**: 在 `proposal.md` 的 `## What Changes` 用 `**BREAKING**` 标出破坏性变更，在 delta spec 的 `MODIFIED` / `REMOVED` 写清行为合同变化与 `**Migration**`，并在 `design.md` 给出分步迁移与回滚预案。详见 [52](52-实战-如何正确修改-artifacts.md) 与 [54](54-实战-用-openspec-管理-devops-部署与验证.md)。

### Q28: `specs/` 的目录结构怎么组织？

**A**: 按**可独立解释、独立演进、独立验证的行为合同（capability）**切分，推荐浅层“一层 domain + 一层 capability”（如 `identity/login/spec.md`），不要按 MVC 分层或页面按钮切。capability 的身份就是它在 `specs/` 下的完整相对路径，domain 仅作导航不发生继承。完整切分与重基线原则详见 [26 高级·治理边界与漂移维护](26-高级-治理边界与漂移维护.md)。

### Q29: 一个功能涉及多个域怎么办？

**A**: 先用 `openspec list --specs --json` 和 `openspec show <id> --type spec --json --no-scenarios` 按需筛选候选 capability，在 `proposal.md` 的 `## Capabilities` 中只列出真正发生 spec 级行为改变的 path（其余仅需回归核对的记为 verify only，不造空 delta），再为每个受影响 path 各写一份 delta spec。详见 [26](26-高级-治理边界与漂移维护.md) 与 [53](53-实战-从零开始设计一个较复杂系统.md)。

---

## 安装、工具集成与疑难杂症

### Q30: 不装 Node.js 能用 OpenSpec 吗？有哪些安装和升级通道？

**A**: 能。主流有三种通道：
- **Standalone 单文件二进制（无需 Node.js）**：覆盖 macOS / Linux glibc / Alpine / Windows 的 x64 & arm64 共 8 个平台，可用官方安装脚本或已装环境下运行 `openspec install` 切换与升级。
- **Homebrew（macOS / Linux，自带 Node 依赖）**：`brew install openspec` / `brew upgrade openspec`。
- **Node 包管理器与 Nix**：`npm install -g @fission-ai/openspec@latest`（要求 **Node.js `22.20.0+`**，pnpm / bun / volta 同理）或 `nix profile add github:Fission-AI/OpenSpec`。`openspec version --check` 会自动识别 Homebrew / Nix 通道并给出对应升级命令。

安装命令与首次初始化见 [01 初级·先把 OpenSpec 用起来](01-初级-先把-openspec-用起来.md)。

### Q31: OpenSpec 支持哪些 AI 工具？怎么分类？

**A**: 底层通过 `skills@1.10.1` 从本地 npm 包内置模板离线安装，共支持 **87 个工具目标**：
- **33 个通用目录工具（universal）**：项目级原生直接读取 `.agents/skills/`，包括 Codex（`$openspec-*`）、Cursor、Cline、Zed、OpenCode、GitHub Copilot、Antigravity、Warp、Amp、GSD、DeepSeek Harness（`dsh`）、Veai 以及兜底目标 `agents`（全局作用域下各工具仍按自身 `globalSkillsDir` 存放，如 Cursor 用 `~/.cursor/skills/`、Gemini 用 `~/.gemini/skills/`）。
- **54 个链接目录工具（skill-linked）**：在各自技能目录（如 Claude Code `.claude/skills/`、Kiro `.kiro/skills/`、Devin Desktop `.devin/skills/`）创建指向 `.agents/skills/` 真身的相对链接；`amazon-q` 已退役请改用 `kiro`，`windsurf` 自动映射到 `devin`。

详见 [50](50-实战-claude-code-里的-openspec-到底怎么落地.md) 与 [90](90-附录-给机器看的-agent-协议.md)。

### Q32: 全局安装和 `--scope project` 怎么选？`openspec update` 会互串吗？

**A**: 新项目 `openspec init` 默认采用 **`global` 作用域**（装在 `~/.agents/skills/` 及各工具全局目录，本机所有项目共享、仓库保持干净）。当团队需要锁死仓库技能版本或使用云端托管 Copilot agent 时，使用 **`--scope project`**——在真实规划仓运行 `openspec init --scope project`（且安装至少一个工具、非 pointer-only 指针仓的 `integrationsOnly` 场景）会**自动将 `skillsScope: project` 写进项目 `openspec/config.yaml`**（fresh checkout 仅带这一行即可识别为 project scope，`update` 不再重复询问）。在已有项目级技能的仓库里运行 `openspec update` 严格只刷新本项目、绝不改动全局技能；刷新全局技能时切到项目目录外运行即可。此外：

- **全局技能编辑保护**：`init` / `update` 在覆盖或删除已被手改的全局技能文件前会先询问确认（默认 `No`，仅 `--force` 强制覆盖；拒绝或无法交互时保持原样并退出 `1`）；批量升级前可先跑 `openspec update --dry-run --json` 查看 `globalSkills` 段定位 `edited` 文件。
- **升级后建议刷新技能**：例如 `openspec-explore` 的常驻 `SKILL.md` 已精简至约 **1,002 词**（两份按需 `references/` 合计 **437 词**，模板从 608 行收至 416 行），升级 CLI 后运行一次 `openspec update` 即可同步生效。详见 [50](50-实战-claude-code-里的-openspec-到底怎么落地.md)、[55](55-实战-多人协作与Git工作流.md) 与 [`_faq_on_digested/16` · CLI 升级指南](../_faq_on_digested/16_upgrade-openspec-cli-and-projects/answer.md)。

### Q33: 为什么除了 `openspec/` 还有 `.agents/skills/`？`.openspec-target` 是干什么的？

**A**: `openspec/` 是永远随业务仓库提交的**项目事实层**；`.agents/skills/` 是所有工具共享的唯一**技能真身**（默认在全局 `~/.agents/skills/`，仅 `--scope project` 时出现在仓库内）。项目级安装下，`.agents/skills/.openspec-target` 记录当前项目启用的工具清单供 `openspec update` 维护链接，且 OpenSpec 绝不创建或改写仓库根 `AGENTS.md`。详见 [50](50-实战-claude-code-里的-openspec-到底怎么落地.md) 与 [90](90-附录-给机器看的-agent-协议.md)。

### Q34: 为什么全局安装后没有立刻弹出 shell completion 提示？

**A**: Tab 补全内部路径完全跳过遥测与首次提示；在 `--json`、非 TTY 管道、CI、`completion` 子命令或 `OPENSPEC_NO_COMPLETIONS=1` 下也会静默延后，仅在你交互式使用终端 CLI 时在 `stderr` 提示一次 `openspec completion install`（zsh 尊重 `$ZDOTDIR/.zshrc`）。详见 [01 初级·先把 OpenSpec 用起来](01-初级-先把-openspec-用起来.md)。

### Q35: change 卡在 `blocked` 或想跳过某个 artifact 怎么办？

**A**: 运行 `openspec status --change <name>` 查看 `blocked by` 缺哪份前置 artifact 并补齐；开启 `custom` profile 时也可用 `/openspec-ff-change` 按 DAG 一次生成剩余必需规划 artifacts（自动跳过 `skipped` 与条件可选产物）。无 spec 级行为变化时在 `.openspec.yaml` 加 `skip_specs: true` 并删空该 change 的 `specs/`；若团队长期不需要某类 artifact（如 `design.md`），直接 fork 或自定义 schema。详见 [11](11-中级-定位节奏与边界.md) 与 [25](25-高级-自定义-schema-创建自己的工作流.md)。

### Q36: AI 生成的 artifacts 太泛、贴不上项目实际怎么办？

**A**: 90% 是因为 `openspec/config.yaml` 还是空壳。把领域定位、质量重心、兼容底线等代码里读不出的长期约束填进 `context`，把各产物硬性写作要求填进 `rules.<artifact>`，生成后配合 `explore` 与 `/openspec-update-change` 打磨一轮。配置写法见 [23 高级·config.yaml 怎么写到真正好用](23-高级-config-yaml-怎么写到真正好用.md)。

---

## 多仓协作（store / presets / 并行 checkout）

### Q37: store 是什么？什么时候才需要它？

**A**: 先确认你的项目是哪一种形态——`openspec/` 里有 `specs/`/`changes/` 就是 **repo-local**（规划在本仓，默认，绝大多数项目停在这里）；只有一个 `config.yaml` + 一行 `store:` 的是 **store-only**（指针仓，规划外置）；两者都有的是 **store-optional**。Store 就是那个承载外置规划的独立仓库，本机注册后供多个代码仓共享。仅在确实需要按需查阅另一个已 checkout 仓库的正式 `specs/` 或采用独立规划仓时启用；单仓库只是 `specs/` 多，应靠浅层目录与按需 `list --specs` / `show` 解决，不要引入 store。详见 [24 高级·多仓协作](24-高级-多仓协作.md) 与 [26](26-高级-治理边界与漂移维护.md)。

### Q38: store、reference、context、workset 有什么区别？`references:` 会改上游仓库吗？

**A**:
- **store**：本机全局注册的仓库 checkout（`openspec store register`）。
- **reference**：项目在 `config.yaml` 声明关注的只读 store ID（`references:`）——**绝不会修改上游仓库**，只提供本地路径、摘要索引与 `openspec show --store <id>` 按需读取。
- **context**：当前项目的跨仓只读工作集查询（`openspec context`）。
- **workset**：纯个人本地多目录编辑器打开视图（`openspec workset`），不进 Git、不从 `references:` 推导。

详见 [24 高级·多仓协作](24-高级-多仓协作.md) 与 [`_faq_on_digested/19` · 多仓协作 27 问实战](../_faq_on_digested/19_multi-repo-in-practice/answer.md)。

### Q39: 怎么三步开始使用 store？

**A**: ① `openspec store register /path/to/other-repo --id other-repo` 注册上游仓库；② 在当前仓库 `openspec/config.yaml` 添加 `references: [other-repo]`；③ 运行 `openspec context` 与 `openspec doctor` 确认健康状态，照常创建和归档 change。完整排障见 [24 高级·多仓协作](24-高级-多仓协作.md)。

### Q40: preset 和 store 有什么区别？我该用哪个？

**A**: 它们解决**不同**的问题，可以同时用：

| | store | preset |
|---|---|---|
| 移动什么 | 规划文件（`specs/`、`changes/`） | 配置（schema/context/rules/operations/lifecycle） |
| 谁管内容 | 你 clone + register（可写工作副本） | OpenSpec 自动下载（只读快照） |
| 典型场景 | 前后端两个仓库、一个 feature 要一起规划 | 12 个项目想用同一套规矩 |

判据：**"我要共享的是规划，还是规矩？"** 规划 → store；规矩 → preset。两者不冲突：store 仓库自己的 `config.yaml` 也可以 link preset。

详见 [24 高级·多仓协作](24-高级-多仓协作.md) 与 [`_faq_on_digested/19` · 多仓协作 27 问实战](../_faq_on_digested/19_multi-repo-in-practice/answer.md)。

### Q41: 两个 agent 在两个 worktree 里并行，怎么不打架？

**A**: 用 dedicated checkout。在项目 `openspec/config.yaml` 写：

```yaml
store:
  id: team-plans
  checkout: dedicated
```

然后为每个目录绑定它自己的 store 副本：`openspec store bind <path>`。

三条要注意：① 默认 `shared`（等价于 `store: team-plans`），所有 worktree 共用一个 checkout；② dedicated 下**没有绑定就直接报错**，绝不回退到共享 checkout；③ `store_checkout_unbound`（还没绑）agent 可以自己补，`store_checkout_binding_invalid`（绑了但不对）必须停下问人——旧 checkout 里可能有未提交的规划。

### Q42: 加了 preset 之后，老版本 CLI 会怎样？

**A**: 会出事，而且未必报错：

- `presets:` 这一段**静默忽略**，没有任何警告。
- 带 `preset`、没有 `schema` 的 change：`status` 与 instructions 报 "Invalid metadata" 停下，但 `list` 能列出来。
- 更危险的是 `archive` 和 `validate --strict` 之外的路径：只警告"未识别的键"，然后**不带 preset 把活干完**。

所以 **link preset 之前，项目里每个人和 CI 都必须先升级**。判断方法：`openspec --version` 低于 2.4.0 就先升。完整多仓排错与离线缓存预热见 [`_faq_on_digested/19` · 多仓协作 27 问实战](../_faq_on_digested/19_multi-repo-in-practice/answer.md)。

---

## 从 1.x 升级到 2.x

### Q43: 1.x 的 `/opsx:*` 命令文件去哪了？`delivery` 配置为什么被忽略？我的 CLI 还在吗？

**A**: 终端 `openspec` CLI 一个子命令都没少，移除的只是 1.x 时代在宿主目录里生成的斜杠命令文件（如 `.claude/commands/opsx/*.md`）。2.x 统一采用 **skills-only** 投递，保留功能等价的 `openspec-*` 技能（Claude Code / Cursor / Zed 用 `/openspec-propose`，Codex 用 `$openspec-propose`，另提供统一入口 `/openspec`）；`delivery` 配置已退役为忽略项（`openspec config list` 标 `(retired in 2.0, ignored)`）。详见 [01](01-初级-先把-openspec-用起来.md) 与 [50](50-实战-claude-code-里的-openspec-到底怎么落地.md)。

### Q44: 从 0.12 / 1.x 旧版本升级，`openspec update` 要分步跑很多次吗？

**A**: 不用。`openspec update` 支持从 **0.12 以来任意旧版本一次升级到位**，无需 `--force`：内置历史发布指纹库会自动清理未改动的原厂旧命令文件、完整保留并列出你手工改过的旧文件，且绝不跨符号链接误删目标。注意内置 `.agents/skills/openspec-*/` 会整目录刷新，若曾手改过内置 `SKILL.md` 请先迁入 `openspec/config.yaml`。详见 [52](52-实战-如何正确修改-artifacts.md) 与 [90](90-附录-给机器看的-agent-协议.md)。

### Q45: 升级后 `openspec validate` 突然报错了，是回归吗？

**A**: 多半不是回归，而是更严格的校验把原先静默漏检的问题显式拦住了：例如损坏的 `config.yaml` 或错误的 `lifecycle:` 块（`ERROR` 退出 `1`）、拼错的 delta 标题如 `## DEPRECATED Requirements`（`ERROR` 且 `archive` 拒绝）、`#### Scenario:` 缺少 `WHEN`/`GIVEN` 或 `THEN`（`WARNING`，`--strict` 失败），以及 `MODIFIED` requirement 正文超 500 字符且比主 spec 基线更长（`WARNING`，`--strict` 失败；delta 顶部 YAML frontmatter 已豁免）。详见 [26 高级·治理边界与漂移维护](26-高级-治理边界与漂移维护.md)、[52 实战·如何正确修改 Artifacts](52-实战-如何正确修改-artifacts.md) 与 [`_faq_on_digested/16` · CLI 与项目升级指南](../_faq_on_digested/16_upgrade-openspec-cli-and-projects/answer.md)（含 [`v2.2–v2.4` 发布变化](../_faq_on_digested/16_upgrade-openspec-cli-and-projects/releases/v2.2-v2.4.md)）。

---

## 压缩结论

1. **核心资产永远在 `openspec/`**：`specs/` 是当前行为基线，`changes/` 是增量工作包，`config.yaml` 是项目全局输入。
2. **宿主侧统一走 skills、默认全局安装**：日常用 `/openspec-*` / `$openspec-*` 或统一入口 `/openspec`（Codex 为 `$openspec`）触发工作流，升级 CLI 后运行 `openspec update` 同步技能。
3. **遇到深度疑问回查主题篇**：快速上手看 [01](01-初级-先把-openspec-用起来.md)，概念与边界看 [10](10-中级-把核心概念真正串起来.md) / [11](11-中级-定位节奏与边界.md)，强弱治理闸门看 [26](26-高级-治理边界与漂移维护.md)，落地实操看 [50](50-实战-claude-code-里的-openspec-到底怎么落地.md)–[55](55-实战-多人协作与Git工作流.md)。
