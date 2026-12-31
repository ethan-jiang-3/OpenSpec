# 32 · 规模化：多仓协作（Store / Presets / 并行 Checkout）

> **本章是 OpenSpec 多仓内容的唯一入口**（适用 openspec 2.5.0；建议先了解 `config.yaml` [21](21-定制-config-yaml-高杠杆写作指南.md)、工作流钩子 [22](22-定制-工作流钩子与扩展注入.md) 与自定义 Schema [23](23-定制-自定义-schema-改造工作流骨架.md)）。底层解析与错误码实现以 `src/core/root-selection.ts`、`src/core/presets/` 与 `src/core/store/` 为准。

先分清多仓解决的**三个正交问题**（它们都作用在同一个核心对象 **root（规划根）** 上，读懂第四节「根解析」就读懂了多仓）：

| 问题 | 用什么 | 移动的是什么 |
|---|---|---|
| 一个 feature 要改几个仓库，规划文件该住哪？ | **store** | 规划文件的位置 |
| 十二个项目想用同一套 schema / 规则 / 检查？ | **presets** | 配置从哪来 |
| 两个 agent 各在自己的 worktree 里，怎么写同一份规划？ | **dedicated checkout** | 你用的是哪一份副本 |

---

## 一、先分清三种项目形态

在配置任何东西之前，先确认你的项目是下面哪一种。**绝大多数项目是第一种，不需要任何多仓配置。**

| 形态 | 代码仓里的 `openspec/` | 规划住在哪 | 什么时候用 |
|---|---|---|---|
| **repo-local**（默认） | 完整：`config.yaml` + `specs/` + `changes/` | 就在本仓库，和代码一起提交 | 单仓库项目。`openspec init` 的默认结果 |
| **store-only** | 只有 `config.yaml`，里面一行 `store: <id>` | 独立 store 仓库 | 一个团队所有仓库在一个地方规划 |
| **store-optional** | 完整，但另有 `references:` 或必要时 `--store` | 自己的在本仓，共享的在 store | 老项目偶尔参与跨仓工作 |

**只有 `config.yaml`、没有 `specs/` 或 `changes/` 的那个 `openspec/`，叫“指针仓（pointer-only）”。** 判断方法只有一条：**看 `openspec/` 里有没有 `specs/` 或 `changes/`**，有就是规划本体，没有就是指针。

![三种项目形态：repo-local、store-only、store-optional](figures/32-three-setups.svg)

---

## 二、为什么需要 Store 与双模式选型

先做反向排除：如果只是**单仓 main specs 太多**（应走 [33](33-治理-硬软能力边界与长期防漂移.md) 的薄 catalog 与分级按需读），或只是**单仓跨域 change**（在 `proposal`/`design` 写影响矩阵），都**不要**引入 store。同时记住四条它**不是**什么：不是 monorepo、不是跨仓事务协调器、不会自动 clone/pull、且 `references:` 纯只读绝不改上游仓库。

去掉默认的单仓 `repo-local`，后两种多仓形态对应 Store 的两种正交模式：

| 模式 | 代码仓里的 `openspec/` | 规划资产住在哪 | 典型用途 |
|---|---|---|---|
| **模式 A：外置规划 Store**（`store-only`） | 无 `openspec/`，或仅 config-only 指针（`store: <id>`），或靠全局 `defaultStore` / `--store` | 独立注册的 Store 仓库 | 多代码仓共用集中规划仓，或业务仓不想放规划文件 |
| **模式 B：本地规划 + 只读跨仓引用**（`store-optional`） | 完整本地 `openspec/`，在 `config.yaml` 声明 `references: [<store-id>]` | 留在当前代码仓本地 | 各仓自治管理自己的 specs/changes，按需查阅上游正式 specs |

![Store 双模式协同与诊断边界](figures/32-store-two-patterns.svg)

---

## 三、注册、引用与诊断命令流

物理落盘位置遵循 `XDG_DATA_HOME/openspec`（未设时 macOS/Linux 默认 `~/.local/share/openspec`，绝非 `~/.openspec/`）：

```text
<全局数据目录>/stores/registry.yaml       ← 本机 store 注册表（不入 Git）
<store-checkout>/.openspec-store/store.yaml ← store 身份（id, remote）
<全局数据目录>/worksets/worksets.yaml     ← 个人本地多目录打开视图（不入 Git）
```

