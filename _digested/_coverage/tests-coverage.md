# 测试覆盖矩阵

> **v2.5.0 基线**：测试文件总数 **252 `*.test.ts` files**（v2.4.2 为 250；本轮新增 `test/core/templates/apply.test.ts`、`test/utils/edit-yaml.test.ts`）。通过数未在本轮重跑登记。
> 历史基线：v2.4.2 = 250 / 5333（249 passed / 1 skipped；5314 passed / 19 skipped，263s）。相对 v2.4.0（272 / 7174）缩减来自 `198a4077` 精简冗余 provider / legacy delivery / prose 测试（见文末删除清单），非覆盖面收缩。
> 历史基线：v2.4.0 = 272 / 7174；v2.3.0 = 254 / 6660；v2.1.1 = 249 / 6510；v1.17.0 = 241 / 6931；v1.15.0 = 229 / 6722；v1.14.3 = 223 / 6585。
>
> **注意测试总数反而下降**：通过数 6931 → 6491（−440），含 skipped 的总数 6947 → 6510（**−437**）。但同时新增了 **45 个测试文件**、+11,931 行测试代码、删了 5 个文件。原因是**命令生成能力整体删除**，对应覆盖随之消失；同时大量「一工具一用例」被改写成参数化与共享用例。**不要把这个下降读成覆盖变差。**

## 已对应专题

| 测试目录 | 对应 digest |
|----------|-------------|
| `test/core/artifact-graph/` | `../schema/` |
| `test/core/store/` | `../multi-repo/appendix-对象与命令速查.md` |
| `test/core/store/dedicated-checkout.test.ts` | `../multi-repo/04-dedicated-checkout-并行的代价.md` |
| `test/commands/dedicated-store-checkout.test.ts` | `../multi-repo/04-dedicated-checkout-并行的代价.md` |
| `test/core/presets/`（5 个） | `../multi-repo/03-presets-把配置搬出项目.md` |
| `test/commands/preset-*.test.ts`（6 个）、`test/cli-e2e/presets.test.ts` | `../multi-repo/03-presets-把配置搬出项目.md` |
| `test/core/update-cli-asks.test.ts`、`test/core/update-dry-run-asks.test.ts` | `../workflows/12-update.md` |
| `test/presets-docs-claims.test.ts`、`test/lifecycle-docs-claims.test.ts` | 上游自测文档断言（思路同 `doc-assertions.md`） |
| `test/commands/store*.test.ts` | `../multi-repo/appendix-对象与命令速查.md` |
| `test/commands/context.test.ts` | `../multi-repo/appendix-对象与命令速查.md` |
| `test/commands/workset.test.ts` | `../multi-repo/appendix-对象与命令速查.md` |
| `test/commands/doctor.test.ts` | `../multi-repo/appendix-对象与命令速查.md` |
| `test/commands/declared-store-fallback.test.ts` | `../multi-repo/appendix-对象与命令速查.md` |
| `test/commands/legacy-groups-removed.test.ts` | `../multi-repo/appendix-对象与命令速查.md` |
| `test/core/references.test.ts` | `../multi-repo/appendix-对象与命令速查.md` |
| `test/core/root-selection.test.ts` | `../multi-repo/appendix-对象与命令速查.md` |
| `test/core/relationship-health.test.ts` | `../multi-repo/appendix-对象与命令速查.md` |
| `test/core/working-set.test.ts` | `../multi-repo/appendix-对象与命令速查.md` |
| `test/core/openers.test.ts` | `../multi-repo/appendix-对象与命令速查.md` |
| `test/core/file-state.test.ts` | `../multi-repo/appendix-对象与命令速查.md` |
| `test/core/openspec-root.test.ts` | `../multi-repo/appendix-对象与命令速查.md` |
| `test/core/worksets.test.ts` | `../multi-repo/appendix-对象与命令速查.md` |
| `test/core/command-generation/`、`test/core/shared/` | `../mechanisms/02-tool-delivery.md` |
| `test/core/completions/`、`test/core/completion-tip.test.ts`、`test/cli-e2e/completion-tip.test.ts`、`test/commands/completion.test.ts` | `../mechanisms/05-cli-infra.md` |
| `test/core/parsers/`、`test/core/validation*.test.ts`、`test/core/converters/` | `../mechanisms/03-spec-model.md`（v1.13.0 新增 `test/core/specs-apply.fence-preservation.test.ts`、`test/core/validation.archive-preflight.test.ts`） |
| `test/core/purpose-placeholder.test.ts`、`test/core/validation.purpose-placeholder.test.ts` | `../mechanisms/03-spec-model.md`（v1.11.0 Purpose 占位符检测） |
| `test/commands/show-diff.test.ts` | `../spec_cli/04-command-deep-dive.md`（v1.11.0 `show --diff`） |
| `test/commands/status-all.test.ts` | `../spec_cli/03-workflow-runtime-api.md`（v1.11.0 `status --all`） |
| `test/core/completions/generators/`、`test/core/completions/validation-report.test.ts` | `../mechanisms/05-cli-infra.md`（v1.11.0 Fish 不再回退文件路径） |
| `test/core/templates/` | `../mechanisms/04-workflow-templates.md`（v1.13.0 新增 `test/core/templates/spec-inventory.test.ts`） |
| `test/core/templates/main-spec-paths.test.ts` | `../schema/02-内置-spec-driven-详解.md`、`../internal-spec-driven/02-propose-提案生成.md` |
| `test/package-install-scripts.test.ts` | `../mechanisms/05-cli-infra.md`（v1.12.0 git 安装免 pnpm） |
| `test/core/update.test.ts`、`test/core/shared/tool-detection.test.ts` | `../mechanisms/02-tool-delivery.md`（1.x 的 `tool-detection-command-drift.test.ts` 已在 v2.0.0 随命令生成移除而删除） |
| `test/telemetry/`、`test/commands/feedback.test.ts` | `../mechanisms/05-cli-infra.md` |
| `test/specs/` | `_coverage/specs-coverage.md` |
| `test/vocabulary-sweep.test.ts` |术语扫描测试 |

