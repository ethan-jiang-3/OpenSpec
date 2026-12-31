# 源码覆盖矩阵

> 当前仓库 `src/**/*.ts` 共 **252** 个源文件（v2.5.0 新增 `src/utils/edit-yaml.ts`；v2.4.2 为 251 个；v2.4.1 新增 4 个：`core/global-skill-changes.ts`、`commands/config-read.ts`、`core/config-values.ts`、`core/templates/workflows/project-config.ts`；v2.3.0 为 231 个），已全量纳入下表追踪。

## 机制级覆盖

| 源码 | 覆盖位置 |
|------|----------|
| `src/core/artifact-graph/` | `../schema/`、`../internal-spec-driven/05-schema-driven-控制面.md` |
| `schemas/spec-driven/` | `../schema/02-内置-spec-driven-详解.md`、`../internal-spec-driven/` |
| `src/commands/workflow/` | `../spec_cli/03-workflow-runtime-api.md`、`../internal-spec-driven/` |
| `src/core/archive.ts`、`src/core/specs-apply.ts` | `../internal-spec-driven/04-archive-归档合并.md` |
| `src/core/project-config.ts` | `../schema/05-四层注入机制.md`、`../internal-spec-driven/06-config-yaml-机制与约束.md` |
| `src/core/planning-home.ts` | `../multi-repo/appendix-对象与命令速查.md` |
| `src/core/config.ts`、`src/core/global-config.ts`、`src/core/profiles.ts`、`src/core/config-schema.ts` | `../spec_cli/05-config-profile-delivery.md`、`../mechanisms/02-tool-delivery.md` |
| `src/core/store/` | `../multi-repo/appendix-对象与命令速查.md` |
| `src/core/store/binding.ts`、`src/core/store/bind.ts` | `../multi-repo/04-dedicated-checkout-并行的代价.md`、`../multi-repo/appendix-对象与命令速查.md` |
| `src/core/presets/`（v2.4.0 新增 12 模块） | `../multi-repo/03-presets-把配置搬出项目.md`、`../multi-repo/appendix-对象与命令速查.md` |
| `src/commands/preset.ts`、`src/cli/commands/preset.ts` | `../multi-repo/03-presets-把配置搬出项目.md`、`../spec_cli/04-command-deep-dive.md` |
| `src/core/worksets.ts` | `../multi-repo/appendix-对象与命令速查.md` |
| `src/core/references.ts` | `../multi-repo/appendix-对象与命令速查.md` |
| `src/core/root-selection.ts` | `../multi-repo/05-硬核-根解析与失败语义.md`（优先级、错误码、JSON 形状） |
| `src/core/relationship-health.ts` | `../multi-repo/appendix-对象与命令速查.md` |
| `src/core/working-set.ts` | `../multi-repo/appendix-对象与命令速查.md` |
| `src/core/openers.ts` | `../multi-repo/appendix-对象与命令速查.md` |
| `src/core/file-state.ts`、`src/core/zod-issues.ts` | `../multi-repo/appendix-对象与命令速查.md`（文件锁/原子写与 `formatZodIssues` 状态校验错误格式化） |
| `src/core/file-view.ts` | `../mechanisms/02-tool-delivery.md`、`../mechanisms/05-cli-infra.md`（`FileView` / `DISK_VIEW` 读视图抽象，供 `update --dry-run` 传递计划树） |
| `src/core/openspec-root.ts` | `../multi-repo/appendix-对象与命令速查.md` |
| `src/commands/store.ts` | `../multi-repo/appendix-对象与命令速查.md` |
| `src/commands/context.ts` | `../multi-repo/appendix-对象与命令速查.md` |
| `src/commands/workset.ts`、`src/commands/workset-input.ts`、`src/commands/workset-prompts.ts` | `../multi-repo/appendix-对象与命令速查.md` |
| `src/commands/doctor.ts` | `../multi-repo/appendix-对象与命令速查.md` |
| `src/commands/shared-gather.ts`、`src/commands/shared-output.ts` | `../multi-repo/appendix-对象与命令速查.md` |
| `src/core/command-generation/` | `../mechanisms/02-tool-delivery.md`（v1.9.0 含 Command Code adapter；v1.12.0 含 Code Assistant adapter `adapters/codeassistant.ts`；v1.14.0 新增 atomcode/codestudio/easycode/gigacode adapter 与 `command-generation/toml.ts`。**v2.0.0 起不再生成任何 command 文件**，34 个 adapter 保留但只用于识别旧路径，调用方只剩 `migration` / `command-reconcile` / `tool-detection` / `profile-sync-drift` / `released-output-sweep`） |
| `src/core/shared/skill-generation.ts`、`src/core/shared/skill-content-equivalence.ts`、`src/core/shared/allowed-tools.ts`、`src/core/shared/index.ts` | `../mechanisms/02-tool-delivery.md`（单一恒定技能内容生成、新旧双引用等价判定、`Bash(openspec:*)` 预授权常量与 `init`/`update` 共享 barrel） |
| `src/core/shared/skill-paths.ts` | `../mechanisms/02-tool-delivery.md`（`SHARED_SKILLS_ROOT`、33 个直读 `universal` 工具 vs 54 个建链工具路径解析、旧专属目录定位） |
| `src/core/github-copilot/cloud-agent.ts` | `../mechanisms/02-tool-delivery.md`（GitHub Copilot cloud coding-agent 文件生成与 `githubCopilot.cloudAgent` opt-in/out 持久化） |
| `src/core/shared/tool-detection.ts`、`src/core/available-tools.ts` | `../mechanisms/02-tool-delivery.md`（v1.12.0 起 tool-detection 有 command-drift 检测） |
| `src/core/init.ts`、`src/core/update.ts` | `../mechanisms/02-tool-delivery.md`（v1.12.0 `.gitkeep` + 共享 restart；v1.13.0 损坏 command 检测） |
| `src/core/shared/ide-restart.ts` | `../mechanisms/02-tool-delivery.md`（v1.12.0 新增） |
| `src/core/onboarding-commands.ts` | `../mechanisms/02-tool-delivery.md`（v1.13.0 `formatOptionalWorkflowsNote`） |
| `src/core/migration.ts`、`src/core/legacy-cleanup.ts`、`src/core/profile-sync-drift.ts` | `../mechanisms/02-tool-delivery.md`（legacy-cleanup 自 v1.17.0 起判据改为“只删没人编辑过的发布版原样输出”，并补 Cline/Qwen 精确文件名） |
| `src/core/shared/generated-fingerprint.ts`、`src/core/shared/released-generated-fingerprints.ts`、`src/core/released-output-sweep.ts` | `../mechanisms/05-cli-infra.md`（v1.17.0 指纹库与旧产物清扫；指纹表是**生成物**，勿手改） |
| `src/core/shared/command-reconcile.ts`、`src/core/command-surface.ts` | `../mechanisms/02-tool-delivery.md`（v1.17.0 命令文件弃用与 reconcile 三分） |
| `src/core/parsers/`、`src/core/validation/`、`src/core/schemas/` | `../mechanisms/03-spec-model.md`（v1.13.0 delta sections 改 list、`[-*+]` 标记、advisory merge preflight） |
| `src/core/validation/purpose-placeholder.ts`、`src/core/validation/constants.ts` | `../mechanisms/03-spec-model.md`（v1.11.0 Purpose 占位符检测；与 archive writer 共享 `PURPOSE_PLACEHOLDER_PREFIX/SUFFIX`） |
| `src/utils/requirement-diff.ts` | `../spec_cli/04-command-deep-dive.md`、`../spec_cli/01-human-facing-cli.md`（v1.11.0 `show --diff` 的统一 diff） |
| `src/core/shared-skill-target.ts` | `../mechanisms/02-tool-delivery.md`（v1.11.0 的 `resolveSharedSkillWriters()` 仲裁**在 v2.0.0 已删除**；现在只读写 `.agents/skills/.openspec-target` 这份「工具清单」，每行一个工具 id） |
| `src/commands/workflow/status.ts` | `../spec_cli/03-workflow-runtime-api.md`、`../spec_cli/02-machine-facing-cli.md`（v1.11.0 `status --all` envelope 与故障隔离） |
| `src/core/list.ts`、`src/core/view.ts`、`src/core/converters/json-converter.ts` | `../mechanisms/03-spec-model.md` |
| `src/core/templates/workflows/` | `../mechanisms/04-workflow-templates.md`（v1.12.0 propose/ff 先读代码、explore 依赖感知；v1.13.0 spec-inventory guidance） |
| `src/core/templates/skill-templates.ts`、`src/core/templates/types.ts`、`src/core/templates/index.ts` | `../mechanisms/04-workflow-templates.md`、`../mechanisms/02-tool-delivery.md` |
| `src/core/completions/` | `../mechanisms/05-cli-infra.md` |
| `src/core/completion-tip.ts` | `../mechanisms/05-cli-infra.md` |
| `src/commands/completion.ts` | `../mechanisms/05-cli-infra.md`（v1.12.0 PowerShell managed setup 文档化） |
| `src/telemetry/`、`src/commands/feedback.ts` | `../mechanisms/05-cli-infra.md` |
| `src/core/change-metadata/`、`src/utils/change-metadata.ts`、`src/core/change-status-policy.ts` | `../internal-spec-driven/03-apply-实施执行.md`、`../spec_cli/03-workflow-runtime-api.md` |
| `src/commands/workflow/instructions.ts` | `../internal-spec-driven/03-apply-实施执行.md`（v1.13.0 no-spec 警告 + `missingPrerequisites` 链） |
| `src/core/specs-apply.ts` | `../internal-spec-driven/04-archive-归档合并.md`（v1.13.0 fence 外空行压缩） |
| `src/core/id.ts` | 未专章覆盖：它只有 store id / change id / legacy initiative id 共享的 kebab 语法（`KEBAB_ID_REGEX`、`isKebabId`、`KEBAB_ID_DESCRIPTION`），散见于 `../multi-repo/appendix-对象与命令速查.md` 与 `../spec_cli/` 的 id 讨论 |

