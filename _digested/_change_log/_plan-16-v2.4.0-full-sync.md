# Plan 16：OpenSpec v2.4.0 完全同步计划

> 本文件是可中断、可恢复的执行账本。同步期间发现一项、完成一项、验证一项，就在对应 checkbox 和进度日志中登记；不能只改正文而不更新本计划。
>
> **本计划的范围只有 `v2.3.0` → `v2.4.0`**。`v2.4.0` 之后 `upstream/main` 上的提交（`05124771` `fix: restore v-prefixed Changesets release tags`，只动 `pnpm-workspace.yaml` 与一个测试）不纳入本计划与 0017 的记录范围。

## 当前状态

- **计划状态**：Phase 0–E 全部完成，**仅剩 E6 交人复核**
- **本地分支**：`ethan`（源码同步提交 `4a0c7f0d`，已推送基线 `fb3d3326`）
- **旧基线**：OpenSpec `v2.3.0`，tag/commit `1cd87c4e`
- **目标基线**：OpenSpec `v2.4.0`，tag/commit `ba2f20bb`（2026-12-11 22:29 UTC 发布）
- **upstream 区间**：`1cd87c4e..ba2f20bb`
- **提交数量**：7（含 1 个 Version Packages：`ba2f20bb`=2.4.0）
- **源码规模**：141 files changed，13956 insertions(+)，541 deletions(-)
- **范围纪律**：只认 `v2.4.0` 这个 tag，tag 之外的提交一律不纳入本计划
- **合入方式**：`git merge --squash v2.4.0`，无 merge commit、无 upstream 血缘

## 状态图例

- `[ ]` 未开始
- `[-]` 进行中；同一阶段最多保留一个 `[-]`
- `[x]` 已完成并满足该项完成标准
- `[~]` 已核实无需修改；必须在条目后写明依据
- `[!]` 有阻塞；必须在「阻塞与决策」中记录现象、证据和恢复入口

## 中断恢复协议

1. 将正在执行的唯一条目标记为 `[-]`，不要把未验收工作标成 `[x]`。
2. 在「进度日志」记录最后完成的文件、尚未完成的文件、已运行的验证及结果。
3. 恢复时先复核：`git diff --diff-filter=MD v2.4.0 HEAD`（Phase 0 完成后）必须为空；若不为空，先查清是谁改了上游路径，再继续。
4. 若发现计划漏项，先追加 checklist，再继续编辑。
5. **Phase 0 完成并提交 `chore: sync upstream v2.4.0` 后，Phase A–D 严禁再动 `src/`、`test/`、`scripts/`、`bin/`、`package.json`**；只改三套资料与本计划。
6. 环境注意：本机 pnpm 的 store 与 `node_modules/.modules.yaml` 记录不一致，直接 `pnpm install --frozen-lockfile` 会因无 TTY 拒绝清空 `node_modules`。用 `CI=true pnpm install --frozen-lockfile --store-dir /Users/bowhead/OpenSpec/.pnpm-store/v10`（本地已填充，18s 完成）。
7. **下次同步起，Phase 0 直接用 [`_runbook/sync-upstream.sh`](./_runbook/sync-upstream.sh)**：一条命令完成 squash 覆盖、三轮验收与行为面报告。本轮的手工步骤保留在下面的 0.1–0.5 作为对照与出问题时的退路。

---

## 一、同步原则（继承 0013–0016）

1. **只新增 squash**：`git fetch upstream --tags` + `git merge --squash v2.4.0`，不新增真正的 `merge` 或 `rebase`。
2. **三步验收（合并暂存区提交前必跑）**：
   ```bash
   git diff --name-only --diff-filter=U                                        # 1) 冲突必须为 0（冲突一律取上游）
   git diff --diff-filter=MD --name-only v2.4.0                                # 2) 自动合并漂移必须为空（否则 git checkout v2.4.0 -- <path>）
   git -c core.quotepath=false diff --name-only v2.4.0 HEAD \
     | grep -vE '^(_digested|_faq_on_digested|_openspec_handbook)/|^CONTEXT\.md$'  # 3) 必须为空
   ```
   > 第 3 步必须关 `core.quotepath`：中文路径默认会被 git 加引号转义，直接用 grep 会静默漏判（本轮已踩过）。
