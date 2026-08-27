# EPIC 7 — Gate Granularity Audit

Read-only audit of `/Users/korczis/dev/prismatic-platform` (root repo), 2026-08-20.
Canonical graph read from `/Users/korczis/dev/prismatic-worktrees/claude-epic7-turnaround-20260820-172247/apps/prismatic_dev/lib/prismatic_dev/validation/{profiles.ex,node.ex}`.
Execution map input: `epic7-residual-paths.md` (same scratchpad).

**No `mix` was run.** Every claim below is static (file read / grep / git-free filesystem inspection).
Items that could not be settled statically are marked **ASSUMPTION**.

---

## 0. Scope-class vocabulary

Proposed values for a new `Node.scope_class` field (`node.ex:25-37` defstruct):

| Class | Meaning | Safe input narrowing |
|---|---|---|
| `changed-file scoped` | Invariant is decidable from one file's bytes. Union over files == whole-tree result. | file list |
| `affected-app scoped` | Invariant is decidable per OTP app / per compile unit. | app list (`--app`, `apps/X/…` paths) |
| `repository-global` | Invariant is a property of the whole tree (a count, a registry, a link graph, a cross-file consistency rule). Narrowing changes the answer. | none |
| `git-event-specific` | Input is a git object (staged index, commit message, ref list), not the tree. | n/a — bound to the event |
| `release-only` | Cost/semantics only justified at release/merge boundary. | n/a |

---

## 1. Headline findings

1. **`check.doctrines` dispatches 20 pillar modules, not 24.**
   `@pillar_modules` map at `apps/prismatic/lib/mix/tasks/check/doctrines.ex:84-105` has exactly 20 entries.
   `apps/prismatic/lib/mix/tasks/check/doctrines/` holds 23 `.ex` files; the 3 non-pillars are
   `helpers.ex`, `doctest_analyzer.ex`, and **`mloc.ex` — a fully-implemented pillar that is never dispatched**
   (`grep -n mloc doctrines.ex` → no hits). Its companion hook `.githooks/pre-commit.d/49-mloc-migration-locality-check`
   is also unwired (`grep -n 49-mloc .githooks/pre-commit` → no hits). The "24" in the source report
   is not reproducible against this tree.

2. **Six of the eight pre-commit pillars silently ignore `--changed` at the file level.**
   `docs`, `otel`, `m5m`, `nwb`, `nmsc`, `nmnd` all declare `defp check_file(file, _opts)` and read
   `Helpers.read_file(file)` — the **working tree**, whole file — never `Helpers.staged_content/1` or
   `Helpers.scannable_lines/2`. Of these, `nmnd` is in the pre-commit pillar set. See §3.

3. **`mix format --check-formatted` is NOT safely per-file in this repo.**
   Quokka is declared only in the **root** `.formatter.exs:3` plugin list. Of the 48 app-level
   `.formatter.exs` files, exactly **1** lists Quokka. Running the formatter from an app subdirectory
   therefore applies a different plugin chain than running it from the root — so a file list is safe
   only if the invocation stays at the repo root. See §4.1.

4. **The AI review gate has no caching of any kind, and does not record diff identity.**
   `scripts/hooks/aiad-commit-gate.sh` re-runs the full LLM review on every attempt. The audit ledger
   records the **parent commit sha**, not a hash of the reviewed diff (`aiad-commit-gate.sh:283-292`),
   so an identical staged diff is indistinguishable from a different one. See §4.13.

5. **648 root-level `*_test.exs` files exist and none are ever run** (memory said 620 — the real
   count is 648). There is no `test/test_helper.exs` and no `test_paths:` in `mix.exs`. See §5.3.

6. **`mix quality.gates_fast` also shells out to `compile --force`**
   (`apps/prismatic/lib/mix/tasks/quality/gates_fast.ex:168-170`), a forced full recompile the
   residual-paths report's compile census does not attribute to it (it is counted only as
   "boots BEAM"). This is a **7th** compile path on the push chain.

---

## 2. PART A — `check.doctrines` pillar classification

### 2.1 Runner and `--changed` mechanics

| Aspect | Evidence |
|---|---|
| Runner | `apps/prismatic/lib/mix/tasks/check/doctrines.ex:107-147` (`Mix.Tasks.Check.Doctrines.run/1`) |
| Dispatch map | `doctrines.ex:84-105` — 20 pillars |
| Pillar selection | `doctrines.ex:157-168` (`--pillar a,b,c`, filtered against `@all_pillars`) |
| File collection | `doctrines.ex:149-155` — `--changed` → `Helpers.staged_files()`, else `Helpers.all_lib_files()` |
| `--changed` git command | `helpers.ex:31-33` — `git diff --cached --name-only --diff-filter=ACM` |
| **Base of `--changed`** | **The index vs `HEAD`.** Not a merge-base, not `origin/main`. Purely "what is staged right now". |
| Full-mode file set | `helpers.ex:47` — `Path.wildcard("apps/*/lib/**/*.ex")` |
| Line-level narrowing | `helpers.ex:186-191` (`changed_line_numbers/1` → `git diff --cached -U0 <file>`), `helpers.ex:272-293` (`scannable_lines/2`), `helpers.ex:342-350` (`only_changed_lines/3`) |
| Index-vs-worktree correctness | `helpers.ex:299-305` (`staged_content/1` → `git show :<file>`) — correct where used |
| Timing instrumentation | **None.** `grep -l "System.monotonic_time\|:timer.tc\|elapsed"` across all pillar modules + `doctrines.ex` → zero hits. All cost figures below are structural, marked **ASSUMPTION**. |

