# Workflow · explore

## 源文件

`src/core/templates/workflows/explore.ts` → `getExploreSkillTemplate()` + `getOpsxExploreCommandTemplate()`（当前 **418** 行；v2.4.2 瘦身后 416 行，瘦身前 608 行）

> **调用方式**：技能 `openspec-explore` [想法|change名|空]——Claude Code 等工具里 `/openspec-explore` [想法|change名|空]，Codex 用 `$openspec-explore` [想法|change名|空]。1.x 写作 `/opsx:explore`；v2.0.0 起命令文件已移除，`/opsx:` 只用于历史解释。
> **agent 看到的名字**：`openspec-explore`（skill）/ `OPSX: Explore`（command）
> **独立 CLI 命令**：无——explore 没有对应的 `openspec explore` CLI 命令，它是纯 agent 模板。
> **profile**：core（大多数用户默认可见）
> **v2.4.2 瘦身（`328b4e8` #2454）**：`SKILL.md` 从 **3,323 词砍到 1,002 词**（另 437 词迁入两个 reference，合计 1,439 词；模板 `explore.ts` **608 → 416 行**，diff `+60 / −252`，净减 192 行）。“怎么思考”的散文、示例对话、重复 guardrails 被删；“创建 change”与“项目未初始化恢复”两块移入新 reference `references/create-change.md`、`references/project-recovery.md` 按需加载。**skill 版与 command 版自此分叉**：skill 版删掉捕获表与 9 条 guardrails（只留 1 条），command 版（OPSX: Explore）仍保留捕获表。保留口径：不写代码、写文件前确认、stores/custom schemas/Create lifecycle 规则、ASCII-only 图示。上游要求升级后跑 `openspec update` 刷新已装技能。
> **v2.5.0 护栏回补（`cbd4eddf` #2478）**：`new change` 失败即停；不假定自定义 schema 把 specs 放在 `specs/`；写规划文件时套用 `instructions` 返回的 `context`/`rules`（含 linked preset）。当前 `SKILL.md` 1,029 词，`explore.ts` 418 行，`metadata.references`=`4855701395ca`。

## 一句话

explore 是**唯一不是 workflow 的 workflow**。它是 stance（姿态），不是 process（流程）。没有固定步骤、没有强制输出、没有 "done" 状态。agent 被要求做一个好奇的、可视化的、扎根代码的思考伙伴。

## 和所有其他 workflow 的根本区别

| | explore | propose / apply / archive / … |
|---|---|---|
| 本质 | stance（姿态） | workflow（流程） |
| 步骤 | 无固定步骤 | 有编号 steps |
| 输出 | 无强制输出 | 有明确 output 格式 |
| 结束条件 | 自然收束或用户离开 | apply gate / tasks done / change archived |
| 可以读代码 | 是 | 视阶段而定 |
| 可以写代码 | **否** | apply 可以 |

explore 的模板里没有 "Step 1/2/3"，只有 "What You Might Do" 和 "The Stance"。

## CLI 命令调用

template 要求的前置检查（v2.4.2 起固化为 **Store selection** 与 **Project check** 两段，放在 IMPORTANT 块之后）：

```bash
openspec store list --json   # 用户点名 store 或工作发生在 store 里时：找 id，之后每条读写 specs/changes 的命令都带 --store <id>
openspec list --json         # Project check：验根。root 是对象→继续；root 为 null 或 JSON 错误带 recovery 字段→读 references/project-recovery.md，处理完再跑别的
```

**`openspec list --json` 同时是 change 清点那一步的命令**——发现相关 active change 时它还会：

```bash
openspec status --change "<name>" --json
```

`status` 不是强制的——explore 不强求有 change 上下文。

OpenSpec Awareness 段里还有 spec 侧和 capture 侧的命令：

