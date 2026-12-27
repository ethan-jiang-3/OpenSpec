# Change Log · 上游同步记录

## 当前工作状态（从这里开始）

> **给未来的自己**：上下文会断，先读这一块，再决定做什么。不要把这张表当历史——它是**实时状态**，每次推进都要改。

| 项 | 值 |
|---|---|
| **本地源码基线** | `v2.4.2`（tag `f90c4279` / commit `4f28a56a`，2026-12-21 18:33 UTC 发布） |
| **上游是否有更新** | 已核对（2026-12-13）：`git fetch upstream --tags` 最新发行 tag 为 `v2.4.2`（`f90c4279`）；`upstream/main` 上 v2.4.2 之后的提交按约定不纳入 |
| **源码同步提交** | `0fe9d4b1`（`chore: sync upstream v2.4.2`） |
| **本区间审计记录** | [`0018`](./0018-v2.4.0-to-v2.4.2.md)（v2.4.0 → v2.4.2，16 提交，跨 v2.4.1/v2.4.2 两个 patch） |
| **当前进行中的计划** | [`_plan-17`](./_plan-17-v2.4.2-full-sync.md) — Phase 0–E 全部完成（含 2026-12-27 二次深校补齐 B3/B4 与 `_coverage/`），仅剩 E6 交人复核；plan-16 的 E6 复核仍未完成、不阻塞本轮 |
| **计划的上游** | `ba2f20bb`（`v2.4.0`）→ `4f28a56a`（`v2.4.2`） |
| **资料回填进度** | ✅ **三套资料已对齐 `v2.4.2` 并通过 `check-assertions.py` 全绿校验**（含 2026-12-27 二次深校：补齐 `mechanisms/`、`system/`、`spec_cli/05`、`internal-spec-driven/01`、`_coverage/` 与 router SVG，并清理 `config.yaml` 键数、旧 `explore.ts` 行号与旧基线引用） |
| **已知术语冲突** | ✅ 已处理。v2.4.0 给 "preset" 赋予新含义（可共享的配置集），上游同时把 `openspec config profile [preset]` 参数改名为 `[name]`。三套资料里的旧用法已全部改为 `[name]`，并在 `spec_cli/08`、`handbook/24`、`handbook/99` 解释了二者的区别 |
| **机器级升级** | 本机 14 个消费项目仍在 2.1.1（见 [`_runbook-machine-upgrade.md`](./_runbook-machine-upgrade.md)）。升到 2.4.2 的两个新理由：① **全局技能编辑保护**（2.4.1 起 init/update 不再静默覆盖手工修改的全局技能，先问后动）；② **Explore 技能瘦身**（2.4.2，升级后必须跑 `openspec update` 刷新）。若要用 presets 仍必须先升级：老版本 CLI 会静默忽略 `presets:`，不报错。按需重跑 `npm install -g @fission-ai/openspec@latest` 与 `openspec update` |
| **下一步** | **交人复核** plan-17 产出（重点：0018 影响矩阵、`workflows/01-explore` 的 skill/command 分叉叙述、FAQ16 的 `--force` 升级口径）；plan-16 的 E6 复核一并做 |

**恢复动作**（按顺序，别跳）：

```bash
git -C /Users/bowhead/OpenSpec status -sb             # 确认工作区干净、在 ethan
git -C /Users/bowhead/OpenSpec fetch upstream --tags  # 复核有没有更新的发行 tag
node bin/openspec.js --version                        # 应为 2.4.2
# 当前 v2.4.2 同步仅剩 E6 交人复核；详见 _plan-17-v2.4.2-full-sync.md
# 若将来升新 tag，按下方 sync-upstream.sh 流程执行；注意 install 需走 CI=true + --store-dir .pnpm-store/v10
```

**三条不能违反的约定**：基线只写在 `_digested/README.md`；`v1.x 起` 是历史、不改；handbook 受《内容宪章》约束。

---

## 同步方式（长期约定，先读这个）

**从 v1.15.0 起，新增同步只用 `git merge --squash <tag>`：不再新增真正的 `merge` 或 `rebase`。历史里已有的 merge（如 v1.14.3 的 `95b7f247`）保留不改写。**

`ethan` 是阅读消化分支，不是给上游贡献代码的分支。本分支相对目标 tag 只允许两件事：

1. **上游跟踪路径逐字节一致**：`git diff --diff-filter=MD <tag> HEAD`（M=修改，D=删除）必须为空。
2. **新增内容只放在** `_digested/`、`_faq_on_digested/`、`_openspec_handbook/`，以及根目录的 `CONTEXT.md`（FAQ 术语表，上游没有）。

因为上游从不碰这些路径，同步就只是“把目标 tag 的文件树盖上去”。squash 正好做到：代码树与 tag 一致，但不新增 upstream 血缘。再走真正的 merge 会新增 merge commit、以后每次都要处理；rebase 会改写本地提交的 hash（数量随资料提交增长）。**都不做。**

### 一条命令：`_runbook/sync-upstream.sh`

