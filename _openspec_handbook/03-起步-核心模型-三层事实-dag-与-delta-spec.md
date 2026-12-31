# 03 · 起步：核心模型——三层事实、Artifact DAG 与 Delta Spec

> 这一篇解决的不是“怎么敲命令”或“怎么配工具”，而是把 OpenSpec 管理的底层数据模型一次串透：**`config.yaml` 管“项目怎么做”、`specs/` 管“系统现在会什么”、`changes/` 管“这次怎么改”**（适用 openspec 2.5.0）。

---

## 一、先抓住主轴：三层纯文本事实模型

很多人用 OpenSpec 会乱，不是文档不够，而是把三类不同生命周期的信息混在了一起。先看这张全景图：

![OpenSpec 三层事实模型与归档收敛路径](figures/03-three-layer-model.svg)

**OpenSpec 的本质不是“让 AI 生成几份规划文档”，而是围绕项目长期约束与正式 spec 基线，以纯文本文件管理一次次增量 `change`。**

| 层 | 位置 | 管什么 | 有效期判据 |
|---|---|---|---|
| **Layer 1 · 长期约束层** | `openspec/config.yaml` | 项目长期工程纪律、工作流提示与检查点 | **跨所有 change 长期成立** |
| **Layer 2 · 行为基线层** | `openspec/specs/` | 系统当前已经正式承诺的行为合同 | **系统现在的正式真相** |
| **Layer 3 · 增量工作区** | `openspec/changes/` | 单次改动的工作包（规划、增量、任务与历史） | **仅针对这一次改动** |

放错层通常不会立刻报错，但会持续付代价：把长期底线写进某条 change 的 `proposal.md`，下一条 change 就彻底丢失；把单次权衡写进 `config.yaml`，每次请求都会反复注入噪音。完整的 7 槽位约束归位决策树见 [20 · 架构边界与约束归位](20-定制-架构边界与约束归位.md)。

### Layer 1 速览：`config.yaml` 如何主动影响每一次推理

三层里只有 `openspec/config.yaml` 会被 CLI **主动注入**到每一次 agent 推理请求中。入门阶段只需先认识最常用的两个字段（完整 10 顶层字段归位见 [20 · 架构边界与约束归位](20-定制-架构边界与约束归位.md)，强配置写法见 [21 · `config.yaml` 高杠杆写作指南](21-定制-config-yaml-高杠杆写作指南.md)）：

```yaml
schema: spec-driven

context: |
  Project: BuildFlow（工程项目报验与审批平台）
  Quality priorities:
  - 审批决策与权限边界的正确性高于开发速度
  - 关键审批动作必须可审计、可追溯

rules:
  specs:
    - 涉及路径的 requirement 必须写跨平台行为
  tasks:
    - 涉及审批状态转换的 change 必须包含权限回归验证任务
```

- **`context`**：读代码推断不出来的项目背景与质量重心，注入每个 artifact 指令以及 `create` / `apply` / `archive` 操作指令；有 **50 KB 硬上限**，超限整段丢弃而非截断。
- **`rules`**：按 artifact ID（`proposal` / `specs` / `design` / `tasks`）分槽注入，`proposal` 拿不到 `specs` 的规则。
- **与 `schema` 的边界**：`config.yaml` 改的是**提示层**（告诉 agent 怎么写、在哪些检查点提醒），`schema` 改的是**结构层**（有哪些文件、谁依赖谁，详见 [23 · 自定义 Schema](23-定制-自定义-schema-改造工作流骨架.md)）。

---

## 二、Layer 2：`specs/` 与 Capability 行为合同切片

`openspec/specs/` 是项目的**正式行为基线（Source of Truth）**。它不是一整份巨无霸说明书，而是按 **`capability`（能力）** 切分出来的独立行为合同：

```text
openspec/specs/
├── identity/
│   ├── login/spec.md             ← capability ID = identity/login
│   └── session/spec.md           ← capability ID = identity/session
├── inspection/reports/spec.md    ← capability ID = inspection/reports
└── task-tracking/spec.md         ← capability ID = task-tracking
```

三条关于 `specs/` 的核心事实，一次记清：

1. **完整相对路径就是 capability 身份**：OpenSpec 递归发现任意深度的 `spec.md`，`proposal`、delta spec、`show`、`validate` 与 `archive` 全部靠完整相对路径精准寻址。中间目录（如 `identity/`）只是帮助导航的 **domain**，不是父合同，不发生继承，也**不会替 agent 自动检索当前相关的 specs**（按需发现协议见 [33](33-治理-硬软能力边界与长期防漂移.md)）。
2. **按行为合同切片，而非按代码目录切片**：一个好 capability 应能**独立说明用途、独立承受行为变化、独立用 scenarios 验证**；不要机械照搬 `src/` 目录、数据库表或页面路由：

