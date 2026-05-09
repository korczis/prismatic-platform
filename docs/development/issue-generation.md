# Issue Generation — RFC-Grade Engineering Briefs (GITL v1.3.0)

**Verze**: 1.0.0 (2026-05-09, doprovází GITL v1.3.0)
**Autor**: Tomáš Korcak (korczis)
**Doctrine**: GITL — [`.aiad/policies/gitl-traceability-doctrine.policy.md`](../../.aiad/policies/gitl-traceability-doctrine.policy.md)

---

## 🇨🇿 Manažerské shrnutí

Issue generator (`scripts/gitl-create-issue.sh`) je jediná schválená cesta, jak v platformě Prismatic vytvořit GitLab issue. Verze v1.3.0 evolouje generátor z lightweight diff-receipt receptu (v1.2.0, 6 sekcí) na **RFC-grade engineering brief** o **22+ sekcích** s vestavěným **linked-context grafem** (doctrine policies, ADRs, související moduly, paralelní worktrees, recently-touched branches), **quality scoringem** (0–100 napříč 11 dimenzemi) a **autonomous-execution gate** (issue se score ≥90 je dostatečně bohatý, aby na něj mohl izolovaně pracovat agent bez dalšího kontextu).

Tento dokument je uživatelská reference: anatomy issue, použití, příklady, tipy pro debugování a integraci s CI/CD.

**TL;DR**: Píšeš commit, hook tě bije za chybějící `Refs: #NNN`. Spustíš `scripts/gitl-create-issue.sh "<title>"`, dostaneš `#NNN`, paste do commitu, hotovo. To je v1.2.0 flow. V1.3.0 přidává `--strict` (kvalitní brief jako brana před vytvořením), `--json` (envelope pro CI), a 16 nových sekcí, které z issue dělají engineering brief, ne diff receipt.

---

## Quick Start

```bash
# Nejjednodušší — vytvoř issue z aktuální title
scripts/gitl-create-issue.sh "fix(api): drop unknown headers from APIShield analysis"

# Z aktuálních staged změn (auto-derived title z branch + scope z paths)
git add apps/prismatic_api/lib/.../api_shield.ex
scripts/gitl-create-issue.sh --from-staged

# Z commit-msg souboru (užitečné pro hook integration)
scripts/gitl-create-issue.sh --from-commit-msg .git/COMMIT_EDITMSG

# Z atomic gap-analysis JSON
scripts/gitl-create-issue.sh --from-json tmp/atomic_issue_001.json

# Náhled bez vytvoření (dry-run)
scripts/gitl-create-issue.sh --dry-run --from-staged

# Strict mode — odmítne vytvořit, pokud body nemá score ≥90
scripts/gitl-create-issue.sh --strict --from-staged

# Custom threshold
scripts/gitl-create-issue.sh --fail-under 85 --from-staged

# JSON envelope (pro CI / preview UI)
scripts/gitl-create-issue.sh --json --from-staged > /tmp/issue.json
```

---

## Issue Anatomy (v1.3.0)

Každé generované issue má **22+ sekcí + footer** ve fixní logické struktuře:

### WHY (proč issue existuje)

| Sekce | Obsah |
|-------|-------|
| `## Summary` | 1–3 věty — proč issue existuje, ne co bylo uděláno |
| `## Problem Statement` | Deep explanation — incorrect/expected behaviour, hazard classification, anti-pattern, doctrine violation |

### WHERE (kde v platformě)

| Sekce | Obsah |
|-------|-------|
| `## Context` | Branch, scope label, type label, layer, apps affected |
| `## Architectural Context` | Subsystem role, lifecycle role, boundaries crossed |
| `## System Relationship Graph` | Upstream deps, downstream consumers (top-5 callers), runtime collaborators |

### WHAT (co se mění)

| Sekce | Obsah |
|-------|-------|
| `## Impact` | (legacy v1.2.0 — apps affected enumeration) |
| `## Impact Analysis` | 16-axis matrix: runtime/startup/hot reload/deployment/rollback/API/security/observability/concurrency/memory/CPU/DX/CI/worktree/doctrine |
| `## Evidence` | Diff stats, file list (top-15), evidence gap acknowledgement |
| `## Technical Details` | (legacy v1.2.0 — preserved for compat) |
| `## Root Cause Analysis` | Auto-classification (doctrine drift / startup ordering / unsafe fallback / race condition / missing tests / …) + confidence |

