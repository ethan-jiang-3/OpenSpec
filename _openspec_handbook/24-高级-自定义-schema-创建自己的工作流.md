# 24 · 高级：自定义 Schema——创建自己的工作流

> **`config.yaml` 在已有骨架上加提示与挂钩子，自定义 schema 换掉骨架本身；只有在 artifact 种类、DAG 依赖、template 或 apply gate 确实需要改变时，才升级自定义 schema。** 本篇默认你已理解架构边界（[21](21-高级-架构边界与约束归位.md)）、`config.yaml`（[22](22-高级-config-yaml-怎么写到真正好用.md)）与工作流钩子（[23](23-高级-工作流钩子与扩展注入.md)）。

## 这一篇解决什么问题

写完 `config.yaml` 之后，你迟早会遇到一个时刻：**config 的 rules 不够用了**。

先分清三种"不够"：Apply/Archive 只是需要短稳定项目步骤时，用 `operations.apply/archive.guidance`；需要在 create/apply/archive 前后挂载额外审查或检查步骤时，用 `lifecycle:`（`config.yaml`），都不必 fork schema；只有想改变 artifact、依赖、template 或 apply gate/结构时，才需要自定义 schema。

不是规则写得不够好——而是你想改的东西 config 根本管不到。你想让 proposal 问不同的问题、想让 specs 换一种格式、想让 tasks 少一个阶段、甚至想把整个 artifact 流程换成你自己的。这些 `config.yaml` 做不到。这时候才需要 **自定义 schema**。

## 一句话钉死：config 改什么，schema 改什么

| `config.yaml` 能做的 | 只有 schema 能做的 |
|---|---|
| 加 `context`（项目背景、约束） | 增加/删除/重命名 artifact |
| 加 `rules`（artifact 内容规范、禁止项） | 改变 artifact 的生成指令（`instruction`） |
| 加 `operations.apply/archive.guidance` | 换掉 artifact 的输出模板（`template`） |
| 加 `lifecycle:`（在 create/apply/archive 前后及 `custom.*` 钩子挂载 `suggest`/`auto` 动作） | 重画 artifact 之间的依赖关系（DAG）与并发解锁顺序 |
| 指定项目默认用哪个 `schema` | 定义 `apply` 阶段的入口条件（`requires`）、追踪文件（`tracks`）与执行指令 |

**一句话**：`config.yaml` 是在已有骨架上加提示和挂钩子，schema 是换骨架本身。

### 不要因为"项目很复杂 / 想加检查点"就立刻 fork schema

项目是传统 Web 服务、MD/Agent 控制流程，还是程序/Graph 控制流程，会影响你在 `context` 里写哪些稳定 authority owner、在 design/specs 中记录哪些证据；**它本身不是**新建 schema 的理由。先按实际需求归位：

| 你真正想要的能力 | 先用什么 | 何时才需要 schema |
|---|---|---|
| Apply / Archive 总要收到一条短稳定项目步骤 | `operations.apply/archive.guidance` | 这条步骤必须变成新的 gate、节点或输出结构时 |
| 在 create / apply / archive 前后插入额外审查、安全检查、发布前核对 | `openspec/config.yaml` 的 **`lifecycle:`**（内置 6 个 `change.{create,apply,archive}.{before,completed}` hook） | 审查产物必须作为独立 artifact 落盘并参与 DAG 阻塞时 |
| proposal/specs/design/tasks 的写作要求不同 | `rules.<artifact-id>` 或 template 小改 | 需要新增、删除或重排 artifact 依赖时 |
| 一次 change 的分类、owner、policy、证据 | proposal 的 Context Card，再由 specs/design/tasks 具体化 | 分类必须有独立状态/审查、且现有 proposal 无法承担时 |
| 运行时不变量、权限、注册表、验证结果必须成立 | checker / test / CI / runtime contract | schema 不能替代确定性 owner |

**`lifecycle:` 与自定义 schema 可以双向配合**：如果只是想在建 change、实施或归档前后多跑一道人工/agent 审查，直接写 `lifecycle:` 就能避免 fork schema（详见 [23 · 工作流钩子与扩展注入](23-高级-工作流钩子与扩展注入.md)）；反过来，当你真的写了自定义 schema 或外部编排器，也可以定义并按需查询 **`custom.<kebab>(.<kebab>)*`** 钩子（例如在 schema `instruction` 里指引 agent 执行 `openspec lifecycle actions --at custom.security.review --json`），把"工作流骨架（schema）"和"项目级挂载动作（lifecycle）"彻底解耦。

