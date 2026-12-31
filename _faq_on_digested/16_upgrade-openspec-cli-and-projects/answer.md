# 升级与迁移：先升全局 CLI，再刷新每个项目技能

## 一句话结论

**OpenSpec 没有 `openspec upgrade` 命令。安全升级永远分两步，顺序不能反：① 按当初的安装方式升级全局 CLI；② 对每个项目先 `openspec update --dry-run --json` 预演风险，再跑 `openspec update` 刷新技能与清理旧文件。**

![OpenSpec 两段式安全升级决策流程](figures/01-two-step-upgrade-flow.svg)

> **先记三条底线**：升级前**必须 `git commit`（别 `git stash`）**；v2.4.1 起覆盖手工改过的全局技能会先询问（拒绝则保持不变并 `exit 1`）；升到 v2.5.0 后**必须跑一次 `openspec update`**，否则本机跑的还是旧版技能长文（Explore 之外，Propose/Apply/Verify 等也已再瘦身）。
>
> **源码基线**：统一对齐 [`../README.md`](../README.md)（核心实现：`src/core/version-check.ts`、`src/cli/index.ts`、`src/core/update.ts`）。

---

## 升级前先做三件事（回滚的前提）

**升级本身很难彻底回退**——CLI 可以降级，但项目里被改过的文件、全局技能目录，都靠你事先留的后路。动手前花两分钟做完这三件：

1. **记下自己是怎么装的**。这条决定回滚要用哪条命令：
   ```bash
   openspec version --json      # 看 install.scope 与 install.location
   ```
   `install.scope`（`src/core/version-check.ts:606` 的 `getCliInstallInfo()`）只会是 `global`（npm/pnpm/bun/yarn/volta/homebrew/nix 等全局安装）、`standalone`（单文件二进制）、`project`（项目本地 `node_modules` 依赖）、`temporary`（npx/dlx/bunx 等临时缓存）或 `source`（git clone 源码；无法判定归属时为 `null`——注意**没有 `local` 这个值**）。

2. **把项目状态提交干净**（不是 `stash`，原因见下）：
   ```bash
   git status --short           # 必须是干净的，或先提交
   ```

3. **记下全局技能目录是否存在**（只在你用过全局作用域时需要）：
   ```bash
   ls -d ~/.agents/skills ~/.claude/skills 2>/dev/null
   ```
   这两个目录在仓库之外，git 管不到它们。

> **为什么强调「提交」而不是 `git stash`**：v2.0 的 `update` 会把「每个工具一份技能目录」改成**指向 `.agents/skills/` 的链接**。目录变成链接之后，`git stash` 会直接失败：
> ```
> error: 'skills/a/SKILL.md' is beyond a symbolic link
> fatal: Unable to process path skills/a/SKILL.md
> Cannot save the current worktree state
> ```
> 这时你已经**没法用 stash 存盘**了。`git checkout -- .` 仍能恢复（实测可用），但前提是那些文件在 git 里有记录——所以升级前必须提交。

## 第 1 段：升级全局 CLI

### 版本检查在什么时候、受什么门控

**自动的 CLI 版本检查只发生在 `openspec update`**（`getAvailableCliUpdate()` 只在 update 命令里被调用；`openspec init` 不做）。另有一个**手动入口**：`openspec version --check`，走同一个 `checkForCliUpdate()`，但**门控不一样**——这点 v1.16.1 改过，别按老印象理解。

`isCheckEnabled(requested)` 的判定顺序（`src/core/version-check.ts:71`）：

| 条件 | 影响 |
|---|---|
| `OPENSPEC_NO_UPDATE_CHECK` 已设置 | **无条件关闭**，显式 `--check` 也挡 |
| `NODE_ENV=test` | **无条件关闭**，显式 `--check` 也挡 |
| **显式 `openspec version --check`**（`requested = true`） | **到此为止，直接放行**——后面的门控全部跳过 |
| 下面这些只挡 `update` 的后台检查 | |
| CI 环境 | 关闭后台检查 |
| `DO_NOT_TRACK=1` / `OPENSPEC_TELEMETRY=0` | 关闭后台检查 |
| 全局 config `telemetry.enabled === false` | 关闭后台检查 |
| 全局 config 读不出来/解析失败 | 关闭后台检查（无解析的配置里可能正藏着关闭项） |

