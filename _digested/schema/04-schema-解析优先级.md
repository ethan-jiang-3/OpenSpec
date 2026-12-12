# 04 · Schema 解析优先级

> 回 [导读](00-map.md)

OpenSpec 需要确定"用哪个 schema"时，走两层解析。理解这两层是避免"改了配置但没生效"这类问题的关键。

![Schema 解析漏斗：先定名字 · 再找目录](figures/04-schema-resolution.svg)

> 图为 v2.3.0 口径（名字 4 级、目录 3 层）。v2.4.0 起名字是 5 级（多一层 preset）、目录按有无 preset 分两条路，见下文。

---

## 第一层：确定 schema 名字

用户创建 change 或执行 workflow 命令时，按以下优先级确定用哪个 schema：

```
1. CLI 显式参数        --schema <name>
        ↓
2. Change 的 preset    .openspec.yaml 的 preset 字段 → 该 preset 文件里的 schema
        ↓
3. Change 元数据       .openspec.yaml 的 schema 字段
        ↓
4. 项目 config         openspec/config.yaml（或回退 config.yml）的 schema 字段
        ↓
5. 硬编码默认          spec-driven
```

**五步**（`resolveChangeSchema()`，`src/utils/change-metadata.ts:319-344`）。第 2 步是 v2.4.0 新增的：一个 change 可以只写 `preset: strict-tdd` 而不写 `schema`，此时 schema 名**由 preset 决定**（preset 文件的 `schema` 字段）。这也是 change 元数据校验从 "`schema` 必填" 改成 "`schema` 或 `preset` 至少一个" 的原因。

> 旧的纯名字函数 `resolveSchemaForChange()` 还导出着，但仓库内已无调用者——它无法返回目录，撑不住下面的第三层。注意 **planning-home 不参与这一步**——`~/.local/share/openspec` 决定的是 schema *文件*和 store 数据放哪，不是"用哪个 schema 名"。另一个入口 `createChange()`（`new change`）走的是三步：`--schema` → `config.schema` → `DEFAULT_SCHEMA`（`change-utils.ts:142-157`），它不看 `.openspec.yaml`，因为 change 还没建。

### 具体例子

**情况 1：显式指定了 schema**
```bash
openspec new change my-feature --schema tdd
# → 用 tdd，忽略所有其他配置
```

**情况 2：change 已有 .openspec.yaml**
```yaml
# openspec/changes/my-feature/.openspec.yaml
schema: rapid
created: 2026-04-20
```
```bash
openspec status --change my-feature
# 或 openspec instructions proposal --change my-feature
# → 用 rapid（从 .openspec.yaml 读）
```

**情况 3：只用项目 config**
```yaml
# openspec/config.yaml（若不存在则回退读取 openspec/config.yml，见 resolveConfigFilePath）
schema: spec-driven
```
```bash
openspec new change my-feature
# → 用 spec-driven
```

**情况 4：什么都没配置**
```bash
openspec new change my-feature
# → 用 spec-driven（硬编码默认）
```

---

## 第二层：确定 schema 文件从哪里加载

确定 schema 名字后（比如 `my-workflow`），按以下优先级查找实际文件。**v2.4.0 之后这里分成两条路**，取决于这个 change 用不用 preset。

**没有 preset 的 change** 走三层：

```
1. 项目级        <projectRoot>/openspec/schemas/my-workflow/schema.yaml
       ↓
2. 用户级        $XDG_DATA_HOME/openspec/schemas/my-workflow/schema.yaml
                 （未设 XDG_DATA_HOME 时：Unix/macOS 为 ~/.local/share/openspec/schemas/，
                   Windows 为 %LOCALAPPDATA%\openspec\schemas\）
       ↓
3. 包内置        <npm-package>/schemas/my-workflow/schema.yaml
```

**用了 preset 的 change** 走两层，而且**项目级和用户级完全不参与**：

```
1. 该 preset 的 collection   <collection>/schemas/my-workflow/schema.yaml
       ↓
2. 包内置                    <npm-package>/schemas/my-workflow/schema.yaml
```

两个后果，都是有意设计的：

- **collection 可以用内置 schema 的名字重定义它**。你的 collection 里有 `tdd`，内置的 `tdd` 将来怎么改都影响不到你正在用的那套。
- **反向也不通**：`config.yaml` 的 `schema:` 和 `--schema` 都够不到 collection 里的 schema，只有"用了该 preset 的 change"拿得到。否则一个 `openspec list` 就要去读一堆项目外目录。

### 影子覆盖（Shadowing）

如果同名 schema 存在于多个位置，高优先级的会**覆盖**（shadow）低优先级的。preset 引入了第三种覆盖关系，注意它和项目级影子是**两个方向**：

