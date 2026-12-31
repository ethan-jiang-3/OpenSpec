# Runbook：本机 OpenSpec 升级到 v2.1.1

> 这份文件是**本机操作手册**，不是项目文档。目标：把全局 CLI 升到 2.1.1，并让 14 个使用中的项目安全迁移。
> 数据采集时间：2026-11-21。项目状态会变，执行前用文末的复检命令重新确认。
> **2026-12-13 注**：若直接升到 **2.4.2**（跳过 2.1.1 也可以，升级路径支持跨版本），额外获得两个 2.4.x 能力：① **全局技能编辑保护**（2.4.1 起 init/update 替换/删除被编辑过的全局技能文件前先问，默认 No，`--force` 才动；拒绝→技能不变、exit 1）；② **Explore 技能瘦身**（2.4.2，升级后**必须**跑 `openspec update` 刷新已装技能）。升级前先用 `openspec update --dry-run --json` 看 `globalSkills` 段，确认哪些机器有被编辑过的全局技能文件。
> **2026-12-31 注**：若直接升到 **2.5.0**，再获得：① Apply JSON 改走 `trackingFiles`（`tasks[]` 已 deprecated）；② Propose/Apply/Update/Sync/Archive/Bulk archive/Verify 技能再瘦身；③ Explore 护栏回补。升级后**必须**再跑一次 `openspec update`。

## 一、现状（已实测）

| 项 | 值 |
|---|---|
| 全局 CLI | **1.15.0** |
| 安装方式 | npm 全局，`/Users/bowhead/.nvm/versions/node/v22.23.1/lib/node_modules/@fission-ai/openspec` |
| Node | **v22.23.1** —— 满足 2.1.1 的 `>=22.20.0` ✅ |
| 包管理器 | npm 10.9.8 / pnpm 10.34.5（无 brew） |
| 用 OpenSpec 的项目 | **16 个**，其中 14 个是真正消费项目 |
| 生成文件版本 | **全部是 1.15.0** 生成，没有一个由 2.x 生成 |

> **nvm 的坑**：npm 全局包装在 Node v22.23.1 下面。`nvm use` 切到别的 Node 版本时，`openspec` 会「消失」。升级后如果发现命令没了，先 `node -v` 确认是不是切了 Node。

## 二、这次升级会发生什么（先建立预期）

1. **所有 `/opsx:*` 命令文件会被删除**——2.0 起不再生成。这是最大的一处可见变化。
2. **技能从「每个工具各一份」变成「`.agents/skills/` 一份真身 + 各工具目录的链接」**。
3. **`delivery` 配置项退役**，一律 skills。
4. **命令调用方式变了**：`/opsx:propose` → `/openspec-propose`（Codex 是 `$openspec-propose`）。

**不会发生的事**：`openspec/` 里的 specs、changes、archive 一个都不会被改；`config.yaml` 除了可能的 `skillsScope` 之外不动。

## 三、项目分类（14 个消费项目）

「原样」= 内容匹配某个已发布版本的输出，`update` 会安全替换或删除；
「改过」= 内容对不上指纹，`update` 会**保留**。

| # | 项目 | 命令(原样/改过) | 技能(原样/改过) | 活跃 change | git 未提交 | 风险 |
|---|---|---|---|---|---|---|
| 1 | `ai_deerflow_dr_v3` | 0 / 0 | 6 / 0 | 0 | 0 | 🟢 低（无命令，只换技能） |
| 2 | `ai_dsh_bsimulation` | 0 / 0 | 12 / 0 | 0 | 0 | 🟢 低 |
| 3 | `ai_pi_deep_research` | 0 / 0 | 12 / 0 | 0 | 0 | 🟢 低 |
| 4 | `ai_tool_bsimulation` | 6 / 0 | 12 / 0 | 0 | 0 | 🟢 低 |
| 5 | `ai_deerflow_deep_research_v2` | 6 / 0 | 12 / 0 | 0 | 0 | 🟢 低 |
| 6 | `ai_tool_deepresearch` | 6 / 0 | 12 / 0 | 0 | 3 | 🟢 低（先提交） |
| 7 | `ai_deerflow_wiki` | 12 / 0 | 18 / 0 | 0 | 1 | 🟢 低 |
| 8 | `ait_exam_openspec_calender` | 6 / 0 | 12 / 0 | 0 | 8 | 🟢 低（先提交） |
| 9 | `ait_exam_openspec_demo` | 6 / 0 | 6 / 0 | 0 | 1 | 🟢 低 |
| 10 | `ait_exam_openspec_ticketflow` | 6 / 0 | 6 / 0 | 0 | 12 | 🟢 低（先提交） |
| 11 | `ai_tool_ppt_maker` | 12 / 0 | 18 / 0 | **1** | 0 | 🟡 中（有在途 change） |
| 12 | `ait_exam_haitai` | 6 / 0 | 6 / 0 | **1** | 1 | 🟡 中 |
| 13 | `openspec-schemas` | 12 / 0 | 18 / 4 | **2** | 49 | 🟡 中高（自定义技能 + 脏工作区） |
| 14 | `ait_exam_openspec_plms` | 4 / **2** | 0 / **6** | **2** | 1 | 🟢 低（指纹虽不匹配，实测 update 会自动迁移，见 §四阶段 4） |

