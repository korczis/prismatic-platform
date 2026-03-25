---
name: review
description: Comprehensive code review with security, performance, and safety analysis
argument-hint: [path|--staged|--pr NUMBER]
allowed-tools: Read, Edit, Grep, Glob, Bash
version: 2.0.0
category: quality-assurance
classification: COMPREHENSIVE_CODE_REVIEW
requires-user-input: false
interactive: true
---

<command-name>review</command-name>

## Workflow

### Step 1: Determine Scope

Parse the argument to decide what to review:

| Argument | Action |
|----------|--------|
| *(none)* | Review unstaged changes: `git diff` |
| `--staged` | Review staged changes: `git diff --cached` |
| `--pr NUMBER` | Review PR diff: `gh pr diff NUMBER` |
| `apps/prismatic_web` | Review changes in that path: `git diff -- apps/prismatic_web` |
| `path/to/file.ex` | Review that single file's diff, or full file if no diff |

Run the appropriate git/gh command via Bash to get the diff. Also run `git diff --stat` (or equivalent) to get a file list summary.

If the diff is empty, tell the user there are no changes to review and stop.

### Step 2: Read Changed Files

For each changed file in the diff:
1. Use Read to load the full file (need surrounding context, not just the diff hunks)
2. For files over 500 lines, focus on the changed regions +/- 50 lines of context
3. Note the language/framework (Elixir, LiveView, JavaScript, etc.)

### Step 3: Analyze for Issues

Check every changed line and its surrounding context against these categories:

**CRITICAL - Bugs & Logic Errors:**
- Off-by-one errors, nil/undefined access, unreachable code
- Pattern match failures, missing function clauses
- Race conditions in concurrent code (GenServer, Task, Agent)
- Wrong operator (== vs ===, = vs ==)

**CRITICAL - Security (SEAL):**
- SQL injection via string interpolation in `fragment()` or raw SQL
- Hardcoded secrets, API keys, passwords, tokens
- `Code.eval_string/1` or `:os.cmd/1` with user input
- Missing input validation at system boundaries
- Unsafe deserialization (`:erlang.binary_to_term` without `:safe`)

**WARNING - Performance (PERF):**
- `length(list) == 0` or `length(list) > 0` instead of pattern match / `Enum.empty?/1`
- N+1 queries: `Enum.map` with `Repo.get` or `Repo.one` inside
- `Repo.all(query)` without `limit()`
- `Process.sleep` in GenServer callbacks
- Synchronous calls in async handlers

**WARNING - Runtime Safety (ZERO):**
- `String.to_atom(dynamic_value)` -- use `String.to_existing_atom/1`
- Bare `rescue _ ->` or `rescue _e ->` without logging or re-raise
- `:erlang.binary_to_term(data)` without `[:safe]` option
- Missing `try/rescue` around external calls (HTTP, DB, file I/O)

**INFO - Style & Maintainability:**
- Missing `@moduledoc`, `@doc`, or `@spec` on public functions
- Dead code, unused variables (prefixed with _ is fine)
- Overly complex functions (cyclomatic complexity)
- Inconsistent naming or formatting
- TODO/FIXME/HACK comments in lib/ code

**INFO - Elixir/Phoenix Specific:**
- `Map.get/2` vs dot access on non-struct maps (especially in HEEx)
- Missing `assign_new` in LiveView mounts
- `Mix.env()` usage (crashes in releases)
- `app:` field in mix.exs `application/0` (breaks releases)

### Step 4: Produce Report

Output a structured review report. Group findings by severity, then by file.

Format:

```
## Code Review: [scope description]

**Files reviewed**: N files, +X/-Y lines
**Findings**: C critical, W warnings, I info

---

### CRITICAL

**[SEAL] SQL injection via string interpolation**
`apps/prismatic_web/lib/prismatic_web/controllers/search_controller.ex:42`
```elixir
fragment("name LIKE '%#{query}%'")  # Interpolated user input
```
Fix: Use parameterized query: `fragment("name LIKE ?", ^"%#{query}%")`

---

### WARNINGS

**[PERF] length() used for emptiness check**
`apps/prismatic_dd/lib/prismatic_dd/pipeline.ex:87`
```elixir
if length(results) == 0, do: ...
```
Fix: `if results == [], do: ...` (O(1) vs O(n))

---

### INFO

**[DOCS] Missing @spec on public function**
`apps/prismatic_web/lib/prismatic_web/live/dashboard_live.ex:15`
`def mount/3` has no typespec.

---

### Summary

[1-3 sentence overall assessment: is this safe to merge? what are the main concerns?]
```

If there are zero findings, say the code looks good and note anything particularly well-done.

### Guidelines

- Be specific: always include file path and line number
- Be actionable: every finding must have a concrete fix suggestion
- Be proportional: don't nitpick style on a 2-line hotfix
- Skip generated files, test fixtures, and binary files
- For large diffs (>20 files), prioritize lib/ over test/, and focus on critical/warning issues
- If reviewing a PR, also check the PR description for completeness