3. **本版核心新增概念（已对照源码定稿）**：
   - **Presets（2.4.0）**：`config.yaml` 新增 `presets:` 严格读取；preset 是与 `config.yaml` 同格式的 YAML（必设 `schema`，可设 `context`/`rules`/`operations`/`lifecycle`，不可设 `store`/`references`/`githubCopilot`）；preset collection 是带 `presets/` 与 `schemas/` 的 git 仓库或本地目录；change 用 `.openspec.yaml` 的 `preset:` 取代 `schema:`；新增 `openspec preset add|update|extract`；schema 解析从"按名字"改为"按 change 的 schema 目录"，先查该 preset collection 再查内置。
   - **Dedicated store checkouts（2.4.0）**：`store:` 新增 map 形式 `{ id, checkout: shared|dedicated }`；绑定文件 `openspec/.local/store-checkout.yaml`；新增 `openspec store bind|unbind`；三种错误码 `store_checkout_unbound`（`recovery: agent`）/ `store_checkout_binding_invalid` / `store_checkout_project_mismatch`（后两者 `recovery: user`）；`--store` 优先级改为 外层 checkout → 绑定 → 注册表。
   - **Project check 收归 router + `recovery` 协议（2.4.0）**：`src/core/templates/workflows/project-root.ts` 的 `buildProjectRootGuard()` 同时生成 12 个 workflow skill 与 router 的 project check 文本；router 从"末尾简短说明"升级为完整入口判定；store 断链不再静默跳过（#2365）。
   - **`update --dry-run --json` 增加 `asks`（2.4.0）**：`--force` 恒 `false`，不含 CLI 升级提示。
   - **命名让位**：`openspec config profile [preset]` 参数改名 `[name]`，错误文案同步改。**本仓库三套资料里的旧 "preset" 用法必须跟着改。**

---

## 二、执行阶段

### Phase 0：源码同步与门禁验证

- [x] 0.1 确认本地工作区干净且上游路径无改动：`git status -sb` 干净、`git diff --stat v2.3.0 HEAD -- src scripts test bin build.js package.json` 为空；先推送 plan-15 的 3 个提交（`6e1a2d9d..fb3d3326`）
- [x] 0.2 执行 `git merge --squash v2.4.0`；27 处冲突（`.github/workflows/ci.yml`、`CHANGELOG.md`、`docs-lab/*`、`openspec/specs/cli-init/spec.md`、`package.json`、`skills/*`、`src/*`、`test/*`）全部 `git checkout v2.4.0 -- <path>` 取上游版本
- [x] 0.3 跑通「三步验收」：冲突 0、`--diff-filter=MD` 为空、非资料路径差异为空（无 M、无 D）
- [x] 0.4 执行门禁：`CI=true pnpm install --frozen-lockfile --store-dir .pnpm-store/v10`（依赖零变更，lockfile 未动）、`pnpm build` 通过、`pnpm test` 全绿（272 文件，271 passed / 1 skipped；7174 tests passed / 19 skipped）、`node bin/openspec.js --version` = `2.4.0`
- [x] 0.5 单独提交源码同步：`git commit -m "chore: sync upstream v2.4.0"`（`4a0c7f0d`，未推送 `upstream`）

### Phase A：upstream 行为审计 → `_change_log/0017-v2.3.0-to-v2.4.0.md`