| 场景 | 谁盖谁 | 影响范围 |
|---|---|---|
| 项目 `openspec/schemas/tdd` 与内置 `tdd` 同名 | 项目盖内置 | 本项目所有用 `tdd` 的 change |
| collection 的 `schemas/tdd` 与内置 `tdd` 同名 | collection 盖内置 | 仅 link 了该 collection 且**用了该 preset** 的 change |
| 项目里有 `tdd`，collection 里也有 `tdd` | **互不影响** | 各走各的路：preset change 只看 collection，非 preset change 只看项目/用户/内置 |

`openspec schema which` 描述的是**名字→文件**那条通用路径，看不到 collection 里的 schema——那些只对 preset change 存在。

下面是没有 preset 时的经典影子输出：

```bash
openspec schema which spec-driven
# 如果项目里 openspec/schemas/spec-driven/ 存在：
# Schema: spec-driven
# Source: project
# Path: /path/to/project/openspec/schemas/spec-driven
#
# Shadows:
#   package: /usr/local/lib/node_modules/@fission-ai/openspec/schemas/spec-driven

# 如果项目里没有：
# Schema: spec-driven
# Source: package
# Path: /usr/local/lib/node_modules/@fission-ai/openspec/schemas/spec-driven
```

（真实输出是 `Schema:` / `Source:` / `Path:` 三段，只有存在影子时才多出 `Shadows:` 段——`schema.ts:592-601`。）

---

## 第三层（v2.4.0 新增）：按目录定位，而不是按名字重查

前面两层合起来曾经足够：先定名字，再按名字找目录。preset 出现后这个办法失效了——**同一个项目里两个 change 可能都用名为 `tdd` 的 schema，但一个来自 preset collection、一个来自项目自己。**

所以 v2.4.0 把"一个 change 的 schema"表示成 **名字 + 目录**：

```ts
resolveChangeSchema(...) → { name: 'tdd', dir: '/…/openspec-presets/schemas/tdd' }
```

凡是需要"实际读模板、建 artifact DAG、解析 apply 指令"的地方，一律用 `dir`，不再拿名字重查一遍：

| 消费方 | 用什么 |
|---|---|
| artifact graph 与模板读取 | `context.schemaDir` |
| apply 指令（`apply.requires` / `tracks`） | `loadSchemaFromDir(context.schemaDir)` |
| 任务进度 | `resolveChangeSchema(...).dir` |
| 嵌套 change | 同上 |
| 校验器判断"是不是内置 spec-driven" | 比较 canonical 路径，不比较名字 |
| `task-progress` 的 glob 缓存 | **键从 schema 名改成目录**（不同 schema 可以同名） |

没有 preset 的 change 走原来的按名字查找，拿到的是同一个目录，**行为不变**——这是这次改动敢落到主干的前提。

---

## 查看解析结果

```bash
# 看单个 schema 从哪解析的
openspec schema which spec-driven

# 列出所有 schema 及其来源
openspec schema which --all

# JSON 格式（给脚本用）
openspec schema which spec-driven --json
```

来源有三种标签：
- **project** — `openspec/schemas/<name>/`
- **user** — `$XDG_DATA_HOME/openspec/schemas/<name>/`（Unix/macOS 默认 `~/.local/share/openspec/schemas/<name>/`，Windows 默认 `%LOCALAPPDATA%\openspec\schemas\<name>\`）
- **package** — npm 包内置（或 standalone 二进制内嵌提取目录）

---

## 为什么这样设计

| 优先级 | 设计意图 |
|--------|---------|
| 项目最高 | 团队对仓库内的工作流有完全控制权 |
| 用户次之 | 个人偏好的 schema 可跨项目复用 |
| 包最低 | 保证总有一个可用的兜底（spec-driven） |

---

## 实战建议

| 你的场景 | 推荐做法 |
|---------|---------|
| 整个团队统一工作流 | 放在项目级 `openspec/schemas/`，随 git 版本化 |
| 个人偏好、跨项目复用 | 放在用户级 `$XDG_DATA_HOME/openspec/schemas/`（默认 `~/.local/share/openspec/schemas/`，Windows 为 `%LOCALAPPDATA%\openspec\schemas\`） |
| 贡献回社区 | 发 PR 到 OpenSpec 的 `schemas/` 目录 |
| 多个项目共用同一套 schema + 规则 | 做成 preset 放进 collection，项目用 `presets:` link（见 `../multi-repo/03`） |

---

## 常见陷阱

1. **改了 config.yaml 的 schema 字段，但已有 change 不受影响** — 因为已有 change 的 `.openspec.yaml` 优先级更高
2. **项目里 fork 了 spec-driven，但没改内容，结果仍然是 spec-driven 行为** — shadow 不会改变行为，除非你实际编辑了 schema.yaml
3. **以为改配置就能换掉 preset change 的 schema** — 改 `config.yaml` 的 `schema:` 对用了 preset 的 change 无效；要换得改 preset 文件或换 change 的 `preset`。
4. **两个 change 同名 schema 但行为不同** — 这在 preset 下是合法的（一个来自 collection、一个来自项目）。排查时别只看名字，用 `status --json` 或 instructions 输出里的路径确认到底加载了哪个目录。