**一句话**：`openspec version --check` 是你主动要的一次查询，**在 CI 里、在关掉遥测的机器上也照样跑**；能挡住它的只有 `OPENSPEC_NO_UPDATE_CHECK` 和 `NODE_ENV=test`。而 `openspec update` 顺带的那次检查，上述所有开关都生效——所以为了关遥测设了 `telemetry.enabled: false` 之后，`update` 不再提示新版本，但你随时可以手动 `--check`。

### 各安装方式的升级命令

CLI 会识别自己是**怎么被装的**（`getCliInstallInfo()` 的 scope/packageManager；standalone 走 `getStandaloneBinaryPath()`），然后给对应命令（`GLOBAL_UPGRADE_COMMANDS`；standalone 为 `openspec install`）：

| 安装方式 | 升级命令 |
|---|---|
| npm 全局 | `npm install -g @fission-ai/openspec@latest` |
| pnpm 全局 | `pnpm add -g @fission-ai/openspec@latest` |
| bun 全局 | `bun add -g @fission-ai/openspec@latest` |
| yarn 全局 | `yarn global add @fission-ai/openspec@latest` |
| volta | `volta install @fission-ai/openspec@latest` |
| Homebrew | `brew upgrade openspec`（**不会**给 npm 命令，也不提供 `npm install -g` 的建议） |
| Nix | **不给升级命令**——由 Nix 管理，走你的 flake/nixpkgs 版本 |
| npx / 临时缓存 | `npx @fission-ai/openspec@latest update`（这条命令本身就算一次完整更新） |
| 项目本地依赖 | 更新该项目的 `@fission-ai/openspec` 依赖（走该项目的包管理器） |
| git clone 源码 | 没有升级建议——版本就是分支说的，`git pull`/切 tag 即可 |
| standalone 单文件（v1.15.0+） | `openspec install`（原地重装；`version --check` 会给出这条命令） |

v1.15.0 起 CLI 也可能是 standalone 安装：`openspec version` 会标 `(standalone)`，`--json` 的 `install.scope` 为 `standalone`，升级命令是 `openspec install`（若 PATH 上的 `openspec` 是别的副本，会给带全路径的重装命令）。standalone 不需要 Node.js；npm 等包管理器方式需要 Node.js **22.20.0+**（**v2.1.0** #2241 起；v1.16.0–v2.0.0 是 22.12.0；Node 20 已 EOL，且只有 Node 20 上的 npm 安装受影响）。

### 交互式 npm 全局：`openspec update` 可以替你升级

在**npm 全局安装 + 交互终端（stdout 是 TTY）**下，`openspec update` 检测到新版本时会直接**询问是否先升级**，确认后它替你跑 `npm install -g @fission-ai/openspec@latest`，成功后**用新 CLI 重跑 update**（`rerunUpdateWithUpgradedCli`，见 `src/core/version-check.ts:1029`；调用点在 `src/cli/index.ts:429`）。这样本轮生成的投递文件就是新 CLI 的，不用你手工分两步。非 npm 全局（pnpm/bun/yarn/volta/homebrew/nix）、项目本地依赖（`project`）、npx 缓存（`temporary`）、源码 clone（`source`）都不会触发；**`npm_config_registry` 指向非官方源时也不会**（`canSelfUpgrade()` 里的 `isDefaultRegistry()` 检查）——企业私有镜像/npmrc 场景下不会触发交互自升级，只打印命令。

---

## ⚠️ v2.4.0 新增的硬门控：link preset 之前必须全员升级

如果你的项目要用 presets（跨项目复用一套配置），**先升 CLI、先跑 `update`，再去 link**。原因：

| 老 CLI 遇到的情况 | 它怎么做 |
|---|---|
| `config.yaml` 里的 `presets:` | **静默忽略**，一个字的警告都没有 |
| change 只有 `preset`、没有 `schema` | `status` 与 instructions 报 "Invalid metadata" 停下，但 `list` 能列出来 |
| 同上，跑 `archive` / 不带 `--strict` 的 `validate` | 只警告"未识别的键"，然后**不带 preset 继续把活干完** |

最后一行才是真正危险的地方：它会用**错误的配置**完成任务，而且不报错。所以这不是"建议升级"，是门槛——**项目里每个人和它的 CI 都要先升级，才能 link 第一个 preset**。

