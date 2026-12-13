# 附录 · 对象、命令、错误码与源码速查

> 这是零叙事查表页。**第一次读请先走 [`00`](./00-map.md) → [`01`](./01-单仓模型的边界.md) → [`02`–`04`](./02-store-把规划搬出代码仓.md) → [`05`](./05-硬核-根解析与失败语义.md)。**
>
> 本篇已完整吸收原 `system/03-planning-home-与-store-模型.md` 与 `mechanisms/01-store-模型与仓库协同.md` 的有效参考内容（源码基线：`v2.4.0` / `4a0c7f0d`）。

## 一、所有文件与目录位置

| 对象 | 磁盘位置 | 进 Git？ | 备注 |
|---|---|---|---|
| 全局数据目录 | `$XDG_DATA_HOME/openspec`；默认 macOS/Linux `~/.local/share/openspec`，Windows `%LOCALAPPDATA%\openspec` | — | 非 `~/.openspec/` |
| store 注册表 | `<globalDataDir>/stores/registry.yaml` | ❌ 机器级 | 原子写 + `.lock` 锁 |
| store 身份 | `<checkout>/.openspec-store/store.yaml` | ✅ store 仓 | 全队共享 `id` + 可选 `remote` |
| preset 缓存 | `<globalDataDir>/presets/<repo名>-<URL哈希12位>/<sha>/` | ❌ 可随时删 | 已剥离 `.git` 的只读快照 |
| 项目指针 | `<repo>/openspec/config.yaml` 的 `store:` | ✅ 代码仓 | 字符串或 `{ id, checkout }` |
| preset 链接 | `<root>/openspec/config.yaml` 的 `presets:` | ✅ 规划根 | 指针仓禁止声明 |
| checkout 绑定 | `<repo>/openspec/.local/store-checkout.yaml` | ❌ 自我忽略 | 仅 `dedicated` 模式 |
| 绑定忽略规则 | `<repo>/openspec/.local/.gitignore`（内容 `*`） | ✅ 可入库 | 写入绑定时自动生成 |
| workset | `<globalDataDir>/worksets/worksets.yaml` | ❌ 纯本地 | 与规划根无关 |

---

## 二、核心状态对象格式

### 1. 注册表（`registry.yaml`）
```yaml
version: 1
stores:
  platform-api:
    backend:
      type: git
      local_path: /Users/alice/workspace/platform-api
      remote: https://github.com/team/platform-api.git
      branch: main
```
三个 Zod schema 全部 `.strict()`；`id` 必须 kebab-case；并发冲突报 `store_registry_busy`。

### 2. store 身份（`.openspec-store/store.yaml`）
```yaml
version: 1
id: platform-api
remote: https://github.com/team/platform-api.git   # 可选
```
`store setup --remote <url>` 只写这里，不跑 `git remote add`；若文件已存在再传 `--remote` 报 `store_remote_requires_hand_edit`。

### 3. 指针（`openspec/config.yaml`）
```yaml
store: platform-api                    # 等价于 checkout: shared

store:                                 # dedicated 模式
  id: platform-api
  checkout: dedicated
```

### 4. 绑定（`openspec/.local/store-checkout.yaml`）
```yaml
version: 1
store: platform-api
path: /Users/you/openspec/platform-api-auth
project: /Users/you/work/web-app-auth
```
`wx` 独占创建；读取校验 `store`/`path`/`project` 为非空字符串（`version` 写入但读取时不校验）。

### 5. preset 链接（`openspec/config.yaml`）
```yaml
presets:
  - repo: https://github.com/acme/openspec-presets
    sha: 3f9c2e1a7b5d4c0e9f8a1b2c3d4e5f6a7b8c9d0e   # 40 位 sha1 或 64 位 sha256
    use: [strict-tdd, lightweight-tdd]
  - path: ../../my-presets                        # 相对 config.yaml 目录
    use: [experimental]
```

---

## 三、哪些命令关闭了隐式根

以下 CLI 入口显式传入 `allowImplicitRoot: false`——在无根目录下运行直接报 `no_openspec_root`（而不是把 `cwd` 当隐式根）：