## 仍偏地图级覆盖

| 测试目录 | 当前覆盖 |
|----------|----------|
| `test/cli-e2e/`（含新增 `capstone-journeys.test.ts`、`store-lifecycle.test.ts`、`workset-journey.test.ts`） | `../spec_cli/` 和 `../system/` 间接覆盖 |
| `test/commands/config*.test.ts` | `../spec_cli/05-config-profile-delivery.md`、`../mechanisms/02-tool-delivery.md` |
| `test/commands/schema.test.ts` | `../schema/06-自定义-schema-实战.md` |
| `test/utils/` | `../mechanisms/05-cli-infra.md` 归档级覆盖 |
| `test/prompts/` | `../mechanisms/05-cli-infra.md` 归档级覆盖 |
| `test/fixtures/`、`test/fixtures/tmp-init/` | 测试支撑数据，不对应独立源码机制 |


## v1.13.x 新增测试（0009 同步）

| 新测试 | 覆盖主题 | 对应 digest |
|--------|----------|-------------|
| `test/commands/validate.findings.test.ts`、`test/cli-e2e/validate-findings.test.ts` | `validate --report findings` | `../spec_cli/02/04` |
| `test/cli-e2e/validate-task-checkboxes.test.ts` | 全标记 task 计数 | `../internal-spec-driven/03-apply-实施执行.md` |
| `test/commands/apply-instructions-warnings.test.ts`、`apply-instructions-blocked.test.ts` | apply 无 spec 警告 / blocked | `../spec_cli/03-workflow-runtime-api.md` |
| `test/core/task-checkboxes.test.ts`、`test/cli-e2e/validate-task-checkboxes.test.ts` | 「无 checkbox」检测与全标记计数 | `../internal-spec-driven/03` |
| `test/commands/store-remove-nested.test.ts`、`store-setup-no-init-git.test.ts`、`store-phantom-root.test.ts` | store 三修复 | `../multi-repo/appendix-对象与命令速查.md` |
| `test/core/artifact-graph/schema-apply-references.test.ts`、`test/commands/schema-apply-references.test.ts` | apply block 引用校验 | `../schema/00-map.md` |
| `test/commands/workflow-instructions-injection.test.ts`、`validate.name-guard.security.test.ts`、`completion-tip.atomic-write.security.test.ts` | #1835 安全加固 | `../mechanisms/05-cli-infra.md` |
| `test/commands/config-edit.test.ts` | 不可解析 config 防重写 | `../spec_cli/05-config-profile-delivery.md` |
| `test/commands/profile-handoffs.test.ts` | profile 工作流间 handoff 与 CLI 回归（v1.13.x 曾按已删除的 `optional-workflow` 生成期解析，v2.0.0 起改为单一恒定技能文本） | `../spec_cli/05-config-profile-delivery.md`、`../workflows/00-overview.md` |
| `test/core/completions/installers/bash-installer.round-trip.test.ts` | bash 卸载逐字节还原 | `../mechanisms/05-cli-infra.md` |
| `test/cli-e2e/archive-closed-requirement-heading.test.ts`、`archive-requirement-name-near-miss.test.ts` | archive 收尾 `#`、大小写近名拒绝 | `../internal-spec-driven/04-archive-归档合并.md` |

