#!/usr/bin/env python3
"""
Fix all Benchee.run calls with Code.ensure_loaded? guards
"""

import os
import re
import glob

def fix_file(file_path):
    """Fix a single file"""
    print(f"Processing: {file_path}")

    with open(file_path, 'r') as f:
        content = f.read()

    original_content = content

    # Pattern 1: Simple Benchee.run(...) followed by :ok (most common pattern)
    pattern1 = re.compile(r'^(\s*)Benchee\.run\(([^)]+(?:\([^)]*\))*[^)]*)\)\s*\n(\s*):ok\s*$', re.MULTILINE)

    def replacement1(match):
        indent = match.group(1)
        args = match.group(2)
        return f"""{indent}result =
{indent}  if Code.ensure_loaded?(Benchee) do
{indent}    Benchee.run({args})
{indent}  else
{indent}    {{:error, :benchee_not_available}}
{indent}  end

{indent}case result do
{indent}  {{:error, :benchee_not_available}} = error -> error
{indent}  _ -> :ok
{indent}end"""

    content = pattern1.sub(replacement1, content)

    # Pattern 2: Benchee.run with else clause and {:ok, analyze_results(...)}
    pattern2 = re.compile(r'^(\s*)Benchee\.run\(\s*\n(\s+)(.*?)\s*\n(\s*)\)\s*\n(\s*)else\s*\n(\s*){:error, :benchee_not_available}\s*\n(\s*)end\s*\n(\s*)end\s*\n\n(\s*){:ok, analyze_results\(([^)]+)\)}', re.MULTILINE | re.DOTALL)

    if pattern2.search(content):
        def replacement2(match):
            indent = match.group(1)
            result_var = match.group(10)
            return f"""case {result_var} do
{indent}      {{:error, :benchee_not_available}} = error -> error
{indent}      benchmark_result -> {{:ok, analyze_results(benchmark_result)}}
{indent}    end"""
        content = pattern2.sub(replacement2, content)

    # Pattern 3: Look for standalone {:ok, analyze_results(...)} that needs to be wrapped
    pattern3 = re.compile(r'^(\s*){:ok, analyze_results\(([^)]+)\)}$', re.MULTILINE)

    def replacement3(match):
        indent = match.group(1)
        result_var = match.group(2)
        # Only replace if there's a corresponding Benchee conditional above
        if "Code.ensure_loaded?(Benchee)" in content:
            return f"""case {result_var} do
{indent}      {{:error, :benchee_not_available}} = error -> error
{indent}      benchmark_result -> {{:ok, analyze_results(benchmark_result)}}
{indent}    end"""
        else:
            return match.group(0)  # Don't change if no Benchee conditional

    content = pattern3.sub(replacement3, content)

    # Only write if content changed
    if content != original_content:
        # Create backup
        os.system(f"cp '{file_path}' '{file_path}.backup'")

        with open(file_path, 'w') as f:
            f.write(content)
        print(f"  ✓ Fixed {file_path}")
        return True
    else:
        print(f"  - No changes needed: {file_path}")
        return False

def main():
    # Find all benchmark files
    pattern = "../apps/**/benchmark/*.ex"
    files = glob.glob(pattern, recursive=True)

    # Filter to only files that have Benchee.run and don't already have Code.ensure_loaded?
    files_to_fix = []

    for file_path in files:
        with open(file_path, 'r') as f:
            content = f.read()

        if "Benchee.run" in content and "Code.ensure_loaded?(Benchee)" not in content:
            files_to_fix.append(file_path)

    print(f"Found {len(files_to_fix)} files to fix:")
    for file_path in files_to_fix:
        print(f"  {file_path}")

    print("\nFixing files...")

    fixed_count = 0
    for file_path in files_to_fix:
        if fix_file(file_path):
            fixed_count += 1

    print(f"\nFixed {fixed_count} files")

    # Test compilation
    print("\nTesting compilation...")
    result = os.system("cd ../apps && mix clean && mix compile --warnings-as-errors 2>/dev/null")

    if result == 0:
        print("✓ Compilation successful - all Benchee warnings fixed!")
    else:
        print("❌ Still have compilation issues - checking warnings...")
        os.system("cd ../apps && mix compile --warnings-as-errors 2>&1 | grep -A2 -B2 'Benchee'")

if __name__ == "__main__":
    main()