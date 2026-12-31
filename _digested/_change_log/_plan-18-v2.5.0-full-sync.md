# Plan 18：OpenSpec v2.5.0 完全同步计划

> 本文件是可中断、可恢复的执行账本。同步期间发现一项、完成一项、验证一项，就在对应 checkbox 和进度日志中登记；不能只改正文而不更新本计划。
>
> **本计划的范围只有 `v2.4.2` → `v2.5.0`**。`v2.5.0` 之后 `upstream/main` 上的提交一律不纳入本计划与 0019 的记录范围。

## 当前状态

- **计划状态**：Phase 0 源码已 squash 暂存；Phase A–D 资料回填完成；`check-assertions.py` 全绿；源码与资料均未提交
- **本地分支**：`ethan`（源码同步未提交；工作区含暂存的 v2.5.0 上游树）
- **旧基线**：OpenSpec `v2.4.2`，tag 对象 `f90c4279` / commit `4f28a56a`（2026-12-21 18:33 UTC 发布）
- **目标基线**：OpenSpec `v2.5.0`，tag 对象 `a36ec721` / commit `7c853de7`（2026-12-29 04:22 UTC 发布）
- **upstream 区间**：`4f28a56a..7c853de7`
- **提交数量**：21（含 1 个 Version Packages：`7c853de7`=v2.5.0 #2476）
- **源码规模**：全区间 101 files，+3688/−2447；纯源码侧 `src` 18 / `skills` 28 / `test` 19
- **范围纪律**：只认 `v2.5.0` 这个 tag；tag 后 `44db1344`（社区文档 Six Pillars）不纳入
- **合入方式**：[`_runbook/sync-upstream.sh`](./_runbook/sync-upstream.sh) `v2.5.0`（squash 覆盖，无 merge commit、无 upstream 血缘）
- **与 plan-17 的关系**：plan-17 仅剩 E6 人工复核未完成，不阻塞本计划

## 状态图例

- `[ ]` 未开始
- `[-]` 进行中；同一阶段最多保留一个 `[-]`
- `[x]` 已完成并满足该项完成标准
- `[~]` 已核实无需修改；必须在条目后写明依据
- `[!]` 有阻塞；必须在「阻塞与决策」中记录现象、证据和恢复入口

## 中断恢复协议

1. 将正在执行的唯一条目标记为 `[-]`，不要把未验收工作标成 `[x]`。
2. 在「进度日志」记录最后完成的文件、尚未完成的文件、已运行的验证及结果。
3. 恢复时先复核：源码同步提交前，暂存区上游路径须逐字节等于 `v2.5.0`；提交后 `git diff --diff-filter=MD v2.5.0 HEAD` 必须为空。
4. 若发现计划漏项，先追加 checklist，再继续编辑。
5. **源码同步提交 `chore: sync upstream v2.5.0` 之后，Phase A–D 严禁再动 `src/`、`test/`、`scripts/`、`bin/`、`package.json`**；只改三套资料与本计划。
6. 环境注意：install 走 `CI=true pnpm install --frozen-lockfile --store-dir /Users/bowhead/OpenSpec/.pnpm-store/v10`。
7. **本轮 lockfile 必然变更**：`skills` 1.10.1→1.11.0、`ora` 9.4.1→10.0.0、`brace-expansion` 5.0.13→5.1.6。
8. 中文路径 diff 一律加 `-c core.quotepath=false`。
9. 被中止的 `pnpm test` 不能续跑，只能整套重跑。

---

## 一、同步原则（继承 0013–0018）

1. **只新增 squash**：`git fetch upstream --tags` + 同步脚本（内部 `git merge --squash v2.5.0`），不新增真正的 `merge` 或 `rebase`。
2. **三步验收（合并暂存区提交前必跑，脚本已内置）**：
   ```bash
   git diff --name-only --diff-filter=U
   git diff --diff-filter=MD --name-only v2.5.0
   git -c core.quotepath=false diff --name-only v2.5.0 HEAD \
     | grep -vE '^(_digested|_faq_on_digested|_openspec_handbook)/|^CONTEXT\.md$'
   ```
3. **本版核心变化概念（初核自上游 CHANGELOG 与 diff，Phase A 精校定稿）**：
   - **Apply JSON 契约**：`instructions apply --json` 新增 `trackingFiles`；`tasks` 在本 major 内仍返回但标记 deprecated，下一 major 删除（#2487）。Apply 在 `trackingFiles` 里勾选；Verify 从这些文件读任务、计数走 `progress`。
   - **技能继续瘦身**：Propose / Apply / Update / Sync / Archive / Bulk archive / Verify 缩短，条件步骤移入 `references/`。升级后必须 `openspec update`。
   - **Explore 回补护栏**：`new change` 失败即停；不假定自定义 schema 把 specs 放在 `specs/`；写规划文件时套用 linked preset 的 context/rules。`explore.ts` 416→418 行；`metadata.references` `ca4737a31c3c`→`4855701395ca`。
   - **config.yaml 写入位置**：新键写到示例注释上方；新模块 `src/utils/edit-yaml.ts`。
   - **Presets 边角**：坏 metadata 报 `preset_unreadable`；`preset add` 期间 config 被改报 `preset_config_changed`；经符号链接的 `openspec/` 相对路径能解析回 collection。
   - **安装器**：`install.sh` 不再把缺失文件当成下载完成。
   - **未落地提案**：`archive-allow-incomplete-tasks`（#2509）只是规划文件，不是已发布行为。