The two pillar sets in `mix.exs`:
- pre-commit (8): `zero,seal,perf,hygiene,nmnd,tach,deps,rdme` — `mix.exs:555`
- CI (17): `zero,seal,perf,hygiene,nmnd,tach,docs,deps,rdme,nwb,fllm,otel,m5m,nclb,gitl,know,nllb` — `mix.exs:573`

3 of the 20 dispatched pillars appear in **neither** list: `nmsc`, `orch`, `team`.

### 2.2 Per-pillar table

Legend for "`--changed` honored": **line** = narrows to added lines; **file** = narrows to staged file set only;
**app** = narrows to changed apps; **skip** = disables itself; **none** = argument accepted and discarded.

| # | Pillar | File:line of `check/2` | Scans | `--changed` honored | Invariant locality | Scope class | Cost (ASSUMPTION) |
|---|---|---|---|---|---|---|---|
| 1 | `zero` | `doctrines/zero.ex:80` | `lib_files_only(files)` | **line** (`zero.ex:104` → `scannable_lines`) | banned-pattern grep, line-local, index-correct | `changed-file scoped` | low |
| 2 | `seal` | `doctrines/seal.ex:146` | `lib_files_only(files)` | **line** (`seal.ex:164` `scan_source` + `only_changed_lines`) | banned-pattern grep + secret scan, line-local | `changed-file scoped` | low |
| 3 | `perf` | `doctrines/perf.ex:31` | `lib_files_only(files)` | **line** (`perf.ex:50` `scan_source` + `perf.ex:60` `only_changed_lines`) | AST-ish context scan, file-local | `changed-file scoped` | low-med |
| 4 | `hygiene` | `doctrines/hygiene.ex:59` | **branches**: staged list vs `git ls-files` + `find` worktree | **file** (`hygiene.ex:60-64`) | *mixed*: junk-file scan is file-local, **but `check_gitignore/0` (`hygiene.ex:107`) always runs** | **`repository-global`** (gitignore arm) | low |
| 5 | `nmnd` | `doctrines/nmnd.ex:26` | `lib_files_only(files)` | **none** — `check_file(file, _opts)` `nmnd.ex:33`, reads `read_file` (worktree) | banned-pattern grep, file-local | `changed-file scoped` | low |
| 6 | `tach` | `doctrines/tach.ex:17` | `lib_files_only(files)` | **file** (no line narrowing; `check_file(file, _opts)` `tach.ex:29`) | needs sibling `_test.exs` **existence** → reads outside the changed file | `changed-file scoped` (+fs probe) | low |
| 7 | `deps` | `doctrines/deps.ex:13` | `mix.exs` files only | **file**, with a **fallback to full wildcard** (`deps.ex:23`) | per-`mix.exs`, file-local | `changed-file scoped` | trivial |
| 8 | `rdme` | `doctrines/rdme.ex:54` | app dirs (`Helpers.app_dirs()`) | **app** (`rdme.ex:58-72`) + **2 sub-checks skipped** (`rdme.ex:76-91`) | README presence/quality per app; freshness = AST scan of whole app | `affected-app scoped` | med (full: high) |
| 9 | `docs` | `doctrines/docs.ex` (`check/2`), `docs.ex:21` `check_file(file, _opts)` | `lib_files_only(files)` | **none** | `@moduledoc`/`@doc`/`@spec` presence, file-local | `changed-file scoped` | low |
| 10 | `otel` | `doctrines/otel.ex:38` `check_file(file, _opts)` | `lib_files_only(files)` | **none** | telemetry/logging presence, file-local | `changed-file scoped` | low |
| 11 | `m5m` | `doctrines/m5m.ex:20` `check_file(file, _opts)` | `lib_files_only(files)` | **none** | timeout patterns, file-local | `changed-file scoped` | low |
| 12 | `nwb` | `doctrines/nwb.ex:32` `check_file(file, _opts)` | `lib_files_only(files)` | **none** | back-compat shim patterns, file-local | `changed-file scoped` | low |
| 13 | `nmsc` | `doctrines/nmsc.ex:40` `check_file(file, _opts)` | `lib_files_only(files)` | **none** | `mix` subprocess patterns, file-local | `changed-file scoped` | low |
| 14 | `fllm` | `doctrines/fllm.ex` `check(files, _opts)` | `.heex` + `/live/*.ex` from list, **+ `discover_css_files()` when no `.css` staged** | **none** (arg discarded) | CSS hygiene; **self-sources the CSS corpus** | **`repository-global`** (CSS arm) | low-med |
| 15 | `nclb` | `doctrines/nclb.ex` `check/2` | `Path.wildcard` app/agent/source/test counts vs `CLAUDE.md` claims | **skip** — returns `:ok` if `opts[:changed]` | **count ratchet against documented claims**; `check_stats_accuracy/0` wildcards `apps/*/mix.exs`, `.aiad/agents/**`, `apps/*/lib/**/*.ex`, `apps/*/test/**/*_test.exs` | **`repository-global`** | high |
| 16 | `gitl` | `doctrines/gitl.ex` `check(_files, _opts)` | `git log --oneline -5 --format=%s` | n/a (ignores files) | **commit-message policy on the last 5 commits** | **`git-event-specific`** | trivial |
| 17 | `know` | `doctrines/know.ex` `check(files, _opts)` | files ∩ `git diff --cached --diff-filter=A` (added-only) | implicitly always staged-scoped | glossary/academy coverage for **new** modules | `git-event-specific` | low |
| 18 | `nllb` | `doctrines/nllb.ex:108` | `collect_markdown_files/2` `nllb.ex:166-181` | **file** (staged `.md` ∩ scanned locations) | **link-target resolution** — reads files outside the changed set; `--with-graph` (`nllb.ex:126`) hits `Prismatic.Repo` | **`repository-global`** | high (full), med (changed) |
| 19 | `orch` | `doctrines/orch.ex` `check/2`, `select_targets` | AIAD command files; `:full_scan` sentinel when not `--changed` | **file** | per-command-file contract | `changed-file scoped` | low |
| 20 | `team` | `doctrines/team.ex` `check(_files, _opts)` | last commit message | n/a | **bypass-env / `--no-verify` detection in commit message** | **`git-event-specific`** | trivial |
| — | `mloc` | `doctrines/mloc.ex` `check(_files, opts)` | staged added migrations vs `all_tree_migrations()` | **file** (correctly implemented!) | migration locality | `changed-file scoped` | trivial — **NOT DISPATCHED** |

