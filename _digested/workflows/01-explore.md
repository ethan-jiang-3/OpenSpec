# Workflow · explore

## 源文件

`src/core/templates/workflows/explore.ts` → `getExploreSkillTemplate()` + `getOpsxExploreCommandTemplate()`

> **调用方式**：技能 `openspec-explore` [想法|change名|空]——Claude Code 等工具里 `/openspec-explore` [想法|change名|空]，Codex 用 `$openspec-explore` [想法|change名|空]。1.x 写作 `/opsx:explore`；v2.0.0 起命令文件已移除，`/opsx:` 只用于历史解释。
> **agent 看到的名字**：`openspec-explore`（skill）/ `OPSX: Explore`（command）
> **独立 CLI 命令**：无——explore 没有对应的 `openspec explore` CLI 命令，它是纯 agent 模板。
> **profile**：core（大多数用户默认可见）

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

template 要求 agent 启动时跑一次：

```bash
openspec list --json
```

**这只是 change 清点那一步的命令**——不是 explore 全程只用这一个。发现相关 active change 时它还会：

```bash
openspec status --change "<name>" --json
```

`status` 不是强制的——explore 不强求有 change 上下文。

OpenSpec Awareness 段里还有 spec 侧和 capture 侧的命令：

| 用途 | 命令 | 何时 |
|---|---|---|
| 清点 capability | `openspec list --specs`（可带 `--json`） | 判断讨论是否触及既有 capability |
| 两步读 spec | 先 `openspec show "<spec-id>" --type spec --json --no-scenarios` 看概要，做覆盖决策前再 `openspec show "<spec-id>" --type spec` 读含 scenarios 全文 | 涉及某既有能力时 |
| 项目上下文 | 读 `<root.path>/openspec/config.yaml`（或 `config.yml`）的 `context` 与 `rules` | 需要遵守项目约定或写对应 artifact 时 |
| 落地捕获 | `openspec instructions create --json` → `openspec new change "<name>"` → `openspec status --change "<name>" --json` → `openspec instructions <artifact-id> --change "<name>" --json` | 用户确认或主动要求捕获成 change 时（v2.3.0 起含 Create lifecycle 检查点，但绝不在 explore 中实施业务代码） |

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

## 四个 entry point 场景

template 里硬编码了四种典型入口的示例对话（`## Handling Different Entry Points`，`explore.ts` L228/L251/L282/L299）。**没有"空输入"这一种**——直接进入 explore mode 而不给具体入口时，template 不做特殊处理，走自由对话：

| 入口 | 用户说什么 | agent 怎么回应 |
|---|---|---|
| 模糊想法 | "I'm thinking about adding real-time collaboration" | 画 spectrum 图，帮用户定位 |
| 具体问题 | "The auth system is a mess" | 读代码 → 画架构图 → 找痛点 |
| 实施卡住 | "/openspec-explore add-auth-system" | 读 artifacts → 追踪复杂度 → 建议方向 |
| 方案比较 | "Should we use Postgres or SQLite?" | 追问上下文 → 建对比表 → 给推荐 |

> **v1.8.0 / v2.3.0**：捕捉成**新 change** 时先调 `openspec instructions create --json`（v2.3.0 Create lifecycle 检查点，且明确禁止在 explore 中实施业务代码），再 `openspec new change "<name>"` scaffold（保住 `.openspec.yaml` metadata），随后按 `status`/`instructions` 建 artifact；capture 后不需用户再跑额外命令。详见 `../internal-spec-driven/01-explore-探索模式.md` 第五节。

## 捕获表是默认 schema 的

explore 的内置「捕获到哪里」表（New requirement → `specs/<capability-path>/spec.md`、Design decision → `design.md`、New work → `tasks.md`……）与示例 offer（"That's a design decision. Capture it in design.md?"）都是**默认 spec-driven schema** 的产物。换用自定义 schema 时，表里那些文件可能根本不存在（#2086）。

模板现在的规定是：

| 情形 | 行为 |
|---|---|
| 默认 schema | 按表与示例 offer 直接用 |
| 其他 schema | 从 `artifactPaths` 里选**该 schema 定义了**、且适合这条洞察的工件，并在 offer 里点名它 |
| 兜底 | 绝不创建 schema 未定义的文件（例如没有 `design` 工件时，不去建 `design.md`） |

