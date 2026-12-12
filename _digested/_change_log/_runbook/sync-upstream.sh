#!/usr/bin/env bash
#
# sync-upstream.sh —— 把上游 tag 的代码树"盖"到 ethan 分支，并验证超集不变量
#
# 为什么可以这么简单
#   ethan = 上游 tag 的完整文件树 ∪ 我们独有的 4 个路径，两个集合不相交，
#   且上游从不碰这 4 个路径。所以"同步"= 把上游那部分替换成目标 tag 的版本，
#   我们那部分原地不动。squash 天然只覆盖上游存在的路径，因此第 2 步是空操作。
#
# 我们独有的路径（绝不允许被上游覆盖）
#   _digested/  _faq_on_digested/  _openspec_handbook/  CONTEXT.md
#
# 注意：openspec/、docs-lab/、docs/、skills/ 看起来像我们的资料，其实是上游的，
#       必须逐字节覆盖。判定标准只有一个：目标 tag 的树里有没有这个路径。
#
# 用法
#   ./sync-upstream.sh v2.5.0                  # 计划模式：只报告会发生什么
#   ./sync-upstream.sh v2.5.0 --apply          # 执行 squash 覆盖 + 三轮验收
#   ./sync-upstream.sh v2.5.0 --apply --gate   # 再跑 install/build/test
#   ./sync-upstream.sh v2.5.0 --apply --gate --commit
#   ./sync-upstream.sh --from v2.4.0 v2.5.0    # 手工指定起点（默认自动探测）
#   ./sync-upstream.sh v2.4.0 --check          # 只验证当前不变量，什么都不改
#
set -uo pipefail
cd "$(git rev-parse --show-toplevel 2>/dev/null)" || { echo "错误: 不在 git 仓库内" >&2; exit 2; }

# ─────────────────────────── 参数 ───────────────────────────
TAG=""; FROM=""; APPLY=0; GATE=0; COMMIT=0; CHECKONLY=0; ANY_BRANCH=0
while [ $# -gt 0 ]; do
  case "$1" in
    --apply)   APPLY=1 ;;
    --gate)    GATE=1 ;;
    --commit)  COMMIT=1 ;;
    --check)   CHECKONLY=1 ;;
    --any-branch) ANY_BRANCH=1 ;;
    --from)
      if [ $# -lt 2 ] || [ "${2#-}" != "$2" ]; then echo "错误: --from 需要 tag" >&2; exit 2; fi
      FROM="$2"; shift ;;
    -h|--help) sed -n '2,27p' "$0"; exit 0 ;;
    -*)        echo "未知参数: $1" >&2; exit 2 ;;
    *)         if [ -n "${TAG}" ]; then echo "错误: 只能指定一个目标 tag" >&2; exit 2; fi; TAG="$1" ;;
  esac
  shift
done
[ -z "${TAG}" ] && { echo "用法: $0 <tag> [--apply] [--gate] [--commit] [--check] [--from <tag>]" >&2; exit 2; }

# ─────────────────────────── 输出 ───────────────────────────
if [ -t 1 ]; then
  B=$'\033[1m'; DIM=$'\033[2m'; R=$'\033[31m'; G=$'\033[32m'; Y=$'\033[33m'; N=$'\033[0m'
else B=""; DIM=""; R=""; G=""; Y=""; N=""; fi
hdr()  { echo ""; echo "${B}════ $* ════${N}"; }
ok()   { echo "  ${G}✓${N} $*"; }
warn() { echo "  ${Y}!${N} $*"; }
err()  { echo "  ${R}✗${N} $*"; }
info() { echo "  ${DIM}·${N} $*"; }
die()  { err "$*"; exit 1; }

# ─────────────────────────── 不变量 ───────────────────────────
# 我们的命名空间。任何一次同步都必须零改动地穿过它们。
OUR_PATTERN='^(_digested/|_faq_on_digested/|_openspec_handbook/|CONTEXT\.md$)'
EXCLUDES=(
  ':(exclude)_digested'
  ':(exclude)_faq_on_digested'
  ':(exclude)_openspec_handbook'
  ':(exclude)CONTEXT.md'
)
# 中文路径必须关掉转义，否则逐行比对会被引号骗过去
GIT=(git -c core.quotepath=false)