- [x] A1 产出 `0017-v2.3.0-to-v2.4.0.md`：覆盖 `v2.4.0` 全部 7 个提交，附三套资料影响矩阵
- [x] A2 源码精校（对照真实源码与仓库内 design/spec 核实结构、签名、状态与边界）：
  - `openspec/changes/add-presets/{proposal,design}.md` 与 `src/core/presets/*`：preset 文件契约、link 严格读取、下载布局、schema 按目录定位、`extract` 回滚
  - `openspec/changes/archive/2026-12-10-add-dedicated-store-checkouts/{proposal,design}.md`、`src/core/store/{bind,binding}.ts`、`src/core/root-selection.ts`：配置 map 形式、绑定文件、三种错误码与 `recovery` 归属、`--store` 优先级
  - `src/core/templates/workflows/project-root.ts`、`skills/openspec/SKILL.md`、`skills/openspec-*/SKILL.md`：guard 生成方式与 router 判定顺序
  - `src/core/update-plan.ts`、`src/core/update.ts`：`asks` 语义与 `shouldPrompt()` 收敛
  - `src/cli/commands/config.ts`、`src/commands/config.ts`：`profile [preset]` → `[name]` 改名
- [x] A3 checkpoint：`0017` 完成，影响矩阵给出每套资料的分级（🔴 必改 / 🟡 核实 / 🟢 无影响），并标注"preset 术语撞车"为 Phase B–D 的强制处理项

### Phase B：`_digested/` 更新

- [x] B1 `README.md`：子目录表与阅读路径加入 `multi-repo/`。**SSOT 基线行留到 Phase D 收尾再改** —— 资料正文还没回填时写 `v2.4.0` 会让文档声称已对齐而实际没有（plan-15 是在 B1 就改，本轮改为后置）。
- [x] B2 **新增 `multi-repo/` 叙事主线**（🔴，本轮最大结构改动）：`00-map` / `01-单仓模型的边界` / `02-store` / `03-presets` / `04-dedicated-checkout` / `05-硬核-根解析`。按用户要求做成"概念 → 概念背后 → 思路 → 真实现状 → 硬核源码"的渐进结构，从单仓模型四条前提（P1 一码一规划 / P2 规划跟分支 / P3 一项目一配置 / P4 一份检出一写入者）起讲，每堵墙都给出朴素修法为何失败的因果链
- [x] B2b 事实基线：两个只读子代理分别啃完 `src/core/root-selection.ts` + `src/core/store/*` 与 `src/core/presets/*`（12 模块），产出带行号的事实清单后再动笔；`store remove` 不检查绑定、`--store` 中间层只认 dedicated 两处强断言已手工复核
- [x] B3 **跨仓内容收口**（🟡→🔴，结构决策）：按"一处讲透"的要求，把 `system/03` 与 `mechanisms/01` 的正文并入 `multi-repo/`——对象/命令/路径查表进 `appendix`，v1.13.x 边界修复进 `06`，叙事进 `02`–`05`。两篇原文件降为纯跳转（保留编号与旧链接兼容），`system/README.md`、`mechanisms/README.md`、`_digested/README.md`、`_coverage/`（src/tests/specs 共 34 处）、`_faq_on_digested/12`、`_faq_on_digested/14`、`system/08` 的引用全部改指新家
- [x] B4 `system/04-agent-contract-与工具投递.md`、`mechanisms/02-tool-delivery.md`（🔴）：project check 收归 router、`buildProjectRootGuard()` 一处生成、`recovery` 契约、store 断链报错
- [x] B5 `system/05-lifecycle-总览.md`（🔴）：lifecycle 可来自 preset、同名 action 冲突即 fail-closed
- [x] B6 `schema/`（`04`/`05`，🟡）：schema 解析新增"按 change 的 preset collection 优先"一层；核实四层注入表述是否仍成立
- [x] B7 `workflows/00`–`12`（🟡）：各技能的 project check 段落改写；`12-update.md` 补 `asks`
- [x] B8 `spec_cli/`（`02`/`04`/`07`/`08`，🔴）：三个新命令、`root.binding`、`asks`、`profile [name]` 改名
- [x] B9 `_coverage/`（🟡）：`src-coverage.md`（247 文件 +16）、`specs-coverage.md`（48 specs +1）、`tests-coverage.md`（272 测试）、`doc-assertions.md` 补本轮可机械验证断言
- [x] B10 checkpoint：机械全库校验 `无效 sha: 0`、`失效链接: 0`（本轮校验：0 断链）

