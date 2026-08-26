# OLD-side gate-selection baseline — validation-parity comparison

**Repo**: /Users/korczis/dev/prismatic-platform @ `3bc5febcb0` (working tree, 2026-08-17)
**Method**: static read of hook/script/task sources only — nothing executed.
**Scenarios** (S1-S9):

| # | Scenario | Representative staged path |
|---|----------|---------------------------|
| S1 | no changes at all | (empty index) |
| S2 | docs-only | `docs/foo.md` |
| S3 | one Elixir lib file | `apps/prismatic_flatzone/lib/x.ex` |
| S4 | one test file | `apps/prismatic_flatzone/test/x_test.exs` |
| S5 | root mix.exs | `mix.exs` |
| S6 | mix.lock | `mix.lock` |
| S7 | root config | `config/config.exs` |
| S8 | migration | `apps/prismatic/priv/repo/migrations/x.exs` |
| S9 | JS/HEEx | `apps/prismatic_web/assets/js/x.js` **or** `apps/prismatic_web/lib/prismatic_web/live/x.html.heex` |

Legend: **RUN** = executes and does real work · **RUN-∅** = executes but its file filter yields an empty set (pure overhead, cannot fail on the change) · **SKIP** = not executed · **COND** = conditional (reason in cell) · **WASTE** = step's scope is whole-repo while the change cannot affect its verdict.

---

## Surface A — `.githooks/pre-commit`

### A.0 Global gates (before any layer)

- **Merge/rebase in progress** → whole hook exits 0 (`.githooks/pre-commit:38-42`). Applies to all scenarios; assumed *not* in effect below.
- **Empty index** → `STAGED_FILES=$(git diff --cached --name-only)`; if empty, `echo "No changes to validate"; exit 0` (`.githooks/pre-commit:44-48`). **S1 terminates here — every layer below is SKIP for S1.**
- Escape hatches (assumed unset): `SKIP_PRECOMMIT_LAYER2=1` skips Layer 2 (`:90-91`); mix unavailable skips Layers 2-3 (`:92,122-124`).

### A.1 Main table

| Scenario | L1 ZERO/SEAL grep | L2 `mix check.precommit` (14 steps, below) | L3 OSINT tests | L3a AI review gate | L4 CZE | L5 BURL | L6 CDUP |
|---|---|---|---|---|---|---|---|
| S1 no change | SKIP (early exit `:44-48`) | SKIP | SKIP | SKIP | SKIP | SKIP | SKIP |
| S2 docs | RUN-∅ — loop iterates, `.md` fails `*.ex|*.exs` test (`:56`) | RUN — **WASTE** (see A.2) | SKIP — regex no match (`:105`) | RUN — reviews staged diff, no docs-only skip (`03-ai-review-gate:33-38`; `aiad-commit-gate.sh:355-358` reviews `--staged`) | RUN-∅ — `docs/*.md` not in whitelist (P0/P1/P2 patterns `44-cze:62-68`), early `exit 0` at `:72-74` | RUN-∅ — not promo template/static JS (`47-burl:25-27,44`) | RUN-∅ — not under `prismatic_web/{live,components}` (`48-cdup:25-31,45`) |
| S3 lib .ex | **RUN** — matches `*.ex` + `lib/` + not `test/` (`:56-72`); ZERO `String.to_atom(` + SEAL secret regex on **added lines only** (`git diff --cached … grep "^+"`, `:59,66`) | RUN — doctrines --changed actually scans the file | SKIP | RUN | RUN-∅ | RUN-∅ | RUN-∅ (flatzone ≠ prismatic_web live/components) |
| S4 test .exs | RUN-∅ — `*.exs` matches (`:56`) but path lacks `lib/` → both inner ifs false (`:58,65`) | RUN — **mostly WASTE** (compile never touches test files) | SKIP | RUN | RUN-∅ | RUN-∅ | RUN-∅ |
| S5 mix.exs | RUN-∅ — `*.exs` matches, no `lib/` in path (`:58,65`) | RUN — DEPS pillar engages (A.2) | SKIP | RUN | RUN-∅ | RUN-∅ | RUN-∅ |
| S6 mix.lock | RUN-∅ — `.lock` fails extension test (`:56`) | RUN — **COND**: `compile --force` may abort with "unchecked dependencies" if `deps.get` not run after lock edit (standard Mix behavior) | SKIP | RUN | RUN-∅ | RUN-∅ | RUN-∅ |
| S7 config.exs | RUN-∅ — `*.exs` matches, no `lib/` (`:58,65`) | RUN — **WASTE** except compile (config genuinely recompiles everything) | SKIP | RUN | RUN-∅ | RUN-∅ | RUN-∅ |
| S8 migration | RUN-∅ — `*.exs` matches, `priv/repo/...` has no `lib/` (`:58,65`) | RUN — **mostly WASTE** (migrations not compiled by `mix compile`) | SKIP | RUN | RUN-∅ | RUN-∅ | RUN-∅ |
| S9 JS/HEEx | RUN-∅ — `.js`/`.heex` fail `*.ex|*.exs` test (`:56`) | RUN — heex variant recompiles owning module; JS variant is untouched by every mix step → **WASTE** for JS | SKIP | RUN | RUN-∅ | RUN-∅ | **COND**: heex under `live/` matches `file_in_scope` glob (no extension check, `48-cdup:27`) → diff scanned for reserved defs (finds none in a template); JS variant RUN-∅ |

