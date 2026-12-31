# 命令输入输出矩阵

这一页适合做快速查表。前面的几篇讲思路，这一篇讲压缩后的全景视图。

## 说明

列的含义：

- 主要受众：更偏人类还是更偏机器。
- 输入来源：命令主要依赖哪些事实源。
- 直接输出：命令最直接产出的内容。
- 间接影响：命令产出会进一步影响谁。
- 是否改状态：是否会改变项目或工具状态。

## 总表

> **v1.13.1**：`status` 的 text 输出结尾新增 `Next: <command>` 行（仅 text，JSON 不变；`new change` 自 v1.5.0 即有同款收尾）。
>
> **v2.4.0**：新增 `store bind`/`unbind`、`preset add/update/extract`；`update --dry-run --json` 增加 `asks`；`config profile` 的参数由 `[preset]` 改名 `[name]`；根 JSON 在 dedicated 场景多 `binding` 字段。
>
> **v2.5.0**：`instructions apply --json` 新增 `trackingFiles`；`tasks[]` 标 deprecated。Propose/Apply/Update/Sync/Archive/Bulk archive/Verify 技能再瘦身，条件步骤入 `references/`。升级后需 `openspec update` 刷新已装技能。
>
> **v2.4.1/v2.4.2**：`init`/`update` 替换或删除**被编辑过**的全局技能文件前必须询问（默认 No；`--force` 批准；拒绝→不变、exit 1；`--tools` 不算批准）；`init --scope project` 的选择记入 `openspec/config.yaml` 的 `skillsScope: project`（队友 pull 后不再被问；存量项目跳过 welcome 直达工具选择）；`update --dry-run` 另出独立 `globalSkills` 段（`write: definite|possible` + 逐文件 `edit: clean|edited|unknown`）；`config path/list/get` 改走只读快路径（不再顺带 schema 校验与工具发现）；Explore 技能瘦身（升级后需 `openspec update` 刷新已装技能）。
> **v1.14.0**：新增 `version [--json] [--check]`；`list` 支持 `--archived/--all`；`view` 加 workflow status 行与 "Archived Changes" 分区；`show --json` 的 requirement/scenario 带 `name`；`status --json` 的 `actionContext.allowedEditRoots` 纳入 store 声明项目；`instructions apply --json` 的任务项带 `sourcePath`/`line`。
>
> **v1.14.1**：`view` **移除**了 v1.14.0 加的 "Archived Changes" 分区——归档多时它把活动工作挤出屏幕，现在只看当前工作；`list --archived/--all` 仍然照看归档。
>
> **v1.15.0**：新增 `install [version]`（standalone 安装/切换）；`update` 新增 `--dry-run`/`--json`；`version` 的 `scope` 可报 `standalone`；`new change` 的进度行显示实际解析出的 schema。standalone 状态下 `--check` 给出的升级命令是 `openspec install`。

> **v2.3.0**：新增 `openspec lifecycle actions [--at <hook>]` 与 `openspec instructions create`；`instructions {create,apply,archive}` 按需附带 `lifecycle` / `lifecycleError`；`validate --all` 新增 `type: 'config'`（`lifecycle`）检查；`update` 在项目保留自有技能时不再改动全局 skills。