### Phase C：`_faq_on_digested/` 更新

- [x] C1 `12_upstream-roadmap-and-issues`（🟡）：版本表补 `v2.4.0`，链接 `0017`
- [x] C2 `13_how_to_design_maintain_config_yaml`（🔴）：`presets:` 严格读取、preset 与项目设置的叠加与同名冲突、不可设字段
- [x] C3 `16_upgrade-openspec-cli-and-projects`（🔴）：**"先全量升级再 link preset"门控**、老 CLI 静默忽略 `presets:`、`validate`/`archive` 的降级口径、`asks`、`profile [name]` 改名
- [x] C4 `17_review-and-validation-surface`（🟡）：store 断链报错取代静默跳过
- [x] C5 `18_context-rot-and-direction-drift/appendix-a-cli-surface.md`（🟡）：补 3 个新命令与 `profile [name]` 改名
- [x] C6 其余目录核实：`04` 的 schema 三层顺序补 preset 例外、`08` 的 `profile [preset]` 改名；其余无过时口径
- [x] C7 checkpoint：抽查 C1–C5，确认无过时口径

### Phase D：`_openspec_handbook/` 更新

- [x] D1 `00-index.md` & `README.md`（🔴）：版本表升版、changelog 补 `v2.4.0`、CLI 速查表补 `preset` 与 `store bind|unbind`、`profile [name]` 改名
- [x] D2 **把 24 章扩写成多仓主章**（🔴）：面向"多项目共用一套配置"的场景，讲清 preset / collection / link / 默认 preset / 叠加规则 / 升级门控
- [x] D3 `24-高级-多仓协作.md`（🔴）：`checkout: dedicated` 的适用场景（并行 agent）、绑定、三种报错与修法
- [x] D4 `21`/`23` config 两章（🔴）：preset 链接与叠加、`presets:` 的严格性、`profile [name]` 改名；顺带清掉旧 "preset" 所指
- [x] D5 `99-FAQ-常见问题.md`（🟡）：升级门控、`recovery` 协议
- [x] D6 其余章节核实：无过时口径
- [x] D7 checkpoint：全文检索无自相矛盾版本口径、相对链接 0 断链、全文 "preset" 一词只有一个含义

### Phase E：验收与收尾

- [x] E1 构建与版本核验：`pnpm build` 通过；`node bin/openspec.js --version` = `2.4.0`
- [x] E2 三套资料与 `package.json` 版本一致性核对（`2.4.0`）
- [x] E3 更新 `_change_log/README.md`（当前工作状态表 + 目录索引新增 `0017` 与 `_plan-16`）
- [x] E4 评估 `_runbook-machine-upgrade.md`：本机消费项目在 `2.1.1`，若要用 presets 是**必须**先升级（老 CLI 静默忽略 `presets:`），需明确提示
- [x] E5 资料提交（不推送 `upstream`），并复核 `git diff --diff-filter=MD v2.4.0 HEAD` 为空
- [ ] E6 交人复核

## 阻塞与决策

| 时间 | 现象 | 证据 | 恢复入口 |
|------|------|------|----------|
| 2026-12-12 | `pnpm install --frozen-lockfile` 因无 TTY 拒绝清空 `node_modules`（`ERR_PNPM_ABORTED_REMOVE_MODULES_DIR_NO_TTY`） | `node_modules/.modules.yaml` 记录 `storeDir: ~/Library/pnpm/store/v10`，该路径已不存在；仓库内 `.pnpm-store/v10` 有 207M 完整副本 | 用 `CI=true pnpm install --frozen-lockfile --store-dir /Users/bowhead/OpenSpec/.pnpm-store/v10`；依赖零变更，属环境问题非同步问题 |
| 2026-12-12 | `git diff --stat` 的路径带 `...` 截断，`git diff --name-only` 对中文路径加引号转义，导致按 `^_digested/` 过滤静默失效 | 首轮门禁 3 误判"仍有差异"，实际全部是资料目录 | 一律加 `-c core.quotepath=false`，并用 `--name-only` 而非 `--stat` |

