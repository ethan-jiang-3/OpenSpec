# 54 · 实战：用 OpenSpec 管理 DevOps 部署与验证

> **OpenSpec 不是 CI/CD 引擎，而是把一次部署的意图、风险、上线验证、回滚阈值与完成证据纳入 change 闭环的工程协议**（适用 openspec 2.4.2）。持续性的团队发布检查沉淀进 `config.yaml` 的 `operations` 与 `lifecycle:` 检查点，单次发布的上线验证则落进 `tasks.md` 每条 checkbox 的内联 `verify:`。

---

## 先把边界说清楚

OpenSpec 不替代你现有的任何基础设施或发布工具：

- CI/CD：GitHub Actions / GitLab CI / Jenkins
- 持续交付与基础设施：Argo CD / Flux / Terraform / Helm / Kubernetes
- 观测与告警：Datadog / Grafana / Prometheus / Sentry

它只做一件这些工具都不擅长的事：**把“为什么部署、部署什么、怎么算验证通过、失败按什么阈值回滚”沉淀成可审查、可追溯的 artifacts。**

```mermaid
flowchart LR
    A["OpenSpec change<br/>intent / scope / tasks"] --> B["CI/CD pipeline<br/>build / test / deploy"]
    B --> C["Runtime environment<br/>staging / production"]
    C --> D["Verification evidence<br/>smoke tests / metrics / logs"]
    D --> E["OpenSpec archive<br/>baseline updated"]

    B -.does not replace.-> A
    D -.feeds back.-> A
```

很多团队的发布事故不是缺自动化，而是缺少部署前后的共同语言：

| 常见问题 | 典型表现 | OpenSpec 补上的缺口 |
|---|---|---|
| **部署边界不清** | “这次顺手也改了线上配置和 migration” | `proposal.md` 明确 Impact 与 Out of Scope |
| **验证标准不清** | “部署没报错就算成功” | `tasks.md` 写明 staging/production 验证命令与指标 |
| **回滚条件不清** | “出抖动时在群里临时吵要不要回滚” | `design.md` 写明量化 rollback guard 与降级路径 |
| **证据散落** | CI 链接、冒烟输出、监控截图分散在聊天记录 | `tasks.md` / 发布摘要集中归档关键证据 |
| **spec 与线上脱节** | 代码发完了，主 `specs/` 却没同步更新 | 线上验证通过后再 `archive` 才算闭环 |

---

## 把单次部署装进 change：proposal、design 与 tasks

### 实战场景：上线施工任务 CSV 导出（`tasks.md`）

假设 BuildFlow 的 `add-task-csv-export` 已在本地完成开发并跑通基础测试，接下来进入合并、发 staging、冒烟验证、发 production、观察指标与归档。不要把这一段变成口头交接，而是把归档前可完成的部署与验证写成带编号的 checkbox，把**归档动作本身及归档后事项**放进末尾 `## Workflow follow-up` 下的**普通 `- ` 列表项（不带 `[ ]`）**：

```markdown
# Tasks

## 1. Implementation
- [x] 1.1 Add backend CSV export endpoint — verify: API integration test returns filtered CSV
- [x] 1.2 Add frontend export button — verify: component test finds the action for authorized staff
- [x] 1.3 Add authorization checks — verify: unauthorized request returns 403
- [x] 1.4 Add unit and integration tests — verify: targeted test command passes

## 2. Pre-deploy checks
- [x] 2.1 Run unit tests — verify: unit-test command exits 0
- [x] 2.2 Run integration tests — verify: integration-test command exits 0
- [x] 2.3 Confirm CSV injection sanitization — verify: malicious spreadsheet formulas are escaped in a focused test
- [x] 2.4 Confirm no schema migration is required — verify: schema diff is empty

## 3. Staging deployment
- [ ] 3.1 Deploy to staging — verify: release dashboard reports the target build healthy
- [ ] 3.2 Run task export smoke test in staging — verify: smoke command exits 0
- [ ] 3.3 Verify exported rows match active filters — verify: row count and IDs equal the UI result
- [ ] 3.4 Check application logs for export errors — verify: no new export errors appear in the deployment window

## 4. Production rollout
- [ ] 4.1 Deploy to production during normal release window — verify: production reports the intended build healthy
- [ ] 4.2 Run production smoke test with staff account — verify: a filtered CSV downloads successfully
- [ ] 4.3 Verify p95 export latency remains under 5 seconds — verify: dashboard query stays below threshold
- [ ] 4.4 Monitor errors for 30 minutes after deploy — verify: error-rate alert remains clear for the full window

## 5. Archive readiness
- [ ] 5.1 Record deploy evidence in final summary — verify: summary links the release, smoke run, and dashboard
- [ ] 5.2 Confirm no rollback was required — verify: release record shows healthy or records the rollback decision

## Workflow follow-up
- Archive the change after production verification passes and review requirements are satisfied
- Verify the archived change directory and updated `openspec/specs/` baseline on `main`
```