### 2.3 `--changed` semantic-drift list

Ordered by severity. "Drift" = `--changed` mode's answer is not a restriction of the full-mode answer, or the flag is a no-op.

| Sev | Pillar | Drift | Evidence |
|---|---|---|---|
| **D-1** | `nmnd` | **Flag is a no-op at file level.** In the 8-pillar pre-commit set. `check_file(file, _opts)` reads `Helpers.read_file(file)` = the **working tree**, whole file. Consequences: (a) pre-existing TODO/FIXME anywhere in a touched file blocks the commit even if untouched; (b) it judges the **worktree**, so unstaged edits (`git add -p`) are graded — the opposite of the index-correctness `helpers.ex:280-284` was written to guarantee. | `nmnd.ex:26,33` vs `helpers.ex:272-293` |
| **D-2** | `docs`,`otel`,`m5m`,`nwb`,`nmsc` | Same no-op + worktree-vs-index bug as D-1. `docs`/`otel`/`m5m`/`nwb` are in the CI 17 (where full-scan is intended, so harmless there); **but all five are reachable via a bare `--changed --pillar docs` and would silently full-file scan.** | `docs.ex:21`, `otel.ex:38`, `m5m.ex:20`, `nwb.ex:32`, `nmsc.ex:40` |
| **D-3** | `rdme` | `--changed` **drops two entire sub-checks**: `check_freshness` and `check_source_hierarchy` (`rdme.ex:76-91`). This is *documented* (`rdme.ex:26-28`) and deliberate, but it means `--changed` ⊄ full — a commit can pass pre-commit and fail CI on the same files. Deliberate-but-drifting. | `rdme.ex:76-91` |
| **D-4** | `nclb` | `--changed` returns `:ok` unconditionally (`nclb.ex` `check/2` first branch). The pillar is a pure count-ratchet; there is no meaningful per-file mode. Correct behaviour, but it means "`--changed` ran 8 pillars" overstates coverage by one whenever `nclb` is requested. | `nclb.ex` `check/2` |
| **D-5** | `deps` | When `--changed` yields **no** staged `mix.exs`, `deps.ex:19-23` **falls back to `Path.wildcard("apps/*/mix.exs")`** — i.e. `--changed` silently becomes a **full scan** in the common case (`files == []` after filtering only happens if `files` itself is empty; when `files != []` but contains no `mix.exs` it correctly returns `:ok`). The `files == []` path (nothing staged at all) escalates to global. | `deps.ex:19-23` |
| **D-6** | `hygiene` | `--changed` narrows the junk-file scan, but `check_gitignore/0` runs **unconditionally in both modes** (`hygiene.ex:64-66`), reading the repo-root `.gitignore` via `git rev-parse --show-toplevel`. So `--changed` still carries a repository-global assertion. | `hygiene.ex:59-66,107` |
| **D-7** | `fllm` | Ignores `opts` **and** self-sources its corpus: if no `.css` file is in the passed list it calls `discover_css_files()` and scans the whole tree's CSS. `--changed` therefore does not bound this pillar at all. | `fllm.ex` `check(files, _opts)` |
| **D-8** | `tach` | Honors the staged **file set** but not lines, and its core assertion (`check_test_exists`) is a **filesystem probe outside the changed file**. A commit that deletes an unrelated `_test.exs` is not caught; a commit touching a lib file whose test was deleted last week is blamed. Not narrowable further, but the blame attribution drifts. | `tach.ex:17,42-58` |
| **D-9** | `gitl`,`team` | Both ignore the file list entirely and read git history/commit messages. Under `--changed` they are **not** scoped to the commit being made: `gitl` grades the **last 5 already-made commits** (`gitl.ex` `check_recent_commits`), `team` grades the **last commit message** — i.e. at pre-commit time, the *previous* commit. Neither is a function of the staged content. | `gitl.ex` `check_recent_commits`, `team.ex` `check/2` |
| **D-10** | `nllb` | `--changed` mode checks only staged `.md` files, but link **targets** live anywhere. Deleting a target file without touching a referrer passes `--changed` and fails full. `--changed` ⊄ full in the "deletion" direction. | `nllb.ex:166-181` |

