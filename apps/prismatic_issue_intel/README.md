# prismatic_issue_intel

**Engineering Intelligence Issue System for the Prismatic Platform.**

Schema version: `1.0.0` · Doctrine: 22+1 pillars (NMND, TACH, SEAL, CZE, IINTEL) · Worktree-aware

---

## 🇨🇿 Shrnutí

Tato aplikace implementuje **Engineering Intelligence Issue System** — kanonické schema, renderer, validátor, scorer a KuzuDB persistenci pro issue artifacts napříč Prismatic Platformou. Cíl: každý issue je engineering memory node + execution contract + runtime intelligence artifact + traceability anchor + multi-agent coordination primitive.

Implementace probíhá v 6 fázích (Phase 3.A → 3.F per `docs/architecture/issue-intelligence/canonical-architecture.md`). Tato aplikace je **NEW greenfield** založená 2026-05-10 v rámci 5-fázového Issue Intelligence Pipeline.

---

## What this app provides

- `PrismaticIssueIntel.Issue` — canonical struct with 22-section markdown body (~14 mandatory + 8 conditional)
- `PrismaticIssueIntel.Renderer` — behaviour with `to_markdown/2`, `to_json/2`, `to_kg_node/2` callbacks
- `PrismaticIssueIntel.Renderer.Default` — reference markdown renderer (Phase 3.A scope)
- 6 sub-schema modules: `Confidence`, `BlastRadius`, `RuntimeState`, `Recovery`, `Pattern`, `Coordination`
- `mix issue_intel.create` — Mix task entry point (Phase 3.A skeleton; full impl Phase 3.B+)

## Phase status (STEP 3 implementation)

| Phase | Scope | Status |
|:-----:|-------|:------:|
| 3.A | Core schema + renderer | ✅ completed |
| 3.B | Source Cognition + KuzuDB persistence | ✅ completed |
| 3.C | Operational/runtime intelligence | ✅ completed |
| 3.D | Validation + 0-100 scoring | ✅ completed |
| 3.E | AI hints + worktree coordination | ✅ completed |
| **3.F** | GitLab integration + final validation | 🚧 in progress |

## Architecture references

- [Canonical Architecture](../../docs/architecture/issue-intelligence/canonical-architecture.md) — master document
- [Canonical Schema](../../docs/architecture/issue-intelligence/canonical-schema.md) — Elixir struct + behaviour
- [JSON Schema](../../priv/schemas/issue-intelligence.json) — draft-2020-12 strict validation
- [Validation + Scoring](../../docs/architecture/issue-intelligence/validation-and-scoring.md) — 0-100 rubric
- [Models](../../docs/architecture/issue-intelligence/models.md) — KuzuDB graph + runtime + drift + pattern taxonomy
- [Migration Strategy](../../docs/architecture/issue-intelligence/migration-strategy.md) — phased rollout + IINTEL pillar
- [Examples](../../docs/architecture/issue-intelligence/examples.md) — gold (92) + rejected (38) + JSON payload

## Doctrine compliance

This app honors all 22 Prismatic doctrine pillars + the new IINTEL pillar (registered in Phase 3.F):

- **NMND**: every claim in generated issue body must cite source; vague stubs (`TBD`, `N/A`, `unknown`) rejected by Validator
- **TACH**: bug-fix issues MUST include regression test promise (NON-BYPASSABLE)
- **SEAL**: security-boundary issues MUST declare `data_at_risk` field
- **NLLB**: all `linked_artifacts` URLs MUST resolve
- **CZE**: P0/P1 issues MUST include CZ Shrnutí section (Level 3 STRICT)
- **HYGIENE**: tmp/ files NOT linked from issue body
- **IINTEL**: schema compliance itself (Phase 3.F BLOCKING)

## Bypass markers (machine-verifiable, narrow case only per TEAM doctrine)

- `[skip-iintel]` requires both itself + `[TEAM:NARROW_CASE] reason: <documented>` companion in commit message

## Usage

### Basic Issue Creation

```elixir
issue = %PrismaticIssueIntel.Issue{
  schema_version: "1.0.0",
  title: "Authorization middleware silently accepts malformed headers",
  severity: :p1,
  issue_type: :bug,
  description: %{
    what: "The middleware accepts requests with malformed auth headers without validation",
    why: "Missing input validation at system boundary (SEAL pillar violation)",
    current_behavior: "Malformed headers are silently ignored, allowing potential security bypass"
  },
  affected_modules: [
    %{module: "PrismaticWeb.Plugs.Auth", file: "lib/prismatic_web/plugs/auth.ex", confidence: :high}
  ]
}

markdown = PrismaticIssueIntel.Renderer.Default.to_markdown(issue, [])
```

### CLI: Create issue from JSON + auto-create GitLab

```bash
# Minimal pass-through
echo '{"title":"Bug fix needed","severity":"p2","issue_type":"bug",...}' | mix issue_intel.create

# Full pipeline with GitLab integration
mix issue_intel.create --json bug.json --strict --fail-under 75 --gitlab

# Dry-run: validate + explain, no persistence
mix issue_intel.create --json bug.json --explain-score --no-persist
```

### GitLab Integration (GITL pillar)

Enable auto-creation with `--gitlab` flag:

```bash
export GITLAB_URL="https://gitlab.example.com"
export GITLAB_TOKEN="glpat-..."
mix issue_intel.create --json issue.json --gitlab --output rendered.md
```

Disable globally: `export ISSUE_INTEL_GITLAB_DISABLED=true`

## Testing

```bash
cd apps/prismatic_issue_intel
mix test                       # 116 tests total (Phase 3.E + 3.F)
mix test --only snapshot       # golden-file snapshot tests
mix test --only property       # property-based tests
mix test --match "*gitlab*"    # GitLab integration tests only
```

## Maintainers

Tomas Korcak <korcak@REDACTED>

License: GHL

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `Mix.Tasks.IssueIntel.Create`
- `PrismaticIssueIntel`
- `PrismaticIssueIntel.Application`
- `PrismaticIssueIntel.BlastRadiusAnalyzer`
- `PrismaticIssueIntel.ChangeClassifier`
- `PrismaticIssueIntel.Correlation`
- `PrismaticIssueIntel.EtsOwner`
- `PrismaticIssueIntel.Feedback`
- `PrismaticIssueIntel.GitLabIntegration`
- `PrismaticIssueIntel.Graph`
- `PrismaticIssueIntel.Hooks.GitLabAutoCreate`
- `PrismaticIssueIntel.Issue`
- `PrismaticIssueIntel.Issue.BlastRadius`
- `PrismaticIssueIntel.Issue.Confidence`
- `PrismaticIssueIntel.Issue.Coordination`
- `PrismaticIssueIntel.Issue.Pattern`
- `PrismaticIssueIntel.Issue.Recovery`
- `PrismaticIssueIntel.Issue.RuntimeState`
- `PrismaticIssueIntel.LinkResolver`
- `PrismaticIssueIntel.LinkResolver.GitBlame`
- `PrismaticIssueIntel.PatternEvolution`
- `PrismaticIssueIntel.Refinement`
- `PrismaticIssueIntel.Renderer`
- `PrismaticIssueIntel.Renderer.Default`
- `PrismaticIssueIntel.RuntimeStateAnalyzer`
- `PrismaticIssueIntel.Scorer`
- `PrismaticIssueIntel.SourceGraph`
- `PrismaticIssueIntel.Telemetry`
- `PrismaticIssueIntel.Validator`
- `PrismaticIssueIntel.WorktreeCoordinator`
- `ProductionGuardError`
<!-- /RDME:MODULE-INDEX -->