> **为什么 `Archive the change` 不能写成 `- [ ]` checkbox？** OpenSpec 的任务进度解析器逐行扫描所有 `- [ ]` / `- [x]`，不看段落标题。若把归档写成 `- [ ]`，归档前进度永远差一条未完成；若未勾选就被移进 `archive/`，`openspec validate --archived` 会直接判定归档存在未完成任务并报错。因此归档本身与归档后跟进项一律放进 `## Workflow follow-up`，写成不带 `[ ]` 的普通列表项。

### `proposal.md`：锁死发布边界与影响面

凡是涉及线上行为、配置、迁移、权限或外部依赖的 change，都在 `proposal.md` 里把发布范围与影响面写实：

```markdown
# Proposal: Roll Out Construction Task CSV Export

## Why
Ship the verified construction task CSV export capability to staging and production with explicit smoke-test and latency guards before closing the change.

## What Changes
- Add CSV export for filtered construction task list
- Restrict export to authorized project staff
- Roll out through the standard web/API release pipeline with post-deploy verification

## Capabilities

### New Capabilities
<!-- None -->

### Modified Capabilities
- `task-tracking`: Expose filtered CSV export in production for authorized project staff

## Impact
- No database migration required
- No new infrastructure required
- Uses existing API and frontend release pipeline; requires post-deploy smoke test with staff test account

## Out of Scope
- Scheduled exports
- Background export jobs
- New data retention policy
- Separate reporting service
```

这样能同时拦住两类失控：实现上防止从施工任务 CSV 导出滑向报表平台，发布上防止普通版本发布悄悄夹带基础设施变更。

### `design.md`：写明发布策略、监控指标与回滚阈值

对有线上影响的 change，`design.md` 除了代码结构，还要记录 rollout 方式、migration 风险、feature flag 策略、监控指标与量化回滚条件：

```markdown
## Rollout Plan
- Deploy backend and frontend in the same release.
- Keep export limited to staff roles.
- No feature flag is required because the button is only visible to authorized staff.

## Verification
- Run staging smoke test before production.
- In production, export a filtered task list using a staff test account.
- Confirm CSV row count matches UI filtered count.
- Monitor export endpoint error rate and p95 latency for 30 minutes.

## Rollback
- If export endpoint error rate exceeds 1% for 10 minutes, roll back the release.
- If CSV content is incorrect but endpoint is stable, hide the frontend button and keep backend deployed for investigation.
- No data migration rollback is required.
```

### 接入自动化验证命令

OpenSpec 不执行发布脚本，但 `tasks.md` 应直接写明要触发哪些既有自动化与观测校验：

| 验证类型 | 常见内容 | 记录位置 |
|---|---|---|
| **Build / Test** | unit、integration、e2e | `tasks.md` pre-deploy checks |
| **Smoke Test** | 登录、核心 API、关键 UI 路径 | `tasks.md` staging / production |
| **Data Check** | migration 行数核对、数据一致性 | `design.md` + `tasks.md` |
| **Observability** | error rate、p95 latency、logs、alerts | `design.md` verification |
| **Business Signal** | 施工任务导出成功率、工序验收完成率 | `tasks.md` post-deploy evidence |

命令化的 staging/production 任务可以直接这样写：

