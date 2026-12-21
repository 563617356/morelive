# -*- coding: utf-8 -*-
"""轻量静态检查：括号/引号配平、常见笔误、文件清点。Windows 上无法编译 Swift，用来兜底。"""
import os, re, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, 'MGLiveLite')
problems = []
files = []
for base, _, names in os.walk(SRC):
    for n in names:
        if n.endswith('.swift'):
            files.append(os.path.join(base, n))

for path in sorted(files):
    text = open(path, encoding='utf-8').read()
    # 去掉字符串与注释后配平（先去掉字符串，避免 "https://..." 里的 // 被当成注释截断）
    stripped = re.sub(r'"(?:\\.|[^"\\])*"', '""', text)
    stripped = re.sub(r'/\*.*?\*/', '', stripped, flags=re.S)
    stripped = re.sub(r'//.*', '', stripped)
    for a, b, label in [('{', '}', 'curly'), ('(', ')', 'paren'), ('[', ']', 'bracket')]:
        if stripped.count(a) != stripped.count(b):
            problems.append(f'{os.path.relpath(path, ROOT)}: {label} unbalanced {a}={stripped.count(a)} {b}={stripped.count(b)}')
    # 常见笔误
    for bad in ['&&&', '|||', 'TODO', 'FIXME', '<<<<<<<']:
        if bad in text:
            problems.append(f'{os.path.relpath(path, ROOT)}: contains {bad}')
    # 变量在字符串外使用未导入？仅打印关键统计
print(f'swift files: {len(files)}')
for p in sorted(files):
    print('  ', os.path.relpath(p, ROOT), len(open(p, encoding='utf-8').read().splitlines()), 'lines')
print('problems:', len(problems))
for p in problems:
    print('  !', p)
sys.exit(1 if problems else 0)
