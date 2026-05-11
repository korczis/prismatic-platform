---
name: IINTEL — Issue Intelligence Schema Doctrine
pillar: IINTEL
authority: P1 (ADVISORY → BLOCKING)
scope: All issues created via PrismaticIssueIntel.create/2
created: 2026-05-10
last_updated: 2026-05-11
related_pillars: [NMND, TACH, SEAL, ZERO, GITL, DOCS, NCLB]
related_policies:
  - cze-czech-language-excellence.policy.md
  - docs-documentation-standard.policy.md
  - gitl-gitlab-integration.policy.md
enforcement:
  - pre-commit: .githooks/pre-commit.d/55-iintel-schema-check (ADVISORY)
  - ci: mix check.doctrines --pillar iintel (planned)
  - skill-integration: .claude/skills/issues, .claude/skills/gitlab-sync
  - audit-log: .trinity-hooks.log entries tagged [IINTEL]
bypass:
  - per-commit: [skip-iintel] tag in commit message body
  - per-session: IINTEL_BYPASS=1 environment variable
  - per-file: <!-- iintel-skip --> header marker
---

# IINTEL — Issue Intelligence Schema Doctrine (Pillar #23)

> 🇨🇿 **Manažerské shrnutí**: Každý issue artefakt v platformě Prismatic
> (whether GitLab issue, GitHub issue, knowledge-graph node, nebo
> interní due-diligence záznam) musí projít přes kanonický schema
> `PrismaticIssueIntel.Issue` definovaný v aplikaci
> `apps/prismatic_issue_intel/`. Schema obsahuje 22 sekcí pokrývajících
> popis, blast radius, runtime state, recovery playbook, autonomous
> execution constraints, validation commands a další klíčové domény.
>
> Issue Intelligence schema vznikl jako reakce na nekonzistentní
> kvalitu issue artefaktů napříč týmem — někteří členové psali detailní
> reporty s causal graphs, jiní stručné jednořádkové texty. To vedlo k
> deterministickému selhání AI agentů, kteří se na issues spoléhají
> jako na kontext: nemohli rozlišit, jestli issue je v kvalitě "gold
> standard" (skóre ≥90) nebo "draft" (skóre <60). Pilíř IINTEL
> kodifikuje minimum acceptable quality: každý issue musí dosáhnout
> skóre ≥50/100 podle 10-dimenzionálního scoreru (architecture
> awareness, specificity, evidence density, ...).
>
> **První kroky (Phase 3.F, 2026-05-11)**: pilíř je registrován jako
> **ADVISORY** (pre-commit hook varuje, neblokuje). Po dvouměsíčním
> observational period (do 2026-07-11) bude eskalován na **BLOCKING**
> u P0/P1 issues. Bypass je možný přes `[skip-iintel]` commit tag
> (per-commit) nebo `IINTEL_BYPASS=1` env (emergency, audit-logged).
>
> **Net effect**: konzistentní quality bar pro všechny issue artefakty,
> deterministická konzumace AI agenty, redukce "lost context" mezi
> issue creation a resolution. Issue Intelligence schema je nyní 23.
> pilíř doktríny Prismatic Platform.

## Proclaimed Claim

> Every issue artifact emitted by any tool (GitLab CLI wrapper, Mix
> task, AI agent, manual entry) MUST conform to the canonical
> `PrismaticIssueIntel.Issue` schema and score ≥50/100 via
> `PrismaticIssueIntel.Scorer`. Below 50 is `:rejected`; below 60 is
> `:draft` (advisory warning only). Above 75 is `:acceptable`; above 90
> is `:gold`. P0/P1 issues MUST score ≥75 (acceptable or better).

## Policy

### Canonical schema source of truth

- Module: `PrismaticIssueIntel.Issue` (in `apps/prismatic_issue_intel/lib/`)
- Schema version: 1.0.0 (per-issue `schema_version` field for graceful evolution)
- Renderer: `PrismaticIssueIntel.Renderer.Default` (22-section markdown)
- Validator: `PrismaticIssueIntel.Validator` (returns violations list)
- Scorer: `PrismaticIssueIntel.Scorer` (10-dimension 0-100 scoring)

### Mandatory schema entry points

All issue creation MUST go through `PrismaticIssueIntel.create/2`:

```elixir
{:ok, issue, markdown} = PrismaticIssueIntel.create(%{
  title: "Authorization middleware silently accepts malformed headers",
  severity: :p1,
  issue_type: :bug,
  description: %{what: "...", why: "...", current_behavior: "..."},
  affected_modules: [...]
})
```

Direct `%Issue{}` struct construction is **forbidden in production code
paths** because it bypasses:

1. Auto-fill hooks (`BlastRadius`, `RuntimeState`, `Coordination`,
   `ChangeClassifier`)
2. `LinkResolver` enrichment (ADRs, docs, tests, commits)
3. Validator + Scorer integration
4. Graph persistence side-effects
5. GitLab auto-create hook

Acceptable exceptions: tests, fixtures, schema-derivation tooling.

