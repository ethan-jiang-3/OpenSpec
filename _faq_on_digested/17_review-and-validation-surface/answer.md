# 答案：归档前怎么审阅和校验，才不会把失真带进主 specs

## 一句话 + 30 秒速查

别等归档炸了才发现问题。记住三把尺子就够日常用：**`validate` 管“文件写得合不合规”，`show --diff` 管“人一眼看清改了哪几行”，`/openspec-verify-change` 管“代码和文档对不对得上”。**

![归档前审阅与校验工具全景图（能查出 vs 查不出）](figures/01-validation-before-archive.svg)

| 你此刻想确认什么 | 直接跑这条命令 | 关键提醒 |
|---|---|---|
| 手上有好几个 change，分别卡在哪？ | `openspec status --all` | 单进程全扫；单个损坏不拖垮其余 |
| `MODIFIED` 块太长，我只想知道到底改了哪几行？ | `openspec show <change> --diff` | 把整块变成绿增红删的 unified diff |
| CI 批量校验，不想被一堆绿色“通过”刷屏？ | `openspec validate --all --report findings` | 只输出 error / warning / merge preflight |
| 想把坏 `config.yaml`、`lifecycle` 错、缺 WHEN/THEN 全拦成红灯？ | `openspec validate --changes --strict` | 退出码非 0，适合接进 CI 门禁 |
| 代码写完了，真和 specs/tasks 一致吗？ | `/openspec-verify-change`（需 `custom` profile） | 唯一会读源码做语义核验的入口 |

> **阅读提示**：如果你只是想立刻学会归档前检查，看上面的图和表就能出发；下面把**底层硬核机制**（为什么早期会出现“命令报绿但需求没生效”、各个报告面的精确契约与 blind spot）逐层拆开。

## 一、解析保真（硬核）：先消灭“静默不生效”

这是性质最严重的一类 bug——**命令报成功，需求没动**。现修了三处：

| 修复 | 旧行为 | 现行为 | 锚点 |
|---|---|---|---|
| CommonMark 列表标记 | REMOVED/RENAMED 硬编码只认 `-`；`*`/`+` 写的删除/改名匹配不到任何东西 | 接受 `[-*+]`，`FROM:`/`TO:` bullet 仍可选 | `#1800`，`requirement-blocks.ts` |
| 重复 section header | `DeltaPlan` 是 title-keyed record，后写的 `## ADDED Requirements` 覆盖先写的；大小写折叠 lookup 只返回第一个 | 改为按书写顺序的 list，每份 body 都应用，报错指向正确行号，FROM/TO 按 section 配对 | `#1802` |
| scenario 换行 bullet | 续行被当成"无法归属内容"，capability 无法退役；`+` 标记同样读不出 | 换行 bullet 读成一条，`+` 正确识别 | `#1782` |

另加两条保真：archive 用 `collapseBlankRunsOutsideFences` 只折叠 **fence 外**空行（YAML block scalar / Python / expected-output 样例不再被"整理"）；`RENAMED` + `MODIFIED` 同一条时，rename 更新 key 但**不移到 spec 尾部**。

**为什么这条线是"信任"问题**：validate 和 archive 都依赖 parser 的理解。parser 漏读时，validate 说 valid、archive 说成功，工具本身失去了可信度。修完之后，`show --diff` 这类报告面才有意义——否则你连"diff 出来的东西是否完整"都无法确信。

### v2.4.0：坏掉的 store / preset 不再"静默降级"

这一类是"静默不生效"在多仓下的翻版，两处都修了：

| 场景 | 旧行为 | 现行为 |
|---|---|---|
| 项目声明了无法解析的 `store:`（未注册 / 语法坏） | `/openspec` router 把它当成"这个项目没用过 OpenSpec"，**直接跳过**（`#2365`） | 认出 `Declared in` / `Invalid store declaration in` 前缀 → 停下并展示 `message` + `fix` |
| 项目 link 的 preset 不可用或非法 | — | **所有会预装 preset 的命令都停**，包括 `openspec list`（于是 bulk archive 在开始前就停）；只有"单个 change 自身的问题"才只停那一个 change |
| change 带 `preset`、老 CLI 跑 `validate` / `archive` | 只警告"未识别的键"，**不带 preset 继续跑完** | 当前版本不再降级：`archive` 与 `validate` 同样先加载 preset，失败即停 |

第二条值得解释：为什么停得这么狠？因为一条坏链如果只在"用到它的 change"上才报，问题会被藏起来——没人会去动那个 change，直到半年后有人真的需要它。错误信息里已经写了怎么修，所以 Immediate fail 比"等到用时再炸"更便宜。

