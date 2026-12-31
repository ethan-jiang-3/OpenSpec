#!/usr/bin/env python3
"""复跑 `doc-assertions.md` 里的 8 条断言。

用法（在仓库任意位置都可）：
    python3 _digested/_coverage/check-assertions.py

退出码：0 = 全部通过；1 = 有异常（逐条打印前几条）。

设计上刻意**不依赖第三方库**，只用 git 与标准库，保证在任何 checkout 上都能跑。
"""
from __future__ import annotations

import pathlib
import re
import subprocess
import sys
import xml.etree.ElementTree as ET

ROOT = pathlib.Path(__file__).resolve().parents[2]
DIRS = ['_digested', '_faq_on_digested', '_openspec_handbook']

# #1 的合法例外：metadata.references 的 SHA-256 前缀，以及台账里故意保留的历史笔误。
KNOWN_NON_COMMIT = {
    'eac6a9f83d3b', 'e3c17f7c3bc4', '0d38a532e6f8', 'ca4737a31c3c',  # metadata.references 哈希
    '4855701395ca', 'e49c6c064d54', '8d7133c6fe3a', 'b6ce419c4a62',
    'a5b313975c28', '3205fb803703', '1a73ae295515', '43aa10857a1d',
    '6e62b5d5', 'db560a63', 'f2812f62', 'e7a951d',                    # 「历史修复记录」里的错误值
}


def git(*args: str) -> subprocess.CompletedProcess:
    return subprocess.run(['git', *args], cwd=ROOT, capture_output=True, text=True)


def strip_fences(text: str) -> str:
    return re.sub(r'```.*?```', '', text, flags=re.S)


def slug(heading: str) -> str:
    s = heading.strip().lower()
    s = re.sub(r'[^\w\s\u4e00-\u9fff-]', '', s)
    return re.sub(r'\s+', '-', s).strip('-')