## v1.14.x 新增测试（0011 同步，含 v1.13.2）

| 新测试 | 覆盖主题 | 对应 digest |
|--------|----------|-------------|
| `test/utils/line-endings.test.ts`、`test/core/specs-apply.line-endings.test.ts` | 行尾检测与写回保持（CRLF 不再被重写成全文件 diff） | `../internal-spec-driven/04-archive-归档合并.md`、`../specs_truth/` |
| `test/core/warp.test.ts` | Warp 集成全流程（`.warp` skills、init/update、command surface、detection） | `../mechanisms/02-tool-delivery.md` |
| `test/core/validation.unknown-metadata-keys.test.ts` | `.openspec.yaml` 未知键告警、`validate --strict` 失败 | `../spec_cli/03-workflow-runtime-api.md`、`../mechanisms/03-spec-model.md` |
| `test/core/templates/archive-task-progress.test.ts` | archive/bulk-archive 工作流用 `list --json` 的 schema-aware 任务进度（自定义任务文件/glob 不误报） | `../internal-spec-driven/04-archive-归档合并.md`、`../mechanisms/04-workflow-templates.md` |
| `test/core/templates/list-json-contract.test.ts` | `list --json` 输出契约（含 `archived` 标记与空态文案） | `../spec_cli/02-machine-facing-cli.md` |
| `test/core/templates/requirement-length-guidance.test.ts` | specs instruction 的 500 字符口径（写短不拆已有） | `../internal-spec-driven/02-propose-提案生成.md`、`../schema/02-内置-spec-driven-详解.md` |
| `test/core/templates/verify-change.test.ts`、`verify-change-delta-operations.test.ts` | verify 模板按 status 契约重写（tasks/progress、Not applicable）+ 四种 delta 操作覆盖 | `../mechanisms/04-workflow-templates.md` |
| `test/core/templates/schema-docs-instruction-parity.test.ts` | schema instruction 与 docs 声明一致 | `../schema/02-内置-spec-driven-详解.md` |
| `test/core/completions/installers/zsh-installer.round-trip.test.ts` | zsh completion 卸载逐字节还原（对齐 0009 的 bash 版） | `../mechanisms/05-cli-infra.md` |
| `test/commands/store-action-context.test.ts` | store-only 场景 `actionContext.allowedEditRoots` 列入 store 路径项目（#2013） | `../multi-repo/appendix-对象与命令速查.md` |
| `test/core/config-prompts.test.ts` | config 模板引导口径（项目文档与代码事实不进 config.yaml） | `../mechanisms/05-cli-infra.md` |
| `test/utils/path-containment.test.ts` | `assertPathWithin` 受管写路径防越界（symlink、`openspec-evil` 前缀陷阱） | `../mechanisms/05-cli-infra.md` |
| `test/apply-docs-claims.test.ts`、`test/init-store-docs-claims.test.ts`、`test/setup-docs-claims.test.ts`、`test/skills-docs-claims.test.ts` | 用户 docs 中命令/行为声明的一致性校验 | docs-lab 文档面，digest 未单列 |

