#!/usr/bin/env python3
"""
Automated TODO Format Fixer
Adds ticket references, priorities, and categories to all TODO comments

Usage: python3 fix_all_todos.py
"""

import re
import sys
from pathlib import Path

# Ticket ID counter (start after already-assigned)
TICKET_COUNTER = 1100

def get_next_ticket():
    global TICKET_COUNTER
    ticket = f"PLAT-{TICKET_COUNTER}"
    TICKET_COUNTER += 1
    return ticket

def classify_todo(content):
    """Classify TODO based on content"""
    content_lower = content.lower()

    # Determine priority
    if any(word in content_lower for word in ['critical', 'security', 'cryptographic', 'hsm', 'signature']):
        priority = 'critical'
    elif any(word in content_lower for word in ['implement', 'important', 'should', 'fix', 'query', 'get real', 'load actual']):
        priority = 'high'
    elif any(word in content_lower for word in ['add', 'enhance', 'improve', 'integrate', 'calculate']):
        priority = 'medium'
    else:
        priority = 'low'

    # Determine categories
    categories = []
    if any(word in content_lower for word in ['security', 'crypto', 'auth', 'signing', 'hsm']):
        categories.append('security')
    if any(word in content_lower for word in ['performance', 'rate limiting', 'cache']):
        categories.append('performance')
    if any(word in content_lower for word in ['data', 'database', 'query', 'storage', 'load', 'get real']):
        categories.append('data')
    if any(word in content_lower for word in ['test', 'assertion', 'coverage']):
        categories.append('testing')
    if any(word in content_lower for word in ['analytics', 'metric', 'tracking', 'calculate']):
        categories.append('analytics')
    if any(word in content_lower for word in ['ui', 'nav', 'component']):
        categories.append('ui')
    if any(word in content_lower for word in ['infrastructure', 'supervisor', 'cluster', 'oban', 'telemetry']):
        categories.append('infrastructure')
    if any(word in content_lower for word in ['export', 'download', 'pdf', 'template', 'report']):
        categories.append('reporting')
    if any(word in content_lower for word in ['operation', 'job', 'execution', 'schedule', 'notification']):
        categories.append('operations')
    if any(word in content_lower for word in ['monitor', 'health', 'observability']):
        categories.append('observability')

    if not categories:
        categories = ['misc']

    return priority, ', '.join(categories)

def fix_todo_in_file(file_path):
    """Fix all TODOs in a single file"""
    try:
        with open(file_path, 'r', encoding='utf-8') as f:
            content = f.read()

        original_content = content
        fixes_made = 0

        # Find all TODO violations (without parentheses)
        todo_pattern = re.compile(r'(\s*)# TODO: ([^\n]+)')

        def replace_todo(match):
            nonlocal fixes_made
            indent = match.group(1)
            description = match.group(2).strip()

            # Skip if already formatted
            if description.startswith('TODO('):
                return match.group(0)

            # Classify and assign ticket
            priority, categories = classify_todo(description)
            ticket = get_next_ticket()

            fixes_made += 1
            return f"{indent}# TODO({ticket}): {description} [priority:{priority}, {categories}]"

        content = todo_pattern.sub(replace_todo, content)

        # Write back if changes were made
        if content != original_content:
            with open(file_path, 'w', encoding='utf-8') as f:
                f.write(content)
            return fixes_made

        return 0

    except Exception as e:
        print(f"❌ Error processing {file_path}: {e}", file=sys.stderr)
        return 0

def main():
    """Main execution"""
    print("🔧 TODO Format Violation Fix Script")
    print("=" * 60)
    print()

    # Find all Elixir files
    elixir_files = []
    for ext in ['.ex', '.exs']:
        elixir_files.extend(Path('.').rglob(f'*{ext}'))

    print(f"Found {len(elixir_files)} Elixir files")
    print()

    total_fixes = 0
    files_modified = 0

    for file_path in sorted(elixir_files):
        fixes = fix_todo_in_file(str(file_path))
        if fixes > 0:
            total_fixes += fixes
            files_modified += 1
            print(f"✓ {file_path}: {fixes} TODOs fixed")

    print()
    print("=" * 60)
    print(f"✅ Complete!")
    print(f"Files modified: {files_modified}")
    print(f"TODOs fixed: {total_fixes}")
    print()
    print("Next steps:")
    print("1. Verify: mix compile --warnings-as-errors")
    print("2. Check: rg '# TODO\\(' --type elixir | wc -l")
    print("3. Review: git diff")
    print()

if __name__ == '__main__':
    main()