判断方法：`openspec --version` 只要不是 2.4.0 及以上，就先升。CI 里同样要钉版本。

---

## 第 2 段：每个项目跑 `openspec update`

### 为什么项目还要再动一次

投递到仓库或用户级目录的 `SKILL.md`（以及 1.x 曾生成的命令文件）是 CLI **用自己当前版本的模板生成**的。0.x/1.x 生成的 `SKILL.md` 在 frontmatter 里带 `generatedBy: "<version>"`；当前实现里 `expectedSkillFiles()` 调用 `stripVolatileFrontmatter()`（`src/core/skill-installer.ts`、`src/core/shared/skill-generation.ts`）**剥掉了 `generatedBy:` 行**（若技能含 `references/` 子文件如 `openspec` router，还会把内容哈希写入 `metadata.references`），安装出的技能目录与仓库内发布的文本逐字节一致。旧 CLI 留下的文件只描述旧工具、旧 workflow、旧语义——例如 v2.2.0 的 `/openspec` router、v2.3.0 的 Lifecycle Actions 检查点指令，或 v2.0/v2.1 的共享 `.agents/skills/`、全局作用域，旧 CLI 根本不知道。所以「升级全局 CLI」≠「项目和本机技能自动跟上」。

**升到 2.5.0 后这一步不是可选的**：v2.4.2 先瘦身 Explore；v2.5.0 又把 Propose / Apply / Update / Sync / Archive / Bulk archive / Verify 缩短，并把条件步骤移入 `references/`。上游 CHANGELOG 明确要求升级后跑 `openspec update` 刷新已装技能；不刷新的话，本机所有会话里跑的还是旧版长文。

### `openspec update` 做了什么（四阶段速览）

1. **检查与作用域决定**：先查 CLI 更新（`--dry-run` 跳过）；登记 `projects.json` 并读取本机全局技能；按 `skillsScope: project` / 环境变量 / 交互询问决定留在项目内还是切全局。
2. **迁移与退役清理**：迁移旧工具目录（如 `.kimi`→`.kimi-code`、`.codex`→`.agents/skills/`）并清理已退役工具（如 `amazon-q`）未改动的文件。
3. **重投递 Skills 并清扫旧产物**：检测过期或正文漂移的技能；通过本地 npm 包离线安装 skills（`.agents/skills/` 单份真身 + 链接/拷贝）；按内容指纹清掉未改动的 1.x 命令文件与历史残留（改过的保留，symlink 永不碰）。
4. **Copilot Cloud 与作用域隔离**：仅维护已启用或已有 managed 文件的 Copilot Cloud；项目保留自有技能时**绝不改动本机全局技能**（`#2332`）。

<details>
<summary>硬核解剖：展开 UpdateCommand 完整 12 步源码流程</summary>

1. **先查 CLI 更新**（`src/cli/index.ts:386-429`，见上；`--dry-run` 跳过网络检查）。
2. **记录已知项目与检查本机全局技能**：非 `--dry-run` 时把当前项目绝对路径记入 `<globalDataDir>/projects.json`（`rememberProject`，`src/core/known-projects.ts`；写失败静默忽略）；同时用 `readGlobalSkills()` 检查本机是否已装有全局技能（若有，在**没有 `openspec/` 的目录**直接跑 `openspec update` 也合法，会走第 12 步刷新全局技能）。
3. **交互式技能作用域询问**（v2.1.0，`src/core/update.ts:222-283`，仅交互终端、非 `--dry-run`、非 `--force`）：
   - 若项目自己装有技能（`projectHasOwnSkills`）且未在 `openspec/config.yaml` 记录 `skillsScope: project`，询问 `"Where should OpenSpec keep this project’s skills?"`：选 **`Keep in this project`** 会把 `skillsScope: project` 写入 `openspec/config.yaml`（提交后全队不再被问），继续项目内更新；选 **`Switch to global`**（若开启了 Copilot cloud 会先确认是否关闭）直接委派给 `InitCommand({ scope: 'global', ... })` 安装本机全局技能并移除仓库内的旧技能/命令文件后返回。
   - 若项目内和本机都没有技能、且 `OPENSPEC_SKILLS_SCOPE !== 'project'`，询问 `"Set up OpenSpec skills for your coding tools on this machine?"`，确认后同样委派 `InitCommand({ scope: 'global' })`。
   - **v2.4.1 起（`f3909b9` #2413）** `init --scope project` 会自动写入 `skillsScope: project`（详情见 [`releases/v2.2-v2.4.md`](releases/v2.2-v2.4.md)）。
