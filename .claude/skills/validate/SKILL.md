---
name: validate
description: Run compile, credo, test, and doctrine checks with a pass/fail summary
argument-hint: [--strict | --quick]
allowed-tools: Bash, Grep, Read
version: 2.0.0
category: quality-assurance
requires-user-input: false
interactive: false
---

<command-name>validate</command-name>

# /validate — Platform Quality Validation

Parse the user's arguments to determine the mode:
- `--quick` → compile only
- `--strict` → compile + credo + test + doctrine grep
- (default, no flag) → compile + credo + quick test

Execute each applicable phase below **sequentially**. Track pass/fail for each phase.

---

## Phase 1: COMPILE (all modes)

Run from the repo root:

```bash
mix compile --warnings-as-errors 2>&1
```

- **PASS** if exit code 0.
- **FAIL** if exit code non-zero. Extract warning/error count from output.
- If `--quick` mode, skip to the Report phase after this.

---

## Phase 2: CREDO (default and --strict)

```bash
mix credo --strict 2>&1
```

- **PASS** if exit code 0 (no issues).
- **FAIL** if exit code non-zero. Extract the issue count from the summary line (e.g., "Found 12 issues").
- Summarize the top 3 most frequent issue categories if there are failures.

---

## Phase 3: TEST (default and --strict)

For **default** mode, run a bounded test:

```bash
mix test --max-failures 5 2>&1
```

For **--strict** mode, run the full suite:

```bash
mix test 2>&1
```

- **PASS** if exit code 0. Report total tests and time.
- **FAIL** if exit code non-zero. Report failures count and first 3 failing test names.

---

## Phase 4: DOCTRINE (--strict only)

Use the Grep tool to scan `apps/*/lib/**/*.ex` for banned patterns. Report each category separately.

### ZERO — Runtime Safety
Search for these patterns in `.ex` files under `apps/*/lib/`:
- `String.to_atom(` (banned — use `String.to_existing_atom`)
- `rescue _` or `rescue _ ->` (bare rescue — catch specific exceptions)
- `:erlang.binary_to_term(` without `[:safe]` on the same line

### PERF — Performance
- `length(` combined with `== 0` or `> 0` on the same line (use pattern match or `Enum.empty?`)
- `Repo.all(` without `limit` on the same line or within 2 lines after

### SEAL — Security
- `fragment("` containing `#{` (SQL interpolation — use parameterized `?`)

For each category:
- **PASS** if zero matches.
- **FAIL** with the count and up to 3 example file:line references.

---

## Report

After all applicable phases complete, output a summary table:

```
VALIDATION REPORT
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
Mode: [default | --strict | --quick]

Phase          Status   Details
─────────────  ───────  ────────────────────
Compile        PASS/FAIL  [warning/error count or "clean"]
Credo          PASS/FAIL  [issue count or "clean"]
Test           PASS/FAIL  [N tests, M failures, time]
ZERO doctrine  PASS/FAIL  [match count]
PERF doctrine  PASS/FAIL  [match count]
SEAL doctrine  PASS/FAIL  [match count]
─────────────  ───────  ────────────────────

Result: [ALL PASSED | N PHASES FAILED]
```

Omit phases that were skipped for the selected mode. If any phase failed, list the
most actionable fix for each failure (one line each).