## 进度日志

- **2026-12-12 计划创建**：执行 `git fetch upstream --tags` 确认上游已发布 `v2.4.0`（`ba2f20bb`，2026-12-11 22:29 UTC），并发现 0016 记为"不纳入"的 `7413e414` 已被收进该 tag。本地 `ethan` 工作区干净、上游路径相对 `v2.3.0` 零差异，具备直接执行 Phase 0 的条件。按用户选择，先推送 plan-15 的 3 个提交，再只做 Phase 0 + 记录后停下复核。
- **2026-12-12 Phase 0 与 Phase A 完成**：
  - 推送 `6e1a2d9d..fb3d3326` 到 `origin/ethan`。
  - `git merge --squash v2.4.0`，27 处冲突全部取上游版本；三步验收清零；提交 `4a0c7f0d`（`chore: sync upstream v2.4.0`）。
  - 门禁：`install --frozen-lockfile`（走 `.pnpm-store/v10`）、`pnpm build`、`pnpm test`（272 文件 / 7174 passed / 19 skipped）全绿；CLI 版本 `2.4.0`。
  - Phase A：产出 `0017-v2.3.0-to-v2.4.0.md`。
  - **停在人工复核点**：三套资料尚未回填，`_digested/README.md` 基线仍为 `v2.3.0`（Phase E 才改，避免资料在未回填时声称已对齐）。
- **2026-12-12 Phase B 主体（多仓叙事）完成**：
  - 按用户指示，本轮重点不是逐篇平推，而是把**多仓**这条历史上没讲清的主线立起来。新增 `_digested/multi-repo/` 六篇（约 900 行），结构为"单仓四条前提 → 三次断裂 → 三个机制各自补偿 → 源码级根解析"。
  - 先派两个只读子代理分别啃 `root-selection.ts`/`store/*` 与 `presets/*`（12 模块），拿到带行号的事实清单后才动笔；`store remove` 无绑定检查、`--store` 第二层只认 dedicated 两处强断言已手工复核。
  - `system/03` 与 `mechanisms/01` 加"降级为速查、过期口径以 `multi-repo/05` 为准"的注记，正文回填留待 Phase B 收尾统一处理。
  - 全部内部链接已机械校验可达。下一步：B4–B9（agent 投递、lifecycle、schema、workflows、spec_cli、coverage），然后进 Phase C。
- **2026-12-12 跨仓内容收口（B3 完成）**：
  - 用户指出多仓是"一步一步做上来的"，且我们从未真实用过 store，要求把跨仓内容挪到一处、从头通俗讲透。据此把 `system/03` 与 `mechanisms/01`（合计 254 行）整体迁出，`multi-repo/` 成为唯一叙事主线。
  - 新增 `06-演进史-为什么长成这样.md`：v1.4 workspace/initiative/context-store 三套概念失败 → v1.5 破坏性合并为 store/reference/workset → v1.6–v1.14 十余个版本只修边界 → v2.4.0 换成两个新问题域（presets、dedicated checkout）。文中另立一节诚实交代"哪些结论来自源码、哪些操作建议未经实战"。
  - 新增 `appendix-对象与命令速查.md`：吸收两篇旧文里仍然有效的查表内容（位置总表、四类状态对象字段、store CLI、references/working set、workset、两个 doctor、PlanningHome 备注、源码入口、历史边界修复）。
  - 两篇旧文降为纯跳转；3 个索引、`_coverage/` 34 处映射、`_faq 12/14`、`system/08` 的引用全部改指新家；全库校验无断链、无遗漏引用。
