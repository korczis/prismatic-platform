# Issue Generation — RFC-Grade Engineering Briefs (GITL v1.4.0)

**Verze**: 1.1.0 (2026-05-09 — doprovází GITL v1.4.0; reaguje na bad-case audit `Summary: main`)
**Autor**: Tomáš Korcak (korczis)
**Doctrine**: GITL — [`.aiad/policies/gitl-traceability-doctrine.policy.md`](../../.aiad/policies/gitl-traceability-doctrine.policy.md)

> 🇨🇿 **Co je nového ve v1.4.0** (oproti v1.3.0):
> - **Penalty-based quality scorer** — startuje na 100, aplikuje cap-y za detekované defekty (placeholder phrases → 60, duplicate H2 → 75, title==branch → 70, prázdný Problem Statement → 80, Related Context bez relevance reasons → 85, chybějící required section → 50). Přepsalo přefouknutý presence-only scorer který dával 100/100 i rozbitým výstupům.
> - **Strict body validator** — `--strict` mód odmítne vytvořit issue s placeholder frázemi, duplicitními H2 sekcemi, nebo titulkem rovným názvu větve. Exit 30 BEFORE glab call.
> - **Title fallback fix** — pro `--from-staged` na branch=main/master/HEAD generátor NIKDY nepoužije raw branch name. Místo toho: (1) konvenční commit z `git log -1 --pretty=%s`, (2) change-class + top-level adresáře.
> - **Change-class detector + scope-aware sections** — `repo-hygiene` / `docs-only` / `infra-tooling` / `ci-cd` / `database` / `web` / `tests` / `app-runtime`. Edge Cases / Lifecycle role / Test Plan se adaptují podle třídy. Konec generic GenServer / hot-reload / supervisor-strategy bullets pro `.gitignore` změny.
> - **Lifecycle role fix** — defaultní hodnota už NENÍ `runtime`. Repo-hygiene → "repository metadata / pre-commit surface". Docs-only → "documentation only (no runtime impact)". Infra-tooling → "developer tooling / pre-commit surface".
> - **Related Context relevance reasons** — každá doctrine policy / ADR / doc dostane jednořádkový důvod (`_relevance: governs PERF pillar..._`). Default cap 5/5/5; `--verbose-context` zvyšuje na 15/15/15.
> - **Technical Details vs Evidence dedup** — Technical Details nyní emituje per-file `+/−` Δ tabulku (`git diff --cached --numstat`). Žádná duplicita s Evidence.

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

## Quality Scoring (v1.4.0 — penalty-based)

Body startuje na **100** a aplikuje **cap-y** podle detekovaných defektů. Worst cap wins:

| Detected defect | Cap | Detekce |
|-----------------|-----|---------|
| Unresolved placeholder phrase | **≤60** | `To be deepened` / `refine during review` / `populate during` / `describe current` / `Classify after deeper` / `layer-specific` / bare `TBD` / `TODO` |
| Duplicate H2 section | **≤75** | `^## ` lines deduplicated → if duplicates → cap |
| Title equals branch name | **≤70** | `title == branch` literal compare |
| Missing concrete Problem Statement | **≤80** | `## Problem Statement` block empty or contains banned phrase |
| Related Context lacks relevance reasons | **≤85** | `## Related Context` exists but no `relevant because` / `relevance:` / `why:` markers |
| Required structural section absent | **≤50** | One of Summary / Problem Statement / Context / Evidence / Scope / Acceptance Criteria / Test Plan / Related Context / References missing — body is skeletal-broken |

Banned phrase list lives in `QUALITY_BANNED_REGEX` constant in the script + is verified by both the scorer AND `validate_body()` so they never disagree.

**Thresholds**:

| Score | Klasifikace |
|-------|-------------|
| 90–100 | **Autonomous-execution-grade** — agent může pracovat bez dalšího kontextu |
| 80–89 | Strong brief — chybí drobné dopřesnění |
| 60–79 | Defektní — má alespoň jeden cap-trigger; oprava před merge nutná |
| ≤50 | Skeletal-broken — povinná sekce chybí; generátor odmítne |

`--strict` gate-uje na ≥90 + spouští `validate_body()` který vrátí exit 30 dříve než glab call při placeholder/duplicate/title==branch.

### Concrete cap example

Bad-case z auditu (`Summary: main`, placeholder fráze, duplicate Diff statistics):

| Defect detected | Cap |
|-----------------|-----|
| Placeholder fráze (`To be deepened during review`, `refine during review`, …) | 60 |
| Title equals branch name (`main`) | 70 |
| Duplicate H2 (`## Diff statistics` × 2 přes Evidence + Technical Details) | 75 |
| **Final score** (worst cap wins) | **60** |

Pre-fix tento brief dostával **100/100** od presence-only scoreru. Post-fix dostává **60** a v `--strict` módu **se nevytvoří vůbec**.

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

## Change-Class Detection (v1.4.0)

Generátor detekuje **dominant change class** ze staged file paths a podle ní volí scope-aware obsah pro Edge Cases / Lifecycle role / Test Plan / Root Cause Analysis. Jedna třída vyhrává (most-specific first):

