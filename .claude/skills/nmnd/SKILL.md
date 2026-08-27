---
name: nmnd
description: NMND doctrine — detects TODO/FIXME/HACK/XXX markers and stub/placeholder implementations in lib/ code, with status and auto-fix modes. Load when asked to check for shortcuts left in production code or clear a doctrine gate failure.
argument-hint: [status | fix] [--scope=lib|changed] [--dry-run]
allowed-tools: Agent, Bash, Grep, Glob, Read, Edit, Write
version: 2.0.0
category: quality-assurance
---

<command-name>nmnd</command-name>

# /nmnd — Shortcut & Stub Detection (NMND doctrine)

Absorbs `nmnd-fix`, `nmnd-status`. NMND is `Mix.Tasks.Check.Doctrines.Nmnd` — it detects, in
`lib/` code only:

- `TODO`, `FIXME`, `HACK`, `XXX` markers (word-boundary matched, with string literals, regex
  sigils, HEEx templates, and end-of-line comments stripped first, so a postal-code format string
  like `"XXXXX"` or a `~r/#\s*TODO/` pattern does not false-positive)
- Stub implementations: `raise "not implemented"`, `raise "TODO"`

It does **not** check for a "no mercy no doubts" enforcement block or doctrine-version metadata —
that framing does not correspond to anything this task actually checks; treat it purely as a
shortcut/stub scanner.

---

## Mode: STATUS (was `nmnd-status`)

```bash
mix check.doctrines --pillar nmnd --changed     # staged files only (pre-commit scope)
mix check.doctrines --pillar nmnd                # full repo
just validate-doctrine                            # legacy root-lib/ grep variant (NMND + NWB + NCLB)
```

Report violations grouped by check name (`TODO`/`FIXME`/`HACK`/`XXX`/`NOT_IMPLEMENTED`/
`RAISE_TODO`) with file:line, and a pass/fail summary. `mix check.doctrines --pillar nmnd` is the
canonical, current source of truth (covers every app under `apps/*/lib`); `just validate-doctrine`
is an older root-`lib/`-only grep check kept for backward compatibility — prefer the mix task.

---

## Mode: FIX (was `nmnd-fix`)

There is no automated fixer for NMND violations — each one requires a real decision, not a
mechanical patch:

1. **`TODO`/`FIXME`/`HACK`/`XXX` marker** → either implement the thing now, or remove the comment
   if it's stale/already done. A marker that will sit in `lib/` for months is the violation, not
   the comment syntax — don't just reword it to dodge the regex.
2. **`raise "not implemented"` / `raise "TODO"` stub** → implement the function. If it genuinely
   cannot be implemented yet (e.g. blocked on an external dependency), that's a signal the code
   shouldn't be merged to `lib/` yet, not a candidate for a marker rename.
3. After fixing, re-run `mix check.doctrines --pillar nmnd --changed` to confirm.

**Exemption** (rare, for infrastructure that legitimately contains these strings for detection
purposes — e.g. the NMND checker itself): add `# NMND:EXEMPT` near the top of the file, with a
comment explaining why. Never use it to hide an actual shortcut.

---

## Rules

- This doctrine is about code left unfinished in `lib/`, not about a compliance-metadata format —
  don't report "missing enforcement block" findings, they aren't real.
- Fixing a violation means resolving the underlying gap (implement, or remove if stale) — never
  satisfy the checker by disguising the marker or reaching for `NMND:EXEMPT`.
- `mix check.doctrines --pillar nmnd` is authoritative; `just validate-doctrine` is a narrower
  legacy check — use it only as a quick sanity pass, not as the gate of record.