---

## 3. PART B — other gates in the commit/push chain

### 3.1 Master table

Commit-path / push-path columns follow `epic7-residual-paths.md` §5.
"Fresh?" = E61 fresh-execution-required.

| Gate | Implementation (file:line) | Commit path | Push path | Safe scope class | Pass a file/app list? | Fresh? (E61) | Cost note |
|---|---|---|---|---|---|---|---|
| `mix format --check-formatted` | `mix.exs:535` (`check.common` step 1); root `.formatter.exs:1-45` | yes (via `check.precommit`→`check.common`) | yes (in merge worktree, `quality-full.sh`) | `changed-file scoped` **at repo root only** | **Yes** — Mix accepts `mix format --check-formatted <files>`. **Constraint:** must be invoked with cwd = repo root so the root `.formatter.exs` Quokka plugin (`.formatter.exs:3`) applies; only 1 of 48 `apps/*/.formatter.exs` lists Quokka. | No — pure function of file bytes + formatter config | fast; whole-tree cost dominated by `Path.wildcard(".aiad/**/*.json")` at `.formatter.exs:32` |
| `mix compile --warnings-as-errors` | `mix.exs:536` (with `--force`); `.githooks/pre-push:378` (without) | yes (**forced**) | yes (incremental + 3 more forced) | `affected-app scoped` (inherent to Mix) | **Yes** — `mix cmd --app X` / umbrella app selection. Mix already computes the affected set. | **Yes** — must observe real `_build` state | `--force` measured ≈231 s floor (`profiles.ex:16-20`, decision D1) |
| `mix test` | `mix.exs:576`; `.githooks/pre-commit:107-112` (OSINT subset) | conditional (OSINT paths only) | yes (in merge worktree) | `affected-app scoped` | **Yes** — path args, `--stale`, `--only`/`--exclude` | **Yes** | dominated by 6 831 app test files |
| `mix credo --strict` | `mix.exs:588` (`check.strict`); `quality-full.sh:107`; `gates.ex:182` | no | yes (×3 — see residual §6) | **`repository-global`** for `Consistency.*` checks; `changed-file scoped` for the rest | **Partially** — `mix credo <files>` is accepted, **but** `Credo.Check.Consistency.{ExceptionNames,LineEndings,ParameterPatternMatching,SpaceAroundOperators,SpaceInParentheses,TabsOrSpaces}` (`.credo.exs:35-41`) infer the *majority style across the analysed set*; a 1-file run has no majority to compare against, so verdicts differ from a full run. | No | 3 invocations per push |
| `mix truth.validate` | `apps/prismatic/lib/mix/tasks/truth.validate.ex:27`; alias `mix.exs:560` | yes (last step) | yes | **`repository-global`** | **No** — reads `CLAUDE.md` (+ `README.md`/`AGENTS.md` under `--strict`, `truth.validate.ex:37`) and compares numeric claims against `PlatformTruth.compute_all()` (`truth.validate.ex:226`), which counts the whole tree. | No | must run **last** — regenerates quality-dna JSON, which the formatter then sees (`mix.exs:526-529`) |
| `mix quality.gates` | `apps/prismatic/lib/mix/tasks/quality/gates.ex:158`; called from `quality-full.sh:118` | no | yes | **`repository-global`** | **No** | **Yes** | **Contains a nested `System.cmd("mix", ["compile","--warnings-as-errors","--force"])` at `gates.ex:158-159`** + a 3rd `credo --strict` at `gates.ex:182` + `performance.check` at `gates.ex:393`. Invisible in any step list. |
| `mix quality.gates_fast` | `apps/prismatic/lib/mix/tasks/quality/gates_fast.ex:52`; `.githooks/pre-push:601` | no | yes (120 s timeout) | **`repository-global`** | **No** | **Yes** | **Also shells `compile --warnings-as-errors --force` (`gates_fast.ex:168-170`)** — a forced recompile inside a gate named "fast". Hook comments (`pre-push:647-654`) record it timing out. |
| `mix performance.check` | `apps/prismatic/lib/mix/tasks/performance/check.ex:245`; `.githooks/pre-push:507` (60 s timeout) | no | yes | **`repository-global`** | **No** — benchmarks HTTP routes | **Yes** — calls `Mix.Task.run("app.start")` (`check.ex:279`) and renders live routes | Boots the full Phoenix endpoint. Hook comments (`pre-push:554-561`) record it timing out. |
| `mix sobelow --config` | alias `mix.exs:701` (`audit`); `quality-full.sh:128` | no | yes | **`repository-global`** | ASSUMPTION: Sobelow accepts a root path but its taint analysis is inter-procedural across the app | No | — |
| `mix deps.audit` | alias `mix.exs:654` = `hex.audit` + `deps.unlock --check-unused` + `deps.tree` | no | yes (`quality-full.sh:132`) | **`repository-global`** (lockfile) | **No** | No | fingerprint = `mix.lock` only |
| `mix hex.audit` | alias `mix.exs:654,701`; `profiles.ex:357-365` | no | yes | **`repository-global`** (lockfile) | **No** | ASSUMPTION: queries the Hex advisory DB → answer can change with no repo change | No (lockfile-keyed) | — |
| `mix dialyzer` | config `mix.exs:233-249`; used only in `check.strict` (`mix.exs:590`) | no | **no** | `release-only` | **No** — needs a whole-PLT | **Yes** | Not on either hook path. PLT at `priv/plts/dialyzer.plt` (`mix.exs:235`). |
| BURL hook | `.githooks/pre-commit.d/47-burl-base-url-hygiene:40,66-83`; wired `.githooks/pre-commit:151` | yes | no | `changed-file scoped` | **Yes, already** — `MODE` arg (`:19`), staged via `git diff --cached --name-only --diff-filter=ACM` (`:40`), added lines via `git diff --cached -U0 \| grep '^\+'` (`:72-73`) | No | pure grep, trivial |
| CDUP hook | `.githooks/pre-commit.d/48-cdup-component-duplication:41,63-65`; wired `.githooks/pre-commit:159` | yes | no | **`repository-global`** | Partially — staged mode narrows targets (`:41`), **but** the invariant is *duplication against a canonical file*, and full-scan mode `find`s the whole `live/` + `components/` trees (`:37-39`) | No | pure grep |
| AI review gate | `scripts/hooks/aiad-commit-gate.sh`; wired via `.githooks/pre-commit:142` → `pre-commit.d/03-ai-review-gate:24,37` | yes | (separate `pre-push-ai-review`, `.githooks/pre-push:788`) | **`git-event-specific`** | n/a | **Yes** (see §3.3) | 154 s / 229 s / >300 s for the same diff (`aiad-commit-gate.sh:52-53`) |
| commit-msg / conventional commits | `.githooks/commit-msg:148+` (`"commit-msg"` case arm) | yes | no | **`git-event-specific`** | n/a | No | trivial (ANSI strip + regex) |
| GITL policy (pillar) | `doctrines/gitl.ex` `check_recent_commits` | yes (in the 8) — wait, **no**: `gitl` is in the CI 17 only (`mix.exs:573`), not the pre-commit 8 (`mix.exs:555`) | yes | **`git-event-specific`** | n/a | No | `git log -5` |
| TEAM no-bypass | `doctrines/team.ex`; hook `.githooks/pre-commit.d/46-team-no-bypass-check` (**unwired** — no hit in `.githooks/pre-commit`) | pillar not in either list | — | **`git-event-specific`** | n/a | No | trivial |

