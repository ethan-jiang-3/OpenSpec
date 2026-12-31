# 23 · 定制：自定义 Schema——改造工作流骨架

> 定制阶梯 **Level 3**：**`config.yaml` 在已有骨架上加提示与挂钩子，自定义 schema 换掉骨架本身；只有在 artifact 种类、DAG 依赖、template 或 apply gate 确实需要改变时，才升级自定义 schema。** 本篇默认你已理解架构边界（[20](20-定制-架构边界与约束归位.md)）、`config.yaml`（[21](21-定制-config-yaml-高杠杆写作指南.md)）与工作流钩子（[22](22-定制-工作流钩子与扩展注入.md)）（适用 openspec 2.5.0）。

---

## 一、一句话钉死：config 改什么，schema 改什么

先分清三种“不够用”：`apply`/`archive` 需要短稳定提醒 → `operations.*.guidance`；需要在 `create`/`apply`/`archive` 前后插审查或检查点 → `lifecycle:`；**只有想改变 artifact 种类、DAG 依赖、输出 template 或 `apply` 入口门控时，才升级自定义 schema**。

| `config.yaml` 能做的 | 只有 `schema` 能做的 |
|---|---|
| `context`、`rules.<artifact>`、`operations.*.guidance` | 增删、重命名 artifact 与调整 `instruction` |
| `lifecycle:`（6 内置点 + `custom.*` 挂接 `suggest`/`auto` 动作） | 替换 artifact 输出模板（`template`） |
| 指定项目默认使用的 `schema` | 重画 artifact DAG 依赖与 `apply.requires` / `tracks` |

**`lifecycle:` 与自定义 schema 双向配合**：只想加审查检查点时写 `lifecycle:` 可避免 fork schema；当你真的写了自定义 schema 时，也可在 `instruction` 中指引 agent 查询 **`openspec lifecycle actions --at custom.<hook> --json`**，把「通用骨架（schema）」与「项目动作（lifecycle）」彻底解耦。

---

## 二、四档升级路径：从“勉强用”到“自己造”

大多数团队停在档位 1（只配 `config.yaml`）就够了。先看清 Schema 升级四档（档位 1–4，对应本书定制阶梯 L1→L3 的内部细分）与三层解析优先级：

![自定义 Schema 四档升级路径与三层解析优先级](figures/23-schema-escalation-and-resolution.svg)

| 升级档位 | 触发信号 | 做法 | 关键提醒 |
|---|---|---|---|
| **档位 1 · 只写 `config.yaml`** | 默认四件套流程够用，只需补领域纪律或检查点 | 写 `rules` / `operations` / `lifecycle` | 改不了模板章节或 DAG 依赖 |
| **档位 2 · Fork 换内容** | 四动词流程对，但填空内容完全不同（如 AI Agent 开发写 Skill/Tool/Eval、固件写寄存器/功耗） | `openspec schema fork spec-driven <name>`，仅改 `instruction` 与 `template` | **保留 artifact 命名不变**，零学习成本；注意 **fork 会冻结 instruction 且不再触发内置 `spec-driven` 的任务编号校验**，升级 CLI 后须保留每条 task 内嵌 verification 契约（checkbox 计数仅 `[x]`/`[X]` 含 `- [ x]` 算完成，`- [~]`/`- [-]`/`- []`/`- [1]`/`- [?]` 算未完成，`- [WIP]` 多字符静默忽略；**注意围栏代码块与 HTML 注释内的 `- [ ]` 也会被计入未完成任务！**） |
| **档位 3 · Fork 改结构** | 四件套多了或少了（如纯 PRD 需求工程去掉 `design`、加厚 `proposal`；或前置 `direction.md` 硬节点） | Fork 后增删 artifact、重写 `requires` DAG | `id` 唯一、无环、`template` 对应真实文件；**走内置 sync/archive 时务必保留 `id: specs`** |
| **档位 4 · 从头定义 DAG** | 流程与 `spec-driven` 彻底无关（如内容生产大纲→素材→初稿→审校，或多方合规审批） | `openspec schema init` 起脚手架或手写目录 | 代价最高：团队需学习新 artifact 名，先确认档位 2/3 真不够再用 |

---

## 三、三种创建方式与 `schema.yaml` 解剖