默认 `spec-driven` 已有 proposal → specs/design → tasks 的交接链；只有工作流真正缺少 artifact、依赖、Apply gate 或输出契约时，才升级为自定义 schema。不要在 config 中发明 `operations.explore`、`stage_context` 等字段来假装已有新阶段。

## 核心思维：四级递进，从"勉强用"到"自己造"

不需要一上来就自己写 schema。大多数人停在第一级就够了。关键是知道**什么时候该升级**，以及部署后 CLI 如何按三层优先级解析你命名的 schema：

![自定义 Schema 四级递进与三层解析优先级](figures/24-schema-escalation-and-resolution.svg)

### Level 1：不改 schema，只写 config rules

**什么时候够**：你用 `spec-driven`，proposal → specs → design → tasks 这四个阶段能覆盖你的流程，只是需要 agent 在写这些 artifact 时遵守一些领域约束。

**怎么做**：在 `config.yaml` 里加 `rules`。

```yaml
# openspec/config.yaml
schema: spec-driven

rules:
  proposal:
    - 每个 proposal 必须在 Impact 段标明影响的前端/后端/数据库
  design:
    - 涉及 API 变更时必须有 OpenAPI schema diff
    - 数据库迁移必须有回滚方案
```

**这一级的边界**：你改不了 proposal 问什么问题、specs 用什么格式、design 分哪些段。这些由 schema 的 `template` 和 `instruction` 决定。

### Level 2：fork schema，改 instruction 和 template

**什么时候需要**：artifact 名字和流程（proposal → specs → design → tasks）是对的，但内容不对。

举个例子——你在开发 AI Agent。`spec-driven` 勉强能用：proposal 写 Why/What Changes，specs 写 delta ops，design 写技术方案，tasks 拆任务。但写到 design 的时候就很别扭——你要定义的不是"用 React 还是 Vue""数据库怎么分库分表"，而是：Skill 怎么触发、Slash Command 参数怎么设计、Tool 输入输出 schema 长什么样、Evals 怎么测 agent 行为。**流程一样，填空的内容完全不同。**

再比如你在做硬件固件开发——design 里写的是中断向量表、寄存器映射、功耗预算，不是软件架构图。但 proposal → specs → design → tasks 的框架不变。

**怎么做**：fork `spec-driven`，只换 `instruction` 和 `template`，不改 artifact 名和 DAG。

```bash
openspec schema fork spec-driven my-domain
# 然后编辑 openspec/schemas/my-domain/schema.yaml
# 改 design 和 tasks 的 instruction——换成你这个领域真正需要的内容
# 改 design.md 和 tasks.md 的 template——换成你这个领域的章节结构
```

proposal 和 specs 通常不用大动——"为什么要做"和"spec 化要交付什么"在大多数领域是相通的。动的就是 design（"怎么设计"）和 tasks（"怎么拆任务"）——因为不同领域的"设计"和"执行"确实不一样。

**关键原则**：artifact 名不变，用户心智模型不变。不管写的是代码、agent、固件还是别的什么，proposal/specs/design/tasks 这四个动词用户已经会了。不要为了"领域感"发明新名字。

**fork 会冻结 instruction。** `openspec schema fork spec-driven ...` 复制的是当时版本；以后升级 CLI 不会把上游 instruction 自动灌进你的 fork。升级后，逐项对照内置 tasks instruction，至少保留：

```yaml
instruction: |
  - Each task MUST state how to verify completion (a test, command,
    observable behavior, or delivered artifact). Put the verification in
    that task's checkbox description. Use a separate verification task only
    when it checks broader integration or system behavior that spans
    multiple implementation tasks.
```

（checkbox 计数语义：方括号内只有 `x`/`X`（含 `- [ x]` 这类带空格）算完成，`- [~]`/`- [-]`/空 `- []` 算未完成；无 checkbox 的行不追踪。）

如果 fork 仍生成 `- [ ] Implement X` 这类无 verification 的 task，它不会因为 `schema validate` 通过就自动变好；该命令校验 schema 结构，不审查每条任务是否具体可验证。

### Level 3：fork schema，增删改 artifact