**另外两个不要动**：

- **`ai_dev_spec`** —— 它的 `openspec/` 里是**整份 OpenSpec 源码拷贝**（有 src/dist/_digested）。它不是 OpenSpec 消费项目，别在里面跑 `update`。
- **`OpenSpec`**（当前仓库）—— 这是源码仓库本身。它的 `skills/` 是给 `npx skills add` 用的静态分发，不是项目技能。**不要对它跑 `openspec update`**。

## 四、执行阶段

### 阶段 0：升级全局 CLI

```bash
# 0.1 备份全局配置（优先遵循 $XDG_CONFIG_HOME/openspec/config.json，未设时回退 ~/.config/openspec/config.json）
GLOBAL_CFG="${XDG_CONFIG_HOME:-$HOME/.config}/openspec/config.json"
[ -f "$GLOBAL_CFG" ] && cp "$GLOBAL_CFG" ~/openspec-config.bak.$(date +%Y%m%d)

# 0.2 升级
npm install -g @fission-ai/openspec@latest

# 0.3 验证
openspec --version          # 期望 2.1.1
openspec version --json     # 期望 scope: global, packageManager: npm
```

> 为什么用 `npm install -g` 而不是让 CLI 自升级：`canSelfUpgrade()`（`version-check.ts:825`）检查安装位置与默认 registry（排除本地依赖、源码检出、npx 临时目录以及 Homebrew/Nix 等包管理器 #2264），外层的 `shouldOfferUpgrade()`（`version-check.ts:843`）还会进一步要求交互式输入与终端 `stdout.isTTY`——任一条件不满足就退回「只打印命令」路径。直接 `npm install -g` 最确定。
>
> **回滚**：`npm install -g @fission-ai/openspec@1.17.0`（或 `@1.15.0`）。注意：**只降级全局 CLI 不会还原已升到 2.x 的项目目录**（1.x 不认识无工具专属拷贝与无命令文件的新结构），若退回 1.x，必须配合备份包或 git 同步还原对应项目的工具目录（见 §七）。

### 阶段 1：先拿一个干净项目练手

挑 **`ai_deerflow_dr_v3`**（只有 `.agents`、无命令文件、0 未提交、0 活跃 change——最干净的一个）：

```bash
cd ~/ai_deerflow_dr_v3

# 1.1 加一行作用域，避免 update 弹提问
#     在 openspec/config.yaml 里加：skillsScope: project
$EDITOR openspec/config.yaml

# 1.2 预演（不写盘）
openspec update --dry-run

# 1.3 真跑
openspec update

# 1.4 看改了什么
git status --short
git diff --stat

# 1.5 确认新形态
ls -la .agents/skills | head
cat .agents/skills/.openspec-target      # 工具清单：universal 工具写 <id>，带独立链接/文件目录的工具写 <id> own-files（如 claude own-files）

# 1.6 没问题就提交
git add -A && git commit -m "chore: upgrade OpenSpec to 2.1.1"
```

**这一步先别急着推给其他项目**——确认 `.claude/`（如果有）里出现的是链接、agent 还能正常发现技能，再往下走。

### 阶段 2：🟢 低风险 9 个项目（批量）