def main() -> int:
    md_files = sorted(f for d in DIRS for f in (ROOT / d).rglob('*.md'))
    texts = {f: strip_fences(f.read_text(encoding='utf-8')) for f in md_files}
    problems: list[str] = []
    print(f'文件数: {len(md_files)} markdown')

    # ---- #1 commit sha ----
    shas = set()
    for text in texts.values():
        for m in re.finditer(r'`([0-9a-f]{7,40})`', text):
            s = m.group(1)
            if len(s) in (7, 8, 12, 40) and s not in KNOWN_NON_COMMIT:
                shas.add(s)
    def is_valid_git_ref(sha: str) -> bool:
        obj_type = git('cat-file', '-t', sha).stdout.strip()
        if obj_type == 'commit':
            return True
        if obj_type == 'tag':
            return git('cat-file', '-t', f'{sha}^{{commit}}').stdout.strip() == 'commit'
        return False

    bad = [s for s in shas if not is_valid_git_ref(s)]
    print(f'#1 sha: {len(shas)} 唯一值, 无效对象 {len(bad)}')
    problems += [f'#1 {s}' for s in bad[:10]]

    # ---- #2 sha ↔ PR ----
    pairs = set()
    for text in texts.values():
        for m in re.finditer(r'`([0-9a-f]{7,40})`\s*[（(]\s*#(\d+)', text):
            if m.group(1) not in KNOWN_NON_COMMIT:
                pairs.add((m.group(1), m.group(2)))
    bad2 = [p for p in pairs if f'#{p[1]}' not in git('log', '-1', '--format=%s%n%b', p[0]).stdout]
    print(f'#2 sha↔PR: {len(pairs)} 组, 不符 {len(bad2)}')
    problems += [f'#2 {s} #{p}' for s, p in bad2[:10]]

    # ---- #3 版本归因 ----
    vers = set()
    for text in texts.values():
        for m in re.finditer(r'`([0-9a-f]{7,40})`\s*[（(]\s*(v\d+\.\d+\.\d+)', text):
            if m.group(1) not in KNOWN_NON_COMMIT:
                vers.add((m.group(1), m.group(2)))
    bad3 = []
    for s, claimed in sorted(vers):
        tags = [t for t in git('tag', '--contains', s).stdout.split()
                if re.fullmatch(r'v\d+\.\d+\.\d+', t)]
        smallest = min(tags, key=lambda t: tuple(int(x) for x in t[1:].split('.'))) if tags else 'none'
        if smallest != claimed:
            bad3.append((s, claimed, smallest))
    print(f'#3 版本归因: {len(vers)} 处, 不符 {len(bad3)}')
    problems += [f'#3 {s} 声称 {c} 实为 {r}' for s, c, r in bad3[:10]]

    # ---- #4 行号锚点 ----
    anchors = set()
    for text in texts.values():
        for m in re.finditer(r'`((?:src|schemas|scripts|test)/[^`\s]+?):(\d+)`', text):
            anchors.add((m.group(1), int(m.group(2))))
    bad4 = []
    for path, n in sorted(anchors):
        p = ROOT / path
        if not p.exists():
            bad4.append((path, n, '文件不存在'))
        elif n < 1 or n > len(p.read_text(encoding='utf-8', errors='replace').splitlines()):
            bad4.append((path, n, '越界'))
    print(f'#4 行号锚点: {len(anchors)} 处, 越界 {len(bad4)}')
    problems += [f'#4 {p}:{n} {why}' for p, n, why in bad4[:10]]

    # ---- #5 / #6 链接与锚点 ----
    heading_cache: dict[pathlib.Path, set[str]] = {}

    def headings(p: pathlib.Path) -> set[str]:
        if p not in heading_cache:
            heading_cache[p] = {
                slug(line.lstrip('#').strip())
                for line in p.read_text(encoding='utf-8').splitlines()
                if line.startswith('#')
            }
        return heading_cache[p]

    link_total = bad5 = frag_total = bad6 = 0
    for f, text in texts.items():
        for m in re.finditer(r'\]\(([^)\s]+?\.md)(?:#([^)\s]+))?\)', text):
            target, frag = m.group(1), m.group(2)
            if target.startswith(('http://', 'https://', 'mailto:')):
                continue
            link_total += 1
            p = (f.parent / target).resolve()
            if not p.exists():
                bad5 += 1
                problems.append(f'#5 {f.relative_to(ROOT)} -> {target}')
                continue
            if frag:
                frag_total += 1
                if slug(frag) not in headings(p):
                    bad6 += 1
                    problems.append(f'#6 {f.relative_to(ROOT)} -> {target}#{frag}')
    print(f'#5 相对链接: {link_total} 条, 失效 {bad5}')
    print(f'#6 锚点: {frag_total} 个, 失效 {bad6}')

    # ---- #7 围栏与 SVG ----
    fence_bad = []
    for f in md_files:
        lines = f.read_text(encoding='utf-8').splitlines()
        opens = sum(1 for line in lines if line.startswith('```'))
        if opens % 2:
            fence_bad.append(f)
    svgs = sorted(s for d in DIRS for s in (ROOT / d).rglob('*.svg'))
    svg_bad = []
    for s in svgs:
        try:
            ET.parse(s)
        except ET.ParseError as exc:
            svg_bad.append((s, exc))
    print(f'#7 围栏: {len(md_files)} 文件, 不配平 {len(fence_bad)}; '
          f'SVG {len(svgs)} 个, 解析失败 {len(svg_bad)}')
    problems += [f'#7 围栏 {f.relative_to(ROOT)}' for f in fence_bad[:10]]
    problems += [f'#7 SVG {s.relative_to(ROOT)}' for s, _ in svg_bad[:10]]

    # ---- #8 跨目录隔离（三套独立消化资料互不依赖） ----
    # 规则 A：任意 Markdown 的相对链接或图片嵌入均不得跨入另外两个资料目录（含历史目录）。
    # 规则 B：各资料目录正文（.md / .svg，排除历史维护目录 _digested/_change_log 与 _digested/_coverage）
    #         不得出现另外两个目录的名称（_digested / _faq_on_digested / _openspec_handbook）。
    iso_link_bad: list[str] = []
    iso_mention_bad: list[str] = []
    dir_name_re = re.compile(r'(_openspec_handbook|_faq_on_digested|_digested)')
    md_target_re = re.compile(r'\]\(([^)\s]+?)(?:#[^)\s]+)?\)')
    iso_exclude_prefixes = ('_digested/_change_log/', '_digested/_coverage/')

    def top_dir(p: pathlib.Path) -> str:
        return p.relative_to(ROOT).parts[0]

    for f, text in texts.items():
        src_top = top_dir(f)
        for m in md_target_re.finditer(text):
            target = m.group(1)
            if target.startswith(('http://', 'https://', 'mailto:', '#')):
                continue
            resolved = (f.parent / target).resolve()
            try:
                tgt_top = resolved.relative_to(ROOT).parts[0]
            except (ValueError, IndexError):
                continue
            if tgt_top in DIRS and tgt_top != src_top:
                iso_link_bad.append(f'{f.relative_to(ROOT)} -> {target}')

    for f in [*md_files, *svgs]:
        rel = f.relative_to(ROOT).as_posix()
        if rel.startswith(iso_exclude_prefixes):
            continue
        src_top = top_dir(f)
        raw = f.read_text(encoding='utf-8')
        # 先剔除自身目录名，避免 _faq_on_digested 误命中 _digested
        cleaned = raw.replace(src_top, '')
        found = sorted({m.group(1) for m in dir_name_re.finditer(cleaned) if m.group(1) != src_top})
        if found:
            iso_mention_bad.append(f'{rel} 提及 {", ".join(found)}')

    print(f'#8 跨目录隔离: 跨目录链接/嵌图 {len(iso_link_bad)} 处, 正文跨目录引用 {len(iso_mention_bad)} 处')
    problems += [f'#8 跨目录链接 {x}' for x in iso_link_bad[:10]]
    problems += [f'#8 跨目录引用 {x}' for x in iso_mention_bad[:10]]

    print()
    if problems:
        print(f'异常 {len(problems)} 条:')
        for p in problems:
            print('  ', p)
        return 1
    print('8 条断言全部通过')
    return 0


if __name__ == '__main__':
    sys.exit(main())