**什么时候需要**：4 个 artifact 大方向对，但多了或者少了。

举个例子——你在做需求工程。你的交付物不是代码，是一份跟利益相关者反复沟通、不断打磨出来的 PRD。`spec-driven` 勉强能用，但 design 对你没意义——你不需要"实现方案"，那是后面开发团队的事。反过来，proposal 你需要的比 `spec-driven` 重得多——不只是 Why/What Changes，还要包含利益相关者分析、用户画像、原始用户故事、问答审计追踪。**4 个 artifact 里 design 是多余的，而 proposal 本身又太单薄。**

再比如你做的是一个轻量迭代流程——你觉得 proposal + specs 拆成两个 artifact 太啰嗦，一个"需求概要"就够了。那就合并。

**怎么做**：fork 一个接近的 schema，删掉不需要的 artifact、加厚需要的那几个、调整依赖关系。结果可能是 3 个 artifact，也可能是 5 个——取决于你的流程。

```text
# 需求工程的例子——去掉 design，加厚 proposal
proposal → specs → tasks → apply
```

artifact 名一个没改——用户看到 proposal/specs/tasks 就知道怎么走。只是 proposal 变重了（合并了传统 RE 的发现+获取阶段），design 没了（不需要）。

**什么时候加 artifact**：如果你的流程需要 `spec-driven` 没有的阶段，比如在 proposal 和 specs 之间加一个"用户访谈记录"，或者在 tasks 后面加一个"上线检查清单"。加 artifact 的关键规则：

- `id` 必须唯一
- `requires` 必须引用已有的 artifact id（不能引自己，不能成环）
- `template` 必须对应 `templates/` 下一个真实文件
- `generates` 定义输出文件名

### Level 4：从头定义自己的 DAG

**什么时候需要**：你的工作流和 `spec-driven` 的 proposal → specs → design → tasks 完全没有对应关系。artifact 种类、名字、依赖关系全部不同。

举个例子——你在协作生产一篇深度文章或文案。你的流程是：定选题和受众 → 列大纲和核心论点 → 搜集素材和事实核查 → 写初稿 → 编辑审校 → 打磨发布。这个流程跟 proposal → specs → design → tasks 完全没有对应关系——没有 "spec"，没有"实现方案"，有的是"大纲""素材""初稿""审校""发布"这些完全不同的阶段。

再比如你在做一个需要多方反复审批的合规流程——你的 artifact 可能是"申请→初审→补充材料→复审→批准"，每个阶段有不同的人参与、不同的 checklist。这和代码开发八竿子打不着。

**怎么做**：用 `openspec schema init` 起手架，或者直接手写 `schema.yaml` + `templates/`。从头定义你的 artifact 名、依赖关系、apply gate。

**这一级的代价**：用户需要学一套新的 artifact 名和流程。不要轻易走到这一级——先确认 Level 2 或 Level 3 真的不够。很多时候你觉得"完全不一样"，细看发现只是 design 的内容不对（Level 2）或者多了/少了一个 artifact（Level 3），框架本身没变。

不管走到哪一级，接下来都是同一件事：创建 schema 文件、写 template、部署、验证。下面讲怎么做。

## 实战：三种创建方式

| 方式 | 命令 | 什么时候用 |
|---|---|---|
| **fork** | `openspec schema fork <source> <name>` | 基于已有 schema 改——**推荐** |
| **init** | `openspec schema init <name>` | 从零起手架 |
| **手写** | 直接创建目录和文件 | 完全掌控，但容易写错 |

### Fork（推荐）

```bash
# 基于 spec-driven 创建一个新的
openspec schema fork spec-driven my-custom

# 生成 openspec/schemas/my-custom/
#   schema.yaml     ← 改这里
#   templates/
#     proposal.md   ← 和这里
#     spec.md
#     design.md
#     tasks.md
```

fork 之后再改 `instruction` 和 `template`——artifact 名和 DAG 默认和源 schema 一样，想改 DAG 也在这个基础上改。fork **保留源 YAML 的注释、block-scalar 风格和 key 顺序**（原地改名，不经过重新序列化），所以 fork 出来的 `schema.yaml` 外观与原文件保持一致。

### Init（从零起手架）

```bash
openspec schema init my-workflow                          # 交互模式：从 4 个内置预设勾选
openspec schema init my-workflow --artifacts proposal,tasks --no-interactive
```