既有测试文件的大幅扩展（非新增，不单列行）：`test/core/archive.test.ts`（Windows EPERM/EXDEV 复制回退与快照回滚，+499 行）、`test/core/version-check.test.ts`（install info / update check，+211 行）、`test/core/list.test.ts`、`test/core/view.test.ts`（archived 分区与 workflow status）、`test/core/init.test.ts`、`test/core/update.test.ts`（新工具目标注册）、`test/core/command-generation/adapters.test.ts`（4 个新 adapter + TOML）、`test/commands/apply-instructions-tasks.test.ts`（`sourcePath`/`line`）。

## v1.14.1→v1.14.3 新增测试（0012 同步）

| 新测试 | 覆盖主题 | 对应 digest |
|--------|----------|-------------|
| `test/cli-e2e/startup-modules.test.ts` + `test/helpers/record-loaded-modules.mjs` | 启动加载面回归闸（用 `--import` hook 记录加载过的模块）：`--version`/`--help`/`validate --help` 只允许 `commander` 一个包、不加载任何命令实现；`__complete changes/specs` 只加载 `commander` + 补全实现、**不加载 telemetry**。断言的是「加载了哪些」而不是「加载了多少个」，所以模块数（24/48）变动不会误报，但按需加载被退回一定会失败 | `../mechanisms/05-cli-infra.md` |
| `test/utils/interactive.test.ts` | `canRenderSpinner`：零宽 TTY（`columns === 0`）拒绝 spinner、非 TTY 允许；`OPEN_SPEC_INTERACTIVE=0`/`CI` 关 spinner | `../mechanisms/05-cli-infra.md` |
| `test/utils/spec-path-containment.test.ts`、`test/cli-e2e/spec-symlink-into-project.test.ts` | `spec.md` 指向项目内 symlink 的包含规则、规划根识别（`<X>/openspec` + `specs|changes`）、悬空链接拒绝、写侧 canonical path 钉定 | `../specs_truth/06-源码锚点与缺口.md` |
| `test/core/specs-apply.project-linked-spec.test.ts` | 项目内链接 spec 的写入与回滚 | `../internal-spec-driven/04-archive-归档合并.md` |
| `test/core/parsers/unapplied-content.test.ts` | delta 里"归档不会带走"的文本：首个 `## ` 前正文、首个 requirement 前散文、额外 `##` 段；注释/围栏/`# ` 标题/Purpose/REMOVED-RENAMED 不报 | `../specs_truth/06-源码锚点与缺口.md`、`../workflows/09-archive.md` |
| `test/core/templates/glob-path-bounding.test.ts` | propose/ff/continue/explore 的 glob 工件路径必须落在 change 目录内（含 symlink 后检查；explore 因两个分支写在同一句里，按句判定） | `../workflows/02-propose.md`、`../workflows/04-continue.md`、`../workflows/01-explore.md` |
| `test/core/artifact-graph/outputs.test.ts`（大改） | brace 嵌套 >16 层拒绝、展开 >1024 拒绝、`{draft}` 字面量保留、绝对模式不被重基、`**/../` 提前限制 | `../mechanisms/05-cli-infra.md`、`../schema/02-内置-spec-driven-详解.md` |
| `test/core/validation.unknown-metadata-keys.test.ts`（扩展） | `x-*` 扩展键不报未知、`X-Tracker`/裸 `x-`/`x- tracker` 仍报、`initiative` 内仍严格 | `../specs_truth/06-源码锚点与缺口.md` |
| `test/utils/change-metadata.test.ts`（+108 行） | 扩展键在重写时保持（schema strip 后合并回来） | `../specs_truth/06-源码锚点与缺口.md` |
| `test/core/validation.test.ts`（+83 行） | requirement >500 字从 INFO 升 WARNING、ADDED 也检查、MODIFIED 不受限 | `../specs_truth/06-源码锚点与缺口.md` |
| `test/core/archive.test.ts`（+472 行）、`test/core/validation.archive-preflight.test.ts` | `archive_retirement_cleanup_failed` 诊断码、symlink 允许/`archive/` 拒绝、canonical change dir 的相对路径 | `../internal-spec-driven/04-archive-归档合并.md` |
| `test/core/view.test.ts`（+99 行） | view 不再列出/计数归档 change（#2031 回退 v1.14.0 的归档分区） | `../spec_cli/01-human-facing-cli.md` |
| `test/website-preview.test.ts` | `website/scripts/preview.mjs` 的静态导出路由解析 | `../mechanisms/05-cli-infra.md` |
| `test/pnpm-workspace-config.test.ts`（+18 行） | workspace override 口径（`brace-expansion`/`shell-quote` 钉版） | `../mechanisms/05-cli-infra.md` |
| `test/core/update-dry-run.test.ts`、`test/core/update-dry-run.property.test.ts` | update 预演：`add/update/delete`、`notes`、`failures`、项目外路径 `~` 折叠；预演与真实更新同一条写入路径 | `../spec_cli/01-human-facing-cli.md`、`../mechanisms/02-tool-delivery.md` |
| `test/commands/install-standalone.test.ts` | `openspec install` 的目标目录解析、PATH 检查、旧副本移除命令、脚本来源校验 | `../spec_cli/01-human-facing-cli.md`、`../system/06-源码地图与扩展点.md` |
| `test/core/standalone-tip.test.ts` | 一次性提示的触发面：全局安装、update 后、非 TTY/CI 延迟、只提示不切换 | `../mechanisms/05-cli-infra.md` |
| `test/core/version-check.test.ts`（+70 行） | standalone：`scope: 'standalone'`、`(standalone)`、`openspec install` 升级命令 | `../spec_cli/01-human-facing-cli.md` |
| `test/core/templates/verify-change-delta-operations.test.ts`（扩展） | verify 模板文本要求 "exact normalized name"、大小写敏感、近似名不算；规范化本身由 `test/core/parsers/closed-requirement-heading.test.ts` 覆盖（`C#` 保留 `#`） | `../workflows/08-verify.md` |

