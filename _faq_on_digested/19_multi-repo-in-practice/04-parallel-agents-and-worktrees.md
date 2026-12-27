# 04 · 多 Agent + Git Worktree 并行实战（Q17–Q20）

[← 返回总览](answer.md) ｜ 上一篇：[03 · Presets 治理](03-presets-rollout-and-governance.md) ｜ 下一篇：[05 · References 与 Workset →](05-references-and-worksets.md)

> 本篇专门面向现代 AI Coding 高频工作流：**同时开多个 `git worktree`、并行跑多个 Claude Code / Codex 会话时，怎么让 `store` 不撞车、不丢改动。**

![并行 Agent 下的 recovery 协议闭环：缺可自动补，坏必问人](../../_digested/multi-repo/figures/04b-recovery-agent-loop.svg)

---

## Q17：在多个 `git worktree` 并行跑 Agent，不配 `dedicated` 到底会撞什么车？

![多 Agent 并行 Worktree：Shared 撞车 vs Dedicated 隔离](figures/05-shared-vs-dedicated-worktrees.svg)

默认模式下，`store: team-plans` 等价于 `checkout: shared`——整台机器不管开多少个 `web-app` 的 worktree 或 clone，全都会指到注册表里的**同一份** `~/openspec/team-plans/`：

1. **分支冲突**：Agent A 在 `web-app-auth` 里开发 `feat/auth`，顺手把 `team-plans` 切到了 `plan/auth` 分支；此时 Agent B 在 `web-app-billing` 里正写 `feat/billing`，眼前的 `team-plans` 工作树突然变成了 `plan/auth` 的内容。
2. **脏工作树互相污染**：Agent A 写完 proposal 还没 commit，Agent B 在同一个 `team-plans` 目录跑 `git pull` 或 `git commit`，两人的改动搅在同一个工作区里。
3. **并发归档破坏**：两个 Agent 同时执行 `archive` 时，都会直接修改 `team-plans/openspec/specs/` 下的主 spec 文件。

**对比单仓（`repo-local`）**：单仓做 `git worktree` 时，每个 worktree 天然自带独立的 `openspec/` 副本，完全不会撞车，**不需要也不适用** `dedicated checkout`。

---

## Q18：开启 `checkout: dedicated` 的完整生命周期怎么跑？

### Step 1：先升级全员 CLI 并刷新技能（前置门槛）
老版本 CLI 不支持 `store:` 的 map 形态（会直接报 `invalid_store_pointer`），且没有 `recovery: agent | user` 的 router 规则。因此开启前，团队成员需先升级到 `v2.4.0+` 并运行 `openspec update` 刷新技能。

### Step 2：在业务代码仓提交 map 形态的 `store:` 声明
```yaml
# web-app/openspec/config.yaml
store:
  id: team-plans
  checkout: dedicated
```
提交并合入主分支。之后拉出的每一个新 `git worktree` 或新 `git clone` 都会继承这条声明。

### Step 3：在新 worktree 里首次启动 Agent（两种绑定路径）

**路径 A（推荐：让 Agent 通过 `recovery: agent` 自动完成）**
你在新 worktree（如 `web-app-auth/`）里正常跟 Claude Code / Codex 说“帮我 propose 一个新需求”：
1. Router / Skill 先执行只读守卫 `openspec list --json`；
2. CLI 返回 `root: null`、`code: "store_checkout_unbound"`、`recovery: "agent"`，并在 `fix` 中给出精确指引（不要复用共享注册副本；如果本机已有注册副本，会贴出参考路径与 remote；建议新建到 `openspec/.local/team-plans` 再 `openspec store bind`）；
3. Agent 自动创建一个独立的 store checkout（如 `git clone` 或从主 store 拉一个 `git worktree add`），执行 `openspec store bind <新目录>`，告诉用户它建在了哪，然后自动重试原命令；
4. `openspec/.local/store-checkout.yaml` 与 `.local/.gitignore`（内容 `*`）自动生成；后续这个 worktree 里的所有会话都会安静复用这份绑定。

**路径 B（手工绑定，适合习惯自己管目录布局的人）**
```bash
# 在你的新代码 worktree 中，为 store 建一份独立 checkout（clone 或 git worktree add 均可）
git -C ~/openspec/team-plans worktree add ~/openspec/team-plans-auth -b plan/auth

# 回到业务代码 worktree，手动绑定（相对路径按当前 cwd 解析，store bind 会转为 canonical 路径）
cd ~/work/web-app-auth
openspec store bind ~/openspec/team-plans-auth

# 验证：确认输出出现 Bound checkout 与 Binding file
openspec doctor
```

