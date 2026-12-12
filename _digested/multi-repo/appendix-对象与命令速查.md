# 附录 · 对象与命令速查

> 这是查表用的，不承担叙事。**第一次读请走 [`00`](./00-map.md) → [`05`](./05-硬核-根解析与失败语义.md)。**
>
> 本篇吸收了原 `system/03-planning-home-与-store-模型.md` 与 `mechanisms/01-store-模型与仓库协同.md` 中仍然有效的参考内容。

## 一、所有位置

| 东西 | 位置 | 进版本控制？ |
|---|---|---|
| 全局数据目录 | `$XDG_DATA_HOME/openspec`；未设置时 macOS/Linux 是 `~/.local/share/openspec`；Windows 是 `%LOCALAPPDATA%\openspec` | — |
| store 注册表 | `<globalDataDir>/stores/registry.yaml` | 否（机器级） |
| store 身份 | `<checkout>/.openspec-store/store.yaml` | **是**（全队共享） |
| preset 下载副本 | `<globalDataDir>/presets/<repo名>-<URL哈希12位>/<sha>/` | 否，随时可删 |
| 项目指针 | `<repo>/openspec/config.yaml` 的 `store:` | **是** |
| preset 链接 | `<repo>/openspec/config.yaml` 的 `presets:` | **是** |
| checkout 绑定 | `<repo>/openspec/.local/store-checkout.yaml` | 否（自我忽略） |
| 绑定目录的忽略规则 | `<repo>/openspec/.local/.gitignore`（内容 `*`） | 是（但只忽略同目录文件） |
| workset | `<globalDataDir>/worksets/worksets.yaml` | 否（纯本地） |

## 二、四类状态对象的字段

### 注册表

```yaml
# <globalDataDir>/stores/registry.yaml
version: 1
stores:
  platform-api:
    backend:
      type: git
      local_path: /Users/alice/workspace/platform-api
      remote: https://github.com/team/platform-api.git
      branch: main
```

三个 zod schema 全是 `.strict()`：未知字段报错，不是忽略。id 必须是 kebab-case。写入走原子写 + `<registry>.lock` 文件锁，并发冲突报 `store_registry_busy`。

### store 身份

```yaml
# <checkout>/.openspec-store/store.yaml
version: 1
id: platform-api
remote: https://github.com/team/platform-api.git
```

`remote` 可选。`store setup --remote <url>` **只写这里**，不执行 `git remote add`。

### 指针（两种形态）

```yaml
store: platform-api                    # 共享 checkout

store:                                 # dedicated checkout
  id: platform-api
  checkout: dedicated
```

严格点：map 里除 `id`/`checkout` 外任何键都报 `invalid_store_pointer`；`checkout` 只接受 `shared`/`dedicated`，**且 `shared` 与省略完全等价**。

### 绑定

```yaml
# <repo>/openspec/.local/store-checkout.yaml
version: 1
store: platform-api
path: /Users/you/openspec/platform-api-auth
project: /Users/you/work/web-app-auth
```

写入用 `wx`（独占创建）。读取只校验三个字段是非空字符串，**`version` 不校验**（写进去但读时不管）。

### preset 链接

```yaml
presets:
  - repo: https://github.com/acme/openspec-presets
    sha: 3f9c2e1a7b5d4c0e9f8a1b2c3d4e5f6a7b8c9d0e
    use: [strict-tdd]
  - path: ../../my-presets
    use: [experimental]
```

`sha` 必须是 40 或 64 位十六进制；`use` 至少一项、kebab-case、同一 entry 内不重复；跨 entry 同名报 `preset_name_conflict`。

## 三、store CLI

| 命令 | 关键选项 | 语义 |
|---|---|---|
| `store setup [id]` | `--path`、`--remote`、`--init-git`/`--no-init-git`、`--json` | 本地新建并注册。**绝不 clone**；`--remote` 仅作元数据 |
| `store register [path]` | `--id`、`--yes`、`--json` | 注册已存在的 checkout。**不检查远端、不拉取** |
| `store list` | | 列出注册项 |
| `store unregister <id>` | `--json` | 删注册表条目，**保留磁盘文件** |
| `store remove <id>` | | ⚠️ **连目录一起删**，且不检查绑定 |
| `store doctor [id]` | | 单个 store checkout 的健康检查 |
| `store bind <path>` | `--json` | 把 checkout 绑定到当前项目（仅 dedicated 项目） |
| `store unbind` | `--json` | 删除绑定，**绝不删 checkout** |

`bind` 的拒绝条件：无项目、项目不是指针仓、项目没声明 `dedicated`、路径不是该 store 的健康 checkout、路径就是已注册的共享 checkout、处在嵌套 Git checkout 里。

## 四、`references:` 与 working set

```yaml
# <repo>/openspec/config.yaml
references:
  - platform-api
  - shared-schemas
```

`openspec context` 组装出的 working set 是**索引**，不是内容：

```text
Working context for my-project (/path/to/my-project)

OpenSpec root
  my-project  /path/to/my-project

Referenced stores
  platform-api   /Users/alice/workspace/platform-api
  shared-schemas （not available — run: git clone ... && openspec store register ...）
```

不可解析的 reference 只报警告（code `reference_unresolved`），**不让命令失败**。它会附一条可直接粘贴的修复命令：