- **2026-12-12 Phase B 完成（B4–B10）**：
  - B4：`system/04` 新增「根检查与 recovery 契约」整节（一个模板两种语气、五步判定、禁止副作用、为什么只学一条规则）；`mechanisms/02` 补 v2.4.0 的收归一处与 `references` 哈希变更。
  - B5：`system/05` 补 lifecycle 可来自 preset、同名 action 硬冲突、合并函数入口。
  - B6：`schema/04` 改成 5 级名字解析 + 两条目录路径（有/无 preset），新增「第三层：按目录定位」整节与 collection 影子覆盖对照表、两条新陷阱；`schema/05` 标注前两层原料可由 preset 提供。
  - B7：`workflows/00-overview` 的 project-root 守卫重写为五步；`workflows/12-update` 补 `asks` 语义与三条边界。
  - B8：`spec_cli/02` 新增「错误与恢复契约」（code 前缀、recovery、非零退出码也要读 JSON）；`spec_cli/04` 补 `store bind/unbind` 与 `preset add/update/extract`；`spec_cli/07` 表增 5 行；`spec_cli/08` 补多仓术语表与 `profile [name]` 改名说明。
  - B9：`_coverage/` 三张矩阵更新计数（247 源文件 / 48 specs / 272 测试）与新增模块映射。
  - B10：全库 `_digested/**/*.md` 相对链接校验 **0 断链**。
- **2026-12-13 Phase C 完成**：
  - C1：版本表补 v2.4.0 行（多仓三件事 + `asks` + `profile [name]`），标题改为最新至 2.4.0。
  - C2：`13` 的机制边界表补 4 条（presets 严格读取、preset+项目合并、不可设字段、同名 action 硬冲突），信息落点表补 preset 一行。
  - C3：`16` 新增独立的「硬门控：link preset 之前必须全员升级」整节，并补 `asks` 语义与三条边界。
  - C4：`17` 新增「v2.4.0：坏掉的 store / preset 不再静默降级」小节与排查口径。
  - C5：`18` 附录补 `store bind/unbind`、`preset add/update/extract`，并把 `profile [preset]` 改为 `[name]`。
  - C6：`08` 同步改名；`04` 的 schema 三层顺序补 preset 例外说明。
- **2026-12-13 Phase D 完成（手册）**：
  - 决策：按"跨仓收口一处"的要求，把 `24-高级-store-跨仓库协同.md` 改名为 **`24-高级-多仓协作.md`** 并扩写成主章；13 处引用同步改指，标题与描述标签一并更新。
  - 章内新增：三种项目形态判断表（repo-local / store-only / store-optional）、根解析改为 v2.4.0 顺序（`--store` 三段）、**Presets 整节**（概念、五键契约、link、合并规则、升级门控、何时不该用）、**dedicated checkout 整节**（问题场景、绑定、三种失败两种责任、两个坑）；指针仓红线段补 `presets:` 的 fail-closed；压缩结论重写为 7 条。
  - `00-index`：手册版本 v2.0→**v2.1**、对齐 2.3.0→**2.4.0**，版本维护小节同步，CLI 表补 `store bind/unbind` 与 `preset add/update/extract`、`profile [name]` 改名，术语速览补 preset 行，变更记录追加 v2.1 行。
  - `README` 升版；`21`/`23` 补 `presets` 字段归属；`99-FAQ` 多仓段补 Q40–Q42（preset vs store、并行 agent、老版本门控），原升级区 Q40–Q42 顺延为 Q43–Q45。
  - 校验：手册相对链接 **0 断链**，无残留 2.3.0 版本声明。
- **2026-12-13 Phase E 完成（收尾）**：
  - `_digested/README.md` 基线提升到 `v2.4.0`（`ba2f20bb`）——这是 Phase B 起刻意押后的动作，等三套资料对齐后才改，避免文档声称已对齐而实际没有。
  - `_change_log/README.md` 状态表结清：资料回填进度转 ✅、"已知术语冲突"标记已处理、下一步改为交人复核。
  - 验收：`node bin/openspec.js --version` 与 `package.json` 均为 `2.4.0`；`git diff --diff-filter=MD v2.4.0 HEAD` **为空**；非资料路径漂移 **为空**；三套资料相对链接 **0 断链**。
  - E4 结论：本机 14 个消费项目仍在 2.1.1，本轮不动。**但若要使用 presets，必须先升级**（老 CLI 静默忽略 `presets:`）——这一条已写进 runbook 与 99-FAQ。
