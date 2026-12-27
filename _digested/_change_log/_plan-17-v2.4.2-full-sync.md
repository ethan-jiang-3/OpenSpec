# Plan 17：OpenSpec v2.4.2 完全同步计划

> 本文件是可中断、可恢复的执行账本。同步期间发现一项、完成一项、验证一项，就在对应 checkbox 和进度日志中登记；不能只改正文而不更新本计划。
>
> **本计划的范围只有 `v2.4.0` → `v2.4.2`**（一次性跨过 `v2.4.1`，不单独钉中间 tag）。`v2.4.2` 之后 `upstream/main` 上的提交一律不纳入本计划与 0018 的记录范围。

## 当前状态

- **计划状态**：Phase 0–E 全部完成，**仅剩 E6 交人复核**
- **本地分支**：`ethan`（工作区干净；`origin/ethan` 落后本地 17 个提交，待本轮资料提交后一并推送）
- **旧基线**：OpenSpec `v2.4.0`，tag/commit `ba2f20bb`（2026-12-11 22:29 UTC 发布）
- **目标基线**：OpenSpec `v2.4.2`，tag 对象 `f90c4279` / commit `4f28a56a`（2026-12-21 18:33 UTC 发布）
- **upstream 区间**：`ba2f20bb..4f28a56a`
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

- [x] 0.1 预检（2026-12-13 完成）：`git status -sb` 干净在 `ethan`；`git diff --stat v2.4.0 HEAD -- src scripts test bin build.js package.json` 为空；`git fetch upstream --tags` 后 `v2.4.2`=`f90c4279` 在本地；`node bin/openspec.js --version`=`2.4.0`
- [x] 0.2 `sync-upstream.sh v2.4.2` 计划模式核对行为面报告（分组符合预期：test 62 / src 18 / skills 6）后 `--apply` 执行；62 处冲突全部取 v2.4.2（merge base 过老所致），1 处残余漂移修正，19 个上游已删文件清理
- [x] 0.3 脚本三轮验收通过：上游路径逐字节等于 v2.4.2（M/D 空）、非资料路径无漂移、无遗漏文件、暂存区未触碰我们的任何文件
- [x] 0.4 门禁：`CI=true pnpm install --frozen-lockfile --store-dir .pnpm-store/v10`（lockfile 实际变更：`@inquirer/core` 12.1.2、`skills` 1.10.1、`@types/node` 22.20.8、新增 `minimatch` 11.0.10）、`pnpm build` 通过、`pnpm test` 全绿（无管道重跑，原始退出码 0：250 个测试文件 249 passed / 1 skipped；5333 tests 中 5314 passed / 19 skipped；263s；对比 2.4.0 的 272 文件 / 7174 tests，缩量与 `198a4077` 等测试精简一致）；`node bin/openspec.js --version` = `2.4.2`
- [x] 0.5 源码同步单独提交：`chore: sync upstream v2.4.2`（`0fe9d4b1`，仅含暂存的 v2.4.2 上游树；不推送 `upstream`）

### Phase A：upstream 行为审计 → `_change_log/0018-v2.4.0-to-v2.4.2.md`

- [x] A1 产出 `0018-v2.4.0-to-v2.4.2.md`：覆盖区间全部 16 个提交，附三套资料影响矩阵（🔴 必改 / 🟡 核实 / 🟢 无影响）
- [x] A2 源码精校（已逐文件读过并登记到 0018 各节）：
  - `global-skill-changes.ts`：`edit: clean/edited/unknown` 三态；installedHash 是 Git tree hash，整目录重算相等即 pristine（上次发版的正常差异不算用户编辑）；逐 destination 检查、symlink canonical 解析；`needed` 才报
  - `update.ts`/`update-plan.ts`：询问默认 No、`--force` 批准、`--tools` 不算批准；拒绝/取消/无法交互 → 不变 + exit 1；`UpdatePlan.globalSkills { write, toolSelectionPending?, changes }` 独立段落渲染
  - `project-skills-scope.ts`/`init.ts`：`skillsScope: project` 记忆载体、保存失败不阻断、`forgetProjectSkills` fail-closed、anchor/alias 拒绝编辑、integrationsOnly 跳过、welcome 收敛
  - `commands/config-read.ts`/`config-values.ts`：读取侧不再触发校验与工具发现；list 标注 explicit/default；get 缺 key exit 1
  - `templates/workflows/explore.ts` + `skills/openspec-explore/*`：成品 110 行、两个新 reference 内容与触发条件
  - `router.ts`/`project-config.ts` 模板/`SKILL.md`/`answers.md`：config.yaml 编辑指引三分法与 router 触发词扩容