在项目 `openspec/config.yaml` 声明只读引用：

```yaml
references:
  - platform-api
  - shared-schemas
```

**`openspec context` vs `openspec instructions` 引用分工**：`context` 只输出工作集路径与 `openspec show <spec-id> --type spec --store <id>` 获取入口；`instructions <artifact>` 与 `instructions apply` 在运行时为每个可用 referenced store 组装实时 **per-spec 单行摘要索引**（仅扫主 `specs/`，不含活跃 `changes/`；索引拥有**独立 50 KB 上限**，超限按二分查找截断并告警，与项目 `context:` 的 50 KB 上限各自独立计算）。

### 常用命令速览

```bash
# Store 管理
openspec store register /path/to/checkout --id platform-api                     # 注册已有 checkout（有 store.yaml 可省 --id）
openspec store setup platform-api --path /path/to/new                           # 从零创建并注册（--no-init-git 用于已有 Git 仓内）
openspec store setup platform-api --path /path/to/new --remote git@github.com:org/s.git
# ↑ 仅写 store.yaml，绝不运行 git remote add；若 store.yaml 已存在则报 store_remote_requires_hand_edit；非交互须带 --path
openspec store list
openspec store unregister platform-api                                          # 仅删注册表，保留本地目录
openspec store remove platform-api --yes                                        # 连本地目录一起删（含嵌套已注册 store 时拒绝）

# 上下文与个人工作视图
openspec context [--code-workspace ./related.code-workspace [--force]] [--json]
openspec workset create my-session --member app=. --member platform-api=/path/to/api --tool code
openspec workset open my-session
# ↑ 传 --json 报 workset_open_json_unsupported；claude/codex opener 默认报 workset_cli_opener_disabled，需 OPENSPEC_ENABLE_CLI_AGENT_OPENERS=1

# 双视角只读体检
openspec doctor [--store <id>] [--json]                                         # 当前 root 关系健康度（仅 store-backed 当前 root 查 remote/checkout 漂移，不对 references: 逐个跑漂移检查）
openspec store doctor [id] [--json]                                             # 本机 store 注册表与仓库本体完整性
```

---

## 四、根解析顺序与指针仓红线

所有命令统一按下面顺序解析唯一生效 root（旧 `--store-path` 直接报 `store_path_not_supported`）：

- **A. 带 `--store <id>`**：① **外层 store checkout**（`source: "store"`，若命令就跑在 store 目录里）→ ② **当前项目 `checkout: dedicated` 绑定**（`source: "declared"` 附 `binding`，共享 `store:` 不参与；指针格式损坏报 `invalid_store_pointer` 绝不回退注册表）→ ③ **本机注册表**（`source: "store"`）。
- **B. 不带 `--store`**：① **最近合格 `openspec/`**（含 `specs/`/`changes/` 则本地胜出 `source: "nearest"` 且忽略并警告同文件 `store:`；仅 config-only 指针则走 `source: "declared"`）→ ② **机器级 `defaultStore`**（`source: "global_default"`）→ ③ **候选提示**（`no_root_with_registered_stores`，即使 Git `origin` 同名也只建议、绝不自动选中）→ ④ **隐式当前目录**（`source: "implicit"`）或对显式要求真实 root 的命令报 `no_openspec_root`。

随时跑 `openspec view [--store <id>]` 验证最终命中的 root。**两条目录向上查找暗坑**：① 向上查找会**跨越 `.git` 边界**——在嵌套 submodule 或未初始化的子仓库里，`repo-local` 与共享 `store` 会静默命中外层仓库的 `openspec/`（仅 `dedicated` 模式会报 `store_checkout_project_mismatch`）；② 切勿在主目录 `$HOME` 下运行 `openspec init --scope project`，否则生成的 `~/openspec/config.yaml` 会静默接管 `$HOME` 下所有未初始化的仓库。

### 指针仓红线、初始化与 `planningHome.root`