- **2026-12-13 复核补漏（用户追问"底下还有什么"后）**：按清单之外重新扫了一遍"v2.4.0 改动是否在资料里留下缺口"，补了 6 处清单未列出的内容：
  - `internal-spec-driven/06`：config 顶层字段 **八个 → 九个**（补 `presets`），并说明用了 preset 的 change 读到的 `context`/`rules`/`operations`/`lifecycle` 是合并结果；图注标注口径。
  - `internal-spec-driven/07`：读取时序图补「预装 preset」「schema 按目录」两步，新增「v2.4.0 的两处结构性变化」。
  - `system/06-源码地图`：补 `src/core/presets/`、`src/core/store/{binding,bind}.ts` 两行；`project-root.ts` 行改为"v2.4.0 起唯一来源"。
  - `system/02-目录与状态边界`：global data dir 补 `presets/<repo>-<hash>/<sha>/`；新增 `openspec/.local/` 本地状态块（绑定 + 自我忽略）。
  - `mechanisms/05-cli-infra`：completion registry 增补 v2.4.0 的 5 个新子命令与改名，并给出判断依据。
  - `_coverage/doc-assertions`：新增 v2.4.0 增量段，写清三条可机械核验的断言（指针仓红线两处、`--store` 三段顺序、`recovery` 恰为 3 处）并标明 #1–#4 计数仍是 v2.1.1 基线、**不算本轮结论**。
  - 教训：B/D 阶段"其余篇目核实"只做了按关键词扫，没按"v2.4.0 改动的行为面"反查每个专题，导致 config 字段数与源码地图漏了两轮。下轮开 plan 时应把"行为面 → 专题映射"作为独立 checklist。
- **2026-12-13 全量收尾（用户要求"全做完"）**：补齐此前挂着的三项，并顺手统一一处口径分歧。
  - **断言全库复跑**：把 7 条断言写成可执行脚本 `_coverage/check-assertions.py`（只依赖 git 与标准库），全量跑 255 MD / 61 SVG → **全绿**：sha 218 个、sha↔PR 33 组、版本归因 12 处、行号锚点 36 处、相对链接 812 条、锚点 12 个、围栏与 SVG 0 异常。台账表已刷新为实测值，并写清三条容易误判的规则（#1 的 6 个合法例外、#7 只数行首围栏、#6 的 slug 算法）。
  - **顺带清掉 2 处存量缺陷**：`0011` 把 Windows EPERM/EXDEV 回退错记成 `ba0f5087`（真值 `f2812f6d`，#1926，v1.13.2）；`99-FAQ` 重编号后 `52` 指向的 `#q42-…` 锚点失效（已改 `#q45-…`），另有 3 处陈旧锚点一并修。
  - **配图**：新增 `multi-repo/figures/` 5 张 SVG（01 三堵墙、02 三种形态、03 presets 合并、04 dedicated 绑定、05 根解析顺序），全部嵌入对应篇目；手册 24 章复用一张（`24-three-setups.svg`），图解索引 13→14。每张都用 `rsvg-convert` 渲染后目视校对，修掉了 3 处文字溢出与 1 处错误的 `source` 标注。
  - **存量图修正**：`internal-spec-driven/06` 的路由图从八行扩到九行并改标题；`handbook/23` 的注入图加 v2.4.0 注记条。
  - **口径统一**：config.yaml 顶层键计数此前两处各算各的（`_digested` 不含 lifecycle、handbook 不含 presets），现统一为**十个顶层键**，并注明 `lifecycle` 与 `presets` 都由独立严格读取器处理。
  - **runbook**：`_runbook-machine-upgrade.md` 补「如果哪天要用 presets：先升级，再 link」一节。
  - 至此 plan-16 除 E6 交人复核外全部完成。