| 信号 | 应该怎么决定 |
|---|---|
| 新行为能被现有 requirement 自然表达 | 修改已有 capability，绝不造近义目录 |
| 有独立调用方合同、独立 scenarios 与独立演进节奏 | 新建 capability，并写清 ≥50 字符的 `## Purpose` |
| 两组 requirement 总是同改、同测、无法分开理解 | 留在同一 capability，别为树形美观而硬拆 |

3. **`specs/` 是长出来的，不是预先手写的**：`openspec init` 后它为空，每完成并归档一条 change，delta spec 就按相同相对路径自动合并进 `openspec/specs/<capability-path>/spec.md`。长期防漂移与 capability 重基线见 [33 · 治理边界与长期防漂移](33-治理-硬软能力边界与长期防漂移.md)。

---

## 三、Layer 3：`changes/`、`.openspec.yaml` 与 Artifact DAG

`openspec/changes/<name>/` 是针对当前基线的一次隔离增量工作包。除了四份核心规划文件，每个 change 根目录都有一份元数据文件 **`.openspec.yaml`**（通常由 CLI 自动生成）：

- 默认只含 `schema: spec-driven`（若项目使用跨仓复用的配置包 **preset**，详见 [20](20-定制-架构边界与约束归位.md) 与 [32](32-规模化-多仓协作-store-presets-与并行-checkout.md)，则只写 `preset: <name>`；`.openspec.yaml` 至少必填其一，若两键同时存在则 `preset` 优先并忽略 `schema`，而 CLI 建单参数 `--schema` 与 `--preset` 严格互斥）。
- **纯内部重构 / 工具 / 文档改动且无外部可观察行为变化**时，可显式声明 `skip_specs: true`（此时该 change 下不得存在任何 delta spec 文件），让状态机明确标记 `specs` 为 `skipped`，避免为了过校验而硬编虚假 requirement。
- **彻底下线某个 capability**（`REMOVED` 移除其最后一条 requirement）时，须显式声明 `retire_capabilities: true` 才会授权删除对应主 spec 文件（完整 8 键白名单与 `x-*` 自定义扩展键见 [20](20-定制-架构边界与约束归位.md)）。

### 四类 Artifact 是 DAG，而不是单向直线

默认 `spec-driven` schema 的四类 artifact 依赖关系是一个**有向无环图（DAG）**：

```mermaid
graph LR
    P["proposal（为什么改 & 边界）"] --> S["specs（行为增量合同）"]
    P --> D["design（技术架构与权衡）"]
    S --> T["tasks（可验证施工清单）"]
    D --> T
    T --> A["apply（代码实现）"]
```

两个关键结构事实：
- **`design` 只依赖 `proposal`，不依赖 `specs`**——两者互为兄弟、可并行撰写并相互对照校验；两者齐备后共同解锁 `tasks`。
- **为什么拆成 4 份独立文件而不是合在一篇？** 关注点分离才能分开审查、独立修订：评审产品边界只盯 `proposal`，验收行为契约只盯 `specs`，拍板技术折中只盯 `design`，跟踪实现进度只看 `tasks`。

---

## 四、Delta Spec：OpenSpec 最核心的增量契约

如果没有 **delta spec（增量 spec）**，OpenSpec 只是一套普通规划模板。真正让它适配老项目与多人并行的关键，是它要求每次 change 只精确表达“**这次改了哪里**”，绝不整份重写整个系统规格。

```text
  整份重写                           Delta Spec（增量变更单）
  ─────────                          ────────────────────────
  重写 20 个模块的完整文档              只写本次改动的 1 个 capability
    → 审查者被迫肉眼 diff 几百行         → 审查者一眼锁定精确增删改
    → 两人同时开发必然整文件打架          → 不同 capability 各走各的 spec.md
```

delta spec 位于 `openspec/changes/<name>/specs/<capability-path>/spec.md`，通过四个标准增量段表达变化：

```markdown
## ADDED Requirements       ← 新增一条 requirement
## MODIFIED Requirements    ← 整块替换主 spec 中同名 requirement
## REMOVED Requirements     ← 移除旧 requirement（须写明 Reason 与 Migration）
## RENAMED Requirements     ← 改名用 FROM/TO（注：只有 requirement 支持 rename，capability 没有）
```

### BuildFlow 真实对照：给施工巡检报告新增 CSV 导出

以 BuildFlow 工程管理系统为例——`inspection/reports` 已支持 PDF 与 XLSX 导出，现需新增 CSV 格式。不用重写整份 20 个模块的文档，也不随手造一个近义 `export` capability，只需在已有 capability 路径下写一份聚焦的 delta spec：

