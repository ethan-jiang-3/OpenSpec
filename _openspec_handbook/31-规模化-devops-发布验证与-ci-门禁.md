# 31 · 规模化：DevOps 发布验证与 CI 门禁

> **OpenSpec 不是 CI/CD 引擎，而是把一次部署的意图、风险、上线验证、回滚阈值与完成证据纳入 change 闭环的工程协议**（适用 openspec 2.4.2）。跨 change 的发布检查点沉淀进 `config.yaml` 的 `lifecycle:`（完整钩子契约见 [22](22-定制-工作流钩子与扩展注入.md)），单次上线验证落进 `tasks.md` 内联 `verify:`，无人值守硬拦截交给 CI/CD 流水线。

---

## 一、先把边界说清楚

OpenSpec 不替代 GitHub Actions、Argo CD、Terraform、Helm 或 Grafana/Sentry，只补上它们都不管的一块：**把“为什么部署、部署边界、怎么算验证通过、指标超什么阈值回滚”沉淀成可审查、可归档的工程事实。**

```mermaid
flowchart LR
    A["OpenSpec change<br/>intent / rollout / rollback / tasks"] --> B["CI/CD pipeline<br/>validate / build / deploy"]
    B --> C["Staging & Production<br/>smoke tests / metrics / logs"]
    C --> D["Verification evidence<br/>CI URLs / dashboard checks"]
    D --> E["OpenSpec archive<br/>baseline updated"]

    B -.does not replace.-> A
    D -.feeds back.-> A
```

---

## 二、把单次发布装进 Change：`proposal`、`design` 与 `tasks`

以 BuildFlow 上线 `add-task-csv-export` 为例：

### 1. `proposal.md` 与 `design.md` 锁死发布边界与量化回滚阈值

- **`proposal.md` 的 `## Impact` & `## Out of Scope`**：显式声明是否涉及数据库 migration、新基础设施与发布验证账号，防止普通发版夹带基础设施改动。
- **`design.md` 增加发布三段**：

```markdown
## Rollout Plan
- Deploy backend and frontend in the same release; no feature flag needed (staff-only button).

## Verification
- Run staging smoke test before production; export filtered tasks with a staff test account.
- Monitor export endpoint error rate and p95 latency for 30 minutes after deploy.

## Rollback
- If export error rate > 1% for 10 minutes or p95 latency > 5s, roll back the release.
- If CSV content is wrong but endpoint is healthy, hide frontend button while investigating.
```

### 2. `tasks.md`：内联命令化 `verify:` + 归档项归入 `## Workflow follow-up`

```markdown
# Tasks

## 1. Implementation & Pre-deploy checks
- [x] 1.1 Backend/frontend implementation & auth guards — verify: unit and integration tests exit 0
- [x] 1.2 CSV injection sanitization & schema diff check — verify: formula-escape test passes and migration diff is empty

## 2. Staging verification
- [ ] 2.1 Deploy target build to staging — verify: release dashboard reports target build healthy
- [ ] 2.2 Run `scripts/smoke/export-tasks.sh staging` — verify: exits 0 and downloads valid filtered CSV
- [ ] 2.3 Check staging logs for export errors — verify: zero new export errors in deploy window

## 3. Production rollout & archive readiness
- [ ] 3.1 Deploy to production and run `scripts/smoke/export-tasks.sh production` — verify: exits 0 with valid CSV
- [ ] 3.2 Observe error rate & p95 latency (< 5s) for 30 min — verify: alerts stay clear and Sentry shows no regression
- [ ] 3.3 Record release URL, smoke run, and rollback status in summary — verify: links accessible to reviewers

## Workflow follow-up
- Archive the change after production verification passes and review requirements are satisfied
- Verify the archived directory and updated `openspec/specs/` baseline on `main`
```

> **为什么“归档”绝不能写成 `- [ ]` checkbox？** 进度解析器逐行扫全部 `- [ ]`/`- [x]` 不看段落标题。写成 `- [ ]` 会让归档前进度永远差一条；未勾即移入 `archive/` 更会被 `openspec validate --archived` 直接判红灯。归档动作与归档后清理临时开关等事项一律列进末尾 **`## Workflow follow-up`** 普通 `- ` 列表。

---