4. **迁移 legacy 工具目录与一次性 profile 迁移**：`migrateLegacyToolDirs`（如 `.kimi` → `.kimi-code`）+ `migrateIfNeededShared`（如 1.8.0 把 **Codex 的 `.codex` skill 树迁到共享 `.agents/skills/`**，保留用户定制文件；并按已装工作流做一次性全局 `config.json` profile 迁移）。
5. **清理已退役工具**（`cleanUpRetiredTools`，`src/core/retired-tools.ts`）：对 `RETIRED_TOOLS` 中的 **Amazon Q Developer（`amazon-q` / `.amazonq`）** 移除早期版本生成的未改动文件，用户改过的文件保留并列出，提示改用 Kiro。
6. **检测哪些工具过期或正文漂移**：`getToolVersionStatus()` 对 0.x/1.x 技能读 `extractGeneratedByVersion()`，对无 `generatedBy:` 的共享技能比对归一化文本与 `expectedSkillFiles(currentVersion)`（含 `SKILL.md` 及 `metadata.references` 哈希；1.x 纯命令安装永远视为过期）；同时 `findToolsWithDriftedSkills()`（`src/core/update.ts`）逐文件比对 `SKILL.md` 正文与当前模板，揪出版本号没变但正文被外部篡改的技能。全部一致且无遗留清理项时输出「All tools are up to date」。
7. **只装 skills（`delivery` 已退役）**：1.x 曾按全局 `delivery`（`skills` / `commands` / `both`）分流；**v2.0.0 起 `delivery` 退役**（#2223，`config set delivery` 仅作兼容空操作保留），一律通过 `skills` 包从本地 npm 包离线安装 skills（#2283），**命令文件已移除、不再生成**。
8. **单份共享根 + 链接/拷贝**：**1.x** 靠 `.openspec-target` 做多工具写者仲裁；**2.x** 里 `.agents/skills/` 是项目内唯一真身（#2269 起也识别并刷新 `npx skills add` 装入项目的技能），其他工具目录放相对链接（无法建链接或 Windows `--scope project` 下用拷贝），`.agents/skills/.openspec-target` 改为记录该项目已配置工具 ID 的清单。调用形式一律走技能名：Claude Code 等用 `/openspec-<name>`，Zed 用 `/openspec-*` 或 `@openspec-*`，Codex 用 `$openspec-*`。
9. **按内容指纹清理 legacy 与 1.x 命令文件**（v1.17.0 + v2.0.0 #2223）：只有内容匹配已发布版本指纹（`isReleasedGeneratedContent`）的无主旧文件与 1.x 命令文件才会被自动删除；用户改过的保留并列出；路径上任何一段是 symlink 就完全不碰（即使加 `--force`）。
10. **清扫旧版本残留路径**（`released-output-sweep.ts`）：清掉当前版本不再写入路径上未改动的历史产物并回收空父目录，使 `update` 能从 **0.12 以来任意版本一次跑完**。（1.17.0 短暂存在过的命令弃用提示已在 2.0 删除。）
11. **Copilot cloud 文件**：`openspec update` 从不弹窗询问它——只刷新「`openspec/config.yaml` 已 `githubCopilot.cloudAgent: true`」或「旧项目已存在 managed cloud 文件」的 Copilot 项目；用户改过的文件永不覆盖/删除；显式 opt-out 只删 managed 文件。
12. **作用域隔离刷新（v2.3.0 `#2332`）**：项目内跑 `openspec update` 时，若该项目通过自有技能、`skillsScope: project` 或待迁移的旧工具目录保留本地技能（`keepsOwnSkills`），`update` **只更新项目内技能，绝不改动本机全局技能**（若同时发现全局 `universal` 技能过期，只提示到项目外再跑 `openspec update`）；只有在不保留项目级技能且本机已装全局技能时，才会把 `~/.agents/skills/`、各工具全局技能目录及 `.skill-lock.json` 刷新到当前 CLI 版本与生效 profile（即使在没有 `openspec/` 的目录运行也合法）。

</details>

### 先预演：`openspec update --dry-run`

