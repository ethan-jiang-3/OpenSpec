# 90 · 附录：给机器看的 Agent 协议

> 这一篇不是给第一次上手的人看的，而是给集成开发者与想研究“OpenSpec 怎样把结构化上下文喂给宿主 agent”的人看的（适用 openspec 2.5.0；由于仓内旧文档 `docs/agent-contract.md` 停更于 2026-06-11、尚未涵盖后续版本的新增协议，本附录全部载荷与字段契约直接对齐 v2.5.0 `src/` 真实实现）。

---

## 先明确三方角色与通用协议约定

![OpenSpec 机器协议运行时闭环](figures/90-agent-protocol-loop.svg)

三者分工非常明确：

- **用户**：提出意图、拍板边界、审查规划与代码产物
- **宿主 Agent**：加载 `openspec-*` skill，调用 `openspec ... --json` 读取状态与任务单，驱动模型推理并读写文件
- **OpenSpec CLI**：解析 root 与 schema DAG、组装模板与 `config.yaml` 约束、执行确定性校验与归档合并

**OpenSpec 自己不是大模型包装器，而是宿主无关的状态引擎与结构化上下文编排器。**

在解析任何 `--json` 输出前，集成方需要掌握 OpenSpec CLI 的四条通用契约：

1. **单次调用只输出一个 JSON 文档**：`--json` 模式下，`stdout` 严格只打印一个 2 空格缩进的合法 JSON 文档；人类提示、spinner、store 横幅走 `stderr`，首次遥测提示与 shell 补全提示在 `--json` 下自动延后（defer），绝不污染 `stdout`。
2. **字段命名规范按命令族区分**：`store` / `doctor` / `context` 命令族使用 `snake_case`；工作流命令族（`list`、`show`、`validate`、`status`、`instructions`、`new change`、`archive`）使用 `camelCase`——**唯一例外是内嵌的 `root` 对象，其 `root.store_id` 在所有表面恒为 `snake_case`**。
3. **可选键默认省略而非填 `null`**：例如非 store 模式下省略 `root.store_id`；只有命令失败的 null-shape（如 `root: null`、`archive: null`）或 `store doctor` 的探测三态字段才显式使用 `null`。
4. **统一的错误诊断信封（`StoreDiagnostic`）**：`--json` 模式下命令失败时退出码为 `1`，并在 `stdout` 输出该命令的 null-shape 加 `status` 数组：

```json
{
  "status": [
    {
      "severity": "error",
      "code": "change_error",
      "message": "Missing required option --change (or --all for every active change). Available changes:\n  add-task-csv-export"
    }
  ]
}
```

**字段说明**：
- `severity`：`error` | `warning` | `info`（在 `doctor` / `context` 等健康检查里可作为顶层或条目级诊断数组出现且退出码仍为 `0`；作为命令失败抛出时退出码为 `1`）。
- `code`：稳定的 `snake_case` 机器错误码（如 `unknown_item`、`unparseable_config`、`archive_tasks_incomplete`）。
- `message`：人类可读的错误说明；可选附带 `target`（出错位置）、`fix`（可直接粘贴执行的修复建议），以及 `recovery?: "agent" | "user"`（恢复责任标识：`agent` 表示“缺省可自补”，如 `store_checkout_unbound`，宿主 agent 可按 `fix` 直接补齐；`user` 表示“状态损坏须停下问人”，如 `store_checkout_binding_invalid`，绝不擅自覆盖旧 checkout）。

---

## 核心运行时查询清单

宿主 agent 在工作流中主要消费以下结构化查询：

| 命令 | 机器拿来做什么 | 人类可理解成 |
|------|---------------|-------------|
| `openspec status --change "<name>" --json` | 查询单个 change 的 schema、绝对路径表、DAG 状态与下一步命令（批量巡检用 `status --all --json`） | 看单个 change 的仪表盘 |
| `openspec instructions create [--schema <name>\|--preset <name>] --json` | 创建 change 前获取可选 `preset`、项目 `context`、`root` 与 `change.create.*` 生命周期动作（或 `lifecycleError`）；**绝不可传 `--change`**（`--schema` 与 `--preset` 互斥），且强制要求显式 root（`allowImplicitRoot: false`）；旧版 CLI 省略 `root` 时，`propose` 回退 `openspec context --json`，`new`/`ff`/`onboard` 回退 `openspec list --json` | 拿到一份“立项前置任务单” |
| `openspec instructions <artifact> --change "<name>" --json` | 生成某个规划 artifact 时获取模板、`context`、`rules`、跨仓 `references` 摘要、依赖状态与绝对输出路径 | 拿到一份“写作任务单” |
| `openspec instructions apply --change "<name>" --json` | 获取实施阶段状态（`blocked` / `ready` / `all_done`）、`trackingFiles`、`progress`、`contextFiles`、`operationGuidance`、跨仓 `references` 摘要与 `change.apply.*` 生命周期动作 | 拿到一份“施工任务单” |
| `openspec instructions archive --change "<name>" --json` | 只读获取归档前的 `changeName`、可选 `preset`、`context`、`operationGuidance`（来自 `operations.archive.guidance`）、`root` 与 `change.archive.*` 生命周期动作（**不返回 `references`、task 清单或 delta**） | 拿到一份“归档前置提醒” |
| `openspec lifecycle actions [--at <hook>] --json` | 只读列出并校验生效 root 中 `openspec/config.yaml` 的 `lifecycle:` 动作配置（CLI 从不代为执行） | 查项目挂了哪些生命周期动作 |
| `openspec validate --all --strict --json` | 校验 `config.yaml` 语法、`lifecycle:` 配置及全部活跃 change / main spec 结构（精简输出可加 `--report findings`） | 跑结构与契约门禁 |
| `openspec schemas --json` / `openspec templates --json` | 查询可用 schema 列表与各 artifact 模板来源路径 | 查工作流骨架与模板表 |