`openspec schema init` 的真实默认行为需要看清（别误以为它会生成一个单文件空壳）：

- **交互模式（TTY）**：让你从 4 个内置预设（`proposal`、`specs`、`design`、`tasks`）里勾选组合，并生成对应的 `schema.yaml` 与 `templates/`。
- **非交互模式且未传 `--artifacts`**：默认生成**全部 4 个预设**——线性依赖链 `proposal → specs → design → tasks`，附带 `templates/proposal.md`、`templates/specs/spec.md`、`templates/design.md`、`templates/tasks.md`，以及 `apply: { requires: ['tasks'], tracks: 'tasks.md' }`。
- **`--artifacts` 参数只接受这 4 个预设名**（`proposal,specs,design,tasks` 的子集）。如果你想要自定义的 artifact ID（例如 `direction`、`brief`、`outline`），需要在这套脚手架生成后手动编辑 `schema.yaml` 与 `templates/`，或者直接手写目录。

`--default` 的写入语义：`openspec schema init <name> --default` 会把项目 `config.yaml` 的 `schema` 键设为新 schema 名（并清理无效的 `defaultSchema` 键）；写入前校验 YAML 与可写性，schema 目录与 config 任一步失败都会回滚。

### 手写

直接创建目录结构：

```text
openspec/schemas/<name>/
  schema.yaml
  templates/
    xxx.md
    yyy.md
```

验证：`openspec schema validate <name> --verbose`

## `schema.yaml` 解剖

拿一个简化的工作流（去掉 design 的 3-artifact schema）来看结构。你的 schema 可能是 4 个 artifact、5 个、7 个——但骨架一样。

```yaml
name: my-workflow               # schema 名（用 --schema 时指定）
version: 1
description: 一句话说清楚这个工作流干什么

artifacts:                      # artifact 列表——定义 DAG
  - id: proposal                # 唯一 ID
    generates: proposal.md      # 输出文件名，支持 glob（如 specs/**/*.md；也认 brace expansion，如 reports/{a,b}.md）
    description: 这个 artifact 产出什么
    template: proposal.md       # 对应 templates/ 下的模板文件
    instruction: |              # agent 生成此 artifact 时的提示词
      在这里写你希望 agent 怎么生成 proposal.md。
      章节结构、关键原则、行为准则——都写在这里。
    requires: []                # 依赖——为空表示无依赖，是 DAG 起点

  - id: specs
    generates: "specs/**/*.md"
    description: 定义本次变更需要交付的行为或需求契约
    template: spec.md
    instruction: |
      在这里写你希望 agent 怎么生成 spec 文档。
      每个领域不一样——代码 spec 写 delta ops，PRD 写功能需求，文章大纲写章节流。
    requires:
      - proposal                # specs 依赖 proposal 先完成

  - id: tasks
    generates: tasks.md
    description: 可逐项勾选并带完成验证条件的实施任务清单
    template: tasks.md
    instruction: |
      在这里写你希望 agent 怎么生成任务清单。
      用 `- [ ]` checkbox 格式——apply 阶段靠这个追踪进度。
    requires:
      - proposal
      - specs                   # 多个依赖——都就绪后 tasks 才解锁

apply:                          # apply 阶段配置
  requires:                     # 至少一个 artifact 就绪才能 apply
    - specs
    - tasks
  tracks: tasks.md              # 进度追踪文件（强烈推荐 tasks.md）
  instruction: |                # apply 阶段的 agent 提示词
    写清楚执行循环和 done 标准。简短——别把方法论教科书塞进来。
```

### 每个字段的约束