| 命令 | 源码位置 | 说明 |
|---|---|---|
| `openspec doctor` | `src/commands/doctor.ts:198` | 体检必须针对真实 root |
| `openspec context` | `src/commands/context.ts:169` | 工作集必须有真实 root |
| `openspec validate --all`（批量模式） | `src/commands/validate.ts:119` | 仅批量校验关闭隐式根 |
| `openspec preset add` / `update` / `extract` | `src/commands/preset.ts:53, 97` | `add`/`update` 同时设 `preparePresets: false` |
| `openspec instructions create` | `src/commands/workflow/instructions.ts:951` | 创建指令要求明确 root |

**始终纯本地、不接受 `--store` 的命令**：`init`、`update`、`templates`、`schemas`、`openspec schema *`、`openspec config *`。

---

## 四、多仓相关 CLI 速查

### `store` 子命令
| 命令 | 关键选项 | 语义 |
|---|---|---|
| `openspec store setup [id]` | `--path`、`--remote`、`--init-git`/`--no-init-git`、`--json` | 本地新建并注册；**绝不 clone**；`--remote` 只写 `store.yaml` |
| `openspec store register [path]` | `--id`、`--yes`、`--json` | 注册已有本地 checkout；省略 `--id` 时自动读 `store.yaml` |
| `openspec store list` | `--json` | 列出所有已注册 store |
| `openspec store unregister <id>` | `--json` | 删注册表项，**保留磁盘文件** |
| `openspec store remove <id>` | `--yes`、`--json` | ⚠️ **连目录一起删**；拦嵌套已注册 store，但**不查 dedicated 绑定** |
| `openspec store doctor [id]` | `--json` | 检查注册表与 store 仓库本体健康度 |
| `openspec store bind <path>` | `--json` | 绑定专属 checkout（仅 `dedicated` 指针仓；拒绑定已注册共享副本） |
| `openspec store unbind` | `--json` | 删绑定文件，**绝不删 checkout 目录** |

### `preset` 子命令
| 命令 | 语义 |
|---|---|
| `openspec preset add <preset...> <repo-or-path>` | 下载、全校验通过后写入 `config.yaml`；失败不改配置 |
| `openspec preset update [<repo>]` | 把 `repo` 形态前移到最新 commit，打印可贴 PR 的变更摘要（不动 `path`） |
| `openspec preset extract <preset> <path>` | 搬 `rules`/`operations`/`lifecycle` + 默认 schema 到 preset，`context` 留本项目；可逐步逆序回滚 |

### `context` / `doctor` / `workset`
| 命令 | 语义 |
|---|---|
| `openspec context [--json] [--code-workspace <path> [--force]]` | 输出当前 root + referenced stores 工作集与缺失修复命令；不枚举每份 spec |
| `openspec doctor [--store <id>] [--json]` | 检查当前 root 关系健康度、指针仓 `references:` 失效告警、store 漂移；dedicated 额外打印 `Bound checkout` / `Binding file` |
| `openspec workset create\|open\|list\|remove` | 纯本地多目录打开视图；`open` 拒 `--json`；`claude`/`codex` opener 默认禁用（需 `OPENSPEC_ENABLE_CLI_AGENT_OPENERS=1`） |

---

## 五、`references:` 的双作用面

```yaml
# 规划根的 openspec/config.yaml（不能写在指针仓！）
references:
  - platform-api
  - { id: design-system, remote: "git@github.com:acme/design-system.git" }
```

1. **`openspec context`**：输出 working set（root + referenced stores 路径/诊断/通用拉取命令），不可解析时只告警 `reference_unresolved` 不阻断命令。
2. **`openspec instructions`**（artifact 生成面与 `apply` 面）：扫描每个可用 referenced store 的**正式 `openspec/specs/`**（不扫活跃 `changes/`），注入 `<referenced_stores>` 单行摘要索引，与 `context:` 共享 **50KB** 预算（超限截断并提示），Agent 再按需运行 `openspec show <spec-id> --type spec --store <id>`。

---

## 六、`PlanningHome` 备注

```ts
type PlanningHomeKind = 'repo';   // 唯一取值，不输出到 root JSON
interface PlanningHome { kind; root; changesDir; defaultSchema }  // defaultSchema 恒 'spec-driven'
```
它是旧内部 API 的兼容桥（`src/core/planning-home.ts`），不要把 `root.kind` 当作 CLI JSON 字段。

---

## 七、错误码速查