> **四个 `instructions` 分支的路由与 `--change` 陷阱**：`openspec instructions` 按子分支分为 **`create`**、**`apply`**、**`archive`** 与 **`<artifact>`** 四个入口：
> - **`create` 分支的路由条件是 `artifactId === 'create' && !options.change`**：只要传入 `--change` 就会路由到 `<artifact>` 分支（允许自定义 schema 定义名为 `create` 的 artifact）；`--schema <name>` 在 `create` 下合法，且与 `--preset <name>` 严格互斥（`--preset` 仅限 `instructions create` 与 `new change` 使用）。同时 `create` 禁用隐式 root（`allowImplicitRoot: false`），在无效目录外输出 `{ "root": null, "status": [...] }` 并退出 `1`。
> - **其余分支（`<artifact>` / `apply` / `archive`）与未加 `--all` 的 `status`**：只要存在 **1 个及以上**活跃 change，漏传 `--change` 都会退出 `1`；但项目有 **0 个**活跃 change 时，`openspec status --json` 合法返回退出码 `0`：

```json
{
  "changes": [],
  "message": "No active changes.",
  "root": { "path": "/workspace/buildflow", "source": "nearest" }
}
```

因此不能用空仓库测试代表正确——自动化调用单 change 状态永远显式传 `--change "<name>"`，批量扫描永远显式传 `--all`。

---

## 一次典型执行链

以用户在宿主里调用 `/openspec-propose add-task-csv-export` 为例：

```mermaid
sequenceDiagram
    participant User as 用户
    participant Host as 宿主Agent
    participant CLI as OpenSpec CLI
    participant LLM as 宿主模型
    participant FS as 文件系统

    User->>Host: /openspec-propose add-task-csv-export
    Host->>CLI: openspec instructions create --json
    CLI-->>Host: { context?, lifecycle?, lifecycleError?, root }
    Note over Host: 若含 lifecycleError 立即中止；否则先执行 change.create.before

    Host->>CLI: openspec new change add-task-csv-export --json
    CLI->>FS: 创建 change 目录与 .openspec.yaml
    CLI-->>Host: { change, root }
    Note over Host: 写入任何规划 artifact 前先执行 change.create.completed

    Host->>CLI: openspec status --change add-task-csv-export --json
    CLI->>FS: 解析 schema DAG 与磁盘 artifact 状态
    CLI-->>Host: status JSON（返回 DAG 与就绪 artifact）

    loop 按 DAG 依赖序生成 proposal / specs / design / tasks
        Host->>CLI: openspec instructions <artifact> --change add-task-csv-export --json
        CLI->>FS: 读取 schema + template + config.yaml
        CLI-->>Host: instructions JSON（含绝对 resolvedOutputPath）
        Host->>LLM: 结合代码库与 instructions 推理
        LLM-->>Host: artifact 正文
        Host->>FS: 写入 resolvedOutputPath
    end

    Host->>CLI: openspec status --change add-task-csv-export --json
    CLI-->>Host: status JSON（isPlanningComplete: true）
    Host-->>User: 规划齐备，暂停等待人工审查
```

---

## 关键 JSON 载荷与字段说明

### 1. `openspec status --change <name> --json`（及 `--all`）

```json
{
  "changeName": "add-task-csv-export",
  "schemaName": "spec-driven",
  "planningHome": {
    "kind": "repo",
    "root": "/workspace/buildflow",
    "changesDir": "/workspace/buildflow/openspec/changes",
    "defaultSchema": "spec-driven"
  },
  "changeRoot": "/workspace/buildflow/openspec/changes/add-task-csv-export",
  "artifactPaths": {
    "proposal": {
      "outputPath": "proposal.md",
      "resolvedOutputPath": "/workspace/buildflow/openspec/changes/add-task-csv-export/proposal.md",
      "existingOutputPaths": ["/workspace/buildflow/openspec/changes/add-task-csv-export/proposal.md"]
    },
    "specs": {
      "outputPath": "specs/**/*.md",
      "resolvedOutputPath": "/workspace/buildflow/openspec/changes/add-task-csv-export/specs/**/*.md",
      "existingOutputPaths": ["/workspace/buildflow/openspec/changes/add-task-csv-export/specs/task-tracking/spec.md"]
    }
  },
  "isPlanningComplete": false,
  "isComplete": false,
  "applyRequires": ["tasks"],
  "nextSteps": [
    "Run openspec instructions design --change \"add-task-csv-export\" --json before writing that artifact."
  ],
  "actionContext": {
    "mode": "repo-local",
    "sourceOfTruth": "repo",
    "planningArtifacts": ["proposal", "specs", "design", "tasks"],
    "linkedContext": [],
    "allowedEditRoots": ["/workspace/buildflow"],
    "requiresAffectedAreaSelection": false,
    "constraints": ["Repo-local change artifacts and implementation edits are scoped to this project."]
  },
  "artifacts": [
    { "id": "proposal", "outputPath": "proposal.md", "status": "done", "requires": [] },
    { "id": "specs", "outputPath": "specs/**/*.md", "status": "done", "requires": ["proposal"] },
    { "id": "design", "outputPath": "design.md", "status": "ready", "requires": ["proposal"] },
    { "id": "tasks", "outputPath": "tasks.md", "status": "blocked", "requires": ["specs", "design"], "missingDeps": ["design"] }
  ],
  "root": { "path": "/workspace/buildflow", "source": "nearest" }
}
```

