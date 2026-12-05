# 20 · 高级：OpenSpec 的软件开发生命周期思想

> 这一篇不再讲"按钮在哪""命令怎么敲"，而是讲 OpenSpec 对软件开发这件事本身的理解。
> 它放在高级区最前面，因为先理解这套生命周期思想，后面的 config、schema、store 才不会变成孤立机制。

> **现实边界。** 主 specs 可以按嵌套 capability path 切分，却不会自动检索“当前相关”的 specs；agent 仍需按 change scope 选择上下文。本文 `/openspec-*` 为 Claude Code 等宿主的技能调用示例；tasks 的逐项 verification 是内置 schema 的生成指令合同（checkbox 计数语义见 [25](25-高级-自定义-schema-创建自己的工作流.md)）。

---

## OpenSpec 核心哲学：为什么这样设计

OpenSpec 的 5 条设计哲学（详见 [`00-index`](00-index.md#openspec-核心哲学为什么这样设计)），这里不再逐条复述，只结合本章主题讲最关键的一句：

> **OpenSpec 不是为"完美的新项目"设计的，而是为"真实世界里的增量改代码"设计的。**

这 5 条哲学——fluid not rigid、iterative not waterfall、easy not complex、brownfield not just greenfield、scalable——每条都是下面各节论述的底层前提。如果不熟悉，建议回 00-index 扫一眼表格再继续。

---

## 传统 SDLC vs OpenSpec：核心差异

在理解 OpenSpec 之前，先花一点时间看 SDLC 是怎么一步步走到今天的——知道"为什么会有敏捷"，才真正理解"为什么 OpenSpec 长这样"。

### SDLC 简史：从瀑布到敏捷

```text
1970s 瀑布式              1980s V 模式              2001 敏捷
────────────              ────────────              ────────────
需求→设计→开发→测试       需求拆解→逐层验证         短迭代 sprint
      ↓                         ↓                         ↓
过了就不能回头            每一步有对应测试          持续反馈、拥抱变化
      ↓                         ↓                         ↓
问题：阶段锁              问题：阶段锁没破          突破：靠短反馈环反复精炼
```

**瀑布式**（1970s）是最早的正规 SDLC：需求→设计→开发→测试线性排开，适合需求在起点就完全锁死的场景（航天、军用软件）。**V 模式**（1980s）在其上加了左右对称的逐层验证，但仍是线性推进，**阶段锁**没有破。

**敏捷**（2001 Agile Manifesto）是根本性转折：它借鉴丰田精益（小批量、即时反馈），换掉了"一次性完美蓝图"的世界观，转而依靠**短反馈环在有限上下文里反复精炼**。

### OpenSpec 就是敏捷在 AI 辅助时代的落地

Agile 的 sprint 循环（plan → build → review → retro），在 AI 辅助的语境下被 OpenSpec 落成了四个动词：

| 敏捷 sprint | OpenSpec 动作 |
|---|---|
| `plan`（规划） | `propose`（形成 change） |
| `build`（构建） | `apply`（实施） |
| `review` + `retro`（审视与复盘） | `explore`（反复打磨、探现状） + `archive`（沉淀回基线） |

把 `explore` 和 `propose` 拆开是 OpenSpec 在 AI 时代做的关键区分——在敏捷里，review 和 retro 主要靠人来做；在 OpenSpec 里，explore 可以把 AI agent 也放进反馈环，让它在 change 的有限上下文里反复核对自洽性、查矛盾、补漏的 scenario。**Agile 说"拥抱变化"；OpenSpec 说"把变化框进一个 change，用 explore 在围栏里反复打磨到自洽"**——同一套思想，只是 OpenSpec 多了 spec 做上下文锚点、多了 AI agent 做信息加工。

区别也在这里：敏捷里"文档"是次要的、可选的（"working software over comprehensive documentation"）；OpenSpec 里 spec 是一等公民——因为 **AI agent 需要它做有限受控上下文**。没有 spec，AI 就是 Vibe Coding（随口说说→自由发挥→不知不觉失控）；有了 spec，AI 在围栏里探、改、验，每一步都在受控范围里。

```mermaid
graph TB    
    subgraph OpenSpec 方式
    E[explore 探现状] -.可反复穿插.-> B1
    B1[形成 change] --> B2[写 artifacts]
    B2 -.反复 explore 打磨.-> B2
    B2 --> B3[开始实现]
    B3 -.回头修正.-> B2
    B3 --> B4[沉淀回基线]
    B4 -.下一个 change.-> B1
    end
```

| 维度 | 传统 SDLC（瀑布 / V 模式） | OpenSpec（敏捷思想的延续） |
|------|--------------------------|--------------------------|
| **阶段切换** | 单向门，过了就不能回头 | 随时可以回头修正 |
| **完成定义** | 代码写完就算完成 | 代码 + spec 沉淀才算完成 |
| **需求变更** | 视为失败或返工 | 视为开发的正常部分 |
| **文档更新** | 要么不改，要么整份重写 | 增量修改（delta spec） |
| **适用场景** | 需求明确的新项目 | 需求模糊的老项目增量开发 |
| **底层哲学** | 一次性完美蓝图 | 短反馈环 × 有限上下文 × 反复精炼 |

---

## 先说结论

OpenSpec 对软件开发生命周期的理解，可以压缩成 5 句话：

1. 软件开发不是"先想完再动手"，而是**边做边学**
2. 真正需要管理的不是抽象项目，而是**一次次可追踪的 change**
3. 系统当前能力必须有一个**正式基线**
4. 新工作应该先表达成**增量变化**，而不是重写整个世界
5. AI 的价值不是替代思考，而是**帮你先把想法探清楚、打磨到自洽（`explore`），再沉淀成可执行 artifact**

如果把这 5 句吃透，OpenSpec 大多数设计都会变得很顺。

---

## 一、为什么它拒绝"阶段锁"的四个假象

瀑布和 V 模式之所以让人在真实项目里举步维艰，不在于它们步骤有错，而在于**阶段锁暗含了四个脆弱的假象**：

- 需求一旦签字就不会再变
- 设计一旦定稿就不会被代码现实打脸
- 开发只是照图施工的机械执行
- 测试只是最后补一道签收门

OpenSpec 采取的是现实主义立场：写代码本身就是最直接的验证手段，实现中途几乎必然会撞见规划阶段没想透的边界、性能约束或数据现实。与其硬撑着按错设计做完、让文档和代码彻底脱节，不如把修订 `proposal`、`specs`、`design` 直接纳入同一条 change 闭环。

这里最关键的不是"工具允许回头改"，而是方法论上的定性：

> **回头改，不是失败；回头改，本来就是开发的一部分。**

---

## 二、为什么它把"change"放在中心

很多工具把"项目"放在中心，OpenSpec 则把 `change` 放在中心。因为现实里大多数软件工作都不是从零发明一个新系统，而是对已有系统施加一次增量变动：增加一个 capability、修正一个 capability、删除过时能力，或收缩范围先交一个 MVP。

所以 OpenSpec 不会一上来就逼你回答"你的系统全貌是什么"，而是先问三个聚焦的问题：

- 这次要改哪一块？
- 这次 change 的边界是什么？
- 这次 change 准备怎么落地？

> 以建筑工程项目管理系统 BuildFlow 为例——当前系统已有项目、任务、材料模块。两种场景都是一个 `change`：
> ① 产品经理想加"施工进度看板"——不是"重新定义项目管理"，而是在已有 UI spec 基础上新增一个 `dashboard` capability，写这次 change 的 proposal、delta spec、design、tasks 就行。
> ② 现场反馈：任务标记"已完成"后没触发验收通知——这也不是"重写任务系统"，当前 tasks spec 已有基线，这次 change 只修一条不符预期的行为，改完把 delta merge 回正式 spec。

以 `change` 为中心换来三件清晰的资产：边界清晰、审查对象清晰、历史沉淀清晰。

---

## 三、为什么它坚持要有正式基线

`openspec/specs/` 是 OpenSpec 里最常被低估的一层。如果只有 `changes/` 而没有稳定的 `specs/` 基线，你会立刻失去四样判断依据：不知道当前正式认定的行为是什么、看不出这次 change 是在新增还是修改、理不清并行 change 之间的关系，archive 也就没有真正的沉淀对象。

所以 `specs/` 的意义不是"再多一套文档"，而是：

> **给整个开发过程提供一个当前 capability 坐标系。**

> 以 BuildFlow 为例——当前 `specs/materials/spec.md` 规定材料审批 3 个工作日内完成。甲方要求工地进度加快，压缩到 1 个工作日。如果没有正式基线，你只能说"我们现在想要 1 天"。但真正的 change 语义是：当前正式行为是 3 天，这次 change 把它改成 1 天。正因如此，delta spec 里才需要出现：
>
> ```markdown
> ## MODIFIED Requirements
> ```
>
> 它的价值不在于形式，而在于承载了 change 语义。

---

## 四、为什么它推崇 delta spec 而不是重写整份 spec

传统上，团队改需求往往走向两个极端：直接改代码不改文档，或者改文档时整份重写。OpenSpec 走第三条路——只写本次改动的 `delta spec`。

对已有代码库而言，每次重写整份 spec 会让审查者被迫做"脑内 diff"、让并行 change 频繁打架、也容易抹掉历史理由；而 `delta spec` 直接围绕"变化"本身展开，天然适合 review、多人并行与归档后自动沉淀回基线。

> 以 BuildFlow 为例——要给"项目报告"模块新增导出能力。整份重写的话，要交一大篇新 export spec，审查者要逐行找你到底改了什么。用 delta spec 只要三笔：
> - `ADDED`：支持导出施工日志（CSV）
> - `ADDED`：支持导出建材清单（XLSX）
> - `MODIFIED`：导出入口对项目经理和监理同时可见
>
> 这样 reviewer 一眼就知道你改的到底是什么。

---

## 五、为什么它把 planning 文档拆成 proposal / specs / design / tasks

这里其实也体现了它的软件开发观。

它认为"一次变更"内部不是只有一种信息，而至少有 4 层信息：

| 层 | 关注点 | 典型问题 |
|----|--------|----------|
| `proposal` | 业务意图与范围 | 为什么做？做到哪儿为止？ |
| `specs` | 行为合同 | 用户和系统将看到什么变化？ |
| `design` | 技术方案 | 用什么方式实现，为什么这样选？ |
| `tasks` | 落地步骤 | 真正要做哪些工作项？每项如何验证完成？ |

这 4 层如果糊成一团，会有两个后果：

- 讨论时总是跨层跳来跳去
- AI 生成时更容易把"需求、方案、任务"混成一锅

OpenSpec 的做法，本质上是在降低混乱。

> 以 BuildFlow 为例——甲方要求外部监理能登录系统在线审批。如果不拆层，文档里很容易同时混着：为什么甲方要求监理接入、监理登录后应该看到什么、用 SAML 还是 OIDC、哪几个页面和接口要改。拆开以后：
> - `proposal`：为什么现在接——甲方合同要求监理在线审批，第一版只覆盖材料验收环节
> - `specs`：登录行为——新增监理角色、权限范围（只看自己负责的项目）、失败场景
> - `design`：选 OIDC——甲方已有 Identity Provider，比 SAML 轻
> - `tasks`：先接 IdP → 做角色映射 → 补监理界面 → 写验收测试

> **tasks 验证契约**：内置 schema 要求每个 checkbox task 在同一条描述中声明 verification（test、command、可观察行为或交付 artifact）；只有横跨多个 implementation tasks 的集成验证才适合单列。这是 agent 的 schema instruction / 生成契约，不是 `openspec validate` 的语义质量硬校验。可复制的 bad/good 对照见 [52](52-实战-如何正确修改-artifacts.md)。

### explore：change 出来后，反复打磨它的手段

到这里，OpenSpec 生命周期上的四个动词都该登场了：

```text
explore  →  propose  →  apply  →  archive
勘测         出方案      施工       验收归档
```

这是装修那条比方的精确版——四个动作各对应装修的一环，比初级篇的笼统直觉更清楚。但 `explore` 有一个其他三个没有的特性：**它可以反复穿插**。

动手前探一下现状，只是 `explore` 的用法之一；它更大的价值在 `change` 出来**之后**——`change` 一成形（propose 生成了初稿），你就可以**反复 explore 这个 change、打磨它**。原因很实在：

- **初稿几乎一定有内部自洽性问题**。proposal 说"这次只改导出过滤"，可 delta spec 的 scenario 却写成"导出全部施工日志"——前后对不上。这种裂缝很常见，因为 LLM 生成有概率出幻觉，多个 artifact 一起生成时，接缝处最容易错。
- **change 本身就是 explore 的围栏**。`change` 一旦成形，就约定了上下文（proposal + specs + design + tasks 这一圈）。你在这个有限空间里反复 explore，核对一致性、查矛盾、补漏的 scenario——比漫无边际地探整个 codebase 准得多。
- 所以 `explore` 的真正价值，是在 change 出来**之后**才解锁的：**change 既是产物，也是 explore 的围栏**。

复杂系统尤其吃这一套——多个 capability spec 一起生成，跨 spec 的字段、状态、角色接缝处最易出幻觉，靠的就是反复 explore 把它们对齐。

> 一句话：`propose` 给你初稿，`explore` 让你把它打磨到自洽。两者常常交替——改一轮、探一轮，直到 proposal 经得起推敲，再进 `apply`。

---

## 六、为什么它强调"Actions, not phases"

这句话最好不要只当 slogan 看。

它实际上意味着一种非常具体的生命周期设计：

- 命令是动作，不是阶段门
- 依赖是使能条件，不是组织僵化的流程锁
- 文档不是一口气定死，而是可以持续修订

### 用时间线理解"阶段锁"vs"随时行动"

```mermaid
gantt
    title 传统阶段锁：发现问题只能憋着
    dateFormat  X
    axisFormat %s
    section 传统方式
    需求（锁定）    :done, 0, 2
    设计（锁定）    :done, 2, 4
    开发（发现设计有问题，但不能改）:crit, 4, 7
    测试            :7, 9
```

```mermaid
gantt
    title OpenSpec：随时可以回头修正
    dateFormat  X
    axisFormat %s
    section OpenSpec 方式
    写 proposal/specs/design/tasks :done, 0, 2
    反复 explore 打磨 proposal      :crit, 2, 3
    开始实现                        :active, 3, 6
    发现问题，回头改 design          :crit, 4, 5
    继续实现（基于修正后的 design）  :active, 5, 7
    archive 沉淀                    :7, 8
```

### 一个典型现实场景

在做"施工日志导出优化"时，你先写好了 proposal、specs、design、tasks，开始实现后才发现数据量比预估大，原设计的同步导出会把接口拖挂。传统阶段式心态会说"设计已经过了，先凑合做"；OpenSpec 的做法则是：

- 用 `/openspec-update-change` 回去修订 `design.md`，顺带复核其余 artifacts 的一致性
- 必要时同步调整 `tasks.md`；如果行为承诺变了，再补 `specs`
- 然后继续 `/openspec-apply-change`

这正是"action，不是 phase"的现实含义。

### 在固定检查点挂接扩展：为什么是声明式 Lifecycle Actions，而不是 shell-hook runner

顺着"Actions, not phases"往前走一步，团队常需要在 `create`、`apply`、`archive` 的前后（`before` / `completed`）挂接固定习惯——例如建好 change 后同步工单、实施前提醒核查授权边界、归档后起草发布说明。

很多流程工具的做法是引入一套刚性的 shell-hook runner（像 git hooks 那样由 CLI 在后台隐蔽跑脚本、失败即卡死流程）。OpenSpec 明确拒绝这条路线，而在 `openspec/config.yaml` 中提供声明式的 **Lifecycle Actions（`lifecycle:`）**：CLI 保持只读与咨询角色，只按检查点把命名指令投递给工作流技能，由宿主 agent 按 `suggest`（先请示确认）或 `auto`（受宿主权限约束直接执行）推进；真正不可妥协的工程红线（单测、lint、安全扫描）依然交给测试与 CI。

这样既守住了动作流的弹性，又避免 CLI 演变成重型流程编排器。具体字段语法与校验规则见 [23](23-高级-config-yaml-怎么写到真正好用.md)，硬门禁与软指导的治理边界见 [26](26-高级-治理边界与漂移维护.md)。

---

## 七、它其实在重新定义"完成"这件事

很多团队默认把"代码写完"当完成。

OpenSpec 的隐含标准更高一点：

> **完成，不只是代码存在，而是这次 change 已经被表达清楚、实现清楚、并沉淀回正式 spec。**

所以一个 change 真正闭环，至少要经历：

1. 有明确边界
2. 有可讨论的 artifact
3. 有实际实现
4. 有可回看的历史
5. 有沉淀回基线的结果

> 以 BuildFlow 为例——AI 已经把"施工安全巡检"功能写出来了：现场监理用手机提交巡检记录，系统自动生成整改单。代码能跑，但回头一看：`tasks.md` 没更新（checkbox 还空着），delta spec 没补全（`safety-inspection/spec.md` 没写巡检记录和整改单的关系），archive 更是没做。从 OpenSpec 视角，它不是一个真正"完成"的 change——spec 基线没更新，历史变更没结案，三个月后团队看不清"巡检功能到底承诺了什么"。这就是 OpenSpec 对"完成"更严格的定义：代码存在不算完成，change 被表达清楚、实现清楚、沉淀回基线才算。

这种"完成"观在实现与归档的交界处还对应两条重要机制：

- **`all_done` 不等于可以直接 archive**：`openspec instructions apply` 返回 `state: "all_done"` 只说明被追踪的 task checkbox 全部打勾，并不代表行为、边界场景和设计一致性已经验收完毕；归档前仍应做人工复核或运行 `/openspec-verify-change`。
- **归档同步由 agent 完成语义协调与结构校验**：`/openspec-archive-change` 会内联 `openspec-sync-specs` 把 delta spec 语义合并回主 `specs/`，经 `openspec validate --specs` 校验结构无误后再把 change 移入 `archive/`，让代码实现与基线更新在同一闭环内收口。

---

## 八、它对 AI 的真正期待是什么

OpenSpec 并不是把 AI 当作"自动写代码机器"。

它更像把 AI 放在一个更受约束的位置：

- 帮你起草 proposal
- 帮你整理 delta specs
- 帮你列 design 和 tasks
- 帮你按 tasks 实现
- 帮你用 `explore` 反复验证一致性（见上文 explore 一节）

也就是说，AI 被放进了一个**有 artifact、有边界、有状态**的工作流里。

这和纯聊天式"你帮我做个功能"很不一样。

> **方式 A：纯聊天**——"帮我给 BuildFlow 加个批量导出施工日志的功能。"AI 很快开始写代码，但 scope 模糊（导出哪些字段？什么格式？谁有权限？），做完没人说得清到底承诺了什么。
>
> **方式 B：OpenSpec 式**——`/openspec-propose add-bulk-diary-export`。先 explore 探现状（现有 diary 模块的 spec、导出权限在哪个 capability），再形成 change：为什么做（甲方要施工日志交审）、改哪些行为（支持按项目/日期范围过滤导出 CSV）、技术方案怎么选（异步导出还是同步）、任务怎么拆。然后 apply → archive。
>
> 方式 B 不是为了官僚化，而是让 AI 在有限受控上下文里干活——不容易跑飞。

在入口与能力边界上，OpenSpec 同样保持了“低摩擦 + 强约束”的平衡：

- **统一意图入口与有序串联（`/openspec` 路由技能）**：任意非空 profile 都会自动附带 `/openspec` 统一路由技能。你不必背诵所有技能名——直接说明意图（问“当前进度到哪了”、问“怎么配规则”、或者一次下达“实现这个 change 然后归档”），`/openspec` 会先查状态或参考手册，再路由到对应工作流技能，或按顺序一次跑完一个技能后再衔接下一个。
- **严格的技能边界（不拿零散 CLI 冒充缺失工作流）**：如果某一步需要的工作流技能在当前 profile 中未安装，OpenSpec 要求 agent 在该步停下来，明确告诉用户应通过 `openspec config profile` 与 `openspec update` 添加哪个技能，**绝不用拼凑的 CLI 命令去“假装”执行缺失的工作流，也不擅自换成别的流程**。这再次印证了它对 AI 的期待：在清晰的工作流契约里推进，而不是靠临场即兴绕路。

---

## 九、这套生命周期最适合什么，不适合什么

### 特别适合

- 既有代码库上的增量开发
- 想让 AI 参与，但又不想完全失控
- 需求、设计、实现需要留清晰痕迹的团队
- 多个 change 并行、需要较好边界管理的项目

### 不那么适合

- 只想临时试一个 5 分钟的一次性脚本
- 完全不想维护任何 spec 痕迹
- 团队根本不打算让 change 留档

OpenSpec 不是万能方案，它偏向的是"让增量开发可解释、可沉淀、可审查"。 

---

## 十、把整套生命周期用一句人话说完

如果要用非常口语的话总结 OpenSpec 的软件开发生命周期思想，可以这么说：

> **先承认系统现在是什么，再明确这次要改什么；先把变化表达清楚，再让 AI 和人一起去实现；实现过程中允许继续修正认知；最后把这次变化沉淀回正式基线。**

这句话里几乎已经包含了 OpenSpec 的所有核心设计选择：

- 为什么有 `specs/`
- 为什么有 `changes/`
- 为什么有 delta spec
- 为什么有 proposal / design / tasks
- 为什么 archive 这么重要
- 为什么它不喜欢 phase-locked 的流程

---

## 常见误区与澄清

| 误区 | 为什么错 | 正确理解 |
|------|---------|---------|
| "OpenSpec 是重型流程工具" | 3 个核心工作流技能/动作（propose / apply / archive）就能跑完一个 change，比传统工具轻很多 | 它是轻量级的，但有结构 |
| "必须先写完所有 artifact 才能开始实现" | `apply.requires: [tasks]` 确实是真实的使能前置条件（缺 `tasks.md` 时 `instructions apply` 会返回 `state: "blocked"` 并暂停实施）；但条件性或上游 artifact（如可选的 `design.md`）不会被锁死，任何 artifact 在实施中途都可通过 `/openspec-update-change` 回头修订 | 使能前置满足即可动工，中途随时可回头修正 |
| "delta spec 只是格式要求" | 它是增量思维的体现，适合老项目和并行开发 | 它是核心设计理念 |
| "archive 只是归档，不重要" | archive 是把变更沉淀回基线，是闭环的关键 | 没有 archive 就没有正式基线更新 |
| "OpenSpec 只适合大项目" | 个人项目也能用，profile 机制支持不同复杂度 | 从个人到企业都适用 |
| "explore 只是动手前探一下" | change 出来后可反复 explore 打磨 proposal；change 本身就是 explore 的围栏 | 它是贯穿始终的打磨手段 |

---

## 压缩结论

1. **边做边学，而非阶段锁死**：`propose` / `apply` / `archive` 是随时可往返的动作，实现中回头修订规划不是失败，而是开发的一部分。
2. **以 `change` 为管理中心**：聚焦"这次要改哪一块"及其清晰边界，而不是要求先写完整个系统的完美蓝图。
3. **用 `specs/` 锚定正式基线**：只有先承认系统当前承诺了什么，增量修改才拥有可审查的语义坐标系。
4. **用 `delta spec` 表达增量**：只描述本次新增、修改、删除或重命名的 requirement，让评审聚焦变化、降低并行冲突。
5. **用 `explore` 在围栏内把想法打磨到自洽**：AI 的价值不是放任自由写代码，而是在受控上下文里协助把变化表达清楚、实现清楚并沉淀回基线。
