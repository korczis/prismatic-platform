# GITL — Doktrína traceability a propojení s GitLabem (GitLab Integration & Traceability Linkage)

**Policy ID**: GITL-TRACEABILITY-DOCTRINE
**Plný název**: GitLab Integration & Traceability Linkage
**Akronym**: GITL
**Autorita**: ARCHER SUPREME (COSMIC CLEARANCE)
**Vynucování**: POVINNÉ — pre-commit hook blokující
**Verze**: 1.3.0 (RFC-grade body 2026-05-09)
**Vytvořeno**: 2026-03-16
**Autor**: Tomáš Korcak (korczis)

---

## 🇨🇿 Manažerské shrnutí

GITL pilíř (GitLab Integration & Traceability Linkage) je 14. doktrinální pilíř a říká: **každý řádek kódu v platformě musí být dohledatelný zpět k požadavku a odpovědnému člověku**. Bez traceability je codebase historický artefakt — víte, *co* tam je, ale ne *proč* to tam je, *kdo* to chtěl, a *jaký problém* to řešilo. GITL tuto díru zavírá tím, že mechanicky propojuje commits, branches a merge requests s GitLab issues, milestones a labels.

V praxi to znamená několik konkrétních pravidel. **Conventional commit format** je povinný: každá zpráva musí začínat prefixem typu (`feat:`, `fix:`, `refactor:`, `docs:`, `chore:`, `test:`, `perf:`, `security:`) a obsahovat scope. Pre-commit hook tento formát ověřuje a odmítne commit s vágními zprávami typu „update stuff“. **Commit-issue linkage** je od verze 3.0.0 (2026-05-03) **STRIKTNĚ POVINNÁ pod NMND doktrínou**: každý commit MUSÍ obsahovat odkaz na GitLab issue (`Refs: #123`, `Closes #456`, `Fixes #789`, `Resolves #NNN`, `Related: #NNN`, `Part of #NNN`, `See: #NNN`). Bypass markery `[skip-gitl]`, `GITL:EXEMPT`, `GITL:CONTEXT_UPDATE` byly **odstraněny** — historicky 372/372 commitů (100%) je obcházelo, prokazujíc že každá human-typed bypass cesta degraduje na default. Stejně tak byly odstraněny convention-prefix exemptions (style/refactor/test/perf/build/ci/revert/feat(doctrine)). Friction-removal: pokud issue ještě neexistuje, vytvořte ho jedním příkazem `scripts/gitl-create-issue.sh "<title>"` — vrátí `#NNN` na stdout a zkopíruje `Refs: #NNN` do clipboardu. Zbývající úzké výjimky pokrývají pouze machine-verifiable případy: merge commits, revert merge commitů, initial commit (no parent), a autorizovanou automaci (bot autor + strukturovaný `GITL-Automation: <tool>/<run-id>` trailer kde tool ∈ {chronic, gitlab-ci, dependabot, quality-dna-sync}).

**Issue structure** definuje povinný tvar issue: titul pod 100 znaků, alespoň jeden type label (`type/feat`, `type/fix`, atd.), alespoň jeden scope label (`scope/quantum`, `scope/web`, atd.), priority label (`priority/P0` až `priority/P3`), milestone a assignee. Description musí obsahovat sekci Summary a Acceptance Criteria. Tato struktura vznikla z empirického pozorování: issues bez akceptačních kritérií se neuzavírají, protože nikdo neví, kdy jsou hotové. **Branch naming** sleduje vzor `{type}/{issue-number}-{description}`, což umožňuje automatické párování branch ↔ issue v CI/CD.

Důvod této disciplíny je provozní. Platforma s 552 agenty, 92 apps a denními commits potřebuje audit trail, který přežije roky. Když za rok někdo bude debugovat regresi v Decision Engine, GITL umožní vystopovat změnu zpět ke commitu, ke commit message s issue číslem, k issue popisující původní požadavek, a k merge requestu s kódovým review. Bez GITL se tato řetězová stopa rozpadá a debugování se stává hádáním. Výjimky existují pro automatické commity (`chore: update platform context`) a emergency commits označené `[skip-gitl]` se zdůvodněním post-hoc.

