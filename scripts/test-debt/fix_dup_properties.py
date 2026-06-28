#!/usr/bin/env python3
"""Make duplicate `property "NAME" do` names unique within each test module.

The 3NL generator emitted the same property description twice in some files,
which is a CompileError (the macro defines a test function per name; duplicates
collide). Append ` (#2)`, ` (#3)`... to the 2nd+ occurrence of each name.
Only touches `property "..."` macro headers; first occurrence is left as-is.
"""
import re
import sys

PROP_RE = re.compile(r'^(\s*property\s+")([^"]*)(".*)$')


def process(path):
    with open(path, encoding="utf-8") as fh:
        lines = fh.readlines()
    seen = {}
    n = 0
    for i, ln in enumerate(lines):
        m = PROP_RE.match(ln)
        if not m:
            continue
        name = m.group(2)
        if name in seen:
            seen[name] += 1
            new_name = f"{name} (#{seen[name]})"
            lines[i] = f"{m.group(1)}{new_name}{m.group(3)}\n"
            n += 1
        else:
            seen[name] = 1
    if n:
        with open(path, "w", encoding="utf-8") as fh:
            fh.writelines(lines)
    return n


def main():
    files = [l.strip() for l in sys.stdin if l.strip()]
    tf = tn = 0
    for f in files:
        try:
            k = process(f)
        except Exception as e:  # noqa
            print(f"ERR {f}: {e}", file=sys.stderr); continue
        if k:
            tf += 1; tn += k
    print(f"Modified {tf} files, {tn} duplicate property names renamed")


if __name__ == "__main__":
    main()
