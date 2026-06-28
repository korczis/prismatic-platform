#!/usr/bin/env python3
"""Rewrite invalid `match?(P1 | P2 | ..., expr)` into a boolean or-chain.

`match?/2` takes a single pattern; `{:ok, _} | {:error, _}` is not a valid
pattern -> CompileError. Convert each such call to
`(match?(P1, expr) or match?(P2, expr) or ...)`.

Parsing is brace/bracket/paren aware so commas inside `{:ok, _}` and parens
inside the expr (e.g. `foo(bar)`) are handled. Only single-line match? calls
are rewritten; lines without a top-level `|` in the pattern are untouched.
"""
import re
import sys

OPEN = {"(": ")", "{": "}", "[": "]"}
CLOSE = {")", "}", "]"}


def find_close(s, start):
    """start is index of '(' after match?; return index of matching ')'."""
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


def split_top(s, sep):
    """split s on sep chars that sit at bracket-depth 0."""
    parts = []
    depth = 0
    cur = []
    for c in s:
        if c in OPEN:
            depth += 1
        elif c in CLOSE:
            depth -= 1
        if depth == 0 and c == sep:
            parts.append("".join(cur))
            cur = []
        else:
            cur.append(c)
    parts.append("".join(cur))
    return parts


def rewrite_call(inner):
    """inner = text between match?( and ). Return rewritten boolean expr or None."""
    # arg separator = first depth-0 comma
    args = split_top(inner, ",")
    if len(args) < 2:
        return None
    pattern = args[0]
    expr = ",".join(args[1:]).strip()  # expr may itself contain depth-0 commas? no for match?/2
    # actually match?/2 has exactly one separator; re-split safely:
    # find first depth-0 comma index
    depth = 0
    idx = -1
    for i, c in enumerate(inner):
        if c in OPEN:
            depth += 1
        elif c in CLOSE:
            depth -= 1
        elif c == "," and depth == 0:
            idx = i
            break
    if idx < 0:
        return None
    pattern = inner[:idx].strip()
    expr = inner[idx + 1:].strip()
    alts = [p.strip() for p in split_top(pattern, "|")]
    if len(alts) < 2:
        return None
    return "(" + " or ".join(f"match?({a}, {expr})" for a in alts) + ")"


def process_line(line):
    out = line
    search_from = 0
    changed = False
    while True:
        m = out.find("match?(", search_from)
        if m < 0:
            break
        open_paren = m + len("match?(") - 1  # index of '('
        close = find_close(out, open_paren)
        if close < 0:
            break
        inner = out[open_paren + 1:close]
        if "|" in inner:
            rewritten = rewrite_call(inner)
            if rewritten:
                out = out[:m] + rewritten + out[close + 1:]
                changed = True
                search_from = m + len(rewritten)
                continue
        search_from = close + 1
    return out, changed


def process_file(path):
    with open(path, "r", encoding="utf-8") as fh:
        lines = fh.readlines()
    n = 0
    for i, ln in enumerate(lines):
        if "match?(" in ln and "|" in ln:
            new, ch = process_line(ln)
            if ch:
                lines[i] = new
                n += 1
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
        except Exception as e:  # noqa: BLE001
            print(f"ERR {f}: {e}", file=sys.stderr)
            continue
        if n:
            tf += 1
            tl += n
    print(f"Modified {tf} files, {tl} match? calls rewritten")


if __name__ == "__main__":
    main()