### HOW (jak to udělat)

| Sekce | Obsah |
|-------|-------|
| `## Scope` | **In Scope** (auto from staged diff) + **Out of Scope** (explicit forbidden — refactors, cleanup, rewrites) |
| `## Implementation Strategy` | 7-step execution-grade plan (investigation → minimal patch → validation → regression → docs → rollout → rollback) |
| `## Edge Cases` | Nil states, startup degradation, missing config, hot reload, distributed nodes, race conditions, malformed inputs, timeouts, degraded mode, fallback, runtime restart |
| `## Acceptance Criteria` | Observable, precise (not "tests pass"; specific commands + behaviours) |
| `## Test Plan` | Exact commands (compile / targeted tests / doctrine / pre-commit / smoke) + before/after expectations |
| `## Regression Prevention` | Permanent protections — new tests / validators / hooks / doctrine checks / telemetry assertions |

### RISK (provozní rizika)

| Sekce | Obsah |
|-------|-------|
| `## Worktree / Parallel Session Safety` | Isolation level (REQUIRED/RECOMMENDED/optional), conflict probability, overlapping worktrees + branches, `claimed_paths` recommendation |
| `## Observability Impact` | Telemetry events, logs, tracing, metrics, alerts, gaps remaining |
| `## Deployment / Rollout` | Hot reload safety, restart requirements, migrations, phased rollout, rollback complexity |
| `## Documentation Impact` | Docs / CLAUDE.md / AGENTS.md / AIAD updates needed |
| `## Risk Assessment` | Matrix: regression / deployment / startup / concurrency / rollback / merge conflict / observability / production exposure |
| `## Rollback Plan` | Revert strategy, migration rollback, config rollback, feature-flag rollback, runtime recovery (`just production-recover`), cleanup |

### LINKS (linked context graph)

| Sekce | Obsah |
|-------|-------|
| `## Related Context` | **The hub** — doctrine policies (top-8 keyword-matched), ADRs (3 dirs), docs (app-stem), related modules, related issues, active worktrees, overlapping branches |
| `## References` | Doctrine pointer, branch, related issues from branch name, creator, WOS guidance |

### METADATA

| Sekce | Obsah |
|-------|-------|
| `## Quality Score` | 0–100 score embedded in body as HTML comment; threshold 90 = autonomous-execution-grade |
| Footer | ISO timestamp + `GITL v1.3.0 RFC-grade body` marker |

---

## Quality Scoring Rubric (0–100)

Body je hodnoceno přes **11 dimenzí**, každá má fixní bodový strop:

| Dimension | Max | Co se kontroluje |
|-----------|-----|------------------|
| Specificity | 10 | Context block + Branch ref |
| Architectural depth | 10 | Architectural Context + System Relationship Graph |
| Evidence density | 10 | Evidence section + Diff stats / Files changed |
| Operational awareness | 15 | Impact Analysis + Deployment + Observability |
| Implementation precision | 15 | Scope + Implementation Strategy + Edge Cases |
| Validation rigor | 10 | Test Plan + concrete `mix` commands |
| Regression intelligence | 10 | Regression Prevention + Root Cause Analysis |
| Linked context density | 15 | Related Context + linked docs/policies |
| Risk + rollback | 5 | Risk Assessment + Rollback Plan |
| **Celkem** | **100** | |

**Thresholdy** (z mise spec):

| Score | Klasifikace |
|-------|-------------|
| 90–100 | **Autonomous-execution-grade** — agent může pracovat bez dalšího kontextu |
| 80–89 | Strong implementation brief — vhodné pro lidský review |
| 70–79 | Incomplete — chybí 1–2 zásadní sekce |
| <70 | Reject — generátor odmítne v `--strict` módu |

`--strict` flag gate-uje na ≥90. `--fail-under N` umožňuje custom práh.

---

## Auto-Derivation (input → output)

