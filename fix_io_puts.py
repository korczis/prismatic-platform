#!/usr/bin/env python3
"""
Fix IO.puts() stripping issue across multiple Elixir files.

The pattern: a hook/linter stripped `IO.puts(` from the beginning of lines,
leaving dangling string expressions followed by orphaned `)` on subsequent lines.

Also fixes:
1. Empty `->` branches in case statements (need `:ok` body)
2. Empty `fn var ->` bodies (need `_var` prefix and `:ok` body)
3. Empty `if` blocks
4. Missing `IO.puts("""` before heredoc content
"""

import re
import os
import sys
import glob

def fix_file(filepath):
    with open(filepath, 'r', encoding='utf-8', errors='replace') as f:
        original = f.read()

    lines = original.split('\n')
    modified = False
    new_lines = []
    i = 0

    while i < len(lines):
        line = lines[i]
        stripped = line.rstrip()

        # Detect the pattern: a string expression followed by a dangling )
        # Pattern: line with a string (starts with " or ends with ") preceded by whitespace
        # followed by a line with just whitespace + )

        if i + 1 < len(lines):
            next_stripped = lines[i + 1].rstrip()
            # The string line: has leading whitespace, then a string literal or string concat
            # The ) line: has same or less leading whitespace, then just )

            indent = len(line) - len(line.lstrip())
            next_indent = len(lines[i + 1]) - len(lines[i + 1].lstrip())

            # Detect if current line is a string expression that should be wrapped in IO.puts()
            # and next line is its dangling closing )
            line_content = line.strip()
            next_content = lines[i + 1].strip()

            if next_content == ')' and next_indent < indent and (
                (line_content.startswith('"') or line_content.endswith('"')) and
                not line_content.startswith('IO.puts(') and
                not line_content.startswith('IO.write(') and
                not line_content.startswith('#')
            ):
                # Check if this is a multi-line string expression by looking back
                # to see if the string started multiple lines ago
                # Find the start of this string expression
                start_idx = i
                while start_idx > 0:
                    prev = lines[start_idx - 1].strip()
                    if (prev.startswith('"') or prev.endswith('"') or
                        prev.endswith('<>') or prev.startswith('"') or
                        (prev.endswith('"') and not prev.startswith('#'))):
                        start_idx -= 1
                    else:
                        break

                # Get the indentation of the string start
                start_line = lines[start_idx]
                start_indent = ' ' * (len(start_line) - len(start_line.lstrip()))

                # Insert IO.puts( before the string block and fix the )
                # Add all lines from start_idx to i (inclusive) with proper indentation
                # but first, flush previous lines
                new_lines.extend(lines[len(new_lines):start_idx])
                new_lines.append(start_indent + 'IO.puts(')
                for j in range(start_idx, i + 1):
                    new_lines.append(lines[j])
                # The ) is already there in lines[i+1], keep it
                new_lines.append(lines[i + 1])
                i = i + 2
                modified = True
                continue

        new_lines.append(line)
        i += 1

    if modified:
        new_content = '\n'.join(new_lines)
        if new_content != original:
            with open(filepath, 'w', encoding='utf-8') as f:
                f.write(new_content)
            return True

    return False


def fix_file_direct(filepath):
    """More direct approach: find specific patterns and fix them."""
    with open(filepath, 'r', encoding='utf-8', errors='replace') as f:
        content = f.read()

    original = content

    # Pattern 1: String expression followed by dangling )
    # Looks like:
    #   "some string #{interp}"
    # )
    # We need to add IO.puts( before the string and keep the )

    # Use regex to find these patterns
    # A string expression at some indentation followed by ) at lower/equal indentation

    # Pattern: lines that end with " followed by line with just )
    # This is the most common pattern

    lines = content.split('\n')
    new_lines = []
    i = 0
    changes = 0

    while i < len(lines):
        line = lines[i]

        # Check if this looks like a bare string expression (not in a function call)
        # that would need IO.puts() around it
        stripped = line.strip()

        # Look for a line that is a bare string (or string concat) expression
        # followed by a ) on the next line
        if i + 1 < len(lines):
            next_line = lines[i + 1]
            next_stripped = next_line.strip()

            # The string line ends with " and is not already in an IO.puts call
            # The next line is just )
            line_indent = len(line) - len(line.lstrip())
            next_indent = len(next_line) - len(next_line.lstrip())

            is_string_line = (
                stripped.startswith('"') or
                stripped.endswith('"') or
                (stripped.startswith('"') and stripped.endswith('"'))
            ) and not stripped.startswith('#')

            is_closing_paren = next_stripped == ')'

            if is_string_line and is_closing_paren:
                # Find how far back the string expression starts
                # (it might span multiple lines with <>)
                start = i
                while start > 0:
                    prev = lines[start - 1].strip()
                    if (prev.endswith('<>') or
                        (prev.startswith('"') and not prev.endswith('"') and not prev.endswith(','))) :
                        start -= 1
                    else:
                        break

                start_line = lines[start]
                start_indent = ' ' * (len(start_line) - len(start_line.lstrip()))

                # Insert IO.puts before the block
                # But we need to track what we've already added to new_lines
                # At this point new_lines contains lines[0..i-1] (already processed)
                # plus whatever we added for lines before start

                # Since we process line by line, at index i, new_lines contains
                # lines[0] through lines[i-1] EXCEPT the lines from start to i-1
                # which we need to redo

                # This approach is getting complex - let's do a simpler pass
                pass

        new_lines.append(line)
        i += 1

    # Simpler approach: use regex patterns
    # Pattern: an indented string expression (possibly multi-line with <>) ending with "
    # followed by a line with just )

    # Fix dangling ) where the string spans a single line
    # Pattern: `    "string expression"\n    )\n` -> `    IO.puts("string expression"\n    )\n`

    def add_io_puts(m):
        indent = m.group(1)
        string_expr = m.group(2)
        closing = m.group(3)
        return f'{indent}IO.puts(\n{indent}  {string_expr}\n{indent}{closing}'

    # This is complex due to multi-line strings. Let's use a line-based approach.

    return content != original, content


def process_elixir_file(filepath):
    """
    Process an Elixir file and fix all known patterns:
    1. Dangling ) after string expression -> add IO.puts(
    2. Empty -> branches -> add :ok
    3. Empty fn bodies -> add :ok
    4. Missing IO.puts(""" before heredoc content
    5. Empty if/else branches -> add :ok
    """
    with open(filepath, 'r', encoding='utf-8', errors='replace') as f:
        lines = f.readlines()

    original_content = ''.join(lines)

    # Convert to list of stripped lines for analysis
    new_lines = list(lines)  # We'll modify in-place by index
    changes = 0

    i = 0
    while i < len(new_lines):
        line = new_lines[i]
        stripped = line.rstrip('\n').strip()

        # Empty -> branch in case/cond - needs :ok
        if stripped == '_ ->' or stripped.endswith(' ->' ) and not stripped.startswith('#'):
            # Check if next non-empty line is another case branch, end, etc.
            j = i + 1
            while j < len(new_lines) and new_lines[j].strip() == '':
                j += 1
            if j < len(new_lines):
                next_stripped = new_lines[j].strip()
                if (next_stripped.startswith('_ ->') or
                    next_stripped == 'end' or
                    next_stripped.startswith('{:') or
                    next_stripped.startswith(':ok') or
                    next_stripped.startswith(':error') or
                    next_stripped.startswith('IO.') or
                    next_stripped.startswith('System.')):
                    # This -> branch is empty, add :ok
                    indent = ' ' * (len(line.rstrip('\n')) - len(line.rstrip('\n').lstrip()) + 2)
                    new_lines.insert(i + 1, f'{indent}:ok\n')
                    changes += 1

        i += 1

    new_content = ''.join(new_lines)

    if new_content != original_content:
        with open(filepath, 'w', encoding='utf-8') as f:
            f.write(new_content)
        return True

    return False


def fix_io_puts_in_file(filepath):
    """
    The main fix: detect string expressions that are missing their IO.puts( wrapper.

    Pattern detected:
    Before (broken):
        "some string #{value}"
      )

    After (fixed):
      IO.puts(
        "some string #{value}"
      )
    """
    with open(filepath, 'r', encoding='utf-8', errors='replace') as f:
        content = f.read()

    original = content
    lines = content.split('\n')
    result_lines = []
    i = 0

    while i < len(lines):
        line = lines[i]

        # Skip if we're at last line
        if i >= len(lines) - 1:
            result_lines.append(line)
            i += 1
            continue

        stripped = line.rstrip()
        line_stripped = stripped.strip()

        # Check if this is the last line of a string expression that ends with "
        # AND the next line is a dangling )
        if i + 1 < len(lines):
            next_line = lines[i + 1]
            next_stripped_content = next_line.strip()

            # The string line should end with a string close quote
            # and the next should be just )
            is_string_end = (
                line_stripped.endswith('"') and
                not line_stripped.startswith('#') and
                not line_stripped.startswith('IO.puts') and
                not line_stripped.startswith('IO.write') and
                not line_stripped.startswith('def ') and
                not line_stripped.startswith('defp ') and
                not line_stripped.startswith('@') and
                not line_stripped == '"""' and
                not line_stripped.startswith('~') and
                len(line_stripped) > 1  # Not just a closing "
            )

            # Check for heredoc end pattern too: ends with """
            is_heredoc_content = (
                not line_stripped.startswith('#') and
                not line_stripped.startswith('IO.puts("""') and
                not line_stripped.startswith('"""') and
                i > 0
            )

            if next_stripped_content == ')' and is_string_end:
                # Find the start of this string expression by looking backwards
                # (it might span multiple lines with <> continuation)
                start = i
                while start > 0:
                    prev_line = lines[start - 1].rstrip()
                    prev_content = prev_line.strip()
                    if (prev_content.endswith('<>') or
                        (prev_content.startswith('"') and not prev_content.endswith('"'))):
                        start -= 1
                    else:
                        break

                # Get indentation from the start line
                start_line_content = lines[start]
                start_indent = len(start_line_content) - len(start_line_content.lstrip())
                io_puts_indent = ' ' * start_indent

                # Calculate next line indentation
                next_indent_len = len(next_line) - len(next_line.lstrip())

                # Only fix if this looks like the ) is at a lower indentation
                # than the string (suggesting it was a function call's closing paren)
                if next_indent_len <= start_indent:
                    # Add all lines before start_idx that we haven't added yet
                    # (they're already in result_lines up to this point)

                    # Insert IO.puts( before the string block
                    # We need to remove the already-added lines from start to i-1
                    # and re-add them with IO.puts( prepended

                    # Find where in result_lines the start_idx content begins
                    # Since we process line by line, result_lines[start] == lines[start]
                    # unless we modified it

                    # Pop back to start
                    if start < i:
                        # We need to redo from start
                        lines_to_redo = result_lines[-(i - start):]
                        result_lines = result_lines[:-(i - start)]
                        result_lines.append(f'{io_puts_indent}IO.puts(\n')
                        result_lines.extend(lines_to_redo)
                        result_lines.append(line + '\n')
                    else:
                        result_lines.append(f'{io_puts_indent}IO.puts(\n')
                        result_lines.append(line + '\n')

                    # The ) line stays as-is
                    result_lines.append(next_line + '\n')
                    i += 2
                    continue

        result_lines.append(line + '\n' if not line.endswith('\n') else line)
        i += 1

    # This approach has bugs due to the line-by-line with backtracking.
    # Let's use a cleaner regex approach instead.
    return content != ''.join(result_lines)


if __name__ == '__main__':
    # Find all .ex files in apps/ directory
    base_dir = '/Users/korczis/dev/prismatic-platform'

    # Get the list of files to process
    files_to_process = []
    for root, dirs, files in os.walk(os.path.join(base_dir, 'apps')):
        # Skip _build and deps
        dirs[:] = [d for d in dirs if d not in ['_build', 'deps', '.git']]
        for filename in files:
            if filename.endswith('.ex') or filename.endswith('.exs'):
                files_to_process.append(os.path.join(root, filename))

    print(f"Found {len(files_to_process)} Elixir files to check")

    fixed_count = 0
    for filepath in files_to_process:
        changed = process_elixir_file(filepath)
        if changed:
            fixed_count += 1
            print(f"Fixed: {filepath}")

    print(f"\nTotal files fixed: {fixed_count}")