1. **指针仓严禁本地声明 `lifecycle:` 与 `presets:`**：config-only 指针仓只选 root、绝不做 repo + store 合并。写 `references:` 触发 `openspec doctor` 的 `pointer_declarations_inert` warning，写静态提示被静默忽略，而写 **`lifecycle:` 或 `presets:` 直接 fail-closed 硬报错**（`lifecycleError` / `preset_link_invalid`），必须写在 Store 自身的 `openspec/config.yaml`。
2. **在指针仓根运行 `openspec init --tools claude,codex,dsh` 安装技能**：`shared` 模式会先校验本地声明的 store 健康度，`dedicated` 模式则跳过根解析；原样保留指针 `config.yaml`、不建本地 `specs/`/`changes/`，且 `integrationsOnly` 场景下 `--scope project` 不会向指针 `config.yaml` 写回 `skillsScope: project`。
3. **`allowedEditRoots` 与 `planningHome.root`**：store-backed 场景下 `status --json` 的 `actionContext.allowedEditRoots` 会提示 `[implementationRoot, storeRoot]`；写 MODIFIED delta 时必须以 `instructions --json` 返回的 **`planningHome.root`** 定位主 spec（`<planningHome.root>/openspec/specs/<path>/spec.md`），绝不误读当前工作目录。

---

## 五、Presets：让一套配置跟着团队走

当 12 个仓库需要共用同一套 `schema` + `context` + `rules` + `operations` + `lifecycle` 且防止各自改歪时，用 **preset collection**（Git 仓库或本地目录）打包分发：

```text
openspec-presets/
├── presets/strict-tdd.yaml        # 仅允许 5 键：schema(必填) + context/rules/operations/lifecycle
└── schemas/tdd/                   # 可选：随 collection 携带的自定义 schema
```

```yaml
# web-app/openspec/config.yaml
presets:
  - repo: https://github.com/acme/openspec-presets
    sha: 3f9c2e1a7b5d4c0e9f8a1b2c3d4e5f6a7b8c9d0e   # 完整 40/64 位 commit SHA，OpenSpec 自动只读下载
    use: [strict-tdd, lightweight-tdd]
  - path: ../../my-presets                        # 本机草稿（相对 config.yaml）
    use: [experimental]
```

```bash
openspec preset add strict-tdd https://github.com/acme/openspec-presets   # 关联并下载
openspec preset update                                                    # 前移到最新 commit 并打印 diff
openspec preset extract strict-tdd ../openspec-presets                    # 抽离本项目规约成 preset（保留 context；见下方副作用提示）
```

**六条必记边界与生产暗坑**：
1. **列表首项为新 change 默认值**（优先于同文件 `schema:`）；按 change 另选传 **`openspec new change <name> --preset <name>`**（单条 change 最多绑定一个 preset，不能在同一 change 上叠加两个 preset），`.openspec.yaml` 只写 `preset: <name>` 不写 `schema:`。（注：内置 `propose`/`new`/`ff` 技能模板仅传 `--schema` 不主动传 `--preset`，按非默认 preset 建单请先在终端跑 `openspec new change <name> --preset <name>`。）
2. **`preset add` 不改已有 change，但 `preset extract` 会改写项目与活跃 change**：用 `openspec preset add` link 外部 preset 不会追溯改写既有 change；而运行 **`openspec preset extract`** 会将使用默认 schema 的活跃 change `.openspec.yaml` **回写为 `preset:`**，从项目 `config.yaml` **移除** `schema`/`rules`/`operations`/`lifecycle`（其他 schema 的活跃 change 会失去这些设置），若为项目本地 schema 还会将其拷出后**删除原 `openspec/schemas/<name>`**，并写入本地 `path:` 链接（须推送至 Git 并改用 `preset add` 后再给队友拉取）；执行中途失败可自动回滚。
3. **preset 文件仅允许 5 个键且严格 fail-closed**：仅支持 `.yaml`（不认 `.yml`），仅允许 `schema`（必填，且**只查找本 collection 的 `schemas/` 与内置 schema，不查项目或用户目录**）+ `context`/`rules`/`operations`/`lifecycle`；写入 `store`/`references`/`presets`/`skillsScope`/`githubCopilot` 等项目边界键，或任何在 `config.yaml` 原本只报 warning 的问题（空 rules、`context > 50 KB`、未知 `operations` 键）均直接报 `preset_invalid`；纯数字 SHA 需加引号。
4. **合并规则**：`schema` 由 preset 覆盖项目；`context`/`rules` 拼接且 **preset 在前**（`/openspec-explore` 会话读配置时只看项目本地 `config.yaml`；写规划文件时走 `instructions`，能看到 preset 合并结果）；`operations` 只合并 `guidance`；`lifecycle` 按 `[...preset.triggers, ...project.triggers]` 拼接，**同名 action ID 报错**（CI 用 `validate --all` 拦截，详见 [22](22-定制-工作流钩子与扩展注入.md)）。坏掉的 `.openspec.yaml` preset 字段报 `preset_unreadable`；`preset add` 期间 `config.yaml` 被改报 `preset_config_changed`。
5. **企业 Git 网络与离线 CI 边界**：下载 preset 强制 `GIT_ALLOW_PROTOCOL=https:ssh`（禁用 `http://`/`file://`/`git://`）、**拒绝含 `user@` / `user:token@` 的 HTTPS URL**（如 GitLab/Azure DevOps 内嵌凭证链接），且全程非交互（`GIT_TERMINAL_PROMPT=0`、`ssh BatchMode=yes`，须配好 credential helper 或 `ssh-agent`）。此外，本地缓存（`<globalDataDir>/presets/`）未命中时，连 **`list` / `status` / `validate` 这类只读命令也会触发 `git fetch`**（单仓超时 2 分钟），离线/内网 CI 须提前预热缓存目录。
6. **升级门控**：link preset 前**全员与 CI 必须先升级到 OpenSpec `>= 2.4.0`**——老版本会静默忽略 `presets:`，甚至在不带 preset 的情况下把校验和归档跑完！