### 3.2 Ratchet gates (`check.common` steps 6-11) — all repository-global

Every `scripts/validate-*.sh` gate compares a **whole-tree count** against a plain integer in
`.aiad/baselines/*.count` (13 `.count` files present). Narrowing the scan changes the count and
therefore the verdict — these are irreducibly global.

| Gate | mix.exs | Script | Corpus | Baseline file |
|---|---|---|---|---|
| ZERO bare-rescue | `mix.exs:540` | `validate-zero-bare-rescue.sh:132` `find apps -name "*.ex" -o -name "*.exs"` | whole `apps/` | `:60` `.aiad/baselines/zero-bare-rescue.count` |
| TACH missing-tests | `mix.exs:541` | `validate-tach-missing-tests.sh:87` `find apps -name "*.ex"` | whole `apps/` | `:60` `tach-missing-tests.count` |
| set -e arithmetic | `mix.exs:545` | `validate-set-e-arithmetic.sh:50` `git ls-files` | whole repo | `:63` `set-e-arithmetic.count` |
| FLLM FOUC | `mix.exs:539` | `validate-fllm-fouc.sh:75` `find "$TEMPLATES" -name "*.html"` | templates tree | `:45` `fllm-fouc.count` |
| promo broken-refs | `mix.exs:538` | `validate-promo-broken-refs.sh:109` `find "$CONTENT" -name "*.md"` | promo content | `:60,61` two `.count` files |
| decision-pipeline | `mix.exs:548` (`\|\| true`) | `validate-decision-pipeline-audit.sh` | — | `decision-pipeline-audit-violations.count` |
| i18n audit | `mix.exs:551` (`\|\| true`) | `validate-i18n-audit.sh` | — | `i18n-audit-violations.count` |

**Implication for Profiles.ex:** `:ratchet_*` nodes already carry `fingerprint_inputs: [:tree]`
(`profiles.ex:108,117,126,135,154,163`) — correct. But `:ratchet_promo_broken_refs` (`profiles.ex:138-147`)
declares `fingerprint_inputs: [:changed_files]` while the script scans the whole content tree
(`validate-promo-broken-refs.sh:109`). **That fingerprint is wrong** — a content file changing outside
`@promo_paths` alters the count without invalidating the cache entry.

### 3.3 AI review gate — input, identity, caching (cited)