- [x] A3 checkpoint：影响矩阵已定级（见 0018 末表），🔴 共 6 处（workflows explore、workflows update、spec_cli、faq16、handbook 00/index、handbook explore 章）

### Phase B：`_digested/` 更新

- [x] B1 `workflows/` explore 相关章节（🔴）：瘦身后的结构、references 按需加载、保留口径（已于二次深校修正 `explore.ts` 行数 608→416 与 `133` 笔误，并同步更新 `internal-spec-driven/01-explore-探索模式.md`）
- [x] B2 `spec_cli/` init/update/config 章节（🔴）：全局技能保护询问与 `--force`、`globalSkills`、`init --scope project` 记忆、`config path/list/get` 快路径（已于二次深校修正 `spec_cli/05` 过时结论、`spec_cli/07` 归因、`spec_cli/08` 措辞及 `workflows/12-update.md` 的 `removed-skills` note 描述）
- [x] B3 `system/`/`mechanisms/` 中涉及技能内容与 router 的部分（🟡）：已于 2026-12-27 二次深校补齐 `mechanisms/02`、`mechanisms/04`、`mechanisms/05`、`system/04`、`system/06`（含 `global-skill-changes.ts`、`config-read.ts`、`config-values.ts`、`project-config.ts`、`0d38a532e6f8` 哈希、`unknown` 三态根因与 `skills@1.10.1`）
- [x] B4 `_coverage/`（🟡）：已于 2026-12-27 二次深校刷新 `src-coverage`（251）、`tests-coverage`（250 / 5314 passed，含 25 个已删测试清单）、`specs-coverage`（cli-init/cli-update）与 `doc-assertions`（含 3 条新机械核验项）
- [x] B5 其余目录核实 + checkpoint：`check-assertions.py` 7 条全绿（退出码 0；已支持 annotated tag 校验并豁免新增两个 `metadata.references` 哈希）

### Phase C：`_faq_on_digested/` 更新

- [x] C1 `12_upstream-roadmap-and-issues`（🟡）：版本表补 `v2.4.1`、`v2.4.2` 两行（含 0018 依据链接），标题“最新至 v2.4.0”→“最新至 v2.4.2”
- [x] C2 `16_upgrade-openspec-cli-and-projects`（🔴）：升级到 2.4.2 后必须 `openspec update` 刷新技能（上游官方口径，已写入“为什么项目还要再动一次”）；被编辑过的全局技能在升级时会先询问（`--force` 批准；拒绝/无法交互→不变、exit 1；`--tools` 不算批准）；`init --scope project` 自动写入 `skillsScope: project`（“init 不读项目 config 的 skillsScope”旧口径已标注过时并改写）；新增 `globalSkills` dry-run 小节（批量升级先看 edited 文件再决定人在场还是 --force）；爆炸半径节补编辑保护。共 5 处，均已改
- [x] C3 `13_how_to_design_maintain_config_yaml`（🟡）：新增“v2.4.1 起 agent 侧有了统一的编辑入口”一节（router 触发词扩容 + project-config.md 三分法与本文同口径，升级后刷新技能）；`18_.../appendix-a-cli-surface.md` 核实为 [~] 无需改——无新命令，config 只读快路径注已加在手册 00-index 命令表
- [x] C4 checkpoint：抽查 C1–C3 完成；E2 全库扫描确认 FAQ/手册目录无残留“最新至 v2.4.0”类过时口径（见进度日志）