```markdown
## 3. Staging verification
- [ ] Run `npm run test:e2e -- --grep "task export"` — verify: command exits 0
- [ ] Run `scripts/smoke/export-tasks.sh staging` — verify: command exits 0 and downloads a valid CSV
- [ ] Attach CI run URL to final summary — verify: URL is present and accessible to reviewers

## 4. Production verification
- [ ] Run `scripts/smoke/export-tasks.sh production` — verify: command exits 0 and downloads a valid CSV
- [ ] Check dashboard: API error rate, p95 latency, export count — verify: all three remain within the rollout guard
- [ ] Confirm no new Sentry errors for export endpoint — verify: deployment-window search returns no regression
```

---

## 团队级双闭环：`lifecycle:` 软检查点与 CI 硬门禁

### 用 `lifecycle:` 与 `operations` 把发布检查点嵌进工作流

上面的 `tasks.md` 服务于**单次发布**；而像“实施完必须核对 staging 清单与回滚脚本”“归档前必须确认线上观察窗口无异常”“归档后更新发布说明”这类**跨 change 反复出现的团队发布纪律**，应沉淀进 `openspec/config.yaml`：

- **`operations.apply.guidance` / `operations.archive.guidance`**：静态操作提示列表，会在读取对应操作指令时附带给 agent，适合常驻提醒。
- **`lifecycle:` 检查点动作**：面向具体生命周期钩子的具名动作声明，支持按 `mode` 区分先停下来请人确认（`suggest`）或按正常工具权限继续执行（`auto`），并支持自定义发布编排器挂接 `custom.*` 钩子。

以 BuildFlow 发布流程为例，可直接复用的 `openspec/config.yaml` 如下：

```yaml
schema: spec-driven

operations:
  apply:
    guidance:
      - Confirm any database migration includes a verified rollback path before completing tasks
  archive:
    guidance:
      - Verify staging and production smoke-test links are recorded in the change summary

lifecycle:
  actions:
    pre-release-check:
      title: 发布前基线核查
      description: 实施全部勾选完成后，核对 staging 清单、迁移回滚脚本与目标回归测试
      instructions: |
        在宣告实施就绪前，逐项核查：
        1. 涉及数据迁移时，确认回滚脚本或兼容降级方案已写入 design.md；
        2. 确认本次 change 对应的定向单测与集成测试全部通过；
        3. 确认 staging 冒烟命令与验证账号已在 tasks.md 中写明。
    prod-observation-gate:
      title: 线上冒烟与观察窗口确认
      description: 归档前确认 staging/production 冒烟测试与观察期均已通过
      instructions: |
        向发布负责人核实：staging 与 production 冒烟脚本已退出 0，且 30 分钟错误率与 p95 延迟观察窗口无异常，再继续合并主 spec 与归档目录。
    release-ticket-sync:
      title: 更新发布说明与工单
      description: 归档目录移动完成后，提醒同步发布说明与部署工单链接
      instructions: |
        提醒工程师把本次归档目录路径、CI 运行链接与监控面板快照补充到发布说明（release notes）或部署工单中。
    staging-smoke-audit:
      title: Staging 部署后冒烟复核
      description: 供自定义发布技能或编排器在 staging 部署完成后按需查询
      instructions: |
        核对 staging 目标构建版本号、运行 `scripts/smoke/export-tasks.sh staging` 并检查部署窗口内的应用错误日志。
    prod-rollout-guard:
      title: 生产灰度前门禁复核
      description: 供自定义发布编排器在切生产流量前查询回滚阈值与值班人
      instructions: |
        确认 design.md 中已写明量化回滚触发条件、降级路径与发布值班人，且当前告警面板处于静默健康态。
  triggers:
    - on: change.apply.completed
      action: pre-release-check
      mode: auto
    - on: change.archive.before
      action: prod-observation-gate
      mode: suggest
    - on: change.archive.completed
      action: release-ticket-sync
      mode: suggest
    - on: custom.staging-deploy.completed
      action: staging-smoke-audit
      mode: suggest
    - on: custom.prod-rollout.before
      action: prod-rollout-guard
      mode: suggest
```