| 用途 | 命令 | 何时 |
|---|---|---|
| 清点 capability | `openspec list --specs`（可带 `--json`） | 判断讨论是否触及既有 capability；`list` 本身不显示 specs |
| 两步读 spec | 先 `openspec show "<spec-id>" --type spec --json --no-scenarios` 看概要，做覆盖决策前再 `openspec show "<spec-id>" --type spec` 读含 scenarios 全文 | 涉及某既有能力时 |
| 项目上下文 | 读 `<root.path>/openspec/config.yaml`（或 `config.yml`）的 `context` 与 `rules`；**这是约束，不得抄进对话或产出的 artifact** | 需要遵守项目约定或写对应 artifact 时 |
| 落地捕获 | 读 `references/create-change.md` 并照做（内部：`openspec instructions create --json` → `openspec new change "<name>"`，失败即停 → 按 `resolvedOutputPath` 写工件并套用 instructions 的 context/rules → `openspec status --change "<name>" --json`） | 用户确认或主动要求捕获成 change 时（v2.4.2 起 skill 版正文不再内联这些步骤；仍绝不在 explore 中实施业务代码） |

## 时序图

```mermaid
sequenceDiagram
    actor User as 用户
    participant MD as Agent（MD 层）
    participant TS as CLI（TS 层）
    participant FS as 文件系统

    User->>MD: 意图/想法/问题<br/>（可以是模糊的）
    MD->>MD: 读 explore template<br/>理解 stance 和 guardrails

    rect rgb(240, 248, 255)
        Note over MD,TS: OpenSpec Awareness（可选）
        MD->>TS: openspec list --json
        TS-->>MD: active changes（或空）
        opt 有相关 change
            MD->>TS: openspec status --change X --json
            TS-->>MD: artifactPaths, actionContext
            MD->>FS: 读已有 artifacts
        end
    end

    rect rgb(255, 250, 240)
        Note over MD,FS: 探索（无固定顺序）
        MD->>FS: 读代码、搜架构、看测试
        MD->>MD: 画 ASCII 图、建对比表
        MD-->>User: 提问、挑战假设、展示发现
        User-->>MD: 回应、选择方向
        MD->>MD: 继续探索或收束
    end

    alt 自然收束
        MD-->>User: "Would you like me to capture this as a change?"
    else 继续探索
        MD-->>User: 继续对话，无需 formalize
    end
```

## 入口场景：示例对话已删（v2.4.2）

旧版模板硬编码了四种入口的示例对话（`## Handling Different Entry Points`，共约 90 行）。**v2.4.2（`328b4e8` #2454）整段删除**：这些“怎么应对模糊想法 / 具体问题 / 实施卡住 / 方案比较”的示范对白属于被裁掉的“怎么思考”类内容。四种入口依然存在，但处理方式交回给 The Stance 与 Planning a Change 的原则条款（好奇不预设、一次一个聚焦问题、有据推荐）——模板不再手把手示范。

> **v1.8.0 / v2.3.0（历史口径）**：旧版要求捕捉成**新 change** 时先调 `openspec instructions create --json`（v2.3.0 Create lifecycle 检查点），再 `openspec new change "<name>"` scaffold（保住 `.openspec.yaml` metadata），随后按 `status`/`instructions` 建 artifact。v2.4.2 起 skill 版把这套步骤移入 `references/create-change.md`，语义不变。详见 `../internal-spec-driven/01-explore-探索模式.md` 第五节。

## 捕获去哪：skill 版删表，command 版保留（v2.4.2 分叉）

**skill 版（`openspec-explore`，v2.4.2 起）**：内置“捕获到哪里”表（New requirement → `specs/<capability-path>/spec.md`、Design decision → `design.md`…）不再内联在正文。取而代之的两条路：