---

## 六、并行 Agent：Dedicated Checkout

多个 worktree 上的 agent 共用同一份本机注册 store checkout 会导致未提交改动、分支切换与归档 merge 打架。在代码仓声明 **`checkout: dedicated`**，强制每个目录绑定自己的 store 副本（绝不回退到共享副本）：

```yaml
# web-app/openspec/config.yaml
store:
  id: team-plans
  checkout: dedicated
```

```bash
openspec store bind ~/openspec/team-plans-auth   # 校验并写入本地绑定文件（不入 Git，不 clone）
openspec store unbind                            # 解绑，绝不删目录
```

绑定记录写在 **`openspec/.local/store-checkout.yaml`**（含 `version`/`store`/`path`/`project` 四字段，同目录配 `*` 的 `.gitignore` 不入 Git）；其中 `project` 路径用于防呆——一旦目录被整份复制到别处，路径失配立刻报错；且 `openspec store bind` 拒绝把已登记在全局注册表里的共享 checkout 绑给 dedicated 项目（报 `store_bind_registered_checkout`）。

**三种失败、两种责任（“缺”可自补，“坏”必问人）**：
- `store_checkout_unbound` → **`recovery: agent`**（还没绑，agent 可按报错里给出的 `fix` 自行 clone 并 `bind`）；
- `store_checkout_binding_invalid` / `store_checkout_project_mismatch` → **`recovery: user`**（绑定失效或目录被复制过，旧 checkout 可能有未提交规划，必须停下问人）。

*(注意：`openspec store remove <id>` 删除目录时不检查是否有项目绑定在上面，删前先跑 `openspec store list` 确认路径；嵌套 submodule/worktree 缺少 `config.yaml` 会触发 mismatch。)*

---

## 压缩结论

1. **三种形态看一眼就分清**：`openspec/` 里有 `specs/`/`changes/` 是 `repo-local`（或加 `references:` 为 `store-optional`）；只有 `config.yaml` + `store:` 是 `store-only` 指针仓。
2. **三件工具各解一题**：`store` 移规划位置（可写，用户自行 clone/register）、`presets` 移团队规约（只读，工具自动下载钉 SHA）、`dedicated checkout` 解多 worktree 并发写入。
3. **Root 解析是排查枢纽**：改了配置没生效先查生效 root（`openspec view` / `doctor`），写 MODIFIED delta 一律以 `instructions --json` 的 `planningHome.root` 定位主 spec。
4. **两条硬红线**：① 指针仓严禁本地写 `lifecycle:` 或 `presets:`（fail-closed 报错）；② link preset 前全员与 CI 必须先升到 `>= 2.4.0`。
5. **Dedicated 故障遵循「缺可自补、坏必问人」**：`unbound` 交 `recovery: agent`，`binding_invalid` 与 `project_mismatch` 必停下由人处置。