v1.15.0 起，真跑之前可以先看计划：`openspec update --dry-run` 列出会 `add`/`update`/`delete` 的文件、归属 tool、交互式运行会问的步骤（`notes`）以及会失败的工具（`failures`，不中断其余计划）；不写任何文件。`--json` 给机器读，且只能与 `--dry-run` 同用。预演和真实更新走同一条写入路径，不是两套逻辑——预演通过不代表真实一定成功（权限/竞态仍可能失败），但计划内的新增/修改/删除不会漏报。

### `asks`：判断"要不要为人开终端"（v2.4.0）

`--dry-run --json` 的返回多了一个布尔字段 `asks`，回答的是：**如果我不用 dry-run 真跑一遍，会有人被提示吗。**

批量升级 14 个项目时它很有用——只有 `asks: true` 的项目需要开交互终端，其余可以直接非交互跑完。

三条边界：

- `--force` 下恒为 `false`（强制的意思就是别问）。
- **不含 CLI 升级提示**：那依赖一次 dry run 从不做的版本检查。
- dry run 命中提示点后**按非交互继续跑完**，而不是停在第一个提示。

### `globalSkills`：提前看到机器级技能会被怎么动（v2.4.1）

`--dry-run --json` v2.4.1（`2f2ca62` #2418）起另加独立块 `globalSkills`：`write: 'definite' | 'possible'`、可选 `toolSelectionPending`，以及逐文件 `changes`（每条带 `edit: 'clean' | 'edited' | 'unknown'`）。

对批量升级 14 个项目的场景它回答的是 `asks` 答不了的问题：**这台机器的全局技能哪些文件会被替换/删除，其中哪些是有人改过的**（`edited`/`unknown` 的会触发询问）。升级流程相应变成：先 `--dry-run --json` 看 `globalSkills`，`edited` 非空的项目要么让人在场回答询问，要么确认改动可丢弃后 `--force`。

### `--force` 什么时候用

智能检测认为 up to date、但你怀疑模板变了没触发版本戳差异时，用 `openspec update --force` 强制全部重生成。

**v2.4.1 起 `--force` 多了一个关键语义：批准替换/删除被编辑过或无法验证的全局技能文件**。不加 `--force` 时，交互终端会列出受影响路径并询问（**默认 No**）；拒绝、取消或无法交互（如 CI）时**全局与项目技能保持不变并以 exit 1 结束**——升级不会半途把你的手工修改冲掉。另注意 `--tools` 单独传入不算批准（v2.4.1 起 update 转投 init 时也不再透传 `--tools`，让编辑确认照常发生）。所以批量升级前先用 dry-run 的 `globalSkills` 段确认哪些机器有 `edited` 文件，再决定是人在场回答还是明确 `--force` 丢弃。

**v1.17.0 起，清理旧文件不再需要 `--force`**：以前 `update` 会因为“检测到 legacy 产物”而要求 `--force` 或终端确认，现在只要这些文件**没人编辑过**就直接删——因为指纹证明里面没有用户内容。还剩两个要 `--force` 的地方：`~` 里的共享 prompt 文件（同一台机器多个项目共用，不替它们擅自决定）、以及别处仍在使用但你想强制清掉的情形。工具更新失败时整个清扫会跳过，旧文件保留。

---

## 验证

升级前：

```bash
openspec version --json                  # 记下 install.scope/location，回滚时靠它选命令
git status --short                       # 必须是干净的，或先提交
```

升级后、动项目前：

```bash
openspec --version                       # 全局 CLI 已是新版本
openspec version --check                 # 看安装形态与升级命令（standalone 会给 openspec install）
```

每个项目：

```bash
openspec update --dry-run                # 先预演：会改/删哪些文件（--json 可给机器读）
git status --short                       # 对照预演，确认没有意外改动
openspec update                          # 真跑（需要强制重生成时加 --force）
git diff --stat                          # 跑完再核对一遍
```

出问题：

```bash
git checkout -- .                        # 先回退项目（不要用 git stash，会失败，原因见上）
openspec install 1.17.0                  # 再决定要不要回退 CLI（按安装方式换命令）
```

## 为什么顺序不能反

`openspec update` 是从「当前这个 CLI」的模板生成文件的。**先跑 update、后升 CLI** = 用旧 CLI 生成旧文件，等于白做，升完还得再跑一遍。所以正确姿势是：先升全局 CLI（或让 `openspec update` 的交互提示替你升），**升完再对每个项目跑一次 `openspec update`**。