**字段说明**：
- `planningHome` 与 `root`：标识本次解析到的 OpenSpec 根目录（`root.source` 为 `store` | `declared` | `global_default` | `nearest` | `implicit`；命中 store 时额外带 `root.store_id`）。若该 change 绑定了 preset，payload 还会附带可选的 `preset?: string`（`status`、`instructions create|<artifact>|apply|archive` 与 `new change` 均遵循同一约定）。读取主 spec 时一律以 `<planningHome.root>/openspec/specs/<capability-path>/spec.md` 为准。
- `artifactPaths.<id>`：给出 schema 声明的相对 `outputPath`、拼接 `changeRoot` 后的**绝对** `resolvedOutputPath`（glob artifact 仍含通配符），以及磁盘上已匹配的**绝对文件路径数组** `existingOutputPaths`。
- `isPlanningComplete` / `isComplete`：所有非 `skipped` 规划 artifact 均已落盘时为 `true`（`isComplete` 是保持同值的兼容别名；它只代表规划齐备，不代表 `tasks.md` 实现任务已完成）。`applyRequires` 列出进入 `apply` 所需的直连前置 artifact ID。
- `artifacts[]`：严格按拓扑依赖序排列（同时就绪的 artifact 按 `schema.yaml` 声明顺序打破平局，绝不按字母序重排），因此第一个 `status: "ready"` 的元素就是要写的下一个 artifact。每项始终携带直接依赖数组 `requires`；仅在 `blocked` 时携带 `missingDeps`；change 声明 `skip_specs: true` 时，`specs/` 下的 artifact 状态为 `skipped`。
- `actionContext.allowedEditRoots`：限定允许编辑的根目录；若当前项目通过 `store:` 指针声明了外部 planning store，数组会同时包含 `[<当前代码仓库>, <外部 store>]`。
- **批量模式 `openspec status --all --json`**：与 `--change` 互斥，返回 `{ "changes": [ ... ], "root": { ... } }`（每个元素与单 change 结构一致但去掉重复的内层 `root`，按 `changeName` 排序）。若其中某个 change 损坏或嵌套错误，该位置输出 `{ "changeName": "...", "status": [diagnostic] }`，整轮扫描不中断，最终退出码置为 `1`。

### 2. `openspec show <item> --json` 的规范化 `name` 契约

```json
{
  "id": "task-tracking",
  "title": "Task Tracking Specification",
  "overview": "Tracks construction tasks across BuildFlow projects...",
  "requirementCount": 1,
  "requirements": [
    {
      "name": "Task List Visibility",
      "text": "The system SHALL allow authorized project staff to view the construction task list.",
      "scenarios": [
        {
          "name": "Staff user opens task list",
          "rawText": "- **WHEN** an authenticated project staff user opens the Construction Tasks page\n- **THEN** the system displays recent construction tasks for the project"
        }
      ]
    }
  ],
  "metadata": { "version": "1.0.0", "format": "openspec" },
  "root": { "path": "/workspace/buildflow", "source": "nearest" }
}
```

**字段说明**：
- `requirements[].name`：经 `normalizeRequirementName` 规范化后的精确名称（剥离 `Requirement:` 前缀与行尾空白分隔的闭合 `#` 串）。**`archive` 匹配 `MODIFIED` / `REMOVED` / `RENAMED` 时完全按此字符串做区分大小写的精确比对**，调用方绝不要从 `text` 句子里自行猜测标题。
- `scenarios[].name`：剥离四井号 `#### Scenario:` 前缀与闭合 `#` 串后的场景名称，`validate` 与 `archive` 的 `MODIFIED` scenario-loss 检查即按此名称比对；`rawText` 保留场景正文原貌。

### 3. `openspec instructions <artifact> --change <name> --json`

```json
{
  "changeName": "add-task-csv-export",
  "artifactId": "design",
  "schemaName": "spec-driven",
  "changeDir": "/workspace/buildflow/openspec/changes/add-task-csv-export",
  "planningHome": {
    "kind": "repo",
    "root": "/workspace/buildflow",
    "changesDir": "/workspace/buildflow/openspec/changes",
    "defaultSchema": "spec-driven"
  },
  "outputPath": "design.md",
  "resolvedOutputPath": "/workspace/buildflow/openspec/changes/add-task-csv-export/design.md",
  "existingOutputPaths": [],
  "description": "Technical design document with implementation details",
  "instruction": "Create the design document that explains HOW to implement the change...",
  "context": "Project: BuildFlow\nDomain: Construction work inspection request and approval platform",
  "rules": [
    "Explain migration risk when behavior changes existing flow",
    "Do not bypass domain module boundaries"
  ],
  "template": "# Design\n\n## Context\n\n## Goals / Non-Goals\n\n## Decisions\n\n## Risks / Trade-offs\n",
  "dependencies": [
    {
      "id": "proposal",
      "done": true,
      "path": "proposal.md",
      "description": "Initial proposal document outlining the change"
    }
  ],
  "unlocks": ["tasks"],
  "root": { "path": "/workspace/buildflow", "source": "nearest" }
}
```