## 部分覆盖

| 源码 | 当前覆盖 | 后续建议 |
|------|----------|----------|
| `src/commands/schema.ts` | `../schema/06-自定义-schema-实战.md`、`../spec_cli/04-command-deep-dive.md` | 后续可补 schema CLI 子命令逐实现 |
| `src/commands/config.ts` | `../spec_cli/05-config-profile-delivery.md`、`../mechanisms/02-tool-delivery.md` | 后续可补 config key-path 操作细节 |
| `src/commands/show.ts`、`src/commands/validate.ts`、`src/commands/change.ts`、`src/commands/spec.ts` | `../mechanisms/03-spec-model.md`、`../spec_cli/04-command-deep-dive.md`（v1.11.0 `show --diff`、v1.12.0 `validate --report findings` 已进 04/01/02 命令面） | 后续可补人类浏览 UX 细节 |
| `src/core/config-prompts.ts`、`src/core/styles/palette.ts` | `../mechanisms/05-cli-infra.md` | CLI 展示/配置模板支撑层，不单独开专题 |
| `src/utils/` | `../mechanisms/05-cli-infra.md` | 仅归档级覆盖，不逐函数消化。v2.5.0 新增 `edit-yaml.ts`：保真改 `config.yaml` 设置 |
| `src/prompts/`、`src/ui/` | `../mechanisms/05-cli-infra.md` | 仅归档级覆盖 |

