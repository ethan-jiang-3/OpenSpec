# Plan 17：OpenSpec v2.4.2 完全同步计划

> 本文件是可中断、可恢复的执行账本。同步期间发现一项、完成一项、验证一项，就在对应 checkbox 和进度日志中登记；不能只改正文而不更新本计划。
>
> **本计划的范围只有 `v2.4.0` → `v2.4.2`**（一次性跨过 `v2.4.1`，不单独钉中间 tag）。`v2.4.2` 之后 `upstream/main` 上的提交一律不纳入本计划与 0018 的记录范围。

## 当前状态

- **计划状态**：计划已创建，Phase 0 待执行
- **本地分支**：`ethan`（工作区干净；`origin/ethan` 落后本地 17 个提交，待本轮资料提交后一并推送）
- **旧基线**：OpenSpec `v2.4.0`，tag/commit `ba2f20bb`（2026-12-11 22:29 UTC 发布）
- **目标基线**：OpenSpec `v2.4.2`，tag/commit `f90c4279`（2026-12-21 18:33 UTC 发布）
- **upstream 区间**：`ba2f20bb..f90c4279`
- **提交数量**：16（含 2 个 Version Packages：`28818247`=v2.4.1，`4f28a56a`=v2.4.2）
- **源码规模**：全区间 110 files，+2997/−11737（大头是测试精简：`198a4077` 删冗余测试 + `_plan-16` 时代测试瘦身延续）；纯源码（`src`/`skills`/`bin`/`scripts`/`build.js`/`package.json`，不含 test/website）29 files，+920/−835
- **范围纪律**：只认 `v2.4.2` 这个 tag，tag 之外的提交一律不纳入本计划
- **合入方式**：[`_runbook/sync-upstream.sh`](./_runbook/sync-upstream.sh) `v2.4.2`（squash 覆盖，无 merge commit、无 upstream 血缘）
- **与 plan-16 的关系**：plan-16 仅剩 E6 人工复核未完成。按用户 2026-12-13 指示先推进 v2.4.2 同步；E6 不阻塞本计划，复核责任仍待人工，Phase B 回填 explore 相关资料时顺带核对 plan-16 产出

## 状态图例

- `[ ]` 未开始
- `[-]` 进行中；同一阶段最多保留一个 `[-]`
- `[x]` 已完成并满足该项完成标准
- `[~]` 已核实无需修改；必须在条目后写明依据
- `[!]` 有阻塞；必须在「阻塞与决策」中记录现象、证据和恢复入口

## 中断恢复协议

1. 将正在执行的唯一条目标记为 `[-]`，不要把未验收工作标成 `[x]`。
2. 在「进度日志」记录最后完成的文件、尚未完成的文件、已运行的验证及结果。
3. 恢复时先复核：`git diff --diff-filter=MD v2.4.2 HEAD`（Phase 0 完成后）必须为空；若不为空，先查清是谁改了上游路径，再继续。
4. 若发现计划漏项，先追加 checklist，再继续编辑。
5. **Phase 0 完成并提交 `chore: sync upstream v2.4.2` 后，Phase A–D 严禁再动 `src/`、`test/`、`scripts/`、`bin/`、`package.json`**；只改三套资料与本计划。
6. 环境注意：本机 pnpm 的 store 与 `node_modules/.modules.yaml` 记录不一致，直接 `pnpm install --frozen-lockfile` 会因无 TTY 拒绝清空 `node_modules`。用 `CI=true pnpm install --frozen-lockfile --store-dir /Users/bowhead/OpenSpec/.pnpm-store/v10`。
7. **本轮 lockfile 必然变更**：`bedc65de`、`f0c26a95` bump 了生产依赖（含 minimatch、@types/node），与 plan-16 的"依赖零变更"不同，install 会实际装包，不能跳过。
8. 中文路径 diff 一律加 `-c core.quotepath=false`；bash 里中文标点紧跟变量名要写 `${TAG}，`。

---

## 一、同步原则（继承 0013–0017）

1. **只新增 squash**：`git fetch upstream --tags` + 同步脚本（内部 `git merge --squash v2.4.2`），不新增真正的 `merge` 或 `rebase`。
2. **三步验收（合并暂存区提交前必跑，脚本已内置）**：
   ```bash
   git diff --name-only --diff-filter=U                                        # 1) 冲突必须为 0（冲突一律取上游）
   git diff --diff-filter=MD --name-only v2.4.2                                # 2) 自动合并漂移必须为空（否则 git checkout v2.4.2 -- <path>）
   git -c core.quotepath=false diff --name-only v2.4.2 HEAD \
     | grep -vE '^(_digested|_faq_on_digested|_openspec_handbook)/|^CONTEXT\.md$'  # 3) 必须为空
   ```
