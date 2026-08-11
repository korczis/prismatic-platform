#!/usr/bin/env python3
"""Fix auto-generated property-test compile conflicts.

Two problems in the 3NL-generated *_property_test.exs files:
  1. `defp positive_integer, do: StreamData.positive_integer()` collides with the
     `positive_integer/0` imported by `use ExUnitProperties` -> CompileError.
  2. Generator helper defps that are never called -> "function X/0 is unused"
     warning, fatal under --warnings-as-errors.

Fix per file:
  - Remove a single-line `defp <name>, do: ...` generator helper when:
      * name == "positive_integer" and body is the redundant StreamData wrapper
        (the import already provides it; body call sites resolve to the import), OR
      * the helper is never called elsewhere in the file (unused).
  - Keep helpers that are actually used (except the positive_integer wrapper).
Only single-line `defp name, do: ...` definitions are touched. Reports per-file.
"""
import re
import sys

DEFP_RE = re.compile(r'^\s*defp\s+([a-z_][a-zA-Z0-9_]*)\s*,\s*do:\s*(.+?)\s*$')

# names that ExUnitProperties/StreamData import into scope -> local wrapper collides
IMPORTED = {"positive_integer"}


def process(path):
    with open(path, "r", encoding="utf-8") as fh:
        lines = fh.readlines()

    # find single-line generator-helper defps
    helper_lines = {}  # idx -> name
    for i, ln in enumerate(lines):
        m = DEFP_RE.match(ln)
        if m:
            helper_lines[i] = m.group(1)

    if not helper_lines:
        return 0

    body = "".join(lines)
    drop = set()
    for idx, name in helper_lines.items():
        # count calls to name( anywhere except its own defp line
        call_re = re.compile(r'\b' + re.escape(name) + r'\s*\(')
        calls = 0
        for j, ln in enumerate(lines):
            if j == idx:
                continue
            calls += len(call_re.findall(ln))
        body_line = DEFP_RE.match(lines[idx]).group(2)
        is_stream_wrapper = body_line.startswith("StreamData.")
        if name in IMPORTED and is_stream_wrapper:
            drop.add(idx)  # collision: import covers all call sites
        elif calls == 0:
            drop.add(idx)  # unused helper -> warning

    if not drop:
        return 0

    new_lines = [ln for i, ln in enumerate(lines) if i not in drop]
    with open(path, "w", encoding="utf-8") as fh:
        fh.writelines(new_lines)
    return len(drop)


def main():
    files = [l.strip() for l in sys.stdin if l.strip()]
    total_files = 0
    total_dropped = 0
    for f in files:
        try:
            n = process(f)
        except Exception as e:  # noqa: BLE001 - report and continue
            print(f"ERR {f}: {e}", file=sys.stderr)
            continue
        if n:
            total_files += 1
            total_dropped += n
    print(f"Modified {total_files} files, removed {total_dropped} helper defs")


if __name__ == "__main__":
    main()