| 字段 | 类型 | 必填 | 约束 |
|---|---|---|---|
| `name` | string | 是 | 唯一，用 `--schema` 时指定 |
| `version` | integer | 是 | 正整数 |
| `description` | string | 否 | 对整个工作流 schema 的一句话说明，`openspec schemas` 列表会展示 |
| `artifacts` | Artifact[] | 是 | 至少 1 个、**最多 1000 个** artifact（防止环检测 DFS 超出调用栈）。**列表声明顺序有语义**：当多个 artifact 同时被解锁为 `ready`（如 `specs` 与 `design` 并行就绪）时，排在 `artifacts:` 前面的会优先出现在 `nextSteps` 等引导中 |
| `artifacts[].id` | string | 是 | 唯一，DAG 节点标识 |
| `artifacts[].description` | string | 是 | 对该 artifact 的一句话说明（区别于顶层可选的 `description`，此处每个条目必填） |
| `artifacts[].generates` | string | 是 | 相对输出路径，支持 glob（如 `specs/**/*.md`），也认 brace expansion/extglob；路径限制在 change 目录内。**有预算**：brace/括号嵌套 ≤16 层、展开 ≤1024 个模式，超限在任何匹配发生前直接报错并点名上限 |
| `artifacts[].template` | string | 是 | 必须对应 `templates/` 下的真实相对路径文件 |
| `artifacts[].instruction` | string | 否 | agent 生成此 artifact 时的完整提示 |
| `artifacts[].requires` | string[] | 否 | 依赖的 artifact id 列表，空 = DAG 起点 |
| `apply.requires` | string[] | 是 | 若声明 `apply` 段则必填，至少包含一个本 schema 已声明的 artifact id |
| `apply.tracks` | string/null | 否 | 进度追踪文件，**强烈推荐 `tasks.md`**（若不与某个 `artifacts[].generates` 字面量相等，`schema validate` 会发 warning） |
| `apply.instruction` | string | 否 | apply 阶段的 agent 提示 |

## 部署与验证

### 装在哪里（三层 Schema 解析顺序）

按名字查找 schema 时，CLI 严格按以下**三层顺序**由近及远覆盖（可用 `openspec schema which <name>` 查看当前命中的具体路径与覆盖关系）：

| 优先级 | 来源（`source`） | 目录位置 | 可见范围与用途 |
|---|---|---|---|
| 1（最高） | `project` | `<projectRoot>/openspec/schemas/<name>/` | 当前项目——**推荐**，随 Git 提交、全员一致 |
| 2 | `user` | `$XDG_DATA_HOME/openspec/schemas/<name>/`（未设 `XDG_DATA_HOME` 时，macOS/Linux 回退 `~/.local/share/openspec/schemas/<name>/`，Windows 回退 `%LOCALAPPDATA%\openspec\schemas\<name>\`；**绝不是 `~/.openspec/schemas/`**） | 当前用户所有项目——个人跨项目复用或覆盖同名内置 schema |
| 3（兜底） | `package` | `<package>/schemas/<name>/`（standalone 单文件按需解包内置目录） | 上游包自带基线（如 `spec-driven`）——只读，定制请走 `fork` |

> **跨多个代码仓分发自定义 schema？** 不要靠手工复制 `openspec/schemas/` 或要求每人同步本机 `user` 目录——把 schema 放进一个 **preset collection**（`presets:`，见 [25 · 多仓协作](25-高级-多仓协作.md)）。绑定了 preset 的 change 会直接从该 preset collection 的 `schemas/<name>/`（或内置基线）加载 schema，绕过上面的三层本地名称查找，由 Git commit SHA 统一钉死版本。

```bash
# 项目级安装与验证
cp -r schema-package/ openspec/schemas/my-schema/
openspec schema validate my-schema --verbose
```

### 设为默认 vs 单次使用

```bash
# 单次：创建 change 时指定
openspec new change my-change --schema my-schema