3. **本版核心变化概念（初核自上游 CHANGELOG 与 diff，Phase A 精校定稿）**：
   - **Explore 技能瘦身（2.4.2 #2454，唯一 feat）**：`skills/openspec-explore/SKILL.md` 从约 3300 词减到约 1400 词（模板 `src/core/templates/workflows/explore.ts` −316 行）；"创建 change"与"项目未初始化恢复"两块移入新 reference `references/create-change.md`、`references/project-recovery.md` 按需加载；保留口径：仍不写代码、写规划文件前仍先确认、stores/custom schemas/Create lifecycle actions 规则保留（更精炼）。上游明确要求升级后跑 `openspec update` 刷新已装技能。
   - **全局技能编辑保护（2.4.1 #2418）**：`init`/`update` 丢弃用户编辑过的全局技能前必须询问，除非 `--force`；`--dry-run` 将全局技能变化单独报告。新模块 `src/core/global-skill-changes.ts`（+99 行），`global-skills.ts`、`skill-installer.ts`、`update.ts`、`update-plan.ts` 配合改动。
   - **`init --scope project` 记忆（2.4.1 #2413）**：显式选择的 project skill scope 写入项目配置，`update` 不再重复问；存量项目跳过 welcome 界面直达工具选择。核心在 `project-skills-scope.ts`（+86）与 `init.ts`。
   - **config 读取提速（2.4.1 #2417，perf）**：`config path`/`config list`/`config get` 把校验与工具发现移出读取路径——新增 `src/commands/config-read.ts`（+63），`config-schema.ts` 拆出 `config-values.ts`（+92），`config-schema.ts` 相应 −98。
   - **技能新增 config.yaml 编辑指引（2.4.1 #2414）**：`skills/openspec/SKILL.md` +14 行、新 `references/project-config.md`（+22）、`references/answers.md` 微调；指导 agent 编辑 `openspec/config.yaml` 时区分"共享约束 / 单一 artifact 规则 / apply·archive 指引"。router 模板与 `workflows/project-config.ts` 模板同步 +19/+23。
   - **发版基建（2.4.1 `05124771`）**：修复 Changesets 发版 tag 缺 `v` 前缀问题。即 0017 记录过的"tag 后 main 提交，按约定不纳入"那条，随 `v2.4.1` 正式入版，本轮自然吸收。
   - **无行为面影响（8 提交）**：依赖 bump 4（`bedc65de`/`57be5891`/`f0c26a95`/`28c09f2a` 属 CI）、测试清理与加固 2（`198a4077`/`b63cc4fb`）、community docs 1（`3a369962` ks-gated schema）、CI 1（`a04e28d4`）。

---

## 二、执行阶段

### Phase 0：源码同步与门禁验证

- [ ] 0.1 预检（已于 2026-12-13 完成）：`git status -sb` 干净在 `ethan`；`git diff --stat v2.4.0 HEAD -- src scripts test bin build.js package.json` 为空；`git fetch upstream --tags` 后 `v2.4.2`=`f90c4279` 在本地；`node bin/openspec.js --version`=`2.4.0`
- [ ] 0.2 `./_digested/_change_log/_runbook/sync-upstream.sh v2.4.2`（计划模式）核对行为面报告，确认改动分组符合预期后 `--apply` 执行 squash 覆盖
- [ ] 0.3 脚本三轮验收通过：冲突 0、`--diff-filter=MD` 为空、非资料路径差异为空
- [ ] 0.4 门禁：`CI=true pnpm install --frozen-lockfile --store-dir .pnpm-store/v10`（lockfile 有实际变更，见恢复协议第 7 条）、`pnpm build` 通过、`pnpm test` 全绿、`node bin/openspec.js --version` = `2.4.2`；记录测试数（预期较 2.4.0 的 7174 显著减少，`198a4077` 删了大量模板/交付测试）
- [ ] 0.5 源码同步单独提交：`chore: sync upstream v2.4.2`（脚本 `--commit` 自动做；不推送 `upstream`）

### Phase A：upstream 行为审计 → `_change_log/0018-v2.4.0-to-v2.4.2.md`

- [ ] A1 产出 `0018-v2.4.0-to-v2.4.2.md`：覆盖区间全部 16 个提交，附三套资料影响矩阵（🔴 必改 / 🟡 核实 / 🟢 无影响）
- [ ] A2 源码精校（对照真实源码核实结构、签名、状态与边界）：
  - `src/core/global-skill-changes.ts`、`global-skills.ts`、`skill-installer.ts`、`update.ts`、`update-plan.ts`：全局技能保护的判定来源（指纹？diff？）、询问与 `--force` 语义、dry-run `asks` 的新条目形态
  - `src/core/project-skills-scope.ts`、`init.ts`：scope 记忆写到哪个文件哪个字段、存量项目跳过 welcome 的条件
  - `src/commands/config-read.ts`、`config-values.ts`、`config-schema.ts`：哪些校验/工具发现被移出读取路径、行为差异边界（错误报法是否变化）
  - `src/core/templates/workflows/explore.ts`、`skills/openspec-explore/*`：瘦身后的 SKILL 结构、两个新 reference 的内容与触发条件
  - `src/core/templates/workflows/router.ts`、`project-config.ts`、`skills/openspec/SKILL.md`、`skills/openspec/references/project-config.md`：config.yaml 编辑指引的分章口径