## 出了问题怎么回滚

![OpenSpec 升级爆炸半径与三层回滚边界](figures/02-blast-radius-and-rollback-layers.svg)

分三层看：**CLI、项目、全局技能**。三层要分别处理，因为它们不在同一个地方。

### 第 1 层：回退全局 CLI

所有包管理器都保留历史版本，把版本号换掉重装即可（示例回退到 `1.17.0`）：

| 安装方式 | 回滚命令 |
|---|---|
| npm | `npm install -g @fission-ai/openspec@1.17.0` |
| pnpm | `pnpm add -g @fission-ai/openspec@1.17.0` |
| bun | `bun add -g @fission-ai/openspec@1.17.0` |
| yarn | `yarn global add @fission-ai/openspec@1.17.0` |
| volta | `volta install @fission-ai/openspec@1.17.0` |
| **standalone** | `openspec install 1.17.0`——版本号带不带 `v` 都行（`1.17.0` / `v1.17.0` 均可），但**只接受已发布的 release** |
| standalone（CLI 已坏，改用脚本） | `curl -fsSL https://openspec.dev/cli/install.sh \| OPENSPEC_VERSION=v1.17.0 sh` |
| Homebrew | 默认 tap 只保留最新版，**装不回旧版**。要回退：先 `brew unlink openspec`，再按 standalone 方式把旧版装到 `~/.local/bin`（注意 PATH 顺序） |
| Nix | 改你的 flake / nixpkgs ref，OpenSpec 这边没有命令 |

> `openspec install <version>` 的版本号校验接受 `1.17.0` 和 `v1.17.0` 两种写法（也接受 `-beta.1` 这类预发布后缀），但不接受 `latest` 以外的其它词。**装回旧版时它会真的去下载那个旧版的资产**，不是只改个版本标记。

### 第 2 层：回退项目里的改动

`openspec update` 除了改当前项目内的文件，还可能写**仓库之外**的四处位置：① 全局 `config.json`（一次性 profile 迁移）；② `<globalDataDir>/projects.json`（本地已知项目列表）；③ `~/.codex/prompts/`（仅在确认或 `--force` 清理旧全局 Codex prompt 时）；④ 本机已装全局技能时的 `~/.agents/skills/`、各工具全局技能目录以及 `~/.agents/.skill-lock.json`（若设了 `XDG_STATE_HOME` 则为 `$XDG_STATE_HOME/skills/.skill-lock.json`）。**仓库内的改动**直接用 git 撤销，仓库外的全局技能见第 3 层：

```bash
git diff --stat                 # 先看它到底改了什么
git checkout -- .               # 恢复所有被修改/删除的受版本控制文件
git clean -nd                   # 预演：哪些「新增」文件会被清掉（先看，别急着 -f）
git clean -fd                   # 确认无误后再删
```

注意 `git clean` 会连你自己新加的文件一起删，**先跑 `-n` 看清单**。

如果旧版本用的是「每工具一份技能目录」，恢复后**需要重装旧版 CLI 再跑一次 `openspec update`**，否则那些目录的链接会指向已经不存在的新结构。

### 第 3 层：清理全局技能

全局技能与锁文件都在仓库之外，git 完全管不到。优先用 `skills` 包一次清干净（会同步更新全局目录、各 agent 专属全局目录以及 `.skill-lock.json`）：

```bash
npx skills list -g                                 # 查看已注册的全局技能（共 13 个，含 openspec 路由器）
npx skills remove -g openspec openspec-explore openspec-propose openspec-apply-change \
  openspec-update-change openspec-sync-specs openspec-archive-change \
  openspec-new-change openspec-continue-change openspec-ff-change \
  openspec-verify-change openspec-bulk-archive-change openspec-onboard
```

若手工删除，除了 `~/.agents/skills/openspec-*` 与各工具自己的全局技能目录（如 `~/.claude/skills/openspec-*`、Antigravity 等非通用全局目录），还要同步清掉锁文件 `~/.agents/.skill-lock.json`（或 `$XDG_STATE_HOME/skills/.skill-lock.json`）里的 `openspec-*` 条目，避免残留锁记录。

删掉不影响任何项目的 `openspec/` 目录——技能只是让 agent 知道怎么用 OpenSpec，项目真相在仓库里。

### 回不去的部分