对每个项目重复同一套：

```bash
for p in ai_dsh_bsimulation ai_pi_deep_research ai_tool_bsimulation \
         ai_deerflow_deep_research_v2 ai_tool_deepresearch ai_deerflow_wiki \
         ait_exam_openspec_calender ait_exam_openspec_demo ait_exam_openspec_ticketflow; do
  echo "═══ $p ═══"
  cd ~/$p
  git status --short          # 先看：不干净就先单独提交
  # 加 skillsScope: project（若 config.yaml 里没有）
  openspec update --dry-run
  openspec update
  git status --short
done
```

**每个项目单独提交**，别混在一起——出问题时好逐个回退。

其中 3 个有未提交改动（`ai_tool_deepresearch` 3 行、`ait_exam_openspec_calender` 8 行、`ait_exam_openspec_ticketflow` 12 行），**先各自提交一次再跑 update**，否则回滚时你分不清哪些是 `update` 改的。

### 阶段 3：🟡 有在途 change 的 3 个项目

`ai_tool_ppt_maker`（1 个活跃 change）、`ait_exam_haitai`（1 个）、`openspec-schemas`（2 个）。

**在途 change 本身不受影响**——`update` 只动工具目录，不碰 `openspec/changes/`。但为了能干净回滚：

```bash
cd ~/<项目>
git status --short                    # 必须干净
ls openspec/changes | grep -v archive # 记下在途 change 名字
# 然后照阶段 2 走
```

`openspec-schemas` 额外两个注意点：

- 它有 **4 个「改过」的技能**：`openspec-linearized`、`openspec-schema-authoring` 等。这些是**你自己写的技能**（只是名字以 `openspec-` 开头），`update` 永远不会碰。不用处理。
- 它有 **49 个未提交改动**，动之前先提交，否则回滚无从下手。

### 阶段 4：`ait_exam_openspec_plms`（cline-only）

**实测结论：不需要特殊处理。** 早先担心它会有残留，是因为它 6 个技能 + 2 个命令的指纹对不上（cline 变体用单引号 YAML、命令写成 `/opsx-apply`）。但实测 `openspec update` 的 **dry-run 计划里明确包含 10 个 delete**，`--apply` 后 `.cline/`、`.clinerules/workflows/` 全部清空，技能归到 `.agents/skills/`。

原因：cline 是 **universal 工具**（`installerAgent('cline').universal === true`），它直接读 `.agents/skills/`，所以自己的目录会被整个移除——走的是 `installSharedSkills` 的「former own skills dir」迁移路径，不是指纹匹配。

直接用同一套命令即可。

### 阶段 5：cursor / codex 用户的注意点

`cursor` 和 `codex` 也是 universal，直接读 `.agents/skills/`，**不会**保留 `.cursor/skills/`。升级后 `.cursor/` 目录可能整个消失（如果里面只有 OpenSpec 的东西）。这不是 bug。

真正需要链接目录的只有 `claude-code` 这类 `universal === false` 的工具。

## 五、验收清单（每个项目跑完都过一遍）

```bash
openspec --version                          # 2.1.1
ls .claude/commands/opsx 2>/dev/null        # 应该不存在了
find . -maxdepth 3 -name "commands" -path "*opsx*" 2>/dev/null   # 应为空
ls -la .agents/skills | head -3             # 真身
ls -la .claude/skills 2>/dev/null | head -3 # 应为链接（l 开头）
cat .agents/skills/.openspec-target         # 工具清单（<id> 或 <id> own-files）
openspec list                               # skills/change 仍能被读到
openspec validate --all 2>/dev/null | tail -3   # 校验不受影响
git status --short                          # 只看得到预期的改动
```

## 六、用脚本一键执行（推荐）

脚本在 `_digested/_change_log/_runbook/upgrade-all.sh`。

```bash
cd ~/OpenSpec/_digested/_change_log/_runbook

# 1) 先看计划，什么都不改
./upgrade-all.sh

# 2) 真正执行（自动备份 + 清理 + 每项目独立提交）
./upgrade-all.sh --apply --clean --commit
```

**特性**（都实测过）：

