#!/usr/bin/env python3
"""
⚡ HIT-AND-RUN SPECIALIST - Surgical Unused Variable Elimination
Lightning-fast automated prefix insertion based on compiler warnings
"""

import subprocess
import re
from collections import defaultdict
from pathlib import Path

def get_warnings():
    """Collect all unused variable warnings with file/line info"""
    print("⚡ Collecting compiler warnings...")
    result = subprocess.run(
        ["mix", "compile", "--force"],
        capture_output=True,
        text=True,
        cwd="/Users/korczis/dev/prismatic-platform"
    )

    output = result.stderr + result.stdout

    # Pattern: apps/prismatic/lib/file.ex:123: warning: variable "foo" is unused
    pattern = r'(apps/[^\s]+\.ex):(\d+):[^\n]*variable "([^"]+)" is unused'

    warnings = []
    for match in re.finditer(pattern, output):
        file_path, line_num, var_name = match.groups()
        warnings.append({
            'file': file_path,
            'line': int(line_num),
            'var': var_name
        })

    return warnings

def fix_variable_in_line(line, var_name, line_num, file_line_num):
    """Fix a single unused variable in a line"""
    # Skip if already prefixed
    if f"_{var_name}" in line and not f"__{var_name}" in line:
        return line

    # Only fix if this is the exact warning line
    if file_line_num != line_num:
        return line

    # Common patterns for unused variables
    patterns = [
        # Function parameters: def foo(unused, other)
        (rf'\b{var_name}\b(?=\s*[,)])', f'_{var_name}'),
        # Pattern matching: {unused, value}
        (rf'(?<=[,\{{\[])\s*{var_name}\b', f' _{var_name}'),
        # With clauses: {:ok, unused}
        (rf'(?<=:ok,)\s*{var_name}\b', f' _{var_name}'),
        # Assignment: unused = foo()
        (rf'^\s*{var_name}\s*=', f'_{var_name} ='),
    ]

    for pattern, replacement in patterns:
        line = re.sub(pattern, replacement, line)

    return line

def fix_file(file_path, warnings):
    """Fix all unused variables in a single file"""
    print(f"  📝 Fixing {file_path} ({len(warnings)} warnings)")

    full_path = Path("/Users/korczis/dev/prismatic-platform") / file_path

    try:
        with open(full_path, 'r') as f:
            lines = f.readlines()

        changes = 0
        for warning in warnings:
            line_idx = warning['line'] - 1  # 0-indexed
            if 0 <= line_idx < len(lines):
                original = lines[line_idx]
                fixed = fix_variable_in_line(
                    original,
                    warning['var'],
                    warning['line'],
                    warning['line']
                )
                if fixed != original:
                    lines[line_idx] = fixed
                    changes += 1

        if changes > 0:
            with open(full_path, 'w') as f:
                f.writelines(lines)
            print(f"     ✅ Fixed {changes} variables")
            return changes
        else:
            print(f"     ⚠️  No changes made")
            return 0

    except Exception as e:
        print(f"     ❌ Error: {e}")
        return 0

def main():
    print("⚡ HIT-AND-RUN SPECIALIST - OPERATION CLEAN SWEEP")
    print("🎯 Mission: Eliminate all unused variable warnings\n")

    # Collect warnings
    warnings = get_warnings()
    print(f"📊 Found {len(warnings)} unused variable warnings")

    if not warnings:
        print("✅ No warnings found - mission complete!")
        return

    # Group by file
    warnings_by_file = defaultdict(list)
    for w in warnings:
        warnings_by_file[w['file']].append(w)

    print(f"📁 Affected files: {len(warnings_by_file)}\n")

    # Fix each file
    total_fixed = 0
    for file_path, file_warnings in warnings_by_file.items():
        fixed = fix_file(file_path, file_warnings)
        total_fixed += fixed

    print(f"\n✅ Mission Complete:")
    print(f"   - Files processed: {len(warnings_by_file)}")
    print(f"   - Variables fixed: {total_fixed}")
    print(f"   - Total warnings: {len(warnings)}")

if __name__ == "__main__":
    main()