**字段说明**：
- `resolvedOutputPath` 与 `existingOutputPaths`：**均为绝对路径**（基于 `changeDir` 解析，而非相对工作目录路径）！单文件 artifact 可直接写入 `resolvedOutputPath`；glob artifact（如 `specs/**/*.md`）则必须在 `changeDir` 内构造匹配 `outputPath` 的具体子路径（如 `specs/<capability-path>/spec.md`），更新已有文件时只改 `existingOutputPaths` 中列出的具体文件。
- `description`、`instruction`、`template`：均来自生效 schema 的 artifact 定义与模板文件。
- `context` 与 `rules`：从生效 root 的 `openspec/config.yaml` 按需提取（`context` 有独立 **50 KB** 上限，超限整段丢弃并告警；`rules` 仅过滤出当前 `artifactId` 对应的规则列表，无配置时这两个可选键直接省略）。若配置了跨仓库 `references:`，还会附带独立 **50 KB** 上限的 `references` 索引数组（超限时二分截断条目，不与 `context` 共享配额）。
- `dependencies[]` 与 `unlocks[]`：前置依赖 artifact 的状态（若某依赖因 `skip_specs: true` 被跳过，会带 `"skipped": true`，agent 不应尝试读取其文件）以及本 artifact 完成后按 schema 声明序解锁的下游 artifact ID。

### 4. `openspec instructions apply --change <name> --json`（及 `archive`）

```json
{
  "changeName": "add-task-csv-export",
  "changeDir": "/workspace/buildflow/openspec/changes/add-task-csv-export",
  "schemaName": "spec-driven",
  "contextFiles": {
    "proposal": ["/workspace/buildflow/openspec/changes/add-task-csv-export/proposal.md"],
    "specs": ["/workspace/buildflow/openspec/changes/add-task-csv-export/specs/task-tracking/spec.md"],
    "design": ["/workspace/buildflow/openspec/changes/add-task-csv-export/design.md"],
    "tasks": ["/workspace/buildflow/openspec/changes/add-task-csv-export/tasks.md"]
  },
  "progress": { "total": 2, "complete": 1, "remaining": 1 },
  "trackingFiles": [
    "/workspace/buildflow/openspec/changes/add-task-csv-export/tasks.md"
  ],
  "tasks": [
    {
      "id": "1",
      "description": "1.1 Add export endpoint for filtered construction tasks — verify: endpoint integration test returns a CSV response",
      "done": true,
      "sourcePath": "/workspace/buildflow/openspec/changes/add-task-csv-export/tasks.md",
      "line": 4
    },
    {
      "id": "2",
      "description": "1.2 Reuse existing task filter parsing — verify: filter parity test covers status and date range",
      "done": false,
      "sourcePath": "/workspace/buildflow/openspec/changes/add-task-csv-export/tasks.md",
      "line": 5
    }
  ],
  "taskTrackingConfigured": true,
  "state": "ready",
  "instruction": "Read context files, work through pending tasks, mark complete as you go.\nPause if you hit blockers or need clarification.",
  "context": "Project: BuildFlow\nDomain: Construction work inspection request and approval platform",
  "operationGuidance": [
    "Run targeted unit tests before marking any backend task complete."
  ],
  "root": { "path": "/workspace/buildflow", "source": "nearest" }
}
```

**字段说明**：
- `state`：`blocked`（缺前置 artifact 或任务文件无有效任务；此时附带直接阻塞项 `missingArtifacts` 与按构建序展开的完整传递闭包 `missingPrerequisites`）| `ready`（可执行待办任务）| `all_done`（所有已追踪 checkbox 均已勾选，提示归档前先做复核/验证）。
- `contextFiles`：仅给出各已存在规划 artifacts 的**绝对路径数组**，不内联全文，避免撑爆上下文窗口。
- `trackingFiles` 与 `progress`：`trackingFiles` 是已存在任务文件的绝对路径列表。Apply/Verify 技能读这些文件里的任务与 checkbox，计数取 `progress`。`tasks[]` 仍返回解析后的待办（含 `sourcePath`/`line`），但已 **deprecated**，下一 major 删除。无描述文字的空 `- [ ]` 仍计入 `progress`。若部分任务追踪文件不可读，该文件仍在 `trackingFiles` 中，并附带 `unavailableTrackingFiles: [{ path, reason }]`（`verify` 必须将 Task Completion 标为 not verified）；若 change 已进入可实施状态但既没有 delta spec 也没有声明 `skip_specs: true`，还会附带可选的 `warnings: string[]`。
- `context` vs `operationGuidance`：`context`（`string`）是必须遵循的项目事实与工程约束；`operationGuidance`（**`string[]` 字符串数组**）来自 `config.yaml` 的 `operations.apply.guidance`，属于与内置流程兼容时采纳的补充指引。
- **动态生命周期检查点（`lifecycle` / `lifecycleError`）**：`openspec instructions create --json`、`openspec instructions apply --json` 与 `openspec instructions archive --json` 会按需附带 `lifecycle: { before?, completed?, handling }` 或 `lifecycleError: { message, issues, fix }`（结构详见下节）。CLI 自身从不执行这些动作，只负责按配置投递给宿主技能。
- **配套的 `openspec instructions archive --change <name> --json`**：只读返回 `{ "changeName", "preset"?, "context"?, "operationGuidance"?, "lifecycle"?, "lifecycleError"?, "root" }`（读取 `operations.archive.guidance` 与 `change.archive.*`，不返回 `references` 或 task/delta），本身不合并 spec 也不移动目录；真正执行非交互归档使用 `openspec archive <name> --yes --json`（注：CLI 的确定性 spec merge 处于维护模式，AI agent 应优先走 `/openspec-archive-change` 技能）。

### 5. `openspec instructions create --json`