**排查口径**：
- `openspec list --json` 的 `root` 是对象？基础没问题。
- `root` 为 `null` 且错误带 `Declared in` → 是**声明的 store 解析不了**，不是项目没初始化。
- 错误带 `recovery`？按它决定"自己修"还是"停下问人"。

---

## 二、报告面：把失真挪到归档前

### `openspec show <change> --diff`

**它解决什么**：MODIFIED requirement 必须完整重述它保留的每个 scenario，导致 delta 文本和 main spec 几乎一模一样。人要看"改了哪一行"，只能自己拿两个文件做 diff。`--diff` 用统一 diff 算法把真实变化的行隔离出来。

| delta 类型 | `--diff` 输出 |
|---|---|
| MODIFIED | 彩色 unified diff（绿增红删） |
| ADDED | 全文（没有可对照的旧块，不输 diff） |
| REMOVED | Reason / Migration note（不是 diff） |
| RENAMED | FROM / TO |

`--json --diff` 保持既有 payload 形状，在 MODIFIED delta 上加 `diff` 和 `warning` 字段；`--store <id>` 可对 store 中的 main spec 做 diff。锚点：`src/utils/requirement-diff.ts`。

### `openspec status --all`

**它解决什么**：多 active change 的项目不必逐个 `openspec status`。一个进程返回全部状态。

- JSON envelope：`{ "changes": [<status>, ...], "root": ... }`，按 change name 稳定排序。
- **故障隔离**：某 change 加载失败时贡献 `{ "changeName", "status": [diagnostic] }` 替代，而不是中止全扫。
- 部分失败在 text 和 JSON 模式都 exit 1，同时保留完整 envelope。
- `--all` 与 `--change <name>` 互斥。

### `openspec validate --report findings`

**它解决什么**：批量校验时 full 报告全是"通过"条目，注意力被稀释。

- `--report full|findings`，且**必须**配显式批量 scope（`--all`/`--changes`/`--specs`/`--archived` 之一）；不能带 item name；`archived` 与 active scope 不能混用。
- findings 是**独立报告类型**（`{ "report": { "kind": "validation-findings", "scope": ... } }`），不是 full 的子集——机器接口的向后兼容靠这一点保证。
- 只含有 error/warning/information 的条目，保留全量运行的总数和退出码；默认 `full` 形状不变。
- 违规请求输出 `invalid_validation_report_request`（severity error，附 `fix`）。

### validate advisory merge preflight

**它解决什么**：validate 和 archive 对 delta 的解读从此一致。

- delta 与 main spec 的合并冲突在 validate 阶段报为 **informational findings**（成功文本报告里也出现），**不改退出码**。
- 文件系统读取错误保留为 error，不再被误判成"spec 缺失"；预检无法解析输入时报告保持完整。

### validate Purpose 占位符检测

**它解决什么**：archive 为新建 capability 写入的 `TBD - created by archiving change <name>. Update Purpose after archive.` 长于 `MIN_PURPOSE_LENGTH`，反而满足了那条用来抓"没人写过 Purpose"的 brevity 规则；此后没有任何命令会再读它。于是 capability 里一直躺着一个待办，而所有命令都报成功。

`findPurposePlaceholderIssue()` 只认两件事：writer 生成的整句（用共享常量 `PURPOSE_PLACEHOLDER_PREFIX`/`SUFFIX` 匹配），或**开头**是 `TBD`/`TODO` 的 Purpose（`^(?:TBD|TODO)(?![\p{L}\p{N}\p{M}_])`）。句子中间的 `TBD` 不报（否则训练用户忽略警告），fence 内引用先读出，空 Purpose 交给 `SPEC_PURPOSE_EMPTY`。级别 **WARNING**，`--strict` 才失败。

## 三、它们补上了什么、没补上什么

对照 [`../../_digested/specs_truth/`](../../_digested/specs_truth/) 的缺口清单：

**补上了**：

- **"静默不生效"**：parser 三修复 + rename 保序 + fence 保真，堵住了"写了但没动"这一类。
- **"delta 与 main spec 的合并冲突要等 archive"**：advisory preflight 把它提前到 validate。
- **"archive 遗留 TBD 无人发现"**：Purpose 占位符检测。
- **"多 change 状态要逐个看"**：`status --all` + `validate --report findings` 让批量审阅可行。
- **"delta 真实差异只能人肉 diff"**：`show --diff`。

**仍没补上**（边界）：

