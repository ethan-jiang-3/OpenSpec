# OpenSpec 学习手册 · v3.1 总导读

> **核心原则**：按真实工程成长曲线组织五部曲——**先配好工具跑通控制环，再吃透核心实战，再沿四阶阶梯定制，最后扩展到团队、多仓与长期治理**；同一概念全书**只教透一次（Teach Once）**。
>
> 术语表、13 个工作流技能与全量 CLI 命令速查已独立收归 [`91 · 核心术语与命令技能速查`](91-附录-核心术语与命令技能速查.md)；1.x `/opsx:*` 迁移历史收归 [`99 · FAQ 与升级迁移`](99-FAQ-常见问题与升级迁移.md#从-1x-升级到-2x)；各篇写作规范见文末 [《内容宪章》](#内容宪章写作规范)。

| 项 | 值 |
|---|---|
| **手册版本** | **v3.1**（对齐 OpenSpec 2.5.0） |
| **对齐 OpenSpec** | 2.5.0（`skills@1.11.0` · 87 工具 · 13 技能） |
| **本版日期** | 2026-12 |

---

## 一、OpenSpec v2.5.0 的五条核心支柱

在每个 coding agent 都自带 Plan Mode 的今天，OpenSpec 解决的不是“单次会话列计划”，而是**Git 原生、宿主无关的软件演化控制环**：

1. **三层纯文本事实模型**：`openspec/config.yaml`（怎么做）、`openspec/specs/`（系统当前承诺什么）、`openspec/changes/`（这次增量怎么改）——归档自动沉淀回基线。
2. **宿主无关与多工具共仓**：项目事实层（`openspec/`）与技能入口层（`.agents/skills/`）彻底解耦，Claude Code、Codex、DSH 共享同一份事实与技能真身。
3. **四阶渐进定制阶梯**：`profile`（入口多少）→ `config.yaml`（静态提示）→ `lifecycle:` + 宿主 Hooks / CI（检查点与硬拦截）→ `schema.yaml`（工作流骨架）。
4. **单仓团队到多仓规模化**：`1 change = 1 分支` + capability path 并行边界 → DevOps/CI 门禁 → `store` / `presets` / `dedicated checkout` 多仓协作。
5. **硬软治理边界与防漂移**：代码判定的硬门控（Hard）与 prompt 软引导（Soft）泾渭分明，三级按需过滤读避免上下文膨胀。

---

## 二、按角色与目标选阅读路线（6 条）

| # | 你的目标 | 推荐阅读路径（点击直达） |
|---|---|---|
| **路线 1** | 今天就要在 Claude Code / Codex / DSH 里用起来 | [01 上手与控制环](01-起步-控制环思维与快速上手.md) → [02 三工具落地](02-起步-claude-code-codex-与-dsh-多工具落地.md) → [03 核心模型](03-起步-核心模型-三层事实-dag-与-delta-spec.md) → [10 棕地实战](10-实战-棕地主线-从探索到归档全周期.md) |
| **路线 2** | 从头系统吃透方法论与核心实战 | [01](01-起步-控制环思维与快速上手.md) → [02](02-起步-claude-code-codex-与-dsh-多工具落地.md) → [03](03-起步-核心模型-三层事实-dag-与-delta-spec.md) → [04](04-起步-设计思想-brownfield-actions-与短反馈环.md) → [10](10-实战-棕地主线-从探索到归档全周期.md) → [11](11-实战-绿地设计-从零切分系统与首版基线.md) → [12](12-实战-变道修订-修改-artifacts-与在途收敛.md) |
| **路线 3** | 把团队规约、钩子或自定义流程配强 | [20 架构边界](20-定制-架构边界与约束归位.md) → [21 `config.yaml` 写作](21-定制-config-yaml-高杠杆写作指南.md) → [22 钩子与宿主 Hooks](22-定制-工作流钩子与扩展注入.md) → [23 自定义 Schema](23-定制-自定义-schema-改造工作流骨架.md) |
| **路线 4** | 带团队落地 Git 协作、DevOps 与 CI 硬门禁 | [02 三工具落地](02-起步-claude-code-codex-与-dsh-多工具落地.md) → [30 团队 Git 协作](30-规模化-团队协作与-git-工作流.md) → [31 DevOps 与 CI](31-规模化-devops-发布验证与-ci-门禁.md) → [33 治理与防漂移](33-治理-硬软能力边界与长期防漂移.md) |
| **路线 5** | 跨仓库共享规划、分发配置或并发 Worktree | [20 架构边界](20-定制-架构边界与约束归位.md) → [22 钩子](22-定制-工作流钩子与扩展注入.md) / [23 Schema](23-定制-自定义-schema-改造工作流骨架.md) → [32 多仓协作](32-规模化-多仓协作-store-presets-与并行-checkout.md) |
| **路线 6** | 深挖机器协议与硬软治理底线 | [03 核心模型](03-起步-核心模型-三层事实-dag-与-delta-spec.md) → [20 架构边界](20-定制-架构边界与约束归位.md) → [33 治理与防漂移](33-治理-硬软能力边界与长期防漂移.md) → [90 机器协议](90-附录-给机器看的-agent-协议.md) |

---

## 三、完整文件地图（五部曲 · 20 篇）

### 导读（2 篇）
- [`README.md`](README.md) — 外部入口与快速目录
- [`00-index.md`](00-index.md) — 本页：五部曲总导读、阅读路线、图解索引、写作宪章与版本历史

### 第一部 · 起步与心智模型（`01`–`04`）
| 篇 | 文件 | 唯一职责 |
|---|---|---|
| 01 | [01-起步-控制环思维与快速上手.md](01-起步-控制环思维与快速上手.md) | Plan Mode 时代为什么还要 OpenSpec + 5 分钟跑通第一条 change |
| 02 | [02-起步-claude-code-codex-与-dsh-多工具落地.md](02-起步-claude-code-codex-与-dsh-多工具落地.md) | Claude Code、Codex 与 DSH 双作用域投递、调用拼法、各自钩子与踩坑 |
| 03 | [03-起步-核心模型-三层事实-dag-与-delta-spec.md](03-起步-核心模型-三层事实-dag-与-delta-spec.md) | 一处讲透三层事实模型、capability path、Artifact DAG 与 Delta Spec |
| 04 | [04-起步-设计思想-brownfield-actions-与短反馈环.md](04-起步-设计思想-brownfield-actions-与短反馈环.md) | SDLC 三代演进、Brownfield-first、Actions-not-phases、`explore` 围栏与新完成定义 |

### 第二部 · 核心实战工作流（`10`–`12`）
| 篇 | 文件 | 唯一职责 |
|---|---|---|
| 10 | [10-实战-棕地主线-从探索到归档全周期.md](10-实战-棕地主线-从探索到归档全周期.md) | BuildFlow 棕地全主线（含 2 分钟 Plan Review、现实反咬回修与 `show --diff` / `verify`） |
| 11 | [11-实战-绿地设计-从零切分系统与首版基线.md](11-实战-绿地设计-从零切分系统与首版基线.md) | BuildFlow 0→1 五条 MVP Capability 切分、接缝对齐与立首版基线 |
| 12 | [12-实战-变道修订-修改-artifacts-与在途收敛.md](12-实战-变道修订-修改-artifacts-与在途收敛.md) | 修改 Artifacts 四路径、`/openspec-update-change`、方向变动判断与在途四处置 |

### 第三部 · 渐进定制阶梯（`20`–`23`）
| 篇 | 文件 | 唯一职责 |
|---|---|---|
| 20 | [20-定制-架构边界与约束归位.md](20-定制-架构边界与约束归位.md) | 四大结构对象 + 正交 `profile` + 7 槽位约束归位决策树 |
| 21 | [21-定制-config-yaml-高杠杆写作指南.md](21-定制-config-yaml-高杠杆写作指南.md) | Level 1：静态提示层强配置写法、5 消费者路由、多语言 SSOT 与验证闭环 |
| 22 | [22-定制-工作流钩子与扩展注入.md](22-定制-工作流钩子与扩展注入.md) | Level 2：`lifecycle:` 检查点 + `custom.*` + Claude / Codex / DSH Hooks 与 CI 横评 |
| 23 | [23-定制-自定义-schema-改造工作流骨架.md](23-定制-自定义-schema-改造工作流骨架.md) | Level 3：四级升级路径、`schema.yaml` 解剖、三层解析与避坑 |

### 第四部 · 团队规模化与长期治理（`30`–`33`）
| 篇 | 文件 | 唯一职责 |
|---|---|---|
| 30 | [30-规模化-团队协作与-git-工作流.md](30-规模化-团队协作与-git-工作流.md) | 单仓多人：1 change = 1 分支、capability path 并行、`sync-specs` vs 重基线 |
| 31 | [31-规模化-devops-发布验证与-ci-门禁.md](31-规模化-devops-发布验证与-ci-门禁.md) | 发布/验证/回滚装进 change + Standalone 二进制 CI 硬门禁 |
| 32 | [32-规模化-多仓协作-store-presets-与并行-checkout.md](32-规模化-多仓协作-store-presets-与并行-checkout.md) | 多仓唯一入口：三形态、Store 双模式、Root 解析顺序、Presets 与 Dedicated Checkout |
| 33 | [33-治理-硬软能力边界与长期防漂移.md](33-治理-硬软能力边界与长期防漂移.md) | Hard vs Soft 轴、四张简报与三级按需读、归档双轨五闸门、退役与受控 Rebaseline |

### 第五部 · 工程参考与速查附录（`90`–`99`）
| 篇 | 文件 | 唯一职责 |
|---|---|---|
| 90 | [90-附录-给机器看的-agent-协议.md](90-附录-给机器看的-agent-协议.md) | CLI 运行时 `--json` 契约、退出码与 `skills@1.11.0` 安装层架构 |
| 91 | [91-附录-核心术语与命令技能速查.md](91-附录-核心术语与命令技能速查.md) | 纯查阅参考：核心术语、13 个技能、全量 CLI 命令与 87 工具/环境变量表 |
| 99 | [99-FAQ-常见问题与升级迁移.md](99-FAQ-常见问题与升级迁移.md) | 45 个高频问答 30 秒速查 + 1.x `/opsx:*` 升级迁移专区 |

---

## 四、架构 SVG 图解索引（`figures/`，共 22 张）

| 图解文件 | 宿主章节 | 覆盖主题 |
|---|---|---|
| [`01-workflow-and-router.svg`](figures/01-workflow-and-router.svg) | [01](01-起步-控制环思维与快速上手.md) | `/openspec` 统一路由、四动词与三类事实源 |
| [`02-three-agents-delivery.svg`](figures/02-three-agents-delivery.svg) | [02](02-起步-claude-code-codex-与-dsh-多工具落地.md) | Claude Code、Codex 与 DSH 双作用域投递拓扑与四方钩子分工 |
| [`03-three-layer-model.svg`](figures/03-three-layer-model.svg) | [03](03-起步-核心模型-三层事实-dag-与-delta-spec.md) | 三层纯文本事实模型与归档收敛路径 |
| [`04-sdlc-to-openspec-loop.svg`](figures/04-sdlc-to-openspec-loop.svg) | [04](04-起步-设计思想-brownfield-actions-与短反馈环.md) | 三代 SDLC 演进到四动词短反馈环与完成新定义 |
| [`10-brownfield-change-lifecycle.svg`](figures/10-brownfield-change-lifecycle.svg) | [10](10-实战-棕地主线-从探索到归档全周期.md) | BuildFlow 棕地主线泳道与 6 个内置 `lifecycle` 检查点 |
| [`10-delta-merge-before-after.svg`](figures/10-delta-merge-before-after.svg) | [10](10-实战-棕地主线-从探索到归档全周期.md) | Delta Spec 归档合并前后对照（ADDED / MODIFIED / REMOVED） |
| [`11-greenfield-mvp-capability-map.svg`](figures/11-greenfield-mvp-capability-map.svg) | [11](11-实战-绿地设计-从零切分系统与首版基线.md) | Greenfield MVP 5 Capability 架构与边界 |
| [`12-artifact-editing-decision-tree.svg`](figures/12-artifact-editing-decision-tree.svg) | [12](12-实战-变道修订-修改-artifacts-与在途收敛.md) | 修改 Artifacts 的四条路径决策树 |
| [`12-in-flight-change-dispositions.svg`](figures/12-in-flight-change-dispositions.svg) | [12](12-实战-变道修订-修改-artifacts-与在途收敛.md) | Actions-not-phases 状态环、三步姿势与在途四处置 |
| [`20-four-objects-and-preset-resolution.svg`](figures/20-four-objects-and-preset-resolution.svg) | [20](20-定制-架构边界与约束归位.md) | 四大结构对象边界与 Schema / Preset 解析优先级链 |
| [`20-constraint-placement-decision-tree.svg`](figures/20-constraint-placement-decision-tree.svg) | [20](20-定制-架构边界与约束归位.md) | 项目级约束归位决策树（7 槽位） |
| [`21-config-injection-map.svg`](figures/21-config-injection-map.svg) | [21](21-定制-config-yaml-高杠杆写作指南.md) | `config.yaml` 10 顶层字段与 5 消费者路由 |
| [`22-hooks-layering-and-host-comparison.svg`](figures/22-hooks-layering-and-host-comparison.svg) | [22](22-定制-工作流钩子与扩展注入.md) | 四阶扩展阶梯与四类钩子横评（OpenSpec / Claude / Codex & DSH / CI） |
| [`22-lifecycle-checkpoints-and-composition.svg`](figures/22-lifecycle-checkpoints-and-composition.svg) | [22](22-定制-工作流钩子与扩展注入.md) | 6 个内置检查点 + `custom.*` 触发地图、fail-closed 校验与多仓组合 |
| [`23-schema-escalation-and-resolution.svg`](figures/23-schema-escalation-and-resolution.svg) | [23](23-定制-自定义-schema-改造工作流骨架.md) | 自定义 Schema 四级递进与三层解析优先级 |
| [`30-multi-dev-capability-coordination.svg`](figures/30-multi-dev-capability-coordination.svg) | [30](30-规模化-团队协作与-git-工作流.md) | 多人协作：异路径并行 vs 同路径同步重基 |
| [`31-lifecycle-and-ci-pipeline.svg`](figures/31-lifecycle-and-ci-pipeline.svg) | [31](31-规模化-devops-发布验证与-ci-门禁.md) | DevOps 发布检查点与 CI 硬门禁双闭环 |
| [`32-three-setups.svg`](figures/32-three-setups.svg) | [32](32-规模化-多仓协作-store-presets-与并行-checkout.md) | 三种项目形态（repo-local / store-only / store-optional） |
| [`32-store-two-patterns.svg`](figures/32-store-two-patterns.svg) | [32](32-规模化-多仓协作-store-presets-与并行-checkout.md) | Store 双模式协同与诊断边界 |
| [`33-hard-vs-soft-governance.svg`](figures/33-hard-vs-soft-governance.svg) | [33](33-治理-硬软能力边界与长期防漂移.md) | 硬能力与软能力治理边界全景 |
| [`90-agent-protocol-loop.svg`](figures/90-agent-protocol-loop.svg) | [90](90-附录-给机器看的-agent-协议.md) | 机器协议运行时闭环 |
| [`99-faq-router-map.svg`](figures/99-faq-router-map.svg) | [99](99-FAQ-常见问题与升级迁移.md) | 45 问六区速查地图与五部曲章节回跳 |

---

## 内容宪章（写作规范）

1. **一处教透（Teach Once）与目录独立**：每个核心机制只由一个权威章承担教学，其余章节只链不复抄；本手册保持完全自洽独立，只链接本目录章节或仓库源码/命令，不跨目录依赖其他消化资料集。
2. **五部曲编号区间**：导读 `00` · 起步与模型 `01–09` · 核心实战 `10–19` · 渐进定制 `20–29` · 规模化与治理 `30–39` · 参考与速查 `90–99`。
3. **章节通用脚手架**：H1 下首行必有 `>` 定位句；前 1–2 节给出加粗主轴句；统一以 `## 压缩结论` 收尾，普通正文章不设 `## 下一步` 跳转（导航集中在 `README.md` 与 `00-index.md`）。
4. **术语与样例统一**：OpenSpec 核心术语保持英文原词（`spec`/`specs`、`change`、`artifact`、`capability`、`requirement`、`scenario`、`delta spec`）；跨篇长案例统一使用建筑工程管理平台 **BuildFlow**；正文用现在时态，版本敏感页在定位句标明适用版本，不堆积历史 PR 编号。
5. **图种与视觉卫生**：架构/拓扑/决策图用 `figures/*.svg`（必带 `<title>` 与 `<desc>`，零 HTML 标签、零文字溢出）；时序/DAG/Git/甘特图用 Mermaid；禁用风险灯（🟢🟡🔴）。

---

## 版本维护与变更记录

> **两套版本维度**：**手册版本**（`v3.1`）代表本手册自身编排与深度版次；**对齐 OpenSpec**（`2.5.0`）代表对应的上游源码基线。历史演变摘要按里程碑收归下表，正文一律采用当前对齐版本的现在时态。

| 手册版本 | 日期 | 对齐 OpenSpec | 主要变更摘要 |
|---|---|---|---|
| v1.0–v1.5 | 2026-06 – 07 | 1.4.1 – 1.7.0 | 初代手册建立；补全 `explore` 四动词、nested capability path 与 Store 概念。 |
| v1.6–v1.13 | 2026-08 – 10 | 1.8.0 – 1.14.3 | 引入 vendor-neutral `.agents/skills/`、standalone 安装、`validate --archived`、Hard vs Soft 治理轴与初代四层级重编号。 |
| v1.14–v2.1 | 2026-10 – 12 | 1.15.0 – 2.4.0 | 对齐 OpenSpec 2.0 skills-only 投递、`global`/`project` 双作用域、`/openspec` 统一路由、`lifecycle:` 工作流钩子、`presets:` 与 `dedicated checkout`；建立 13 张架构 SVG 体系与现在时态正文规范。 |
| v2.2 | 2026-12 | 2.4.2 | 全册对齐 v2.4.1/v2.4.2（全局技能编辑保护、`skillsScope: project` 自动持久化、`project-config.md` 路由、Explore 瘦身、`skills@1.10.1`），新增旗舰工作流钩子专章并将 SVG 扩至 22 张。 |
| v3.0 | 2026-12 | 2.4.2 | 走出 1.x 历史分桶的五部曲体系重构（详见下方要点）。 |
| **v3.1** | **2026-12** | **2.5.0** | 对齐 `trackingFiles` 契约、七个工作流技能再瘦身、Explore 护栏回补、`config.yaml` 保真写入与 `skills@1.11.0`。 |

### v3.0 重构要点

- **五部曲重排**：重构为「起步与心智模型（`01`–`04`）→ 核心实战（`10`–`12`）→ 渐进定制阶梯（`20`–`23`）→ 规模化与治理（`30`–`33`）→ 工程参考（`90`/`91`/`99`）」。
- **正面回应 Plan Mode 与三工具落地**：`01` 以控制环视角正面回答 Plan Mode 时代为何仍需 OpenSpec；原第 50 章扩展为 **Claude Code + Codex + DSH 三工具落地指南**并前移至 `02`（重绘 `02-three-agents-delivery.svg`），`22` 同步补齐 DSH `cordis.patch.yml` 与 `dsh-hooks-*` 桥接。
- **合并去重与补强实战**：合并旧版重复哲学篇、合并变道修订与在途收敛为 `12`，`10` 补入「2 分钟 Plan Review」与归档前 `show --diff` / `verify` 双检，`21` 与 `31` 瘦身去重。
- **纯速查与历史隔离**：剥离独立 [`91-附录-核心术语与命令技能速查.md`](91-附录-核心术语与命令技能速查.md)，将 1.x `/opsx:*` 迁移彻底隔离进 `99-FAQ`。
