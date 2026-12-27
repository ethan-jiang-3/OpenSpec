# 答案：普通程序员怎么搞定 config.yaml

## 一句话

你是普通程序员（不熟 SDD 细节，也不想精通 config）。先说结论：OpenSpec 不会替你收集一般项目 rules，但给新项目增加了一个窄而实用的入口：`openspec init --language "<language>"` 会把 artifact 语言偏好种进新 `config.yaml`。其他 context/rules 仍要抄范本或让 agent 帮你整理。撞墙了再升级到 [`answer-intermediate.md`](answer-intermediate.md)。

## 先认清楚这个文件

`openspec/config.yaml` 在三层里属于**项目全局层**——“这个项目长期按什么原则开发”（另两层：`specs/` 是“系统现在会什么”，`changes/` 是“这次改什么”，信息归位细节见 [`../13_how_to_design_maintain_config_yaml/01-design-config-yaml.md`](../13_how_to_design_maintain_config_yaml/01-design-config-yaml.md)）。对日常作者最重要的字段有：

| 字段 | 作用 |
|---|---|
| `schema` | 用哪个工作流（默认 `spec-driven`） |
| `context` | 项目约束背景（不放可通过读代码推断的事实），注入到**所有** artifact 指令，也进入 Apply/Archive |
| `rules` | 按 artifact ID 分的约束，只注入给对应 artifact |
| `operations.apply.guidance` | Apply 专属项目指引，和 context 一起进入 apply instructions |
| `operations.archive.guidance` | Archive 专属项目指引，和 context 一起进入 archive instructions |
| `references` / `store` / `githubCopilot` / `skillsScope` | 其余 4 个边界与集成配置项：外部 store 引用、config-only 目录的默认 store 指针、Copilot 云端 agent 开关、以及 `skillsScope`（`project` \| `global`，记录项目是否将 OpenSpec skills 保留在仓库内） |
| `lifecycle` / `presets` | v2.3.0 / v2.4.0 新增的 2 个顶层键（全文件共 **10 个**顶层字段）：生命周期动作/触发器与可共享配置集引用，均由独立严格读取器校验 |

> **要查全部 10 个顶级字段的完整格式、宽严差异、可复制例子与易错对照**，直接看图文参考：[`../13_how_to_design_maintain_config_yaml/03-config-yaml-fields-reference.md`](../13_how_to_design_maintain_config_yaml/03-config-yaml-fields-reference.md)（本篇只保留日常入门最小集合）。

`rules.apply` / `rules.archive` 不会生效；Explore 会读取 `context` / artifact `rules`，但没有 `operations.explore`（且 Explore 模式明确禁止创建或修改 `openspec/config.yaml`）。

真实"长出来"的样子——这个 repo 自己 dogfood 的 [`openspec/config.yaml`](../../openspec/config.yaml)（OpenSpec 团队自己的成品，完整定义了 `schema`、`context` 与跨 `specs`/`tasks`/`design` 三个 artifact 的 `rules`，未使用可选的 `operations:`）：

```yaml
schema: spec-driven

context: |
  Tech stack: TypeScript, Node.js (≥22.20.0), ESM modules
  Package manager: pnpm
  CLI framework: Commander.js

  Product language:
  - Write OpenSpec proposals and specs in user-facing product behavior language
  - Requirements should describe the experience, observable behavior, and product contract
  - Avoid implementation-negative SHALL statements when a positive user outcome can express the same rule
  - Put internal mechanisms in design.md or tasks.md unless the mechanism is itself part of the user-facing contract

  Cross-platform requirements:
  - This tool runs on macOS, Linux, AND Windows
  - Always use path.join() or path.resolve() for file paths - never hardcode slashes
  - Never assume forward-slash path separators
  - Tests must use path.join() for expected path values, not hardcoded strings
  - Consider case sensitivity differences in file systems

rules:
  specs:
    - Include scenarios for Windows path handling when dealing with file paths
    - Requirements involving paths must specify cross-platform behavior
    - Prefer user-facing product behavior and observable outcomes over internal implementation mechanics
    - Include HOW details only when the mechanism is part of the product contract
    - If we generate artifacts, specify deletion/modification by explicit list lookup, not pattern matching
  tasks:
    - Add Windows CI verification as a task when changes involve file paths
    - Include cross-platform testing considerations
  design:
    - Document any platform-specific behavior or limitations
    - Prefer Node.js path module over string manipulation for paths
    - Use existing constants and lists - don't invent detection mechanisms
    - Prefer explicit lookups over pattern matching or regex
    - If we generate it, we track it by name in a constant
```