落地 `lifecycle:` 必须认清四条边界（完整检查点触发地图、Store/Presets 合并与宿主 Hooks 横评见 [23 · 工作流钩子与扩展注入](23-高级-工作流钩子与扩展注入.md)）：

1. **OpenSpec CLI 只解析与校验，不执行任何外部命令**：CLI 不会起子进程跑部署脚本，也不会调用发布平台；它只严格校验 `lifecycle:` 结构、按 hook 解析出动作清单并交付给调用方 coding agent 或外部编排器。
2. **`suggest` 与 `auto` 的明确语义**：`mode: suggest` 要求 agent 展示 `title` 与 `description` 后**停下来等待用户明确确认**，获准前不得继续执行或修改文件；`mode: auto` 允许 agent 在自身正常工具权限约束下直接按 `instructions` 执行（例如只读核查）。
3. **终端 CLI `openspec archive` 不执行 agent 生命周期动作**：`lifecycle:` 检查点由工作流技能（`/openspec-apply-change`、`/openspec-archive-change`、`/openspec-bulk-archive-change` 等）在读取 `openspec instructions <operation> --json` 时消费；直接跑终端 `openspec archive` 不会执行这些指令。
4. **`custom.*` 钩子面向自定义技能与外部编排器**：钩子名须以 `custom.` 开头、后续每段为 kebab-case（如 `custom.prod-rollout.before`），内置工作流不会主动触发它们，但自定义技能或发布脚本可只读查询：

```bash
# 查看项目全部已配置的 lifecycle 动作（同时对 lifecycle: 块执行严格校验）
openspec lifecycle actions

# 按指定 hook 查询完整 instructions（适合自定义技能或发布脚本消费）
openspec lifecycle actions --at custom.prod-rollout.before --json

# 在全量校验中同步校验 lifecycle: 配置、活跃 changes 与主 specs
openspec validate --all
```

![DevOps 生命周期检查点与 CI 硬门禁双闭环](figures/54-lifecycle-and-ci-pipeline.svg)

### 把 OpenSpec 硬门禁接入 CI/CD 流水线

`lifecycle:` 属于本地协作态的**软检查点（Soft）**；一旦提交 Pull Request，就在 CI/CD 流水线里接入确定性的**硬门禁（Hard）**，用非零退出码拦截不合格的 change、坏配置或漏勾任务的归档。

#### 1. 安装独立二进制（无需 Node.js）

OpenSpec 官方提供独立可执行文件（standalone binary），不依赖 Node.js 或 npm，安装脚本会自动核对 `SHA256SUMS`：

```bash
# 钉死团队验证通过的 release tag（以下以 v2.4.2 为例）
curl -fsSL https://openspec.dev/cli/install.sh | OPENSPEC_VERSION=v2.4.2 sh
export PATH="$HOME/.local/bin:$PATH"
```

> **Alpine Linux 镜像注意**：musl 环境下独立二进制需要 C++ 运行库，安装前先执行 `apk add --no-cache libstdc++ libgcc`。

#### 2. 两条核心 CI 门禁命令

注意 `--archived` 与 `--all`/`--changes`/`--specs` 在 `--report` 模式下**互斥**，务必分成两步调用：

```bash
# 门禁 1：全量严格校验（覆盖 config.yaml 可解析性、lifecycle: 严格结构、全部活跃 changes 与主 specs）
openspec validate --all --strict --json
# 若只需聚合结构化问题清单（便于回帖到 PR Comment），改为：
openspec validate --all --strict --report findings --json

# 门禁 2：历史归档巡检（捕获已移入 archive/ 但仍存在未勾选 - [ ] 任务的 change）
openspec validate --archived --report findings --json
```

关键细节：**`lifecycle:` 严格校验仅在 `--all` 时触发**——单独跑 `--changes` 或 `--specs` 不会校验 `lifecycle:` 块，因此 CI 主门禁必须使用 `--all`。批量校验默认并发数为 `6`，受限 Runner 可通过 `--concurrency <n>` 或 `OPENSPEC_CONCURRENCY` 调整。

#### 3. 无头 CI 环境变量清单