GITL je 14. pilíř doktrinálního rámce **3NL+NMND+NWB+FLLM+M5M+NCLB+TACH+ZERO+PERF+SEAL+DEPS+DOCS+OTEL+GITL**.

---

## Original English specification

## Doctrine Statement

**Every commit, branch, and code change in the Prismatic Platform MUST be linked to a GitLab issue. Every issue MUST belong to a milestone, carry appropriate labels, and maintain full traceability from requirement to implementation to verification. No unlinked work reaches the codebase. The commit-message hook is STRICTLY BLOCKING (v3.0.0+, 2026-05-03) under NMND — all human-typed bypass markers ([skip-gitl], GITL:EXEMPT, GITL:CONTEXT_UPDATE) and convention-prefix exemptions have been REMOVED. Use `scripts/gitl-create-issue.sh "<title>"` to create an issue in 5 seconds (prints #NNN, copies "Refs: #NNN" to clipboard).**

GITL is the 14th doctrine pillar: **3NL+NMND+NWB+FLLM+M5M+NCLB+TACH+ZERO+PERF+SEAL+DEPS+DOCS+OTEL+GITL**

---

## Core Principles

### 1. COMMIT-ISSUE LINKAGE (STRICTLY BLOCKING — NMND, v3.0.0)

Every commit message MUST reference at least one GitLab issue. The
commit-msg hook (`.githooks/commit-msg.d/10-gitl-issue-linkage` v3.0.0)
blocks every commit without a `#NNN` reference. There is no human-typed
bypass; the previously-honored markers `[skip-gitl]`, `GITL:EXEMPT`,
`GITL:CONTEXT_UPDATE` and the convention-prefix exemptions
(style/refactor/test/perf/build/ci/revert/feat(doctrine)) have been
removed because they degraded to default — 372 of 372 lifetime commits
under v1.0.0 used them.

**No issue yet?** `scripts/gitl-create-issue.sh "<title>"` creates one
in 5 seconds with auto-detected scope from staged files; prints `#NNN`
to stdout and copies `Refs: #NNN` to your clipboard.

**Accepted Formats**:
```
feat(scope): description

Refs: #123
Co-Authored-By: Claude Opus 4.6 (1M context) <noreply@anthropic.com>
```

```
fix(scope): description

Closes #456
Co-Authored-By: Claude Opus 4.6 (1M context) <noreply@anthropic.com>
```

**Valid Issue Reference Keywords**:
- `Refs: #NNN` - References issue (keeps open)
- `Closes #NNN` - Closes issue on merge
- `Fixes #NNN` - Fixes issue on merge
- `Resolves #NNN` - Resolves issue on merge
- `Related: #NNN` - Related issue reference
- `Part of #NNN` - Partial work toward issue
- `See #NNN` - Cross-reference

**Multiple Issue References**:
```
feat(quantum): implement decision framework

Refs: #1409, #1410
Closes #1408
```

### 2. ISSUE STRUCTURE (MANDATORY — RICH BODY, v1.2.0)

Every GitLab issue MUST have:

| Field | Requirement | Example |
|-------|-------------|---------|
| **Title** | Clear, actionable, <100 chars | `fix(quantum-tests): align test API with implementation` |
| **Labels** | >=1 type label + >=1 scope label + 1 priority | `type/fix`, `scope/quantum`, `priority/P1` |
| **Milestone** | MUST be assigned to active milestone | `v1.0.0-rc1` |
| **Description** | 6-section rich body (see §3) | See template below |
| **Assignee** | MUST have at least one assignee | `@korczis` |

**Single point of implementation**: `scripts/gitl-create-issue.sh` (or `just
gitl-create-issue …`) is the ONLY sanctioned path to create an issue. It
auto-derives scope/type/priority/milestone, renders the rich body, and
copies `Refs: #NNN` to the clipboard. The same script handles all
input modes: positional title, `-t/--title`, `--from-commit-msg`,
`--from-staged` (auto-derive from staged diff), and `--from-json`
(ingest atomic gap-analysis JSON).

### 3. RICH ISSUE BODY STANDARD (MANDATORY — v1.3.0 — RFC-GRADE)

**v1.3.0 RFC-GRADE EVOLUTION (2026-05-09)**: the v1.2.0 6-section body
proved insufficient for autonomous execution. Issues lacked
architectural context, system relationships, edge-case enumeration,
operational/observability/deployment/rollback intelligence, linked
context graph, and quality scoring. The new mandatory schema is
**22+ sections + footer**, rendered automatically by
`scripts/gitl-create-issue.sh`. The legacy v1.2.0 sections (Summary /
Context / Impact / Technical Details / Acceptance Criteria /
References) are **preserved verbatim** for backwards compatibility —
v1.3.0 *expands*, never *removes*.

**v1.3.0 mandatory section list** (semantic groups):

| Group | Section | New in v1.3.0? |
|-------|---------|----------------|
| WHY | `## Summary` | (preserved) |
| WHY | `## Problem Statement` | NEW |
| WHERE | `## Context` | (preserved + enriched) |
| WHERE | `## Architectural Context` | NEW |
| WHERE | `## System Relationship Graph` | NEW |
| WHAT | `## Impact` | (preserved) |
| WHAT | `## Impact Analysis` (matrix, 16 axes) | NEW |
| WHAT | `## Evidence` | NEW |
| WHAT | `## Technical Details` | (preserved) |
| WHAT | `## Root Cause Analysis` | NEW |
| HOW | `## Scope` (in/out) | NEW |
| HOW | `## Implementation Strategy` (7 steps) | NEW |
| HOW | `## Edge Cases` | NEW |
| HOW | `## Acceptance Criteria` | (preserved + enriched) |
| HOW | `## Test Plan` | NEW |
| HOW | `## Regression Prevention` | NEW |
| RISK | `## Worktree / Parallel Session Safety` | NEW |
| RISK | `## Observability Impact` | NEW |
| RISK | `## Deployment / Rollout` | NEW |
| RISK | `## Documentation Impact` | NEW |
| RISK | `## Risk Assessment` | NEW |
| RISK | `## Rollback Plan` | NEW |
| LINKS | `## Related Context` (linked context graph) | NEW |
| LINKS | `## References` | (preserved + enriched) |
| METADATA | `## Quality Score` (0-100, threshold 90) | NEW |

**v1.3.0 auto-derived linked-context graph** (resolved at issue
creation time):

- **Doctrine policies** — keyword scan across `.aiad/policies/*.policy.md`
- **ADRs** — keyword scan across `docs/adr/`, `docs/adrs/`,
  `docs/architecture/adr/`
- **Documentation** — app-stem scan across `docs/`
- **Related modules** — `defmodule` parse of staged `.ex` files
- **Module callers** — `grep -rE 'Module.func|alias Module'` across `apps/`
- **Upstream apps** — `:prismatic_*` deps from `mix.exs` parse
- **Architectural layer** — path-pattern → layer (api/ui/otp/storage/
  security/observability/external/testing/doctrine/infra)
- **Related issues** — `glab issue list --search` (best-effort)
- **Overlapping worktrees** — `git worktree list --porcelain`
- **Recently-touched branches** — `git log --all --since=30days`
  intersect with staged paths

**v1.3.0 quality scoring** (0-100, 11 dimensions):
specificity, evidence density, architectural depth, operational
awareness, implementation precision, validation rigor, regression
intelligence, traceability richness, linked context density,
rollback clarity, risk modeling. Threshold for autonomous-execution-grade:
**90/100**. Use `--strict` to gate creation on this threshold;
`--fail-under N` for custom threshold.

**v1.3.0 new flags**:
- `--strict` — refuse to create if quality score < 90 (exit 30)
- `--fail-under N` — refuse if score < N (exit 30)
- `--json` — emit JSON envelope (`{version, title, labels[],
  milestone, assignee, branch, quality_score,
  autonomous_execution_grade, body}`) instead of creating; suitable
  for CI/automation/preview UIs

**v1.3.0 snapshot tests**: `scripts/test-gitl-create-issue.sh` — 43
assertions covering JSON envelope, section coverage, quality scoring,
gate exit codes, backwards compatibility, footer markers.

The original mandatory body schema (v1.2.0, 6 sections + footer) is
preserved as a strict subset — every v1.3.0 issue body satisfies the
v1.2.0 contract:

```markdown
## Summary
[1–3 sentences: WHY this issue exists, not WHAT was done]

## Context
- **Branch**: `<current-branch>`
- **Scope**: `scope/<area>`
- **Type**: `type/<kind>`
- **Apps affected**: <auto-derived from staged paths>

## Impact
[Which platform layers / SLAs / user flows are touched. If staged
files span multiple apps, this section enumerates them.]

## Technical Details
[Diff statistics, top-15 file list, key modules. Auto-rendered from
`git diff --cached --shortstat` + `--name-only`.]

## Acceptance Criteria
- [ ] Implementation merged behind appropriate review
- [ ] Tests added/updated and passing (`mix test`)
- [ ] Doctrine compliance verified (`mix check.doctrines --changed`)
- [ ] Pre-commit hooks green (ZERO/SEAL/PERF/HYGIENE/NMND/TACH/DEPS/RDME)
- [ ] Documentation updated where behaviour changed

## References
- **Doctrine**: `.aiad/policies/gitl-traceability-doctrine.policy.md` (GITL v1.2.0)
- **Branch**: `<branch>`
- **Related issues**: <auto-extracted from branch name>
- **Created via**: `scripts/gitl-create-issue.sh`

---

_Generated by `gitl-create-issue.sh` at <ISO-8601> · GITL v1.2.0 rich template_
```

**Override hooks** (rare, for hand-curated issues):
- `--body "<custom>"` replaces the auto-rendered body wholesale.
- `--summary "<text>"` replaces the auto-rendered Summary section
  (keeps Context/Impact/Technical Details/Acceptance Criteria/References).
- `--from-json <file>` ingests pre-rendered atomic gap-analysis JSON
  — the JSON's `description` field IS the body.

### 4. LABEL TAXONOMY (MANDATORY)

All issues MUST use the standardized label taxonomy:

**Type Labels** (exactly 1 required):
| Label | Description |
|-------|-------------|
| `type/feat` | New feature |
| `type/fix` | Bug fix |
| `type/refactor` | Code refactoring |
| `type/docs` | Documentation |
| `type/test` | Test additions/fixes |
| `type/chore` | Maintenance/tooling |
| `type/perf` | Performance improvement |
| `type/security` | Security fix |
| `type/doctrine` | Doctrine implementation |

**Scope Labels** (>=1 required):
| Label | Description |
|-------|-------------|
| `scope/quantum` | Quantum consciousness modules |
| `scope/web` | Web/LiveView/API |
| `scope/osint` | OSINT tools and adapters |
| `scope/infrastructure` | CI/CD, deployment, hooks |
| `scope/testing` | Test infrastructure |
| `scope/security` | Security systems |
| `scope/academy` | Academy/learning |
| `scope/storage` | Storage backends |
| `scope/core` | Core platform |
| `scope/doctrine` | Doctrine enforcement |

**Priority Labels** (exactly 1 required):
| Label | Description |
|-------|-------------|
| `priority/P0` | Critical - blocks release |
| `priority/P1` | High - must fix this sprint |
| `priority/P2` | Medium - should fix soon |
| `priority/P3` | Low - nice to have |

**Status Labels** (managed automatically):
| Label | Description |
|-------|-------------|
| `status/todo` | Not started |
| `status/in-progress` | Work ongoing |
| `status/review` | In review |
| `status/done` | Completed |

### 5. MILESTONE MANAGEMENT (MANDATORY)

Every issue MUST belong to an active milestone:

**Milestone Structure**:
```
v1.0.0-rc1  (Current sprint)
v1.0.0-rc2  (Next sprint)
v1.0.0      (Release target)
backlog     (Future work, no deadline)
```

**Rules**:
- Active milestones have due dates
- Issues without milestones are REJECTED
- Closed milestones cannot receive new issues
- Milestone descriptions contain release criteria

### 6. BRANCH-ISSUE LINKAGE (RECOMMENDED)

Branch names SHOULD reference the issue number:

**Format**: `{type}/{issue-number}-{short-description}`

**Examples**:
```
feature/1409-quantum-test-alignment
fix/1410-api-long-context-error
refactor/1411-supervision-tree
doctrine/1412-gitl-enforcement
```

### 7. MERGE REQUEST LINKAGE (MANDATORY)

Every merge request MUST:
- Reference the issue(s) it addresses
- Include `Closes #NNN` or `Refs #NNN` in description
- Have at least one approval before merge
- Pass all CI/CD checks
- Have appropriate labels matching the issue

---

## Exemptions (v3.0.0 — strict, machine-verifiable only)

Under NMND, **no human-typed bypass marker** is honored. The exemptions
below are narrow, machine-verifiable, and cover cases where a developer
literally cannot insert an issue reference (auto-generated merge subject,
empty repo, authenticated automation).

| # | Exempt Pattern | Verification |
|---|----------------|--------------|
| E1 | `Merge (branch\|remote-tracking\|tag\|commit\|pull request)` first-line | Pattern match on subject |
| E2 | `Revert "Merge ...` first-line | A revert-of-merge inherits the merge's exemption |
| E3 | Initial commit (no parent) | `git rev-parse HEAD` fails |
| E4 | Authorized bot + structured trailer | Two-factor: `git config user.email` matches `*bot@*`/`*ci@*`/`*automation@prismatic*`/`noreply@*` AND message contains exact line `GITL-Automation: <tool>/<run-id>` where tool ∈ `{chronic, gitlab-ci, dependabot, quality-dna-sync}` |

**Removed in v3.0.0** (do not use — hook will block):
- `[skip-gitl]` marker
- `GITL:EXEMPT` marker
- `GITL:CONTEXT_UPDATE` marker
- `GITL:EMERGENCY` marker
- `chore: update platform context` / `chore: update quality state` prefixes
- `feat|chore(doctrine):` prefix exemption
- `style|refactor|test|perf|build|ci|revert` prefix exemptions
- `GITL_STRICT` environment variable (strict is now the only mode)

If you find yourself wanting to use any of the removed markers,
**create a real issue** instead — `scripts/gitl-create-issue.sh
"<title>"` does this in 5 seconds.

---

## Enforcement Mechanism

### Pre-Commit Hook Validation

The `34-gitl-enforcement` pre-commit hook validates:

1. **Commit message contains issue reference** (`#NNN` pattern)
2. **Issue reference format is valid** (keyword + number)
3. **Exemption markers checked** (if present, validated)

### Pre-Push Hook Validation

The pre-push hook validates:
1. **All commits in push have issue references**
2. **Branch name follows convention** (warning only)

### CI/CD Validation

GitLab CI validates:
1. **Referenced issues exist and are open**
2. **Issues have required labels**
3. **Issues belong to active milestones**
4. **MR links to issues correctly**

---

## Compliance Commands

```bash
just validate-gitl              # Validate GITL doctrine compliance
just gitl-audit                 # Audit recent commits for issue linkage
just gitl-create-issue          # Create properly structured issue
just gitl-check-milestone       # Check milestone coverage
just gitl-label-audit           # Audit label compliance across issues
```

---

## Integration with Other Doctrines

| Doctrine | GITL Integration |
|----------|-----------------|
| **NMND** | Zero tolerance for unlinked commits |
| **NWB** | Issues document permanent architectural decisions |
| **TACH** | Test issues link to implementation issues |
| **NCLB** | Claims validated through linked issue evidence |
| **DOCS** | Documentation issues tracked and linked |
| **OTEL** | Observability changes tracked in issues |

---

## Metrics & Reporting

**GITL Health Metrics**:
- Commit linkage rate (target: 100%)
- Issue label compliance rate (target: 100%)
- Milestone coverage rate (target: 100%)
- Average time from issue creation to close
- Issue-to-commit traceability score

---

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Prismatic Platform
**Doctrine**: GITL v1.3.0 | ARCHER SUPREME COSMIC CLEARANCE

---

## Changelog

### v1.3.0 (2026-05-09) — RFC-Grade Body, Linked-Context Graph, Quality Scoring

- **Body schema expanded from 6 → 22+ sections** — RFC-grade
  engineering brief replacing the lightweight diff-receipt feel of
  v1.2.0. Every v1.2.0 section preserved verbatim (Summary / Context /
  Impact / Technical Details / Acceptance Criteria / References);
  v1.3.0 adds Problem Statement, Architectural Context, System
  Relationship Graph, Impact Analysis (16-axis matrix), Evidence,
  Root Cause Analysis, Scope (in/out), Implementation Strategy
  (7-step), Edge Cases, Test Plan, Regression Prevention, Worktree /
  Parallel Session Safety, Observability Impact, Deployment /
  Rollout, Documentation Impact, Risk Assessment, Rollback Plan,
  Related Context (linked-context graph hub), Quality Score.
- **Linked-context graph** auto-resolved at creation time — doctrine
  policies (keyword scan `.aiad/policies/*.policy.md`), ADRs (3
  locations: `docs/adr/`, `docs/adrs/`, `docs/architecture/adr/`),
  app-stem matched docs, related Elixir modules (`defmodule` parse +
  caller grep), upstream apps (`mix.exs` `:prismatic_*` parse),
  related GitLab issues (`glab issue list --search`), overlapping
  worktrees (`git worktree list`), recently-touched branches (30-day
  window).
- **Quality scoring** (0-100, 11 dimensions) — embedded in body as
  `<!-- gitl:quality-score: N / 100 -->` HTML comment + flagged
  `autonomous_execution_grade: bool` in JSON envelope. Threshold for
  autonomous-execution-grade: 90/100.
- **New flags** — `--strict` (gate on score≥90, exit 30 if below),
  `--fail-under N` (custom threshold), `--json` (emit JSON envelope
  for CI/automation, no GitLab call).
- **Snapshot tests** — `scripts/test-gitl-create-issue.sh` with 43
  assertions covering envelope shape, RFC section coverage, quality
  scoring bounds, gate exit codes, backwards compatibility, footer
  markers.
- **Backwards compatibility preserved** — every v1.2.0 issue contract
  (6 sections, footer, all CLI flags, exit codes 0/2/10/11/12/13/20/21)
  remains valid. v1.3.0 adds exit code 30 for quality-gate failure.

### v1.2.0 (2026-05-08) — Rich Body Standard

- **§3 Rich Issue Body Standard added** — replaces the legacy stub
  (Summary + Acceptance Criteria only, ~6 lines) with a mandatory 6-section
  body (Summary / Context / Impact / Technical Details / Acceptance
  Criteria / References) that mirrors the high-quality issues from the
  Dec 2025 cohort (e.g. #51 "PVM Executor Reconstructs IR Context Through
  Lossy instruction_to_node").
- **Single point of implementation** — `scripts/gitl-create-issue.sh` is
  the only sanctioned issue-creation path. 11 redundant one-shot scripts
  removed (`create-real-gitlab-issues.exs`, `convert-atomic-to-issues.exs`,
  `update_gitlab_issues.exs`, `sync-atomic-issues-to-gitlab.sh`,
  `golden-path-gitlab-sync.sh`, `gitlab-create-stub-issues.sh`,
  `create_granular_issues.sh`, `create-perimeter-mvp-issues{,-curl,-direct}.sh`,
  `create-github-issues.sh`).
- **New input modes**: `--from-staged` (auto-derive title + body from
  current staged diff) and `--from-json <file>` (ingest atomic
  gap-analysis JSON, replacing the deleted Elixir scripts).
- **Auto-derivation**: scope from longest-match staged path, type from
  conventional-commit prefix, priority from `GITL_DEFAULT_PRIORITY`,
  milestone from first active GitLab milestone.
- **`just gitl-create-issue` recipe added** — was referenced from §
  Compliance Commands since v1.0.0 but never implemented.

### v1.1.0 (2026-04-28) — CZE bilingual upgrade

- Added Czech-language management summary at the top.

### v1.0.0 (2026-03-16) — Initial doctrine

- Pre-commit hook v3.0.0 STRICT (NMND): every commit references `#NNN`.
- Bypass markers (`[skip-gitl]`, `GITL:EXEMPT`, etc.) removed —
  100% bypass rate proved they degrade to default.