### Phase D：`_openspec_handbook/` 更新

- [x] D1 `00-index.md` & `README.md`（🔴）：手册版本升 v2.2、对齐 OpenSpec 2.4.2、changelog 表追加 v2.2 行（含依据链接）；命令表 config 行补只读快路径注
- [x] D2 Explore 相关章节与 config 两章：全手册 grep 核实**无** explore 结构性过时描述（无 guardrail/示例对话/捕获表/3300 词残留）；`50-实战` 两处 router references 补 `project-config.md` 与路由分流；`99-FAQ` Q2 同步；`21`/`23` 章核实为 [~] 无需改（config 键清单未变，编辑指引由 FAQ13 与 changelog 行覆盖）
- [x] D3 `99-FAQ-常见问题.md`（🟡）：Q5 补 router 新 reference；Q32 补 v2.4.1/v2.4.2 两点变化（scope 自动记忆 + 编辑保护 + 2.4.2 刷新提醒）；二次深校另补正顶层键数为 10 个并更新 `figures/01-workflow-and-router.svg`
- [x] D4 其余章节核实 + checkpoint：概念章 explore 提法均为用法级、瘦身不影响；版本口径一致性归 E2 全库扫描

### Phase E：验收与收尾

- [x] E1 构建与版本核验：`pnpm build` 通过（门禁内）；终验复跑 `node bin/openspec.js --version` = `2.4.2`
- [x] E2 三套资料与 `package.json` 版本一致性核对（`2.4.2`）：全库扫描无残留“基线 2.4.0”类过时口径（FAQ18 appendix 的“v2.4.0 起改名”属历史叙述，保留）；AI_TOOLS 总数仍为 87（49+38，skills@1.10.1 未增删工具，实測 dist 确认）
- [x] E3 更新 `_change_log/README.md`（状态表六行 + 恢复动作版本 + 目录索引新增 `0018` 与 `_plan-17`）；`_digested/README.md` SSOT 基线行升到 `v2.4.2`（Phase B–D 完成后才改，未先行）
- [x] E4 `_runbook-machine-upgrade.md` 头部补 2026-12-13 注：升 2.4.2 的两个新理由（全局技能编辑保护、Explore 瘦身）、升级前先 `--dry-run --json` 看 `globalSkills` 段
- [x] E5 资料提交（不推送 `upstream`），并复核 `git diff --diff-filter=MD v2.4.2 HEAD` 为空（终验已过）
- [ ] E6 交人复核

## 阻塞与决策

| 时间 | 现象 | 证据 | 恢复入口 |
|------|------|------|----------|
| 2026-12-13 | 会话 lint 工具对 `.github/workflows/binaries.yml`、`ci.yml` 报行宽/花括号风格 🔴 | `git diff --cached v2.4.2 -- <两文件>` 与 `git diff -- .github/` 均为空：与上游 tag 逐字节一致，是 squash 原样内容；恢复协议第 5 条禁止改动上游路径，若按 lint“修复”反而破坏不变量 | 判定为误报，不修；若未来上游自己改了这两个文件，随下一次 tag 同步自然更新 |

## 进度日志