hdr "sync-upstream：${TAG}"

# ─────────────────────────── 前置检查 ───────────────────────────
BRANCH=$(git rev-parse --abbrev-ref HEAD)
if [ "${ANY_BRANCH}" != 1 ] && [ "${BRANCH}" != "ethan" ]; then
  die "当前分支是 ${BRANCH}，不是 ethan。阅读消化分支专用，先切回去（演练时可用 --any-branch）。"
fi

if [ -n "$(git status --porcelain)" ]; then
  err "工作区不干净，先提交或 stash："
  git status --short | sed 's/^/      /'
  exit 1
fi
ok "前置：分支 ethan、工作区干净"

git rev-parse --verify --quiet "refs/tags/${TAG}" >/dev/null || {
  info "本地没有 ${TAG}，尝试 fetch"
  git fetch upstream --tags --quiet || die "fetch upstream 失败"
  git rev-parse --verify --quiet "refs/tags/${TAG}" >/dev/null || die "上游没有 ${TAG} 这个 tag"
}
TAG_SHA=$(git rev-parse --short "${TAG}")
ok "目标 tag: ${TAG} (${TAG_SHA}, $(git log -1 --format=%cs "${TAG}"))"

# 命名空间不被侵占：目标 tag 里不能出现我们的路径
INVADED=$("${GIT[@]}" ls-tree -r --name-only "${TAG}" | grep -E "$OUR_PATTERN" | head -5)
if [ -n "$INVADED" ]; then
  err "目标 tag 里出现了我们的路径，超集假设不成立，拒绝执行："
  printf '%s\n' "$INVADED" | sed 's/^/      /'
  exit 1
fi
ok "上游未侵入我们的命名空间"

# ─────────────────────────── 起点探测 ───────────────────────────
if [ -z "${FROM}" ]; then
  while IFS= read -r t; do

    if git diff --quiet "$t" HEAD -- . "${EXCLUDES[@]}" 2>/dev/null; then FROM="$t"; break; fi
  done < <(git tag --list 'v*' --sort=-creatordate | head -25)
fi
[ -z "${FROM}" ] && die "探测不到当前基线 tag，用 --from <tag> 手工指定"

FROM_SHA=$(git rev-parse --short "${FROM}")
COMMITS=$(git rev-list --count "${FROM}..${TAG}")
STAT=$("${GIT[@]}" diff --shortstat "${FROM}" "${TAG}" -- . "${EXCLUDES[@]}")
info "起点: ${FROM} (${FROM_SHA})  →  ${TAG} (${TAG_SHA})"
echo "  提交数: ${COMMITS}    上游改动: ${STAT:-0 files}"

# ─────────────────────────── 不变量检查 ───────────────────────────
# 一律比 index：--apply 未提交时 index 就是"待落地的结果"，--check 且工作区干净时 index==HEAD。
check_invariants() {
  local rc=0 md drift del
  md=$("${GIT[@]}" diff --cached --diff-filter=MD --name-only "${TAG}" -- . "${EXCLUDES[@]}")
  if [ -n "$md" ]; then
    err "上游路径与 ${TAG} 存在 M/D 差异："; printf '%s\n' "$md" | head -10 | sed 's/^/      /'; rc=1
  else ok "上游路径逐字节等于 ${TAG}（M/D 为空）"; fi

  drift=$("${GIT[@]}" diff --cached --name-only "${TAG}" | grep -vE "$OUR_PATTERN" || true)
  if [ -n "$drift" ]; then
    err "存在非资料路径漂移："; printf '%s\n' "$drift" | head -10 | sed 's/^/      /'; rc=1
  else ok "非资料路径无漂移"; fi

  del=$("${GIT[@]}" diff --cached --diff-filter=D --name-only "${TAG}" | wc -l | tr -d ' ')
  if [ "${del}" = 0 ]; then ok "无遗漏文件（${TAG} 有而我们没有的为 0）"
  else err "${del} 个文件在 ${TAG} 里但我们缺"; rc=1; fi
  return $rc
}

