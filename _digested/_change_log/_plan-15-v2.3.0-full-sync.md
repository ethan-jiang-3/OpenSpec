# Plan 15：OpenSpec v2.3.0 完全同步计划

> 本文件是可中断、可恢复的执行账本。同步期间发现一项、完成一项、验证一项，就在对应 checkbox 和进度日志中登记；不能只改正文而不更新本计划。
>
> **本计划的范围只有 `v2.1.1` → `v2.3.0`**（含 `v2.2.0` 与 `v2.3.0`）。`v2.3.0` 之后 `upstream/main` 上未发版的提交（如 `7413e414` `docs(lifecycle)`）不纳入本计划与 0016 的记录范围。

## 当前状态

- **计划状态**：Phase 0–E 全部完成，仅剩 E6 交人复核
- **本地分支**：`ethan`（源码同步提交 `61894a1e`；文档同步随后单独提交）
- **旧基线**：OpenSpec `v2.1.1`，tag/commit `0c737dc1`
- **目标基线**：OpenSpec `v2.3.0`，tag/commit `1cd87c4e`（2026-12-02 UTC 发布）
- **upstream 区间**：`0c737dc1..1cd87c4e`
- **提交数量**：23（含 2 个 Version Packages：`f1cd852f`=2.2.0、`1cd87c4e`=2.3.0）
- **源码规模**：162 files changed，6117 insertions(+)，1355 deletions(-)
- **范围纪律**：只认 `v2.3.0` 这个 tag，tag 之外的提交一律不纳入本计划
- **合入方式**：`git merge --squash v2.3.0`，无 merge commit、无 upstream 血缘

## 状态图例

- `[ ]` 未开始
- `[-]` 进行中；同一阶段最多保留一个 `[-]`
- `[x]` 已完成并满足该项完成标准
- `[~]` 已核实无需修改；必须在条目后写明依据
- `[!]` 有阻塞；必须在「阻塞与决策」中记录现象、证据和恢复入口

## 中断恢复协议

1. 将正在执行的唯一条目标记为 `[-]`，不要把未验收工作标成 `[x]`。
2. 在「进度日志」记录最后完成的文件、尚未完成的文件、已运行的验证及结果。
3. 恢复时先复核：`git diff --diff-filter=MD v2.3.0 HEAD`（Phase 0 完成后）必须为空；若不为空，先查清是谁改了上游路径，再继续。
4. 若发现计划漏项，先追加 checklist，再继续编辑。
5. **Phase 0 完成并提交 `chore: sync upstream v2.3.0` 后，Phase A–D 严禁再动 `src/`、`test/`、`scripts/`、`bin/`、`package.json`**；只改三套资料与本计划。

---

## 一、同步原则（继承 0013–0015）

1. **只新增 squash**：`git fetch upstream --tags` + `git merge --squash v2.3.0`，不新增真正的 `merge` 或 `rebase`。
2. **三步验收（合并暂存区提交前必跑）**：
   ```bash
   git diff --name-only --diff-filter=U                                    # 1) 冲突必须为 0（冲突一律取上游）
   git diff --diff-filter=MD --cached v2.3.0                               # 2) 自动合并漂移必须为空（否则 git checkout v2.3.0 -- <path>）
   git diff --cached --name-only --diff-filter=A -- . ":!_*" ":!CONTEXT.md" # 3) 上游路径上的“新增”必须为 0（否则 git rm）
   ```
3. **本版核心新增概念（已对照源码定稿）**：
   - **`/openspec` Router Skill（v2.2.0）**：新增统一路由技能（`src/core/templates/workflows/router.ts`）及 `references/{answers,where-things-stand}.md`，同时保留各独立 skill 的 tab 补全快捷方式；只要 profile 非空就随行安装（共 13 个技能）。
   - **Lifecycle Actions（v2.3.0）**：新增生命周期动作基础设施（`src/core/lifecycle.ts`、`src/commands/lifecycle.ts`、`src/core/templates/workflows/create-checkpoint.ts`），支持配置、严格 fail-closed 校验、`openspec lifecycle actions` / `openspec instructions create` CLI、动态投递，并在 `new` / `propose` / `explore` / `ff` / `onboard` / `apply` / `archive` / `bulk-archive` 中接入 Create / Apply / Archive 检查点（`verify` 显式忽略）。
   - **Skills & Update 行为收紧（v2.3.0）**：project-local `update` 不再改动全局 skills（`#2332`）；skill 缺失时停止用 CLI 步骤替代（`#2328`）；恢复 update archive 交接并澄清 CLI merge 维护模式（`#2326`）。