| 命令 | 主要受众 | 输入来源 | 直接输出 | 间接影响 | 是否改状态 |
| --- | --- | --- | --- | --- | --- |
| `init` | 人类 + 工具集成 | 项目路径、global config（`profile`/`workflows`/`skillsScope`）、已检测工具目录、可选 `--tools` / `--scope <global\|project>` / `--profile` / `--language` / `--force` / `--no-animation` / `--copilot-cloud` / `--no-copilot-cloud` | `openspec/` 基础设施、全局 `~/.agents/skills/`（新项目默认）或项目 `.agents/skills/` + 工具链接的 `SKILL.md`（v2.0+ 不再生成 commands）、可选 Copilot cloud 文件、`<globalDataDir>/projects.json` 记录与安装报告；v2.4.1 起显式 `--scope project` 会把 `skillsScope: project` 写入 `openspec/config.yaml`（保存失败不阻断，提示手改）；welcome 仅对“用 project skills 的新项目”显示，`openspec/` 已存在即跳过 | 决定外部工具能否使用 OpenSpec 技能；`--copilot-cloud` 要求 `project` 作用域；已有 config 不被 `--language` 覆盖；替换/删除被编辑的全局技能文件前询问（默认 No，`--force` 批准，拒绝→不变、exit 1） | 是 |
| `update` | 人类 + 工具集成 | 可选路径（已装全局 skills 时无需 `openspec/`）、当前版本、global `profile`/`workflows`、项目 `openspec/config.yaml` `skillsScope`、可选 `--force` / `--dry-run` / `--json`（`--json` 必须配 `--dry-run`） | 刷新后的全局与项目 skills（v2.0+ 仅 skills；v2.4.1 起被编辑的全局技能文件先问后动）、清理未编辑的 1.x commands 与退役工具残留、同步报告；dry-run 时输出计划（`add/update/delete` + `notes` + `failures`；v2.4.1 起另加独立 `globalSkills` 段：`write: definite\|possible` + 逐文件 `edit` 标注），不落盘 | 决定本机全局与项目工具侧技能是否与当前版本及 profile 一致 | 是（dry-run 否） |
| `install [version]` | 人类 | 版本号（可选）、官方安装脚本、`OPENSPEC_INSTALL_DIR` | standalone 单文件装到 `~/.local/bin`（Windows：`%LOCALAPPDATA%\Programs\openspec`）；PATH 检查与移除旧副本的命令 | 切换 CLI 安装形态；不改项目内容 | 是（本机安装） |
| `version` | 人类 + 机器 | 当前安装（`location` / `packageManager`: `npm\|pnpm\|bun\|yarn\|volta\|homebrew\|nix\|null` / `scope`）；`--check` 时查 registry | 版本报告，或 `{ schemaVersion, version, install, update? }` JSON（`update` 仅 `--check` 时出现；`homebrew` 升级命令为 `brew upgrade openspec`，`nix` 的 `update.command` 为 `null`） | 提示用户是否/如何升级 CLI；standalone 的升级命令是 `openspec install` | 否 |
| `list` | 人类 + 机器 | changes/specs 目录（`--archived/--all` 含 `changes/archive/`）、task progress、mtime | 列表或 JSON 索引；归档浏览时条目带 `archived: true/false` | 帮助选择目标 change/spec | 否 |
| `view` | 人类 | resolved root 中的 changes/specs（可 `--store`） | 交互式 dashboard：展示 Draft、Active（带 `└─ [schemaName]` workflow status 行）、Completed changes 与 Specifications；**不含归档 change**（v1.14.1 #2031 起移除归档分区，归档改用 `openspec list --archived`） | 改善浏览体验 | 否 |
| `show` | 人类 + 机器 | 指定 change/spec 及其内容 | 对象展示或 JSON（requirement = `{ name, text, scenarios: [{ name, rawText }] }`） | 帮助人工审阅和调试解析结果；JSON 读者可按 `name` 引用 requirement | 否 |
| `validate` | 人类 + 机器 | change delta specs、正式 specs；`--archived` 时为 archive 目录的 tasks；bulk scope 可 `--report findings`（v1.12.0） | 合法性报告、退出码；findings 精简报告（JSON 标识 report/scope） | 决定是否需要修复、是否适合 archive；`--archived` 给 CI 抓未勾完的归档工作；merge-conflict 标记作为 informational findings 报告 | 否 |
| `archive` | 人类 + OPSX | change 内容、主 specs、validate 结果 | 更新后的 specs、archive 目录、报告 | 结束 change 生命周期 | 是 |
| `config` | 人类 | global config、workflow 选择 | 配置变更与摘要（v2.4.1 `01ceb8fe` 起 `path`/`list`/`get` 改走只读模块 `commands/config-read.ts` + `core/config-values.ts`：不再顺带加载 schema 校验与工具发现，行为与旧版一致——`list` 标注 explicit/default、`get` 缺 key exit 1） | 影响后续 `init/update` 投递结果 | 是 |
| `schema` | 高级用户/作者 | schema 搜索路径、schema.yaml、templates | schema 列表、校验结果、脚手架 | 改变 workflow 定义层 | 可能 |
| `new change` | 人类 + OPSX | change 名称、schema、项目根目录 | 新建 change 目录与元数据 | 开启一个新的 workflow 实例 | 是 |
| `status` | 人类 + agent workflow | schema、artifact graph、已存在输出文件、`skip_specs` metadata、store/declaring project | artifact 状态图（可含 `skipped`）与 `actionContext`（`allowedEditRoots` 含 store 声明项目） | 决定下一步应推进哪个 artifact；store-only apply 的 edit scope | 否 |
| `instructions <artifact>` | OPSX + 高级用户 | change context、template、rules、dependencies | artifact instruction 包 | 影响 artifact 文档生成质量与顺序 | 否 |
| `instructions apply` | agent workflow + 高级用户 | apply config、context files、tracking files、project context、operation guidance、lifecycle | apply instruction 包（`trackingFiles` + `progress`；`tasks` 已 deprecated，可选 `lifecycle`/`lifecycleError`） | 决定是否进入代码实施阶段；apply skill 在任务文件里勾选并处理 Apply 检查点 | 否 |
| `instructions archive` | agent workflow + 高级用户 | change、project context、`operations.archive.guidance`、lifecycle | archive operation input（可选 `lifecycle`/`lifecycleError`） | 为 archive skill 提供只读指引与 Archive 检查点 | 否 |
| `instructions create` | agent workflow + 高级用户 | resolved root、project `context`、`lifecycle:` | `{ context?, lifecycle?, lifecycleError?, root }` | 为 create/propose/explore/ff/onboard 提供项目检查与 Create 检查点 | 否 |
| `lifecycle actions` | 人类 + 编排器 | resolved root、`openspec/config.yaml` 的 `lifecycle:`、`--at <hook>` | 按 hook 列出的动作列表（加 `--at` 时含 `instructions`）或校验错误 | 调试与只读检查声明式生命周期动作；CLI 不执行动作 | 否 |
| `templates` | 高级用户/工具 | schema 解析路径、artifact templates | 模板路径与来源 | 帮助调试模板覆盖与解析 | 否 |
| `schemas` | 高级用户/工具 | project/user/package schemas（canonical root；可 `--store`） | schema 列表与来源 | 帮助发现可用 workflow 模型 | 否 |
| `store setup` | 人类 + 机器 | 可选 `[id]`、`--path <path>`、可选 `--remote <url>`、`--init-git`/`--no-init-git`、`--json` | 本地 store 目录（`openspec/` + `.openspec-store/store.yaml`，含可选 `remote` 元数据，默认首次 Git 提交）并写入 `<globalDataDir>/stores/registry.yaml` | 在本地新建并注册 store（**绝不执行 `git clone`**） | 是 |
| `store register` | 人类 + 机器 | 可选本地 `[path]`、可选 `--id <id>`、`--yes`、`--json`（**无 `--remote`/`--branch`**） | `<globalDataDir>/stores/registry.yaml` 条目、必要时补写 `.openspec-store/store.yaml` | 全局注册已有的本地 store checkout | 是 |
| `store list`（`ls`） | 人类 + 机器 | `registry.yaml`、可选 `--json` | store 列表及 backend | 发现本机已注册的 store | 否 |
| `store unregister` | 人类 + 机器 | `<id>`、可选 `--json` | 从 `registry.yaml` 删除条目（保留本地文件） | 注销不再需要的 store 注册 | 是 |
| `store remove` | 人类 + 机器 | `<id>`、`--yes`、可选 `--json` | 从 `registry.yaml` 注销并删除本地 store 文件夹（拒绝删含嵌套已注册 store 的目录） | 彻底移除本机 store 注册与目录 | 是 |
| `store doctor` | 人类 + 机器 | 可选 `[id]`、可选 `--json` | 本地 store 注册表、目录与 `.openspec-store/store.yaml` 健康诊断 | 排查单个或全部本地注册 store 的状态问题 | 否 |
| `store bind` | 人类 + agent | `<path>`、可选 `--json` | `openspec/.local/store-checkout.yaml`（+ 自我忽略的 `.gitignore`） | 把某份 store checkout 绑定到**当前项目目录**（仅 `checkout: dedicated` 项目） | 是 |
| `store unbind` | 人类 + agent | `--json` | 删除上述绑定文件 | 解开目录与 checkout 的绑定；**绝不删除 checkout** | 是 |
| `preset add` | 人类 + agent | `<preset...> <repo-or-path>` | `openspec/config.yaml` 的 `presets:`（全部检查通过后才写） | 把 collection 里的 preset link 进项目；repo 形态会先下载该 commit | 是 |
| `preset update` | 人类 + agent | 可选 `[repo]` | `config.yaml` 里对应 link 的 `sha` | 把 collection 前移到最新 commit 并打印 diff；`path` 形态不动 | 是 |
| `preset extract` | 人类 + agent | `<preset> <path>` | collection 里的 preset 文件 + schema 副本、`config.yaml`、相关 `.openspec.yaml` | 把本项目配置搬成一个 preset 并 link 它（逐步可回滚） | 是 |
| `context` | 人类 + 机器 | root + `references` | working set（human / `--json` / `--code-workspace`） | 查看当前上下文引用的仓库 spec 索引 | 否（`--code-workspace` 写视图文件） |
| `workset create` / `list` / `remove` | 人类 + 机器 | `name`、`--member`（可重复）、`--tool <id>`、`--yes`（remove）、`--json` | `<globalDataDir>/worksets/worksets.yaml` 的增删查（绝不触碰 member 目录） | 保存、查看与删除个人本地多仓库视图定义 | 是（create/remove）/ 否（list） |
| `workset open` | 人类 + editor | `<name>`、可选 `--tool <id>`（**拒绝 `--json`**，报 `workset_open_json_unsupported`） | 重新生成 `<globalDataDir>/worksets/<name>.code-workspace` 并拉起 opener（`code`/`cursor` 默认启用；`claude`/`codex` 需 `OPENSPEC_ENABLE_CLI_AGENT_OPENERS=1`） | 一键在编辑器或会话中恢复多仓库工作视图 | 是（重生成 `.code-workspace`） |
| `doctor` | 人类 + 机器 | root、`references`、store registry | 项目级 store 引用与 root 诊断报告 | 排查项目 `references:` 到 store checkout 的健康度 | 否 |