if [ "$CHECKONLY" = 1 ]; then
  hdr "只验证不变量"
  check_invariants && { echo ""; ok "全部通过"; exit 0; } || exit 1
fi

if [ "${FROM}" = "${TAG}" ]; then
  ok "已经在 ${TAG} 上，无需同步"
  check_invariants || exit 1
  exit 0
fi

# ─────────────────────────── 行为面报告（第 3 步的输入）───────────────────────────
report_surface() {
  local from="$1" to="$2" files n
  hdr "上游改了什么（第 3 步：判断我们的资料哪里过时）"
  files=$("${GIT[@]}" diff --name-only "$from" "$to" -- . "${EXCLUDES[@]}")
  n=$(printf '%s\n' "$files" | grep -c . || true)
  if [ "$n" = 0 ]; then info "无行为面改动"; return 0; fi

  printf '%s\n' "$files" \
    | awk -F/ '{ if ($1=="skills") print "skills（投递面）"; else if ($1=="docs-lab") print "docs-lab（上游文档，可能需镜像）"; else print $1 }' \
    | sort | uniq -c | sort -rn | sed 's/^/    /'

  printf '%s\n' "$files" | grep -q '^skills/' && warn "技能文本变了 → _digested/workflows 与手册的 agent 协议章要复审"
  printf '%s\n' "$files" | grep -qE '^src/core/(presets|store)/' && warn "核心子系统变了 → _digested 对应专题要复审或新开"
  printf '%s\n' "$files" | grep -qE '^openspec/specs/' && warn "上游主 spec 变了 → _coverage/specs-coverage.md 要更新计数与映射"
  printf '%s\n' "$files" | grep -q '^docs-lab/reference/cli.md' && warn "CLI 参考变了 → spec_cli/ 的命令 IO 矩阵要复审"
  return 0
}

if [ "$APPLY" != 1 ]; then
  report_surface "${FROM}" "${TAG}"
  echo ""
  info "计划模式：什么都没改。确认后加 --apply"
  exit 0
fi

# ─────────────────────────── 执行 ───────────────────────────
hdr "执行 squash 覆盖"
MERGE_LOG=/tmp/sync-upstream-merge.log
if git merge --squash "${TAG}" >"$MERGE_LOG" 2>&1; then
  info "无冲突"
else
  CONFLICTS=$("${GIT[@]}" diff --name-only --diff-filter=U)
  [ -z "$CONFLICTS" ] && { cat "$MERGE_LOG"; die "merge 失败但无冲突文件，见上方输出"; }
  N_CONFLICTS=$(printf '%s\n' "$CONFLICTS" | grep -c . || true)

  OURS_HIT=$(printf '%s\n' "$CONFLICTS" | grep -E "$OUR_PATTERN" || true)
  if [ -n "$OURS_HIT" ]; then
    err "冲突落在我们的命名空间，拒绝自动解决："
    printf '%s\n' "$OURS_HIT" | sed 's/^/      /'
    exit 1
  fi

  printf '%s\n' "$CONFLICTS" | while IFS= read -r f; do
    [ -n "$f" ] && git checkout "${TAG}" -- "$f"
  done
  ok "${N_CONFLICTS} 处冲突全部取 ${TAG} 版本（merge base 过老所致，属预期）"
fi

# 残余漂移：两侧都改过的文件可能留下非冲突差异，一律以 tag 为准
RESIDUAL=$("${GIT[@]}" diff --name-only --diff-filter=MD "${TAG}" -- . "${EXCLUDES[@]}")
if [ -n "$RESIDUAL" ]; then
  printf '%s\n' "$RESIDUAL" | while IFS= read -r f; do
    [ -n "$f" ] && git checkout "${TAG}" -- "$f"
  done
  ok "$(printf '%s\n' "$RESIDUAL" | grep -c . || true) 处残余漂移已按 ${TAG} 修正"