- **specs ↔ 代码漂移仍要人巡检。** `show --diff` 比的是 delta 与 main spec，不是 spec 与代码；validate 仍不做跨文件对账。`show --diff` 是"看清 delta 失真"的工具，不是"发现代码漂移"的工具。
- **没有持续对账。** 所有检测仍是**时点式**：你在跑命令时才检查，没有守护进程或 CI 钩子自动追踪。
- **没有自动 spec retrieval。** 这一组能力不改变"agent 仍需自己选相关 specs"的现状。
- **parser 修的是已知标记形式。** `[-*+]` 已覆盖 CommonMark，但更冷门的书写变体（异常缩进、非标准 header）仍可能漏读。

## 四、判断锚点

- **"validate 过了" ≠ "delta 生效了" ≠ "specs 和代码一致"。** 三个断言各有各的边界：parser 保真解决第一个到第二个的落差；specs↔代码仍靠人。
- **archive 前的最小审阅动作**：`validate <change>`（结构 + merge 预检）→ `show <change> --diff`（差异是否符合预期）→ archive。
- **CI 里抓"归档未勾完 tasks"**：`validate --archived`；抓"批量问题条目"：`validate --report findings --all`。
- **新 capability 建出后**：若 `validate` 报 Purpose 占位符 warning，别忽略——那是 archive 留下的"待办"，要么现在写，要么它永远躺在那。

## 五、结论

这一组能力不是新工作流，而是给现有"弱约束、增量演化"模型补上**可观测性**：过去你只能相信 `validate` 的"valid"和 `archive` 的"success"，现在你能在归档前用 `--diff` 看清差异、用 findings 报告收窄注意力、用 parser 保真确保"看到的差异就是真实的差异"。

一句话：**OpenSpec 没有替你解决 specs 漂移，但它第一次让你在归档前就能看清 delta 层面的失真。**

---

## 附录：当前规则速查总表（v1.14 – v2.4.2 合并口径）

> 下面这张总表把散落在 v1.14–v2.4.2 各版的校验、verify、parser 与升级前检查规则合为一处，避免跨版本翻找。

| 规则 / 能力 | 级别 / 行为 | 生效面与关键注意点 |
|---|---|---|
| `Scenario:` 缺 `WHEN`/`GIVEN` 或缺 `THEN`（`#2079`） | **WARNING** | `--strict` 失败；delta 与主 spec 同检 |
| 像 delta 的误拼段头（如 `## DEPRECATED Requirements`、`#2207`） | **ERROR** | `validate` 报错且 `archive` 拒绝；散文段 `## Notes` 仍为 WARNING |
| `openspec/config.yaml` 不可读或坏 YAML（`#2127`） | **exit 1**（`unreadable_config`/`unparseable_config`） | 仅 `validate` 硬失败；其他命令仍 warn 继续 |
| requirement / ADDED >500 字符；MODIFIED >500 且比基线更长（`#2265`） | **WARNING** | `src/core/validation/validator.ts:788-789`；既有长块未继续拉长不误报 |
| delta 丢弃文本 `unappliedContent`（`#2054`）与顶部 YAML frontmatter（`#2273`） | **WARNING** / frontmatter 豁免 | 首个 `##` 前正文、首个 requirement 前散文、额外 `##` 段会被丢弃；第 1 行闭合 YAML frontmatter `--strict` 豁免、`archive` 提示留在 change |
| `.openspec.yaml` 未知顶层键 | **WARNING** / `--strict` 失败 | 小写 `x-` 扩展键豁免（但 `ChangeMetadataSchema` 会 strip `x-*`，重写时须保留） |
| `retire_capabilities` 遇 `<` 开头折行散文（`#2266`） | 放行普通文本续行 | 真正 HTML 块（`<div>`/`<!--`/`<script>`）仍拦截 |
| `archive_retirement_cleanup_failed`（`#1792`） | 独立错误码 | `changeRoot` **已归档**，切勿重跑 archive；按恢复路径逐一清理残留备份 |
| 新建主 spec `## Purpose` 空行（`#2267`）& 写前目标预检（`#2277`） | 默认行为 | 直接过 markdownlint MD022；skill 写主 spec 前先检查归档目标目录未冲突 |
| Parser 细节（`#2131`/`#2133`/`#2205`） | 已修复 | 行内三反引号不当围栏开头、无空格 `###Requirement:` 同步检测、空格/tab 前的闭合 `#` run 剥离（保留 `C#`） |
| `verify-change` 契约（需 `custom` profile） | advisory | 读 **`instructions apply --json`**（非 `status --json`！）的 `tasks`/`progress`/`taskTrackingConfigured`/`unavailableTrackingFiles`；按 `outputPath` 发现工件；`REMOVED` 须先读精确匹配基线 |
| `update --dry-run --json` 预演检查面（v2.4.0–v2.4.1） | `asks` + `globalSkills` | 升级前可提前看出是否需要人工确认及哪些全局技能被改（`edit: 'clean' \| 'edited' \| 'unknown'`）；另 `config path/list/get` 已拆只读快路径（`config-read.ts`），`init --scope project` 自动写 `skillsScope: project` |
| 归档默认确认 | **Yes**（`(Y/n)`） | 回车即继续，拒绝须显式输入 `n` |