| 方式 | 命令 | 特点 |
|---|---|---|
| **Fork（推荐）** | `openspec schema fork spec-driven my-custom` | 生成 `openspec/schemas/my-custom/`，**原地保留原 YAML 注释、block-scalar 风格与键序** |
| **Init（起脚手架）** | `openspec schema init my-wf --artifacts proposal,tasks --no-default` | 传入 `--artifacts` / `--description` / `--json` 自动走非交互模式（无 `--no-interactive` 选项）；非交互未传 `--artifacts` 默认生成全部 4 预设（`proposal→specs→design→tasks`）；`--artifacts` 仅认这 4 个预设名，自定义 ID 需再编辑；`--default` 自动写 `config.yaml` 的 `schema:` 且失败回滚 |
| **手写** | 创建 `openspec/schemas/<name>/{schema.yaml,templates/*}` | 完全掌控，写完必跑 `openspec schema validate <name> --verbose` |

### `schema.yaml` 核心结构（3-artifact 示例）

```yaml
name: my-workflow
version: 1
description: 一句话说清楚这个工作流干什么

artifacts:
  - id: proposal
    generates: proposal.md      # 支持 glob（specs/**/*.md）与 brace expansion
    description: 这个 artifact 产出什么
    template: proposal.md       # 必须对应 templates/ 下真实文件
    instruction: |
      写清楚生成规则与关键原则。
    requires: []                # DAG 起点

  - id: specs
    generates: "specs/**/*.md"
    description: 行为或需求契约
    template: spec.md
    instruction: |
      定义行为增量或需求契约。
    requires: [proposal]

  - id: tasks
    generates: tasks.md
    description: 带验收条件的实施清单
    template: tasks.md
    instruction: |
      每条 `- [ ]` 写明验证方式。
    requires: [proposal, specs]

apply:
  requires: [specs, tasks]      # 进入 apply 所需就绪 artifact
  tracks: tasks.md              # 进度追踪文件（强烈推荐 tasks.md）
  instruction: |                # 保持简短：只写执行循环与 done 标准
    1) read inputs before editing
    2) complete tasks in order, mark [x] as you go
    3) stop and ask when stakeholder input is required
```

### 字段硬约束速查

- **`artifacts`**：至少 1 个、**最多 1000 个**；**列表顺序有语义**——多个 artifact 并行 `ready` 时，排前面的优先出现在 `nextSteps`。
- **`artifacts[].generates`**：路径限制在 change 目录内；glob 预算为 **brace/括号嵌套 ≤16 层、展开 ≤1024 个模式**，超限在匹配前直接报错。
- **`artifacts[].description`**：每条 artifact 必填（顶层 `description` 可选）。
- **`apply.requires`**：若声明 `apply` 段则必填且至少含一个本 schema 已声明的 ID；`apply.tracks` 若不与某个 `artifacts[].generates` 字面相等，`schema validate` 会告警。

---

## 四、部署解析、多仓分发与运行时协作边界

### 三层本地名称解析 + Preset 多仓分发