- 有 remote 且 shell 安全 → `git clone -- <remote> '<绝对路径>' && openspec store register '<绝对路径>' --id <id>`
- 否则 → `Get a checkout from a teammate and run: openspec store register <path> --id <id>`

注意 `references:` **不改变 root**，也不写任何文件。它和 `store:` 的区别见 [`02`](./02-store-把规划搬出代码仓.md#必须分清store-与-references)。

## 五、workset（与多仓规划无关）

`workset` 是纯本地的编辑器视图，**不参与 root 解析、不碰 specs**：

```bash
openspec workset create my-session --member . --member platform-api=<path>
openspec workset open my-session      # 生成 <globalDataDir>/worksets/<name>.code-workspace 并交给 opener
openspec workset list
```

- 显式拒绝 `--json`（`workset_open_json_unsupported`），因为它把终端交给外部工具。
- 内置 opener 两类：`workspace-file` 风格（`code`、`cursor`）默认启用；CLI-agent 的 `attach-dirs` 风格（`claude`、`codex`）默认关闭，需 `OPENSPEC_ENABLE_CLI_AGENT_OPENERS=1`。

> 它经常和 store 一起出现，但两者没有依赖关系。读多仓时可以直接跳过这一节。

## 六、两个 doctor

| 命令 | 检查范围 |
|---|---|
| `openspec doctor` | 当前 root + 它声明的 references 的健康；dedicated 项目还会打印 `Bound checkout` / `Binding file` |
| `openspec store doctor [id]` | 单个 store checkout 的健康（metadata、根完整性、是否落后 upstream ref） |

## 七、`PlanningHome` 备注

```ts
type PlanningHomeKind = 'repo';   // 只有一个取值
interface PlanningHome { kind; root; changesDir; defaultSchema }  // defaultSchema 恒为 'spec-driven'
```

它不是"根有几种"，而是**旧 API 的兼容桥**。`root` JSON 里没有 `kind` 字段——如果你看到文档说 `root.kind`，那是过时的。

`resolveCurrentPlanningHomeSync()` 从 cwd 往上找 `openspec/`；找不到时按 `allowImplicitRepoRoot` 决定是否把 cwd 当隐式根。

## 八、源码入口

| 主题 | 入口 |
|---|---|
| root 解析 | `src/core/root-selection.ts`（优先级写在 `:3-16`，错误码清单在 `:18-26`） |
| dedicated 解析 | 同文件 `:383-446` |
| 根 JSON | 同文件 `:761-776` |
| 绑定读写 | `src/core/store/binding.ts` |
| bind / unbind | `src/core/store/bind.ts` |
| 嵌套 Git 判定 | `src/core/store/binding.ts:126-139` |
| store 类型与注册表 | `src/core/store/foundation.ts`、`registry.ts` |
| store CRUD | `src/core/store/operations.ts` |
| store git 后端 | `src/core/store/git.ts` |
| references 索引 | `src/core/references.ts` |
| working set 组装 | `src/core/working-set.ts` |
| workset / opener | `src/core/worksets.ts`、`src/core/openers.ts` |
| 关系健康检查 | `src/core/relationship-health.ts` |
| planning home 兼容桥 | `src/core/planning-home.ts` |
| 文件锁 / 原子写 | `src/core/file-state.ts` |
| `store:` / `presets:` 解析 | `src/core/project-config.ts`（`:694-769`） |
| preset 子系统 | `src/core/presets/`（12 模块） |
| preset 预装 | `src/core/presets/project.ts:22-37` |
| CLI 注册 | `src/cli/commands/store.ts`、`preset.ts`；实现在 `src/commands/store.ts`、`preset.ts` |

## 九、历史上的边界修复

这些修复解释了 `root-selection.ts` 为什么有这么绕的判断：

| 版本 | 问题 | 现在的行为 |
|---|---|---|
| v1.6 | archive 在 store 场景找不到 main spec | 用 `planningHome.root`，不再硬编码 `openspec/specs/` |
| v1.6 | 缺"机器默认用哪个 store" | 新增 `defaultStore`（低优先级 fallback，`source: 'global_default'`） |
| v1.10 | spec 指令的 main spec 路径不是 store-aware | 统一从已解析的 root 出发 |
| v1.13 | 名为 `specs`/`changes` 的 store 让 `$HOME` 变成规划根 | 带 store metadata 的 `specs/`/`changes/` 不再算上层目录的规划内容 |
| v1.13 | `store remove` 删掉嵌套注册的 store | 有其它注册项指向目录内部时拒绝，并点名要 `store unregister` 的 id |
| v1.13 | dotfiles 仓库里无法 `store setup` | `--no-init-git` 时跳过"不能嵌套仓库"检查 |
| v1.14 | store-only 仓库跑 `init` 会动外部配置 | 保留 `config.yaml` 逐字节不变，不建本地 `specs/`/`changes/` |
| v1.14.3 | `~/openspec/my-store` 让 `~` 成为项目边界 | `findProjectRoot()` 要求"下一层必须是 `specs` 或 `changes`" |
| v2.4.0 | 断链 store 被 router 静默跳过（#2365） | 停下并展示 `message` + `fix` |

> 注意 v1.13 的 `store remove` 修复只拦**嵌套注册**，仍然不拦**项目绑定**。这是两回事，别混（见 [`02`](./02-store-把规划搬出代码仓.md) 末尾）。

---

**回到**：[`00` 读法](./00-map.md)