| 环境变量 | 作用与边界 |
|---|---|
| `CI=true` | 主流 CI 平台通常自带；自动关闭交互提示、进度 spinner、遥测上报、后台版本检查与首次 shell completion 提示 |
| `OPEN_SPEC_INTERACTIVE=0` | 显式强制关闭所有交互提示（**注意前缀带下划线 `OPEN_SPEC_`**） |
| `OPENSPEC_TELEMETRY=0` / `DO_NOT_TRACK=1` | 关闭匿名遥测（任设其一即可） |
| `OPENSPEC_NO_UPDATE_CHECK=1` | 彻底禁止版本更新检查——**包括显式执行 `openspec version --check`** |
| `OPENSPEC_NO_COMPLETIONS=1` | 抑制 stderr 的 shell 自动补全安装提示 |
| `OPENSPEC_NO_ANIMATION=1` | 关闭欢迎页与终端动画渲染 |
| `NO_COLOR=1` | 关闭 ANSI 颜色转义符，避免污染日志解析 |

#### 4. GitHub Actions 门禁工作流示例

```yaml
name: OpenSpec Gate
on: [pull_request]

env:
  CI: "true"
  OPEN_SPEC_INTERACTIVE: "0"
  OPENSPEC_TELEMETRY: "0"
  OPENSPEC_NO_UPDATE_CHECK: "1"
  OPENSPEC_NO_COMPLETIONS: "1"
  OPENSPEC_NO_ANIMATION: "1"
  NO_COLOR: "1"
  OPENSPEC_CONCURRENCY: "4"

jobs:
  validate:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4

      - name: Install OpenSpec standalone CLI
        run: |
          curl -fsSL https://openspec.dev/cli/install.sh | OPENSPEC_VERSION=v2.4.2 sh
          echo "$HOME/.local/bin" >> "$GITHUB_PATH"

      - name: Strict validate active changes, main specs, and config/lifecycle
        run: openspec validate --all --strict --report findings --json

      - name: Audit archived changes for unchecked tasks
        run: openspec validate --archived --report findings --json
```

若团队另设定时巡检 job 检查 CI 固定的 CLI 版本是否落后，可单独取消 `OPENSPEC_NO_UPDATE_CHECK` 后运行 `openspec version --check --json`（standalone 通道会核对完整发行版的 `SHA256SUMS`，避免误报半成品 tag）。

> **脚本化自动归档提示**：若流水线确实在无人值守场景调用 `openspec archive <name> --yes --json`，请记住 CLI 确定性 spec merge 已进入维护模式（upstream `#2033`）且不会触发 `lifecycle:` 动作；强制发布门禁应直接写成流水线独立 step，日常 AI 协作归档仍优先使用 `/openspec-archive-change`（边界说明见 [26](26-高级-治理边界与漂移维护.md)，CI 校验与升级实务深挖见 [`_faq_on_digested/17` · Review 与校验面](../_faq_on_digested/17_review-and-validation-surface/answer.md) 与 [`_faq_on_digested/16` · CLI 升级指南](../_faq_on_digested/16_upgrade-openspec-cli-and-projects/answer.md)）。

---

## 边界判断、异常处理与完成定义

### 什么情况下部署应该单独开 change

如果部署动作本身需要**独立 review、独立验证、独立回滚**，就值得单独开一个 change：

| 场景 | 建议做法 |
|---|---|
| 普通应用发布 / 小配置调整 | 放进原 feature change 的 `tasks.md` |
| 高风险数据库 migration | 单独开 change，或至少在 `design.md` 写独立迁移与回滚方案 |
| 基础设施变更 / 多阶段灰度 rollout / 复杂回滚 | 单独开 change 更清晰可控 |
| 跨多个 repo 或多服务联动发布 | 通过 Store `references:` 引用外部 specs + 各 repo 独立 change |

### archive 前的完成定义与高风险扩展项

带线上发布的 change，`archive` 不应只代表“代码写完”，完整的完成定义是：

```text
implementation done + tests passed + deployed to target environment
  + post-deploy verification passed + rollback not required (or rollback decision recorded)
  + specs match shipped behavior
```

高风险发布（含数据库迁移、灰度切流或特性开关）只需在上述标准 `tasks.md` 模板上额外追加四类检查项，无需另起一套清单：