---

## 二、执行阶段

### Phase 0：源码同步与门禁验证

- [x] 0.1 确认本地工作区干净且上游路径无改动：`git status -sb` 与 `git diff --stat v2.1.1 HEAD -- src scripts test bin build.js package.json` 均为空
- [x] 0.2 执行 `git merge --squash v2.3.0`，冲突文件一律取上游版本（`git checkout --theirs` + `git add`）
- [x] 0.3 跑通「三步验收」命令，清理任何合并漂移或上游已删文件残留
- [x] 0.4 执行门禁：`CI=true pnpm install --frozen-lockfile && pnpm run build` 全绿，且 `node bin/openspec.js --version` 输出 `2.3.0`（说明：`VITEST_MAX_WORKERS=3 pnpm test` 跑完 254 个测试文件，251 passed / 1 skipped / 2 个 `--tools all` 并发超时；单独复跑该 2 个文件全绿；串行复跑跑到 11/254 全绿后应用户要求停下集中精力同步文档）
- [x] 0.5 单独提交源码同步：`git commit -m "chore: sync upstream v2.3.0"`（`61894a1e`，未推送 `upstream`）

### Phase A：upstream 行为审计 → `_change_log/0016-v2.1.1-to-v2.3.0.md`

- [x] A1 产出 `0016-v2.1.1-to-v2.3.0.md`：覆盖 `v2.2.0` 与 `v2.3.0` 全部 23 个提交，附三套资料影响矩阵
- [x] A2 源码精校（对照真实源码核实结构、签名、状态与边界）：
  - `src/core/templates/workflows/router.ts` 与 `skills/openspec-*/SKILL.md`：`/openspec` 路由器结构、references 加载与技能快捷方式关系
  - `src/core/lifecycle.ts` & `src/commands/lifecycle.ts`：Lifecycle Actions 配置格式（`openspec/config.yaml`）、校验规则、CLI 子命令、动态投递机制
  - `src/core/templates/workflows/{create-checkpoint,propose,new-change,apply-change,verify-change,archive-change,bulk-archive-change}.ts`：Create / Apply / Archive 检查点触发时机与 `verify` 忽略语义
  - `src/core/update.ts` & `src/core/global-skills.ts` & `src/core/skill-installer.ts`：project-local `update` 与 global skills 隔离、`#2328` 停止 CLI 替代、`#2326` update archive 交接
  - `src/commands/validate.ts` & `src/core/project-config.ts` & `src/cli/index.ts`：校验与配置解析新增字段
- [x] A3 checkpoint：`0016` 完成，影响矩阵给出每套资料的分级（🔴 必改 / 🟡 核实 / 🟢 无影响）

### Phase B：`_digested/` 更新

- [x] B1 `README.md`：SSOT 基线行 → `v2.3.0`（`1cd87c4e`）
- [x] B2 `system/06-源码地图与扩展点.md`（🔴）：补充 `lifecycle.ts`、`commands/lifecycle.ts`、`workflows/router.ts`、`workflows/create-checkpoint.ts` 等新模块与扩展点
- [x] B3 `system/05-lifecycle-总览.md` & `spec_cli/`（🔴）：补充 Lifecycle Actions（配置、CLI、检查点与动态投递）、`openspec lifecycle actions`、`openspec instructions create` 及 `validate`/`update`/`archive` 变更
- [x] B4 `mechanisms/`（🟡）：核实 `04-workflow-templates.md`、`02-tool-delivery.md` 中的 router skill、多文件 `references/` 哈希与 `update` 作用域隔离
- [x] B5 `workflows/`（🔴）：更新 `00-overview.md`（`/openspec` router）及受影响的 workflow 文档（`01`/`02`/`03`/`05`/`06`/`08`/`09`/`10`/`11`/`12`）
- [x] B6 `_coverage/`（🟡）：更新 `tests-coverage.md` / `src-coverage.md` / `specs-coverage.md` / `doc-assertions.md` 计数与新增覆盖说明
- [x] B7 checkpoint：机械全库校验 `无效 sha: 0`、`失效链接: 0`