| Question | Answer | Evidence |
|---|---|---|
| What is the input? | The **staged index**, in pre-commit mode. `review_target=(--commit HEAD)` by default, overridden to `(--staged)` when `GATE_MODE == pre-commit`. | `aiad-commit-gate.sh:357-358` |
| Why not HEAD? | Documented: reviewing HEAD at pre-commit inspected the *previous* commit, so a finding blocked every later commit including the fix. | `aiad-commit-gate.sh:353-356` |
| How is the diff obtained? | `git diff --cached` in `ai_review.sh`, keyed off the `:staged` sentinel. | `ai_review.sh:58` (`readonly STAGED_REF=":staged"`), `ai_review.sh:149-152` |
| How is diff identity recorded? | **It is not.** `_record_pass` writes `{"ts","type":"gate_passed","staged_for_commit":<sha>,"branch","user","hostname"}` where `<sha>` is `git rev-parse HEAD` — the **parent** commit, not the reviewed content. | `aiad-commit-gate.sh:283-292`, called at `:571,584` |
| Is there caching keyed by diff hash? | **No.** `REVIEW_CACHE_DIR` (`ai_review.sh:29`) is a scratch directory only — it holds `review.log`, `override.json`, `prompt.txt`, `claude_stderr.log`, `last_raw_response.*.txt`. No lookup, no hash, no short-circuit. Grep for `cache_key`/`sha256`/`shasum`/`already reviewed` across both scripts → zero hits. | `ai_review.sh:29-31,700-703`; `aiad-commit-gate.sh:118-121` |
| Cost of the missing cache | The same staged diff was reviewed three times on 2026-07-28 in **154 s, 229 s and >300 s**. | `aiad-commit-gate.sh:52-53` |
| Fresh-execution-required? | **Yes, but only w.r.t. the diff.** It is a pure-ish function of (staged diff, prompt, model). A content-addressed cache keyed on `sha256(git diff --cached)` + prompt version + model id is sound and would eliminate re-review on amend/retry. This is the single highest-value caching opportunity on the commit path. | — |

---

## 4. PART C — test selection evidence (E60)

### 4.1 Organisation

- 97 app directories (`ls -d apps/*/`).
- **6 831** `*_test.exs` files under `apps/*/test`.
- Each app carries its own `.formatter.exs` (48 of 97) and standard `test/` layout.
- Umbrella project: `apps_path: "apps"` (`mix.exs:9`). Mix routes `mix test` **only** into child apps.

### 4.2 Cross-app coupling (10-app sample, `alias Prismatic*.` roots referenced from each app's own tests)

| App | Distinct alias roots in its tests | Cross-app? |
|---|---|---|
| `prismatic` | `PrismaticAgents, PrismaticBlackboard, PrismaticCore, PrismaticCrisis, PrismaticCrisisIntelligence, PrismaticDd, PrismaticKernel, PrismaticOsintCore, PrismaticPerimeterWeb, PrismaticStorageCore, PrismaticWeb, PrismaticWebWeb` (12) | **Yes — heavily** |
| `prismatic_web` | `PrismaticAcademy, PrismaticCer, PrismaticClaude, PrismaticCrisis, PrismaticDd, PrismaticOsintCore, PrismaticStorage, PrismaticStorageCore, PrismaticVisitorIntelligence, PrismaticWeb` (10) | **Yes — heavily** |
| `prismatic_dd` | `PrismaticDd, PrismaticOsintCore, PrismaticWeb` (3) | Yes |
| `prismatic_api` | `PrismaticApi, PrismaticApiWeb, PrismaticWeb` (3) | Yes |
| `prismatic_osint_core` | `PrismaticOsintCore` (1) | **No — self-contained** |
| `prismatic_storage_ets` | `PrismaticStorageEts` (1) | **No — self-contained** |
| `prismatic_mcp` | `PrismaticMcp` (1) | **No — self-contained** |
| `prismatic_llm` | (no `test/` dir) | n/a |
| `prismatic_graph` | (no `test/` dir) | n/a |
| `prismatic_ai` | (no `test/` dir) | n/a |

**Conclusion:** cross-app test coupling is real but **concentrated in the two hub apps** (`prismatic`,
`prismatic_web`). Leaf apps are clean. `mix test --stale` already models this correctly through
Mix's compile-time dependency graph, which is why `:tests_affected` (`profiles.ex:220-236`) using
`--stale` is the right primitive — no bespoke selection logic needed.

### 4.3 Root-level `test/` — dead weight (verified)

| Measure | Value |
|---|---|
| `find test -name "*_test.exs"` | **648** (memory said 620 — off by 28) |
| `find test -type f` (all) | 779 |
| `test/test_helper.exs` | **Does not exist** (`ls` → No such file or directory) |
| `test_paths:` in root `mix.exs` | **Absent** — only `elixirc_paths(:test) → ["lib", "test/support"]` (`mix.exs:229`) |
| Mix alias running them | **None** |
| Any reference in `justfile`/`scripts/ci/*.sh`/`.githooks/pre-commit`/`.githooks/pre-push`/`.gitlab-ci.yml` | **One**, non-blocking: `justfile:450` `MIX_ENV=test mix test test/prismatic/mycelium/ test/integration/mycelium/ test/e2e/mycelium/ 2>/dev/null \|\| echo "(Mycelial tests not available…)"` |

**Verdict: 648 root test files are never executed by any commit or push path.** Because
`apps_path` is set, Mix will not even look at root `test/`; and with no `test_helper.exs` the
`justfile:450` invocation cannot succeed either — its `|| echo` fallback masks that permanently.
They do, however, still cost: `mix format` covers `mix.exs`/`config/*.exs` but not `test/**`
(`.formatter.exs:9-33`), so they are **not** a format-gate cost — but they **are** counted by
`nclb`'s `apps/*/test/**/*_test.exs` wildcard? **No** — that wildcard is `apps/*/test/**`, so root
tests are excluded from the NCLB stats too. They are pure dead weight.