| Class | Trigger | Lifecycle role | Edge Cases focus |
|-------|---------|----------------|------------------|
| `database` | `apps/*/priv/repo/migrations/*` | runtime + restart window | forward+rollback / locking / backfill / index changes |
| `web` | `*router*.ex` / `*endpoint*.ex` / `*_live.ex` / `*_component.ex` / `apps/*/assets/*` / `priv/static/*` | runtime + restart window | PERF fence / Flowbite hygiene / browser compat / a11y / mobile |
| `tests` | `*_test.exs` / `apps/*/test/*` (no other apps/) | test-time only | naming / isolation / async safety / fixtures / determinism |
| `app-runtime` | `apps/*` (else branch) | runtime + restart window | nil states / startup / config / race / timeouts / fallback |
| `ci-cd` | `.gitlab-ci*` / `.github/workflows/*` | CI pipeline | job graph / cache / runner tags / secret exposure |
| `repo-hygiene` | `.gitignore` / `.gitattributes` / allowlists / `.githooks/*` (wins over `infra-tooling` if both) | repository metadata / pre-commit surface | false +/− / allowlist semantics / .gitignore precedence / pre-commit integration / submodule boundaries |
| `infra-tooling` | `scripts/*` (no repo-hygiene markers) | developer tooling / pre-commit surface | CLI behaviour / exit codes / shell portability / path handling / idempotency |
| `doctrine` | `.aiad/*` / `.claude/*` (no scripts/repo) | governance / pre-commit + CI gates | bypass discipline / parity / banned-pattern coverage / policy-doc sync |
| `docs-only` | `docs/*` / `*.md` / `README*` (no apps/scripts/repo) | documentation only (no runtime) | broken links / fence balance / accuracy / bilingual hygiene |

This detection killed the v1.3.0 horoscope where `.gitignore` + `scripts/audit_garbage.sh` produced "GenServer restart behavior", "distributed nodes", "hot reload", "supervisor strategy" edge cases.

---

## Related Context Caps + Relevance Reasons (v1.4.0)

Každá entry v `## Related Context` má nyní **embedded relevance reason**:

```markdown
**Doctrine Policies** (cap: 5):

- [`.aiad/policies/team-no-bypass-doctrine.policy.md`](.aiad/policies/team-no-bypass-doctrine.policy.md) — _relevance: governs bypass discipline for any pre-commit/CI gate touched here_
- [`.aiad/policies/perf-runtime-fence.policy.md`](.aiad/policies/perf-runtime-fence.policy.md) — _relevance: governs PERF pillar (performance fence) for any request-path change_
```

Default caps: **5 doctrine policies / 5 ADRs / 5 docs**. Override:

```bash
scripts/gitl-create-issue.sh --verbose-context --from-staged   # 15/15/15
```

Reasons jsou odvozeny z file-stem keywords vs. (title + change_class + scope). Recognized policy name patterns mají dedicated reason (TEAM, SEAL, ZERO, PERF, NMND, TACH, DEPS, RDME, OTEL, WOS, hygiene, CZE, production-validation). Ostatní dostávají generic "keyword-matched against diff".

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

## Title Fallback Rules (v1.4.0)

Pro `--from-staged` bez `-t/--title` se titulek odvozuje takto, v pořadí strategií:

1. **Konvenční commit z poslední commit message** — pokud `git log -1 --pretty=%s` vrací řetězec splňující regex `^(feat|fix|refactor|chore|docs|test|perf|build|ci|style|revert|security)(\([^)]+\))?:\s+.+`, použije se verbatim.
2. **Branch slug** — pokud branch má tvar `feature/foo-bar`, `fix/baz`, `refactor/qux`, atd. (NE `main`/`master`/`HEAD`/prázdné), slug se použije jako titulek (s prefixem `chore(<app>): ` pokud staged files dotýkají `apps/*`).
3. **Change-class fallback** — `chore(repo): repository hygiene update (...)`, `docs: documentation update (...)`, `chore(scripts): tooling update (...)`, `feat(db): schema/migration change`, atd.

**Hard guard**: pokud cokoliv nakonec produkuje `title == branch`, generátor warn-uje a re-derive-uje přes change-class fallback. Branch=main NIKDY neproniká do `## Summary`.

---

## Backwards Compatibility Guarantee

**Každý** v1.2.0 / v1.3.0 issue body satisfies v1.4.0 contract pro existující call sites. Upgrade je **strict superset CLI** + **breaking pro quality scoring**:

- Všechny v1.2.0/v1.3.0 sekce zachovány: Summary / Context / Impact / Technical Details / Acceptance Criteria / References (snapshot test T5 chrání)
- Všechny CLI flags zachovány: `-t`, `-l`, `-p`, `-m`, `-a`, `-b`, `-s`, `--type`, `--from-commit-msg`, `--from-json`, `--from-staged`, `--dry-run`, `--strict`, `--fail-under`, `--json`
- Všechny exit kódy zachovány: 0 / 2 / 10 / 11 / 12 / 13 / 20 / 21 / 30
- **Nově přidáno (v1.4.0)**:
  - 1 flag (`--verbose-context`)
  - Penalty-based scoring (breaking pro CI gates: stejný brief teď může dostat nižší skóre)
  - Strict body validator (může exit 30 i když starý scorer dával ≥90)
  - Title fallback rule změna (branch=main už nepronikne)

**Migration**: pokud máte CI gate na `quality_score >= N`, ověřte, že váš generated brief stále splňuje práh (penalty scorer je přísnější). Doporučeno: spustit `bash scripts/test-gitl-create-issue.sh` v CI před každým merge.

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