## 地图级覆盖

| 源码 | 覆盖位置 |
|------|----------|
| `src/cli/index.ts` | `../system/06-源码地图与扩展点.md`、`../spec_cli/04-command-deep-dive.md` |
| `src/cli/commands/config.ts`、`src/cli/commands/context.ts`、`src/cli/commands/doctor.ts`、`src/cli/commands/schema.ts`、`src/cli/commands/spec.ts`、`src/cli/commands/store.ts`、`src/cli/commands/workset.ts` | `../system/06-源码地图与扩展点.md`、`../mechanisms/05-cli-infra.md`、`../spec_cli/04-command-deep-dive.md`（v1.14.1 命令注册定义壳，action 内按需 `await import()` 实现） |
| `src/index.ts`、`src/core/index.ts` | `../system/06-源码地图与扩展点.md` |


## v1.13.x 新增模块（0009 同步后待深化的覆盖点）

| 新源码 | 内容 | 计划覆盖 |
|--------|------|----------|
| `src/core/command-generation/adapters/codeassistant.ts` | SourceCraft（VS Code 扩展）adapter | `../mechanisms/02-tool-delivery.md`（已列 adapter 表） |
| `src/core/shared/ide-restart.ts` | init/update 共享 IDE restart 提示 | `../mechanisms/05-cli-infra.md`（已记） |
| `src/utils/task-progress.ts`（扩展）+ `src/core/validation/task-checkboxes.ts`（新） | 全标记计数 / 无 checkbox 检测 | `../internal-spec-driven/03`、`../specs_truth/06`（已记） |
| `src/core/completions/installers/shell-quote.ts` | completion 安装 shell 引用 | `../mechanisms/05-cli-infra.md`（已记） |
| `src/telemetry/opt-out.ts` | 遥测 opt-out | `../mechanisms/05-cli-infra.md`（待展开） |
| `src/core/templates/workflows/project-root.ts` | workflow 写前 init 检查 | `../workflows/`（行为已记） |
| `src/utils/nested-change.ts` | namespace 目录中 change 的报告 | `../specs_truth/06`（已记锚点） |

