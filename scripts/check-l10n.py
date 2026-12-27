#!/usr/bin/env python3
"""检查 L("…") 用到的中文文案是否都在英文词典里（避免英文界面露出中文）。"""
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
LOC = ROOT / "Sources/WattMeterUI/Localization.swift"

text = LOC.read_text(encoding="utf-8")
start = text.index("static let english: [String: String] = [")
end = text.index("]\n}", start)
block = text[start:end]
keys = re.findall(r'^\s*"((?:[^"\\]|\\.)*)"\s*:', block, re.M)
key_set = set(keys)

# 动态拼接的文案（来自枚举 / 数据模型），词典里已有，作为已知项
dynamic = set(re.findall(r'"((?:[^"\\]|\\.)*)"\s*:', text))

used = {}
for path in sorted(ROOT.glob("Sources/**/*.swift")):
    if path == LOC:
        continue
    for lineno, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        for m in re.finditer(r'L\("((?:[^"\\]|\\.)*)"\)', line):
            used.setdefault(m.group(1), []).append(f"{path.relative_to(ROOT)}:{lineno}")

missing = {k: v for k, v in used.items() if k not in key_set}
duplicates = sorted({k for k in keys if keys.count(k) > 1})

print(f"词典条目: {len(keys)}（去重 {len(key_set)}）  L() 调用文案: {len(used)}")
if duplicates:
    print("重复 key:", ", ".join(duplicates))
if missing:
    print("缺失翻译:")
    for k, locs in missing.items():
        print(f"  - {k!r}  ({', '.join(locs[:3])})")
    sys.exit(1)
if duplicates:
    sys.exit(1)
print("OK：所有 L() 文案都有英文翻译，无重复 key")