## 三、团队级双闭环：`lifecycle:` 发布检查点 + CI 硬门禁

![DevOps 生命周期检查点与 CI 硬门禁双闭环](figures/31-lifecycle-and-ci-pipeline.svg)

### 1. 协作态软检查点：BuildFlow 发布 `lifecycle:` 编排示例

把跨 change 反复出现的发布核对沉淀到 `openspec/config.yaml`（`suggest`/`auto` 语义、fail-closed 校验与宿主 Hooks 横评详见 [22 · 工作流钩子与扩展注入](22-定制-工作流钩子与扩展注入.md)）：

```yaml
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
      description: 实施全部勾选后，核对迁移回滚方案、定向测试与 staging 冒烟命令
      instructions: |
        核查：1) 数据迁移是否含回滚方案；2) 定向单测/集成测试通过；3) tasks.md 已写明 staging 冒烟命令。
    prod-observation-gate:
      title: 线上冒烟与观察窗口确认
      description: 归档前向发布负责人确认 staging/production 冒烟与 30 分钟观察窗无异常
      instructions: |
        确认 staging 与 production 冒烟脚本退出 0 且观察窗无告警回归后，再继续合并主 spec 与归档。
    prod-rollout-guard:
      title: 生产灰度前门禁复核（自定义编排器按需拉取）
      description: 供发布技能或编排器通过 `openspec lifecycle actions --at custom.prod-rollout.before --json` 读取
      instructions: |
        确认 design.md 已写明量化回滚阈值、降级路径与值班人，且告警面板处于健康态。
  triggers:
    - on: change.apply.completed
      action: pre-release-check
      mode: auto
    - on: change.archive.before
      action: prod-observation-gate
      mode: suggest
    - on: custom.prod-rollout.before
      action: prod-rollout-guard
      mode: suggest
```

记住核心分工：OpenSpec CLI 只解析校验、绝不执行外部部署脚本，且终端 `openspec archive`（维护模式）不消费 `lifecycle:`；真正不可绕过的合入与发布门禁交给下面的 CI 硬门禁。

### 2. CI/CD 硬门禁：独立二进制 + 两条必须拆开的校验命令

#### 安装无需 Node.js 的独立二进制（钉死版本并自动核对 `SHA256SUMS`）

```bash
curl -fsSL https://openspec.dev/cli/install.sh | OPENSPEC_VERSION=v2.4.2 sh
export PATH="$HOME/.local/bin:$PATH"
# 注：Alpine Linux (musl) 需先执行 apk add --no-cache libstdc++ libgcc
```

#### 两条核心 CI 校验命令（切勿把 `--archived` 与 `--all` 拼在同一条命令！）

> **两条 CI 隐蔽坑警告**：
> 1. **切勿混用 `--archived` 与 `--all`**：带 `--report` 时同时传会直接报错（`invalid_validation_report_request`）；**不带 `--report` 时，`--archived` 会抢先短路返回并静默跳过 `--all` 对活跃 changes、主 specs 与 `lifecycle:` 的全部校验（退出码仍可能为 `0`）！**
> 2. **`--archived` 在非 OpenSpec 目录会静默退出 `0`**：`--all`/`--changes`/`--specs` 在项目外会报 `no_openspec_root` 退出 `1`，但 `--archived` 允许隐式 root，若 CI 工作目录配错会输出 `No archived changes found.` 并返回 **`0`**——务必把门禁 1 放在门禁 2 之前兜底。

```bash
# 门禁 1：覆盖 config.yaml 语法、lifecycle: 严格结构、全部活跃 changes 与主 specs（仅 --all 校验 lifecycle:！）
openspec validate --all --strict --report findings --json

# 门禁 2：巡检 changes/archive/，捕获已归档却存在未勾选 - [ ] 任务的半成品
openspec validate --archived --report findings --json
```

#### 无头 CI 环境变量与 GitHub Actions 模板

