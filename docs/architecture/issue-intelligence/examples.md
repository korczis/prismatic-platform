# Prismatic Issue Intelligence — Worked Examples

**Date**: 2026-05-10
**Schema**: v1.0.0
**Inputs**: canonical-schema.md (struct), validation-and-scoring.md (rubric), models.md (taxonomy + KG)
**Purpose**: Demonstrate gold-standard vs rejected issue artifacts. Drive STEP 3.A renderer implementation.

---

## Example 1 — Gold-Standard Issue (score 92/100)

### Topic
Hypothetical bug: **API authorization deterministic-rejection regression** introduced during a credo strict-remediation wave. The middleware previously hard-rejected malformed authorization headers; after the refactor it silently returns nil, causing inconsistent runtime behavior under degraded startup states.

### Rendered Markdown (full body)

```markdown
# 🐞 Authorization middleware silently accepts malformed headers — deterministic-rejection regression

## 🇨🇿 Shrnutí (CZ)

Po credo-strict refaktoringu (commit `13c627e4cc`) middleware
`PrismaticApi.Security.AuthorizationGuard` přestal deterministicky odmítat
malformované authorization hlavičky. Místo `{:halt, conn}` nyní vrací `nil`,
což pod degradovanými startup-podmínkami způsobuje nekonzistentní chování
API endpointů. Týká se 4 modulů, blast-radius medium-high. P1, deterministic
violation pattern.

## Description

### What
`PrismaticApi.Security.AuthorizationGuard.authorize/2` previously returned
`{:halt, conn}` for any malformed `Authorization` header (missing scheme,
invalid base64, truncated payload). Since commit `13c627e4cc` (credo strict
remediation wave, 2026-04-22), the function returns `nil` for the same inputs,
which the downstream pipeline treats as "no decision" and continues processing.

### Why
The credo-strict change replaced an `unless` clause with a pattern-matched
`case` that lacks a fallback for `{:error, _}` tuples from
`AuthHeaderParser.parse/1`. This is the same anti-pattern that was previously
fixed in `ApiGatewayGuard` (commit `9e88a72c1f`) and `RuntimePolicyResolver`
(commit `c82b419da4`).

### Current Behavior
- Production telemetry shows ~2.3% authorization-decision events with `outcome: :unknown` (was 0% pre-regression)
- Audit logs missing entries for these requests (the guard's `:telemetry.execute(:auth_decision, ...)` only fires on `:allow`/`:deny` paths)
- Under degraded startup (config loader hasn't fully populated), the regression manifests as 100% silent-accept

## Affected Modules

| Module | File | Confidence |
|--------|------|:----------:|
| `PrismaticApi.Security.AuthorizationGuard` | `apps/prismatic_api/lib/prismatic_api/security/authorization_guard.ex:42` | high |
| `PrismaticApi.Security.AuthHeaderParser` | `apps/prismatic_api/lib/prismatic_api/security/auth_header_parser.ex:18` | high |
| `PrismaticApi.Telemetry.AuthEvents` | `apps/prismatic_api/lib/prismatic_api/telemetry/auth_events.ex:11` | medium |
| `PrismaticApi.Endpoint` | `apps/prismatic_api/lib/prismatic_api/endpoint.ex:67` | low (downstream consumer) |

## Confidence Analysis

### Confidence Levels
- **Root cause**: **High** — git blame + diff inspection on `13c627e4cc` shows the exact `case` rewrite removing the catch-all clause
- **Architectural understanding**: **High** — `AuthorizationGuard` is a thin Plug; control flow well-understood
- **Runtime behavior**: **Medium** — telemetry counters show the regression; we have not reproduced under all 7 runtime states (see §Runtime State Matrix)
- **Regression risk**: **Medium** — fix is a 4-line addition; risk concentrated in interaction with `Endpoint.call/2` halt handling

### Unknowns
- Whether the same anti-pattern exists in `ApiPolicyResolver` and `RuntimeAuthContext` (TODO grep before merge)
- Whether `cold_startup` runtime state masks the regression (auth decisions during boot may be rejected by other guards in pipeline)
- Whether distributed-node scenario (when one node has stale config) produces split-brain authorization

## Blast Radius Assessment

**Potentially affected systems**:
- API request lifecycle (every request hitting `/api/*`)
- Authorization middleware pipeline (3 plugs downstream of `AuthorizationGuard`)
- Audit logging (missing entries for malformed-header requests)
- Telemetry correlation (auth_decision span gaps)
- Startup supervision (degraded boot states amplify regression)

**Worst case scenario**: Malformed authorization requests (whether from compromised client, fuzzer, or buggy SDK version) BYPASS deterministic rejection and reach downstream routes that assume the guard halted. Combined with degraded startup (config loader incomplete), this produces inconsistent runtime behavior where the SAME request is sometimes rejected (when config fully loaded) and sometimes silently accepted (during boot or partial outage). External impact: customer audit logs miss security-relevant events; potential CWE-285 (Improper Authorization).

**Transitive module count**: 4 direct + 7 transitive (per `mix git_trees + SourceGraph.transitive/3` query)
**External consumer impact**: degraded
**Data at risk**: audit_trails (incomplete), session_tokens (validated incorrectly under fast-path)

## Runtime State Matrix

| Runtime State | Expected Behavior | Risk |
|---------------|-------------------|:----:|
| Cold startup | Deterministic rejection on malformed | low (other guards in pipeline catch) |
| Hot reload | State consistency preserved (Plug is stateless) | medium |
| Missing config | **Fail closed** — current regression FAILS OPEN | **high** |
| Partial dependency outage | Degraded deterministic behavior | high |
| Normal | Should reject; currently silently accepts | high |

**Supervision tree impact**: `PrismaticApi.Supervisor` no restart triggered; regression is silent.
**Distributed-node behavior**: split-brain possible (node A has fresh config, node B does not).

## Causal / Dependency Graph

**Upstream**:
- `PrismaticApi.Endpoint` (apps/prismatic_api/lib/prismatic_api/endpoint.ex:67)
- `Phoenix.Router` (`Plug.Conn` pipeline ordering)
- `PrismaticApi.Configuration.RuntimeLoader` (`config/runtime.exs` consumer)

**Downstream**:
- `PrismaticApi.Plugs.RequireAuth` (assumed `:halt` from upstream)
- `PrismaticApi.Plugs.AuditLog` (skipped on `:halt`)
- `PrismaticApi.Telemetry.AuthEvents.report/3` (only fires on terminal decisions)

**Shared dependencies**:
- `config/runtime.exs` (auth secret + token validator config)
- `PrismaticApi.Security.AuthHeaderParser` (parses raw header string)
- `PrismaticTelemetry.Context.propagate/1` (cross-cutting tracing)

```mermaid
graph LR
    Endpoint[PrismaticApi.Endpoint] --> AG[AuthorizationGuard]
    AG -->|expected: halt| RA[RequireAuth]
    AG -.->|REGRESSION: nil| RA
    AG --> AHP[AuthHeaderParser]
    AHP --> AG
    AG -.->|missing telemetry| TE[Telemetry.AuthEvents]
    RA --> AL[Plugs.AuditLog]
    RT[RuntimeLoader] -.->|degraded boot| AG
    style AG fill:#ff9999
    style RA fill:#ffcc66
```

## Test Plan

### Tests to Add
- `test/prismatic_api/security/authorization_guard_test.exs` — property-based test: every malformed header shape returns `{:halt, conn}` (currently failing)
- `test/prismatic_api/security/authorization_guard_regression_test.exs` — `@tag :regression` — reproduce commit `13c627e4cc` regression with malformed `Authorization: invalid-scheme` header
- `test/prismatic_api/telemetry/auth_events_test.exs` — assert `:auth_decision` event fires for `:halt` outcomes
- `test/integration/api_request_lifecycle_test.exs` — full pipeline test with degraded-config setup

### Regression Guarantee
The new `authorization_guard_regression_test.exs` includes the EXACT failing case (`Authorization: malformed-scheme`) and asserts the response is 401 with halted conn. Tagged `@tag :regression` for future change resilience. **Per TACH pillar (NON-BYPASSABLE): every bug fix MUST include regression test that fails before fix and passes after.**

## Validation Commands

```bash
# Source Cognition queries
mix git_trees find "AuthorizationGuard"
mix git_forensics --module PrismaticApi.Security.AuthorizationGuard --since 30d

# Pattern verification (similar fixes)
rg "AuthHeaderParser.parse" apps/prismatic_api --type elixir
rg "case.*do.*{:error" apps/prismatic_api/lib/prismatic_api/security/

# Targeted test runs
mix test apps/prismatic_api/test/security/
mix test --only regression apps/prismatic_api/

# Doctrine validation
mix credo --strict apps/prismatic_api/lib/prismatic_api/security/
mix check.doctrines --pillar zero,seal,nmnd --changed
```

## Recovery Playbook

**Failure mode**: Deploying the fix causes new authorization rejections that were previously silently accepted, breaking client integrations relying on the buggy behavior.

**Revert steps** (estimated 8 min):
1. `git revert <fix_commit>` (or `git reset --hard <prev_commit>` on hotfix branch)
2. `git push origin main` (after CI re-runs)
3. Verify production via `curl -H "Authorization: malformed" https://api.prismatic.io/v1/health` — expect 200 (regression behavior) within 5 min of deploy
4. Restart `PrismaticApi.Supervisor` if hot-reload didn't pick up: `flyctl ssh console -C 'killall -9 beam.smp'`
5. Verify telemetry: query `:auth_decision` events for last 5 min — should match pre-fix baseline within ±10%

**Verification commands**: `flyctl status -a prismatic-api`, `mix telemetry.tail :auth_decision --last 5m`
**Estimated recovery minutes**: 8
**Requires manual intervention**: false (revert + auto-redeploy)

## Explicit Non-Goals

DO NOT (this issue scope):
- Refactor `AuthHeaderParser.parse/1` (working as designed; only `AuthorizationGuard` consumer is buggy)
- Rewrite the entire authorization plug pipeline (separate ADR-needed)
- Introduce new runtime abstractions (e.g., AuthorizationStrategy GenServer) — keep the fix minimal Plug
- Normalize unrelated credo strict findings — focused fix only
- Update other guards (`ApiPolicyResolver`, `RuntimeAuthContext`) in this PR — separate issues per Unknowns §Confidence
- Modify `Phoenix.Router` ordering — orthogonal concern

## Autonomous Execution Constraints

- **Safe for autonomous implementation**: **Yes** — fix is additive (catch-all clause), test-driven, low blast-radius
- **Requires human review**: **Yes** — security-boundary code; SEAL pillar mandates two-pair review
- **Requires production validation**: **No** — staging smoke test sufficient; canary deploy recommended
- **Requires migration supervision**: **No** — runtime state is unchanged; no schema/config migration

## Pattern Classification

- **Primary**: `:unsafe_fallback`
- **Secondary**: `:silent_failure`, `:hidden_runtime_branching`, `:doctrine_drift`
- **Category**: `:determinism_violation`
- **Similarity to prior**:
  - issue `#1247` (similarity 0.87) — `ApiGatewayGuard` regression, fixed in `9e88a72c1f`
  - issue `#1102` (similarity 0.74) — `RuntimePolicyResolver` regression, fixed in `c82b419da4`

## Coordination Metadata

**Recommended claimed paths**:
- `apps/prismatic_api/lib/prismatic_api/security/authorization_guard.ex`
- `apps/prismatic_api/test/prismatic_api/security/`
- `apps/prismatic_api/test/integration/api_request_lifecycle_test.exs`

**High conflict files** (currently active worktrees touching nearby code):
- `apps/prismatic_api/lib/prismatic_api/endpoint.ex` (claimed by `claude-perf-optim-…`)
- `config/runtime.exs` (claimed by `claude-config-cleanup-…`)

**wt_risk_score**: 35/100 (medium)
**Overlapping worktrees**: `claude-perf-optim-20260509-180000` (overlaps endpoint.ex)
**Recommended isolation**: relaxed (overlap is read-only from other worktree's perspective)

## Historical Context

**Possible regression origin**:
- commit `13c627e4cc` (2026-04-22 — "refactor(api): credo strict remediation wave 7")
- introduced during credo strict remediation wave; reviewer focused on style not semantics

**Related fixes** (similar fallback patterns previously fixed):
- `ApiGatewayGuard` — commit `9e88a72c1f` (2025-11-18, issue #1247)
- `RuntimePolicyResolver` — commit `c82b419da4` (2025-08-04, issue #1102)

**Similar patterns in neighboring modules** (Recurrence Probability medium):
- `ApiPolicyResolver` (audit pending — see Unknowns)
- `RuntimeAuthContext` (audit pending)

## Architecture Drift Detection

Current implementation diverges from:
- **Deterministic authorization doctrine** — security plugs MUST return terminal `{:halt, conn}` or pass-through `conn`, never `nil`
- **Fail-closed API boundary policy** — boundary modules under degraded conditions MUST fail closed, not open
- **Startup-safe runtime initialization pattern** — guards must not silently change behavior based on config-loader state
- **NMND pillar** — silent failure mode is exactly what NMND forbids

**Drift score**: 4/5 (severe — security boundary affected)

## Change Surface Estimation

**Estimated files**: 3-5 (1 source + 2 tests + 1 telemetry tweak + optional 1 doc)
**Expected domains**: API security, runtime guards, tests, observability
**Review complexity**: Medium (security-boundary code; SEAL two-pair review)
**Merge conflict probability**: Low (small surface) — Medium with `claude-perf-optim-…` overlap on `endpoint.ex`

## Expected Observability Signals After Fix

- `:auth_decision` rejection metrics increase temporarily (~2-5% above baseline) as previously-silent malformed requests now hit the guard
- Malformed authorization warning logs (`Logger.warning` from `AuthHeaderParser`) normalize to pre-regression baseline
- Startup `:auth_guard_init` telemetry warnings disappear (currently fire when degraded config loader interaction triggers fallback)
- `:request_lifecycle` span duration unchanged (fix is O(1))

## Lifecycle Classification

**Status**: `:recurring` (3rd instance of same anti-pattern in 9 months)
**Reason**: Pattern exists in fixed form in `ApiGatewayGuard` + `RuntimePolicyResolver` + (likely) `ApiPolicyResolver` + `RuntimeAuthContext`. Recommend mendelize-style cross-module audit.
**Observed since**: Generation 17 startup-refactor wave (per gitl-create-issue change-class detection).

## Linked Artifacts

### ADRs
- `docs/adrs/045-deterministic-authorization-doctrine.md` (REFERENCES, relevance 0.95)
- `docs/adrs/038-fail-closed-api-boundaries.md` (REFERENCES, relevance 0.88)

### Documentation
- `docs/development/security-boundaries.md#authorization-plugs` (REFERENCES, 0.78)
- `docs/development/credo-strict-remediation-playbook.md#fallback-clauses` (REFERENCES, 0.82)

### Related Issues
- `#1247` — ApiGatewayGuard regression (DUPLICATES pattern, REFERENCES 0.87)
- `#1102` — RuntimePolicyResolver regression (DUPLICATES pattern, REFERENCES 0.74)
- `#1893` — Credo strict wave tracking (DERIVED_FROM, 0.91)

### Tests
- `apps/prismatic_api/test/prismatic_api/security/authorization_guard_test.exs` (FIXES, 0.95)
- `apps/prismatic_api/test/integration/api_request_lifecycle_test.exs` (REGRESSES, 0.65)

### Telemetry Events
- `:auth_decision` (AFFECTS, 1.0)
- `:request_lifecycle` (AFFECTS, 0.45)

<!--
{
  "schema_version": "1.0.0",
  "machine_payload": "see priv/issue-intel/example-payload.json"
}
-->
```

### Score Breakdown (per validation-and-scoring.md rubric)

| Dimension | Weight | Score (0-10) | Contribution |
|-----------|:------:|:------------:|:------------:|
| Specificity | 10 | 9 | 9 |
| Evidence density | 10 | 9 | 9 |
| Architecture awareness | 15 | 10 | 15 |
| Operational awareness | 10 | 10 | 10 |
| Implementation precision | 10 | 9 | 9 |
| Rollback clarity | 5 | 10 | 5 |
| Runtime intelligence | 10 | 10 | 10 |
| Traceability richness | 10 | 9 | 9 |
| Linked-context density | 10 | 8 | 8 |
| AI-agent execution readiness | 10 | 8 | 8 |
| **Total** | **100** | — | **92** |

**Verdict**: Gold (≥90). Production-ready exemplar. NMND compliant (specific unknowns), TACH compliant (regression test promised), SEAL aware (security-boundary), CZE compliant (Shrnutí present).

---

## Example 2 — Rejected Issue (score 38/100)

### Topic
Same hypothetical bug as Example 1, but minimally described.

### Rendered Markdown

```markdown
# Auth bug

## Description

Authorization is broken sometimes. The middleware doesn't reject bad headers
correctly. Need to fix it.

## Affected Modules

- `PrismaticApi.Security.AuthorizationGuard`

## Confidence Analysis

- Root cause: Medium
- Unknowns: TBD

## Test Plan

Add tests for the auth middleware.
```

### Score Breakdown

| Dimension | Weight | Score (0-10) | Contribution |
|-----------|:------:|:------------:|:------------:|
| Specificity | 10 | 2 | 2 |
| Evidence density | 10 | 1 | 1 |
| Architecture awareness | 15 | 3 | 4.5 |
| Operational awareness | 10 | 0 | 0 |
| Implementation precision | 10 | 2 | 2 |
| Rollback clarity | 5 | 0 | 0 |
| Runtime intelligence | 10 | 0 | 0 |
| Traceability richness | 10 | 1 | 1 |
| Linked-context density | 10 | 0 | 0 |
| AI-agent execution readiness | 10 | 0 | 0 |
| **Total** | **100** | — | **38** |

**Verdict**: REJECTED (<60).

### Validator Diagnosis

```text
ERRORS (BLOCKING):
- title.length: 8 chars (minimum is 10)
- title.severity: severity field MISSING (must be P0|P1|P2|P3)
- description.what: too short (16 chars; need ≥40 for non-trivial issues)
- description.why: MISSING entirely
- description.current_behavior: MISSING entirely
- affected_modules: only 1 entry (need ≥2 for ≥P2 issues with cross-module impact)
- affected_modules[0].file: MISSING file path with line number
- affected_modules[0].confidence: MISSING confidence level
- confidence.unknowns: contains "TBD" — NMND violation, must be specific (≥10 chars per item, NOT in {tbd, n/a, none, unknown})
- confidence.architectural_understanding: MISSING
- confidence.runtime_behavior: MISSING
- confidence.regression_risk: MISSING
- blast_radius: MISSING entire section
- runtime_state: MISSING (mandatory for ≥P2)
- causal_graph: MISSING
- test_plan.regression_guarantee: MISSING — TACH pillar violation (NON-BYPASSABLE per CLAUDE.md)
- validation_commands: MISSING
- recovery_playbook: MISSING (mandatory for ≥P2)
- explicit_non_goals: MISSING (always required, even when "none")
- autonomous_execution: MISSING entire struct
- patterns: MISSING (at least primary required)
- linked_artifacts: empty (≥1 required for ≥P1 per DOCS pillar advisory)

ADVISORY:
- Score 38 is below default reject threshold (60); re-author or use `--explain-score` for fix-suggestions
- No CZ Shrnutí section present; required for P0/P1 per CZE Level 3 STRICT — but severity not declared, can't enforce
- linked_artifacts.relevance scores MISSING — KNOW pillar advisory

REASON FOR REJECTION:
This issue is too vague to be machine-actionable. It violates the core
NMND principle (No Mercy, No Doubts) by handwaving with "broken sometimes",
"bad headers", and "TBD" instead of specific paths, line numbers, and
concrete unknowns. An autonomous AI agent receiving this issue would have
no actionable execution plan; even a human engineer would need to
re-investigate from scratch. PER VALIDATOR EXIT CODE 30: REJECTED.

NEXT STEPS (validator suggestions):
- Run: mix git_trees find "AuthorizationGuard" — to find the actual files
- Run: mix git_forensics --module PrismaticApi.Security.AuthorizationGuard --since 30d — to find probable origin commit
- Re-create issue with: scripts/gitl-create-issue.sh --strict --change-class refactor --severity P1 --title "..." --interactive
- Or: invoke /code "investigate auth middleware regression" to produce a draft issue automatically
```

---

## Example 3 — Machine-Readable Payload (JSON sibling to Example 1)

The full JSON payload corresponding to Example 1's gold-standard issue is at:
`tmp/issue-intel-arch/example-payload.json`

This payload validates against `priv/schemas/issue-intelligence.json` (draft-2020-12).

### Payload Highlights (compact view)

```json
{
  "schema_version": "1.0.0",
  "id": "1894",
  "title": "Authorization middleware silently accepts malformed headers — deterministic-rejection regression",
  "severity": "p1",
  "issue_type": "bug",
  "status": "open",
  "created_at": "2026-05-10T09:23:14Z",
  "ownership": { "team": "api_security", "individual": "korczis" },
  "patterns": [
    {
      "primary": "unsafe_fallback",
      "secondary": ["silent_failure", "hidden_runtime_branching", "doctrine_drift"],
      "category": "determinism_violation",
      "similarity_to_prior": [
        { "issue_id": "1247", "similarity": 0.87 },
        { "issue_id": "1102", "similarity": 0.74 }
      ]
    }
  ],
  "confidence": {
    "root_cause": "high",
    "architectural_understanding": "high",
    "runtime_behavior": "medium",
    "regression_risk": "medium",
    "unknowns": [
      "Whether the same anti-pattern exists in ApiPolicyResolver and RuntimeAuthContext (TODO grep before merge)",
      "Whether cold_startup runtime state masks the regression (auth decisions during boot may be rejected by other guards in pipeline)",
      "Whether distributed-node scenario (when one node has stale config) produces split-brain authorization"
    ]
  },
  "blast_radius": {
    "potentially_affected_systems": ["API request lifecycle", "Authorization middleware pipeline", "Audit logging", "Telemetry correlation", "Startup supervision"],
    "worst_case_scenario": "Malformed authorization requests bypass deterministic rejection and reach downstream routes that assume the guard halted. Combined with degraded startup, this produces inconsistent runtime behavior.",
    "transitive_module_count": 11,
    "external_consumer_impact": "degraded",
    "data_at_risk": ["audit_trails", "session_tokens"]
  },
  "autonomous_execution": {
    "safe_for_autonomous_implementation": true,
    "requires_human_review": true,
    "requires_production_validation": false,
    "requires_migration_supervision": false
  },
  "explicit_non_goals": [
    "Refactor AuthHeaderParser.parse/1 (working as designed)",
    "Rewrite the entire authorization plug pipeline (separate ADR-needed)",
    "Introduce new runtime abstractions (e.g., AuthorizationStrategy GenServer)",
    "Normalize unrelated credo strict findings",
    "Update other guards (ApiPolicyResolver, RuntimeAuthContext) in this PR",
    "Modify Phoenix.Router ordering"
  ],
  "linked_artifacts": [
    {"type": "adr", "id": "045-deterministic-authorization-doctrine", "relevance": 0.95, "relation": "references"},
    {"type": "adr", "id": "038-fail-closed-api-boundaries", "relevance": 0.88, "relation": "references"},
    {"type": "issue", "id": "1247", "relevance": 0.87, "relation": "duplicates"},
    {"type": "issue", "id": "1102", "relevance": 0.74, "relation": "duplicates"},
    {"type": "issue", "id": "1893", "relevance": 0.91, "relation": "derived_from"},
    {"type": "telemetry_event", "id": "auth_decision", "relevance": 1.0, "relation": "affects"}
  ],
  "quality_score": {
    "total": 92,
    "dimensions": {
      "specificity": 9,
      "evidence_density": 9,
      "architecture_awareness": 10,
      "operational_awareness": 10,
      "implementation_precision": 9,
      "rollback_clarity": 10,
      "runtime_intelligence": 10,
      "traceability_richness": 9,
      "linked_context_density": 8,
      "ai_agent_execution_readiness": 8
    }
  },
  "pillars_applicable": ["nmnd", "tach", "seal", "zero", "perf", "gitl", "nclb", "cze", "iintel"],
  "doctrine_compliance": {
    "nmnd": "compliant",
    "tach": "compliant",
    "seal": "compliant",
    "zero": "compliant",
    "perf": "compliant",
    "gitl": "compliant",
    "nclb": "compliant",
    "cze": "compliant",
    "iintel": "compliant"
  },
  "kg_node_id": null
}
```

(`kg_node_id` is `null` until `Graph.persist_node/1` is called — synchronous per fork-point #5.)

The full payload (with all fields populated to the same standard as the markdown body) lives in `tmp/issue-intel-arch/example-payload.json`.

---

## Implementation Notes (for STEP 3)

These examples drive implementation:
- The gold-standard structure becomes the **renderer's golden snapshot test fixture** (Phase 3.A)
- The rejected example + diagnosis becomes the **validator's negative test case** (Phase 3.D)
- The JSON payload becomes the **JSON Schema fixture** (Phase 3.A integrates with `priv/schemas/issue-intelligence.json`)

In STEP 4 (Gold-standard dataset), this example expands to a corpus of 50-100 curated examples mined from real Prismatic git history, covering all 16 primary patterns and 8 categories (per `models.md` Pattern Taxonomy).