如果项目还需要给 Apply 或 Archive 注入稳定的执行提示，可以额外加上可选的 `operations` 段（如 `operations.apply.guidance` / `operations.archive.guidance`，见下方 `openspec init` 注释模板）。`context` 分两块（产品语言 + 跨平台要求），`rules` 覆盖 `specs`、`tasks`、`design` 三个 artifact，每条都具体可执行。**这就是长出来的样子——也是你下面该抄的范本。**

## 普通人的路：language 有快捷入口，一般规则仍没有向导

先认清处境（这样你不会怪自己）。逐条对源码，普通人能用的辅助**几乎为零**：

**1. `openspec init` 不交互式收集一般 context/rules。** 不带 flag 时仍写 stub；新项目若只想指定 artifact 语言，可用：

```bash
openspec init --language "Chinese (zh-CN)"
```

它在新 `config.yaml` 的 `context` 中写入语言 guidance。已有 config 时命令明确失败且不覆盖；空值、多行、控制/不可见字符或超过 50KB context 上限也会拒绝。artifact 的 prose 可以按指定语言输出，但结构 heading、`SHALL`/`MUST` 等规范关键词保持英文。除此之外，init 仍不问技术栈、领域或质量优先级；默认 stub 类似：

```yaml
schema: spec-driven

# Project context (optional)
# Add only constraints that should guide OpenSpec artifacts and workflows.
# Include constraints an agent cannot infer by reading the code.
# Keep general project documentation and discoverable codebase facts out.
# Example:
#   context: |
#     Designs and tasks must cover Windows, macOS, and Linux
#     Write all artifacts in Spanish

# Per-artifact rules (optional)
# ...（同样是注释例子）

# Per-operation guidance (optional)
# ...（apply / archive 的 guidance 注释例子）
```

不带 `--language` 时，`schema` 那行是唯一真正生效的内容，`context`、`rules` 和 `operations` **全是注释掉的示例**（且注释专门提醒：不要把通用项目文档或读代码就能发现的事实塞进 `context`）。

**2. `openspec config` 是个陷阱。** 它名字看着就是干这个的（`config set / edit / reset / list`），但 `src/cli/commands/config.ts:13-19`：

```text
.command('config')
.description('View and modify global OpenSpec configuration')   ← "global"
.hook('preAction', (thisCommand) => {
  if (opts.scope && opts.scope !== 'global') {
    console.error('Error: Project-local config is not yet implemented');
    process.exit(1);
  }
})
```

它只管**全局 JSON**（`~/.config/openspec/config.json`），不管项目 `config.yaml`。想加项目级 `context`/`rules`？代码直接 `process.exit(1)` 拒绝。

**3. 没有针对 `context`/`rules` 内容的诊断或建议命令。** `openspec doctor`（`src/commands/doctor.ts`）**会读取 `openspec/config.yaml`**，但它只检查 `store` 指针（含同时存在本地规划目录与指针、非法指针、失效指针声明）和 `references` 跨仓关联健康度，不评估 `context`/`rules` 写得好不好，也没有命令读你的项目去建议该写什么规则。