| 环境变量 | 作用与取值细节 |
|---|---|
| `CI=true` | 关闭交互提示、spinner、遥测、后台更新检查与首次补全提示（⚠️ 交互判定只看环境变量是否存在，**`CI=false` / `CI=0` / `CI=""` 同样会关闭交互提示**，恢复交互须 `unset CI`） |
| `OPEN_SPEC_INTERACTIVE=0` | 显式禁用交互提示（**注意前缀带下划线 `OPEN_SPEC_`**） |
| `OPENSPEC_TELEMETRY=0` / `DO_NOT_TRACK=1` | 禁用匿名遥测（`DO_NOT_TRACK` 除空值与 `0/false/no/off` 外任一值均生效） |
| `OPENSPEC_NO_UPDATE_CHECK=1` | 彻底禁用版本检查（含显式 `version --check`；**存在即生效**，设为 `0`/`false` 仍会禁用，须 `unset` 恢复） |
| `OPENSPEC_CONCURRENCY` | 覆盖 `validate` 批量校验并发数（默认 `6`，也可传 `--concurrency <n>`） |
| `OPENSPEC_NO_COMPLETIONS=1` / `OPENSPEC_NO_ANIMATION=1` / `NO_COLOR=1` | 保持 CI 日志干净无动画与 ANSI 颜色（`OPENSPEC_NO_ANIMATION` 同样为存在即生效） |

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
      - name: Validate config, lifecycle, active changes, and main specs
        run: openspec validate --all --strict --report findings --json
      - name: Audit archived changes for unchecked tasks
        run: openspec validate --archived --report findings --json
```

*(定时巡检 CI 固定版本是否落后时，可单独取消 `OPENSPEC_NO_UPDATE_CHECK` 运行 `openspec version --check --json`；审阅与校验硬软边界详见 [33 · 治理与防漂移](33-治理-硬软能力边界与长期防漂移.md)。)*

---

## 四、独立开 Change 判据、失败处置与踩坑表

- **何时单独为部署开 change**：普通发版跟原 feature change 即可；**高风险数据库 migration、基础设施改造、多阶段灰度或复杂回滚**值得独立开 change（跨仓多服务联动配合 Store `references:`，见 [32](32-规模化-多仓协作-store-presets-与并行-checkout.md)）。
- **高风险发布追加项**（直接拼入上述 `tasks.md`）：
  ```markdown
  ## High-risk rollout additions
  - [ ] Run migration dry-run on staging snapshot & verify rollback script — verify: schema diff matches design
  - [ ] Ramp canary (10% → 50% → 100%) with alert guard — verify: error rate & p95 latency stay within thresholds
  - [ ] Verify feature-flag kill switch in staging — verify: disabling flag hides entry point cleanly
  ```
  观察期后清理临时开关放入 `## Workflow follow-up` 另开清理 change。
- **部署失败怎么处理**：CI/staging 失败则不勾任务直接修复；production 回滚则记录回滚结论并**保持 change 为 active**——失败与回滚本身就是待消化的工程事实，切勿绕过 OpenSpec 提前归档。

| 常见踩坑 | 后果 | 正确做法 |
|---|---|---|
| **把归档写成 `- [ ] Archive change`** | 归档前卡未完成，归档后 `validate --archived` 报错 | 归档与归档后事项放 `## Workflow follow-up` 普通 `- ` 列表 |
| **CI 只跑 `--changes` 不跑 `--all`** | 漏检损坏的 `lifecycle:` 块，混进主干才爆 `lifecycleError` | CI 主门禁固定跑 `validate --all --strict` + `validate --archived` |
| **代码刚合并不等线上冒烟就 archive** | 冒烟失败要改方案时 change 已封存进 `archive/` | 需线上验证的变更，等冒烟与观察窗通过再归档 |
| **回滚阈值留在聊天群里** | 线上抖动时临场争吵、复盘无据 | 上线前在 `design.md` 写明量化回滚触发条件与降级路径 |

---

## 压缩结论

1. **OpenSpec 管发布契约与证据，CI/CD 管执行与硬门禁**，两者互补互不替代。
2. **归档前验证写 `- [ ]`（内联 `verify:`），归档及后续清理放 `## Workflow follow-up` 普通列表**，防止触发 `validate --archived` 红灯。
3. **跨 change 发布检查点写进 `lifecycle:`（软引导）**，具体契约遵从 [22](22-定制-工作流钩子与扩展注入.md)；**PR 硬红线交 CI 独立二进制**，必跑 `validate --all --strict` 与 `validate --archived`。
4. **线上验证通过或回滚结论明确后再 archive**：部署失败不是流程失败，保持 change 活跃并把教训回写规划。