**Layer 3 (OSINT) trigger regex** (`.githooks/pre-commit:105`): `osint|tool_detail|tool_registry|toolbox|category_live` — plain substring match over staged **paths**. None of S1-S9 match. When it fires it runs 5 fixed `prismatic_osint_core` test files (`:107-112`), regardless of what changed. (Breadth note: even `docs/osint-guide.md` would trigger it.)

**Layer 3a (AI review gate)**: runs for every scenario with a non-empty index; the wrapper explicitly refuses to pre-filter by file type ("pre-filtering here would re-introduce a fail-open path", `03-ai-review-gate:33-36`) and `exec`s `scripts/hooks/aiad-commit-gate.sh pre-commit`, which reviews the staged index (`aiad-commit-gate.sh:355-358`). Cost class ~15-25 min. **For S2/S4/S8/S9-js this is the single most expensive scenario-invariant step.**

### A.2 Layer 2 — `mix check.precommit` step list (root `mix.exs:530-554`) × scope

The alias is invoked at `.githooks/pre-commit:94`. Steps in order:

| # | Step (mix.exs line) | Scope | S1 | S2 | S3 | S4 | S5 | S6 | S7 | S8 | S9 |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 1 | `format --check-formatted` (`:531`) | **whole repo** (root `.formatter.exs` inputs) | — | RUN WASTE | RUN | RUN | RUN | RUN WASTE | RUN | RUN WASTE | RUN WASTE |
| 2 | `compile --warnings-as-errors --force` (`:532`) | **whole repo, forced full recompile of all 98 apps** | — | RUN **WASTE** | RUN (waste vs incremental — `--force` rebuilds untouched apps) | RUN **WASTE** | RUN (root mix.exs itself doesn't invalidate child manifests, but `--force` recompiles everything anyway) | RUN COND (lock drift → "unchecked deps" abort) | RUN (legitimately full: shared config invalidates all apps) | RUN **WASTE** | heex: RUN (owning module) + forced rest WASTE; js: RUN **WASTE** |
| 3 | `check.doctrines --changed --pillar zero,seal,perf,hygiene,nmnd,tach,deps,rdme` (`:533`) | **staged files** — `Helpers.staged_files()` = `git diff --cached --name-only --diff-filter=ACM` (`doctrines.ex:144-150`, `helpers.ex:30-40`) | — | see A.3 | see A.3 | see A.3 | see A.3 | see A.3 | see A.3 | see A.3 | see A.3 |
| 4 | `promo.fix_links --check` (`:534`) | **full promo content tree** — alias omits `--staged`, so `list_files(content_dir, …)` walks everything (`promo.fix_links.ex:73-93`) | — | RUN WASTE | RUN WASTE | RUN WASTE | RUN WASTE | RUN WASTE | RUN WASTE | RUN WASTE | RUN WASTE |
| 5 | `promo.check_anchors --check --quiet` (`:535`) | full `apps/prismatic_web/priv/content/**/*.md` walk (`promo.check_anchors.ex:7`) | — | RUN WASTE | RUN WASTE | RUN WASTE | RUN WASTE | RUN WASTE | RUN WASTE | RUN WASTE | RUN WASTE |
| 6 | `validate-promo-broken-refs.sh check` (`:536`) | **full content scan** ratchet vs `.aiad/baselines/promo-broken-refs.count` (script header `:1-16`) | — | RUN WASTE | RUN WASTE | RUN WASTE | RUN WASTE | RUN WASTE | RUN WASTE | RUN WASTE | RUN WASTE |
| 7 | `validate-fllm-fouc.sh check` (`:537`) | full promo template ratchet (header `:1-15`) | — | RUN WASTE | RUN WASTE | RUN WASTE | RUN WASTE | RUN WASTE | RUN WASTE | RUN WASTE | RUN WASTE |
| 8 | `validate-zero-bare-rescue.sh check` (`:538`) | **FULL TREE** `apps/*/{lib,test}` ratchet vs baseline; header states it "runs the FULL TREE" while the mix pillar handles staged diffs (script `:1-27`) | — | RUN WASTE | RUN WASTE | RUN WASTE | RUN WASTE | RUN WASTE | RUN WASTE | RUN WASTE | RUN WASTE |
| 9 | `validate-tach-missing-tests.sh check` (`:539`) | FULL TREE lib-vs-test symmetry ratchet (script `:1-25`) | — | RUN WASTE | RUN WASTE | RUN (only step besides pillar TACH that could relate to a lib/test pair) | RUN WASTE | RUN WASTE | RUN WASTE | RUN WASTE | RUN WASTE |
| 10 | `validate-set-e-arithmetic.sh check` (`:542`) | shell-script tree scan | — | RUN WASTE | RUN WASTE | RUN WASTE | RUN WASTE | RUN WASTE | RUN WASTE | RUN WASTE | RUN WASTE |
| 11 | `validate-decision-pipeline-audit.sh check \|\| true` (`:545`) | full scan, **advisory** (masked with `\|\| true`) | — | RUN adv | RUN adv | RUN adv | RUN adv | RUN adv | RUN adv | RUN adv | RUN adv |
| 12 | `validate-i18n-audit.sh check \|\| true` (`:548`) | full scan, **advisory** | — | RUN adv | RUN adv | RUN adv | RUN adv | RUN adv | RUN adv | RUN adv | RUN adv |
| 13 | `dd.cases.validate --quiet` (`:552`) | all `cases/<slug>/manifest.json` via `cases/index.yaml` (comment `:549-551`) | — | RUN WASTE | RUN WASTE | RUN WASTE | RUN WASTE | RUN WASTE | RUN WASTE | RUN WASTE | RUN WASTE |
| 14 | `truth.validate` (`:553`, deliberately last per comment `:527-529`) | repo-wide doc-claim validation, regenerates quality-dna JSON | — | RUN | RUN WASTE | RUN WASTE | RUN WASTE | RUN WASTE | RUN WASTE | RUN WASTE | RUN WASTE |

Note the hook's own header (`.githooks/pre-commit:83-89`) documents Layer 2 as only 5 checks — the alias actually runs 14. Also the hook comment lists the pillar set as `…TACH/DOCS/DEPS/RDME` (`:88`) but the alias passes `…nmnd,tach,deps,rdme` — **DOCS is not in the pre-commit pillar set** (`mix.exs:533`).

### A.3 Step 3 detail — `check.doctrines --changed` per-pillar scope × scenario

File-set = staged paths (`helpers.ex:30-40`). Pillar filters (evidence):
- **zero/seal/perf/nmnd**: `Helpers.lib_files_only(files)` → only `.ex` files containing `/lib/`, exclusions apply (`zero.ex:80-84`, `seal.ex:146-151`, `perf.ex:31-36`, `nmnd.ex:26-31`; filter at `helpers.ex:64-70`). In `--changed` mode only **added lines** are scanned (`zero.ex:96-100`, `seal.ex:160-166`).
- **tach**: same filter; returns `:ok` immediately when no lib files staged (`tach.ex:17-27`); otherwise demands sibling `*_test.exs` (`tach.ex:35-39`).
- **deps**: filters staged set to paths ending `mix.exs` (`deps.ex:13-17`); if none *and files non-empty* → `:ok` skip (`deps.ex:19-21`); **if the staged list is empty it scans ALL `apps/*/mix.exs`** (`deps.ex:23`).
- **rdme**: maps staged files to `apps/<app>/` prefixes; **if no staged file lives under `apps/` it falls back to ALL app dirs** (`rdme.ex:58-74`, fallback at `:71`) — README-presence check across all 98 apps. Freshness checks skipped in `--changed` mode (`rdme.ex:76-79`).
- **hygiene**: ignores the passed list, re-fetches **all** staged files itself and scans them for OS-metadata junk, plus an unconditional repo-level `.gitignore` check (`hygiene.ex:59-88`, gitignore at `:67`).

| Scenario | zero/seal/perf/nmnd | tach | deps | rdme | hygiene |
|---|---|---|---|---|---|
| S1 | — (never reached; hook exited) | — | — | — | — |
| S2 docs | RUN-∅ (`.md` filtered out) | :ok (`tach.ex:20-21`) | :ok — no mix.exs staged (`deps.ex:19-21`) | **RUN whole-repo** — no `apps/` prefix → fallback to ALL app dirs (`rdme.ex:71`) **WASTE** | RUN on `docs/foo.md` + gitignore check |
| S3 lib .ex | **RUN** — added lines of `x.ex` scanned | **RUN** — demands `apps/prismatic_flatzone/test/x_test.exs` | :ok | RUN — `apps/prismatic_flatzone` only | RUN on the file + gitignore |
| S4 test .exs | RUN-∅ (`/test/` + `.exs` excluded by `helpers.ex:64-70`) | :ok | :ok | RUN — `apps/prismatic_flatzone` only | RUN on the file + gitignore |
| S5 mix.exs | RUN-∅ | :ok | **RUN** — root `mix.exs` matches `ends_with "mix.exs"` → checked (`deps.ex:16,23`) | **RUN whole-repo** — `mix.exs` has no `apps/` prefix → ALL app dirs (`rdme.ex:71`) | RUN on the file + gitignore |
| S6 mix.lock | RUN-∅ | :ok | **:ok — mix.lock never triggers DEPS** (`.lock` fails `ends_with "mix.exs"`, `deps.ex:16,19-21`) | **RUN whole-repo** — fallback to ALL apps (`rdme.ex:71`) | RUN on the file + gitignore |
| S7 config.exs | RUN-∅ | :ok | :ok | **RUN whole-repo** — fallback to ALL apps (`rdme.ex:71`) | RUN on the file + gitignore |
| S8 migration | RUN-∅ (`priv/` path lacks `/lib/`) | :ok | :ok | RUN — `apps/prismatic` only | RUN on the file + gitignore |
| S9 JS/HEEx | RUN-∅ (`.js`/`.heex` fail `.ex` extension check) | :ok | :ok | RUN — `apps/prismatic_web` only | RUN on the file + gitignore |

---

## Surface B — `scripts/ci/quality-fast.sh`

Three steps, all executed top-to-bottom regardless of scenario (no early exit for an empty change set):

| Scenario | Step 1 `mix format --check-formatted` (`:38-47`) | Step 2 `mix compile --warnings-as-errors` (`:50-55`) | Step 3 ZERO grep on staged/changed `.ex(s)` lib files (`:57-78`) |
|---|---|---|---|
| S1 | RUN — **whole repo, WASTE** | RUN — incremental (no `--force`), effectively no-op graph check | RUN-∅ — `STAGED` empty (`:59`) |
| S2 docs | RUN whole repo **WASTE** | RUN — no Elixir change → no-op **WASTE** | RUN-∅ (`.md` fails `*.ex\|*.exs`, `:64`) |
| S3 lib .ex | RUN whole repo | RUN — incremental, compiles the changed module (correctly scoped, unlike Surface A's `--force`) | **RUN** — added-lines `String.to_atom(` grep (`:66`) |
| S4 test | RUN whole repo | RUN — no-op (test files not compiled) **WASTE** | RUN-∅ — path lacks `lib/` (`:65`) |
| S5 mix.exs | RUN whole repo | RUN — root mix.exs does not invalidate child manifests → near no-op | RUN-∅ (`:65`) |
| S6 mix.lock | RUN whole repo | RUN **COND** — aborts on unchecked deps if lock drifted; else full rebuild of affected deps + dependents | RUN-∅ (`:56/:64` extension fail) |
| S7 config | RUN whole repo | RUN — full recompile of all apps (shared `config_path` ⇒ `Mix.Project.config_mtime()` newer than manifests — standard Mix semantics) | RUN-∅ (`:65`) |
| S8 migration | RUN whole repo | RUN — no-op **WASTE** | RUN-∅ (`:65`) |
| S9 JS/HEEx | RUN whole repo | heex: RUN — recompiles owning LiveView module (`@external_resource` tracking); js: no-op **WASTE** | RUN-∅ (`:64`) |

Findings specific to this surface:
- **SEAL scan is dead code**: `SEAL_HITS` is initialized (`:61`) and reported (`:75-77`) but **never incremented** — there is no SEAL grep in the loop (`:63-72`). The pass line "doctrine grep (ZERO:0 SEAL:0)" is structurally always SEAL:0.
- **Header/implementation mismatch**: header claims "changed files only via `--no-protocol-consolidation`" (`:7`) — the actual command (`:51`) passes no such flag.
- **Header claims "invoked by pre-commit hook"** (`:3`) — false: `.githooks/pre-commit` calls `mix check.precommit` directly (`:94`); repo-wide grep shows quality-fast.sh referenced only by `install-hooks.sh` and the parity self-tests.
- Fallback scope: with an empty index, `STAGED` falls back to `git diff --name-only HEAD` (`:59`) — unstaged edits are grepped too, wider than Surface A's staged-only Layer 1.

---

## Surface C — `scripts/ci/quality-full.sh` via pre-push → `quality-merge-result.sh`

**Invocation chain**: `.githooks/pre-push:225-238` runs `scripts/ci/quality-merge-result.sh` (fail-closed if missing, `:240-269`; bypass `SKIP_MERGE_RESULT_CHECK=1` is audited, `:209-219`). That script fetches origin/main, creates a temp worktree at origin/main, does `git merge --no-commit --no-ff <branch sha>` (`quality-merge-result.sh:100-176`), then runs `quality-full.sh` **inside the merge worktree** (`:219-239`), with `SKIP_TESTS` inherited from `SKIP_MERGE_RESULT_TESTS` (pre-push `:229`, default 0 → tests run).

**Every step of quality-full.sh runs for every scenario** — the script has no change-detection whatsoever. The scenario only influences (a) what the merge stages into the worktree index, which is the *only* thing Step 4's inner `check.doctrines --changed` sees, and (b) what `mix test` exercises.

| Step (quality-full.sh line) | Scope | S1…S9 behavior |
|---|---|---|
| Preamble: fetch + worktree + `--no-commit` merge + `mix deps.get` (`quality-merge-result.sh:79-217`) | branch-vs-origin/main | RUN for all. S1 (zero-delta branch): merge stages nothing; explicitly reported, not blocked (`:206-213`) — the gate then validates **origin/main's own tree**. |
| 1 `mix format --check-formatted` (`:37`) | whole repo | RUN, invariant |
| 2 `mix compile --warnings-as-errors` (`:45`) | whole repo, incremental — but the merge worktree is **fresh**, so this is a from-scratch full build for every scenario | RUN, invariant |
| 3 `mix check.doctrines` (`:53`) | **no `--changed`, no `--pillar`** → ALL 20 pillars (`doctrines.ex:50`) over ALL `apps/*/lib/**/*.ex` (`doctrines.ex:144-149` → `helpers.ex:46-48`). NB: script comment says "all 24 pillars" (`:51`) — actual is 20. | RUN, invariant — **WASTE** relative to any single-file scenario, but this is the intended full-scan |
| 4 `mix check.precommit` (`:61`) | the full 14-step alias again (see A.2) — format+compile re-run (compile now *not* `--force`-clean since Step 2 built), plus the one scope-sensitive part: inner `check.doctrines --changed` reads `git diff --cached` of the merge worktree, where `merge --no-commit` **left the branch's whole diff vs origin/main staged** — so per-pillar behavior follows table A.3 with "staged" = the branch's full delta | RUN, per-scenario scoping = A.3 |
| 5 `mix credo --strict` (`:69`) | whole repo | RUN, invariant |
| 6 `mix truth.validate` (`:77`) | repo-wide (already ran inside Step 4 as well — duplicate) | RUN, invariant |
| 7 `mix quality.gates` (`:85`) | whole repo | RUN, invariant |
| 8 `mix sobelow --config` (`:93`) | whole repo security scan | RUN, invariant |
| 9 `mix deps.audit` (`:102`) | mix.lock dependency CVE audit | RUN, invariant (only step whose subject matter is S6-specific, yet it runs for all) |
| 10 `mix test` (`:109-118`) | **whole umbrella, no exclusions** (unlike `check.ci`'s `--exclude integration…`, `mix.exs:583`) | RUN unless `SKIP_TESTS=1`; invariant |

**WASTE verdict for Surface C**: by design 9 of 10 steps are whole-repo and scenario-invariant; for S2 (docs) and S9-js the entire ~full-CI cost (fresh compile + 20-pillar scan + credo strict + full test suite) is spent on a change no step except hygiene/format can even see. Additionally Step 4 duplicates Steps 1, 2, 6 and half of 3.

---

## Surface D — `scripts/wt/operations.sh wt_test`, layers `fast` and `standard`

`wt_test` (`operations.sh:584-669`): every layer runs `mix format --check-formatted` (`:625`) then `mix compile --warnings-as-errors` (`:627`, only if format passed). Layer `standard` (the default, `:601`) additionally runs `mix test --stale` (`:630-636`; `full` layer would run plain `mix test`, `:632`). Runs inside the worktree with isolated `MIX_BUILD_PATH` (`:573`), so a fresh worktree's first compile is full regardless of scenario.

`mix test --stale` semantics (standard Mix): first-ever `--stale` run in a build dir runs **all** tests; afterwards it selects test files whose own mtime changed or which reference recompiled modules. Steady-state per scenario:

| Scenario | fast: format (`:625`) | fast: compile (`:627`) | standard adds: `mix test --stale` (`:634`) |
|---|---|---|---|
| S1 | RUN whole repo **WASTE** | RUN no-op | RUN-∅ — nothing stale → 0 tests (COND: first `--stale` run in a fresh worktree runs the whole suite) |
| S2 docs | RUN whole repo **WASTE** | RUN no-op **WASTE** | RUN-∅ — no module recompiled, no test file touched → 0 tests |
| S3 lib .ex | RUN whole repo | RUN — recompiles `x.ex` (+ transitive dependents) | **RUN targeted** — test files referencing the recompiled module(s) |
| S4 test .exs | RUN whole repo | RUN no-op | **RUN targeted** — the modified `x_test.exs` itself is stale (mtime newer than manifest) |
| S5 mix.exs | RUN whole repo | RUN — root umbrella mix.exs is not in any child's `config_mtime` set → near no-op | RUN-∅ — no recompilation → ~0 tests (root-alias-only changes invisible to `--stale`) |
| S6 mix.lock | RUN whole repo | RUN **COND** — "unchecked dependencies" abort if `deps.get` pending; else changed dep + all dependent apps recompile (`lockfile: ../../mix.lock` is in every child's `config_mtime`) | **RUN broad→full** — recompiled dep ripples staleness across most referencing test files; cosmetic lock change → 0 |
| S7 config.exs | RUN whole repo | RUN — **full recompile of all apps** (shared config newer than every manifest) | **RUN ≈ full suite** — effectively everything is stale; `--stale` gives no savings here |
| S8 migration | RUN whole repo **WASTE** | RUN no-op **WASTE** (`priv/` scripts not compiled) | RUN-∅ — 0 tests; **gap**: a migration change runs no test at either layer |
| S9 JS/HEEx | RUN whole repo | heex: RUN — owning module recompiles via `@external_resource`; js: no-op **WASTE** (no esbuild/tailwind step in wt_test) | heex: RUN targeted (tests referencing the recompiled view); js: RUN-∅ — **gap**: JS change exercises nothing |

Note: the help text calls `standard` "targeted tests on changed **apps**" (`:591`) — the implementation is module-reference-based `--stale` (`:634`), not app-scoped; those differ for cross-app module references.

---

## Scenario-invariant steps (run identically for every scenario that reaches them)

Surface A — invariant for S2-S9 (S1 exits early at `.githooks/pre-commit:44-48`):
1. `mix format --check-formatted` — whole repo (`mix.exs:531`).
2. `mix compile --warnings-as-errors --force` — forced full rebuild of all apps (`mix.exs:532`).
3. Both promo scans — full content tree (`mix.exs:534-535`; scope: `promo.fix_links.ex:86-93` without `--staged`, `promo.check_anchors.ex:7`).
4. All 7 `validate-*.sh` ratchets/audits — full-tree scans vs `.aiad/baselines/*` (`mix.exs:536-548`; e.g. `validate-zero-bare-rescue.sh:22-27` "runs the FULL TREE").
5. `dd.cases.validate --quiet` (`mix.exs:552`) and `truth.validate` (`mix.exs:553`).
6. Doctrine pillar **hygiene** — always scans all staged files + repo `.gitignore` (`hygiene.ex:59-88`).
7. AI review gate — every commit's staged diff, no file-type filter (`.githooks/pre-commit:141-143`, `03-ai-review-gate:33-38`, `aiad-commit-gate.sh:355-358`).
8. CZE/BURL/CDUP sub-hooks execute but early-exit on empty target sets for all 9 scenarios (`44-cze:70-74`, `47-burl:40-44`, `48-cdup:41-45`) — except the S9-heex CDUP edge (`48-cdup:27`).

Surface B — all three steps invariant in *execution* (`quality-fast.sh:38-78`); only Step 3's grep hits vary (and only S3 can produce one).

Surface C — the whole pipeline is invariant: `quality-merge-result.sh` preamble (`:79-239`) + quality-full Steps 1-3 and 5-10 (`quality-full.sh:37-118`). The single scope-sensitive element is Step 4's inner `check.doctrines --changed` reading the merge-staged index (`mix.exs:533` + `helpers.ex:30-40`).

Surface D — format + compile invariant (`operations.sh:625-627`); only `mix test --stale` selection varies (`:634`).

---

## WASTE summary (worst offenders per scenario)

| Scenario | Wasteful whole-repo work it pays for anyway |
|---|---|
| S1 | A: none (early exit). B: whole-repo format. C: entire full gate incl. fresh compile + full `mix test` on a zero-delta merge. D: whole-repo format. |
| S2 docs | A: **forced full recompile** (`mix.exs:532`), 7 full-tree ratchets, promo scans, dd.cases, AI review gate (~15-25 min), RDME fallback to all 98 apps (`rdme.ex:71`). C: everything. Only truth.validate/CZE-class checks are even topically related. |
| S3 lib .ex | A: `--force` rebuilds 97 untouched apps; full-tree ratchets duplicate what the staged-scoped pillars already checked. |
| S4 test | A: forced full recompile touches nothing the change affects; full ratchet suite. D is the only surface with a correctly-scoped response (`--stale` runs the file). |
| S5 mix.exs | A: full ratchets + RDME-all-apps fallback; forced recompile (incremental would be near no-op). |
| S6 mix.lock | A: forced full recompile + ratchets; DEPS pillar silently *not* engaged (`deps.ex:16`) — the only lock-relevant check in any surface is quality-full Step 9 `deps.audit`. |
| S7 config | A: ratchets/promo/dd waste; compile cost is legitimate (all apps genuinely invalidated). |
| S8 migration | A: forced full recompile + full ratchets for a file no gate compiles or tests; D runs zero tests — migrations are effectively unvalidated below Surface C's full `mix test`. |
| S9 JS | A: forced full recompile + ratchets for a file **no step in any surface parses** (no esbuild/eslint/asset step anywhere in A/B/D; C only via full `mix test` if a test shells out). heex variant at least recompiles + stales its module. |

---

## Defects / asymmetries observed while reading (relevant to parity design)

1. `quality-fast.sh` SEAL counter is dead (`:61` init, `:74-77` report, no increment) — its "SEAL:0" pass is vacuous.
2. `quality-fast.sh` header lies twice: `--no-protocol-consolidation` claim (`:7` vs `:51`) and "invoked by pre-commit hook" (`:3` — the hook calls `mix check.precommit` instead, `.githooks/pre-commit:94`).
3. `quality-full.sh:51` says "all 24 pillars"; `mix check.doctrines` implements 20 (`doctrines.ex:50`).
4. `.githooks/pre-commit:83-89` documents Layer 2 as 5 checks / pillar set including DOCS; actual alias = 14 steps, pillar set has NMND not DOCS (`mix.exs:530-554`).
5. RDME `--changed` fallback: any commit with no `apps/`-prefixed file (docs, root mix.exs, mix.lock, config) triggers an all-apps README presence sweep (`rdme.ex:71`).
6. DEPS pillar with an *empty* staged list scans every `apps/*/mix.exs` (`deps.ex:23`) — relevant in the merge-worktree context of Surface C when a branch's delta contains no files (S1), where `--changed` yields `[]`.
7. CDUP scope glob has no extension filter (`48-cdup:27`) — staged `.heex` under `live/` is scanned; harmless but asymmetric with its `--full-scan` mode which filters `-name '*.ex'` (`:37-38`).
8. mix.lock changes bypass every dependency-specific check until Surface C Step 9 (`deps.audit`, `quality-full.sh:102`).
9. `quality-full.sh` Step 4 re-runs format, compile, truth.validate and a doctrine subset already covered by Steps 1-3/6 — four duplicated whole-repo passes per push.