**4. 过去 agent 没有被引导到这条路径（v2.4.1 已补上编辑入口）。** v2.4.0 及之前，OpenSpec 的 skill 确实把 `context`/`rules` 当**只读消费**（`propose` 的 "do NOT include in output"，且 `explore` 明确禁止改 `openspec/config.yaml`），`onboard` 也不提 config。**v2.4.1（`d9dd5d39` `#2414`）起，`/openspec` 路由技能的 `description` 新增了 `"Use for any edit to openspec/config.yaml, even a single rule."`，并附带 `references/project-config.md`**——你明确要求保存一条持久规则时，agent 会直接按三分法（`context` / `rules` / `operations.{apply,archive}.guidance`）写入，且排除可从代码读出的事实。不过指令里 `context`/`rules` 缺失时仍**静默省略**，没有“你的 context 是空的、建议补上”的主动提示（`instruction-loader.ts:397-402`）。

```text
普通人的现实：
  新项目可用 --language 种入一条 language context
  其他情况 init 给你 stub（context/rules 注释掉）
    + customization.md 一页例子
    + 写错了才有 warning
    - 没有一般项目 context/rules 的交互式 CLI 向导
    - 没有项目级 config 命令（openspec config 只管全局 JSON）
    + v2.4.1 起 /openspec router（references/project-config.md）承接“显式要求保存规则”时的写入
    - 仍无“发现 context 为空后主动问你补齐”的引导
```

语言以外的部分仍是 OpenSpec 当前的产品缺口。

## 普通人现实能干啥

现状是"几乎没辅助"，但别慌——你能跑起来，而且有一条最省力的路：**别从零写，去抄一个有经验的人的 config.yaml**。

1. **新项目先决定是否需要语言 flag。** 需要中文等 artifact prose 时用 `openspec init --language "Chinese (zh-CN)"`；已有项目不要重跑覆盖，直接手改 `context`。不需要时，stub 里 `schema: spec-driven` 一行也够用。
2. **抄一个有经验的人的 config.yaml，改成你的项目。** 这是最现实的路——让别人踩过的坑、沉淀的 context/rules 给你打底，你只改技术栈/领域。去哪找：
   - 这个 repo 自己的 [`../../openspec/config.yaml`](../../openspec/config.yaml)——OpenSpec 团队 dogfood 的成品，最现成的范本（就是上面那段）。
   - 你团队里已经在用 openspec 的项目，或同事的 config。
   - [`../13_how_to_design_maintain_config_yaml/00-initial-config-baselines.md`](../13_how_to_design_maintain_config_yaml/00-initial-config-baselines.md) 的多类项目初稿基线，以及 [`../13_how_to_design_maintain_config_yaml/project-cases/`](../13_how_to_design_maintain_config_yaml/project-cases/README.md) 里按行业整理的多套真实项目配置审计样例。

   抄来后只改 `context` 里的技术栈/领域/质量优先级；`rules` 先原样保留，等你用一阵、看懂每条在卡什么，再动。
3. **rules 先别自己发明。** 抄来的先用着；真要加新规则，照着抄来的格式写——key 用真实的 artifact ID（`proposal`/`specs`/`design`/`tasks`），别发明 `all`/`general`/`apply`/`archive` 这种（不会作为 artifact rule 生效）。Apply/Archive 的稳定步骤放到上面的 `operations.*.guidance`。
4. **撞墙了再升级。** 当你想精确控制产出，或 agent 老犯同类错而你又不会改 rules——升级到 [`answer-intermediate.md`](answer-intermediate.md)（让 agent 帮你建/改 config）。熟 SDD 的话直接 [`answer-expert.md`](answer-expert.md)。

为什么这样 OK：`config.yaml` 每次 `openspec instructions` 都重读、即时生效；字段类型小错在 `status` / `instructions` 里是逐字段 warn + 降级（但注意自 v1.16.0 `#2127` 起，若 `config.yaml` 不可读或 YAML 语法本身损坏，`openspec validate` 会通过 `readConfigParseError()` 退出码 1 报错，帮你拦住缩进/引号坏掉的文件）。所以抄一份先用着、改完跑一下 `openspec validate`，比从零写靠谱得多，也**不必提前焦虑**。

## 那 agent 能不能帮上忙？