| Input | → | Output |
|-------|---|--------|
| Title (`-t` nebo positional) | → | `## Summary` (fallback), `type/X` label (conv-commit prefix), keyword search pro related ADRs/docs/issues |
| Staged files (`--from-staged`) | → | `scope/X` label (longest path match), Apps affected, Diff stats, related modules, related docs, architectural layer |
| Commit-msg (`--from-commit-msg`) | → | Title (line 1), Summary (lines 3+) |
| Atomic gap JSON (`--from-json`) | → | Body wholesale, labels merged, milestone/assignee inherited |
| Branch name | → | Related issues (`feature/123-…` extracts `#123`), branch field |
| `git worktree list` | → | Active overlapping worktrees |
| `git log --since=30d` per file | → | Recently-touched branches (parallel-session detection) |
| `mix.exs` parse | → | Upstream apps (subsystem graph) |
| `defmodule` parse staged `.ex` | → | Related modules + caller grep |
| `.aiad/policies/*.policy.md` keyword scan | → | Doctrine policies in Related Context |
| 3× ADR dir keyword scan | → | Related ADRs |
| `glab issue list --search` | → | Related issues (best-effort) |

---

## Linking Standards

### File links

- **Relative repo paths** — `apps/prismatic_api/lib/...ex` (ne absolutní, ne URL)
- **Markdown link syntax kde tool podporuje** — `[\`text\`](path)` — GitLab a GitHub renderery oboje render correctly
- **Grouped by subsystem** — Doctrine Policies / ADRs / Documentation / Modules / Issues / Worktrees — separated lists, ne jeden plochý seznam

### Module links

- **FQN format** — `PrismaticApi.Security.ApiShield` (capitalized, dot-separated)
- **Top-N capping** — max 10 modules, max 5 callers — readable, ne firehose

### ADR links

- **3 path locations** searched — `docs/adr/`, `docs/adrs/`, `docs/architecture/adr/`
- **Top-8 cap** across all 3 — keyword relevance ranking (best-effort)

### Issue links

- **`#NNN` format** — GitLab auto-link
- **From branch name** — `feature/123-...` extracts `#123` automatically
- **From `glab` search** — full-text search title keywords (best-effort, ≤5 results)

### Worktree links

- **Path + branch** — `\`/path/to/wt\` on branch \`branch-name\``
- **REPO_ROOT excluded** — only show *other* worktrees

---

## Evidence Standards

Co dělá evidence "good enough"?

- **Diff statistics**: vždy přítomny pokud staged > 0 soubory
- **File list (top-15)**: capped, ostatní counted as `… and N more files`
- **Line references**: doporučeno doplnit ručně pro key changes (`apps/foo.ex:142-150`)
- **Validator outputs**: ručně paste z `mix compile --warnings-as-errors`, `mix credo`, `mix dialyzer`, `mix check.doctrines`
- **Crash evidence / startup logs**: paste z `iex -S mix` nebo prod logs (sanitized)
- **Evidence Gap acknowledgement**: pokud body je generated bez staged diff, automatic Evidence Gap notice + acquisition strategy

---

## Architectural-Context Standards

Auto-derived **layer classification** (path → layer):

| Path pattern | Layer |
|--------------|-------|
| `*router.ex*`, `*endpoint.ex*`, `*api/v1*` | `api-boundary` |
| `*_live.ex*`, `*_component.ex*` | `ui/liveview` |
| `*application.ex*`, `*supervisor.ex*` | `otp-supervision` |
| `*ecto*`, `*migrations*`, `*repo.ex*` | `storage/persistence` |
| `*security*`, `*auth*`, `*shield*` | `security-boundary` |
| `*telemetry*`, `*metrics*`, `*tracing*` | `observability` |
| `*crawler*`, `*adapter*`, `*osint_sources*` | `external-integration` |
| `*test/*`, `*_test.exs` | `testing` |
| `.aiad/*`, `policies/*` | `doctrine/governance` |
| `.githooks/*`, `scripts/*`, `Dockerfile*` | `infrastructure/tooling` |
| (else) | `core/domain` |

Layer determines:
- **Subsystem role** description (auto-rendered)
- **Lifecycle role** (runtime / startup / migration window / WebSocket session)
- **Boundaries crossed** (HTTP / DB / WS / asset pipeline / …)
- **Runtime collaborators** (Endpoint / Repo / supervisor / telemetry events)
- **Risk classification** (api/security/otp/storage = high; ui/external/observability = medium; else = low)

---

## Worktree / Parallel-Session Safety

Generátor automaticky detekuje:

1. **Overlapping worktrees** — `git worktree list --porcelain`, vyloučí REPO_ROOT
2. **Recently-touched branches** — pro každý staged soubor: `git log --all --since=30days -- <file>`, exclude `main`/`HEAD`/current branch
3. **Conflict probability**:
   - `low` — žádný overlap
   - `medium` — pouze worktrees nebo pouze branches
   - `high` — oboje