| 项 | 为什么 |
|---|---|
| 没提交过的项目文件 | `update` 删掉后 git 里没有，谁也找不回 |
| Homebrew 的旧版本 | brew 不保旧版，只能换回 standalone 方式 |
| 全局配置的历史值 | `~/.config/openspec/config.json` 由 `config set` 改写，没有版本历史；关心就先 `cp` 一份 |

**最省事的保险**：升级前把要动的项目 `git commit`，全局配置 `cp ~/.config/openspec/config.json ~/openspec-config.bak`。真出事，两层都有退路。

## 升级的爆炸半径：会波及别的项目吗

**结论先说**：`openspec update` **只动你运行它的那个项目**，加上全局配置；如果一个项目从没用过 OpenSpec，它不会被创建、也不会被修改。但**一旦你装了全局技能，就会有跨项目共享面**——这是 2.1 唯一真正的「副作用」。

### 不会被波及的

| 情形 | 为什么 |
|---|---|
| 别的、你没运行过 `update` 的项目 | `update` 不接受「批量升级所有项目」的入口；它只处理当前路径 |
| 从没用过 OpenSpec 的项目 | 不会被创建 `openspec/`；那是 `init` 的动作，`update` 不做 |
| 你机器上的项目清单 `projects.json` | 它**只写不读**。`init`/`update` 会记下自己跑过哪里，但生产代码里没有任何地方读这个清单去遍历别的目录（`readKnownProjects` 只在测试里被调用）。所以它不会变成「自动升级所有项目」的开关 |

### 会波及的：全局技能

如果你选过全局作用域，技能落在**用户级目录**（例如 Claude Code 的 `~/.claude/skills/`，由 `skills` 包定义），不在任何项目里。于是：

- 这些技能会出现在你**每一个** Claude Code 会话的技能列表中，**包括完全没用过 OpenSpec 的仓库**
- 在**非项目级技能仓库**（或任意无 `openspec/` 的目录）里跑 `openspec update`，会刷新这套全局技能；而在**已保留项目级技能或声明 `skillsScope: project` 的仓库**里跑 `openspec update`，则**严格只刷新本项目、绝不触碰全局技能**（详见上文「单次执行隔离」）。
- **v2.4.1 起刷新动作有编辑保护**（`2f2ca62` #2418）：替换或删除**被编辑过或无法验证**的全局技能文件前必须询问（默认 No，`--force` 才跳过）；判定靠安装时记录的 Git tree hash——上次发版的正常差异算 `clean` 静默更新，同版本下内容不符才是真编辑。以前“update 顺带覆盖你对全局技能的手工修改”这个风险点，现在被压缩到“要先过一道默认 No 的询问”。

### 为什么实际风险比你担心的小

技能自带一道**项目检查守卫**（`src/core/templates/workflows/project-root.ts` 的 `PROJECT_ROOT_GUARD`）：任何会写文件的动作之前，先跑 `openspec list --json` 读 `root`。

- `root` 是对象 → 项目正常，继续
- `root: null` → **这里没有 `openspec/`**，技能**停下，不创建、不修改任何文件**

而且区分两种进入方式：

- **agent 自己选中的技能**（你没提 OpenSpec）→ 它放弃 OpenSpec，按普通请求回答，不打扰你
- **你点名调用的技能** → 它会停下来问你：在这里 `openspec init`、用 `--store` 指定 store、还是不用 OpenSpec

所以**不会有一个陌生仓库被偷偷塞进 `openspec/` 目录**。唯一的「痕迹」是技能出现在列表里。

### 想彻底隔离就选项目作用域

注意 `openspec init` 与 `openspec update` 读取的作用域配置位置（`src/core/init.ts:385-408` 与 `src/core/project-skills-scope.ts:30`）：

```bash
# 新建/初始化项目时写入仓库内技能（三选一）：
openspec init --scope project                        # 1) 显式传 --scope project
OPENSPEC_SKILLS_SCOPE=project openspec init          # 2) 环境变量
openspec config set skillsScope project              # 3) 全局 config.json 的默认偏好

# 已有仓库内技能的项目，让后续 openspec update 不再弹窗询问切全局：
# 在 openspec/config.yaml 写入：
#   skillsScope: project
# v2.4.1 起 openspec init --scope project 会自动写入此键（保存失败会提示手改）
```