## workflow 命令简表

| 命令 | 读入什么 | 产出什么 | 产出后帮助什么 |
| --- | --- | --- | --- |
| `new change` | 名称、schema、项目目录 | 新 change 实例 | 让后续状态与说明命令有上下文可挂载 |
| `status` | graph、completed outputs | readiness / blockedness | 选择下一步 artifact |
| `instructions <artifact>` | template、rules、deps、output path | 单个 artifact 的执行包 | 生成 proposal/spec/design/tasks |
| `instructions create` | resolved root、`context`、`lifecycle:` | `context` 与 Create 检查点动作 | 在创建 change 目录前后交付生命周期动作 |
| `instructions apply` | apply config、tasks、context files、operation inputs、lifecycle | apply 工作单 | 决定能否编码、如何编码及 Apply 检查点 |
| `instructions archive` | change、project context、archive guidance、lifecycle | archive operation input | 归档前读取当前指引与 Archive 检查点，不执行归档 |
| `lifecycle actions` | `openspec/config.yaml` 的 `lifecycle:`、`--at` | 只读动作列表 / 校验错误 | 供人与编排器查看已配置的生命周期动作 |
| `templates` | schema 目录 | 模板定位信息 | 调试与理解 workflow 定义 |
| `schemas` | schema 搜索路径 | 可用 schema 列表 | 发现和选择工作流模型 |

## 哪些命令更像“本地 API”

最像本地 API 的是：

- `status --json`
- `instructions create --json`
- `instructions <artifact> --json`
- `instructions apply --json`
- `instructions archive --json`
- `lifecycle actions --json`
- `schemas --json`
- `templates --json`
- `list --json`
- `version --json`
- `store list --json`

共同特征：

- 结构化输出明显。
- 结果更像中间语义而不是最终呈现。
- 常被 OPSX / 上层模板消费。

## 哪些命令最强地改变项目状态

最强的状态改变命令是：

- `init`
- `update`
- `new change`
- `archive`
- 部分 `config` / `schema` 子命令

其中：

- `init/update` 更偏改变工具接入层。
- `new change/archive` 更偏改变业务工作流状态。
- `store register` 更偏改变跨仓库上下文基础设施。
- `config/schema` 更偏改变系统配置与模型定义层。