按名称查找 schema 时，CLI 严格按三层覆盖（用 `openspec schema which <name>` 查命中路径）：
1. **`project`（推荐）**：`<projectRoot>/openspec/schemas/<name>/`（随 Git 提交，全员一致）；
2. **`user`**：`$XDG_DATA_HOME/openspec/schemas/<name>/`（默认 macOS/Linux `~/.local/share/openspec/schemas/`，Windows `%LOCALAPPDATA%\openspec\schemas\`——**绝不是 `~/.openspec/schemas/`**）；
3. **`package`**：上游内置只读基线（如 `spec-driven`，切勿改 `node_modules`）。

> **跨 10+ 仓库分发自定义 schema？** 放进 **preset collection**（[32 · 多仓协作](32-规模化-多仓协作-store-presets-与并行-checkout.md)），绑定 preset 的 change 直接从 collection 的 `schemas/<name>/` 按 Git commit SHA 钉死加载，绕过本地名称查找。

启用自定义 schema 的两种方式（改完 `schema.yaml` **即时生效**，无需重建已有 change；随时跑 `openspec instructions <artifact> --change <name> --json` 调试最终 prompt）：

```bash
openspec new change my-change --schema my-custom     # 单次使用自定义 schema
# 或在 openspec/config.yaml 写入一行设为项目默认：schema: my-custom
```

### 与内置工作流的四条关键联动规则

1. **无 `specs/` 产物的 schema 自动写 `skip_specs: true`**：`new change` 检测到没有任何 `generates` 以 `specs/` 开头时，自动在 `.openspec.yaml` 写入 `skip_specs: true`，免误报缺 delta。
2. **`/openspec-verify-change` 动态适配维度**：按 `outputPath` 是否以 `specs/` 开头、`instructions apply` 任务字段与 `design.md` 动态发现检查项，缺失维度标 `Not applicable`。
3. **`/openspec-explore` 具备自定义 schema 感知**：读取 `status --json` 的 `artifactPaths`，capture 时只写入当前 schema 真实定义的 artifact。
4. **使用 delta spec 时务必保留 `id: specs`**：内置 `openspec-sync-specs` 与 `openspec-archive-change` 直接读取 **`artifactPaths.specs.existingOutputPaths`**，重命名为 `requirements` 或 `prd` 会导致无法发现 delta spec。

---

## 五、6 条核心避坑清单

1. **`apply.tracks` 的两层查找机制（强烈推荐沿用 `tasks.md`）**：
   - `instructions apply` 直接按 glob 读 `apply.tracks`（未配置时标 `taskTrackingConfigured: false`）；
   - 而 `list` / `archive` / `validate --archived` 走条件分支（`status` 不读任务进度）——**声明了 `apply.tracks` 时仅做精确相等查找 `artifact.generates === apply.tracks`，未命中直接退回顶层字面 `tasks.md`（不会再找 `id === 'tasks'`）**；**仅当省略 `apply.tracks` 时**才查找 `id === 'tasks'`，若均缺失仍会退回顶层字面 `tasks.md`。自定路径如 `checklist.md` 时务必保证 `generates` 字面完全一致。
2. **改了 artifact ID 必须同步改 `config.yaml` 的 `rules` key（静默失效大坑！）**：CLI 对 `rules` key 合法性校验取的是**全部已安装 schema（恒含内置 `spec-driven`）+ 已 link preset 的 artifact ID 并集**。因此如果你在 fork 里把 `design` 改名为 `architecture`，留在 `config.yaml` 里的 `rules.design` **不会报任何告警**，只会静默永久不注入！务必跑 `openspec instructions architecture --change <name> --json` 实测确认命中。
3. **每次改完先跑 `openspec schema validate <name> --verbose`**：常见报错速查——`Duplicate artifact ID`（重名 ID）、`Invalid dependency / apply.requires reference`（引用了不存在 ID）、`Cyclic dependency detected`（依赖成环）、`Template file ... not found`（`templates/` 缺文件）。
4. **切勿直接修改内置 `spec-driven`**：升级即覆盖，一律走 `fork`。
5. **能沿用 `proposal`/`specs`/`design`/`tasks` 命名就绝不另造新词**：守护团队已有心智模型。
6. **`apply.instruction` 保持简短**：只写该 schema 特有的执行循环与 done 标准，别把 80 行沟通说教和通用审查教科书塞进 YAML。

---

## 压缩结论

1. **换骨架才升级 Schema**：能用 `rules` / `operations` / `lifecycle:` 解决的留在 `config.yaml`；增删 artifact、改 DAG 或模板再走自定义 schema（且可配合 `custom.*` 钩子解耦项目动作）。
2. **按四级递进稳步升级**：`config` 规则 → `fork` 换内容 → `fork` 增删 artifact → 从头定义 DAG；fork 优先且保留原 YAML 格式，注意升级 CLI 后同步关注 fork 冻结的 instruction。
3. **守住两条运行时铁律**：使用 delta spec 并走内置 sync/archive 时**务必保留 `id: specs`**；`apply.tracks` 若改名须与 `generates` 字面相等（否则强烈建议保留 `tasks.md`）。
4. **三层解析 + Preset 跨仓分发**：单仓放 `openspec/schemas/` 随 Git 提交，多仓放进 preset collection 钉死 commit SHA；每次改动必过 `openspec schema validate --verbose` 与 `instructions --json` 验效。