| 能力 | 说明 |
|---|---|
| 默认只看不动 | 不加 `--apply` 只输出每个项目的计划，零写入 |
| 幂等 / 可重跑 | 做一半坏了直接重跑：`skillsScope` 已在就跳过、update 无变化就报「计划 0 项」、没改动就不提交 |
| 自动备份 | 每个项目先打包 `.claude .cursor .agents .cline .codex .agent .clinerules .opencode .dsh .pi openspec` 到 `~/openspec-upgrade-backups/<项目>-<时间>.tgz` |
| 保守清理 | `openspec update` 本身已通过历史产物指纹库清理原版旧命令并**故意保留（`kept`）用户改过的文件**；脚本的 `--clean` 同样直接复用 OpenSpec 的 `isReleasedGeneratedContent` 指纹库 + 12 个官方工作流/技能名白名单，**绝不误删用户修改过的 `kept` 命令/技能或自定义 `openspec-*` 技能**（如 `openspec-linearized`、`openspec-schema-authoring`） |
| 一键恢复 | `./upgrade-all.sh --apply --restore --only <项目>`，先删后解，能绕过符号链接 |
| 单项目定向 | `--only <项目>` / `--skip <项目>` |
| 跳过 CLI | `--skip-cli`（已经升过、只跑项目时用） |

**为什么必须有备份**：5 个项目把工具目录写进了 `.gitignore`（`ai_dsh_bsimulation`、`ai_tool_bsimulation`、`ai_deerflow_deep_research_v2`、`ai_deerflow_wiki`、`ai_tool_ppt_maker`）。这些目录**不在 git 里**，`git checkout` 救不回来——只有备份能救。

## 六bis、执行结果（2026-11-21 完成）

**全局 CLI：1.15.0 → 2.1.1 ✅　14/14 项目全部升级完成。**

| 项目 | 官方技能 | 遗留命令 | 未提交 |
|---|---|---|---|
| `ai_deerflow_dr_v3` | 6 | 0 | 0 |
| `ai_dsh_bsimulation` | 6 | 0 | 10（**你自己的归档操作，待提交**） |
| `ai_pi_deep_research` | 6 | 0 | 0 |
| `ai_tool_bsimulation` | 6 | 0 | 0 |
| `ai_deerflow_deep_research_v2` | 6 | 0 | 0 |
| `ai_tool_deepresearch` | 6 | 0 | 0 |
| `ai_deerflow_wiki` | 6 | 0 | 0 |
| `ait_exam_openspec_calender` | 6 | 0 | 0 |
| `ait_exam_openspec_demo` | 6 | 0 | 0 |
| `ait_exam_openspec_ticketflow` | 6 | 0 | 0 |
| `ai_tool_ppt_maker` | 6 | 0 | 0 |
| `ait_exam_haitai` | 6 | 0 | 0 |
| `openspec-schemas` | 6+2 自定义 | 0 | 0 |
| `ait_exam_openspec_plms` | 6 | 0 | 0 |

**过程中清掉的乱摊子**（都是历史遗留，与本次升级无关）：

| 项目 | 清理内容 |
|---|---|
| `ai_deerflow_wiki` | `df_home0/` —— 测试残留（`test-user-autouse/…/demo-skill.jsonl`） |
| `ait_exam_openspec_calender` | 空的 `AGENTS.md`；提交了「旧 `openspec/AGENTS.md`/`project.md` → `config.yaml`」的迁移 |
| `ait_exam_openspec_ticketflow` | `_eval_output/` 加入 `.gitignore`（保留文件，不进版本库） |
| `ai_tool_deepresearch` | 恢复了误删的 `skills-lock.json` |
| 4 个项目 | 删除 11 个指向已下线全局技能的悬空链接 `resolving-merge-conflicts` |
| `ai_deerflow_dr_v3` | 清理脚本遗留的 `config.yaml.bak.*` |

**仍需你做的**：

1. `ai_dsh_bsimulation` 里有你自己的未提交改动（`cockpit-single-owner` 归档），提交即可。
2. **重启 IDE**（Cursor / Claude Code），否则看不到新技能。
3. 选做的清理：如果你不再用 Cline，可删掉 `ait_exam_openspec_plms` 之外的 Cline 相关目录。

## 七、回滚

### 单个项目回滚