安全加固（#1835，v1.13.1）涉及 validator/init/update/archive 多处输入校验，暂记于 `../mechanisms/05-cli-infra.md`，未单列模块。

## v1.14.x 新增模块（0011 同步后待深化的覆盖点）

| 新源码 | 职责 | 主要测试 |
|--------|------|----------|
| `src/utils/line-endings.ts` | `detectLineEnding`（dominant 判定，CRLF 平局胜出）/`applyLineEnding`/`matchLineEnding`：specs-apply 写回、completions 安装与 `removeMarkerBlock` 保持文件原有行尾（只有文件不存在才写 LF） | `test/utils/line-endings.test.ts`、`test/core/specs-apply.line-endings.test.ts` |
| `src/core/command-generation/toml.ts` | EasyCode TOML 命令序列化共享模块（`escapeTomlBasicString`/`escapeTomlMultilineBasicString`） | （原 `test/core/command-generation/adapters.test.ts` 已于 v2.4.1 `198a4077` 精简删除） |
| `src/core/command-generation/adapters/atomcode.ts` | AtomCode adapter：`.atomcode` skills + `/opsx-<id>` Markdown 命令，`args: optional`（收 `$ARGUMENTS`）或 `args: none` | （同上，旧测试已删） |
| `src/core/command-generation/adapters/codestudio.ts` | Code Studio adapter：`.codestudio` skills + `.prompt.md` 命令，`requiresIdeRestart` | （同上，旧测试已删） |
| `src/core/command-generation/adapters/easycode.ts` | EasyCode adapter：`.easycode` skills + TOML 命令 `/opsx:<id>` | （同上，旧测试已删） |
| `src/core/command-generation/adapters/gigacode.ts` | GigaCode adapter：`.gigacode` skills + Markdown 命令 `opsx-<id>.md` | （同上，旧测试已删） |
| `src/core/version-check.ts`（扩展） | `openspec version [--json] [--check]` 支撑：install 识别（scope/package manager/ephemeral runner）与 `getCliInstallInfo`/`checkForCliUpdate`/`canSelfUpgrade`/`buildVersionReportLines` | `test/core/version-check.test.ts` |

## v1.15.0 新增模块

| 新源码 | 职责 | 主要测试 |
|--------|------|----------|
| `src/core/update-plan.ts` | `openspec update` 的写入接缝：`UpdateFileOps`、`realFileOps`、`UpdatePlanRecorder`、`formatUpdatePlan`；dry-run 复用同一条生成路径 | `test/core/update-dry-run.test.ts`、`test/core/update-dry-run.property.test.ts` |
| `src/commands/install-standalone.ts` | `openspec install [version]`：解析目标目录、调用官方安装脚本、检查 PATH、给移除旧副本命令 | `test/commands/install-standalone.test.ts` |
| `src/core/standalone-tip.ts` | 全局包管理器用户的 standalone 一次性提示（update 后、非 TTY/CI 延迟） | `test/core/standalone-tip.test.ts` |
| `src/utils/executable-path.ts` | `findCopiesOnPath` / `samePath`：PATH 上实际生效的副本判定 | `test/core/version-check.test.ts`、`test/commands/install-standalone.test.ts` |
| `scripts/binary/` + `.github/workflows/binaries.yml` | standalone 单文件的构建、安装、校验、8 目标验证与 release 资产 | `test/commands/install-standalone.test.ts`、`test/core/standalone-tip.test.ts`（CLI 侧） |
| `src/core/version-check.ts`（standalone + Homebrew/Nix 扩展） | `markStandaloneBinary` / `getStandaloneBinaryPath`（`scope: 'standalone'`，升级命令 `openspec install`）；v2.1.1 `#2264` 新增 `homebrew`（`brew upgrade openspec`）与 `nix`（`update.command: null`）识别 | `test/core/version-check.test.ts` |

## v2.0.0–v2.1.1 新增模块

v2.0 换的是**接口形态**：命令文件层整体移除，安装层外包给第三方包，并新增全局作用域。

