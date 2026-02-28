#!/usr/bin/env python3
"""Surgical unused variable fixer - parses mix compile output and applies _ prefix."""

import os
import re
import sys
from pathlib import Path
from collections import defaultdict

REPO_ROOT = "/Users/korczis/dev/prismatic-platform"

def find_file(relative_path):
    """Find the actual file path given a relative lib/ or test/ path."""
    # Try direct path first (for files at repo root)
    direct = os.path.join(REPO_ROOT, relative_path)
    if os.path.exists(direct):
        return direct

    # Search in apps/ directories
    apps_dir = os.path.join(REPO_ROOT, "apps")
    if os.path.isdir(apps_dir):
        for app in os.listdir(apps_dir):
            candidate = os.path.join(apps_dir, app, relative_path)
            if os.path.exists(candidate):
                return candidate

    return None


def parse_warnings(compile_output):
    """Parse mix compile output to extract unused variable warnings with file:line:var."""
    fixes = []
    blocks = compile_output.split("warning:")

    for block in blocks[1:]:
        # Check for unused variable pattern
        var_match = re.search(r'variable "(\w+)" is unused', block)
        if not var_match:
            continue

        var_name = var_match.group(1)

        # Already has underscore prefix - skip
        if var_name.startswith("_"):
            continue

        # Find file:line from └─ line
        loc_matches = re.findall(r'└─\s*(?:\([^)]+\)\s*)?(\S+\.exs?):(\d+)', block)
        for path, line_str in loc_matches:
            line_num = int(line_str)
            fixes.append((path, line_num, var_name))

    return list(set(fixes))


def apply_fix(file_path, line_num, var_name):
    """Apply _ prefix to an unused variable at a specific line."""
    with open(file_path, 'r') as f:
        lines = f.readlines()

    if line_num < 1 or line_num > len(lines):
        return False

    line = lines[line_num - 1]
    new_var = f"_{var_name}"

    # Don't fix if already prefixed
    if f"_{var_name}" in line and f"__{var_name}" not in line:
        # Check it's actually the underscore-prefixed version
        if re.search(rf'\b_{var_name}\b', line):
            return False

    # Patterns to match for variable replacement:
    # 1. Function parameter: def func(var, ...) or defp func(var, ...)
    # 2. Pattern match: var = ...
    # 3. Case/with/for binding: var <- ..., var -> ...
    # 4. Function parameter with default: var \\ default

    # Be careful: only replace the variable name, not substrings
    # Use word boundary matching

    # Special handling for "var \\ []" pattern - must become "_var \\ []" not "_ \\ []"
    pattern = rf'\b{re.escape(var_name)}\b'

    # Count occurrences on this line
    matches = list(re.finditer(pattern, line))
    if not matches:
        return False

    # For lines with multiple occurrences of the var name, we need to be smart
    # In most cases, the warning points to the parameter definition
    # We should prefix ALL occurrences on that line if it's a function head
    # But if the var is used elsewhere on the line, we should only prefix the binding

    # Simple strategy: replace the first occurrence that looks like a binding
    # Check if it's in a function definition (def/defp/defmacro/fn)
    is_func_def = bool(re.match(r'\s*(def|defp|defmacro|defmacrop)\s', line))
    is_pattern = bool(re.search(r'(case|with|for|fn|\{|\[|%)', line))
    is_assignment = bool(re.search(rf'{re.escape(var_name)}\s*=', line))

    if is_func_def:
        # In function defs, only prefix the parameter occurrence
        # Be careful with patterns like: def func(%{key: var} = var2)
        new_line = re.sub(pattern, new_var, line, count=1)
    elif is_assignment and len(matches) == 1:
        # Simple assignment: var = expr
        new_line = re.sub(pattern, new_var, line, count=1)
    else:
        # Pattern match or other - prefix first occurrence
        new_line = re.sub(pattern, new_var, line, count=1)

    if new_line == line:
        return False

    lines[line_num - 1] = new_line

    with open(file_path, 'w') as f:
        f.writelines(lines)

    return True


def main():
    # Read compile output
    compile_file = "/tmp/full_compile.txt"
    if not os.path.exists(compile_file):
        print("Error: /tmp/full_compile.txt not found. Run mix compile first.")
        sys.exit(1)

    with open(compile_file, 'r') as f:
        compile_output = f.read()

    # Parse warnings
    fixes = parse_warnings(compile_output)
    print(f"Found {len(fixes)} unused variable warnings")

    # Group by file
    by_file = defaultdict(list)
    for path, line, var in fixes:
        actual_path = find_file(path)
        if actual_path:
            by_file[actual_path].append((line, var))
        else:
            print(f"  WARN: Could not find file: {path}")

    # Apply fixes (process each file once, from bottom to top to preserve line numbers)
    fixed = 0
    failed = 0
    skipped = 0

    for file_path, vars_list in sorted(by_file.items()):
        # Sort by line number descending so fixes don't shift line numbers
        vars_list.sort(key=lambda x: x[0], reverse=True)

        file_fixes = 0
        for line_num, var_name in vars_list:
            try:
                if apply_fix(file_path, line_num, var_name):
                    fixed += 1
                    file_fixes += 1
                else:
                    skipped += 1
            except Exception as e:
                print(f"  ERROR: {file_path}:{line_num} {var_name}: {e}")
                failed += 1

        if file_fixes > 0:
            rel = os.path.relpath(file_path, REPO_ROOT)
            print(f"  Fixed {file_fixes} vars in {rel}")

    print(f"\nResults: {fixed} fixed, {skipped} skipped, {failed} failed")
    print(f"Files modified: {sum(1 for v in by_file.values() if v)}")


if __name__ == "__main__":
    main()
