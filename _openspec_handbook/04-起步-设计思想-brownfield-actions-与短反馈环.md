# 04 · 起步：设计思想——Brownfield、Actions 与短反馈环

> 前 3 篇让你跑通了工具、配好了多 Agent 环境、摸清了三层模型与 Delta Spec。这一篇把视角抬高一层，回答底层方法论问题：**为什么 OpenSpec 坚持 Brownfield-first、拒绝阶段锁（Actions, not phases），并把 `explore` 放进四动词短反馈环？**

---

## 一、从三代 SDLC 看懂 OpenSpec 为什么长这样

OpenSpec 背后的 5 条设计哲学——**fluid not rigid**（流动不僵化）、**iterative not waterfall**（迭代不瀑布）、**easy not complex**（低摩擦）、**brownfield not just greenfield**（棕地优先）、**scalable**（可伸缩）——合起来就是一句话：

> **OpenSpec 不是为“一次性想透的完美新项目”设计的，而是为“真实世界里持续增量改代码”的 AI 协作时代设计的。**

把软件开发生命周期的三代演进放在一张图里，立刻看清它的历史站位：

![从传统 SDLC 阶段锁到 OpenSpec 四动词短反馈环](figures/04-sdlc-to-openspec-loop.svg)

| 演进代际 | 核心运作方式 | 解决的问题与剩余缺口 |
|---|---|---|
| **瀑布 / V 模式（1970s–1980s）** | 需求(锁) → 设计(锁) → 开发 → 测试单向推进 | 适合起点就完全锁死的航天/军工；在真实软件里，代码现实一反咬设计，文档就与系统彻底脱节 |
| **敏捷 Sprint（2001）** | `plan → build → review → retro` 短反馈环 | 破除了阶段锁，但把文档降为次要；进入 AI 编码时代后，缺少结构化上下文围栏，极易滑向失控的 Vibe Coding |
| **AI 时代 · OpenSpec** | **`explore ⇄ propose ⇄ apply → archive`** | **继承敏捷的短反馈环，同时把 `spec` 升格为人和 AI 共用的受控上下文围栏**，让增量变化既流动又可追溯 |

在 AI 辅助语境下，Agile 的 Sprint 动作一一映射为 OpenSpec 的四个动词：

| 敏捷 Sprint | OpenSpec 对应动词 | AI 时代的增量价值 |
|---|---|---|
| `plan`（规划） | `propose`（形成 change） | 产出结构化四件套作为人机对齐边界 |
| `build`（构建） | `apply`（按单实施） | 在受控上下文内逐项落地并允许回头回修 |
| `review` + `retro`（审视与复盘） | `explore`（围栏内打磨） + `archive`（沉淀基线） | 把 AI 拉进一致性审校，再把变更焊入长期 `specs/` 坐标 |

---

## 二、为什么坚持 Brownfield-first（棕地优先）

现实中 90% 的软件工程都是 **brownfield（棕地）**——接手跑了几年、背满历史包袱与隐性约定的老代码库继续迭代，而不是一张白纸的 **greenfield（绿地）**。

很多传统 spec 工具让人三周后弃用，根因在于它们隐含了 greenfield 假设：逼你在动第一行代码前先把整个老系统全部测绘写成大部头规格书。

OpenSpec 反其道而行之：**先承认老系统现在的样子，只要求你把“这次要动的那一块”写清 delta spec。**

> 以建筑工程管理系统 BuildFlow 为例——系统已上线项目管理、材料与审批模块。现场反馈“任务标完成后没触发验收通知”，或产品要给“材料审批”把时限从 3 天压缩到 1 天：你不需要重写全系统说明书，只需针对当前基线开一条聚焦的 `change`，精确表达 `MODIFIED` / `ADDED` 行为增量，改完归档自动长出一块正式基线。

以 `change` 为管理中心而不是以“整个系统蓝图”为中心，直接换来三件高价值资产：**清晰的边界、聚焦的评审对象、以及随归档自然生长的行为坐标系**。

---

## 三、为什么拒绝阶段锁：Actions, not phases

瀑布与重型流程工具的“阶段锁”暗含了四个在真实工程中极其脆弱的假象：① 需求签字后不会变；② 设计定稿后不会被代码现实打脸；③ 开发只是机械照图施工；④ 测试只是最后盖章。

OpenSpec 的核心信条是 **Actions, not phases**：

- `explore`、`propose`、`apply`、`archive` 是**随时可往返的动作**，不是过了就不能回头的单向闸门；
- Artifact DAG 里的依赖是**使能条件（enabler）**而非组织官僚锁——写代码本身是最直接的验证手段，实现中途撞见性能瓶颈或接口现实，随时用 `/openspec-update-change` 回头修订 `design.md`、`specs/` 或 `tasks.md` 再继续 `apply`。

```mermaid
gantt
    title 传统阶段锁 vs OpenSpec 随时回修
    dateFormat  X
    axisFormat %s
    section 传统阶段锁
    需求（锁定）                    :done, 0, 2
    设计（锁定）                    :done, 2, 4
    开发（发现设计不对，只能硬憋）   :crit, 4, 7
    测试                            :7, 9
    section OpenSpec 动作环
    propose 起草四件套              :done, 0, 2
    explore 在围栏内反复打磨        :crit, 2, 3
    apply 开始实现                  :active, 3, 5
    撞见现实，回头 update design    :crit, 5, 6
    按新方案继续实现                :active, 6, 8
    archive 沉淀回基线              :8, 9
```

> **方法论定性：实现中途回头改规划，不是失败，本来就是软件开发不可或缺的一部分。**（具体如何改、范围变大要不要重开、以及在途 change 积压后怎么收拾，见 [12 · 变道修订：修改 Artifacts 与在途收敛](12-实战-变道修订-修改-artifacts-与在途收敛.md)。）