## v1.16.0–v1.17.0 新增/大改测试

| 测试 | 覆盖内容 | 对应 digest |
|------|----------|-------------|
| `test/cli-e2e/upgrade-from-releases.test.ts` | **本版最有价值的测试**：把真实 npm 发布版（0.14.0 / 0.23.0 / 1.0.0 / 1.2.0 / 1.10.0 / 1.16.0）装进临时项目，用当前构建 `update` 升级，断言不需要 `--force`、不留下未编辑的旧产物、编辑过的保留、第二次运行无事可做。需网络，`OPENSPEC_RELEASE_UPGRADES=1` 才启用 | `../mechanisms/05-cli-infra.md`、`../mechanisms/02-tool-delivery.md` |
| `test/fixtures/released-output/`（v1.17.0 起 6 个，v2.1.1 扩至 **37 个**文件） | 真实发布产物（v0.23.0–v2.0.0 的 CLAUDE.md、命令、prompt 与 skills），按字节校验指纹与退役清理；`.gitattributes` 里 `-text` 禁止 autocrlf 转换 | `../mechanisms/05-cli-infra.md` |
| `test/core/released-output-sweep*.test.ts` | 清扫的五重条件、链接路径一律不碰、`pruneEmptyParents` 只回收空目录 | `../mechanisms/05-cli-infra.md` |
| `test/core/shared/generated-fingerprint.test.ts` | 归一化边界：BOM、CRLF、合法/非法版本号、`generatedBy` 自由文本仍算实质、`C#` 与 NBSP | `../mechanisms/05-cli-infra.md` |
| `test/core/command-reconcile.test.ts` | `removed`/`kept`/`unchecked` 三分；三组 workflow 集的候选比对；symlink 越界归 `unchecked` | `../mechanisms/02-tool-delivery.md` |
| `test/core/parsers/closed-requirement-heading.test.ts` | `## Purpose ##` 等价、`### Requirement: Foo ###`、`C#` 保 `#`、NBSP 不剥 | `../spec_cli/01-human-facing-cli.md` |
| `test/core/validation.*`（v1.16 扩展） | #2079 scenario 无 WHEN/THEN 为 WARNING 且 `--strict` 才失败；#2207 未识别 Requirements 段为 ERROR 且 archive 拒绝；#2127 坏 config 退出 1 | `../spec_cli/01-human-facing-cli.md` |
| `test/core/version-check.test.ts`（v1.16.1 / v2.1.1 扩展） | 显式 `--check` 不受遥测/CI 影响；standalone 只提示有 `SHA256SUMS` 的版本；v2.1.1 新增 `homebrew` / `nix` 识别 | `../spec_cli/01-human-facing-cli.md`、`../spec_cli/02-machine-facing-cli.md` |
| `test/core/completions/installers/zsh-installer.test.ts` | `ZDOTDIR` 绝对路径写 `$ZDOTDIR/.zshrc`；相对/`~` 前缀忽略；uninstall 清同一文件并清早期 `~/.zshrc` 残留 | `../mechanisms/05-cli-infra.md` |