| 新源码 | 职责 | 主要测试 |
|--------|------|----------|
| `src/core/skill-installer.ts` | 技能安装层。**运行时依赖包 `skills`**（`installSkills` / `removeSkills` / `getSupportedAgents`），不再自建各工具目录规则；`expectedSkillFiles` 生成含 `SKILL.md` 与 `references/` 的期望文件映射（`skillFolderHash` 计算 Git tree SHA-1）；v2.1.1 起从 **npm 包**安装（不 clone） | `test/core/skills-2-0-hardening.test.ts`、`test/core/project-skills-vercel.test.ts`、`test/cli-e2e/upgrade-from-releases.test.ts`、`test/core/router-skill.test.ts` |
| `src/core/global-skills.ts` | 技能作用域 `SkillScope = 'global' \| 'project'`；`supportsGlobalSkills` 经 `installerAgent(toolId).globalSkillsDir` 判定；`isHomeFolder` 防把家目录当项目 | `test/core/global-skills.test.ts` |
| `src/core/known-projects.ts` | 本机用过 OpenSpec 的项目清单（全局数据目录下的纯文件）。**永不使命令失败**：读不了/写不了都当空处理 | `test/core/known-projects.test.ts` |
| `src/core/shared/shared-skill-install.ts` | 共享目录 `.agents/skills/` 的安装与比对 | `test/core/skills-2-0-hardening.test.ts` |
| `src/core/shared/skill-links.ts` | 每技能一条**相对链接**指向共享真身，建不了链接退化为拷贝。`SkillLinkSpot` 五态 `missing` / `link` / `copy` / `released` / `user`；`released` 与 `user` 的区分复用指纹 `isReleasedGeneratedContent` | `test/core/shared/skill-links.test.ts` |
| `src/core/retired-tools.ts` | 退役工具清理。`RETIRED_TOOLS` 表（`id` / `name` / `folder` / `reason` / `successor`），`init --tools <retired>` 报错并指路（Amazon Q → Kiro） | `test/core/retired-tools.test.ts` |
| `src/core/project-skills-scope.ts`、`src/core/project-dir.ts` | 项目级作用域与目录判定 | `test/core/global-skills.test.ts`、`test/core/project-skills-scope.test.ts` |

**删除**：`src/core/templates/optional-workflow.ts`（v2.0.0）。

**能力删除但模块保留**：`src/core/command-generation/adapters/` 的 34 个适配器仍在，`shouldGenerateCommandsForTool` 与 `formatCommandDeprecationNotice` 已从 `command-surface.ts` 移除。

## 导出 API 面变化（1.17.0 → 2.1.1）

用 `export function|const|class|interface|type` 逐个比对：**945 → 991**，删 18、增 64。删除的 18 条几乎全指向同一件事——**命令层与共享写入权仲裁**：

| 被删除的导出 | 所属 | 含义 |
|---|---|---|
| `shouldGenerateCommandsForTool` | `command-surface.ts` | 不再生成命令文件 |
| `shouldGenerateSkillsForTool`、`shouldRemoveSkillsForTool` | `command-surface.ts` | 不再由 delivery 决定要不要 skills |
| `formatCommandDeprecationNotice`、`COMMAND_DEPRECATION_URL` | `command-surface.ts` | 弃用提示已完成使命 |
| `areCommandFilesUpToDate` | `tool-detection.ts` | 命令文件不再需要「是否最新」判断 |
| `resolveSharedSkillWriters`、`readSharedSkillTarget`、`writeSharedSkillTarget`、`sharedSkillRootOwnedByOther`、`sharedSkillRootOwner`、`sharedSkillTargetMarkerPath`、`isSharedSkillTargetActive`、`reconcileSharedSkillTargets` | `shared-skill-target.ts` | **共享写入权仲裁整套删除**：只剩一份真身，没有「谁写」的问题 |
| `optionalWorkflow`、`resolveOptionalWorkflows`、`onlyWithWorkflow`、`assertWorkflowConditionalsResolved` | `templates/optional-workflow.ts` | 整个文件删除；技能正文改为运行时判断「那个技能装了没有」 |

新增的 64 条集中在三个簇：**skills 安装/链接**（`installSharedSkills`、`createSkillLink`、`classifySkillLinkSpot`、`expectedSkillContents`…）、**作用域与全局**（`SkillScope`、`SKILL_SCOPES`、`installGlobalSkills`、`readGlobalSkills`、`supportsGlobalSkills`、`isHomeFolder`…）、**工具清单与退役**（`RETIRED_TOOLS`、`cleanUpRetiredTools`、`readSkillToolList`、`formatSkillToolList`、`SKILL_LINKED_TOOL_IDS`、`KNOWN_PROJECTS_FILE_NAME`…）。

