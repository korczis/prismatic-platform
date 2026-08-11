#!/usr/bin/env python3
"""Rewrite `LHS in [..., {:tag, _}, ...]` (wildcard in an `in` value list).

`_` (and pattern tuples) are invalid inside an `in` list — it is evaluated as a
value list, so `_` raises "invalid use of _". Convert to a boolean or-chain:
literal elements -> `LHS == elem`, pattern elements (containing `_`) -> `match?(elem, LHS)`.

Only rewrites `in [...]` whose list contains `_`. Brace/paren aware so nested
tuples and the trailing ` or match?(...)` after the list are preserved.
"""
import re
import sys

OPEN = {"(": ")", "{": "}", "[": "]"}
CLOSE = {")", "}", "]"}


def find_close(s, start, openc="[", closec="]"):
    depth = 0
    i = start
    while i < len(s):
        c = s[i]
        if c in OPEN:
            depth += 1
        elif c in CLOSE:
            depth -= 1
            if depth == 0:
                return i
        i += 1
    return -1


def split_top(s, sep=","):
    parts, depth, cur = [], 0, []
    for c in s:
        if c in OPEN:
            depth += 1
        elif c in CLOSE:
            depth -= 1
        if depth == 0 and c == sep:
            parts.append("".join(cur)); cur = []
        else:
            cur.append(c)
    parts.append("".join(cur))
    return parts


def has_wildcard(elem):
    # bare _ token (pattern), not part of an identifier
    return re.search(r'(^|[^A-Za-z0-9_])_($|[^A-Za-z0-9_])', elem) is not None


def lhs_start(s, in_idx):
    """Walk back from ' in [' to the start of the LHS expression (after 'assert '/'refute ' or bracket)."""
    # find the keyword boundary: stop at 'assert ', 'refute ', '(' , or line start
    seg = s[:in_idx]
    m = list(re.finditer(r'\b(assert|refute)\s+', seg))
    if m:
        return m[-1].end()
    return 0


def process_line(line):
    out = line
    changed = False
    search = 0
    while True:
        m = re.search(r'\sin\s+\[', out[search:])
        if not m:
            break
        in_pos = search + m.start()           # index of the space before 'in'
        bracket = search + m.end() - 1        # index of '['
        close = find_close(out, bracket)
        if close < 0:
            break
        inner = out[bracket + 1:close]
        elems = [e.strip() for e in split_top(inner)]
        if not any(has_wildcard(e) for e in elems):
            search = close + 1
            continue
        ls = lhs_start(out, in_pos)
        lhs = out[ls:in_pos].strip()
        terms = []
        for e in elems:
            if has_wildcard(e):
                terms.append(f"match?({e}, {lhs})")
            else:
                terms.append(f"{lhs} == {e}")
        repl = "(" + " or ".join(terms) + ")"
        out = out[:ls] + repl + out[close + 1:]
        changed = True
        search = ls + len(repl)
    return out, changed


def process_file(path):
    with open(path, encoding="utf-8") as fh:
        lines = fh.readlines()
    n = 0
    for i, ln in enumerate(lines):
        if re.search(r'\sin\s+\[', ln) and "_" in ln:
            new, ch = process_line(ln)
            if ch:
                lines[i] = new; n += 1
    if n:
        with open(path, "w", encoding="utf-8") as fh:
            fh.writelines(lines)
    return n


def main():
    files = [l.strip() for l in sys.stdin if l.strip()]
    tf = tl = 0
    for f in files:
        try:
            n = process_file(f)
        except Exception as e:  # noqa
            print(f"ERR {f}: {e}", file=sys.stderr); continue
        if n:
            tf += 1; tl += n
    print(f"Modified {tf} files, {tl} `in` lists rewritten")


if __name__ == "__main__":
    main()