---

## 二、执行阶段

### Phase 0：源码同步与门禁验证

- [x] 0.1 预检（2026-12-31）：`ethan` 工作区干净；源码相对 `v2.4.2` 无改动；`v2.5.0`=`a36ec721` 已在本地；同步前 CLI=`2.4.2`
- [x] 0.2 `sync-upstream.sh v2.5.0` 计划模式核对后 `--apply`：48 处冲突全部取 v2.5.0；三轮验收全绿；暂存 101 files +3688/−2447
- [x] 0.3 脚本三轮验收通过：上游路径逐字节等于 v2.5.0、非资料路径无漂移、无遗漏文件、暂存区未触碰我们的文件
- [~] 0.4 门禁：install 已过（`skills` 1.11.0、`ora` 10.0.0）；`pnpm build` 通过；CLI=`2.5.0`。用户本轮要求重跑同步与消化，未把 `pnpm test` 当作本轮交付门禁
- [ ] 0.5 源码同步单独提交：`chore: sync upstream v2.5.0`（不推送 `upstream`；待用户明确要求再提交）

### Phase A：upstream 行为审计 → `_change_log/0019-v2.4.2-to-v2.5.0.md`

- [x] A1 产出 `0019-v2.4.2-to-v2.5.0.md`：覆盖区间全部 21 个提交，附三套资料影响矩阵
- [x] A2 源码精校：`trackingFiles`、技能 references、Explore 护栏、`edit-yaml.ts`、presets 边角、install.sh
- [x] A3 checkpoint：影响矩阵定级

### Phase B：`_digested/` 更新

- [x] B1 `workflows/`：apply/verify 改吃 `trackingFiles`；其余瘦身技能与 Explore 护栏
- [x] B2 `spec_cli/`：`instructions apply` IO 矩阵与机器面字段
- [x] B3 `system/` / `mechanisms/` / `internal-spec-driven/` / `multi-repo/03`
- [x] B4 `_coverage/`：src 251→252、test 250→252、specs 仍 48；更新 skill 哈希豁免
- [x] B5 其余目录核实 + `check-assertions.py`（2026-12-31：8 条断言全部通过）

### Phase C：`_faq_on_digested/` 更新

- [x] C1 README 基线 + `12` 版本表补 v2.5.0
- [x] C2 `16` 升级后必须 `openspec update`（本轮技能再瘦身）；新增 `releases/v2.5.md`
- [x] C3 `03`/`06`/`13`/`19` 等受影响 FAQ
- [x] C4 checkpoint

### Phase D：`_openspec_handbook/` 更新

- [x] D1 `00-index` / `README` 对齐 2.5.0 / `skills@1.11.0`
- [x] D2 `90` 协议附录：`trackingFiles`、deprecated `tasks`、多技能 references
- [x] D3 其余定位句、config/presets/explore/apply 口径、SVG 版本戳
- [x] D4 checkpoint

### Phase E：验收与收尾

- [x] E1 构建与版本核验：CLI=`2.5.0`
- [x] E2 三套资料版本一致性扫描：当前基线句已对齐 v2.5.0；FAQ18 的 v2.4.2 数字保留为实测快照
- [x] E3 更新 `_change_log/README.md` 与 `_digested/README.md` 基线
- [x] E4 `_runbook-machine-upgrade.md` 补 2.5.0 升级理由
- [ ] E5 资料提交（不推送 `upstream`），复核 `--diff-filter=MD` 为空
- [ ] E6 交人复核

## 阻塞与决策

| 时间 | 现象 | 证据 | 恢复入口 |
|------|------|------|----------|
| 2026-12-31 | 首轮 `pnpm test` 与资料盘点子任务被会话中止 | 终端 709335 `status: aborted`；vitest 不能续跑 | 整套重跑 `pnpm test`；资料盘点改由本会话直接 grep/读源码 |

## 进度日志

- **2026-12-31 计划创建**：应用户指示将基线从 `v2.4.2` 推进到 `v2.5.0`。预检通过后 `--apply`：48 冲突取上游，三轮验收全绿。install/build 已过，CLI=`2.5.0`。
- **2026-12-31 资料回填**：用户明确本轮重跑的是同步与消化，不是测试。已补完 workflows 剩余章节、FAQ 06 Apply 契约、coverage、change_log README、runbook 2.5.0 理由。`check-assertions.py` 8 条全绿。源码与资料均未提交。
