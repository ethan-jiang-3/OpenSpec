# 12 · 实战：变道修订——修改 Artifacts 与在途收敛

> 这一篇解决真实项目里最常见的一组“变了怎么办”难题：**活跃 change 的 artifacts 该怎么安全修改？做到一半方向变了是改现有 change 还是重开？change 挂多了、方向晃过之后怎么把在途烂账收干净？**（适用 openspec 2.5.0）

**OpenSpec 采用弱约束的活文档设计：活跃 artifacts 归你所有，小改动直接手改、实质改动用 `/openspec-update-change` 联动自洽、方向彻底变化就果断归档重开——绝不留“既不改也不归档”的僵尸 change 污染上下文。**

---

## 一、单条 Change 变道判定：改现有 Change，还是归档重开？

遇到需求调整或方案反咬，动笔前先分清两种“变了”：

| 变的是什么 | 正确动作 |
|---|---|
| **同一件事的细化**——范围收窄、边界补全、实现方案调整（如同步导出改为异步流式） | **改现有 change**（进入第二节四条修改路径） |
| **意图根本变了**——原问题不再成立，或范围裂变成另一件事 | **归档旧 change（选 `Archive without syncing`），另开新 change** |

拿不准时用三个快问拍板：
1. **原始业务意图还是同一件事吗？** 是 → 改现有的。
2. **已有 artifacts 能复用超过一半吗？** 能 → 改现有的。
3. **旧 change 的已完成部分能否独立收口？** 能 → 先同步归档旧的，再另开新 change 推进增量。

不要把彻底转向的新需求硬塞进原 change——这会让四份文档前后自相矛盾，而机器校验**不会**替你发现跨文档语义打架（治理边界见 [33](33-治理-硬软能力边界与长期防漂移.md)）。

---

## 二、修改活跃 Artifacts 的四条路径与 `/openspec-update-change` 主路径

确认“改现有 change”后，按改动影响面选一条最省摩擦的路径：

![修改 Artifacts 的四条路径决策树](figures/12-artifact-editing-decision-tree.svg)

| 路径 | 适用场景 | 优点与注意事项 |
|---|---|---|
| **路径 1 · 直接手改** | 细小措辞、补 `Out of Scope`、勾选或微调单条 task | 最快、零模型开销；一旦波及其他文件立刻转路径 2 |
| **路径 2 · `/openspec-update-change`（推荐主路径）** | 范围、行为或技术方案变动，需跨 `proposal`/`specs`/`design`/`tasks` 保持自洽 | 先出联动修订草案**等你确认后落盘**，只改 planning artifacts、不改业务代码 |
| **路径 3 · 对话定向改单文件** | 明确只改某份文件（如给单个 spec 补 3 个边界 scenarios） | 限制改动面；落盘后人工核对 diff 防跨文件失洽 |
| **路径 4 · 删单档重生成 / 废弃重开** | 单份文件严重损坏，或整个方向推翻 | 单档重生成见下方命令；废弃旧 change 必选 `Archive without syncing` |

### 单文件删除重生成（唯一标准命令）

如果只有某一份文件写坏、其余 artifacts 仍完好，无需废弃整条 change：

```bash
rm openspec/changes/add-task-csv-export/proposal.md
```

- **`core` profile（默认）**：运行 `openspec instructions proposal --change add-task-csv-export --json`，让 AI 按最新模板重写；
- **`custom` profile（已开 `continue`）**：直接运行 `/openspec-continue-change`，按 DAG 自动补齐缺失文件。

### 主路径 `/openspec-update-change` 的两条关键边界