fi

# 上游删掉但我们还留着的文件（按构造不可能落在我们的路径上，仍断言一次）
EXTRA=$(comm -23 \
  <("${GIT[@]}" ls-files -- . "${EXCLUDES[@]}" | LC_ALL=C sort) \
  <("${GIT[@]}" ls-tree -r --name-only "${TAG}" | LC_ALL=C sort))
if [ -n "$EXTRA" ]; then
  OURS_HIT=$(printf '%s\n' "$EXTRA" | grep -E "$OUR_PATTERN" || true)
  [ -n "$OURS_HIT" ] && { err "内部错误：我们的文件被判为多余，已中止："; printf '%s\n' "$OURS_HIT" | sed 's/^/      /'; exit 1; }
  printf '%s\n' "$EXTRA" | while IFS= read -r f; do
    [ -n "$f" ] && git rm -q -- "$f"
  done
  ok "$(printf '%s\n' "$EXTRA" | grep -c . || true) 个上游已删的文件已移除"
fi

# ─────────────────────────── 验收 ───────────────────────────
hdr "验收"
FAIL=0
check_invariants || FAIL=1

STAGED_OURS=$("${GIT[@]}" diff --cached --name-only | grep -E "$OUR_PATTERN" || true)
if [ -n "$STAGED_OURS" ]; then
  err "暂存区里出现我们的文件，拒绝提交："; printf '%s\n' "$STAGED_OURS" | sed 's/^/      /'; FAIL=1
else ok "暂存区未触碰我们的任何文件"; fi

[ "$FAIL" = 1 ] && die "验收未通过，改动留在暂存区供排查（git reset --hard 可放弃）"
info "暂存统计: $(git diff --cached --shortstat)"

# ─────────────────────────── 门禁 ───────────────────────────
if [ "$GATE" = 1 ]; then
  hdr "门禁"
  STORE="$PWD/.pnpm-store/v10"
  if [ -d "${STORE}" ]; then
    CI=true pnpm install --frozen-lockfile --store-dir "${STORE}" >/tmp/sync-install.log 2>&1 \
      && ok "install --frozen-lockfile" || die "install 失败，见 /tmp/sync-install.log"
  else
    pnpm install --frozen-lockfile >/tmp/sync-install.log 2>&1 \
      && ok "install --frozen-lockfile" || die "install 失败，见 /tmp/sync-install.log"
  fi
  pnpm build >/tmp/sync-build.log 2>&1 && ok "build" || die "build 失败，见 /tmp/sync-build.log"
  pnpm test >/tmp/sync-test.log 2>&1 \
    && ok "test：$(grep -E '^ *Tests ' /tmp/sync-test.log | tail -1 | sed 's/^ *//')" \
    || die "test 失败，见 /tmp/sync-test.log"
  ok "CLI 版本: $(node bin/openspec.js --version 2>/dev/null || echo '?')"
fi

# ─────────────────────────── 提交 ───────────────────────────
report_surface "${FROM}" "${TAG}"

if [ "$COMMIT" = 1 ]; then
  hdr "提交"
  if [ -z "$(git diff --cached --name-only)" ]; then
    info "无改动，不提交"
  else
    git commit -q -m "chore: sync upstream ${TAG}" \
      -m "Upstream range: ${FROM} (${FROM_SHA}) -> ${TAG} (${TAG_SHA}), ${COMMITS} commits." \
      && ok "chore: sync upstream ${TAG}（$(git rev-parse --short HEAD)）"
  fi
else
  echo ""
  info "已暂存，未提交。确认后：git commit -m \"chore: sync upstream ${TAG}\""
fi

echo ""
echo "  ${DIM}下一步（第 3 步，唯一需要读的部分）：按上面的清单判断三套资料哪里过时，写 _change_log 记录与 _plan。${N}"
exit 0
