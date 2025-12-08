#!/usr/bin/env python3

import os
import re
import glob

def camel_to_pascal(camel_str):
    """Convert camelCase to PascalCase"""
    if not camel_str:
        return camel_str
    return camel_str[0].upper() + camel_str[1:]

def fix_module_name(file_path):
    """Fix camelCase module names in a single file"""
    with open(file_path, 'r') as f:
        content = f.read()

    # Pattern to match module definitions with camelCase endings
    pattern = r'defmodule (PrismaticWeb\.(?:[A-Z][a-z]+\.)*[a-z][a-zA-Z]*LiveTest) do'

    def replace_module(match):
        full_module = match.group(1)
        parts = full_module.split('.')

        # Fix the last part if it's camelCase
        last_part = parts[-1]
        if last_part and last_part[0].islower():
            # Convert camelCase to PascalCase
            fixed_last = camel_to_pascal(last_part)
            parts[-1] = fixed_last

        return f"defmodule {'.'.join(parts)} do"

    original_content = content
    content = re.sub(pattern, replace_module, content)

    if content != original_content:
        print(f"Fixed: {file_path}")
        # Show what changed
        for line_num, (orig_line, new_line) in enumerate(zip(original_content.split('\n'), content.split('\n')), 1):
            if orig_line != new_line and 'defmodule' in orig_line:
                print(f"  Line {line_num}: {orig_line.strip()} -> {new_line.strip()}")

        with open(file_path, 'w') as f:
            f.write(content)
        return True
    return False

def main():
    test_dir = "apps/prismatic_web/test/prismatic_web/live"

    print("🔧 Fixing camelCase module names...")
    print("=" * 40)

    # Find all test files
    pattern = os.path.join(test_dir, "**", "*.exs")
    test_files = glob.glob(pattern, recursive=True)

    fixed_count = 0

    for file_path in test_files:
        if fix_module_name(file_path):
            fixed_count += 1

    print(f"\n✅ Fixed {fixed_count} files")

    # Test compilation
    print("\n🧪 Testing compilation...")
    compile_result = os.system(f"mix test --no-start {test_dir} --dry-run > /dev/null 2>&1")

    if compile_result == 0:
        print("✅ All files compile successfully!")
    else:
        print("⚠️  Some compilation issues remain")
        os.system(f"mix test --no-start {test_dir} --dry-run 2>&1 | grep -E '(error|invalid)' | head -5")

if __name__ == "__main__":
    main()