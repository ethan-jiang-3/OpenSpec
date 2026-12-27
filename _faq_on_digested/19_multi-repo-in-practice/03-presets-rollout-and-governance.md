# 03 · Presets 跨项目配置复用与治理（Q12–Q16）

[← 返回总览](answer.md) ｜ 上一篇：[02 · Store 端到端落地](02-store-git-and-team-workflow.md) ｜ 下一篇：[04 · 多 Agent 并行 →](04-parallel-agents-and-worktrees.md)

> 本篇解决：**12 个项目怎么安全共用同一套 schema / rules / operations / lifecycle，同时不踩私有仓、沙盒无网 Agent 和老 CLI 静默忽略的坑。**
>
> 再次强调：**`presets` 完全独立于 `store`**——单仓项目照样能用；若你同时用了 `store-only`，`presets:` 必须写在 store 仓的 `openspec/config.yaml` 里。

![Presets 全环境落地与安全升级路径：本机、CI、无网沙盒与离线内网](figures/03-presets-rollout-and-cache.svg)

---

## Q12：什么时候用 `preset extract`，什么时候手写 collection？为什么 `extract` 把 `context` 留在项目里？

- **已有成熟单仓配置 → 用 `openspec preset extract <preset-name> <collection-dir>`**（推荐起手方式）：
  ```bash
  # 在你打磨得最好的那个模板项目里执行
  openspec preset extract strict-tdd ../openspec-presets
  ```
  源码（`src/core/presets/extract.ts`）会原子化地做四件事，并在任何一步失败时**按逆序回滚**：
  1. 把本项目的 `rules`、`operations`、`lifecycle` 和默认 schema（若是本地自定义 schema，连同 `openspec/schemas/<name>/` 模板目录一起）搬进 `../openspec-presets/`；
  2. 在本项目 `openspec/config.yaml` 写入本地 `path` 链接指向新 preset；
  3. 把本项目中**正在使用该 schema 的活跃 change** 的 `.openspec.yaml` 改写成 `preset: strict-tdd`；
  4. 最后才删除本项目里的旧本地 schema 目录（删永远在复制之后，哪怕进程被强杀也不会丢文件）。
- **为什么 `extract` 故意把 `context` 留在项目里？**
  因为 `context:` 装的通常是**这个仓库特有的事实**（技术栈、端口、目录约定、核心约束），搬进跨项目 preset 反而会污染另外 11 个仓库。如果确实有一小段全公司通用的背景（如“所有文案支持三语”），再手动补进 preset YAML 即可。
- **从零新建团队规范 → 直接手写 collection 目录**：建 `presets/<name>.yaml`（必须 kebab-case，只认 `.yaml` 不认 `.yml`，必填 `schema:`）和可选 `schemas/<schema-name>/`。

---

## Q13：preset 和项目自身的 `config.yaml` 怎么分工才不打架？怎么避免 `lifecycle` 撞名？

先记住源码的合并规则（`src/core/presets/settings.ts:10-42`）：

| 字段 | preset 里放什么 | 项目 `config.yaml` 里放什么 | 合并结果 |
|---|---|---|---|
| `schema` | 团队标准工作流（内置或 collection 自带） | 通常留空（或给不用 preset 的 change 兜底） | preset **覆盖**项目 |
| `context` | 全队通用原则（尽量短，别挤爆 50KB 预算） | **本仓库专属架构、技术栈、领域约束** | preset 在前 + 空行 + 项目在后 |
| `rules` | 全队底线规范（如“proposal 必写 out of scope”） | 本仓补充约束（如“支付模块必写幂等表”） | 按 artifact ID 拼数组，preset 在前 |
| `operations` | 通用的 `apply` / `archive` 执行指导 | 本仓特有操作提示 | 仅合并 `guidance`，preset 在前 |
| `lifecycle` | 团队标准门禁（安全审计、合规自检） | 本仓特有动作（如跑本地特定校验） | `actions` 合并、`triggers` 拼接；**同名 action 直接报错！** |

**避坑铁律**：
1. **给 preset 里的 `lifecycle.actions` 统一加团队/preset 前缀**（例如 `acme-security-review`、`tdd-check-tests`），避免和任意业务仓里手写的 `security-review` 撞名——因为源码里**即使两边内容一字不差，同名仍然报错**（`preset_lifecycle_conflict`）。
2. **禁止在 preset 里写项目边界键**：`store`、`references`、`githubCopilot`、`skillsScope`、`presets` 一律会被 strict 校验直接拒掉（`preset_invalid`）。

---

## Q14：私有 preset 仓、CI 流水线、以及“不能联网的沙盒 Agent”怎么拿到 preset？

OpenSpec 下载 preset 的原则是**调用本机 `git` 并复用用户现有 Git 凭证**（`src/core/presets/git.ts`），同时彻底关闭交互（`GIT_TERMINAL_PROMPT=0`、SSH `BatchMode`、禁 askpass/hooks/submodules/LFS、120s 超时）且**禁止在 URL 中硬编码用户名/密码**。

针对四种真实环境的落地配方：

| 环境 | 怎么配置才能顺畅拿到 preset |
|---|---|
| **开发者本机（私有 Git 仓）** | 只要你平时 `git clone` 该私仓不需要手动输密码（已配 SSH key + `ssh-agent`，或 HTTPS credential helper），OpenSpec 首次跑命令就会自动下载到 `<globalDataDir>/presets/<repo>-<hash12>/<sha>/` |
| **CI 流水线（私有 Git 仓）** | 给 CI Job 注入对 preset collection 仓有**只读权限**的 Deploy Key（SSH）或配置好 Git credential helper（HTTPS）；**不要**把 token 塞进 `config.yaml` 的 `repo:` URL（会被 `repoUrlProblem` 直接拒绝，见 `src/core/presets/git.ts:66-70`） |
| **不能联网的沙盒 Agent（如受限容器/沙盒终端）** | 在 Agent 启动前，在有网的宿主机/自己的终端里进项目跑一次 **`openspec list`**，把当前 SHA 的 preset 缓存预热到 `<globalDataDir>/presets/`，沙盒只要挂载或共享该缓存目录即可纯离线运行 |
| **完全内网离线环境** | 自己把 preset collection clone 到本机固定路径，在 `config.yaml` 里把 `repo` + `sha` 换成相对或绝对 **`path:`** |