- **无 change 时**：提议“够扎实了，要不要开 change？”；用户确认或主动要求 → 读 `references/create-change.md` 照做
- **已有 change 时**：从 `status --change --json` 的 `artifactPaths` 里选**适合这条洞察的工件**捕获每一个决定；**绝不创建 schema 未定义的工件**。默认 schema 下 spec 落在 `specs/<capability-path>/spec.md`；自定义 schema 按 `artifactPaths` 与 `resolvedOutputPath` 写，不假定 specs 一定在 `specs/`。保留既有 capability 的完整路径（如 `identity/user-auth`），新 capability 沿项目既有组织方式

“捕获表是默认 schema 的产物”（#2086）这一限定随表一起从 skill 版消失，其语义由“绝不创建 schema 未定义的工件”一句继承。

**command 版（`OPSX: Explore`，experimental）**：旧捕获表与示例 offer（"That's a design decision. Capture it in design.md?"）仍保留（explore.ts L364–L372），该模板未被本轮瘦身覆盖，仍属 1.x 遗留命令层。

工作流结束时的措辞规则不变：`"Updated design.md with these decisions"` → `"Updated the design with these decisions"`——同一句子里不假设文件名。

创建 change 的 Create lifecycle 语义（`CAPTURE_SCOPE`，两版共用）：用户点名捕获=确认创建与所点名的 artifacts；接受提议=只确认提议范围内的事；创建确认后按配置的 Create actions 走——`auto` 类直接执行不再问，`suggest` 类要先问；actions 之外只写已确认的 change 工件，扩大捕获范围前先问。

## Guardrails

**v2.4.2 起 skill 版的独立 Guardrails 段从 9 条缩到 1 条**：

| Guardrail | 类型 |
|---|---|
| **Don't manually scaffold changes** — 绝不手建 `openspec/changes/<name>/`，一律走 `openspec new change "<name>"`（必要时 `--store <id>`），好让 `.openspec.yaml` 这类必需元数据先于工件落盘 | 硬约束 |

其余 8 条的去向：

| 原 Guardrail | v2.4.2 后去向 |
|---|---|
| Don't implement（含禁改 schemas/templates/`openspec/config.yaml`） | IMPORTANT 边界块开头两句（含 lifecycle action 途径），要求实现时转“捕获为 change” |
| Don't fake understanding / Don't rush / Don't force structure | 删除——“怎么思考”类散文整体裁掉，姿态交由 The Stance 三条概括 |
| Don't auto-capture（写入前命名 + 直接问 + 单独消息等确认） | IMPORTANT 块保留同语义：回答设计/澄清问题、接受推荐都不等于写入授权；写前说清要建/改什么，单独问 yes/no 并等答案；点名捕获=确认创建 |
| Do visualize（纯 ASCII） | The Stance 第三条 "Visual"，ASCII-only 规则原文保留 |
| Do explore the codebase / Do question assumptions | 删除（姿态由 “Curious, not prescriptive”“扎根代码”覆盖） |

新增的边界细则（`CAPTURE_SCOPE`）：创建确认后按配置的 Create actions 走——`auto` 直接执行、`suggest` 先问；actions 之外只写已确认的工件。

## 历史行为演进

| 变更 | 版本 | 说明 |
|---|---|---|
| 聚焦式 discovery 问题 | v1.12.0 | 问依赖感知的问题、推荐默认值，先查仓库再问用户已有的事实 |
| spec inventory + 两步读取 | v1.13.0 | 显式列出 spec inventory（`openspec list --specs` + `show --no-scenarios` → 全文读取），不再把 in-flight changes 当 specs 读 |
| 不再声称「绝不写文件」 | v1.13.0 | `b9281652` 修正了 explore 指令中过度承诺的措辞 |
| capture 即确认 | v1.13.1 | 用户主动明确要求捕获为新 change 即视为该次写入的确认；其余写操作仍需命名 + 直接问 + 单独等确认 |
| 自然语言交接（移除命令绑定） | v2.0.0 | 所有交接常量（旧 L33-50）改为工作流无关的自然语言表述（如 `offer to capture the discussion as a change`），不再引用已移除的 `/opsx:*` 斜杠命令 |
| **瘦身 + references 化** | **v2.4.2** | `328b4e8` #2454：`SKILL.md` 3,323→1,002 词（另 437 词入 references），模板 **608→416 行**（`+60/−252`，净减 192 行）；删示例对话与 8/9 条 guardrails；创建 change / 项目恢复移入 `references/create-change.md`、`references/project-recovery.md`；Store selection 与 Project check 固化为正文两段；skill 版删捕获表（command 版保留），上游要求升级后 `openspec update` 刷新已装技能 |
| **护栏回补** | **v2.5.0** | `cbd4eddf` #2478：`new change` 失败即停；不假定自定义 schema 把 specs 放在 `specs/`；写规划文件时套用 `instructions` 的 context/rules（含 preset）。当前 `SKILL.md` 1,029 词，`explore.ts` 418 行，`metadata.references`=`4855701395ca` |