- **做联动修订，不替未创建文件补档**：`explore` 查出文档打架、`apply` 中途方案反咬、或想做一次全盘一致性体检（coherence review），都用 `/openspec-update-change`；但若要创建尚未存在的 `ready`/`blocked` artifact，应走 `openspec instructions <id>` 或 `/openspec-continue-change`。
- **`specs/` glob 缺文件的双护栏**：由于 `specs` 输出路径是通配符模式（glob：`specs/**/*.md`），修改已有 delta 只编辑 CLI 返回的已有文件列表 `existingOutputPaths`；只有在“已有部分 spec 文件、且新加 capability 缺对应 `spec.md`”这一例外场景下，`/openspec-update-change` 才允许新建文件，并强制执行两道护栏——① 起草前查 `instructions` 确认未 `skipped` 且上游依赖完整；② 经你确认后落盘前二次刷新 `status`/`instructions`，校验目标路径解析符号链接后严格落在当前 change 目录（`changeRoot`）内，且仅在目标不存在时新建（fail-if-exists），绝不静默覆盖既有文件（完整 JSON 字段定义见 [90](90-附录-给机器看的-agent-协议.md)）。

---

## 三、逐类 Artifact 安全修改指南

### 1. 修改 `proposal.md`

守住 `## Why`、`## What Changes`、`## Capabilities`、`## Impact` 四大段落，并用具体的 `## Out of Scope` 控蔓延：
- **增删 `## Capabilities`**：每个列出的 capability path 都对应一份 `specs/<path>/spec.md`，增删后务必用 `/openspec-update-change` 联动补删对应 delta spec 与 `tasks.md`。
- **中途遇到旁支需求（如顺便加带签章 PDF）**：不要撑爆 `What Changes`，另开 `/openspec-propose add-signed-task-pdf-export`。
- **技术路线转向（如 10k+ 任务改异步导出）**：在 `proposal.md` 简要记录 `## Approach` 转向原因，并立刻联动更新 `design.md` 与 `tasks.md`。

### 2. 修改 `specs/`（Delta Spec 契约与 Capability 退役）

改 spec 前先用 `openspec list --specs --json`、`openspec show <path> --type spec --json --requirements` 与按需单条直取 `openspec show <path> --type spec --json --requirement <n>` 核准真实 path 与 requirement 标题：

- **严守四类操作标题**：仅允许 `## ADDED` / `## MODIFIED` / `## REMOVED` / `## RENAMED Requirements`。自造 `## DEPRECATED Requirements`、`## Add Requirements` 这类类操作标题属于 **ERROR**（`validate` 与 `archive` 直接拒收）；若是 `## Notes` / `## Behavior` 等普通散文段下孤立的 `### Requirement:` 则报 WARNING（`--strict` 失败）；已有 capability 的 delta 勿写 `## Purpose`（与主 spec 不同时会被忽略并发出告警）。
- **Scenario 完整性与长度门禁**：每条 `#### Scenario:` 必须同时含触发步（`WHEN`/`GIVEN`）与结果步（`THEN`），缺任一为 WARNING（`--strict` 失败）；`ADDED` 正文超 500 字符，或 `MODIFIED` 正文超 500 字符且比主 spec 基线更长同样报 WARNING；`validate --strict` 豁免 delta 顶部合法的元数据头（YAML frontmatter），但 CLI `openspec archive` 仍会提示该头部保留在 change 中、不会带入主 spec（校验分档全表见 [33](33-治理-硬软能力边界与长期防漂移.md)）。
- **Capability 退役（`retire_capabilities: true` 三分支排查）**：当 `REMOVED` 移除某主 spec 最后一条 requirement 时：
  1. 主 spec 仅剩标准 `## Purpose` / 空壳且未授权 → 在合法 `.openspec.yaml` 中加入 `retire_capabilities: true`；
  2. 主 spec 仍残留 `## Notes`、孤立段落或非标准章节等**未归属内容** → 归档列出前 3 条阻断行并**直接阻断**（强加 `retire_capabilities: true` 也不会放行）。必须打开 **主 spec**（`openspec/specs/<path>/spec.md`）将有效内容迁入 `## Purpose` 或正式 requirement、经评审清理杂项后再重跑归档；
  3. 已写 `retire_capabilities: true`，但 `.openspec.yaml` 自身校验失败（坏 YAML、非法 `schema`、或写成非布尔值如 `"yes"`）→ 退役读取器按严模式（fail-closed，遇错即拒、绝不静默放行）直接拒绝删除文件并报告元数据错误，须先修好 `.openspec.yaml`。