# 项目默认：写入 openspec/config.yaml
schema: my-schema
```

**schema / preset 解析优先级**：CLI `--preset` / `--schema`（二者互斥）> change 的 `.openspec.yaml`（`preset` 或 `schema`）> `config.yaml` 的 `presets` 首项（作为默认 preset，优先于同文件的 `schema`）> `config.yaml` 的 `schema` > 内置 `spec-driven`。

### 改了 schema 之后与即时调试

不需要重建已有的 change。每次 `openspec status` 或 `openspec instructions` 都会即时重读 `schema.yaml`——改完即生效。想看 agent 实际收到的完整 prompt（`instruction` + `template` + `context` + `dependencies` 拼合结果），直接跑：

```bash
openspec instructions proposal --change my-change --json
```

## 自定义 Schema 与运行时 / 内置工作流的协作边界

把自定义 schema 放进项目运行，有四条运行时与内置 workflow skill 的联动规则必须提前知道：

1. **无 spec 的自定义 schema 自动写 `skip_specs: true`**：当 `openspec new change` 使用的 schema 中**没有任何** `generates` 以 `specs/` 开头的 artifact 时，OpenSpec 会自动在新建 change 的 `.openspec.yaml` 里写入 `skip_specs: true`。这样 `validate` 和下游工作流会把它当作"声明无 spec 变更"的合法 change，不会误报缺少 delta spec。
2. **`openspec-verify-change` 按路径与能力动态发现检查维度**：验证工作流不写死默认四件套——按 `artifactPaths.<id>.outputPath` 是否以 `specs/` 开头发现 specs，从 `instructions apply` 的 `tasks` / `progress` / `taskTrackingConfigured` 发现任务，按 `id === 'design'` 或 `outputPath` 以 `design.md` 结尾发现 design。自定义 schema 中缺失的维度（或被 `skip_specs: true` 跳过的 specs）标为 `Not applicable`，不强行要求补默认文件。
3. **`openspec-explore` 具备自定义 schema 感知**：探索模式通过 `status --json` 的 `artifactPaths` 识别当前 schema 实际定义了哪些 artifact；当你确认要 capture 调研结论时，它写入当前 schema 中最匹配的既有 artifact，绝不凭空创建默认 `spec-driven` 的文件。
4. **Level 3/4 作者的关键陷阱——使用 delta spec 时务必保留 `id: specs`**：内置的 `openspec-archive-change` 与 `openspec-sync-specs` 工作流直接读取 `status --json` 里的 **`artifactPaths.specs.existingOutputPaths`** 作为 delta spec 的唯一来源（不从其他 artifact ID 推断）。因此，如果自定义 schema 仍产出 delta spec 并走内置 sync / archive 流程，**千万不要把 `specs` 这个 artifact ID 重命名成 `requirements` 或 `prd`**。

## 避坑清单

### 1. `apply.tracks` 的两层查找机制（强烈推荐用 `tasks.md`）

`apply.tracks` 在 CLI 里有**两层不同的读取逻辑**：

- **执行面（`openspec instructions apply`）**：直接把 `apply.tracks` 当路径/glob 模式交给 `resolveArtifactOutputs` 解析匹配文件，**不关心这个文件属于哪个 artifact ID**。
- **状态与校验面（`list`、`status`、`archive`、`validate`）**：统一调用 `findTrackedTasksArtifact(schema)` 定位受追踪的任务 artifact——
  1. 若 schema 声明了 `apply.tracks`，按**精确字符串相等**查找 `artifact.generates === apply.tracks`；
  2. 若未声明 `apply.tracks`，回退查找 `artifact.id === 'tasks'`；
  3. 若以上两步都没命中，`openspec schema validate` 发出 warning，而 `list`/`status`/`archive`/`validate` 退回读取字面顶层 `tasks.md`。

因此：把 `apply.tracks` 改成自定义路径（如 `checklist.md`）时，**必须**确保 schema 里存在一个 `generates` 与之字面完全一致的 artifact（若 `generates` 是 glob 如 `tasks/*.md` 而 `apply.tracks` 写成单文件 `tasks/main.md`，两层会失配并触发 warning）。除非有明确理由，直接沿用 `tasks.md` 最省心。

### 2. 改 artifact id 要同步改 `config.yaml` 的 `rules` key

`config.yaml` 的 `rules` 按 artifact id 做 key：

```yaml
rules:
  proposal:           # ← 这个 key 必须和 schema 里的 artifact id 一致
    - 每个 proposal 必须...
```

如果你在 schema 里把 `proposal` 改成了 `brief`，`config.yaml` 里也要改成 `brief`——否则那条 rule 永远不会生效。

### 3. 每次改完 `schema.yaml` 先 `validate`

```bash
openspec schema validate my-schema --verbose
```

常见报错：

| 报错 | 原因 | 修法 |
|---|---|---|
| `Duplicate artifact ID: <id>` | 两个 artifact 同名 | 改其中一个 id |
| `Invalid dependency reference in artifact '<id>': '<req>' does not exist` / `Invalid apply.requires reference: '<req>' does not exist` | `requires` 或 `apply.requires` 引用了不存在的 id | 检查拼写或补上缺失的 artifact |
| `Cyclic dependency detected: ...` | `requires` 关系成环 | 画 DAG，砍掉一条边 |
| `Template file '<template>' not found for artifact '<id>'` | `template` 字段指定的文件不存在 | 在 `templates/` 下创建文件，或改 `template` 字段 |

### 4. 不要改内置 schema

直接改 `node_modules` 里的 `spec-driven` 会在下次安装时被覆盖。一律用 `fork`。

### 5. artifact 名和 DAG 尽量对齐 `spec-driven`

这是最容易被低估的原则。`spec-driven` 的 proposal → specs → design → tasks 是一套用户已经学会的心智模型。如果你的领域只是内容不同（Level 2），不要换名字——换了名字用户就要重新学。只有当你确认结构真的不同（Level 4），才发明新 artifact。

### 6. `apply.instruction` 保持简短

❌ 反例——把沟通说教、通用审查清单、质量教科书和签收交接模板全塞进 YAML（动辄 80+ 行）：

```yaml
apply:
  instruction: |
    你是需求工程推动者，按以下方法论执行：
    ## 沟通规范
    - 有疑问时提问，有把握时确认；帮利益相关者想得更深，知道何时坚持何时让步
    ## 通用审查清单
    - [ ] 所有用户故事有对应需求，且有可测试验收标准
    - [ ] 错误、边界、空数据全覆盖，无矛盾、无歧义、无隐含假设
    ## 质量判断标准
    足够好标准：Must 有验收、边界覆盖、开发能估算、利益相关者确认
    ## 签收与交接
    1) 填 Approval 并记录权衡与拒签条件
    2) 补齐 Handoff Notes（复杂度、集成点、建议顺序、已知未知、联系人）
    （……继续堆砌通用流程与角色扮演说明）
```

✅ 正例——只写执行循环和 done 标准：

```yaml
apply:
  instruction: |
    Execute the workflow using the checklist:
    1) read inputs before making changes
    2) complete tasks in priority order, mark [x] as you go
    3) when a task needs stakeholder input, ask — don't assume
    4) if review finds gaps, update artifacts and re-review

    Definition of done:
    - all tasks checked
    - stakeholder confirms
```

agent 不需要你在 instruction 里教它怎么沟通、怎么审查——它自己会。instruction 只写**这个 schema 特有的执行规则**，通用方法论留给 agent 自己判断。

## 压缩结论

- **config 改提示与钩子层，schema 改结构层**——只是想在 create/apply/archive 前后插审查步骤，用 `config.yaml` 的 `lifecycle:` 即可避免 fork；只有要改 artifact 种类、DAG、template、apply gate 才需要自定义 schema（且自定义 schema 可配合 `custom.<name>` 钩子解耦项目动作）
- **四级递进**：不改 schema（写 `rules` / `lifecycle`）→ fork 改内容（换 `instruction`/`template`）→ fork 改结构（增删 artifact）→ 从头定义（自己的 DAG）
- **artifact 名尽量对齐 `spec-driven`**——proposal/specs/design/tasks 这套动词用户已经会了；尤其是用 delta spec 并走内置 `openspec-sync-specs` / `openspec-archive-change` 时，**务必保留 `id: specs`**（二者只读 `artifactPaths.specs.existingOutputPaths`）
- **fork 优先，认清 `init` 默认行为**——`schema fork` 保留原 YAML 格式与已验证 DAG；`schema init` 非交互默认生成全部 4 个预设（`proposal`/`specs`/`design`/`tasks`），`--artifacts` 也只认这 4 个预设名，自定义 ID 需再编辑或手写
- **理解运行时联动**：无 `specs/` 产物的自定义 schema 在 `new change` 时自动写 `skip_specs: true`；`artifacts:` 声明顺序决定并行 `ready` 时的优先推荐顺序；`verify` 与 `explore` 均动态适配自定义 schema
- **glob 不要堆嵌套或范围**：`{a,{b,{c,...}}}` 嵌套超 16 层、`file-{1..5000}.md` 展开超 1024 个模式都会在匹配前直接报错
- **`apply.tracks` 牢记两层查找（强烈推荐 `tasks.md`）**——`instructions apply` 直接按 glob 读 `apply.tracks`，而 `list`/`status`/`archive`/`validate` 通过 `findTrackedTasksArtifact` 先找 `generates === apply.tracks`（精确相等）、再退 `id === 'tasks'`、最后退回字面 `tasks.md`
- **改 artifact id 记得同步 `config.yaml` 的 `rules` key**——key 耦合，不同步会在加载时告警且无法命中该 artifact
- **`apply.instruction` 保持简短**——只写执行循环和 done 标准，方法论留给 agent