## v2.0.0–v2.1.1 新增/删除测试

| 测试 | 覆盖内容 | 对应 digest |
|------|----------|-------------|
| `test/core/global-skills.test.ts` | 全局/项目技能作用域、`supportsGlobalSkills`、`isHomeFolder`、`global-skills.lock` 并发锁与陈旧锁清理、全局 `update` 免 `openspec/` 运行 | `../mechanisms/02-tool-delivery.md`、`../spec_cli/05-config-profile-delivery.md` |
| `test/core/project-skills-scope.test.ts` | `openspec/config.yaml` 中 `skillsScope: project` 的读写与切回全局时的清理（保留注释与其他字段） | `../mechanisms/02-tool-delivery.md`、`../spec_cli/05-config-profile-delivery.md` |
| `test/core/project-skills-vercel.test.ts` | `skills` 包安装桥接、本地离线临时目录安装（#2283）与 `eve` 的 `projectSkillText`（剥离 `allowed-tools`） | `../mechanisms/02-tool-delivery.md` |
| `test/core/known-projects.test.ts` | `<globalDataDir>/projects.json` 的记录、去重、控制字符过滤与读写失败静默容错 | `../mechanisms/02-tool-delivery.md`、`../system/02-目录与状态边界.md` |
| `test/core/skills-2-0-hardening.test.ts`、`test/core/shared/skill-links.test.ts` | `.agents/skills/` 单一真身、54 个建链工具的相对软链与退化拷贝、`SkillLinkSpot` 五态（`missing`/`link`/`copy`/`released`/`user`） | `../mechanisms/02-tool-delivery.md` |
| `test/core/retired-tools.test.ts` | `RETIRED_TOOLS`（`amazon-q` → `kiro`）：`init --tools amazon-q` 拒绝报错并指路，`update` 按指纹清理 `.amazonq` 遗留文件 | `../mechanisms/02-tool-delivery.md` |
| `test/core/templates/one-text-per-skill.test.ts` | 断言任意 workflow profile 过滤下每个 skill 产出的正文恒定一致（取代已删除的 `optional-workflow.test.ts`） | `../mechanisms/02-tool-delivery.md`、`../spec_cli/05-config-profile-delivery.md` |
| `test/core/templates/archive-existing-target.test.ts` | #2277：`openspec-archive-change` 在写任何主 spec 前先检查 `<changesDir>/archive/<target-name>` 冲突 | `../spec_cli/06-opsx-call-chains.md`、`../mechanisms/04-workflow-templates.md` |
| `test/cli-e2e/apply-wrapped-tasks.test.ts` | 折行/多行任务项在 `instructions apply` 中的解析与行号定位 | `../spec_cli/03-workflow-runtime-api.md` |
| `test/upgrade-to-2-docs-claims.test.ts`、`test/ci-docs-only.test.ts` | 2.0 升级指南断言校验与纯文档变更的 CI 快路径 | 仓库工程/文档面 |

