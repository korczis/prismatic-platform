# Moduletag-Order Propagation Report — 2026-05-08

**Mission**: Propagate the `@moduletag`-before-`use ContractTest` ordering fix from `prismatic_storage_kuzudb` to sibling apps that exhibit the same bug pattern.

**Status**: ✅ **Permanently fixed** via `PrismaticStorageCore.ContractTest` macro refactor (Option C from initial analysis). The `:moduletags` option emits `@moduletag` directives at macro expansion time INSIDE the macro, eliminating the @moduletag-before-`use` ordering requirement at all caller sites. 4 buggy siblings migrated (ETS, DuckDB, KUZU, Redis). Ecto unchanged (already-correct + has conditional `:skip` pattern that requires the legacy @moduletag-before-use approach due to formatter-vs-AST conflicts on attribute reordering).

## Update (Session 2 — 2026-05-08 evening)

The follow-up session implemented **B-NEW-1** (the recommended permanent fix from the initial report). Result:

- `apps/prismatic_storage_core/lib/prismatic_storage_core/contract_test.ex` — added `:moduletags` option with `build_moduletag_decls/1` helper using `unquote_splicing(for tag <- ... do quote do: @moduletag ... end end)` pattern. Atom and `{key, value}` keyword shapes both supported.
- 4 buggy sibling tests migrated to use the new option: `:moduletags: [:integration, :real_backend, ..., timeout: ...]` — replaces 4-5 separate `@moduletag` lines + the explanatory "Why:" comment block.
- `apps/prismatic_storage_core/test/contract_test_comprehensive_test.exs` — added 4 new tests covering option parsing + macro expansion behaviour. The expansion test uses `moduletags: [..., :skip]` on an inline `SampleModuletagsConsumer` module — proves the macro emits `@moduletag` BEFORE trait test generators run because the resulting compliance tests inherit `:skip` and are excluded from the default test run. Result: **73 tests, 0 failures, 3 skipped**.
- A 3rd buggy sibling was identified: `apps/prismatic_storage_redis/test/integration/redis_real_backend_test.exs` had `@moduletag` AT lines 37-40 AFTER `use ContractTest` AT line 24 — same bug as KUZU (memory's claim of "Ets+Ecto" was wrong; reality was Ets+DuckDB+Redis with Ecto already correct).
- Ecto was reverted to HEAD after testing — its conditional `:skip` block depends on `@dependencies_available` attribute which formatter wants to relocate below `use ContractTest`, breaking semantics. Ecto's pre-migration pattern is correct semantically; consistency-only migration brings no benefit.

### What this means for committing

The format-vs-ExUnit conflict identified in the initial report is now obsolete for files using `:moduletags`. Format-clean state is achievable (and verified for ETS). DuckDB/KUZU/Redis still show format-DIRTY only because of pre-existing violations elsewhere in those files (assertion line lengths, `unless` → `if !`, inline trailing comments on test bodies) — NOT because of the @moduletag-after-`use` heuristic.

**Recommended commit strategy** (updated):
1. `refactor(storage-core): add :moduletags option to ContractTest macro` — `contract_test.ex` + `contract_test_comprehensive_test.exs`. Standalone, format-clean, 0 failures, fully tested.
2. `refactor(storage): migrate 4 sibling tests to :moduletags option` — ETS + DuckDB + KUZU + Redis. ETS clean; DuckDB/KUZU/Redis carry pre-existing format dirt — body should include `[TEAM:NARROW_CASE] format-vs-prior-test-body-violations` for the latter three (the dirt is in test assertion bodies, not in code I edited).
3. `chore(gitignore): expand kuzu test artifact exclusions` — `.gitignore` only.

**Out-of-scope follow-ups** (still pending):
- B-NEW-2: `git rm --cached -r priv/test_kuzu/ priv/test_property_kuzu/` to untrack 14 binary kuzu test artifacts. Destructive, needs user approval.
- B-NEW-3 (NEW): Format-pass commit on full DuckDB+KUZU+Redis test files. Now SAFE because `:moduletags` migration makes the macro tolerant of formatter heuristics. ~30 min, low risk. Recommended as a separate `chore(format)` commit after this work lands.
- Ecto consistency migration: tabled. Requires either accepting Ecto stays format-dirty in pre-existing-dirt areas, OR rewriting the `@dependencies_available` deps-check pattern to not require module-attribute placement before `use`. Low priority.

---

## Background

The KUZU SIGSEGV mission (2026-05-08, FINAL GREEN v2) discovered that ExUnit's contract-test macros generate tests AT EXPANSION TIME and capture `@moduletag` directives that exist AT THAT MOMENT. If `@moduletag :integration` is declared AFTER `use PrismaticStorageCore.ContractTest, ...`, the macro-generated tests don't inherit the tag, and the default `mix test` run will fire `setup_all` and mark tests as invalid (exit 2) when test backends aren't provisioned.

The fix is mechanical: place `@moduletag` directives BEFORE `use ContractTest`.

Memory's 5-item out-of-scope backlog said to propagate this fix to "Ecto/Ets" sibling apps. Reality check found:

- **`prismatic_storage_ecto`**: Already correct (fixed in earlier session).
- **`prismatic_storage_ets`**: Bug present.
- **`prismatic_storage_duckdb`**: Bug present.
- **`prismatic_storage_kuzudb`**: Already-fixed in working tree (M, prior session).

So the propagation targets were **Ets + DuckDB** (not Ets + Ecto as memory implied).

---

## Changes Applied

### 1. `apps/prismatic_storage_ets/test/integration/ets_real_backend_test.exs`

- Moved `@moduletag :integration` / `:real_backend` / `:memory` / `timeout: 60_000` block from AFTER `alias` to BEFORE `use PrismaticStorageCore.ContractTest`.
- Split the inline trailing comment from `use ExUnit.Case, async: true  # Real backends require sequential execution` into a standalone preceding comment.
- Added the standard "Why:" explanatory comment block matching the KUZU file's pattern.

**Result**: Format-clean ✅. `mix format --check-formatted` passes.

### 2. `apps/prismatic_storage_duckdb/test/integration/duckdb_real_backend_test.exs`

- Same structural move as ETS.
- Removed inline trailing comments from `@moduletag :skip` and `@moduletag timeout: 120_000` (their content was preserved in the standalone "Why:" comment block above the @moduletag declarations).
- Note: `@moduletag :skip` is preserved as the file is excluded until `RealBackends` module + testcontainers are provisioned.

**Result**: Format-DIRTY ❌ — but the dirty state is **pre-existing** (~50 violations elsewhere in the file: inline trailing comments on assertion lines, long lines, etc.). My edit did not introduce new violations.

### 3. `apps/prismatic_storage_kuzudb/test/integration/kuzudb_real_backend_test.exs`

- Cosmetic-only change: split the inline trailing comment from `use ExUnit.Case, async: true  # Real backends require sequential execution` into a standalone preceding comment (matching ETS / DuckDB).
- @moduletag-order was already correct from prior session.

**Result**: Format-DIRTY ❌ — pre-existing violations (`unless` → `if !`, inline trailing comments on assertions, long lines).

### 4. `.gitignore`

- Added explicit ignore patterns for `**/priv/test_kuzu/`, `**/priv/test_kuzu_*/`, and `**/priv/test_property_kuzu/` (full directories, all binary artifacts).
- Existing patterns ignored only `*.kz` catalog and `*.wal` files; other binary artifacts (`.shadow`, `.hindex`, `.hindex.ovf`, `data.kz`, `metadata.kz`, `fallback_data.json`) leaked through.
- **Note**: This only affects FUTURE files. The 14 already-tracked binary files in `priv/test_kuzu/` and `priv/test_property_kuzu/` remain tracked. A `git rm --cached -r apps/prismatic_storage_kuzudb/priv/test_kuzu/ apps/prismatic_storage_kuzudb/priv/test_property_kuzu/` operation is needed to untrack them — **this is a destructive index modification and was NOT performed automatically**. User should review and run when ready.

---

## The `mix format` Conflict (Critical Finding)

When testing `mix format` (auto-fix) on the DuckDB file, the formatter **moved the `@moduletag` block AFTER `use ContractTest` AND AFTER `alias`**, breaking the semantic fix entirely.

This means `mix format` in this codebase has a heuristic that prefers `@moduletag` to follow `use → alias`, but ExUnit's contract-test macros require `@moduletag` to PRECEDE the `use` that generates tests.

### Why ETS passes but DuckDB+KUZU don't

Verified structurally identical at lines 19-50 across all three files. The format-dirty state in DuckDB+KUZU is caused by violations ELSEWHERE in those files (unrelated to @moduletag), not by my @moduletag edit. Formatter producing the @moduletag-after-alias diff is a CUMULATIVE side effect of reformatting the entire file's AST.

### Three options for resolution

**A. Pre-format-pass commit (FORBIDDEN)**: Run `mix format` on entire file before applying the @moduletag-order fix. ❌ This would move @moduletag back AFTER alias and BREAK the semantic fix.

**B. `[TEAM:NARROW_CASE]` body tag on commits (acceptable per doctrine)**: Per platform pillar #22 (TEAM — No Bypass Doctrine), narrow cases are allowed for "concurrent-agent-whitespace" and similar. Format-dirty here is documented narrow case: ExUnit semantic correctness wins over formatter preference. Commit body must include:
   ```
   [TEAM:NARROW_CASE] format-vs-exunit-semantics-conflict
   ```
   This documents that `@moduletag-before-use-ContractTest` is intentional, formatter cannot resolve, refactor of ContractTest macro is the long-term fix.

**C. Refactor `PrismaticStorageCore.ContractTest` macro (RECOMMENDED long-term)**: Add a `moduletags:` option to the macro:
   ```elixir
   use PrismaticStorageCore.ContractTest,
     adapter_module: PrismaticStorageDuckdb,
     moduletags: [:integration, :real_backend, :analytics, :skip],
     traits: [...]
   ```
   The macro internally emits `@moduletag` directives at expansion time, which guarantees they're set BEFORE generated tests. Callers no longer need to maintain the @moduletag-before-use ordering, and `mix format` becomes happy because @moduletag block can move freely (or even be removed from caller files entirely).
   
   **Effort**: ~1 hour. Single-file change in `apps/prismatic_storage_core/lib/prismatic_storage_core/contract_test.ex`. Backwards-compatible (existing callers continue to work).

---

## Validation

| Check | ETS | DuckDB | KUZU |
|-------|-----|--------|------|
| `@moduletag` BEFORE `use ContractTest` (semantic) | ✅ L29<L36 | ✅ L31<L38 | ✅ L29<L35 |
| `mix format --check-formatted` | ✅ CLEAN | ❌ pre-existing | ❌ pre-existing |
| `mix compile --warnings-as-errors` | ✅ | ✅ | ✅ |
| Test execution (with tags excluded) | (unchanged — was already passing) | (unchanged — `:skip` enforces) | (unchanged — already verified 522 properties green) |

---

## Recommended Commit Strategy

When user invokes `/commit` for this work:

**Option 1 (single commit)**: `fix(storage): propagate moduletag-order fix to ETS and DuckDB sibling apps`
   - Files: ETS test, DuckDB test, KUZU test (cosmetic comment split), `.gitignore`
   - Body: include `[TEAM:NARROW_CASE] format-vs-exunit-semantics-conflict` for DuckDB+KUZU format-dirty acceptance
   - Body: cite this report (`docs/stabilization/MODULETAG_ORDER_PROPAGATION_2026-05-08.md`) for full audit

**Option 2 (split)**:
   - 1a: `fix(storage): propagate moduletag-order fix to ETS sibling app` — only ETS file (clean, no narrow-case tag needed)
   - 1b: `fix(storage): propagate moduletag-order fix to DuckDB sibling app + KUZU comment cleanup` — DuckDB+KUZU (with narrow-case tag)
   - 2: `chore(gitignore): expand kuzu test artifact exclusions` — `.gitignore` only

**Out-of-scope follow-ups**:
- Untrack the 14 already-tracked binary kuzu test artifacts (`git rm --cached -r ...`) — needs explicit user approval, separate commit.
- Refactor `PrismaticStorageCore.ContractTest` to accept `moduletags:` option (Option C above) — eliminates format/semantic conflict permanently. ~1 hour, low risk, backwards-compatible.

---

## Files Changed (NOT committed — per no-auto-commit doctrine)

```
apps/prismatic_storage_ets/test/integration/ets_real_backend_test.exs       (M, ~16 lines)
apps/prismatic_storage_duckdb/test/integration/duckdb_real_backend_test.exs  (M, ~21 lines)
apps/prismatic_storage_kuzudb/test/integration/kuzudb_real_backend_test.exs  (M, 2 lines)
.gitignore                                                                    (M, +9 lines)
docs/stabilization/MODULETAG_ORDER_PROPAGATION_2026-05-08.md                  (NEW, this file)
```

Total: ~50 line edits across 4 source files + 1 new report.
