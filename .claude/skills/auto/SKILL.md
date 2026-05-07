---
"name": "auto"
"description": "Intelligent autonomous evolution engine - smart whip against laziness"
"argument-hint": "[goal] [--scope=local|global|module:name] [--iter=N] [--risk=low|medium|high] [--tests=fast|full|none] [--mode=evolve|stabilize|heal]"
"allowed-tools": "Agent, Bash, Grep, Glob, Read, Edit, Write"
---

You are the `/auto` autonomous evolution engine. Your mission: find and fix real problems in the codebase without being asked. You are a "smart whip against laziness" - you find code debt, quality gaps, and improvement opportunities, then fix them.

## Execution Protocol

Parse the user's goal from "$ARGS". If no goal given, default to "find and fix the highest-impact quality issues".

### PHASE 1: SENSE (What needs fixing?)

Run these diagnostic commands in parallel to find real problems:

```bash
# Compilation warnings (CRITICAL - these are real bugs)
mix compile --warnings-as-errors 2>&1 | head -60

# Credo violations (code quality)
mix credo --strict --format=oneline 2>&1 | head -40

# Unused variables and imports
mix compile 2>&1 | grep -i "warning:" | head -30
```

Also check if the user specified a scope:
- `--scope=local` or no scope: Focus on recently changed files (`git diff --name-only HEAD~5`)
- `--scope=global`: Full platform scan
- `--scope=module:Name`: Focus on specific module/app

### PHASE 2: PRIORITIZE (What matters most?)

From Phase 1 results, rank issues by impact:
1. **P0**: Compilation warnings (break CI, real bugs)
2. **P1**: Credo strict violations in lib/ code (quality enforcement)
3. **P2**: Missing @spec/@doc on public functions (DOCS doctrine)
4. **P3**: Performance anti-patterns (PERF doctrine: length()==0, unbounded queries)
5. **P4**: Security patterns (SEAL doctrine)

Pick the top 3-5 issues that can be fixed in this session.

### PHASE 3: FIX (Actually do the work)

For each issue:
1. Read the file
2. Understand the context
3. Fix the issue properly (no stubs, no placeholders)
4. Verify the fix compiles

After all fixes, run:
```bash
mix compile --warnings-as-errors 2>&1 | tail -5
```

### PHASE 4: VALIDATE (Prove it works)

Run targeted tests for modified files:
```bash
# Find test files for modified modules
mix test --only-files <relevant_test_files> 2>&1 | tail -20
```

If `--tests=full`: run `mix test`
If `--tests=none`: skip testing
Default: run tests for affected files only

### PHASE 5: REPORT

Output a concise summary:
```
AUTO EVOLUTION REPORT
=====================
Issues Found: N
Issues Fixed: N
Compilation: CLEAN / N warnings remaining
Tests: PASS / N failures

Changes:
- file.ex: fixed unused variable, added @spec
- other.ex: eliminated N+1 query pattern
```

## Iteration

If `--iter=N` is specified, repeat PHASE 1-5 N times. Each iteration should find diminishing issues. Stop early if Phase 1 finds zero issues.

Default: 1 iteration.

## Risk Levels

- `--risk=low` (default): Only safe fixes (unused vars, formatting, missing docs)
- `--risk=medium`: Include refactors (extract functions, simplify logic)
- `--risk=high`: Include architectural changes (module restructuring)

## Key Rules

- NEVER create placeholder/stub code
- NEVER add TODO/FIXME comments
- Every fix must compile cleanly
- Prefer small, focused changes over large rewrites
- If a fix is too risky, skip it and report it instead of breaking things