### Scoring thresholds

| Verdict        | Total Score | Pre-commit (advisory phase) | Pre-commit (blocking phase, 2026-07-11+) |
|----------------|-------------|------------------------------|------------------------------------------|
| `:gold`        | ≥ 90        | OK                           | OK                                       |
| `:acceptable`  | 75 – 89     | OK                           | OK                                       |
| `:draft`       | 60 – 74     | WARN                         | WARN (P2/P3); BLOCK (P0/P1)              |
| `:rejected`    | < 60        | WARN                         | BLOCK (all severities)                   |

### Banned patterns

- **Direct Issue struct creation in `lib/` paths**: bypasses pipeline
  hooks. Use `PrismaticIssueIntel.create/2` instead.
- **Missing required fields**: `title`, `severity`, `issue_type`,
  `description` are non-negotiable.
- **Empty `linked_artifacts` for P0/P1 severities**: must include
  ≥1 ADR, doc, or related issue link.
- **Bug issues without `test_plan.regression_guarantee` ≥20 chars**:
  TACH NON-BYPASSABLE requirement; regression test must be linked.
- **Confidence with vague unknowns**: strings like "TBD", "N/A",
  "unknown" are NMND violations. Each unknown must be ≥10 chars and
  specific.
- **Patterns from forbidden taxonomy**: `:general_bug`, `:tech_debt`,
  `:misc`, `:other`, `:tbd` (per `Pattern.forbidden_patterns/0`).

### Enforcement levels

#### Advisory (current — Phase 3.F)

- Pre-commit hook `55-iintel-schema-check` warns when:
  - `apps/prismatic_issue_intel/lib/**/*.ex` files compile with warnings
  - `mix test` in the app fails
  - Direct `%Issue{}` construction is detected in `lib/` paths
- Output: WARN only; commit proceeds.

#### Blocking (planned — 2026-07-11+)

- Pre-commit hook escalated to BLOCK for:
  - P0/P1 issues scoring <75
  - All issues scoring <60
  - Schema-version drift (issue with `schema_version` not matching
    `PrismaticIssueIntel.Issue.current_schema_version/0`)
- CI gate `mix check.doctrines --pillar iintel` added with strict mode.

### Validation commands

```bash
# Run app-specific tests (TACH expansion property tests included)
cd apps/prismatic_issue_intel && mix test

# Compile with warnings-as-errors
cd apps/prismatic_issue_intel && mix compile --warnings-as-errors

# Run a quality-scoring dry-run on an example issue
mix issue_intel.create --dry-run --score-only \
  --title "Example issue" --severity p2 --issue-type bug \
  --description-what "X" --description-why "Y" --description-current "Z"

# Property tests only
cd apps/prismatic_issue_intel && mix test --only property
```

### Bypass mechanisms

#### Per-commit (`[skip-iintel]`)

Include the literal tag in the commit message body:

```
fix(api): handle malformed auth header

The issue tracker entry is a quick draft to enable a hot-path
rollout. Full IINTEL schema will follow in a separate audit.

[skip-iintel]
```

The bypass is logged to `.trinity-hooks.log` with the commit SHA for
later audit.

#### Per-session (`IINTEL_BYPASS=1`)

```bash
IINTEL_BYPASS=1 git commit -m "..."
```

Use only for emergency situations (production incident, broken hook
itself). Each bypass increments the bypass-counter and triggers an
audit-log entry. Repeated use in a 7-day window triggers a TEAM
doctrine review.

#### Per-file (`<!-- iintel-skip -->`)

Place at the top of an issue body file when the artifact is
intentionally schema-noncompliant (e.g., legacy issue migration
in progress, third-party imported tracker entry).

## References

- Phase 3 design doc:
  `docs/architecture/issue-intelligence/canonical-architecture.md`
- Schema reference:
  `docs/architecture/issue-intelligence/canonical-schema.md`
- Validation + scoring spec:
  `docs/architecture/issue-intelligence/validation-and-scoring.md`
- Validator module: `apps/prismatic_issue_intel/lib/prismatic_issue_intel/validator.ex`
- Scorer module: `apps/prismatic_issue_intel/lib/prismatic_issue_intel/scorer.ex`
- Property tests: `apps/prismatic_issue_intel/test/prismatic_issue_intel/property_test.exs`
- Related pillars: NMND (no vague stubs), TACH (regression guarantee),
  SEAL (security-classed issues require human review), DOCS (linked
  artifacts), GITL (commit ↔ issue traceability).

## Audit trail

- 2026-05-10 — Phase 3.B+ IINTEL pillar registered in
  `pillars_applicable` enum (Issue.pillar_t).
- 2026-05-11 — Phase 3.F — pre-commit hook `55-iintel-schema-check`
  added (ADVISORY); property tests via `:stream_data` (26 new
  property tests covering Validator/Scorer/Renderer/ChangeClassifier
  totality + bounds).
- 2026-07-11 — planned escalation to BLOCKING for P0/P1 <75 and all
  <60 (post observational period).