---

## 四、为什么把 `explore` 放进四动词环：Change 就是打磨围栏

很多人以为 `explore` 只用在动手前“查一下老代码”。实际上 **`explore` 更大的杠杆在 `change` 初稿出来之后**：

- **多文件接缝最容易滋生 LLM 幻觉**：`propose` 一口气生成 `proposal`、`specs`、`design`、`tasks` 四份文件时，接缝处经常出现隐蔽矛盾（例如 `proposal` 写只导出当前筛选范围，delta spec 的 scenario 却写成导出全部数据）。
- **成形的 `change` 恰好构成有限围栏**：相比让 AI 漫无边际地扫描整个代码库，把 `explore` 框在当前 `change` 的四件套里反复追问自洽性、查遗漏的异常路径、核对现有代码真实字段，准度会提升一个量级。

一句话记住两者的配合：**`propose` 负责快速产出可审查的初稿，`explore` 负责在围栏内把它打磨到真正自洽。**

---

## 五、为什么流程扩展选声明式 `lifecycle:`，而不是 shell-hook runner

顺着 *Actions, not phases* 往前走，团队常希望在建单、实施、归档前后插入固定检查或提醒。很多工具会做成刚性的 shell-hook runner（CLI 在后台暗自起子进程跑脚本、失败即卡死），OpenSpec 却刻意拒绝这条路线：

1. **CLI 坚持只读解释与投递、零子进程**：不绕过宿主 coding agent 的命令审批与沙箱信任链；
2. **跨 87 款 AI 工具可移植**：把检查点指令声明在 `openspec/config.yaml` 的 `lifecycle:` 里，由当前宿主按 `suggest`（暂停问人）或 `auto`（权限内直跑）推进；
3. **硬红线归位给专门工具**：需要物理阻断的安全底线、格式化与测试门禁，交由宿主原生 Hooks（Claude Code / Codex / DSH）与 CI 承担——详见 [22 · 工作流钩子与扩展注入](22-定制-工作流钩子与扩展注入.md)。

---

## 六、重新定义「完成」与 OpenSpec 对 AI 的真正期待

### 1. 代码写完 ≠ 完成

很多团队默认把“功能跑起来、代码提交了”当作结束。OpenSpec 提出了更严谨的完成标准：

> **真正的完成，不只是代码存在，而是这次 change 已被表达清楚、验证实现，并将行为变化沉淀回正式 `openspec/specs/` 基线。**

> 以 BuildFlow 为例——AI 已经把“施工安全巡检”写出来了，代码也能跑，但回头一看：`tasks.md` 没勾完、delta spec 漏写了巡检记录与整改单的联动行为、`archive` 也没执行。三个月后团队没人说得清安全巡检到底承诺了什么——在 OpenSpec 眼里，这绝不算“完成”。

这也是为什么在实现收尾处有两条重要护栏：
- `apply` 的 `all_done` 只代表 `tasks.md` 里的 checkbox 全部打勾，不代表行为与边界已验收完毕（归档前仍应审阅 diff 或跑 `/openspec-verify-change`）；
- 内置 `tasks.md` 要求每条任务自带内联 verification 标准，把验证从“最后补一笔”前移到每一步施工中。

### 2. 把 AI 放进「受控契约协作」而不是纯聊天盲写

OpenSpec 不把 AI 当作无约束的“自动码农”，而是给它搭建了一套**有边界、有基线、有确定性查询 API** 的受控工作台——连 `/openspec` 路由器遇到未安装的技能都必须停步要求补装、绝不私自用裸 CLI 拼凑替代。这印证了它的一贯立场：**用轻量结构锁住底线，把人机算力集中在高价值判断上。**

### 适用边界与常见误区澄清

- **最适合**：已有代码库的持续增量迭代、希望 AI 参与但不跑飞的工程团队、多 change 并行且需要清晰评审/审计留痕的项目。
- **不适合**：5 分钟写完即扔的一次性探针脚本，或完全不打算留存行为基线的临时原型。

| 常见误解 | 真实边界 |
|---|---|
| 「OpenSpec 是重型流程工具」 | 默认 `core` 只需 `propose → apply → archive` 三步主干，比传统重型流程轻得多 |
| 「必须写完所有规划文档才允许改代码」 | `apply.requires` 仅要求 `tasks` 存在作为使能前提；可选文档不锁死，中途随时可回头修订 |
| 「`explore` 只是开工前看一眼代码」 | `change` 成形后的反复 `explore` 才是揪出多文档接缝幻觉的关键杠杆 |
| 「只适合大团队大项目」 | 个人开发者用 `core` profile + `global` 作用域几乎零维护成本，且可随团队成长平滑升级到 `lifecycle:` / `presets:` / `store` |

---

## 压缩结论

1. **继承敏捷短反馈环，补上 AI 时代的上下文围栏**：用结构化的 `specs/` 与 `changes/` 替代易失的口头对齐与失控的 Vibe Coding。
2. **Brownfield-first 是现实主义选择**：不要求先画完整个老系统的完美蓝图，只围绕“这次要动的那一块”做精确增量。
3. **Actions, not phases**：动作随时可往返，实现中途回头修正 `design`、`specs` 或 `tasks` 是正常工程反馈，不是流程失败。
4. **`change` 既是交付物，也是 `explore` 的打磨围栏**：`propose` 出初稿、`explore` 捉接缝幻觉，两者交替直到规划经得起推敲。
5. **重新定义完成**：代码落地 + 校验通过 + `archive` 沉淀回正式 `specs/` 基线，才算真正闭环。