步骤 1（同步上游主线）与步骤 2（保留我们的内容）已经固化成一个脚本。因为上游从不碰我们那 4 个路径，**步骤 2 天然是空操作**——squash 只覆盖上游存在的路径，我们的文件原地不动。

```bash
./_digested/_change_log/_runbook/sync-upstream.sh v2.5.0                # 计划：只报告会改什么
./_digested/_change_log/_runbook/sync-upstream.sh v2.5.0 --apply        # 执行 + 三轮验收
./_digested/_change_log/_runbook/sync-upstream.sh v2.5.0 --apply --gate --commit
./_digested/_change_log/_runbook/sync-upstream.sh v2.4.0 --check        # 只验证不变量
```

脚本会：自动探测当前基线 tag → 拒绝上游侵入我们命名空间的情况 → squash 覆盖 → 冲突一律取目标 tag 版本 → 清掉上游已删的文件 → 跑三轮验收 → 打印**行为面报告**（按目录分组的上游改动 + 子系统级提示），这份报告就是步骤 3 的输入。

演练校验（`--any-branch` 在临时 worktree 里跑 `v2.3.0 → v2.4.0`）产出与真实同步**逐字节相同**：141 files, +13956/−541。

### 手工执行（脚本不可用时）

1. **定目标**：明确指定 tag（例如 `v1.15.0`）；不跟 `upstream/main` 漂移，tag 后 main 的提交不自动纳入。
2. `git fetch upstream --tags`
3. 先确认本地没动过源码——**用 diff，不要用 log**：

   ```bash
   git diff --stat <当前基线 tag> HEAD -- src scripts test bin build.js package.json
   ```

   必须为空。`git log <tag>..HEAD -- src …` 不能当判据：历史 merge 和 squash 提交都不在 tag 的祖先链上，这个 log 永远不空。
4. `git merge --squash <tag>`
5. 共享文件冲突一律取上游版本；本地需要的忽略项写 `.git/info/exclude`，不要改受版本控制的文件。
6. `CI=true pnpm install --frozen-lockfile --store-dir .pnpm-store/v10 && pnpm build && pnpm test`
7. 源码同步一个 commit：`chore: sync upstream <tag>`；资料回填与记录另计；不推送 upstream。

验收：

```bash
git diff --diff-filter=MD <tag> HEAD -- .   # 必须为空
git diff --stat <tag> HEAD -- src scripts test bin build.js package.json  # 也应为空
git diff --stat <tag> HEAD                  # 只应列出 _* 与 CONTEXT.md
```

> 需要讨论的只剩“这次钉到哪个 tag，然后 squash 盖上去”；历史 merge 不再重开。

### 两个会静默骗过你的坑（已踩过）

- **中文路径转义**：`git diff --name-only` 默认给非 ASCII 路径加引号转义，`grep '^_digested/'` 会**静默漏判**。一律加 `-c core.quotepath=false`，或用 `--stat` 之外的精确方式。`--stat` 还会用 `...` 截断长路径。
- **pnpm store 不一致**：本机 `node_modules/.modules.yaml` 记录的 store 可能已不存在，直接 `pnpm install` 会因无 TTY 拒绝清空 `node_modules`（`ERR_PNPM_ABORTED_REMOVE_MODULES_DIR_NO_TTY`）。指定仓内已填充的 store：`CI=true pnpm install --frozen-lockfile --store-dir .pnpm-store/v10`。
- **中文标点紧跟变量名**：bash 在 UTF-8 locale 下会把 `$TAG，` 当成变量名 `TAG，` 并报 unbound variable。写脚本时一律写成 `${TAG}，`。

这个目录记录每次从 upstream (Fission-AI/OpenSpec) 同步到本地的变更摘要。每条记录包含：

- 版本跨度（from → to）
- commit hash 范围
- 提交数量
- 核心变更分类
- 变更意义解读

目录结构：

