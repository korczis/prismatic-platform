#!/usr/bin/env python3
"""
Fix Glossary Cross-References Script
Fixes broken @/glossary/_index.md references
"""

import os
import re
import subprocess
from pathlib import Path

# Base path for glossary
GLOSSARY_PATH = Path("sites/promo/content/glossary")

def fix_index_references():
    """Fix all @/glossary/_index.md references"""

    fixes_applied = 0
    files_modified = 0

    print("🔧 Fixing broken @/glossary/_index.md references...")

    # Pattern to match @/glossary/_index.md
    pattern = r'@/glossary/_index\.md'

    # Iterate through all glossary files
    for md_file in GLOSSARY_PATH.glob("*.md"):
        if md_file.name == "_index.md":
            continue

        try:
            # Read file content
            content = md_file.read_text(encoding='utf-8')
            original_content = content

            # Find and replace @/glossary/_index.md references
            matches = re.findall(pattern, content)

            if matches:
                print(f"📄 Processing {md_file.name}: {len(matches)} references found")

                # Check context of each reference to determine best replacement
                lines = content.split('\n')
                new_lines = []

                for line in lines:
                    if '@/glossary/_index.md' in line:
                        # Remove the broken reference or replace with a proper one
                        # Most cases appear to be linking to the glossary overview
                        # We'll remove the link but keep the text
                        new_line = re.sub(r'\[([^\]]+)\]\(@/glossary/_index\.md\)', r'\1', line)
                        new_line = re.sub(r'@/glossary/_index\.md', 'glossary', new_line)
                        new_lines.append(new_line)
                        fixes_applied += 1
                    else:
                        new_lines.append(line)

                new_content = '\n'.join(new_lines)

                # Only write if content changed
                if new_content != original_content:
                    md_file.write_text(new_content, encoding='utf-8')
                    files_modified += 1
                    print(f"  ✅ Fixed {len(matches)} references in {md_file.name}")

        except Exception as e:
            print(f"❌ Error processing {md_file}: {e}")

    print(f"""
🎯 SUMMARY:
- References fixed: {fixes_applied}
- Files modified: {files_modified}
- Status: {'✅ COMPLETE' if fixes_applied > 0 else '❌ NO CHANGES'}
""")

    return fixes_applied

def main():
    """Main execution function"""
    print("🔍 GLOSSARY REFERENCE FIXER - Starting...")

    # Change to repository root
    os.chdir("/Users/korczis/dev/prismatic-platform")

    # Fix broken references
    fixes = fix_index_references()

    if fixes > 0:
        print("✅ Running validation to verify fixes...")
        # Re-run validation safely
        try:
            subprocess.run(["python3", "scripts/analyze-glossary-network.py"], check=True)
        except subprocess.CalledProcessError as e:
            print(f"⚠️ Validation re-run failed: {e}")
    else:
        print("❌ No fixes applied - may need manual review")

if __name__ == "__main__":
    main()