### 3. 修改 `design.md`、`tasks.md` 与 `.openspec.yaml`

- **`design.md`**：记录代码现实反咬后的新决策与权衡（如列表分页 `LIMIT 20` 改为导出独立流式游标）。
- **`tasks.md`**：注意**缩进子任务 `  - [ ] 1.1.1` 同样计入完成进度**；每条实现任务同行写明 `— verify: <验证方式>`（把归档后才能做的观察/清理列进末尾 `## Workflow follow-up` 普通列表）：
  ```markdown
  <!-- ❌ 只可追踪，不可验证 -->
  - [ ] 1.1 Implement CSV export
  <!-- ✅ 同行内嵌验证契约 -->
  - [ ] 1.1 Implement filtered CSV export — verify: API integration test returns only matching rows
  ```
- **`.openspec.yaml`**：官方白名单共 **8 键**（`schema`、`preset` 至少必填其一——用 preset 时只写 `preset:` 不写 `schema:`，若两键并存则 `preset` 优先并忽略 `schema`；CLI 建单参数 `--schema` 与 `--preset` 严格互斥；其余键为 `created`、`goal`、`affected_areas`、`initiative`、`skip_specs`、`retire_capabilities`）；自定义追踪字段必须使用**小写 `x-`** 开头且紧跟非空白字符（如 `x-tracker: BF-412`；大写 `X-Tracker` 会导致 `validate --strict` 失败）。

### 4. 改后验证闭环（含 `config.yaml` 速查）

```bash
# 修改 change artifacts 后必跑两步
openspec status --change add-task-csv-export --json
openspec validate add-task-csv-export --type change --strict
```

如果中途顺手改了项目级 **`openspec/config.yaml`**，记住 `context` / `rules` / `operations` / `lifecycle` 实时对所有现存活跃 change 生效，只有 `schema:` / 默认 `presets:` 首项仅锁定新建 change（`rules:` 含 `": "` 引号坑与完整验证闭环详见 [21](21-定制-config-yaml-高杠杆写作指南.md)）；改后先跑 `openspec validate --all` 查 YAML 语法与 `lifecycle:`，再跑 `openspec instructions <artifact> --change <name> --json` 核查 `stderr` 是否有字段级丢弃告警（`validate --all` 不会抓合法 YAML 下的 `rules` 字段丢弃）。

---

## 四、多条 Change 积压清盘：三步姿势与在途四处置

只跟一条 change 时几乎无需治理；但**同时挂着五六条 change、方向又来回晃过**时，项目会悄悄欠下四笔账，而且**机器一笔都不会主动提醒你**：

| 现象 | 欠下的账 | 放任不管的后果 |
|---|---|---|
| 一堆 change 挂在 `changes/` 没人推进 | **没收敛** | agent 误以为有一堆并行方向，被假信号带偏 |
| `specs/` 留着早已废弃的 capability | **没打扫** | 过期基线持续污染搜索与评审判断 |
| 多条 change 同改一个 capability 却互不通气 | **没治理** | 后归档方撞上新基线直接合并失败 |
| 每次都要口头跟 agent 重讲“那个早废了” | **没对齐** | 失去单一事实源，团队协作退回口头传话 |

![Actions, not phases：Change 往返状态环 · 方向变更四处置与三步姿势](figures/12-in-flight-change-dispositions.svg)

面对积压与方向晃动，按固定顺序走三步（**绝不要颠倒顺序**——在途没清干净时立规矩，规矩也落不了地）：

1. **姿势一 · 收敛（清在途）**：跑 `openspec list` 或问 `/openspec 现在进展到哪了？`，对每条活跃 change 逐一追问“还在做吗？”。
2. **姿势二 · 打扫（清过期）**：
   - 方向已废的 change → 运行 `/openspec-archive-change` 时**必须选 `Archive without syncing`**（CLI 用 `--skip-specs`），留存历史但绝不污染主 `specs/`；
   - 不再成立的 capability → 走正规通道 **`retire_capabilities: true`** 下线；
   - 纯重构/文档改动 → 诚实标注 **`skip_specs: true`**，绝不为过校验硬编假 requirement。
