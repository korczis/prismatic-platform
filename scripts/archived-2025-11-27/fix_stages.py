#!/usr/bin/env python3
import re
import sys
from pathlib import Path

# Find all .ex files in ops directories
ops_dir = Path("apps/prismatic_web/lib/prismatic_web/ops")
files = list(ops_dir.rglob("*.ex"))

print(f"Found {len(files)} .ex files in ops directories")

fixed_count = 0
for file_path in files:
    content = file_path.read_text()
    original = content

    # Fix pattern: stages: [...] }, should be stages: [...] ],
    # Match stages array ending with }, instead of ],
    pattern = r'(stages:\s*\[[^\]]*?\n\s*)\},(\s*\n)'
    replacement = r'\1],\2'

    content = re.sub(pattern, replacement, content, flags=re.MULTILINE | re.DOTALL)

    if content != original:
        file_path.write_text(content)
        print(f"Fixed: {file_path}")
        fixed_count += 1

print(f"\nFixed {fixed_count} files")