### 4.4 ExUnit tag census (repo-wide, `apps/*/test`)

Command: `grep -rhoE '@tag :[a-z0-9_]+' apps/*/test | sort | uniq -c | sort -rn`

**Note on methodology:** the task's suggested regex `@tag :?[a-z_]+` **truncates at digits** —
it reports `@tag :e` 80× instead of `@tag :e2e` 69×. The corrected pattern `[a-z0-9_]+` is used below.

| Count | Tag | | Count | Tag |
|---:|---|---|---:|---|
| 6 648 | `:property` | | 27 | `:mathematical_correctness` |
| 494 | `:benchmark` | | 25 | `:regression` |
| 462 | `:integration` | | 22 | `:property_test` |
| 325 | `:skip` | | 22 | `:external` |
| 312 | `:skip_db` | | 19 | `:requires_tools` |
| 300 | `:performance` | | 19 | `:dd` |
| 218 | `:capture_log` | | 18 | `:osint` |
| 164 | `:unit` | | 16 | `:requires_auth` |
| 78 | `:slow` | | 16 | `:load_test` |
| 69 | `:tmp_dir` | | 15 | `:meilisearch` |
| 69 | `:e2e` | | 15 | `:external_service` |
| 54 | `:external_api` | | 14 | `:smoke` |
| 46 | `:requires_nmap` | | 14 | `:requires_network` |
| 35 | `:stress` | | 13 | `:contract` |
| 30 | `:concurrent` | | 12 | `:requires_llm_backend` |
| 29 | `:skip_hash_issue` | | 12 | `:real_api` |
| 27 | `:requires_masscan` | | 12 | `:critical` |

**CI-excluded tag totals** (the exclusion set at `mix.exs:576` / `profiles.ex:33-34`):

| Tag | Occurrences | In `@ci_test_exclusions`? |
|---|---:|---|
| `:property` | 6 648 | yes |
| `:benchmark` | 494 | **`mix.exs:576` yes; `profiles.ex:33-34` NO** |
| `:integration` | 462 | yes |
| `:performance` | 300 | yes |
| `:slow` | 78 | yes |
| `:e2e` | 69 | yes |
| `:external` | 22 | yes |
| **Total excluded** | **~8 073 tag sites** | |

**Discrepancy to fix in Profiles.ex:** `@ci_test_exclusions` (`profiles.ex:33-34`) lists
`integration, e2e, slow, property, performance, external` — **six** tags. The `mix.exs:576` CI step
lists **seven**, adding `--exclude benchmark`. The canonical graph therefore runs **494 additional
benchmark-tagged tests** that CI excludes. `:test_full`/`:tests_affected` will be slower than the
legacy surface they claim parity with.

`:property` at 6 648 sites dominates everything — it is ~97% of the excluded mass and the single
biggest lever on test wall-time.

---

## 5. Recommendations for `Profiles.ex`

### 5.1 Schema change

Add to `Node` (`node.ex:25-37` defstruct, `node.ex:70-84` typespec):

```elixir
scope_class: :repository_global   # default — safest
@type scope_class ::
        :changed_file_scoped | :affected_app_scoped
      | :repository_global | :git_event_specific | :release_only
```

Defaulting to `:repository_global` means an unclassified node is never wrongly narrowed.

### 5.2 Node → scope class assignment

| Node id | profiles.ex:line | `scope_class` | Rationale (cited) |
|---|---|---|---|
| `:format_check` | `:57-70` | `:changed_file_scoped` | Mix accepts a file list; per-file deterministic **iff** run at repo root (`.formatter.exs:3` Quokka) |
| `:compile_affected` | `:71-85` | `:affected_app_scoped` | Mix's own staleness graph |
| `:doctrines_changed` | `:86-99` | `:changed_file_scoped` | but see §5.3 — 3 of its 8 pillars are not actually file-scoped |
| `:ratchet_zero_bare_rescue` | `:102-110` | `:repository_global` | `validate-zero-bare-rescue.sh:132` full-tree `find` + count |
| `:ratchet_tach_missing_tests` | `:111-119` | `:repository_global` | `validate-tach-missing-tests.sh:87` |
| `:ratchet_set_e_arithmetic` | `:120-128` | `:repository_global` | `validate-set-e-arithmetic.sh:50` `git ls-files` |
| `:ratchet_fllm_fouc` | `:129-137` | `:repository_global` | `validate-fllm-fouc.sh:75` |
| `:ratchet_promo_broken_refs` | `:138-147` | `:repository_global` | `validate-promo-broken-refs.sh:109`. **Also fix `fingerprint_inputs: [:changed_files]` → `[:tree]`** — current value is unsound |
| `:ratchet_decision_pipeline` | `:148-156` | `:repository_global` | count ratchet |
| `:ratchet_i18n` | `:157-165` | `:repository_global` | count ratchet |
| `:promo_links` | `:166-178` | `:repository_global` | link-graph resolution reads outside the changed set (same class as NLLB D-10) |
| `:dd_cases_validate` | `:179-188` | `:changed_file_scoped` | per-`manifest.json` schema check |
| `:osint_pipeline_tests` | `:189-209` | `:affected_app_scoped` | fixed 5-file test list |
| `:credo_advisory` | `:210-219` | `:repository_global` | `.credo.exs:35-41` Consistency checks need the full corpus |
| `:tests_affected` | `:220-236` | `:affected_app_scoped` | `--stale` is exactly this |
| `:truth_validate` | `:237-249` | `:repository_global` | `PlatformTruth.compute_all()` counts the tree (`truth.validate.ex:226`) |
| `:deps_unused` | `:252-261` | `:repository_global` | lockfile-wide |
| `:merge_result` | `:262-277` | `:git_event_specific` | needs base sha + isolated worktree |
| `:compile_forced` | `:280-291` | `:affected_app_scoped` | (`--force` makes it whole-umbrella in practice) |
| `:doctrines_all` | `:292-303` | `:repository_global` | includes `nclb`, `nllb`, `gitl`, `know` |
| `:truth_strict` | `:304-314` | `:repository_global` | + `README.md`/`AGENTS.md` (`truth.validate.ex:37`) |
| `:stats_validate` | `:315-323` | `:repository_global` | |
| `:check_consistency` | `:324-332` | `:repository_global` | |
| `:credo_strict` | `:333-347` | `:repository_global` | |
| `:sobelow` | `:348-356` | `:repository_global` | |
| `:hex_audit` | `:357-365` | `:repository_global` | lockfile + external advisory DB |
| `:health_score` | `:366-374` | `:repository_global` | |
| `:test_full` | `:375-391` | `:repository_global` | |