**本地草稿 → 团队共享的标准过渡法**：
```bash
# 1. 本地试用阶段：link 本地目录（改了 preset 立刻生效，不需 commit）
openspec preset add strict-tdd ../openspec-presets
openspec new change try-preset     # 确认输出出现 Preset: strict-tdd

# 2. 验证满意后，把 ../openspec-presets 推送到远端 Git 仓
# 3. 切回业务仓用远端 URL 重新 add（会写入 repo + 40位 sha），提交 config.yaml
openspec preset add strict-tdd https://github.com/acme/openspec-presets
```

---

## Q15：为什么上线 preset 前必须先全员+CI 升级？怎么安全灰度与更新？

### 1. 为什么升级是硬门控（不能边用边升）
老版本 CLI（`< v2.4.0`）完全不认识 `presets:` 段，且**不会报错**——它静默忽略 `presets:`；更危险的是，在含 `preset:`、无 `schema:` 的 change 上，老版本的 `openspec archive` 和非严格 `openspec validate` 只打一句“未识别键”警告，然后**不带 preset 规则把活干完**！

### 2. 安全灰度四步法
1. **先升级工具链**：全员本机升级 `@fission-ai/openspec` 到 `>= 2.4.0` + 跑 `openspec update` 刷新技能（自动化/CI 升级前用 `openspec update --dry-run --json` 同时看 v2.4.0 的 `asks` 布尔值与 **v2.4.1 的 `globalSkills`** 编辑保护明细；详表见 [`16_upgrade-openspec-cli-and-projects`](../16_upgrade-openspec-cli-and-projects/answer.md)），同时把 CI 镜像/锁定的 CLI 版本升到 `>= 2.4.0`；
2. **先拿 1 个试点仓试跑**：link preset 后确认团队成员和 CI 都能正常 `openspec list` 和 `openspec validate --all`；
3. **像审代码一样审 preset 仓库的 PR**：切记 preset 里允许带 `mode: auto` 的 `lifecycle` action，Agent 会不经询问自动执行——**preset 仓库的写权限应等同于核心代码仓的权限级别**；
4. **受控推进各业务仓升级**：
   ```bash
   cd /path/to/repo
   openspec preset update        # 自动拉取默认分支最新 SHA，改写 config.yaml 并打印变更摘要
   ```
   把命令打印出来的变更摘要贴进该业务仓的 PR 描述里。注意两件事：
   - **合并后，该仓所有活跃 change 会立刻跟着新 SHA 一起前移**；
   - **不要轻易在 collection 里重命名或删除已被业务仓引用的 preset**：否则业务仓跑 `preset update` 会直接停下并保持 `config.yaml` 不变；
   - **如果向 collection 新增了一个 preset 名字**，旧业务仓必须先跑 `openspec preset update` 前移 SHA，再跑 `openspec preset add <新名字> <repo>`（因为 `preset add` 只在项目已锁定的那个旧 SHA 里查 preset）。

> **两条技能侧真实边界（来自 `openspec/changes/add-presets/design.md:143`）**：
> - **`Explore` 不含 preset 规则**：进入 `/openspec-explore` 时还没有 change，只读项目 `config.yaml` 的 `context`/`rules`；
> - **`Bulk Archive` 别混批不同 preset**：批量归档整批沿用其中一个 change 的 preset `context` 与 `lifecycle` actions，混批不同 preset 的 change 时建议分开单独归档。

---

## Q16：如何在同一项目按任务切换不同规矩？以后不想用 preset 了怎么优雅退出？

### 1. 同一项目按任务类型切不同 preset
一个 change 最多用 1 个 preset，但**一个项目可以 link 多个 preset**（推荐放进同一个 collection，只追踪一个 SHA）：

```yaml
# openspec/config.yaml
presets:
  - repo: https://github.com/acme/openspec-presets
    sha: 3f9c2e1a7b5d4c0e9f8a1b2c3d4e5f6a7b8c9d0e
    use: [strict-tdd, lightweight-hotfix]   # 第一项为默认值
```

- 常规大功能：`openspec new change add-billing` → 默认用 `strict-tdd`；
- 紧急小修：`openspec new change fix-typo --preset lightweight-hotfix` → 显式换用轻量 preset；
- 完全跳过 preset：`openspec new change experiment --schema spec-driven` → 只走项目自身配置。

### 2. 不想用 preset 了，三步无损退出（顺序不能反！）
千万不要直接删掉 `config.yaml` 里的 `presets:`——否则正在用它的活跃 change 会立刻报 `preset_not_linked` 停摆！正确顺序：
1. **保 schema**：如果活跃 change 用到了 collection 里的自定义 schema，先把对应目录拷进项目的 `openspec/schemas/<name>/`；
2. **改活跃 change 元数据**：把每个活跃 change 的 `.openspec.yaml` 中的 `preset: <name>` 替换成 `schema: <schema-name>`；
3. **解除链接**：删除 `openspec/config.yaml` 中的 `presets:` 段（若要保留某几条 `rules`/`lifecycle`，复制回 `config.yaml`），最后跑 `openspec validate --all` 验证全绿。