> **注意一条硬限制**：`openspec store bind` **绝不允许绑定注册表里那份共享 checkout**（会报 `store_bind_registered_checkout`，`src/core/store/bind.ts:105-115`），因为那样等于把 dedicated 退回 shared。

---

## Q19：dedicated checkout 放 `openspec/.local/<id>` 还是放项目外部（如 `~/openspec/`）更好？删 worktree 前如何防丢改动？

CLI 本身不限制 dedicated checkout 的物理位置（只要它是健康、属于该 `store` ID、且不是共享注册副本即可，`src/core/store/bind.ts:91-115`）。两种摆放方式各有取舍：

| 摆放位置 | 优点 | 风险与注意事项 |
|---|---|---|
| **放在项目内 `openspec/.local/<id>`**（`recovery: agent` 默认建议） | 目录跟随当前代码 worktree，天然被 `openspec/.local/.gitignore` 忽略，不用在外面维护一堆平行目录 | ⚠️ **高危**：执行 `git worktree remove` 或 `rm -rf` 删除这个代码 worktree 时，**里面的 store checkout 会一起被物理删掉**！如果规划还没 commit & push，直接永久丢失 |
| **放在项目外 `~/openspec/<id>-<branch>`**（例如用 `git worktree add` 从共享 store 派生） | 删代码 worktree 不会误伤规划目录；同机共享 Git 对象库（省磁盘、拉分支极快） | 需要在外部手动清理废弃的 store worktree；别和 `openspec store remove` 搞混 |

### 删除 `git worktree` 前的 3 步保命检查（必做！）
每次准备干掉一个任务 worktree 之前，先让 Agent 或自己跑这三行：
```bash
# 1. 查出这个目录到底绑了哪份 store checkout
openspec doctor

# 2. 切进 Bound checkout 路径，确认无未提交、无未推送的规划提交
git -C <Bound-checkout-path> status
git -C <Bound-checkout-path> log --branches --not --remotes --oneline

# 3. 全部 push 干净后，再解绑或清理 worktree
openspec store unbind
```

---

## Q20：遇到三种 dedicated 报错分别怎么救？

| 报错码 | 为什么会报 | `recovery` | 标准救法 |
|---|---|---|---|
| **`store_checkout_unbound`** | 声明了 `checkout: dedicated`，但当前目录还没有 `openspec/.local/store-checkout.yaml` | **`agent`** | 让 Agent 按 `fix` 自动建新 checkout + `openspec store bind`，或按 Q18 路径 B 手动绑 |
| **`store_checkout_binding_invalid`** | 绑定文件存在但失效，常见原因有 4 个：① 绑定的 checkout 目录被删/移走了；② 整个代码目录被 `cp -r` 复制过，导致记录的 `project` 路径和当前目录不符；③ 绑定文件 YAML 损坏；④ 绑定的目录缺 `.openspec-store/store.yaml` 或 `store` ID 不符 | **`user`**（Agent 必停手） | **先检查旧路径里还有没有未提交的规划文件！** 若是 `cp -r` 复制目录造成，在新目录跑 `openspec store unbind` 后再绑定一份**新** checkout（不要和原目录混用）；若是旧路径挪位置了，先确认数据完好再 `unbind` + `bind <新位置>` |
| **`store_checkout_project_mismatch`** | 你正站在一个嵌套 Git checkout（submodule / 嵌套 clone / 没带 `openspec/` 的内层 worktree）里，CLI 往上找 `openspec/` 跨过了 `.git` 边界（检测：`src/core/store/binding.ts:126-139`；抛错码：`src/core/root-selection.ts:373`） | **`user`**（Agent 必停手） | 切回真正拥有该 `openspec/config.yaml` 的外层/同级项目目录；或者把该分支应有的 `openspec/config.yaml` 同步进当前分支 |

> **排错小贴士**：`openspec store unbind` 刻意设计得非常**宽容**——哪怕项目已经改回 `shared`、或者绑定文件已经损坏，跑 `openspec store unbind` 都会干净删掉绑定文件且**绝不触碰 checkout 目录里的任何文件**。