```json
{
  "context": "Project: BuildFlow\nDomain: Construction work inspection request and approval platform",
  "lifecycle": {
    "before": [
      {
        "id": "confirm-issue-link",
        "mode": "suggest",
        "title": "Link BuildFlow issue before scaffolding",
        "description": "Ask the user for the BuildFlow ticket ID to record in proposal.md.",
        "instructions": "Ask for the issue ID and include it under ## Why in proposal.md."
      }
    ],
    "completed": [
      {
        "id": "init-branch-reminder",
        "mode": "auto",
        "title": "Check current Git branch",
        "instructions": "Verify you are on a feature branch before writing planning artifacts."
      }
    ],
    "handling": "Handle `before` actions once, before you change any files for this operation. Handle `completed` actions once after `openspec new change` succeeds, before writing any planning artifacts. Keep the listed order. `suggest`: offer the action by its title and description, then stop and wait for the user's answer before doing anything else, including later actions and any file changes. Follow its instructions only if the user accepts. `auto`: follow its instructions without asking first. Your normal tool permissions still apply."
  },
  "root": { "path": "/workspace/buildflow", "source": "nearest" }
}
```

**字段说明**：
- **触发条件与失败形态**：只要未传 `--change` 即命中 `create` 分支（传 `--change` 会转入 `<artifact>` 分支）；接受互斥的 `--schema <name>` 或 `--preset <name>`，命中 preset 时 payload 额外返回 `preset: "<name>"` 并合并 preset 与项目的 `context`/`lifecycle`。强制 `allowImplicitRoot: false`，在非 OpenSpec 项目外失败返回 `{ "root": null, "status": [diagnostic] }` 并退出 `1`（若 root 有效但 `--schema`/`--preset` 无效，则带回有效 `root` 与 `status` 并退出 `1`）。不携带 `operationGuidance` 也不返回 `references`（兼容旧版 CLI 省略 `root` 时，`propose` 回退调用 `openspec context --json`，`new`/`ff`/`onboard` 回退调用 `openspec list --json`）。
- **`lifecycle` 对象**：仅当至少有一个 `change.create.before` 或 `change.create.completed` 触发器匹配时出现；`before` / `completed` 均为 `LifecycleActionItem[]`，每项形状为 `{ "id": string, "mode": "suggest" | "auto", "title": string, "description"?: string, "instructions": string }`；`handling` 为 CLI 按实际出现的检查点与模式动态生成的执行纪律说明（`create` 的 `completed` 明确落在 `openspec new change` 成功之后、写入任何规划 artifact 之前）。
- **`lifecycleError` 对象**：若 `openspec/config.yaml` 中的 `lifecycle:` 块配置损坏（如引用未定义 action、无效 hook 名），响应省略 `lifecycle` 并改为返回 `"lifecycleError": { "message": string, "issues": string[], "fix": string }`；宿主技能见到 `lifecycleError` 时必须汇报 `issues` 与 `fix` 并中止本次操作，绝不静默跳过。

### 6. `openspec lifecycle actions [--at <hook>] --json`

带 `--at <hook>` 查询单个钩子时返回 `{ hook, root, actions }`：

```json
{
  "hook": "change.apply.completed",
  "root": { "path": "/workspace/buildflow", "source": "nearest" },
  "actions": [
    {
      "id": "run-task-export-tests",
      "mode": "auto",
      "title": "Run BuildFlow backend test suite",
      "description": "Verify task-tracking API tests pass before concluding apply.",
      "instructions": "Run `pnpm test --filter task-tracking` and summarize any failures."
    }
  ]
}
```

不带 `--at` 时列出全部已配置钩子，返回 `{ "root": RootOutput, "hooks": [{ "hook": "<hook>", "actions": LifecycleActionItem[] }], "presets"?: [...] }`（钩子按首个触发器声明序排列，同钩子内动作按触发器顺序排列；未配置时 `hooks` 为 `[]`）。当项目链接了至少一个 preset 时，无论是否带 `--at` 都会附带顶层 **`"presets"` 数组**（其中 `error` 为与 `lifecycleError` 同形的 **`LifecycleError` 对象 `{ "message", "issues", "fix" }`**，而非字符串）：
- 不带 `--at`：每项为 `{ "name": "<preset>", "hooks": [{ "hook", "actions" }] }` 或 `{ "name": "<preset>", "error": LifecycleError }`。
- 带 `--at <hook>`：每项为 `{ "name": "<preset>", "actions": LifecycleActionItem[] }` 或 `{ "name": "<preset>", "error": LifecycleError }`。

配置无效或钩子名非法时以退出码 `1` 输出错误信封（传了 `--at` 时携带 `"hook"` 键，未传时省略）：

```json
{
  "hook": "change.unknown.before",
  "status": [
    {
      "severity": "error",
      "code": "invalid_lifecycle_hook",
      "message": "Unknown hook 'change.unknown.before'. Use a built-in hook (change.create.before, change.create.completed, change.apply.before, change.apply.completed, change.archive.before, change.archive.completed) or a custom hook starting with 'custom.'.",
      "target": "hook",
      "fix": "Pass a built-in hook such as change.apply.before, or a custom hook such as custom.security-review.completed."
    }
  ]
}
```

**字段说明**：
- `status[].code`：钩子名非法时为 `invalid_lifecycle_hook`（`target: "hook"`）；项目 `openspec/config.yaml` 中 `lifecycle:` 块校验失败时为 `invalid_lifecycle_config`（`target: "lifecycle"`，每条问题生成一条 `status` 项）。
- **Preset 错误的退出码差异**：当项目自身 `lifecycle:` 合法而仅链接的 preset 存在错误或同名 action 冲突时，`openspec lifecycle actions` 会把错误放进 `presets[].error` 并以退出码 **`0`** 返回；CI 门禁请以 `openspec validate --all` 为准（它对同样错误返回退出码 **`1`**，详见 [22 · 工作流钩子与扩展注入](22-定制-工作流钩子与扩展注入.md)）。
- **只读契约**：该命令既可用于人工排障，也可供宿主技能查询 `custom.*` 钩子；CLI 本身不执行任何动作、也不拉起子 agent。