工作流结束时的示例措辞也一并改掉：`"Updated design.md with these decisions"` → `"Updated the design with these decisions"`——同一个句子里不再假设文件名。

## Guardrails

template 里写了 9 条 guardrail：

| Guardrail | 类型 |
|---|---|
| **Don't implement** — 绝不写业务代码或实现功能；**创建或编辑工作流配置（schemas、templates、`openspec/config.yaml`）同样属于改动而非思考，一律禁止** | 硬约束 |
| **Don't fake understanding** — 不清楚就深挖 | 软约束 |
| **Don't rush** — 探索是思考时间，不是任务时间 | 姿态 |
| **Don't force structure** — 让模式自然浮现 | 姿态 |
| **Don't auto-capture** — 提议保存洞察，但不替用户决定。只读工具和命令不需要确认；在第一次写操作之前（含 agent 主动提议时的 `openspec new change`），命名拟创建/编辑的 artifacts 或文件，ask a direct yes/no question，在单独的 user message 中等待确认。回答设计/澄清问题不是写入授权。 | 硬约束 |
| **Don't manually scaffold changes** — 绝不手建 `openspec/changes/<name>/`，一律走 `openspec new change "<name>"`（必要时 `--store <id>`），好让 `.openspec.yaml` 这类必需元数据先于工件落盘 | 硬约束 |
| **Do visualize** — 好图胜过千言（且仅用纯 ASCII 字符画图，防止跨终端宽度漂移） | 鼓励 |
| **Do explore the codebase** — 扎根现实 | 鼓励 |
| **Do question assumptions** — 包括用户的和你自己的 | 鼓励 |

## 历史行为演进

| 变更 | 版本 | 说明 |
|---|---|---|
| 聚焦式 discovery 问题 | v1.12.0 | 问依赖感知的问题、推荐默认值，先查仓库再问用户已有的事实 |
| spec inventory + 两步读取 | v1.13.0 | 显式列出 spec inventory（`openspec list --specs` + `show --no-scenarios` → 全文读取），不再把 in-flight changes 当 specs 读 |
| 不再声称「绝不写文件」 | v1.13.0 | `b9281652` 修正了 explore 指令中过度承诺的措辞 |
| capture 即确认 | v1.13.1 | 用户主动明确要求捕获为新 change 即视为该次写入的确认；其余写操作仍需命名 + 直接问 + 单独等确认 |
| 自然语言交接（移除命令绑定） | v2.0.0 | 所有交接常量（`explore.ts:33-50`）改为工作流无关的自然语言表述（如 `offer to capture the discussion as a change`），不再引用已移除的 `/opsx:*` 斜杠命令 |

## 和 FAQ 的衔接

FAQ `03_explore-to-propose-change/` 是从 "Explore 怎么判断是否 propose" 的角度分析的。本文件是从 "template 源码给了 agent 什么指令" 的角度分析的。两者互补——FAQ 讲的是 agent 实际会做什么工程判断，本文件讲的是 template 为这些判断提供了什么框架。

## 源码锚点

| 内容 | 行号范围（`explore.ts`，共 587 行） |
|---|---|
| 交接文案常量 | L33-L50 |
| SkillTemplate 定义 | L51-L374 |
| CommandTemplate 定义 | L376-L587 |
| `STORE_SELECTION_GUIDANCE` + `PROJECT_ROOT_GUARD` 注入 | L61-L63, L388-L390 |
| 纯 ASCII 画图规范 | L122-L123, L456-L457 |
| `## OpenSpec Awareness` 段 | L132-L212 / L466-L548 |
| capture 的输出路径选择（步骤 3） | skill 版 L173；command 版 L509 |
| 捕获表 + 默认 schema 限定（#2086） | 限定句 L195 / L531；表 L197-L205 / L533-L541 |
| 四个 entry point 示例 | L228, L251, L282, L299 |
| `## Ending Discovery` 段 | L330-L355 / L562-L571 |
| `## Guardrails` 段 | L359-L369 / L575-L585 |

- **捕获表限定默认 schema（v1.14.2，`9cb5ba8c` #2086）**：捕获表与示例 offer 标注为默认 spec-driven schema；换 schema 时按 `artifactPaths` 选该 schema 定义的工件并点名，绝不创建 schema 未定义的文件。
- **输出路径先定后写（v1.14.3，`276d0150` #2104）**：capture 步骤 3 与 propose/ff/continue 同口径——先定并校验 `changeRoot` 内的具体路径，再创建。