- **`openspec/config.yaml` 的 `skillsScope: project` 由 `init` 与 `update` 共读**（`keepsProjectSkills()`）：`update` 用它跳过“切全局”询问，`init` 也用它记住团队选择——即使 fresh checkout 上尚无已装技能目录，也会优先于机器级默认（显式 `--scope` 仍最高）。其余输入顺序为：`--tools none`、`projectHasOwnSkills`、`OPENSPEC_SKILLS_SCOPE`、全局 `config.json` 的 `skillsScope`，以及 `--copilot-cloud` 或不支持全局技能的工具（`eve`、`promptscript`）。
- **自动写回与 fail-closed 清除**：显式 `openspec init --scope project`（装入 ≥1 个工具、非外部 store 指针）会自动原子写入 `skillsScope: project`（若使用 YAML 锚点/别名则拒绝自动编辑，保存失败不阻断并提示手改）。切回全局时 CLI 先清这个键，清失败则保留项目技能。
- **注意新项目默认值**：在还没有项目内技能的新仓库里跑 `openspec init`，**无论交互还是非交互（CI、agent 调用），默认作用域都是 `global`**（除非命中上述 `eve` / `promptscript` 或 `--copilot-cloud`）。想让新仓库把技能装进项目目录，必须显式传 `--scope project`（或设 `OPENSPEC_SKILLS_SCOPE=project` / 全局 `config.json` `skillsScope`）。

项目作用域的技能只在这个仓库生效，别处看不见，也不会因为别处跑 `update` 而被改。

## 版本细节（按版本拆到独立文件）

主线只讲**现在该怎么做**；每个版本的具体提醒单独成篇，因为不同版本的做法不一样，混在一处读不出重点。

| 版本 | 文件 | 关键内容 |
|---|---|---|
| v2.5.0 | [`releases/v2.5.md`](releases/v2.5.md) | `trackingFiles` 契约、七个工作流技能再瘦身、Explore 护栏回补、`config.yaml` 保真写入 |
| v2.2.0 – v2.4.2 | [`releases/v2.2-v2.4.md`](releases/v2.2-v2.4.md) | `/openspec` router、`lifecycle`、作用域隔离、`presets`/`asks`、全局技能编辑保护、`skillsScope` 记忆、Explore 瘦身 |
| v2.0.0 – v2.1.1 | [`releases/v2.0-v2.1.md`](releases/v2.0-v2.1.md) | 命令文件移除、skills 单份共享、delivery 退役、Amazon Q 退役、全局技能 |
| v1.16.0 – v1.17.0 | [`releases/v1.16-v1.17.md`](releases/v1.16-v1.17.md) | 指纹库与旧文件清扫、`--force` 不再必需、validate 三条收紧 |
| v1.15.0 | [`releases/v1.15.md`](releases/v1.15.md) | standalone 安装、`update --dry-run` |
| v1.13.2 – v1.14.3 | [`releases/v1.13-v1.14.md`](releases/v1.13-v1.14.md) | glob 工件路径、symlink 边界、`x-` 扩展键 |
| v1.12.0 – v1.13.1 | [`releases/v1.12-v1.13.md`](releases/v1.12-v1.13.md) | delta parser 大修、`validate --report`、安全加固 |
| v1.10.0 – v1.11.0 | [`releases/v1.10-v1.11.md`](releases/v1.10-v1.11.md) | 多语言、`.agents` 共享根、`show --diff` |
| v1.9.0 | [`releases/v1.9.md`](releases/v1.9.md) | Command Code、`validate --archived` |

## 相关材料

- 升级命令选择 + 自升级判定：`src/core/version-check.ts`（`GLOBAL_UPGRADE_COMMANDS`、`canSelfUpgrade`、`shouldOfferUpgrade`）
- update 命令入口 + 触发点：`src/cli/index.ts`（`update` 命令的 `.action`）
- 项目内重投递与共享根：`src/core/update.ts`（`UpdateCommand`）、`src/core/shared-skill-target.ts`、`src/core/global-skill-changes.ts`、`src/core/project-skills-scope.ts`
- 同库相关专题：[`../01_openspec-executable/answer.md`](../01_openspec-executable/answer.md)（npm vs standalone 启动链路）· [`../12_upstream-roadmap-and-issues/answer.md`](../12_upstream-roadmap-and-issues/answer.md)（版本演进表）
