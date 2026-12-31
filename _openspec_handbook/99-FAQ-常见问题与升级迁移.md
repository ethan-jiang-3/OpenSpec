# 99 · FAQ：常见问题与升级迁移

> 这一篇汇总了新手与进阶用户在落地时最常问的 45 个问题，下方总览图按六大主题区路由（正文拆分为 9 个细分子节，30 秒速查；适用 openspec 2.5.0）。
> **阅读分工**：本页负责**快速定性与跳回手册章节**（并集中隔离 1.x → 2.x 历史迁移）；每条速答末尾均标注对应的手册正文深读章节。

![99 · FAQ 45 问六区速查地图与手册章节回跳](figures/99-faq-router-map.svg)

**页内快跳**：[基础 Q1–3](#基础概念) · [命令与工作流 Q4–8](#命令与工作流) · [Specs/Changes Q9–16](#specschanges-与-artifacts) · [Archive Q17–19](#archive-与冲突处理) · [Config/Lifecycle Q20–24](#configschema-与-lifecycle) · [演进协作 Q25–29](#演进与协作) · [安装与工具 Q30–36](#安装工具集成与疑难杂症) · [多仓 Q37–42](#多仓协作store--presets--并行-checkout) · [1.x 升级 Q43–45](#从-1x-升级到-2x)

---

## 基础概念

### Q1: OpenSpec 到底是什么？有了 Plan Mode 为什么还需要它？

**A**: **OpenSpec 是一个 Git 原生、宿主无关的软件演化控制环。** 宿主自带的 Plan Mode 只在单次聊天会话内有效、关窗即忘；OpenSpec 把每次改动拆成可审阅、可校验、可归档的文本文件（`proposal.md` / `specs/` / `design.md` / `tasks.md`），归档后自动沉淀回 `openspec/specs/` 正式行为基线，让跨功能、跨周、跨工具团队持续对齐。详见 [01 · 控制环思维与快速上手](01-起步-控制环思维与快速上手.md)。

### Q2: OpenSpec 和传统文档有什么区别？

**A**: 传统 PRD 要么写完锁死要么迅速腐烂，OpenSpec 采用 **delta spec** 只表达本次增量变化（`ADDED` / `MODIFIED` / `REMOVED` / `RENAMED`），随实现随时修订，归档时合并回基线。三层模型详见 [03 · 核心模型](03-起步-核心模型-三层事实-dag-与-delta-spec.md)。

### Q3: 我必须用 AI 工具吗？

**A**: 不是必须的。你可以纯手工编辑 Markdown 并用终端 `openspec` CLI 校验和归档，但配合支持 Agent Skills 的 AI 工具效率最高。当前通过 `skills@1.11.0` 内置支持 **87 个 AI 工具目标**（含 Claude Code、Codex、DSH、Cursor、GitHub Copilot、Zed、OpenCode、Cline、Kiro、Devin Desktop、Antigravity、Amp、GSD、Warp 及通用目标 `--tools agents`）。详见 [02 · 多工具落地](02-起步-claude-code-codex-与-dsh-多工具落地.md) 与 [90 · 机器协议](90-附录-给机器看的-agent-协议.md)。

---

## 命令与工作流

### Q4: `openspec` CLI 与 `/openspec-*` / `$openspec-*` 技能是什么关系？

**A**:
- **`openspec` CLI**：终端里的确定性运行时与状态引擎（如 `openspec status`、`instructions`、`validate`、`archive`）；终端里**没有** `openspec propose` 子命令。
- **`openspec-*` 技能**：宿主侧唯一的工作流投递形态——Claude Code、DSH、Cursor、Zed 用 `/openspec-propose`，**Codex 必须用 `$openspec-propose` 或 `/skills`（不认 `/openspec-*`）**，也可自然语言唤起。

三工具对比与调用链详见 [02 · 多工具落地](02-起步-claude-code-codex-与-dsh-多工具落地.md) 与 [90 · 机器协议](90-附录-给机器看的-agent-协议.md)；1.x `/opsx:*` 辨析与迁移见 [从 1.x 升级到 2.x](#从-1x-升级到-2x)。

### Q5: `/openspec`（`$openspec`）路由技能是做什么用的？

**A**: 只要 profile 至少启用 1 个工作流，OpenSpec 就会自动安装统一入口技能 `openspec`（含 `references/answers.md`、`where-things-stand.md` 与专管编辑 `config.yaml` 的 `project-config.md`）。当你不确定该用哪个工作流、想问“现在进度到哪了”或一次下达多步串联请求时，直接调用 `/openspec`（Codex 为 `$openspec`）。遇未安装技能会停在该步并引导 `openspec config profile` + `openspec update`，绝不用裸 CLI 硬替。详见 [01](01-起步-控制环思维与快速上手.md) 与 [02](02-起步-claude-code-codex-与-dsh-多工具落地.md)。

### Q6: 我必须按 propose → apply → archive 的死顺序走吗？

**A**: 不必。实现中途发现设计不成立，随时回头用 `/openspec-update-change` 或手改修正四件套——这就是 **"Actions, not phases"**。当实现超出当前 spec 承诺时，apply 工作流要求停下摊开新增范围。详见 [04 · 设计思想](04-起步-设计思想-brownfield-actions-与短反馈环.md) 与 [12 · 变道修订](12-实战-变道修订-修改-artifacts-与在途收敛.md)。

### Q7: 什么时候该用 `core` profile，什么时候用 `custom`？

**A**:
- **`core`**（默认，6 工作流 + `/openspec` = **7 技能**）：`propose` / `explore` / `apply` / `update` / `sync` / `archive`，满足绝大多数团队日常研发。
- **`custom`**（最多 12 + 1 = **13 技能**；选空则装 0 个）：按需增选 `new` / `continue` / `ff` / `verify` / `bulk-archive` / `onboard`。
- **切换方式**：`openspec config profile` + `openspec update`。详见 [20](20-定制-架构边界与约束归位.md) 与 [91](91-附录-核心术语与命令技能速查.md)。

### Q8: `custom` profile 只选了 `archive`，为什么还自动装上了 `sync`？

**A**: `archive` 与 `bulk-archive` 内部依赖 `sync` 的 delta spec 语义合并能力，CLI 会自动在其前补入 `sync`。详见 [20 · 架构边界与约束归位](20-定制-架构边界与约束归位.md)。

---

## specs、changes 与 artifacts

### Q9: `specs/` 一开始是空的吗？

**A**: 是的，完全正常。`openspec init` 后为空，第一个 change 归档（或 sync）后基线才会自然生长出来。从零立首版基线见 [11 · 绿地设计](11-实战-绿地设计-从零切分系统与首版基线.md)。

### Q10: 我要手动直接改 `openspec/specs/` 吗？

**A**: 日常迭代不直接改主 `specs/`，而是在 `changes/<name>/specs/<capability-path>/spec.md` 写 delta spec，再经 `archive`（或并行开发时的 `/openspec-sync-specs`）合回主基线。纯重构/文档等无外部行为变化，在 `.openspec.yaml` 声明 `skip_specs: true`（且删空该 change 的 `specs/`）。详见 [03](03-起步-核心模型-三层事实-dag-与-delta-spec.md)。

### Q11: delta spec 和正式 spec 有什么区别？

**A**: **delta spec**（`changes/<name>/specs/<path>/spec.md`）只写本次增删改重命名（`ADDED` / `MODIFIED` / `REMOVED` / `RENAMED`；仅新建 capability 首段加 ≥50 字符 `## Purpose`）；**正式 spec**（`openspec/specs/<path>/spec.md`）记录系统当前正式承认的完整行为合同（`## Purpose` + `## Requirements`）。正反例见 [03](03-起步-核心模型-三层事实-dag-与-delta-spec.md)。

### Q12: `REMOVED` 标记什么时候用？

**A**: 下线旧能力或废弃行为合同时使用。`### Requirement: <name>` 须与主 spec 精确一致，下方写明 `**Reason**` 与 `**Migration**`。实战示范见 [10 · 棕地主线](10-实战-棕地主线-从探索到归档全周期.md)。

### Q13: `/openspec-verify-change` 怎么核对 `REMOVED` 的基线？

**A**: 按精确规范化名称（大小写敏感；仅剥离空白分隔的闭合 `#` 串，保留 `C#`）先查主 spec，再回查 Git 历史；都拿不到有效基线时标 **not verified** 并跳过代码搜索（详见内置 `skills/openspec-verify-change/SKILL.md` 与 [33 · 治理边界](33-治理-硬软能力边界与长期防漂移.md)）。

### Q14: 为什么要有 `proposal` / `specs` / `design` / `tasks` 这四份文件？

**A**: 关注点分离：`proposal` 守边界与影响域，`specs` 守外部行为合同，`design` 守技术方案与权衡，`tasks` 守带验证条件的施工步骤。详见 [03](03-起步-核心模型-三层事实-dag-与-delta-spec.md)。

### Q15: 怎么判断一句话该放 spec 还是 design？

**A**: 快筛：**换一种内部实现，用户或下游调用方能不能感知到？** 能感知放 **spec**（What）；感知不到（如同步 vs 异步队列）放 **design**（How & Why）。详见 [03](03-起步-核心模型-三层事实-dag-与-delta-spec.md) 与 [10](10-实战-棕地主线-从探索到归档全周期.md)。

### Q16: `proposal.md` 里的 `Out of Scope` 有什么用？

**A**: 给人和 AI 画具体停火线。守住 `Why`/`What Changes`/`Capabilities`/`Impact` 四段并补具体的 `Out of Scope`，能有效阻止 AI 顺手塞入旁支需求。详见 [12 · 变道修订](12-实战-变道修订-修改-artifacts-与在途收敛.md)。

---

## archive 与冲突处理

### Q17: archive 是自动的还是手动的？AI 技能和终端 CLI 有什么区别？

**A**: 必须显式触发（`all_done` 绝不自动归档），且分双轨：
- **AI 推荐路径（`/openspec-archive-change`）**：读取 `instructions archive` 并处理 `change.archive.before`、内联 `openspec-sync-specs` 语义合并、跑 `openspec validate --specs`、移入 `changes/archive/` 并触发 `change.archive.completed`。
- **终端 CLI（`openspec archive <name>`）**：确定性合并处于维护模式，且不执行 `lifecycle:`；仅作无 agent 场景保底（放弃同步需 `--skip-specs`）。

详见 [10](10-实战-棕地主线-从探索到归档全周期.md) 与 [33](33-治理-硬软能力边界与长期防漂移.md)。

### Q18: archive 时遇到冲突、告警或 capability 退役失败怎么办？

**A**: OpenSpec 绝不往主 spec 写 `<<<<<<<` 冲突标记，预检不过会直接中止并保持文件不动。按最新主 spec 重写 delta、跑通 `openspec validate <name> --type change --strict` 后重归档；退役被未归属内容阻断须先清理主 spec 的 `## Notes` 等杂项再声明 `retire_capabilities: true`。详见 [12](12-实战-变道修订-修改-artifacts-与在途收敛.md) 与 [30](30-规模化-团队协作与-git-工作流.md)。

### Q19: 代码写完了不 archive 会怎样？

**A**: `openspec/specs/` 停在旧基线，后续新 change 和队友读到过时事实，僵尸 change 持续污染上下文。在途收敛与四处置见 [12](12-实战-变道修订-修改-artifacts-与在途收敛.md)。

---

## config、schema 与 lifecycle

### Q20: `config.yaml` 和 schema 有什么区别？

**A**: `config.yaml` 是项目提示与检查点层（共 **10 个顶层字段**）；**schema** 定义 change 包含哪些 artifact、模板与 DAG 依赖。排查“改了 config 没生效”按顺序查：生效 root → `.yaml` 覆盖 `.yml` → `validate --all` → `.openspec.yaml` → `instructions --json`。详见 [20](20-定制-架构边界与约束归位.md) 与 [21](21-定制-config-yaml-高杠杆写作指南.md)。

### Q21: profile 和 schema 有什么区别？

**A**: **profile** 管工具箱技能数（`core` 7 / `custom` 最多 13）；**schema** 管 change 工件骨架与依赖图，二者正交。详见 [20](20-定制-架构边界与约束归位.md) 与 [23](23-定制-自定义-schema-改造工作流骨架.md)。

### Q22: `lifecycle:` 钩子是做什么用的？和 Claude / Codex / DSH Hooks 有何区别？

**A**: `lifecycle:` 在 `openspec/config.yaml` 中声明跨工具的业务检查点动作（`change.{create,apply,archive}.{before,completed}` 与 `custom.*`，支持 `suggest` 暂停问人或 `auto` 直跑；CLI 严格 fail-closed 校验但零子进程执行；指针仓禁本地声明）。需要物理阻断的安全/格式红线应放进 Claude Code `settings.json`、Codex `hooks.json`、DSH `cordis.patch.yml` 桥接与 CI。详见 [22 · 工作流钩子与扩展注入](22-定制-工作流钩子与扩展注入.md)。

### Q23: `.openspec.yaml` 是什么？能放自定义工单号吗？

**A**: 单条 change 的元数据文件，白名单共 **8 键**：`schema`/`preset`（至少填其一；同时存在时以 `preset` 为准，而 CLI `--schema`/`--preset` 严格互斥）、`created`、`goal`、`affected_areas`、`initiative`、`skip_specs`、`retire_capabilities`。自定义追踪键必须用**小写 `x-`** 开头且紧跟非空白字符（如 `x-tracker: BF-412`；大写 `X-Tracker` 会在 `--strict` 失败）。详见 [12](12-实战-变道修订-修改-artifacts-与在途收敛.md) 与 [20](20-定制-架构边界与约束归位.md)。

### Q24: 怎样让项目用中文或其他语言写 artifacts？

**A**: 新项目运行 `openspec init --language "简体中文"`；已有 `config.yaml` 的老项目手工把三行语言约定并入 `context`。正文可用中文，但 `## ADDED Requirements`、`### Requirement:`、`#### Scenario:`、`SHALL`/`MUST` 与 `WHEN`/`THEN` 必须保持英文。详见 [21](21-定制-config-yaml-高杠杆写作指南.md)。

---

## 演进与协作

### Q25: 怎么处理 change 之间的依赖？

**A**: OpenSpec 不内置跨 change 排程引擎。先在 `main` 合并归档前置 change，再拉最新 `main` 开下游 change，并在下游 `proposal.md` 与 PR 显式写明依赖。详见 [30 · 团队协作与 Git 工作流](30-规模化-团队协作与-git-工作流.md)。

### Q26: 怎么回滚一个已经归档的 change？

**A**: 绝不手删 `changes/archive/`（归档目录是不可变历史记录）。对照原归档目录里的 delta 新开一条反向回滚 change（原 `ADDED` 用 `REMOVED` 撤回，原 `MODIFIED` 改回旧合同，原 `REMOVED` 用 `ADDED` 补回），连同代码回滚一起评审并 archive。在途修订与主线合并协作见 [12](12-实战-变道修订-修改-artifacts-与在途收敛.md) 与 [30](30-规模化-团队协作与-git-工作流.md)。

### Q27: 怎么处理 breaking change？

**A**: `proposal.md` 的 `What Changes` 标 `**BREAKING**`，delta spec 写清合同变化与 `**Migration**`，`design.md` 写明迁移与量化回滚阈值。详见 [12](12-实战-变道修订-修改-artifacts-与在途收敛.md) 与 [31](31-规模化-devops-发布验证与-ci-门禁.md)。

### Q28: `specs/` 的目录结构怎么组织？

**A**: 按可独立演进、独立验证的行为合同切片，推荐浅层「一层 domain + 一层 capability」（如 `identity/login/spec.md`），勿按代码目录或页面按钮切。完整治理与 Rebaseline 见 [33](33-治理-硬软能力边界与长期防漂移.md)。

### Q29: 一个功能涉及多个域怎么办？

**A**: 先用 `openspec list --specs --json` 与 `show --no-scenarios` 筛选候选 path，在 `proposal.md` 仅列真正改合同的 path（其余标 verify only），为每个受影响 path 各写一份 delta spec。详见 [11](11-实战-绿地设计-从零切分系统与首版基线.md) 与 [33](33-治理-硬软能力边界与长期防漂移.md)。

---

## 安装、工具集成与疑难杂症

### Q30: 不装 Node.js 能用 OpenSpec 吗？有哪些安装通道？

**A**: 能。官方提供 **Standalone 单文件二进制**（8 平台无需 Node.js，支持 `openspec install` 切换）、**Homebrew**（`brew install openspec` 自管 Node）、**npm**（要求 **Node.js `>=22.20.0`**）与 **Nix**。详见 [01](01-起步-控制环思维与快速上手.md) 与 [91](91-附录-核心术语与命令技能速查.md)。

### Q31: OpenSpec 怎么同时支持 Claude Code、Codex 和 DSH？

**A**: 底层通过 `skills@1.11.0` 离线落盘：三款工具共用同一份 `openspec/` 事实层与单一 `.agents/skills/` 技能真身（Claude Code 在 `.claude/skills/` 建软链，Codex 与 DSH 原生直读）。注意 **Codex 必须用 `$openspec-*`**；**DSH 按最近 `.git` 根扫描**（嵌套子项目加 `customSkillDirs`，旧 `.dsh/skills/` 会遮蔽需跑 `update` 清理），且 DSH 可挂载 `dsh-hooks-claude-code` / `dsh-hooks-codex` 直接复用团队既有 Hooks。详见 [02 · 多工具落地](02-起步-claude-code-codex-与-dsh-多工具落地.md)。

### Q32: 全局安装和 `--scope project` 怎么选？`openspec update` 会互串吗？

**A**: 新项目默认 **`global`**（装本机 `~/.agents/skills/`，业务仓干净）。需随库锁版本或接云端托管代理时用 **`--scope project`**（真实规划仓自动写回 `skillsScope: project`）。项目级仓跑 `openspec update` 严格不碰本机全局技能；全局覆写手改技能前默认询问确认（`--force` 覆盖，预演看 `update --dry-run --json` 的 `globalSkills`）。详见 [02](02-起步-claude-code-codex-与-dsh-多工具落地.md) 与 [30](30-规模化-团队协作与-git-工作流.md)。

### Q33: 为什么除了 `openspec/` 还有 `.agents/skills/`？`.openspec-target` 是干什么的？

**A**: `openspec/` 是入 Git 的项目事实层；`.agents/skills/` 是跨工具共享的技能真身（默认全局，仅 `--scope project` 落仓内），`.openspec-target` 记录本仓启用工具清单，OpenSpec 绝不改写 `AGENTS.md` 或 `CLAUDE.md`。详见 [02](02-起步-claude-code-codex-与-dsh-多工具落地.md) 与 [90](90-附录-给机器看的-agent-协议.md)。

### Q34: 为什么全局安装后没有立刻弹出 shell completion 提示？

**A**: Tab 补全路径跳过遥测与首次提示；在 `--json`、非 TTY、CI 或 `OPENSPEC_NO_COMPLETIONS=1` 下也会静默延后，仅在交互运行终端 CLI 时于 `stderr` 提示一次 `openspec completion install`。详见 [01](01-起步-控制环思维与快速上手.md)、[31](31-规模化-devops-发布验证与-ci-门禁.md) 与 [90](90-附录-给机器看的-agent-协议.md)。

### Q35: change 卡在 `blocked` 或想跳过某个 artifact 怎么办？

**A**: 跑 `openspec status --change <name>` 看 `blocked by` 并补齐；无外部行为变化在 `.openspec.yaml` 写 `skip_specs: true` 并删空 delta；长期不要某类文档则 fork 自定义 schema。详见 [12](12-实战-变道修订-修改-artifacts-与在途收敛.md) 与 [23](23-定制-自定义-schema-改造工作流骨架.md)。

### Q36: AI 生成的 artifacts 太泛、贴不上项目实际怎么办？

**A**: 九成是因为 `openspec/config.yaml` 还是空壳。把领域定位、质量重心、兼容底线写进 `context`，把可判断约束写进 `rules.<artifact>`，再用 `explore` + `/openspec-update-change` 打磨。详见 [21 · `config.yaml` 高杠杆写作指南](21-定制-config-yaml-高杠杆写作指南.md)。

---

## 多仓协作（store / presets / 并行 checkout）

### Q37: store 是什么？什么时候才需要它？

**A**: 先看项目形态：`openspec/` 有 `specs/`/`changes/` 是 **repo-local**（单仓默认）；只有 `config.yaml` + `store:` 是 **store-only**（外置规划指针仓）；两者都有加 `references:` 是 **store-optional**。单仓 specs 多请用薄 catalog 与按需过滤读，勿滥用 store。详见 [32 · 多仓协作](32-规模化-多仓协作-store-presets-与并行-checkout.md)。

### Q38: store、reference、context、workset 有什么区别？`references:` 会改上游仓库吗？

**A**: `store` 是本机注册的规划仓库；`references:` 声明只读关注的上游 store（**绝不修改上游**）；`context` 输出跨仓只读 working set；`workset` 是纯本地个人多目录打开视图（不入 Git）。详见 [32 · 多仓协作](32-规模化-多仓协作-store-presets-与并行-checkout.md)。

### Q39: 怎么三步开始使用 store？

**A**: ① `openspec store register /path/to/repo --id other-repo`；② 在当前仓 `openspec/config.yaml` 写 `references: [other-repo]`；③ 跑 `openspec context` 与 `openspec doctor` 确认健康。详见 [32](32-规模化-多仓协作-store-presets-与并行-checkout.md)。

### Q40: preset 和 store 有什么区别？我该用哪个？

**A**: **“共享规划还是共享规矩？”** 共享规划文件（可写，用户自行 clone/register）→ **store**；跨多仓共享规约配置（`schema`/`context`/`rules`/`operations`/`lifecycle`，只读，工具自动下载钉 SHA）→ **preset**。两者正交可共用。详见 [32](32-规模化-多仓协作-store-presets-与并行-checkout.md)。

### Q41: 两个 agent 在两个 worktree 里并行，怎么不打架？

**A**: 配置 `store: { id: team-plans, checkout: dedicated }`，并为每个目录单独 `openspec store bind <path>`。没绑定绝不回退共享副本；`unbound` 可由 agent 自补，`binding_invalid` 必须停下问人。详见 [32](32-规模化-多仓协作-store-presets-与并行-checkout.md)。

### Q42: 加了 preset 之后，老版本 CLI 会怎样？

**A**: `< 2.4.0` 的老版本会**静默忽略 `presets:`**，甚至在无 preset 状态下把校验和归档跑完。link preset 前全员与 CI 必须先升至 `>= 2.4.0`。详见 [32](32-规模化-多仓协作-store-presets-与并行-checkout.md)。

---

## 从 1.x 升级到 2.x

### Q43: 1.x 的 `/opsx:*` 命令文件去哪了？`delivery` 配置为什么被忽略？

**A**: `opsx` 只是 1.x 时代部分工具斜杠命令文件（如 `.claude/commands/opsx/*.md`）的旧命名空间前缀，已在 2.0 移除；终端 `openspec` CLI 一个子命令都没少。2.x 统一采用 **skills-only** 投递（`/openspec-*` 或 `$openspec-*` 加上统一入口 `/openspec`），`delivery` 配置已退役为忽略项（`openspec config list` 标 `(retired in 2.0, ignored)`）。详见 [02](02-起步-claude-code-codex-与-dsh-多工具落地.md) 与 [90](90-附录-给机器看的-agent-协议.md)。

### Q44: 从 0.12 / 1.x 旧版本升级，`openspec update` 要分步跑很多次吗？

**A**: 不用。交互式 `openspec update` 支持从 **0.12 以来任意旧版本一次升级到位**：内置历史指纹库会自动清理未改动的原厂旧命令文件、保留并列出手工改动文件，且绝不跨符号链接误删目标。注意几条边界：① 非交互环境下清理旧 `~/.codex/prompts/opsx-*.md`、已手改项目旧文件或损坏/过旧的 `.skill-lock.json` 时仍需显式 `--force`；② 仅默认 registry 的全局 npm 安装会在交互 `update` 中提供 CLI 自升级（Homebrew/Standalone/Nix 等需按 `openspec version --check` 提示升级）；③ `.dsh/skills/openspec-*` 属于无条件清理目录，升级前请先备份手改内容。详见 [02](02-起步-claude-code-codex-与-dsh-多工具落地.md) 与 [90 · 机器协议](90-附录-给机器看的-agent-协议.md)。

### Q45: 升级后 `openspec validate` 突然报错了，是回归吗？

**A**: 多半是更严格的校验拦住了原先静默漏检的问题：损坏的 `config.yaml` 或非法 `lifecycle:`（ERROR 退出 `1`）、非标 delta 段头如 `## DEPRECATED Requirements`（ERROR）、delta 未归属自由正文或无意义块（WARNING；顶部 YAML frontmatter 在 `validate --strict` 下已豁免）、scenario 缺 `WHEN`/`GIVEN` 或 `THEN`（WARNING，`--strict` 失败）、`MODIFIED` 超 500 字符且比主 spec 更长（WARNING）。另外 `openspec-explore` 常驻正文约 1,029 词（创建 change / 项目恢复拆到按需 `references/`）；v2.5.0 又缩短了 Propose/Apply/Verify 等技能。升级 CLI 后跑 `openspec update` 即可生效。详见 [33 · 治理与防漂移](33-治理-硬软能力边界与长期防漂移.md) 与 [90 · 机器协议](90-附录-给机器看的-agent-协议.md)。

---

## 压缩结论

1. **核心资产永远在 `openspec/`**，三款主力工具（Claude Code / Codex / DSH）共享同一份项目事实与技能真身。
2. **日常先用 `/openspec`（`$openspec`）统一路由**，升级 CLI 后用 `openspec update --dry-run` 预演再刷新技能。
3. **本页定性、正文学透**：系统上手看 `01`–`04`，实战看 `10`–`12`，定制看 `20`–`23`，规模化与治理看 `30`–`33`，查命令与协议看 `90`–`91`。