```bash
cd ~/<项目>
git checkout -- .        # 恢复被改/删的受控文件
git clean -nd            # 先看新增了什么（.agents/skills 等）
git clean -fd            # 确认后清理
```

⚠️ **不要用 `git stash`**。2.0 会把技能目录变成链接，实测 `git stash` 会直接失败：
`error: '…/SKILL.md' is beyond a symbolic link` / `Cannot save the current worktree state`。

### 全局 CLI 回滚

```bash
npm install -g @fission-ai/openspec@1.15.0
```

> ⚠️ **回滚到 1.x 时别忘了项目目录备份**：1.x 期望每个工具自己的拷贝以及 `/opsx:*` 命令文件；若项目已跑过 2.x 的 `openspec update`（尤其 5 个把工具目录写进 `.gitignore` 的项目），降级 CLI 后必须一并执行 `./upgrade-all.sh --apply --restore`（或按项目 `--only <项目>`）从 `~/openspec-upgrade-backups/` 恢复升级前的 `.tgz` 备份。

### 全局技能清理（如果误装了全局作用域）

2.1 的全局技能通过 `skills` 包安装到 `~/.agents/skills/` 及各非通用工具的全局技能目录（如 `~/.claude/skills/`、`~/.gemini/antigravity/skills/` 等），并写入锁文件 `${XDG_STATE_HOME:+$XDG_STATE_HOME/skills/.skill-lock.json}`（未设 `XDG_STATE_HOME` 时为 `~/.agents/.skill-lock.json`，见 `skill-installer.ts:49-53`）。优先用 `npx skills` 统一移除，避免锁文件与外围工具目录残留：

```bash
# 查看已装的全局技能
npx skills list -g

# 用 skills 包一并清理全局目录与 .skill-lock.json 记录
npx skills remove -g \
  openspec-explore openspec-new-change openspec-continue-change \
  openspec-apply-change openspec-update-change openspec-ff-change \
  openspec-sync-specs openspec-archive-change openspec-bulk-archive-change \
  openspec-verify-change openspec-onboard openspec-propose
```

## 八、执行前复检（状态会变，动手前重跑）

```bash
# 1) 还有多少项目
cd ~ && find . -maxdepth 2 -name openspec -type d -not -path "*/node_modules/*" | wc -l

# 2) 哪些项目有未提交改动
for d in */; do [ -d "$d/openspec" ] && [ -n "$(git -C "$d" status --porcelain 2>/dev/null)" ] && echo "脏: $d"; done

# 3) 全局 CLI 现状
openspec version --json
```

## 八bis、如果哪天要用 presets：先升级，再 link

这份 runbook 的产物停在 **2.1.1**。v2.4.0 之后多了一条**硬门控**，只在你想用 presets 时才触发，但触发时很致命：

> **link 一个 preset 之前，项目里每个人和它的 CI 都必须先升级到 2.4.0 及以上。**

| 老 CLI 会遇到 | 它怎么做 |
|---|---|
| `config.yaml` 里的 `presets:` | **静默忽略**，没有任何警告 |
| change 只有 `preset`、没有 `schema` | `status` 与 instructions 报 "Invalid metadata" 停下；`list` 仍能列出 |
| 同上跑 `archive` / 不带 `--strict` 的 `validate` | 只警告"未识别的键"，然后**不带 preset 把活干完** |

最后一行才是危险点：它会用**错的配置**完成任务，还不报错。

**判断方法**：`openspec --version` 低于 2.4.0 就先升。CI 里同样要钉版本，否则本地能过、CI 上静默降级。

**升级动作**（与本 runbook 第二~四节相同，只是目标版本变了）：

```bash
npm install -g @fission-ai/openspec@latest
openspec --version                      # 期望 2.4.x
# 然后逐个项目
openspec update --dry-run --json | jq .asks   # v2.4.0 起：true 表示真跑会弹问题
openspec update
```

顺带一条 v2.4.0 的新用法：`update --dry-run --json` 多了 `asks` 字段。批量升 14 个项目时，只有 `asks: true` 的项目需要开交互终端，其余可以直接非交互跑完。

> **2026-12-13 更新**：v2.4.2 已执行，结果与今后的项目发现/自动升级协议见文末《2026-12-13 · v2.4.2 执行记录与项目发现协议》。