### 7. `openspec validate --json`

```json
{
  "items": [
    {
      "id": "add-task-csv-export",
      "type": "change",
      "valid": true,
      "issues": [],
      "durationMs": 4
    }
  ],
  "summary": {
    "totals": { "items": 1, "passed": 1, "failed": 0 },
    "byType": {
      "change": { "items": 1, "passed": 1, "failed": 0 }
    }
  },
  "version": "1.0",
  "root": { "path": "/workspace/buildflow", "source": "nearest" }
}
```

**字段说明**：
- `items[]`：每个被校验的 `change`、`spec`（或 `--all` 下的 `config` 生命周期配置校验项 `id: "lifecycle"`）一条记录，`issues[]` 含 `level`（`ERROR` | `WARNING` | `INFO`）、`path`、`message` 及可选 `line` / `column`。普通模式下仅 `ERROR` 使 `valid: false`；`--strict` 模式下 `WARNING` 同样判为失败。任一条目 `valid: false` 时退出码为 `1`。
- `version`：固定为 `"1.0"`（目前唯一携带顶层 `version` 字段的命令表面）；若批量巡检传入 `--report findings --json`，则只返回有问题的 `itemFindings` 并以 `report: { kind: "validation-findings", version: "1.0", scope, returnedItems, totalItems }` 标识。
- **前置 `config.yaml` 门禁**：若 `openspec/config.yaml`（或 `.yml`）不可读或 YAML 语法损坏，`validate --json` 在扫描条目前直接输出 `{ "status": [{ "severity": "error", "code": "unreadable_config" | "unparseable_config", ... }] }` 并以退出码 `1` 终止。

### 8. 其余常用机器表面与退出码契约

除上述核心契约外，自动化脚本与工具集成还常调用以下 `--json` 接口（以 `openspec version --check --json` 为例）：

```json
{
  "schemaVersion": 1,
  "version": "2.5.0",
  "install": {
    "location": "/opt/homebrew/Cellar/openspec/2.5.0/libexec/lib/node_modules/@fission-ai/openspec",
    "packageManager": "homebrew",
    "scope": "global"
  },
  "update": {
    "status": "current",
    "latest": "2.5.0",
    "command": null,
    "canSelfUpgrade": false
  }
}
```

**其余机器表面速查**：

| 命令 | 关键 JSON 顶层字段 | 失败负载 |
|------|-------------------|---------|
| `openspec version [--check] --json` | `schemaVersion: 1`、`version`、`install: { location, packageManager, scope }`（`packageManager`: `npm\|pnpm\|bun\|yarn\|volta\|homebrew\|nix\|null`；`install.scope`: `global\|project\|temporary\|source\|standalone\|null`，standalone 为 `scope: "standalone"` 且 `packageManager: null`）；显式 `--check` 附带 `update: { status, latest, command, canSelfUpgrade }`（`status`: `available\|current\|disabled\|offline`，Homebrew 给 `brew upgrade openspec`，Nix 给 `null`） | 非法参数由 Commander 直接在 `stderr` 输出纯文本并退出 `1`（无 JSON 信封） |
| `openspec list [--specs\|--archived\|--all] --json` | `{ changes: [{ name, completedTasks, totalTasks, lastModified, status, archived?, nested? }], warnings?, root }`（`--specs` 返回 `{ specs: [{ id, requirementCount }], root }`）；误建嵌套目录带 `nested` 与顶层 `warnings`（`code: "nested_change_directory"`），其 `status` 无意义，集成方只汇报告警 | root 无效或互斥参数退出 `1`，输出 null-shape + `status: [d]` |
| `openspec context --json` | `{ root: { path, source, store_id?, role: "openspec_root" }, members: [{ role: "referenced_store", id, path?, remote?, fetch?, status }], status }`（`path` 存在且 `status` 为空即健康） | `{ root: null, members: [], status: [d] }`，退出 `1` |
| `openspec archive <name> --yes --json` | `{ archive: { change, archivedAs, path, specsUpdated, totals?, warnings? }, root }`（严格非交互；`archivedAs` 为 `YYYY-MM-DD-<name>`） | `{ archive: null, root?, status: [d] }`（`archive_*` 错误码，退出 `1`；`archive: null` 不保证磁盘零改动，遇 `archive_retirement_cleanup_failed` 或 `archive_error` 须先核查路径） |
| `openspec update --dry-run --json` | `{ changes: [{ path, action: "add"\|"update"\|"delete", tool }], notes: [{ code, message }], failures: [{ tool, error }], asks: boolean, globalSkills?: { write: "definite"\|"possible", toolSelectionPending?: true, changes: [{ path, action, edit: "clean"\|"edited"\|"unknown" }] } }`（零磁盘写入；`asks` 指示实跑是否需要交互，`globalSkills` 暴露受编辑保护的全局技能变更明细） | `{ changes: [], notes: [], failures: [], asks: false, status: [d] }`，退出 `1`（`--json` 必须配 `--dry-run`；单传 `update --json` 仅向 `stderr` 打印纯文本、`stdout` 为空并退出 `1`） |
| `openspec store bind <path> [--json]` / `store unbind [--json]` | 管理 `store: { id, checkout: dedicated }` 模式下本目录的独立 checkout 绑定（落盘 `openspec/.local/store-checkout.yaml`，命中时 `root` 对象额外附带 `binding` 字段，详见 [32](32-规模化-多仓协作-store-presets-与并行-checkout.md)） | `bind`/`unbind` 自身报 `store_bind_*` 码（`store_bind_no_project`、`store_bind_not_a_pointer_project`、`store_bind_not_dedicated`、`store_bind_not_a_checkout`、`store_bind_registered_checkout`、`store_bind_already_bound`）；其他命令根解析遇缺绑/坏绑/跨项报 `store_checkout_unbound`（`recovery: "agent"`）、`store_checkout_binding_invalid`（`recovery: "user"`）或 `store_checkout_project_mismatch`，退出 `1` |
| `openspec preset add\|update\|extract` | 将共享 preset collection 链接进 `config.yaml`、前移 pinned commit SHA 或从现有项目抽取为 preset（绑定 preset 的 change 在 `.openspec.yaml` 写 `preset:`，`status` / `instructions` 返回该 `preset` 名并按「preset 在前、项目在后」合并配置）；**三个子命令均不支持 `--json`** | 指针仓写 `presets:` 报 `preset_link_invalid`；同名 lifecycle action 报冲突错误，写 `stderr` 并退出 `1` |
| `openspec config path\|list\|get` | 只读轻路径（绕过 `config-schema.ts` / Zod / `@inquirer/prompts` 与工具发现，仍经由 Commander 与遥测框架；`config list --json` 输出全局配置 JSON） | 全局 JSON 损坏时 `path`/`list` 在 `stderr` 告警并按默认值退出 `0`；仅 `config get <key>` 在键不存在时无输出并退出 `1` |
| `openspec schemas --json` / `openspec templates --json` | `schemas` 保持兼容**顶层裸数组** `[{ name, description, artifacts, source }]`（支持 `--store <id>`）；`templates` 恒基于 `process.cwd()`（不做 root 向上查找、无 `--store`）返回 `{ "<artifactId>": { path, source } }` | `schemas` 解析 root 失败输出 `{ schemas: [], root: null, status: [d] }`，退出 `1`；`templates` 失败时向 `stderr` 打印纯文本（无 JSON 信封）并退出 `1` |
| `openspec workset create\|list\|remove --json` | 分别返回 `{ workset, status }`、`{ worksets, status }`、`{ removed: { name }, status }`（非交互 `remove` 须带 `--yes`） | `workset open` 不支持 `--json`，传入即报 `workset_open_json_unsupported` 并退出 `1` |