3. **姿势三 · 治理（立规矩）**：把反复重讲的纪律沉淀进 `openspec/config.yaml`（[21](21-定制-config-yaml-高杠杆写作指南.md)）、在关键节点挂 `lifecycle:` 检查点（[22](22-定制-工作流钩子与扩展注入.md)），必要时用自定义 schema 加硬前置 `direction`（[23](23-定制-自定义-schema-改造工作流骨架.md) / [33](33-治理-硬软能力边界与长期防漂移.md)）。

### 在途 Change 四选一（严禁第五种悬空状态）

| 处置 | 何时选用 | 动作 |
|---|---|---|
| **① 继续** | 新方向未影响本 change 边界与行为合同 | 原样推进 `apply` 并正常同步归档 |
| **② 改** | 还是同一件事，只需按新方向收窄或调整方案 | 走 `/openspec-update-change` 联动修订并 `validate --strict` |
| **③ 归档** | 已独立完成，或方向已作废 | 完成则 `Sync now`；**作废必选 `Archive without syncing`** |
| **④ 重开** | 意图彻底推翻、重叠不足一半 | 无同步归档旧 change，另开干净新 change |

**绝不留第五种状态——既不改也不归档、让过期 change 长期悬空在 `changes/`。**

---

## 五、常见踩坑对照表

| 踩坑 | 典型现象 | 正确做法 |
|---|---|---|
| **只手改单份文件不联动** | `design.md` 改了异步方案，`proposal.md` / `tasks.md` 仍写同步 | 实质变动统一走 `/openspec-update-change` 联动修订 |
| **归档废弃 change 时顺手点了 Sync** | 未落地或已作废的 delta spec 污染了正式 `openspec/specs/` | 废弃 change 归档必选 **`Archive without syncing`** |
| **把 `openspec update` 当成 `/openspec-update-change`** | 终端跑 `openspec update` 刷新了技能文件，却没改 change 文档 | 改 change 文档在对话用 `/openspec-update-change`；刷新技能在终端用 `openspec update` |
| **自造 delta 操作段或漏写 `WHEN`/`THEN`** | `validate --strict` 失败或 archive 拒绝合并 | 严守四类标准段，每条 scenario 写清触发步与结果步 |
| **强加 `retire_capabilities: true` 却不清理主 spec 杂项** | 仍被 blocking lines 阻断无法删除 | 先清理主 spec 中的 `## Notes` 等未归属内容再加授权 |
| **`config.yaml` 规则含裸 `": "` 未加引号** | 某组 `rules` 静默失效，但 `validate --all` 仍退出 `0` | 含冒号加空格的规则整条加引号；改后务必跑 `openspec instructions <artifact> --change <name>` 看 `stderr` 无告警 |

---

## 压缩结论

1. **先判方向再动手**：同一件事细化就原地改，意图彻底变了就果断归档重开，绝不往原 change 硬塞矛盾需求。
2. **实质修改统一走 `/openspec-update-change`**：用跨文件联动修订消灭单向手改带来的 `proposal`/`specs`/`design`/`tasks` 分裂。
3. **改 spec 与元数据守硬契约**：只用四类标准 delta 段、每条 scenario 带 `WHEN`/`THEN`、扩展键只用小写 `x-*`、退役先清主 spec 未归属内容。
4. **改完必跑两步验证闭环**：`openspec status --change <name> --json` + `openspec validate <name> --type change --strict`（改 `config.yaml` 则跑 `validate --all`）。
5. **change 积压或方向晃动后，按「收敛 → 打扫 → 治理」推进**：每条在途 change 明确落在继续 / 改 / 归档（废弃不 sync） / 重开四项之一，彻底消灭僵尸 change。
