# Prismatic Git Worktree Operating System

> 🇨🇿 **Manažerské shrnutí**: Prismatic Worktree OS zavádí povinný a auditovatelný workflow založený na `git worktree`, kdy každá paralelní session (Claude, Codex, ChatGPT, ruční práce, autoheal, CI, release) běží ve své vlastní izolované pracovní kopii s vlastní větví, vlastními metadaty, vlastními build artefakty a deklarovaným scope. Cíl: žádné tiché kolize mezi paralelními agentskými session, žádné ztracené práce, žádné nejasné stavy. Žádná netriviální práce neběží přímo v sdílené root working copy.
>
> **Proč**: platforma má 92 umbrella aplikací a 552 AIAD agentů. Když dvě AI session paralelně editují stejné soubory v sdílené pracovní kopii, jedna druhou přepíše a ztracená práce se objeví až později při merge konfliktech nebo nečekaných CI selháních. Worktree izoluje session na úrovni filesystému, větve, build cache a portu Phoenixu.

## Obsah

- [Architektura](#architektura)
- [Kdy je worktree povinný](#kdy-je-worktree-povinný)
- [Kdy je root povolen](#kdy-je-root-povolen)
- [Quick Start](#quick-start)
- [Příkazový surface](#příkazový-surface)
- [Workflow: AI agent session](#workflow-ai-agent-session)
- [Workflow: human session](#workflow-human-session)
- [Workflow: autoheal session](#workflow-autoheal-session)
- [Workflow: Codex/ChatGPT review](#workflow-codexchatgpt-review)
- [Merge workflow](#merge-workflow)
- [Cleanup workflow](#cleanup-workflow)
- [Lifecycle: audit, sweep, reconcile, metrics](#lifecycle-audit-sweep-reconcile-metrics)
- [Emergency workflow](#emergency-workflow)
- [Common failures + recovery](#common-failures--recovery)
- [Anti-patterns](#anti-patterns)
- [Testing](#testing)

---

## Architektura

```
prismatic-platform/                    ← MAIN repo (read-only audit, release orchestration)
├── .claude/worktrees/
│   ├── active/<id>.json               ← per-worktree metadata
│   ├── archive/<id>.json              ← merged/abandoned worktrees
│   ├── reports/<id>-merge-report.md   ← merge audit reports
│   ├── events.jsonl                   ← append-only audit log
│   └── templates/                     ← (future)
├── scripts/
│   ├── wt/wt                          ← dispatcher
│   ├── wt/lib.sh                      ← core library
│   ├── wt/operations.sh               ← all subcommand impls
│   └── worktree-env.sh                ← `source` for shell setup
├── .githooks/
│   ├── pre-commit.d/53-worktree-root-guard
│   ├── pre-commit.d/54-worktree-claimed-paths
│   ├── commit-msg.d/20-worktree-tag-suggest
│   └── post-checkout-wt-warn          ← optional advisory
└── tmp/worktrees/<id>/                ← per-worktree _build, logs, cache (gitignored)

../prismatic-worktrees/                 ← parent (sibling of main repo)
└── <agent>-<purpose>-<ts>/             ← isolated worktree
```

### Naming convention

```
worktree id     = <agent>-<purpose>-<YYYYMMDD-HHMMSS>
worktree branch = wt/<agent>/<purpose>/<YYYYMMDD-HHMMSS>
worktree path   = ../prismatic-worktrees/<id>
```

### Agent enum

`human · claude · codex · chatgpt · autoheal · ci · release · emergency`

### Purpose slug

Lowercase, `[a-z0-9-]`, max 64 znaků, žádné leading/trailing/double dashes.

### Metadata schema (v1)

```json
{
  "schema_version": 1,
  "id": "claude-api-shield-fix-20260509-103000",
  "path": "/Users/x/dev/prismatic-worktrees/claude-api-shield-fix-20260509-103000",
  "branch": "wt/claude/api-shield-fix/20260509-103000",
  "base_branch": "main",
  "base_commit": "15b6b22dba...",
  "created_at": "2026-05-09T10:30:00Z",
  "updated_at": "2026-05-09T11:42:13Z",
  "owner_agent": "claude",
  "purpose": "api-shield-fix",
  "status": "active",
  "claimed_paths": ["apps/prismatic_api/lib/prismatic_api/security/"],
  "blocked_paths": [],
  "merge_target": "main",
  "quality_last_run": "2026-05-09T11:42:13Z",
  "quality_status": "passed",
  "last_known_head": "abc123...",
  "notes": [],
  "emergency_override": false
}
```

### Status enum

`active · dirty · stale · merged · abandoned · archived`

---

## Kdy je worktree povinný

**MUSÍŠ vytvořit worktree** pokud:

- Pracuješ na netriviální feature, refactor, nebo bug fix
- Pracuješ paralelně s jinou AI/human session
- Plánuješ commitnout > 5 souborů
- Plánuješ úpravu kódu (`.ex`, `.exs`, `.heex`, `.ts`, `.js`, atd.)
- Spouštíš autoheal/autoevolve mission, která mění kód
- Generuješ nebo refaktoruješ Mix.Tasks, schemas, migrations

**Hard rule**: pokud máš změnu, která se kompiluje nebo testuje, jsi v `wt-*` worktree.

## Kdy je root povolen

**Smíš pracovat v MAIN repo root** pouze pro:

1. **Read-only audit** — `git log`, `git status`, `mix help`, prohlížení kódu, žádné editace
2. **Trivial docs** — pouze úpravy `.md`/`.txt` v `docs/`, `.claude/`, `.aiad/`, `README.md`, `CHANGELOG.md`
3. **Release orchestration** — bumping versions, vytváření tagů, finalizace release notes (typicky `release` agent)
4. **Emergency hotfix** — kritická produkční oprava s explicitním auditem (viz [Emergency workflow](#emergency-workflow))

Pre-commit hook `53-worktree-root-guard` aktivně blokuje code commity v root repo, pokud existují aktivní worktree session a staged soubory překrývají s jejich `claimed_paths`.

---

## Quick Start

```bash
# 1. Vytvoř worktree
just wt-new claude api-shield-fix
# → ../prismatic-worktrees/claude-api-shield-fix-20260509-103000

# 2. Přejdi do něj a aktivuj env
cd ../prismatic-worktrees/claude-api-shield-fix-20260509-103000
source scripts/worktree-env.sh

# 3. Deklaruj scope
just wt-claim apps/prismatic_api/lib/prismatic_api/security/

# 4. Pracuj normálně
mix compile
# (your editor, your changes, your commits)

# 5. Před commitem zkontroluj
just wt-doctor
just wt-test fast

# 6. Commit (v worktree, ne v root)
git add -A
git commit -m "fix(api-shield): patch [wt:claude-api-shield-fix-20260509-103000]"

# 7. Před merge: full quality gate
just wt-test standard

# 8. Merge zpět do main
just wt-merge claude-api-shield-fix-20260509-103000 main

# 9. Cleanup (po merge je metadata archivována automaticky; smaž files):
just wt-clean
```

---

## Příkazový surface

Všechny příkazy mají `--help`. `just wt-help` ukáže přehled.

### Core

| Příkaz | Co dělá |
|---|---|
| `just wt-new <agent> <purpose> [base]` | Vytvoří worktree na `wt/<agent>/<purpose>/<ts>` |
| `just wt-list [--all] [--json]` | Seznam worktrees (active default) |
| `just wt-current` | Print id current worktree (nebo `ROOT`) |
| `just wt-status [id] [--format json] [--no-fingerprint]` | One-screen status + `STATE` line (default: current); see [Substrate delegation](#substrate-delegation-epic-4) |
| `just wt-doctor [--strict] [--no-substrate]` | Health check across worktrees, including substrate checks (launcher, `dev.env`, build path, stray `_build`) |

### Scope

| Příkaz | Co dělá |
|---|---|
| `just wt-claim [--allow-overlap] <p>...` | Deklaruj scope paths |
| `just wt-unclaim <p>...` | Uvolni scope paths |

### Lifecycle

| Příkaz | Co dělá |
|---|---|
| `just wt-sync [--no-rebase]` | Fetch + rebase z merge_target |
| `just wt-env [--export]` | Print env vars — delegates to `mix dev.env` (no bash computation left) |
| `just wt-test [layer]` | Quality gate: `fast/standard/strict/full/ui` |
| `just wt-merge <id> <target>` | Rebase + validate + ff merge + archive |
| `just wt-abandon <id> [--force]` | Mark abandoned (preserves files) |
| `just wt-clean [--dry-run] [--force]` | Remove kandidáti |
| `just wt-prune` | `git worktree prune` |

### Diagnostics

| Příkaz | Co dělá |
|---|---|
| `just wt-open-conflicts` | Show overlap konflikty |
| `just wt-repair-metadata [--dry-run]` | Rekonstrukce z `git worktree list --porcelain` |
| `just wt-help` | Help |

### Env vars (override)

| Var | Co dělá |
|---|---|
| `WT_PARENT_ROOT` | Override default `../prismatic-worktrees/` |
| `WT_ASSUME_YES=1` | Skip interaktivních prompts (CI/skripty) |
| `WT_STALE_DAYS` | Days do stale (default 14) |
| `PRISMATIC_EMERGENCY_WORKTREE_OVERRIDE=1` | Allow netrivial root edit (audit logged) |
| `PRISMATIC_DEV_LAUNCHER` | Override the substrate launcher path (tests shadow it with a failing stub) |
| `WT_TEST_BUILD_ROOT` | Test suites only: warm build root (`MIX_BUILD_ROOT`) for the mirrored substrate (default `<main>/tmp/wt-test-build-root`) |

---

## Substrate delegation (EPIC 4)

Since EPIC 4 of the tooling consolidation program the Worktree OS no longer owns any
environment math. The owner is `Prismatic.Dev.Env` in `apps/prismatic_dev`, reached
through the launcher `scripts/dev/prismatic-dev` (which runs `mix` inside that one
app, so the umbrella is never compiled for these calls — about 0.6 s warm).
Design: [tooling-consolidation/epic7-fastpath-design.md](tooling-consolidation/epic7-fastpath-design.md)
(§4 readiness JSON, §5 `wt status` states).

### `wt env`

`wt env [--export]` prints exactly what `mix dev.env [--export]` answers — same eleven
variables, same order, same values as before. Mix compile chatter is filtered out, so
`source scripts/worktree-env.sh` (a facade over `wt env --export`) keeps working. When
the launcher fails (Elixir missing, deps not fetched, …) `wt env` exits non-zero and
prints the launcher's cause; **there is no bash fallback** — the test suite shadows the
launcher with a failing stub to prove it.

### `wt status`

One screen, sub-second, no compilation: worktree id, base/HEAD short SHAs, branch
(with drift note), private build path (+ existence and `du -sh` size), fingerprint key
(`dev.fingerprint`, ~1 s; `--no-fingerprint` skips it), cache status from
`readiness.json`, changed-file count, claimed paths, last validation evidence (newest
record written by `Prismatic.Dev.Validation.Evidence` under
`tmp/worktrees/<id>/logs/dev-validate/`: profile, result, age) and a `STATE` line.
`--format json` emits the same data as `prismatic.dev.worktree-status/1`.

| STATE | Rule (first match wins) |
|---|---|
| `NEEDS_FULL_VALIDATION` | private build dir does not exist |
| `CACHE_CORRUPT_RECOVERABLE` | `readiness.json` reports `cache.status == "corrupt"` |
| `STALE` | build dir but no evidence; tree dirty; newest evidence is for another tree (`tree_sha`/`head_sha` mismatch); newest evidence failed |
| `READY` | clean tree and a passed `merge`/`full` record exists for exactly this tree |
| `PARTIALLY_VALIDATED` | clean tree but only `fast`/`standard` passed for this tree (merge/full never ran) |

Evidence records that predate `tree_sha`/`head_sha` (schema `/1`) are matched by time:
`generated_at` must be newer than the HEAD commit.

### `wt new` readiness JSON

After the worktree and its metadata exist, `wt new` prints and writes
`tmp/worktrees/<id>/readiness.json` (schema `prismatic.dev.worktree-readiness/1`):

```json
{ "worktree": {"id": "…", "path": "…", "branch": "…", "base_branch": "main"},
  "base_sha": "…", "tree_sha": "…",
  "cache": {"status": "miss", "artifact": null, "reason": "…", "materialization": "none", "materialization_ms": 0},
  "build": {"private_path": "<main>/tmp/worktrees/<id>/_build", "ready": false},
  "validation": {"reusable_nodes": 0},
  "next": ["source scripts/worktree-env.sh", "wt test fast"] }
```

No `mix` runs here (a fresh worktree has no deps yet); `private_path` follows the same
rule as the launcher. Cache restore is wired later (EPIC 3), so `cache.status` is always
`"miss"` today — the field names already match the design so that wiring is additive.

### `wt doctor`

Added checks: launcher present and executable; the substrate answers `dev.env` within
5 s; the registry-derived build path equals `dev.env`'s `build_path`; no stray
`<worktree>/_build` or `<worktree>/apps/prismatic_dev/_build` beside the private build
path (the symptom of a hook that ran `mix` without deriving its env — reported, never
deleted). `--no-substrate` skips the mix-backed checks.

---

## Workflow: AI agent session

### Pravidla pro AI agenty

1. **Před změnou kódu spusť `just wt-current`.** Pokud výstup je `ROOT` a task NENÍ trivial docs, vytvoř worktree.
2. **Po `wt-new` deklaruj scope**: `just wt-claim <konkrétní paths>`. Bez explicitního scope ostatní agenti nevidí, co máš v plánu.
3. **Před commitem spusť `just wt-doctor`** — detekuje překryvy s ostatními session.
4. **Před merge spusť `just wt-test standard`** (minimum) nebo `strict` pro security/perf-citlivý kód.
5. **Nikdy nemaž cizí worktree** ani cizí branch. Maž jen svůj vlastní po dokončení.
6. **Nepřekrývej scope s aktivní session** bez koordinace. Když `wt-claim` selže s overlap message, koordinuj s vlastníkem (viz `events.jsonl`).
7. **Při konfliktu zastav** a napiš recovery report do `.claude/worktrees/reports/<id>-recovery.md` (viz [Common failures](#common-failures--recovery)).

### Příklad: Claude session

```bash
# 0. Audit current worktree (jsem v root nebo worktree?)
just wt-current

# 1. Pokud ROOT, vytvoř svůj worktree
just wt-new claude refactor-router
cd ../prismatic-worktrees/claude-refactor-router-*

# 2. Aktivuj izolovaný env (PHX_PORT, MIX_BUILD_ROOT, …)
source scripts/worktree-env.sh

# 3. Deklaruj přesný scope
just wt-claim apps/prismatic_web/lib/prismatic_web/router.ex

# 4. Práce
# (editor)

# 5. Pre-commit checkpoint
just wt-doctor
just wt-test fast

# 6. Commit
git commit -m "refactor(web): router scope cleanup [wt:$(just wt-current)]"

# 7. Před merge: standard gate
just wt-test standard

# 8. Merge
just wt-merge $(just wt-current) main
```

### Co se zapíše do auditu

Každá `wt-*` operace zapíše JSON event do `.claude/worktrees/events.jsonl`:

```jsonl
{"timestamp":"2026-05-09T10:30:01Z","event":"worktree.created","worktree_id":"claude-refactor-router-...","branch":"wt/claude/refactor-router/...","actor":"korczis","command":"wt new","result":"ok","details":{"path":"...","base_branch":"main"}}
{"timestamp":"2026-05-09T10:31:14Z","event":"worktree.claimed","worktree_id":"...","branch":"...","actor":"korczis","command":"wt claim","result":"ok","details":{"paths":["apps/prismatic_web/lib/prismatic_web/router.ex"]}}
```

---

## Workflow: human session

Identické s AI workflow, ale lidé typicky pracují interaktivně. Doporučení:

1. **Use `human` agent**: `just wt-new human <purpose>`.
2. **Vytvoř shell alias** pro auto-aktivaci env při `cd`:
   ```bash
   # ~/.zshrc nebo ~/.bashrc
   chpwd() {
     if [[ -f scripts/worktree-env.sh && "$PWD" == */prismatic-worktrees/* ]]; then
       source scripts/worktree-env.sh 2>/dev/null
     fi
   }
   ```
3. **Per-session terminal tabs**: jeden worktree = jeden terminálový tab. Po `cd` se env nastaví automaticky.

---

## Workflow: autoheal session

Autoheal a autoevolve mission MUSÍ běžet v dedikovaném worktree:

```bash
mix autoheal.run             # internally: wt-new autoheal <run-id>
mix autoevolve              # internally: wt-new autoheal evolve-<run-id>
```

Implementace v `mix autoheal.run`:

1. Vytvoří worktree `autoheal-<run-id>-<ts>` přes `scripts/wt/wt new`
2. Provede opravy v izolovaném prostředí
3. Spustí `wt-test standard`
4. Po úspěchu: `wt-merge <id> main`. Po neúspěchu: `wt-abandon <id>` + report do `.claude/worktrees/reports/`.

> **TODO follow-up** (NOT in this mission scope): refaktor `mix autoheal.run` aby přímo volal `scripts/wt/wt new ...` místo přímé manipulace s git. Trasovatelné v issue tracker pod tagem `worktree-os-integration`.

---

## Workflow: Codex/ChatGPT review

External LLM review session pracuje výhradně read-only ve svém worktree:

```bash
just wt-new codex review-pr-1234
cd ../prismatic-worktrees/codex-review-pr-1234-*
git checkout origin/feature/some-pr
# (Codex runs review, generates report)
just wt-abandon $(just wt-current)
```

Review reports landují v `.claude/worktrees/reports/<id>-review-*.md`.

---

## Merge workflow

`just wt-merge <source-id> <target-branch>` provádí:

1. **Validace source worktree existuje** — metadata + filesystem
2. **Validace target branch** existuje lokálně
3. **Validace clean status** — žádné uncommitted changes
4. **`wt-doctor`** — pokud rc=2 (errors), abort
5. **Fetch** `origin/<target>`
6. **Rebase** source na `origin/<target>` — při konfliktu abort + recovery instrukce
7. **`wt-test standard`** v source worktree — fail = abort
8. **Generate merge report**: `.claude/worktrees/reports/<id>-merge-report.md`
9. **Fast-forward** target na source HEAD
10. **Mark metadata** `status: merged` + archive

Po fail merge zůstává **vše intaktní** — žádné metadata smazání, žádné branch reset, source worktree zůstává s rebase konfliktem k řešení manuálně.

### Recovery po failed merge

```bash
# 1. Goto source worktree
cd ../prismatic-worktrees/<source-id>

# 2. Resolve conflicts (typicky `apps/X/lib/Y.ex`)
# (editor)
git add <resolved files>

# 3. Continue rebase
git rebase --continue

# 4. Re-run merge
just wt-merge <source-id> main
```

---

## Cleanup workflow

`just wt-clean` ukáže kandidáty:

- `status: merged` — bezpečné smazat (kód je v target branch)
- `status: abandoned` — bezpečné smazat (uživatel rozhodl)
- `status: active` ale path missing — corrupted, lze opravit `wt-repair-metadata` nebo smazat

**Dirty worktree NIKDY nelze smazat** — `wt-clean` jen reportuje. Musíš nejdřív:

```bash
cd <worktree-path>
git status                    # podívej se co je dirty
git stash || git commit -am "WIP"  # ulož práci
just wt-abandon <id>          # mark abandoned
just wt-clean                 # nyní lze
```

`wt-clean --dry-run` ukáže kandidáty bez akce.
`wt-clean --force` skip interaktivních prompts (jen pro skripty).

---

## Lifecycle: audit, sweep, reconcile, metrics

Measured 2026-09-01 (issue #2075): 46 linked worktrees, 13 of them unknown to the
registry, and every registry entry still `active` although 24 branches had landed
through GitLab merge requests weeks earlier. The cause is structural, not
carelessness: `wt merge` is the only thing that ever wrote `status: merged`, and
nothing lands through `wt merge` any more — everything lands through an MR. So
`wt clean` never had a candidate and worktrees only ever left the machine in
hand-run bulk sweeps (2026-08-20, 2026-08-26). Four commands close that gap. They
read `git worktree list --porcelain`, git history against the merge target and live
process cwds as the truth; the registry is reconciled against them, never trusted
over them.

| Command | What it does |
|---|---|
| `just wt-audit [--json] [--check] [--base <ref>]` | One screen per linked worktree: `AGE DIRTY AHEAD ACTIVE STATE REGISTRY`. `--check` exits 1 when a `LANDED_RETIRABLE` or `DIRTY_ABANDONED` tree exists, 2 when a `BROKEN` or unregistered tree exists. |
| `just wt-sweep [--apply] [--delete-landed-branches]` | Dry run by default: `RETIRE`/`KEEP` with the reason. `--apply` retires only trees for which **every** signal is positive. |
| `just wt-reconcile [--apply]` | Registers unlisted trees (id = directory name), archives entries whose path is gone, marks landed entries `merged` so `wt clean` sees them. |
| `just wt-retire <id> --rescued-as <ref>` | Removes one **dirty** tree that `wt sweep` refuses, only after proving that a tree built from its index + working files equals `<ref>` (and `<ref>` contains HEAD). Registry entry archived as `abandoned` with `rescue_ref`; branch kept. |
| `just wt-metrics [--json] [--since D]` | `created - retired` from `events.jsonl`, net growth, median / p95 lifetime, current state counts. Positive net growth for weeks means a leak. |

### STATE (first match wins)

| STATE | Rule |
|---|---|
| `BROKEN` | directory missing, gitfile unreadable, or `HEAD` does not resolve |
| `GENERATED` | `tmp/ci-local/merge-result-*` gate worktree; owned by the merge-result GC in `scripts/ci/quality-merge-result.sh`, only reported here |
| `ACTIVE` | a live process has its cwd inside the tree, a rebase/merge/cherry-pick is in progress, or a commit / dirty edit is younger than `WT_ACTIVE_WINDOW_S` (default 86400) |
| `DIRTY_ABANDONED` | uncommitted paths (append-only `.aiad/audit/*.jsonl` ledgers excluded) and no activity signal |
| `UNLANDED` | `git cherry <base> HEAD` still lists a `+` patch — content the merge target does not have |
| `LANDED_RETIRABLE` | clean, inactive, every patch already in the merge target (by patch id, so squash/rebase landings count) |

The merge target is `origin/main` when it resolves, else `main` (`--base` overrides).

### Deletion gate for `wt sweep --apply`

A tree is retired only when all of these hold; any unknown answer keeps it:
`STATE == LANDED_RETIRABLE`, the directory exists and `HEAD` resolves, the gitfile
points into **this** repository's `.git/worktrees/`, the live-process check ran and
found nothing, no rebase/merge in progress, zero non-ledger dirt, zero unlanded
patches, not a generated gate tree, older than `WT_SWEEP_MIN_AGE_S` (default 86400),
not locked, not the current directory, inside `../prismatic-worktrees` or
`.claude/worktrees`. Retirement copies the registry entry to `predelete/`, copies
any uncommitted ledger lines to `predelete/<id>.<ts>.ledger.jsonl`, runs
`git worktree remove` (`--force` only when the ledgers are the sole difference git
sees), sets `status: merged`, archives the entry and logs `worktree.swept`.
`git worktree prune` is never run — the merge-result GC explains why a blanket prune
deletes a peer's running gate. A sweep lock (`.claude/worktrees/.sweep.lock`) serialises
concurrent sweeps; a dead holder is reclaimed, a live one makes the second sweep exit 3.

`--delete-landed-branches` deletes the local branch with `git branch -d` only when its
head is an ancestor of the merge target; a squash-landed branch is reported, not deleted.

### The happy path

```bash
just wt-audit                 # what is leaked, what is dirty, what is unlanded
just wt-sweep                 # dry run — read the reasons
just wt-sweep --apply         # retire what is provably landed
just wt-reconcile --apply     # registry catches up with git
just wt-audit --check         # 0 = converged
```

`scripts/wt/sweep-integrate.sh <worktree>` integrates one unlanded branch without a
rebase, producing history the gate marker sentinel accepts (see its header).

Regression coverage: `scripts/test/wt/test_lifecycle.sh` (dirty, untracked, unmerged,
patch-equivalent, ledger-only, live-process, foreign-owned, broken, generated,
lookalike-name, locked, current-directory, dry-run, reconcile, metrics).

---

## Emergency workflow

Když prod hoří a TY VÍŠ že `git commit` v MAIN root je správná volba (např. release manager opravuje deploy script):

```bash
# Set explicit override + commit s narrow-case tag
PRISMATIC_EMERGENCY_WORKTREE_OVERRIDE=1 git commit -m "fix(prod): hotfix DB pool [TEAM:NARROW_CASE] worktree-root-emergency"
```

Co se stane:
- `53-worktree-root-guard` projde s WARNING
- Audit zápis do `.trinity-hooks.log` jako `EMERGENCY-OVERRIDE`
- Hook 47 (bypass-counter) smí být použit pokud commit message obsahuje `[TEAM:NARROW_CASE]` tag

**Audit po incidentu** je povinný — incident report v `docs/incidents/<date>-<title>.md` s rationale pro override.

---

## Common failures + recovery

### "claim refused: OVERLAP 'X' already claimed by Y"

Někdo už pracuje v té oblasti. Možnosti:

1. **Koordinuj** — řekni vlastníkovi přes preferred channel, počkej až dokončí
2. **`--allow-overlap`** — pro non-high-risk paths, pokud opravdu vidíš že práce nekonfliktuje
3. **Přesměruj scope** — možná tvoje práce nevyžaduje stejný file (zkus `wt-claim` na užší path)

### "wt new: branch 'wt/...' already exists"

Velmi vzácné — kolize timestamp. Počkej 1 sekundu a zkus znovu.

### "wt merge failed: rebase conflict"

Worktree zůstává na `git rebase --merge` stavu. Resolve manuálně viz [Recovery po failed merge](#recovery-po-failed-merge).

### "wt clean refuses dirty worktree"

Funkce by feature: chrání tě před ztrátou práce. Commitni nebo stashni a opakuj.

### "wt-doctor reports drift: metadata=wt/X actual=Y"

Někdo ti v worktree udělal `git checkout` na jinou branch. Vrať se na vlastní branch:

```bash
cd <worktree-path>
git checkout wt/<agent>/<purpose>/<ts>
```

Nebo aktualizuj metadata přes `wt-repair-metadata`.

### "I'm in main root and `53-worktree-root-guard` blocked my commit"

Buď:
- Přesuň práci do worktree: `just wt-new <agent> <purpose>` + cherry-pick / re-stage
- Použij `PRISMATIC_EMERGENCY_WORKTREE_OVERRIDE=1` (jen pokud je to skutečně emergency)

---

## Anti-patterns

❌ **Pracovat v MAIN root, když existují aktivní worktrees**
✅ Vytvoř worktree, deklaruj scope

❌ **Nedeklarovat `wt-claim`** (vede k tichým kolizím)
✅ Vždy claim alespoň top-level adresář, který upravuješ

❌ **Spustit `mix test` proti sdílenému `_build`** mezi worktrees
✅ `source scripts/worktree-env.sh` aktivuje per-worktree `MIX_BUILD_ROOT`

❌ **`git push --force` na `wt/*` branch** (jiné session můžou na něm rebasovat)
✅ Hard-pin si svou branch — netrigeruj cizí session

❌ **Smazat cizí worktree adresář** přes `rm -rf`
✅ `wt-abandon <id>` (vlastník) → `wt-clean` (vlastník)

❌ **Bypass `53-worktree-root-guard` přes `--no-verify`**
✅ Pillar TEAM zakazuje `--no-verify` doctrine. Použij worktree.

❌ **Naplno hardcoded port 4000** v testech
✅ `System.get_env("PHX_PORT") || 4000` — testy podporují izolaci

---

## Testing

Worktree OS má vlastní test suite:

```bash
just wt-test-suite     # spustí ./scripts/test/wt/run.sh
```

Pokrytí:

- `test_unit.sh` — pure-function tests (slug validation, agent enum, id/branch/path/port generation, timestamp formats, high-risk path detection)
- `test_integration.sh` — e2e v isolated git repo (wt new, list, current, env, claim+overlap detection, doctor, event log schema, status, clean dirty protection, repair-metadata, archive flow)
- `test_env_delegation.sh` — EPIC 4: `wt env` equals the lines derived from `dev.env --format json`; a shadowed, failing launcher makes `wt env` fail with the cause (no hidden fallback); `wt status` under `env -i` prints a `STATE` line and parses as JSON; `wt new` writes `readiness.json`; the full STATE machine; doctor substrate checks; the `worktree-env.sh` facade
- `fixture.sh` — shared disposable repo that mirrors `scripts/wt`, the launcher and `apps/prismatic_dev` (plus a `deps` symlink), so nothing ever touches a real worktree or the real registry

Currently 150+ assertions (unit + integration 71 + env-delegation 79), all passing on macOS Darwin 25.2.0 + git 2.54.0 + jq + just 1.50.0.

---

## Verze + související doktríny

- **Verze**: 1.0.0 (initial release)
- **Pillar**: TEAM (No Bypass) + GITL (Traceability) + HYGIENE (Repository Hygiene) + SEAL (Security)
- **Policy**: [.aiad/policies/wos-worktree-os-doctrine.policy.md](../../.aiad/policies/wos-worktree-os-doctrine.policy.md)
- **Implementation**: `scripts/wt/`, `.githooks/pre-commit.d/5{3,4}-worktree-*`, `justfile` (worktree group)
- **Audit**: `.trinity-hooks.log`, `.claude/worktrees/events.jsonl`