## 和 FAQ 的衔接

FAQ `03_explore-to-propose-change/` 是从 "Explore 怎么判断是否 propose" 的角度分析的。本文件是从 "template 源码给了 agent 什么指令" 的角度分析的。两者互补——FAQ 讲的是 agent 实际会做什么工程判断，本文件讲的是 template 为这些判断提供了什么框架。

## 源码锚点

| 内容 | 行号范围（`explore.ts`，**当前共 418 行**） |
|---|---|
| 交接文案常量 | L35-L47 |
| `EXPLORE_BOUNDARIES`（IMPORTANT 边界块）/ `CAPTURE_SCOPE`（Create action 规则） | L49-L53 |
| references 正文常量：`EXPLORE_CREATE_CHANGE` / `EXPLORE_PROJECT_RECOVERY` | L55-L67 / L73-L84 |
| `EXPLORE_STORE_SELECTION` / `EXPLORE_PROJECT_CHECK` 导出常量 | L69 / L71 |
| SkillTemplate 定义 | L86-L198（instructions L90，Store selection L94，The Stance L100，Planning a Change L108，Awareness L123，Ending Discovery L171，Guardrails L187，references 挂载 L190-L193） |
| CommandTemplate 定义（`OPSX: Explore`） | L200-L418 |
| `STORE_SELECTION_GUIDANCE` + `PROJECT_ROOT_GUARD` 注入（command 版） | L212, L214（skill 版用自有的 `EXPLORE_*` 常量，L94/L96） |
| 纯 ASCII 画图规范 | skill 版 L104；command 版 L280 |
| `## OpenSpec Awareness` 段 | skill L123-L169；command L290 起 |
| capture 走 references（skill 版） | L150 |
| capture 步骤 1-4（command 版） | L335 起 |
| 捕获表（**仅 command 版保留**） | L364-L372 |
| 四个 entry point 示例 | **已删**（v2.4.2 `328b4e8`） |
| `## Ending Discovery` 段 | skill L171-L185；command L393-L403 |
| `## Guardrails` 段 | skill L187；command L406 起 |

- **瘦身 + references 化（v2.4.2，`328b4e8` #2454）**：608→416 行（`+60/−252`，净减 192 行）；示例对话与 8/9 条 guardrails 删除；创建 change / 项目恢复移入两个新 reference；Store selection / Project check 固化为正文两段；skill 版捕获表删除，仅 command 版保留。
- **护栏回补（v2.5.0，`cbd4eddf` #2478）**：416→418 行；`new change` 失败即停；不假定 specs 路径；写规划文件时套用 instructions 的 context/rules。
- **捕获表限定默认 schema（v1.14.2，`9cb5ba8c` #2086，历史口径）**：原适用于两版共有的捕获表；v2.4.2 后 skill 版已无表，该语义由“绝不创建 schema 未定义的工件”继承；command 版的表仍受此限定。
- **输出路径先定后写（v1.14.3，`276d0150` #2104）**：capture 与 propose/ff/continue 同口径——先定并校验 `changeRoot` 内的具体路径，再创建；现仍适用于两版。