一句话：**「生成什么」的判定被删掉，「装到哪、怎么链、怎么清」成为新的 API 主干。**

## v2.2.0–v2.3.0 新增模块（+4 个源文件）

| 新源码 | 职责 | 对应 digest | 主要测试 |
|---|---|---|---|
| `src/core/templates/workflows/router.ts` | v2.2.0：`/openspec` 统一入口路由技能（`ROUTER_WORKFLOW`），含 `references/answers.md` 与 `references/where-things-stand.md` | `../workflows/00-overview.md`、`../mechanisms/02-tool-delivery.md` | `test/core/router-skill.test.ts` |
| `src/core/lifecycle.ts` | v2.3.0：Lifecycle Actions 核心——`openspec/config.yaml` 中 `lifecycle:` 的严格 fail-closed 校验（`readLifecycleConfig` / `readLifecycleConfigForRoot`）及按 `create`/`apply`/`archive` 解析投递（`loadOperationLifecycle`） | `../system/05-lifecycle-总览.md`、`../spec_cli/03-workflow-runtime-api.md` | `test/core/lifecycle.test.ts` |
| `src/commands/lifecycle.ts` | v2.3.0：`openspec lifecycle actions [--at <hook>] [--json] [--store <id>]` 只读查询命令实现 | `../spec_cli/02-machine-facing-cli.md`、`../spec_cli/07-command-io-matrix.md` | `test/commands/lifecycle.test.ts` |
| `src/core/templates/workflows/create-checkpoint.ts` | v2.3.0：Create 检查点共享片段（`CREATE_PROJECT_CHECK`、`CREATE_BEFORE_CHECKPOINT`、`CREATE_COMPLETED_CHECKPOINT`），供 `new`/`propose`/`explore`/`ff`/`onboard` 复用 | `../workflows/00-overview.md`、`../workflows/03-new.md` | （原 `create-archive-lifecycle-checkpoints.test.ts` 已于 v2.4.1 `198a4077` 精简删除） |

## v2.4.1–v2.4.2 新增模块（+4 个源文件）

| 新源码 | 职责 | 对应 digest | 主要测试 |
|---|---|---|---|
| `src/core/global-skill-changes.ts` | v2.4.1（`2f2ca621` `#2418`）：全局技能整目录替换前的逐文件/逐 destination 检查，输出 `clean`/`edited`/`unknown` 三态；凭 Git tree hash 判 `pristine`，悬空链接判 `unknown`，旁放个人文件不触发刷新 | `../mechanisms/02-tool-delivery.md`、`../workflows/12-update.md` | `test/core/global-skills.test.ts` |
| `src/commands/config-read.ts` | v2.4.1（`01ceb8fe` `#2417`）：`config path`/`list`/`get` 只读子命令独立模块，绕开 `commands/config.ts` 的 Zod 校验与工具发现依赖图（行为不变） | `../spec_cli/07-command-io-matrix.md`、`../system/06-源码地图与扩展点.md` | `test/cli-e2e/startup-modules.test.ts` |
| `src/core/config-values.ts` | v2.4.1（`01ceb8fe` `#2417`）：从 `config-schema.ts` 拆出的纯读写/格式化工具（`findUnsafeKeySegment`/`hasUnsafeKeySegment`/`getNestedValue`/`formatValueYaml`） | `../system/06-源码地图与扩展点.md` | `test/cli-e2e/startup-modules.test.ts` |
| `src/core/templates/workflows/project-config.ts` | v2.4.1（`d9dd5d39` `#2414`）：导出 `PROJECT_CONFIG_REFERENCE`，生成 router 的 `references/project-config.md`（显式请求即写、`store_id` 范围确认、三分法） | `../mechanisms/02-tool-delivery.md`、`../mechanisms/04-workflow-templates.md` | `test/core/router-skill.test.ts` |

## v2.5.0 新增模块（+1 个源文件）

| 新源码 | 职责 | 对应 digest | 主要测试 |
|---|---|---|---|
| `src/utils/edit-yaml.ts` | v2.5.0（`53d37f23` `#2475`）：保真改 `config.yaml` 设置。新键写到示例注释上方，其余原文保持不动；flow-style / 无法安全编辑时回退整文档重写 | `../system/06-源码地图与扩展点.md`、`../spec_cli/05-config-profile-delivery.md` | `test/utils/edit-yaml.test.ts` |