### Root 与 Store 相关
| 错误码 | 含义 | `recovery` |
|---|---|---|
| `store_path_not_supported` | 传入已废弃 `--store-path` | — |
| `invalid_store_id` | store id 非 kebab-case 或为空 | — |
| `no_registered_stores` / `unknown_store` | 本机未注册任何 store / 未注册该 id | — |
| `store_identity_mismatch` | 目录缺 `.openspec-store/store.yaml` 或 id 不匹配 | — |
| `unhealthy_store_root` | store 目录内 `openspec/` 结构异常 | — |
| `invalid_store_pointer` | `config.yaml` 的 `store:` 形态/键/值非法 | — |
| `store_root_pointer_declared` | 试图把指针仓当 store 注册 | — |
| `no_root_with_registered_stores` | 无本地根但注册表非空（列出候选，绝不自动猜） | — |
| `no_openspec_root` | 关闭隐式根的命令找不到根 | — |
| `store_registry_busy` | 注册表 `.lock` 锁冲突 | — |
| `store_remove_contains_registered_store` | 待删目录下嵌套了其他已注册 store | — |
| `store_checkout_unbound` | `dedicated` 项目尚未绑定 checkout | **`agent`** |
| `store_checkout_binding_invalid` | 绑定文件损坏 / store 不符 / `project` 路径不符 / checkout 不健康 | **`user`** |
| `store_checkout_project_mismatch` | 当前站在无自身 `openspec/` 的嵌套 Git checkout 里 | **`user`** |
| `store_bind_registered_checkout` | 试图把已注册的共享 checkout 绑给 dedicated 项目 | — |
| `store_bind_already_bound` | 并发或重复绑定到不同 checkout | — |

### Preset 相关
| 错误码 | 含义 |
|---|---|
| `preset_link_invalid` | `presets:` 语法/URL/SHA/`use`/路径非法，或指针仓违规声明 `presets:` |
| `preset_name_conflict` | 同一 preset 名被跨 collection 重复 link |
| `preset_collection_missing` | 该 SHA 尚未下载到本机缓存 |
| `preset_not_linked` | change 引用的 preset 未在 `config.yaml` 中 link |
| `preset_invalid` | preset 文件含非法键、缺 `schema` 或 schema 找不到 |
| `preset_lifecycle_conflict` | preset 与项目定义了同名 lifecycle action（内容相同也报） |
| `preset_download_failed` | Git 缺失 / 超时 / 离线 / 权限不足 |
| `preset_commit_missing` | 锁定的 SHA 在远端仓库已不存在 |
| `preset_extract_incomplete` | `extract` 失败且回滚也失败（已保留新文件防止双丢） |

---

## 八、历史上的边界修复

| 版本 | 当年的坑 | 当前行为 |
|---|---|---|
| v1.6 | `archive` 在 store 下找不到 main spec | 统一按 `planningHome.root` 解析 |
| v1.6 | 缺少机器级默认 store | 引入低优先级 `defaultStore`（`source: 'global_default'`） |
| v1.10 | spec 指令的 main spec 路径非 store-aware | 统一从已解析 root 出发 |
| v1.13 | 名为 `specs`/`changes` 的 store 污染 `$HOME` | 含 `.openspec-store/store.yaml` 的目录不算父目录规划形态 |
| v1.13 | `store remove` 误删嵌套已注册 store | 检测子注册项并拒绝（⚠️ 仍不查 dedicated 绑定） |
| v1.13 | dotfiles 仓无法 `store setup` | `--no-init-git` 跳过嵌套 Git 校验 |
| v1.14 | 指针仓跑 `init` 会动外部配置或建本地目录 | 保留 `config.yaml` 逐字节不变，仅装集成，禁 `--language` |
| v1.14.3 | `~/openspec/my-store` 让 `~` 成项目边界 | `findProjectRoot()` 要求下一层具备规划形态 |
| v2.4.0 | 断链 store 被 router 静默跳过（#2365） | 停下并展示 `message` + `fix` |
| v2.4.0 | store 内部跑 `--store` 误用注册表副本（#2336） | `--store` 优先命中外层 checkout（A1） |

---

**回到**：[`00` 读法与全景图](./00-map.md) · **实战问答**：[`_faq_on_digested/19_multi-repo-in-practice/`](../../_faq_on_digested/19_multi-repo-in-practice/answer.md)