直接回答"是靠语言指令还是什么"——**显式保存一条持久规则已由 `/openspec` 路由器（`references/project-config.md`，v2.4.1 起）正式承接**；但“主动扫描你的项目并引导补齐整份 `config.yaml`”仍没有内置向导。不过 agent 本身能读项目、看 stub 注释、照着格式帮你逐块整理。

**怎么把这件"可行但没引导"的事做扎实**——按 config 的每个部分用对的话术让 agent 逐块补录——展开在 [`answer-intermediate.md`](answer-intermediate.md)（能人路径，agent 当作者）。如果你是 SDD 专家、想自己掌控每一条，看 [`answer-expert.md`](answer-expert.md)。

## 想自己写或大改？

抄来的 config 用一阵后，如果你想自己写 context/rules 或大改——那就是 intermediate/expert 的活了。强规则公式（`Changes affecting <对象> must <约束>.`）、回响 schema 术语、6 个 bad smell 这些 craft 见 [`answer-intermediate.md`](answer-intermediate.md) 和 [`answer-expert.md`](answer-expert.md)。普通人阶段不用纠结这些。

## 常见误区

### 误区 1：用 `openspec config set` 改项目 config.yaml

不行。`openspec config` 只管全局 JSON（`~/.config/openspec/config.json`），对项目 `config.yaml` 是硬编码拒绝（`src/cli/commands/config.ts:16`）。这个名字是最大的误导。要查项目 `config.yaml` 的 10 个顶层字段格式，直接看 [`../13_how_to_design_maintain_config_yaml/03-config-yaml-fields-reference.md`](../13_how_to_design_maintain_config_yaml/03-config-yaml-fields-reference.md)。

<details>
<summary>顺手速查：全局 openspec config 的全部 8 个子命令</summary>

| 命令 | 作用 | 备注 |
|------|------|------|
| `openspec config path` | 打印全局配置文件真实路径 | 形如 `~/.config/openspec/config.json` |
| `openspec config list` | 列出当前全部 key/value | v2.4.1 起走只读快路径（`config-read.ts`） |
| `openspec config get <key>` | 读单个 key | key 不存在时退出码 1 且无输出 |
| `openspec config set <key> <value>` | 写单个 key | 支持 `--string` 与 `--allow-unknown` |
| `openspec config unset <key>` | 删单个 key | 未设置时退出码 0 |
| `openspec config reset --all [-y]` | 重置为默认值 | `--all` 必填 |
| `openspec config edit` | 用 `$EDITOR` 打开 | 未配编辑器报 `No editor configured` |
| `openspec config profile [name]` | 看/切 profile（v2.4.0 起由 `[preset]` 改名 `[name]`） | 无参需 TTY |

顶层还有 `--no-color`（关彩色输出）和 `openspec init --no-animation`（静态欢迎屏）。

</details>

### 误区 2：以为 `openspec init` 会交互式引导你填完整 config

不会。`--language` 只是 greenfield language context 快捷入口，不会收集一般项目背景或 rules；已有 config 时还会拒绝覆盖。

## 结论

```text
1. config.yaml 是项目全局层：定义 context（所有 artifact 共享，也给 Apply/Archive）+ rules（按 artifact）+ operations guidance（仅 Apply/Archive）。
2. 新项目可用 init --language 种入语言 context；显式保存规则可交由 /openspec（project-config.md）；仍缺交互式 CLI 向导和“空 context 主动提醒”。
3. 最省力的路：别从零写，抄一个有经验的人的 config.yaml（dogfood 范本 / 同事的 / FAQ 13 的基线与项目样例），改改技术栈和领域先用着。
4. config 基本为空也能跑；撞墙了（要精确控制 / agent 老犯同类错）再升级 intermediate（agent 帮你建）或 expert（自己写）。
5. 怎么从产品源头补这个缺口（给 skill 加引导 / 加 CLI 命令）是 contributor 级的事，见 answer-expert.md。
```

> 全部源码与文档引用集中在一个文件：[`sources.md`](sources.md)。