- [ ] A3 checkpoint：影响矩阵给出每套资料分级，标注 Phase B–D 强制处理项

### Phase B：`_digested/` 更新

- [ ] B1 `workflows/` explore 相关章节（🔴）：瘦身后的结构、references 按需加载、保留口径（不写代码、写入前确认、stores/schemas/lifecycle 规则）
- [ ] B2 `spec_cli/` init/update/config 章节（🔴）：全局技能保护询问与 `--force`、`update --dry-run --json` 的 `asks` 扩展、`init --scope project` 记忆、`config path/list/get` 提速（口径轻记）
- [ ] B3 `system/`/`mechanisms/` 中涉及技能内容与 router 的部分（🟡）：config.yaml 编辑指引对 agent 契约的影响面核实
- [ ] B4 `_coverage/`（🟡）：src/specs/tests 覆盖数刷新（测试文件因 `198a4077` 等大幅精简，`doc-assertions.md` 补本轮可机械验证断言）
- [ ] B5 其余目录核实 + checkpoint：机械全库校验 `无效 sha: 0`、`失效链接: 0`

### Phase C：`_faq_on_digested/` 更新

- [ ] C1 `12_upstream-roadmap-and-issues`（🟡）：版本表补 `v2.4.1`、`v2.4.2`，链接 `0018`
- [ ] C2 `16_upgrade-openspec-cli-and-projects`（🔴）：升级到 2.4.2 后必须 `openspec update` 刷新技能（上游官方口径）；被编辑过的全局技能在升级时会先询问（`--force` 语义）；`init --scope project` 不再重复问
- [ ] C3 `13_how_to_design_maintain_config_yaml`（🟡）：技能侧新增的 config.yaml 编辑指引口径；其余目录核实为主
- [ ] C4 checkpoint：抽查 C1–C3，确认无过时口径

### Phase D：`_openspec_handbook/` 更新

- [ ] D1 `00-index.md` & `README.md`（🔴）：版本表升版、changelog 补 `v2.4.1`/`v2.4.2`、CLI 速查表核实（无新命令，预期仅版本行）
- [ ] D2 Explore 相关章节（🔴）与 `21`/`23` config 两章核实（🟡）：Explore 瘦身口径、config.yaml 编辑指引
- [ ] D3 `99-FAQ-常见问题.md`（🟡）：升级后刷新技能提醒、全局技能保护
- [ ] D4 其余章节核实 + checkpoint：全文无自相矛盾版本口径、相对链接 0 断链

### Phase E：验收与收尾

- [ ] E1 构建与版本核验：`pnpm build` 通过；`node bin/openspec.js --version` = `2.4.2`
- [ ] E2 三套资料与 `package.json` 版本一致性核对（`2.4.2`）
- [ ] E3 更新 `_change_log/README.md`（当前工作状态表 + 目录索引新增 `0018` 与 `_plan-17`）；`_digested/README.md` SSOT 基线行升到 `v2.4.2`（**Phase B–D 全部完成后才改**，避免资料未对齐而基线先行）
- [ ] E4 评估 `_runbook-machine-upgrade.md`：本机 14 个消费项目在 `2.1.1`；补 2.4.2 升级提示（全局技能保护、升级后 `openspec update` 刷新）
- [ ] E5 资料提交（不推送 `upstream`），并复核 `git diff --diff-filter=MD v2.4.2 HEAD` 为空
- [ ] E6 交人复核

## 阻塞与决策

| 时间 | 现象 | 证据 | 恢复入口 |
|------|------|------|----------|
| （暂无） | | | |

## 进度日志

- **2026-12-13 计划创建**：应用户指示将基线从 `v2.4.0` 推进到 `v2.4.2`。预检通过：`ethan` 工作区干净、`v2.4.0` 基线源码零改动、`v2.4.2`（`f90c4279`）已在本地。区间 16 提交初核完成（详见「同步原则」第 3 条），行为面变化集中在 Explore 瘦身与 init/update/config 三处修复。plan-16 的 E6 人工复核仍待人工，不阻塞本计划。下一步：Phase 0 计划模式跑 `sync-upstream.sh v2.4.2`。