**退出码契约（Exit-code contract）**：

| 退出码 | 触发场景 | `stdout` 行为（`--json` 模式） |
|---|---|---|
| **`0`** | 命令成功；包括 `doctor` / `context` / `store doctor` 检出任意严重级别健康诊断、`lifecycle actions` 仅命中 preset 错误，以及项目无活跃 change 时的 `status --json` | 输出该命令的完整 JSON 载荷 |
| **`1`** | 命令失败、`validate` 存在未通过条目、或 `--json` 参数组合非法（如 `workset open --json` 输出错误 JSON；但单独 `update --json` 与 `version` 非法参数仅写 `stderr`、`stdout` 为空） | 除上述特例外，输出单份 JSON 文档（失败时为该命令 null-shape + `status: [d]`；`validate` 输出完整报告） |
| **`130`** | 人工交互确认被取消（如 `store` 命令族交互式取消） | 仅写 `stderr`，不输出 JSON |
| **`128+n`** | `openspec workset open` 将进程移交给外部工具，且子进程被信号 `n` 终止时的信号透传退出码 | 不适用（`workset open` 无 `--json` 模式） |

---

## 技能投递与安装层架构

理解机器协议时，还要把 **workflow**、**skill** 与**安装层实现**区分清楚：

| 概念 | 当前真实形态 |
|---|---|
| **workflow** | 逻辑动作 ID（`core` 默认 6 个：`propose`、`explore`、`apply`、`update`、`sync`、`archive`；`custom` 另含 `new`、`continue`、`ff`、`verify`、`bulk-archive`、`onboard`）；另随任意非空 profile 自动安装 `/openspec` 路由技能（`router`，共 13 个技能） |
| **skill** | **唯一的宿主投递形态**（`openspec-<workflow>/SKILL.md` 及带 `references/` 的 `openspec/SKILL.md`）。不再生成 1.x 命令文件；`delivery` 配置已退役为忽略项（`openspec config set delivery` 仅为向后兼容接受，`openspec config list` 标注 `(retired in 2.0, ignored)`） |
| **安装引擎（`skills@1.11.0`）** | 运行时依赖 `skills` 包负责跨工具落盘：直接从本地已安装的 npm 包内置模板写入临时源目录后离线安装，不依赖网络与 Git |

**按需 `references/` 契约**：
- 随任意非空 profile 自动安装的 `skills/openspec/references/` 包含 **3 个按需文件**：`answers.md`、`project-config.md`（凡写入或编辑 `openspec/config.yaml` 必读）与 `where-things-stand.md`。当用户请求某个未安装的 workflow skill 时，`/openspec` 路由器**必须停下来并引导用户运行 `openspec config profile` 与 `openspec update` 补装该技能**，绝不用裸 CLI 步骤代跑缺失的工作流；若用户在一条消息里串联了多步请求（例如“实现然后验证”），路由器会停在**第一个缺失技能**之前，完整保留已完成步骤的改动。
- `skills/openspec-explore/references/` 包含 **2 个按需文件**：`create-change.md` 与 `project-recovery.md`。常驻正文约 1,029 词。
- v2.5.0 起，Propose / Apply / Update / Sync / Archive / Bulk archive / Verify 也把条件步骤放进各自的 `references/`（常见文件：`project-recovery.md`、`context-and-guidance.md`）。