<details>
<summary>展开硬核机制细节（verify 语义、unappliedContent 与 parser 边界说明）</summary>

- **verify 的 `Not applicable` / `Not verified`**：`skip_specs: true`、可选 design、仅含 `REMOVED`/`RENAMED` 的 delta 均标 `Not applicable`；`unavailableTrackingFiles` 非空或 `taskTrackingConfigured: true` 但 `tasks` 为空时标 `Not verified`。`REMOVED` 基线先查主 spec，再翻 `git log`，按精确规范化标题匹配（`#2114`）。
- **`.openspec.yaml` 白名单**：`schema`、`created`、`goal`、`affected_areas`、`initiative`、`skip_specs`、`retire_capabilities`（另接受小写 `x-` 扩展键）。
- **归档前的最小审阅动作**：`validate <change>` → `show <change> --diff` → 处理超长/unapplied WARNING → `archive`（或 `openspec-archive-change`）。
- **`config.yaml` 坏格式只在 `validate` 退出 1**：以免 `list`/`status` 因单个配置 typo 全线罢工，同时给 CI 留出硬门禁。

</details>

---

## 参考来源

- 变更史：[`../../_digested/_change_log/0008-v1.10.0-to-v1.11.0.md`](../../_digested/_change_log/0008-v1.10.0-to-v1.11.0.md)、[`0009`](../../_digested/_change_log/0009-v1.11.0-to-v1.13.1.md)、[`0011-v1.13.1-to-v1.14.0.md`](../../_digested/_change_log/0011-v1.13.1-to-v1.14.0.md)、[`0012-v1.14.0-to-v1.14.3.md`](../../_digested/_change_log/0012-v1.14.0-to-v1.14.3.md)、[`0013-v1.14.3-to-v1.15.0.md`](../../_digested/_change_log/0013-v1.14.3-to-v1.15.0.md)、[`0014-v1.15.0-to-v1.17.0.md`](../../_digested/_change_log/0014-v1.15.0-to-v1.17.0.md)、[`0015-v1.17.0-to-v2.1.1.md`](../../_digested/_change_log/0015-v1.17.0-to-v2.1.1.md)、[`0016-v2.1.1-to-v2.3.0.md`](../../_digested/_change_log/0016-v2.1.1-to-v2.3.0.md)、[`0017-v2.3.0-to-v2.4.0.md`](../../_digested/_change_log/0017-v2.3.0-to-v2.4.0.md)、[`0018-v2.4.0-to-v2.4.2.md`](../../_digested/_change_log/0018-v2.4.0-to-v2.4.2.md)
- 机制：[`../../_digested/mechanisms/03-spec-model.md`](../../_digested/mechanisms/03-spec-model.md)（parser/validator 分工、Purpose 占位符、advisory preflight）
- 命令面：[`../../_digested/spec_cli/01-human-facing-cli.md`](../../_digested/spec_cli/01-human-facing-cli.md)、[`02-machine-facing-cli.md`](../../_digested/spec_cli/02-machine-facing-cli.md)
- 失真治理：[`../../_digested/specs_truth/00-map.md`](../../_digested/specs_truth/00-map.md)
- 源码：`src/utils/requirement-diff.ts`、`src/core/validation/purpose-placeholder.ts`、`src/core/validation/constants.ts`（`MAX_REQUIREMENT_TEXT_LENGTH`）、`src/core/validation/validator.ts:788-789`、`src/core/parsers/requirement-blocks.ts`、`src/core/specs-apply.ts`、`src/commands/validate.ts`、`src/commands/config-read.ts`、`src/core/global-skill-changes.ts`、`src/utils/change-metadata.ts`（未知键白名单）、`src/core/templates/workflows/verify-change.ts`（status 契约）
- 手册：[`../../_openspec_handbook/12-实战-变道修订-修改-artifacts-与在途收敛.md`](../../_openspec_handbook/12-实战-变道修订-修改-artifacts-与在途收敛.md)、[`90-附录-给机器看的-agent-协议.md`](../../_openspec_handbook/90-附录-给机器看的-agent-协议.md)