Doporučení:
- `high` → **REQUIRED** isolated worktree (`just wt-new claude <slug>`)
- `medium` → **RECOMMENDED** isolated worktree
- `low` → optional

`claimed_paths` recommendation pro `just wt-claim` je odvozen z apps affected list.

---

## CI/CD Integration

### Snapshot tests

```bash
bash scripts/test-gitl-create-issue.sh           # 43 assertions
bash scripts/test-gitl-create-issue.sh --verbose # + full body dump
```

Spouštěno v CI jako součást doctrine validation. Skip-uje se pokud origin není GitLab nebo glab není autentikován (graceful degradation).

### Atomic gap-analysis pipeline

`.aiad/pipelines/automated-gap-analysis.pipe.md` Phase 3 volá:

```bash
for f in tmp/atomic_issue_*.json; do
  scripts/gitl-create-issue.sh --from-json "$f"
done
```

V1.3.0 backwards-compatible — `--from-json` přijímá body wholesale a nepředělává auto-derivation. Pro upgrade gap-analysis output na RFC-grade body: **pre-render** rich body do JSON's `.description` field před voláním scriptu.

### Quality gate v CI

```yaml
# .gitlab-ci.yml example
gitl-issue-quality:
  script:
    - scripts/test-gitl-create-issue.sh
    - bash scripts/gitl-create-issue.sh --json --strict --from-staged > /tmp/preview.json
    - jq -e '.autonomous_execution_grade == true' /tmp/preview.json
```

---

## Troubleshooting

| Problem | Cause | Fix |
|---------|-------|-----|
| `quality score N < threshold M` (exit 30) | `--strict` / `--fail-under` gate | Doplnit slabé sekce — viz Quality Score breakdown |
| `glab not authenticated` (exit 13) | first-time setup | `glab auth login --hostname gitlab.com` |
| `origin not on gitlab` (exit 12) | non-GitLab remote | Přepnout origin nebo přidat upstream remote |
| `--from-staged requires staged files` | `git status` shows nothing staged | `git add <files>` první |
| `json missing .title or .description` (exit 21) | malformed atomic JSON | Zkontrolovat `jq -e '.title and .description'` |
| Score 95 not 100 | typically missing diff stats / files | Stage actual files, ne jen title |
| ADRs not auto-detected | keywords below 4-char min | Refine title to use 4+-char domain terms |

---

## Backwards Compatibility Guarantee

**Každý** v1.2.0 issue body satisfies v1.3.0 contract. Upgrade je **strict superset**:

- Všechny v1.2.0 sekce zachovány: Summary / Context / Impact / Technical Details / Acceptance Criteria / References
- Všechny CLI flags zachovány: `-t/--title`, `-l/--label`, `-p/--priority`, `-m/--milestone`, `-a/--assignee`, `-b/--body`, `-s/--summary`, `--type`, `--from-commit-msg`, `--from-json`, `--from-staged`, `--dry-run`
- Všechny exit kódy zachovány: 0 / 2 / 10 / 11 / 12 / 13 / 20 / 21
- **Nově přidáno**: 3 flags (`--strict`, `--fail-under`, `--json`), 1 exit kód (30 = quality gate fail), 16 sekcí, linked-context graph, quality scoring

**Migration**: žádná. Existující skripty volající generátor pracují beze změny.

---

## Future Work

Otevřené body, které v1.3.0 explicitně **NEŘEŠÍ**:

- **Markdown snapshot diffing** — body comparison přes literal markdown snapshot soubory (aktuálně ověřuje pouze section presence + envelope shape, ne literal content)
- **Cross-issue dedup detection** — `glab` search je best-effort; nedělá hash/fingerprint dedup
- **ADR auto-creation suggestion** — když permanent architectural decision detected, link to "create ADR" template
- **GitHub support** — current implementation je GitLab-only (origin check + glab CLI); GitHub variant by vyžadoval gh CLI parallel path

---

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Prismatic Platform
**See also**: [GITL Doctrine](../../.aiad/policies/gitl-traceability-doctrine.policy.md), [WOS Documentation](git-worktree-operating-system.md), [CLAUDE.md](../../CLAUDE.md)
