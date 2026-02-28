#!/usr/bin/env python3
"""
Precise compilation warning fixer
NO MERCY, NO DOUBTS enforcement - Zero tolerance approach

Parses exact file:line information from mix compile output and makes targeted fixes.
"""

import re
import subprocess
import sys
from pathlib import Path
from typing import List, Dict, Tuple


class WarningFixer:
    def __init__(self):
        self.base_dir = Path.cwd()

    def run(self):
        print("🔧 NO MERCY, NO DOUBTS: Precise Compilation Warning Elimination")
        print("============================================================")

        # Get compilation warnings with detailed output
        warnings = self.get_detailed_warnings()

        print(f"📊 Found {len(warnings)} warnings to fix")

        # Categorize warnings
        categories = self.categorize_warnings(warnings)
        for category, count in categories.items():
            print(f"  {category}: {count}")

        # Fix unused variables
        self.fix_unused_variables(warnings)

        # Fix unused aliases
        self.fix_unused_aliases(warnings)

        # Report remaining issues
        self.verify_fixes()

    def get_detailed_warnings(self) -> List[Dict]:
        """Get warnings with file:line information"""
        result = subprocess.run(
            ['mix', 'compile'],
            capture_output=True,
            text=True,
            cwd=self.base_dir
        )

        output = result.stderr + result.stdout
        lines = output.split('\n')

        warnings = []
        current_warning = {}
        in_warning_block = False

        for line in lines:
            if 'warning:' in line:
                # Save previous warning if exists
                if current_warning:
                    warnings.append(current_warning)

                current_warning = {'raw_line': line.strip()}
                in_warning_block = True

                # Extract warning type and details
                self.parse_warning_line(line, current_warning)

            elif in_warning_block and '│' in line:
                # Look for file path and line number
                if '└─' in line:
                    file_info = self.extract_file_info(line)
                    if file_info:
                        current_warning.update(file_info)
                        in_warning_block = False

                # Look for variable name in context
                elif '~~' in line and 'variable' in current_warning.get('type', ''):
                    var_match = re.search(r'(\w+)', line)
                    if var_match:
                        current_warning['variable'] = var_match.group(1)

        # Add final warning
        if current_warning:
            warnings.append(current_warning)

        return [w for w in warnings if 'file' in w]

    def parse_warning_line(self, line: str, warning_dict: Dict):
        """Extract warning type from warning line"""
        if 'variable' in line and 'is unused' in line:
            warning_dict['type'] = 'unused_variable'
            var_match = re.search(r'variable "([^"]+)"', line)
            if var_match:
                warning_dict['variable'] = var_match.group(1)

        elif 'unused alias' in line:
            warning_dict['type'] = 'unused_alias'
            alias_match = re.search(r'unused alias (\w+)', line)
            if alias_match:
                warning_dict['alias'] = alias_match.group(1)

        elif 'function.*is unused' in line:
            warning_dict['type'] = 'unused_function'

        elif 'is undefined' in line:
            warning_dict['type'] = 'undefined_module'

        elif 'redefining module' in line:
            warning_dict['type'] = 'module_redefinition'

        elif 'will never match' in line:
            warning_dict['type'] = 'dead_clause'

        else:
            warning_dict['type'] = 'other'

    def extract_file_info(self, line: str) -> Dict:
        """Extract file path and line number from compilation output"""
        # Pattern: "lib/path/file.ex:123:45: Module.name"
        match = re.search(r'(lib/[^:]+\.ex):(\d+):(\d+):', line)
        if match:
            return {
                'file': match.group(1),
                'line_number': int(match.group(2)),
                'column': int(match.group(3))
            }

        # Alternative pattern: "(app_name 0.1.0) lib/path/file.ex:123:45"
        match = re.search(r'\([^)]+\)\s+(lib/[^:]+\.ex):(\d+):(\d+)', line)
        if match:
            return {
                'file': match.group(1),
                'line_number': int(match.group(2)),
                'column': int(match.group(3))
            }

        return {}

    def categorize_warnings(self, warnings: List[Dict]) -> Dict[str, int]:
        """Categorize warnings by type"""
        categories = {}
        for warning in warnings:
            wtype = warning.get('type', 'unknown')
            categories[wtype] = categories.get(wtype, 0) + 1
        return dict(sorted(categories.items(), key=lambda x: x[1], reverse=True))

    def fix_unused_variables(self, warnings: List[Dict]):
        """Fix unused variable warnings by prefixing with underscore"""
        print("\n🔧 Phase 1: Fixing unused variables...")

        unused_var_warnings = [w for w in warnings if w.get('type') == 'unused_variable']

        # Group by file for efficiency
        files_to_fix = {}
        for warning in unused_var_warnings:
            file_path = warning.get('file')
            if file_path:
                if file_path not in files_to_fix:
                    files_to_fix[file_path] = []
                files_to_fix[file_path].append(warning)

        fixed_count = 0
        for file_path, file_warnings in files_to_fix.items():
            if self.fix_file_unused_variables(file_path, file_warnings):
                fixed_count += len(file_warnings)
                print(f"  ✅ Fixed {len(file_warnings)} warnings in {file_path}")

        print(f"  📊 Total: {fixed_count} unused variable warnings fixed")

    def fix_file_unused_variables(self, file_path: str, warnings: List[Dict]) -> bool:
        """Fix unused variables in a specific file"""
        try:
            full_path = self.base_dir / file_path
            if not full_path.exists():
                print(f"  ⚠️  File not found: {file_path}")
                return False

            with open(full_path, 'r') as f:
                lines = f.readlines()

            modified = False
            for warning in warnings:
                line_num = warning.get('line_number', 0) - 1  # Convert to 0-based
                variable = warning.get('variable', '')

                if 0 <= line_num < len(lines) and variable:
                    original_line = lines[line_num]

                    # Strategy 1: Replace in function parameters
                    # def func(param1, unused_var, param2) -> def func(param1, _unused_var, param2)
                    pattern1 = rf'\b{re.escape(variable)}\b(?=\s*[,)])'
                    if re.search(pattern1, original_line):
                        lines[line_num] = re.sub(pattern1, f'_{variable}', original_line)
                        modified = True

                    # Strategy 2: Replace in pattern matching
                    # {result, state} -> {_result, state}
                    pattern2 = rf'(\{{[^}}]*)\b{re.escape(variable)}\b([^}}]*\}})'
                    if re.search(pattern2, original_line):
                        lines[line_num] = re.sub(pattern2, rf'\1_{variable}\2', original_line)
                        modified = True

            if modified:
                with open(full_path, 'w') as f:
                    f.writelines(lines)
                return True

        except Exception as e:
            print(f"  ❌ Error fixing {file_path}: {e}")
            return False

        return False

    def fix_unused_aliases(self, warnings: List[Dict]):
        """Remove unused alias statements"""
        print("\n🔧 Phase 2: Fixing unused aliases...")

        unused_alias_warnings = [w for w in warnings if w.get('type') == 'unused_alias']

        fixed_count = 0
        for warning in unused_alias_warnings:
            if self.fix_file_unused_alias(warning):
                fixed_count += 1

        print(f"  📊 Total: {fixed_count} unused alias warnings fixed")

    def fix_file_unused_alias(self, warning: Dict) -> bool:
        """Remove unused alias from a specific file"""
        try:
            file_path = warning.get('file')
            line_num = warning.get('line_number', 0) - 1
            alias_name = warning.get('alias', '')

            if not file_path or not alias_name:
                return False

            full_path = self.base_dir / file_path
            if not full_path.exists():
                return False

            with open(full_path, 'r') as f:
                lines = f.readlines()

            if 0 <= line_num < len(lines):
                # Remove the alias line if it matches
                line = lines[line_num]
                if 'alias' in line and alias_name in line:
                    lines.pop(line_num)

                    with open(full_path, 'w') as f:
                        f.writelines(lines)

                    print(f"  ✅ Removed alias {alias_name} from {file_path}")
                    return True

        except Exception as e:
            print(f"  ❌ Error removing alias: {e}")
            return False

        return False

    def verify_fixes(self):
        """Verify that fixes were successful"""
        print("\n🧪 Phase 3: Verification")

        result = subprocess.run(
            ['mix', 'compile'],
            capture_output=True,
            text=True,
            cwd=self.base_dir
        )

        output = result.stderr + result.stdout
        remaining_warnings = len([line for line in output.split('\n') if 'warning:' in line])

        print(f"📊 Remaining warnings: {remaining_warnings}")

        if remaining_warnings == 0:
            print("✅ SUCCESS: Zero warnings remaining!")
            print("🎯 NO MERCY, NO DOUBTS: Mission accomplished")
        else:
            print("⚠️  Additional manual fixes required")

        if result.returncode == 0:
            print("✅ Compilation successful")
        else:
            print("❌ Compilation errors detected")


if __name__ == '__main__':
    fixer = WarningFixer()
    fixer.run()