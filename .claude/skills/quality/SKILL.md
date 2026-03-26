---
name: quality
description: Unified quality check, fix, and report. Replaces quality-gates, quality-sprint, validate, cascade, credo-sprint.
argument-hint: [check | fix | report | --strict | --quick]
allowed-tools: Bash, Grep, Read
version: 1.0.0
category: quality-assurance
requires-user-input: false
interactive: false
---

<command-name>quality</command-name>

# /quality — Platform Quality Gate

Single entry point for all quality operations. Parse user arguments:
- `/quality` or `/quality check` -> Run check (compile + credo + test + doctrine)
- `/quality fix` -> Auto-fix what can be fixed, then re-check
- `/quality report` -> Full report with health score
- `/quality --quick` -> Compile only
- `/quality --strict` -> Compile + credo strict + full test suite + all doctrine pillars

---

## Mode: CHECK (default)

### Phase 1: COMPILE

```bash
mix compile --warnings-as-errors 2>&1
```

- **PASS** if exit 0. **FAIL** with warning/error count.
- If `--quick` mode, skip to Report after this.

### Phase 2: CREDO

```bash
mix credo --strict 2>&1
```

- **PASS** if exit 0. **FAIL** with issue count.
- Summarize top 3 most frequent categories on failure.

### Phase 3: TEST

Default: `mix test --max-failures 5 2>&1`
Strict: `mix test 2>&1`

- **PASS** if exit 0. **FAIL** with failure count and first 3 failing tests.

### Phase 4: DOCTRINE (strict mode only)

```bash
mix check.doctrines --pillar zero,seal,perf 2>&1
```

- **PASS** if exit 0. **FAIL** with violation count per pillar.

---

## Mode: FIX

Run sequentially, fixing what we can:

1. **Format**: `mix format`
2. **Compile**: `mix compile --warnings-as-errors` - if warnings, show them for manual fix
3. **Credo auto-fix**: For common patterns (unused variables, alias ordering), apply fixes
4. **Doctrine scan**: Use Grep to find ZERO/PERF/SEAL violations in changed files only:
   ```bash
   git diff --name-only HEAD -- '*.ex' | head -20
   ```
   Then scan those files for `String.to_atom(`, `length(x) == 0`, `rescue _ ->`
5. **Re-check**: Run Phase 1-2 again to verify fixes

---

## Mode: REPORT

Run full check, then output:

```bash
mix health.score 2>&1
```

Combined with check results:

```
QUALITY REPORT
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
Phase          Status   Details
─────────────  ───────  ────────────────────
Compile        PASS/FAIL  [count or "clean"]
Credo          PASS/FAIL  [issue count]
Test           PASS/FAIL  [N tests, M failures]
ZERO doctrine  PASS/FAIL  [violation count]
PERF doctrine  PASS/FAIL  [violation count]
SEAL doctrine  PASS/FAIL  [violation count]
─────────────  ───────  ────────────────────
Health Score:  XX.X/100 (Grade X)

Result: [ALL PASSED | N PHASES FAILED]
```

If any phase failed, list the most actionable fix for each (one line).

---

## Rules

- Always run from repo root
- Compile is always first (catches syntax errors before credo/test)
- Never skip compile phase
- For `--quick`, only compile (fast pre-commit check)
- For `--strict`, all phases including full test suite and doctrine