```markdown
<!-- openspec/changes/add-report-csv-export/specs/inspection/reports/spec.md -->
# Spec Delta: 施工巡检报告导出

## MODIFIED Requirements

### Requirement: Supported Export Formats
系统 SHALL 允许有权限的项目成员将施工巡检报告导出为 PDF、XLSX 和 CSV 三种格式。

#### Scenario: 导出为 PDF 或 XLSX
- **WHEN** 有权限的项目成员选择 PDF 或 XLSX 格式导出施工巡检报告
- **THEN** 系统生成所选格式的可下载文件

#### Scenario: 导出为 CSV 供甲方审阅
- **WHEN** 有权限的项目成员选择 CSV 格式导出施工巡检报告
- **THEN** 系统返回与当前筛选条件一致的 CSV 文件

## ADDED Requirements

### Requirement: CSV Export Format
系统 SHALL 以首行列标题、UTF-8 编码以及 `YYYY-MM-DD` 日期格式生成施工巡检报告 CSV 文件。

#### Scenario: CSV 表头与日期编码
- **WHEN** 系统生成施工巡检报告 CSV 导出文件
- **THEN** 第一行为列标题，全文使用 UTF-8 编码且所有日期字段格式为 `YYYY-MM-DD`
```

写 delta spec 务必守住三条硬契约：
1. **文件路径必须带 capability 目录**：必须是 `specs/<capability-path>/spec.md`，不能直接平铺成 `specs/reports.md`。
2. **`MODIFIED` 是整块替换**：必须写出完整正文并**保留主 spec 中所有仍然成立的旧 `#### Scenario:`**，否则 `validate` 与 `archive` 都会因 scenario 丢失直接拒绝合并。
3. **`## Purpose` 按新旧区分**：修改已有 capability 不写 `## Purpose`（沿用主 spec）；**新建 capability** 必须写明不少于 50 字符的 `## Purpose`，归档生成新主 spec 时会自动带入，不留 `TBD` 占位符。

---

## 五、归档收敛与四组必分边界

运行 `/openspec-archive-change` 并选择同步时，agent 自动完成三步闭环：① 内联执行 `openspec-sync-specs`，按相同相对路径将 delta 语义合并进 `openspec/specs/`；② 运行 `openspec validate --specs` 确认主 spec 结构合规；③ 将整个 change 目录移入 `openspec/changes/archive/YYYY-MM-DD-<name>/` 封存。（终端 CLI `openspec archive` 的确定性合并处于维护模式，AI 协作场景请优先走技能路径；若两份并发 change 修改了同一 requirement 导致基线失配，OpenSpec 会中止归档而非写入 Git 冲突标记，重基线方法见 [30 · 团队协作与 Git 工作流](30-规模化-团队协作与-git-工作流.md)。）

最后用一张速记表，把日常最容易混为一谈的**四组边界**彻底钉死：

| 容易混淆的一对 | 左边是什么 | 右边是什么 |
|---|---|---|
| **主 `specs/` vs change 里的 `specs/`** | 系统当前正式行为真相 | 本次待施加的 delta 增量 |
| **artifact vs workflow** | 落盘的文件产物类型（`proposal`/`specs`/`design`/`tasks`） | 宿主里触发的动作技能（`propose`/`update`/`apply`/`archive`） |
| **change vs task** | 一次完整增量的独立工作包 | `tasks.md` 里的单条实施勾选项 |
| **`openspec/` vs skills 目录** | 永远入 Git 的项目事实层 | 可随时重建的宿主入口层（默认全局 `~/.agents/skills/`） |

---

## 压缩结论

1. **三层各司其职**：`config.yaml` 管项目长期约束（怎么做），`specs/` 管当前正式行为基线（现在会什么），`changes/` 管单次增量工作包（这次怎么改）。
2. **`capability` 靠完整相对路径寻址**：支持浅层嵌套（如 `identity/session`），domain 只导航不继承；按可独立验证的行为合同切分，而非按源码文件夹切分。
3. **Artifact 四件套是 DAG**：`specs` 与 `design` 互为兄弟都只依赖 `proposal`，齐备后共同解锁 `tasks`；纯内部重构无行为变化用 `.openspec.yaml` 的 `skip_specs: true` 诚实标注。
4. **Delta Spec 是精准变更单**：用 `ADDED` / `MODIFIED` / `REMOVED` / `RENAMED` 描述增量，其中 `MODIFIED` 整块替换必须保留既有全部 `#### Scenario:`。
5. **归档自动收敛回基线**：正常结案走 `/openspec-archive-change` 自动语义合并 + `validate --specs` + 移档留痕，保持 `openspec/specs/` 与真实系统持续一致。