```
_change_log/
├── README.md
├── 0001-v1.3.0-to-v1.4.1.md   # 第一次同步
├── 0002-v1.4.1-to-v1.5.0.md   # 第二次同步（stores 三合一）
├── 0003-v1.5.0-to-v1.6.0.md   # v1.6.0 + release 后 upstream 快照
├── 0004-v1.6.0-to-v1.7.0.md   # 实际源码合入 v1.7.0
├── 0005-v1.7.0-to-v1.8.0.md   # 实际源码合入 v1.8.0（agents 目标、GitHub Copilot、retire_capabilities）
├── 0006-v1.8.0-to-v1.9.0.md   # 实际源码合入 v1.9.0（Command Code、validate --archived、scenario ####、fork 保真）
├── 0007-v1.9.0-to-v1.10.0.md  # 完全同步 v1.10.0（多语言、Zed、store-aware instructions、task verification）
├── 0008-v1.10.0-to-v1.11.0.md  # 完全同步 v1.11.0（show --diff、status --all、explore 写入前确认、Antigravity → .agents/、Purpose 占位符检测）
├── 0009-v1.11.0-to-v1.13.1.md  # 完全同步 v1.13.1（validate --report findings、SourceCraft、delta parser 大修、安全加固、status Next、update draft-then-write）
├── 0010-doc-alignment-v1.11-to-v1.13.md # 资料对齐（非新同步）：回填 0008–0009 状态、补三套资料缺口、新增 FAQ 17 审阅/校验工具面、版本号 SSOT 重构
├── 0011-v1.13.1-to-v1.14.0.md  # 完全同步 v1.14.0（10 个新工具目标含 dsh、list --archived、version --check、apply 任务源定位、archive sync 阻塞语义、verify 模板重写、CRLF 保持）
├── 0012-v1.14.0-to-v1.14.3.md  # 完全同步 v1.14.3（glob 输出路径边界与引擎替换、symlink 包含、unappliedContent、500 字符升 WARNING、x- 扩展键、archive 清理错误码、CLI 按需加载、view 移除归档分区）
├── 0013-v1.14.3-to-v1.15.0.md  # 完全同步 v1.15.0（免 Node.js 的 standalone 二进制、update --dry-run/--json、feedback 对齐 bug 表单、new change 显示实际 schema、verify REMOVED 精确名）
├── 0014-v1.15.0-to-v1.17.0.md  # 完全同步 v1.17.0（历史产物指纹库与旧文件清扫、命令文件弃用预告、validate 三条收紧、version --check 语义、Node 22.12 门槛、安装改归档）
├── 0015-v1.17.0-to-v2.1.1.md  # 完全同步 v2.1.1（2.0 大版本：只装 skills 与单份共享副本、命令文件移除、delivery 退役、Amazon Q 退役；2.1 全局 skills；安装层外包给 skills 包；2.1.1 九组修复）
├── 0016-v2.1.1-to-v2.3.0.md  # 完全同步 v2.3.0（2.2 `/openspec` 路由技能与多文件 references；2.3 Lifecycle Actions 基础设施与检查点、project-local update 隔离、停止用 CLI 替代缺失技能、CLI merge 维护模式声明）
├── 0017-v2.3.0-to-v2.4.0.md  # 完全同步 v2.4.0（presets 跨项目共享配置、dedicated store checkouts 与 `store bind/unbind`、project check 收归 router 与 `recovery` 协议、`update --dry-run --json` 的 `asks`、`config profile [name]` 改名）
├── 0018-v2.4.0-to-v2.4.2.md  # 完全同步 v2.4.2（全局技能编辑保护、`init --scope project` 记忆、Explore 技能瘦身、config 只读提速；跨 v2.4.1/v2.4.2 两 patch）
├── _plan-01-remaining-digested.md  # 计划 1/3：_digested/ → v1.5.0 更新
├── _plan-02-faq-on-digested.md     # 计划 2/3：_faq_on_digested/ → v1.5.0 更新
├── _plan-03-openspec-handbook.md   # 计划 3/3：_openspec_handbook/ → v1.5.0 更新
├── _v1.7.0-impact-audit.md         # v1.7.0 影响面审计

├── _plan-04-v1.7.0-current-docs.md # v1.7.0 当前资料同步计划（覆盖三个资料目录）
├── _plan-06-v1.8.0-sync-audit.md   # v1.8.0 同步审计清单（工作文件，非最终产物）
├── _plan-07-v1.9.0-sync-audit.md   # v1.9.0 当前资料同步审计
├── _plan-08-v1.10.0-full-sync.md   # v1.10.0 源码与三套资料的可恢复完全同步计划
├── _plan-09-v1.14.0-full-sync.md   # v1.14.0 源码与三套资料的可恢复完全同步计划
├── _plan-10-v1.14.x-full-sync.md  # v1.14.3 源码与三套资料的可恢复完全同步计划
├── _plan-11-v1.15.0-full-sync.md  # v1.15.0 源码与三套资料的可恢复完全同步计划
├── _plan-12-v1.17.0-full-sync.md  # v1.17.0 源码与三套资料的可恢复完全同步计划（第一步；2.x 另立 _plan-13）
├── _plan-13-v2.1.1-full-sync.md   # v2.1.1 源码与三套资料的可恢复完全同步计划（含 2.0 大版本）
├── _plan-14-v2.1.1-doc-complete-sync.md  # 三套资料对齐 2.1.1 的逐文件计划（口径基准 + 55 个重灾清单 + 可跑验收）
├── _plan-15-v2.3.0-full-sync.md          # v2.3.0 源码与三套资料的可恢复完全同步计划（含 v2.2.0 / v2.3.0）
├── _plan-16-v2.4.0-full-sync.md          # v2.4.0 源码与三套资料的可恢复完全同步计划（Phase 0–E 已完成，仅剩交人复核）
├── _plan-17-v2.4.2-full-sync.md          # v2.4.2 源码与三套资料的可恢复完全同步计划（Phase 0–D 完成，E 收尾中）
├── _runbook/sync-upstream.sh             # 把「同步上游主线 + 保留独有内容」固化成一条命令（含三轮验收与行为面报告）
├── _runbook/upgrade-all.sh               # 本机消费项目的批量升级（含 CLI、技能收敛与残留清理）
└── ...
```

编号递增，文件名简洁描述版本跨度。