当前 `src/core/config.ts` 的 `AI_TOOLS` 共暴露 **87 个公开 `--tools` 目标**，按 `skills@1.11.0` 的 `universal` 标志分为两类：

- **33 个通用目录工具（universal tools）**：
  - **项目级**：原生直读 `.agents/skills/`，无需额外建链——包括 `codex`（`$openspec-*` 调用）、`dsh`、`cline`、`zed`、`opencode`、`cursor`、`gemini`（内部映射 `skills` 的 `gemini-cli`）、`github-copilot`、`antigravity`、`antigravity-cli`、`amp`、`gsd`、`warp`、`veai`、`promptscript`（仅支持项目级，`globalSkillsDir: null`）以及兜底通用目标 `agents` 等。
  - **全局级**：绝大多数 universal 工具（含 Cursor、Gemini、GitHub Copilot、Codex、DSH、Cline、Zed 等）均**统一写入共享规范目录 `~/.agents/skills/`**；唯一使用专用全局目录的 universal 工具只有 `antigravity` 与 `antigravity-cli`（`~/.gemini/config/skills/`）。
- **54 个独立目录链接工具（`SKILL_LINKED_TOOL_IDS`）**：
  - 工具只读各自技能目录（如 Claude Code 读 `.claude/skills/`、Kiro 读 `.kiro/skills/`、Devin Desktop 读 `.devin/skills/`、Command Code 读 `.commandcode/skills/`、Code Studio 读 `.codestudio/skills/`、Grok Build 读 `.grok/skills/`）。
  - OpenSpec 仍在 `.agents/skills/`（或全局 `~/.agents/skills/`）写唯一真身，再在工具目录下创建指向真身的**相对符号链接**（Windows 项目级安装或文件系统不支持符号链接时退化为普通文件拷贝；唯一无 `globalSkillsDir` 的 skill-linked 工具是 `eve`，仅支持项目级并在 `agent/skills/` 写入剥离 `allowed-tools` 后的专用副本）。多工具实战配置详见 [02 · 多工具落地](02-起步-claude-code-codex-与-dsh-多工具落地.md)，命令与环境全表详见 [91 · 速查](91-附录-核心术语与命令技能速查.md)。

<details>
<summary>展开查看：底层落盘、自动持久化与 0.12+/1.x 兼容清理细节</summary>

- **`global` vs `project` 作用域**：新项目 `openspec init` 默认走 `global`（写 `~/.agents/skills/` + 各工具 `globalSkillsDir` 链接 + `~/.agents/.skill-lock.json` 或 `$XDG_STATE_HOME/skills/.skill-lock.json`）；加 `--scope project` 则写入仓库 `.agents/skills/`，在 `.agents/skills/.openspec-target` 按行记录已配置工具（带自有链接的工具标 `claude own-files`），并在真实规划仓（安装至少一个工具、非 pointer-only `integrationsOnly` 场景）**自动将 `skillsScope: project` 写入 `openspec/config.yaml`**。在全局作用域覆盖或删除已被手改的技能前，CLI 默认先确认（`--force` 覆盖），预演状态通过 `update --dry-run --json` 的 `globalSkills` 字段上报。
- **剥离易变头部（`stripVolatileFrontmatter`）**：写入磁盘的 `SKILL.md` 移除了 `generatedBy:` 版本号行，只要工作流正文没变，跨小版本 `openspec update` 不会制造无意义的 Git diff。
- **保留的 34 个命令适配器（`src/core/command-generation/adapters/`）与 0.12+ 历史指纹库**：命令生成逻辑已移除，但这 34 个适配器文件仍保留在源码中——配合覆盖 0.12 以来各发行版的历史指纹库，在 `openspec update` 时安全删除未改动的旧命令文件、保留用户手改文件（注：`dsh` 等未进 `LEGACY_TOOL_ROOTS` 的旧技能目录为直接清理，见 [02](02-起步-claude-code-codex-与-dsh-多工具落地.md)）。
- **结构化工具退役（`RETIRED_TOOLS`）与改名别名（`TOOL_ID_ALIASES`）**：无法加载 skills 的 `amazon-q` 已退役，`init --tools amazon-q` 直接报错并指引改用 `openspec init --tools kiro`；已更名的 `--tools windsurf` 则自动解析到 `devin`。

</details>

---

## 压缩结论：给人的三句话翻译

如果你不打算自己写宿主集成脚本，把整篇机器协议浓缩成这三句话就够了：

1. **宿主里的 `/openspec-*` 或 `$openspec-*` 只是技能壳**：真正的项目状态、绝对输出路径、模板与 `config.yaml` 规则，全靠 agent 在后台实时调用 `openspec status --json` 与 `openspec instructions --json` 拿到。
2. **JSON 契约把“猜路径、猜名字”变成了确定性字段**：写文件认准绝对路径 `resolvedOutputPath` / `existingOutputPaths`，改主 spec 认准 `planningHome.root` 与规范化 `requirements[].name`。
3. **OpenSpec 输出之所以比纯提示词稳得多**，是因为它把自由发挥的大模型关进了一个有 DAG 门控、有 `validate --strict` 校验闸门、有原子化 `archive` 合并的确定性状态机里。