## 九、一句话策略

> **先升 CLI（一次），再 `./upgrade-all.sh --apply --clean --commit` 一把推完。脚本会逐项目备份、清理、校验、独立提交；坏了用 `--restore` 回滚。**

真正的风险不是 OpenSpec 会不会改坏东西，而是**你不留退路**——5 个项目的工具目录压根不在 git 里。备份就是那个退路。

## 2026-12-13 · v2.4.2 执行记录与项目发现协议

### 执行记录

| 项 | 结果 |
|---|---|
| 全局 CLI | ✅ 2.1.1 → **2.4.2**（`npm install -g @fission-ai/openspec@latest`，在 nvm node v24.23.0 下执行；`config.json` 已按目录内 `.bak` 惯例备份） |
| ✅ 已升级（7 仓） | `ai_deerflow_dr_v3`（练手）、`ai_deerflow_deep_research_v2`、`ai_pi_deep_research`、`ai_tool_bsimulation`、`ai_tool_deepresearch`、`ai_tool_ppt_maker`、**`ai_dsh_bsimulation`**——各仓 `.agents/skills` 的 diff 由各仓自行提交；**注意 `ai_tool_bsimulation`、`ai_tool_ppt_maker`、`ai_dsh_bsimulation` 三仓的 `.agents/skills` 在 `.gitignore` 里（技能不入库），更新只落盘、无提交动作** |
| ✅ dsh 单独说明 | **`ai_dsh_bsimulation`**：技能已刷到 2.4.2（该仓 `.agents/skills` 不入库，只落盘）；其 `openspec/AGENTS.md` 是团队深度定制的手册（69 行，门禁校验 ≥60 行），**已恢复为真实文件**，git 与 HEAD 一致——不叫别的名字、不是符号链接。今后该仓升级：交互终端里对 legacy 询问**答 No**（技能照常刷新、手册不动），或用「备份 → `--force` → 还原」包装；上游对 `openspec/AGENTS.md` 无内容豁免（`legacy-cleanup.ts:901` 无条件删除），符号链接方案虽能骗过检测但被用户否决（门禁要求真实文件） |
| 📋 留手动（5 仓） | `ait_exam_haitai`、`ait_exam_openspec_calender`、`ait_exam_openspec_demo`、`ait_exam_openspec_plms`、`openspec-schemas`（后者有自定义 schema/技能，升完需人工核对保留项）——用户决定不再由本流程代管 |
| 🪦 视为消亡（1 仓） | `ai_deerflow_wiki`——目录已清空且无 `.git`。**项目不在了就直接跳过，不清理清单条目** |

### 今后的项目发现与自动升级协议

1. **清单来源**：`~/.local/share/openspec/projects.json`（CLI 自己维护的 known-projects）。它是记录不是开关——不会自动遍历，升级永远是逐仓显式执行。
2. **探活过滤**：逐项检查目录是否存在且非空；**不存在/已清空 → 直接跳过**（不删清单条目）。排除三类：`ai_dev_spec`（源码拷贝非消费项目）、`OpenSpec` 本仓库（静态分发）、`~/.trae/worktrees/` 下副本。
3. **状态探针（只读）**：`openspec/` 存在？`.agents/skills` 存在？`config.yaml` 的 `skillsScope`？`git status --porcelain` 脏度？
4. **安全门（dry-run 三查）**：先 `openspec update --dry-run --json`，任一命中即跳过真跑、留人工——`asks=true`（含 legacy-artifacts）、`globalSkills.changes[]` 含 `edited/unknown`、`failures` 非空；全绿才真跑 `openspec update`。
5. **升级后**：各仓提交 `.agents/skills` diff（`.gitignore` 仓无此动作）；两段式与 `--force` 口径见 FAQ 16 升级专题。
6. **`openspec/` 内有团队自定义文件被 legacy 清扫盯上时**：先核实内容是否定制（查 git 历史与模板比对）。**定制文件保留真实文件**：升级走交互终端对 legacy 询问答 No，或「备份 → `--force` → 还原」包装；上游无内容豁免口（如 dsh 的 `openspec/AGENTS.md`，`legacy-cleanup.ts:901` 对该路径无条件删除）。若确系无主遗留则 `--force` 清掉。