### Phase C：`_faq_on_digested/` 更新

- [x] C1 `12_upstream-roadmap-and-issues`（🔴）：版本表补充 `v2.2.0` / `v2.3.0`，链接 `0016`，更新 2.0 路线图第 5 步状态
- [x] C2 `13_how_to_design_maintain_config_yaml`（🔴）：补充 Lifecycle Actions 在 `config.yaml` 中的配置方式、独立严格解析与 Store 边界
- [x] C3 `16_upgrade-openspec-cli-and-projects`（🟡）：补充 2.2/2.3 升级注意事项（`expectedSkillFiles`、`references/`、project-local `update` 隔离等）
- [~] C4 其余目录核实并写依据——`01`–`11`、`14`、`15`、`17`、`18` 不涉及 router skill、Lifecycle Actions 或 project-local `update` 作用域变化，无需改动
- [x] C5 checkpoint：抽查 C1–C3，确认无过时口径

### Phase D：`_openspec_handbook/` 更新

- [x] D1 `00-index.md` & `README.md`（🔴）：版本表升至 `v1.17` / `2.3.0`，changelog 补充 `v1.17`，更新技能表与 CLI 速查表
- [x] D2 `20-高级-openspec-的软件开发生命周期思想.md` & `23-高级-config-yaml-怎么写到真正好用.md`（🔴）：融入 Lifecycle Actions 与检查点机制
- [x] D3 `50-实战-claude-code-里的-openspec-到底怎么落地.md` & `99-FAQ-常见问题.md` & `90-附录-给机器看的-agent-协议.md`（🔴）：补充 `/openspec` 路由、Lifecycle Actions 用法（Q27j）、project-local `update` 隔离与 `instructions create` / `lifecycle` 协议
- [x] D4 其余章节核实并写依据（`01`、`51`、`52`、`54` 版本注记同步为 `2.3.0`，其余概念章无需修改）
- [x] D5 checkpoint：全文检索无自相矛盾版本口径，相对链接 0 断链

### Phase E：验收与收尾

- [x] E1 构建与版本核验：`pnpm run build` 通过；`node bin/openspec.js --version` = `2.3.0`
- [x] E2 三套资料与 `package.json` 版本一致性核对（`2.3.0`）
- [x] E3 更新 `_change_log/README.md`（当前工作状态表 + 目录索引新增 `0016` 与 `_plan-15`，并将 `_plan-01`–`_plan-09` 统一为两位数命名）
- [x] E4 评估 `_runbook-machine-upgrade.md`：本机 14 个消费项目已在 `2.1.1`，是否继续升到 `2.3.0` 留待用户按需触发 `npm install -g @fission-ai/openspec@latest` 与 `openspec update`
- [x] E5 资料提交（不推送 `upstream`），并复核 `git diff --diff-filter=MD v2.3.0 HEAD` 为空
- [ ] E6 交人复核

## 阻塞与决策

| 时间 | 现象 | 证据 | 恢复入口 |
|------|------|------|----------|
| （暂无） | | | |

## 进度日志

- **2026-12-05 计划创建**：执行 `git fetch upstream --tags` 确认上游已发布 `v2.2.0`（`f1cd852f`，2026-11-24）与 `v2.3.0`（`1cd87c4e`，2026-12-02）。本地 `ethan` 分支工作区干净，上游路径相对 `v2.1.1` 零差异，具备直接执行 Phase 0 的条件。
- **2026-12-05 源码同步与资料对齐完成**：
  - Phase 0：`git merge --squash v2.3.0`，冲突全部取上游、三步验收清零，提交 `61894a1e`（`chore: sync upstream v2.3.0`），`pnpm run build` 与 `node bin/openspec.js --version`（`2.3.0`）通过。
  - `_plan-01`–`_plan-09` 统一重命名为两位数序号，并更新 `0004`–`0007`、`0011`、`_plan-07`、`_plan-14`、`README.md` 内全部引用。
  - Phase A–D：产出 `0016-v2.1.1-to-v2.3.0.md`，完成 `_digested/`、`_faq_on_digested/` 与 `_openspec_handbook/`（升至 `v1.17`）全部受影响文档对齐 `v2.3.0`；全库机械校验 `无效 sha: 0`、`失效链接: 0`。当前仅剩 E6 交人复核。