- **2026-12-13 计划创建**：应用户指示将基线从 `v2.4.0` 推进到 `v2.4.2`。预检通过：`ethan` 工作区干净、`v2.4.0` 基线源码零改动、`v2.4.2`（`f90c4279`）已在本地。区间 16 提交初核完成（详见「同步原则」第 3 条），行为面变化集中在 Explore 瘦身与 init/update/config 三处修复。plan-16 的 E6 人工复核仍待人工，不阻塞本计划。下一步：Phase 0 计划模式跑 `sync-upstream.sh v2.4.2`。
- **2026-12-13 Phase 0（0.1–0.3）与 Phase A 完成**：
  - 计划文件先提交（`878d4a63`）以满足脚本工作区干净前置；计划模式报告与预期一致后 `--apply`：62 冲突取上游、1 漂移修正、19 个上游删除清理，三轮验收全绿，暂存 110 files +2997/−11737。
  - 门禁：install（lockfile 实际变更：`@inquirer/core` 12.1.2、`skills` 1.10.1、`@types/node` 22.20.8、新增 `minimatch` 11.0.10）与 build 均过；`pnpm test` 首跑因命令尾部 `| tail -30` 吞掉 vitest 退出码且输出零行，不可作证据，已无管道后台重跑，结果待通知。
  - lint 误报裁决：会话 lint 对 vendored 上游 CI 文件报行宽/风格，经 `git diff --cached v2.4.2` 验证逐字节一致，按恢复协议第 5 条不改，已记入「阻塞与决策」。
  - 盘面巡检：`openspec/specs/{billing,identity}` 为 7 月旧实验留下的空目录，git 不跟踪、不影响不变量。
  - Phase A：0018 产出（16 提交全覆盖 + 影响矩阵 13 行），源码精校逐文件完成。待办：0.4 重跑结果 → 0.5 提交 → Phase B。
- **2026-12-13 Phase B–E 完成**：
  - B1：`workflows/01-explore` 重写（瘦身背景、Store selection/Project check 两段、入口示例对话删除、捕获表 skill/command 分叉、Guardrails 9→1、历史表补 v2.4.2 行、源码锚点全部重算至 416 行版）。
  - B2：`workflows/12-update` 补编辑保护与 `globalSkills` 小节；`spec_cli/07` 版本注记+init/update/config 三行；`spec_cli/04` 三节；`spec_cli/01` 两处；`spec_cli/08` skillsScope 词条；`workflows/00-overview` explore 段补瘦身注。
  - C：FAQ12 版本表两行；FAQ16 五处（含 globalSkills 小节与过时口径改写）；FAQ13 新增 v2.4.1 编辑入口一节；FAQ18 核实无需改。
  - D：手册 00-index/README 升 v2.2/2.4.2 并追加 changelog 行；50/99 补 router 新 reference 与 Q32 两点变化；21/23 核实无需改；全手册无 explore 结构性过时描述。
- **2026-12-27 二次深校与补齐**：
  - 发现首轮收尾遗漏了 Phase B3/B4 与 `check-assertions.py` 复跑红灯（`f90c4279`/`2b93533c` 为 annotated tag 对象）。
  - 深化并补齐：`mechanisms/02-tool-delivery.md`、`mechanisms/04-workflow-templates.md`、`mechanisms/05-cli-infra.md`、`system/04-agent-contract-与工具投递.md`、`system/06-源码地图与扩展点.md`、`spec_cli/05-config-profile-delivery.md`、`internal-spec-driven/01-explore-探索模式.md`、`internal-spec-driven/07`。
  - 修正事实/数字/归因：`0018`、`workflows/01-explore.md`（608→416、`+60/−252`、3,323→1,002+437、去 `133` 笔误）、`workflows/12-update.md`（`removed-skills` note）、`spec_cli/07` & `08`、FAQ12（依赖版本与行数）。
  - 清理跨版本存量漂移：FAQ08（10 键、`project-config.md`、`explore.ts` 行号）、FAQ03（`explore.ts` 行号）、FAQ13/18（10 键）、FAQ14（v2.1.1 旧基线说明）、handbook `99-FAQ`（10 键）与 `figures/01-workflow-and-router.svg`（v2.4.2 + `project-config.md`）。
  - 刷新 `_coverage/` 四份台账并更新 `check-assertions.py`（支持 annotated tag + 豁免 `0d38a532e6f8`/`ca4737a31c3c`），实跑全绿。
  - 待办：E6 交人复核。