**v2.0.0 随命令面移除而删除的测试文件**：`test/core/command-deprecation-notice.test.ts`、`test/core/shared/tool-detection-command-drift.test.ts`、`test/core/templates/optional-workflow.test.ts`、`test/core/templates/profile-handoffs.test.ts`、`test/delivery-deprecation-docs-claims.test.ts`。

## v2.2.0–v2.3.0 新增测试（+5 个测试文件）

| 测试 | 覆盖内容 | 对应 digest |
|---|---|---|
| `test/core/router-skill.test.ts` | `/openspec` 路由技能及 `references/` 在项目级与全局级的安装、刷新、修复与空 profile 卸载 | `../workflows/00-overview.md`、`../mechanisms/02-tool-delivery.md` |
| `test/core/lifecycle.test.ts` | `lifecycle:` 严格 fail-closed 配置解析校验、Store 指针边界、`resolveLifecycleActions` 与 `loadOperationLifecycle` | `../system/05-lifecycle-总览.md`、`../spec_cli/03-workflow-runtime-api.md` |
| `test/commands/lifecycle.test.ts` | `openspec lifecycle actions [--at <hook>] [--json] [--store]` 文本与 JSON 输出及错误码 | `../spec_cli/02-machine-facing-cli.md`、`../spec_cli/07-command-io-matrix.md` |
| `test/core/templates/apply-lifecycle-checkpoints.test.ts` | `apply` 消费 `before`/`completed`/`lifecycleError` 及 `verify` 忽略 Apply 生命周期动作 | `../workflows/06-apply.md`、`../workflows/08-verify.md` |
| `test/core/templates/create-archive-lifecycle-checkpoints.test.ts` | Create（`new`/`propose`/`explore`/`ff`/`onboard`）与 Archive（`archive`/`bulk-archive`）检查点合约（**已在 v2.4.1 `198a4077` 删除**） | `../workflows/00-overview.md`、`../workflows/09-archive.md` |

## v2.5.0 新增测试

| 测试文件 | 覆盖什么 |
|---|---|
| `test/core/templates/apply.test.ts` | Apply skill 读 `trackingFiles`、循环结束重跑一次 apply |
| `test/utils/edit-yaml.test.ts` | `changeSettings` 保真写入与新键位置 |

## v2.4.1–v2.4.2 测试精简与加固

- **`198a4077` 删除的 25 个历史测试文件**（冗余 provider、legacy delivery、prose 断言；上表历史行若提及均以本清单为准）：
  - `test/apply-docs-claims.test.ts`、`test/explore-docs-claims.test.ts`、`test/init-store-docs-claims.test.ts`、`test/skills-docs-claims.test.ts`
  - `test/core/command-generation/{adapters,generator,invocation,registry,types,yaml}.test.ts`（6 个）
  - `test/core/shared-ide-restart.test.ts`、`test/core/shared/profile-workflow-references.test.ts`、`test/core/shared/skill-paths.test.ts`、`test/core/warp.test.ts`
  - `test/core/templates/{apply-defer-guardrail,apply-lifecycle-checkpoints,archive-existing-target,bulk-archive-existing-target,create-archive-lifecycle-checkpoints,glob-path-bounding,list-json-contract,spec-inventory,update-change,verify-change-delta-operations,verify-change}.test.ts`（11 个）
- **新增/扩写重点覆盖**：`test/core/global-skills.test.ts`（编辑保护三态、`--force`、`--tools` 不批准、explore references 安装）、`test/core/init.test.ts` & `test/core/project-skills-scope.test.ts`（`skillsScope: project` 记忆、原子写、anchor/alias 保护、fail-closed）、`test/core/update.test.ts` & `test/core/router-skill.test.ts`（`globalSkills` dry-run、router `project-config.md`）、`test/cli-e2e/startup-modules.test.ts`（config 只读快路径加载面）、`test/core/templates/project-root-guard.test.ts` & `skill-templates-parity.test.ts`（explore 独立精简守卫与新 reference parity）、`b63cc4fb`（`config-edit.test.ts`/`store-git.test.ts` 不再替换 `process.env` 对象）。