```markdown
## High-risk rollout additions
- [ ] Run migration dry-run on staging snapshot and confirm rollback script exits 0 — verify: staging DB row counts and schema diff match design
- [ ] Ramp canary traffic (10% → 50% → 100%) with alert guard — verify: error rate and p95 latency stay within design thresholds at each step
- [ ] Confirm feature-flag kill switch works in staging — verify: disabling flag hides entry point without errors

## Workflow follow-up
- Remove temporary rollout flag in a dedicated follow-up change after the observation window
```

### 部署失败时怎么办

部署失败不是 OpenSpec 流程失败，而是说明该 change 尚未达到 archive-ready：

| 失败情形 | OpenSpec 处理方式 |
|---|---|
| **CI 失败** | 不勾选部署任务，修复实现或测试 |
| **staging 冒烟失败** | 回头修订 `design.md` / `tasks.md`，修复后重测 |
| **production 失败并已回滚** | 记录回滚结论与证据，保持 change 为 active |
| **production 指标异常** | 按 `design.md` rollback guard 决策并记录证据 |
| **发现需求或行为合同本身有误** | 回头用 `/openspec-update-change` 修订 artifacts 后再重新实施 |

**不要因为部署失败就绕开 OpenSpec；失败与回滚本身就是 change 需要记录和消化的真实事实。**

---

## 常见踩坑表

| 坑 | 表现 | 后果 | 正确做法 |
|---|---|---|---|
| **把归档或归档后清理写成 `- [ ]`** | 在 `tasks.md` 里写 `- [ ] Archive change` | 归档前卡未完成告警，归档后触发 `openspec validate --archived` 报错 | 移入末尾 `## Workflow follow-up`，写成不带 `[ ]` 的普通 `- ` 条目 |
| **CI 只跑 `--changes` 不跑 `--all`** | PR 门禁漏掉 `config.yaml` 的 `lifecycle:` 严格校验 | 拼错 hook 名或写出未知键的 `lifecycle:` 混进主干，直到本地运行才报 `lifecycleError` | CI 主门禁固定跑 `openspec validate --all --strict`，另配 `openspec validate --archived --report findings` |
| **以为 `lifecycle:` 会由 CLI 自动执行脚本** | 在 `instructions` 里写发布命令，以为终端 `openspec archive` 会替你跑 | `openspec archive` 不执行 agent 生命周期动作，发布检查被静默跳过 | 明确双环分工：`lifecycle:` 服务本地 agent 协作；无人值守硬门禁放 CI/CD step |
| **代码刚合并就立刻 archive** | 还没发 staging/production 就先把 change 归档 | 线上冒烟失败需回改方案时，change 已经移入 `archive/` | 需线上验证的变更，等验证通过或回滚结论明确后再 archive |
| **回滚阈值只留在聊天群里** | 上线抖动时临时争论要不要回滚 | 响应慢、事后复盘无据可查 | 上线前在 `design.md` 写明量化回滚触发条件与降级路径 |

---

## 压缩结论

1. OpenSpec 不是 CI/CD，也不伪装成 CI/CD；它管理部署 change 的意图、风险、步骤、验证与证据。
2. 归档前可完成的部署验证写进 `tasks.md` checkbox；归档动作与归档后跟进放进 `## Workflow follow-up` 普通列表项。
3. 部署风险、监控指标与量化回滚阈值写进 `design.md`；跨 change 反复出现的发布检查点收进 `config.yaml` 的 `operations` 与 `lifecycle:`。
4. `lifecycle:` 属于协作态软检查点（OpenSpec CLI 只解析校验、不执行外部命令，由 agent 按 `suggest`/`auto` 处理）；无人值守发布门禁交给 CI/CD。
5. 在 CI 中用无 Node.js 独立二进制配合 `openspec validate --all --strict` 与 `openspec validate --archived --report findings` 构成硬门禁，并配置 `CI=true`、`OPEN_SPEC_INTERACTIVE=0`、`OPENSPEC_NO_UPDATE_CHECK=1`。
6. 高风险部署值得单独开 change；部署失败不是流程失败，而是 change 还没达到 archive-ready。
