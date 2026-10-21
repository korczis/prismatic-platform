---
name: quality
description: Unified quality gate hub for compile, Credo, tests, doctrine pillars, dead code, dependency health, typespecs, Dialyzer and pattern-match audits. Load whenever asked "is this healthy" or before a commit/PR.
argument-hint: [check | fix | report | dead-code | deps | specs | types | patterns] [--strict | --quick]
allowed-tools: Agent, Bash, Grep, Glob, Read, Edit, Write
version: 2.0.0
category: quality-assurance
requires-user-input: false
interactive: false
---

<command-name>quality</command-name>

# /quality — Platform Quality Gate Hub

Single entry point for quality operations. Replaces `quality-gates`, `quality-sprint`, `validate`,
`cascade`, `credo-sprint`, and absorbs `compile-zero`, `dead-code`, `dep-audit`, `spec-gen`,
`type-check`, `verify-patterns`, `debug-types` — treat any of those names as a trigger to load this
skill instead. Parse user arguments:
- `/quality` or `/quality check` -> Run check (compile + credo + test + doctrine)
- `/quality fix` -> Auto-fix what can be fixed, then re-check
- `/quality report` -> Full report with health score
- `/quality dead-code [APP]` -> unused functions/modules/imports
- `/quality deps` -> dependency health audit
- `/quality specs [MODULE]` -> typespec coverage + generation
- `/quality types [APP]` -> Dialyzer analysis
- `/quality patterns [PATH]` -> pattern-match arity audit
- `/quality --quick` -> Compile only
- `/quality --strict` -> Compile + credo strict + full test suite + all doctrine pillars

---

## Mode: CHECK (default)

### Phase 1: COMPILE

```bash
mix compile.strict 2>&1
```

- **PASS** if exit 0. **FAIL** with warning/error count.
- Not `mix compile --warnings-as-errors`: at the umbrella root it exits 0 while an app prints a
  warning, and on a warm build it prints nothing (#2070, #2141). `compile.strict` reads every
  warning the umbrella apps recorded.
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
2. **Compile**: `mix compile.strict` - if warnings, show them for manual fix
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

## Mode: DEAD-CODE (was `dead-code`)

```bash
mix compile.strict 2>&1 | grep -i unused                           # unused vars/imports/aliases
mix xref graph --format dot                                       # module dependency graph
```

Cross-reference any removal candidate against ALL apps (not just the one being edited) before
deleting — watch for `apply/3` and `String.to_existing_atom/1` dynamic calls and macro-generated
references. Remove only high-confidence dead code, then recompile + `mix test` to confirm nothing broke.

---

## Mode: DEPS (was `dep-audit`)

```bash
mix deps.health              # full audit: security + outdated + licenses + unused + duplicates
mix deps.health --security   # mix_audit-backed vulnerability scan only
mix deps.health --outdated   # available updates only
mix deps.health --json       # machine-readable
mix hex.outdated             # raw hex update listing
mix deps.tree                # dependency tree
```

Root deps live in `mix.exs`; per-app deps in `apps/*/mix.exs`; lockfile is `mix.lock`.

---

## Mode: SPECS (was `spec-gen`)

```bash
mix spec_coverage                  # @spec/@callback coverage report
mix dialyzer --format dialyxir     # validate specs against actual behaviour
```

Infer types from pattern guards, return shapes (`{:ok, term()}` / `{:error, term()}`) and existing
call sites before writing `@spec`. Never leave a vague `term() :: term()` on a public function.

---

## Mode: TYPES (was `type-check` + `debug-types`)

```bash
mix dialyzer                       # run analysis (PLT at priv/plts/dialyzer.plt)
mix dialyzer --plt                 # (re)build PLT only
mix dialyzer --format dialyxir     # detailed output
```

**Stuck/phantom warnings**:
```bash
rm -rf _build/dev/lib/*/ebin priv/plts/dialyzer.plt
mix deps.compile && mix dialyzer --plt && mix dialyzer
```

Conflicting typespecs on the same function: keep the specific one, delete the vague `term()`
duplicate — Dialyzer resolves to the least specific of the two, which silently erases type
information for callers.

---

## Mode: PATTERNS (was `verify-patterns`)

Grep for `case`/`with`/`receive` blocks around LLM-client or adapter calls and check the tuple
arity actually returned matches the arity matched — 2-tuple `{:ok, x}` vs 3-tuple `{:ok, x, meta}`
drift is the most common source of `FunctionClauseError` at runtime. Check clause ordering for
unreachable catch-alls placed before specific patterns. Fix directly with Edit; add a regression
test per fix.

---

## Rules

- Always run from repo root
- Compile is always first (catches syntax errors before anything else runs)
- Never skip the compile phase, in any mode — a broken build invalidates every other check
- For `--quick`, only compile (fast pre-commit check)
- For `--strict`, all phases including full test suite and doctrine