### 5.3 Split `:doctrines_changed` — it is not one scope class

`:doctrines_changed` (`profiles.ex:86-99`) bundles 8 pillars spanning **three** classes:

| Sub-group | Pillars | Class |
|---|---|---|
| genuinely file-scoped | `zero, seal, perf, nmnd, tach, deps` | `:changed_file_scoped` |
| app-scoped | `rdme` | `:affected_app_scoped` |
| repository-global | `hygiene` (its `check_gitignore/0` arm, `hygiene.ex:107`) | `:repository_global` |

Recommend splitting into `:doctrines_changed_file` / `:doctrines_changed_app` / `:doctrines_global`
so `fingerprint_inputs` can be honest per group. As it stands, `fingerprint_inputs: [:changed_files]`
(`profiles.ex:93`) is **unsound for `hygiene` and `rdme`** — a `.gitignore` edit or a README deletion
in an untouched app does not invalidate the cache entry, so a cached PASS would be wrong.

### 5.4 Correctness fixes to make before any caching is switched on

1. **`@ci_test_exclusions` is missing `--exclude benchmark`** (`profiles.ex:33-34` vs `mix.exs:576`) → 494 extra tests.
2. **`:ratchet_promo_broken_refs` fingerprint** `[:changed_files]` → `[:tree]` (`profiles.ex:145`).
3. **`:doctrines_changed` fingerprint** is unsound for the `hygiene`/`rdme` members (§5.3).
4. **`:promo_links` fingerprint** `[:changed_files]` (`profiles.ex:176`) has the same link-graph
   deletion hole as NLLB D-10 → `[:tree]`.
5. Fix the six `_opts`-discarding pillars (D-1/D-2) **before** claiming `:doctrines_changed` is
   changed-file scoped — today `nmnd` grades the working tree, not the index.

### 5.5 Highest-leverage caching / narrowing opportunities (ranked)

| # | Opportunity | Expected saving | Risk |
|---|---|---|---|
| 1 | **Content-address the AI review** on `sha256(git diff --cached)` + prompt version + model id | 154-300 s per retry/amend (`aiad-commit-gate.sh:52-53`) | low — it is a pure function of the diff |
| 2 | **Delete the 3 hidden forced recompiles**: `gates.ex:158`, `gates_fast.ex:168`, `mix.exs:536` `--force` | ≈231 s each (`profiles.ex:16-20`) | low — D1 already sanctions relocating `--force` to FULL |
| 3 | **Exclude `:property`** more aggressively / sample it | 6 648 tag sites, ~97% of excluded mass | none — already excluded, but confirm the `--stale` path honours it |
| 4 | **Delete the 648 dead root test files** (§4.3) | 0 runtime, large cognitive/`grep` cost | none — provably unreachable |
| 5 | **Wire or delete `mloc`** (§1.1) — a complete, correctly `--changed`-aware pillar that never runs | correctness, not speed | none |
| 6 | **Pass the staged file list to `format --check-formatted`** (root cwd only) | proportional to `.aiad/**/*.json` wildcard cost (`.formatter.exs:32`) | low, with the root-cwd guard |

---

## 6. Unverifiable items (ASSUMPTION)

- **All cost figures for individual pillars.** No pillar module contains timing instrumentation
  (`grep -l "System.monotonic_time\|:timer.tc\|elapsed"` over all 23 files + `doctrines.ex` → zero hits).
  Bands in §2.2 are inferred from corpus size and I/O shape, not measured.
- **`mix sobelow` file-list support** — not verified against the installed version (`{:sobelow, "~> 0.13"}`, `mix.exs:157`).
- **`mix hex.audit` network dependency** — inferred from the task's name/purpose; not confirmed in-tree.
- **`mix credo <files>` acceptance** — Credo does accept path args, but the *behavioural* claim about
  `Consistency.*` checks needing a corpus majority is inferred from the check names in `.credo.exs:35-41`,
  not from Credo's source.
- **Whether `--stale` correctly tracks cross-app deps for the two hub apps** — Mix's manifest graph
  should cover it, but this was not exercised (no `mix` run permitted).
