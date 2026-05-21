# Prismatic Issue Intelligence — Validation Architecture & 0-100 Scoring Rubric

**Version**: 1.0.0 (initial design)
**Date**: 2026-05-10
**Status**: STEP 2.C design — DESIGN ONLY, no implementation
**Authors**: orchestrator (Claude Opus 4.7)
**Inputs**: `canonical-schema.md` §5.3 (mandatory/conditional matrix), §9 (pillar mapping), §11 (validation sketch); `priv/schemas/issue-intelligence.json`
**Constraint**: 22-pillar doctrine compliance · M5M · CZE bilingual headers · NMND honest uncertainty · TEAM no-bypass

---

## 🇨🇿 Manažerské shrnutí (CZ)

Tento dokument doplňuje kanonickou schému o **dvouvrstvou validační architekturu** a **0–100 bodový rubrik**:

- **Vrstva 1 (struktura)**: rejection rules per mandatory section/field — co validátor odmítne (BLOCKING) vs co jen varuje (advisory)
- **Vrstva 2 (kvalita)**: 10 vážených dimenzí počítajících quality_score, prahy gold/acceptable/draft/rejected
- **Fáze rolloutu**: 3.A–C čistě advisory (jen reportujeme), 3.D opt-in `--strict`, 3.D+1mo PR komentář, 3.D+2mo BLOCKING <60

Substrate guardrail: validační pravidla **konzumují** Source Cognition (modulový graf pro §3 blast radius scoring), ale **NEvynucují** isolaci worktree (Execution Isolation je samostatný substrate). `git_trees` (zdrojová kognice) ≠ `git worktree` (runtime izolace).

Doctrine pákový bod: pillar **NMND** dominuje rejection rules (Confidence.unknowns specifičnost, žádné "TBD") — bez ní celé schéma postrádá smysl, protože se redukuje na strukturální checklist bez kognitivní integrity.

---

## Part 1 — Validation Architecture

The validator runs in two phases: (a) **Structural** rejection rules over mandatory sections + fields; (b) **Quality scoring** over 10 dimensions (Part 2). Phase (a) can hard-reject; phase (b) is advisory until Phase 3.D+2mo.

### 1.1 Severity Levels

| Severity | Behavior | Phase |
|---|---|---|
| **BLOCKING reject** | Validator returns `{:error, %Issue{}, [violations]}`. CI fails. Pre-commit blocks. | Always (per pillar) |
| **Advisory warning** | Reported in `validate/2` output; CI logs but does not fail; PR comment surfaces. | Always reported |
| **Info** | Logged at `:info` level only; no CI impact; visible in `--explain-score`. | Always reported |

### 1.2 Bypass Mechanisms (TEAM-Compliant)

Per pillar #22 TEAM no-bypass doctrine, **only narrow, machine-verifiable bypasses are allowed**:

- `[skip-cze]` in commit footer — CZE Level 3 only, when issue scope is genuinely English-only (e.g., upstream package mirror)
- `[IINTEL:NARROW_CASE] <reason>` body tag — for legitimate emergencies (P0 incident, schema bug). Logged + audited per TEAM doctrine.
- **NO** `--no-verify` ever; **NO** `IINTEL_BYPASS=1` env var; **NO** human-only bypasses.

All bypasses MUST be logged to `tmp/iintel-bypass-audit.log` with timestamp + actor + issue_id + reason. Violations of bypass discipline are themselves IINTEL violations.

### 1.3 Mandatory Section Rejection Rules

For every mandatory section in `canonical-schema.md` §5.3, the validator applies these rules:

#### §3 Description (Always mandatory)

| Field | Rule | Severity | Pillar | Bypass |
|---|---|:---:|:---:|:---:|
| `description.what` | non-empty, ≥40 chars | BLOCKING | NMND | none |
| `description.why` | non-empty, ≥40 chars | BLOCKING | NMND | none |
| `description.current_behavior` | non-empty, ≥40 chars | BLOCKING | NMND | none |
| Vague phrases (`"various issues"`, `"some bugs"`) | regex match → reject | Advisory | NMND | none |

#### §4 Affected Modules (Always mandatory)

| Field | Rule | Severity | Pillar | Bypass |
|---|---|:---:|:---:|:---:|
| `affected_modules` | ≥1 entry | BLOCKING | NCLB | none |
| `affected_modules[].module` | matches Elixir module syntax `[A-Z][A-Za-z0-9_.]+` | BLOCKING | NMND | none |
| `affected_modules[].file` | path resolves in repo (Source Cognition lookup) | BLOCKING | NLLB | `[IINTEL:NARROW_CASE]` only if NEW file not yet committed |
| `affected_modules[].confidence` | one of `:high \| :medium \| :low \| :unknown` | BLOCKING | NMND | none |

#### §5 Confidence Analysis (Always mandatory — per NMND)

| Field | Rule | Severity | Pillar | Bypass |
|---|---|:---:|:---:|:---:|
| `confidence.unknowns` | non-empty list | BLOCKING | NMND | none |
| `confidence.unknowns[]` | each ≥10 chars, NOT regex `^(tbd\|n/a\|none\|unknown\|todo)$/i` | BLOCKING | NMND | none |
| `confidence.unknowns[]` | NOT vague (e.g., "some stuff", "things") — semantic check via banned-phrase list | Advisory | NMND | none |
| All 4 confidence dimensions filled (`root_cause`, `architectural_understanding`, `runtime_behavior`, `regression_risk`) | each populated | BLOCKING | NMND | none |

**Rationale**: NMND is the most-leveraged pillar at validation time. Empty/vague unknowns degrade the issue from honest engineering memory to ritual checkbox.

#### §6 Blast Radius Assessment (Always mandatory)

| Field | Rule | Severity | Pillar | Bypass |
|---|---|:---:|:---:|:---:|
| `blast_radius.worst_case_scenario` | ≥40 chars | BLOCKING | NMND | none |
| `blast_radius.transitive_module_count` | non_neg_integer; cross-checked against Source Cognition `SourceGraph` | Advisory (warn if mismatch >50%) | PERF | none |
| `blast_radius.data_at_risk` | if non-empty AND contains PII keyword (`"pii"`, `"secret"`, `"password"`, `"token"`) → require `linked_artifacts` of type `:adr` covering data handling | BLOCKING | SEAL | none |

#### §7 Runtime State Matrix (Mandatory P0–P2, P3 skip)

| Field | Rule | Severity | Pillar | Bypass |
|---|---|:---:|:---:|:---:|
| All 4 runtime scenarios (cold_startup, hot_reload, missing_config, partial_dependency_outage) | each populated with expected + risk | BLOCKING for P0–P2 | ZERO | none |
| `runtime_state.supervision_tree_impact` | ≥1 entry if issue_type `:bug` AND severity ≤ P1 | Advisory | ZERO | none |

#### §8 Causal / Dependency Graph (Always mandatory)

| Field | Rule | Severity | Pillar | Bypass |
|---|---|:---:|:---:|:---:|
| `causal_graph.upstream`, `downstream`, `shared_deps` | each present (may be empty list) | BLOCKING | — | none |
| `causal_graph.mermaid` | non-empty Mermaid block for severity ≥ P2 | BLOCKING for P0–P2 | DOCS | falls back to adjacency list with `[IINTEL:NARROW_CASE] mermaid-fallback` for legacy migrations |
| Mermaid syntax | parses as valid `flowchart` / `graph` | Advisory | DOCS | none |

#### §9 Test Plan (Always mandatory)

| Field | Rule | Severity | Pillar | Bypass |
|---|---|:---:|:---:|:---:|
| `test_plan.tests_to_add` | ≥1 entry for issue_type `:bug` or `:feature` | BLOCKING | TACH | none |
| `test_plan.regression_guarantee` | non-empty AND ≥80 chars for issue_type `:bug` | BLOCKING | TACH | none |
| `test_plan.regression_guarantee` | references at least one specific test path or test name | Advisory | TACH | none |

**Rationale**: per pillar TACH ("Total Assurance Comprehensive Hardened"), every bug fix MUST encode regression assurance. Vague guarantees = future re-occurrence.

#### §10 Validation Commands (Always mandatory)

| Field | Rule | Severity | Pillar | Bypass |
|---|---|:---:|:---:|:---:|
| `validation_commands` | ≥1 entry | BLOCKING | NMND | none |
| Each command | recognizable `mix \| just \| curl \| iex` prefix | Advisory | — | none |

#### §11 Recovery Playbook (Mandatory P0–P2)

| Field | Rule | Severity | Pillar | Bypass |
|---|---|:---:|:---:|:---:|
| `recovery_playbook` | populated (non-nil) for severity P0–P2 | BLOCKING | ZERO | none |
| `recovery_playbook.revert_steps` | ≥1 ordered step | BLOCKING for P0–P1 | NWB | none |
| `recovery_playbook.estimated_recovery_minutes` | pos_integer | BLOCKING for P0 | ZERO | none |
| `recovery_playbook.verification_commands` | ≥1 entry | Advisory | NMND | none |

#### §12 Explicit Non-Goals (Always mandatory)

| Field | Rule | Severity | Pillar | Bypass |
|---|---|:---:|:---:|:---:|
| `explicit_non_goals` | non-empty list (may include single `"none"` only with rationale comment) | BLOCKING | NMND | none |

#### §13 Autonomous Execution (Always mandatory)

| Field | Rule | Severity | Pillar | Bypass |
|---|---|:---:|:---:|:---:|
| All 4 booleans set (`safe_for_autonomous_implementation`, `requires_human_review`, `requires_production_validation`, `requires_migration_supervision`) | non-nil | BLOCKING | — | none |

#### §14 Pattern Classification (Always mandatory)

| Field | Rule | Severity | Pillar | Bypass |
|---|---|:---:|:---:|:---:|
| `patterns` | ≥1 entry | BLOCKING | — | none |
| `patterns[].primary` | from canonical taxonomy (see schema §3.5) | BLOCKING | — | none |

#### §22 Linked Artifacts (Conditional: always for ≥P2; advisory for P3)

| Field | Rule | Severity | Pillar | Bypass |
|---|---|:---:|:---:|:---:|
| `linked_artifacts` | ≥1 entry for P0–P2 | BLOCKING | NCLB | `[IINTEL:NARROW_CASE]` for genuine new-domain issues |
| `linked_artifacts` | ≥1 of type `:adr` OR `:doc` for P0–P1 | BLOCKING | DOCS | none |
| Each `linked_artifact[].id` (URL or path) | resolves (HTTP 200 OR file exists) | BLOCKING | NLLB | none |
| `linked_artifacts` empty on P0/P1 | — | BLOCKING | NCLB+DOCS | none |

#### §2 CZ Shrnutí (Conditional: P0–P1)

| Field | Rule | Severity | Pillar | Bypass |
|---|---|:---:|:---:|:---:|
| §2 Shrnutí CZ section present in markdown | for P0–P1 | BLOCKING | CZE | `[skip-cze]` commit footer (narrow case) |
| §2 length | ≥120 chars Czech text | Advisory | CZE | `[skip-cze]` |

### 1.4 Cross-Field Consistency Rules

- `severity == :p0` ⇒ recovery_playbook + runtime_state + CZ Shrnutí + linked_artifacts ALL required (BLOCKING)
- `issue_type == :bug` ⇒ test_plan.regression_guarantee mandatory (BLOCKING per TACH)
- `blast_radius.data_at_risk` non-empty + contains PII keyword ⇒ at least one `linked_artifact` of type `:adr` (BLOCKING per SEAL)
- `coordination.wt_risk_score > 60` ⇒ `coordination.recommended_isolation` MUST be `:strict` (Advisory)
- `affected_modules[].file` MUST resolve in working tree OR be marked NEW with `[IINTEL:NARROW_CASE] new-file` (BLOCKING per NLLB)

---

## Part 2 — 0-100 Scoring Rubric

The validator computes `quality_score: %{total: 0..100, dimensions: %{atom() => 0..10}}` over 10 weighted dimensions. Each dimension scores 0–10; weighted sum yields `total`.

### 2.1 Dimension Weights (sum = 100)

| # | Dimension | Weight | Pillar Anchor |
|---|---|:---:|:---:|
| 1 | Specificity | 10 | NMND |
| 2 | Evidence density | 10 | NCLB |
| 3 | Architecture awareness | **15** | NMND, PERF |
| 4 | Operational awareness | 10 | ZERO |
| 5 | Implementation precision | 10 | TACH |
| 6 | Rollback clarity | 5 | NWB |
| 7 | Runtime intelligence | 10 | ZERO |
| 8 | Traceability richness | 10 | NCLB, NLLB |
| 9 | Linked-context density | 10 | DOCS, KNOW |
| 10 | AI-agent execution readiness | 10 | NMND, M5M |
| | **Total** | **100** | |

Architecture awareness gets the heaviest weight (15) because it is the dimension most leveraged by the Source Cognition substrate (`SourceGraph`, blast radius, causal graph) — it is what differentiates a prismatic-grade issue from a generic GitHub ticket.

### 2.2 Dimension Scoring Criteria

#### D1. Specificity (10) — file paths/line numbers vs vague descriptions

| Score | Criteria |
|---|---|
| 0 | Vague descriptions only ("various issues in storage", "fix bugs") |
| 5 | Module names listed but no file paths or line numbers |
| 10 | All affected sites cite `apps/X/lib/Y.ex:NNN` or specific function `Module.function/N` |

Computation: `score = min(10, 2 * count(specific_refs))` where specific_refs = lines matching `apps/.+\.ex(?::\d+)?` or `[A-Z][A-Za-z0-9_.]+\.[a-z_]+/\d+` in description + affected_modules.

#### D2. Evidence density (10) — citations, traces, logs, repro per claim

| Score | Criteria |
|---|---|
| 0 | No citations, no logs, no repro steps |
| 5 | At least one of {trace excerpt, log line, repro steps} |
| 10 | All claims backed by ≥1 of {trace, log, repro, telemetry event, test failure output} |

Computation: `score = min(10, 3 * count(evidence_blocks))` where evidence_blocks = ` ```text` / ` ```log` / ` ```bash` blocks + `linked_artifacts` of type `:incident` or `:telemetry_event`.

#### D3. Architecture awareness (15) — affected_modules + blast_radius + causal_graph

| Score | Criteria |
|---|---|
| 0 | affected_modules has 1 entry, blast_radius worst_case is generic, no Mermaid |
| 5 | affected_modules has 2–3 entries OR blast_radius transitive_module_count populated, OR Mermaid present |
| 10 | All three populated: affected_modules backed by Source Cognition, blast_radius transitive_module_count cross-validates, causal_graph Mermaid renders + adjacency lists agree |

Computation: weighted sub-score `(affected_modules_quality + blast_radius_quality + causal_graph_quality) / 3 * 1.0`, scaled by 1.5 for final 15-point weight.

#### D4. Operational awareness (10) — recovery_playbook + runtime_state

| Score | Criteria |
|---|---|
| 0 | No recovery_playbook (P3 OK), runtime_state vague |
| 5 | recovery_playbook present with revert_steps, runtime_state covers 2 of 4 scenarios |
| 10 | recovery_playbook fully populated (all fields), runtime_state covers all 4 scenarios with specific risk levels |

#### D5. Implementation precision (10) — test_plan + validation_commands

| Score | Criteria |
|---|---|
| 0 | tests_to_add empty, validation_commands empty |
| 5 | At least 1 test + 1 validation command |
| 10 | tests_to_add references specific test files, regression_guarantee ≥120 chars + names existing test, validation_commands include at least 1 mix task + 1 just recipe |

#### D6. Rollback clarity (5) — recovery_playbook.revert_steps

| Score | Criteria |
|---|---|
| 0 | No revert_steps OR generic ("revert the commit") |
| 2.5 | Ordered list, but lacks verification |
| 5 | Ordered list + verification_commands + estimated_recovery_minutes + requires_manual_intervention boolean |

Computation: `score = (revert_steps_count > 0 ? 1 : 0) + (verification_commands_count > 0 ? 1 : 0) + (recovery_minutes_set ? 1 : 0) + (manual_intervention_set ? 1 : 0) + (revert_step_specificity_score 0..1)`.

#### D7. Runtime intelligence (10) — runtime_state + supervision_tree_impact

| Score | Criteria |
|---|---|
| 0 | runtime_state stub-level |
| 5 | All 4 scenarios named, risk levels set |
| 10 | Each scenario has expected behavior text ≥40 chars, supervision_tree_impact lists actual supervisors, distributed_node_behavior populated when applicable |

#### D8. Traceability richness (10) — linked_artifacts count + relevance

| Score | Criteria |
|---|---|
| 0 | 0 linked_artifacts |
| 5 | 2–3 linked_artifacts with relevance > 0.5 |
| 10 | ≥5 linked_artifacts spanning ≥3 distinct types, all with relevance > 0.6 + populated relation field |

#### D9. Linked-context density (10) — linked_artifacts diversity

| Score | Criteria |
|---|---|
| 0 | All linked_artifacts same type (e.g., all `:issue`) |
| 5 | 2–3 distinct types |
| 10 | ≥4 distinct types from {`:adr`, `:doc`, `:commit`, `:test`, `:incident`, `:telemetry_event`, `:issue`} |

#### D10. AI-agent execution readiness (10) — autonomous_execution + validation_commands + non_goals + JSON payload

| Score | Criteria |
|---|---|
| 0 | autonomous_execution unset, no JSON payload |
| 5 | autonomous_execution booleans set, validation_commands ≥1, explicit_non_goals present |
| 10 | All of: autonomous_execution fully set + validation_commands ≥3 + explicit_non_goals ≥2 + machine-readable JSON payload (`<!-- ... -->` HTML comment) embedded + JSON parses against `priv/schemas/issue-intelligence.json` |

### 2.3 Total Score Computation

```
total = sum(dimension_score * weight) / 10
      = D1*1 + D2*1 + D3*1.5 + D4*1 + D5*1 + D6*0.5 + D7*1 + D8*1 + D9*1 + D10*1
```

(Each `dimension_score` is 0–10; `weight` is the 10/15/5 from the table above; division by 10 normalizes since each sub-score is on a 10-point scale.)

---

## Part 3 — Thresholds & Phased Rollout

### 3.1 Quality Tiers

| Tier | Score | Behavior |
|---|---|---|
| **Gold** | ≥90 | Exemplar-grade. Used as training set for new contributors + AI agents. |
| **Acceptable** | 75–89 | Production-ready. Default rollout target. |
| **Draft** | 60–74 | Needs polish before merge. PR comment surfaces gaps. |
| **Rejected** | <60 | Strict mode rejects. Default-blocking after Phase 3.D+2mo. |

### 3.2 Phased Rollout Schedule

| Phase | Duration | Behavior | Bypass |
|---|---|---|:---:|
| **3.A–C** | First ~6 weeks | ALL scoring is **advisory**: computed + reported in `mix issue_intel.validate`, never blocks CI or commits | n/a — never blocks |
| **3.D opt-in** | Week 7+ | `--strict` flag rejects <75. Teams adopt voluntarily. | `[IINTEL:NARROW_CASE]` |
| **3.D + 1 month** | Week 11+ | PR comment hook auto-posts score to MRs. Still no blocking. | n/a |
| **3.D + 2 months** | Week 15+ | BLOCKING at <60 by default for new issues. Pre-existing issues grandfathered (`schema_version: "legacy"`). | `[IINTEL:NARROW_CASE]` only |

### 3.3 Grace Period Semantics

- **Legacy issues** (`schema_version` < 1.0.0 OR null): pass through `LegacyAdapter`, not subject to scoring rejection. Migration tool (Phase 3.D, deferred to STEP 4) backfills.
- **In-progress issues** (`status: :in_progress` at validator integration time): grandfathered; scoring runs, BLOCKING does not.
- **`[IINTEL:NARROW_CASE]` audit**: every bypass logged to `tmp/iintel-bypass-audit.log` with reason. Quarterly review by orchestrator team. Persistent bypass abusers flagged per TEAM doctrine.

---

## Part 4 — Validator Integration Plan

### 4.1 Elixir Module — Phase 3.D

```elixir
defmodule PrismaticIssueIntel.Validator do
  alias PrismaticIssueIntel.Issue
  alias PrismaticIssueIntel.Validator.{Structural, Scoring}

  @type violation :: %{
    pillar: atom(),
    severity: :blocking | :advisory | :info,
    field: atom() | [atom()],
    message: String.t(),
    bypass: nil | String.t()
  }

  @spec validate(Issue.t(), opts :: keyword()) ::
          {:ok, Issue.t()} | {:error, Issue.t(), [violation()]}
  def validate(%Issue{} = issue, opts \\ []) do
    issue
    |> Scoring.compute(opts)
    |> Structural.apply_rules(opts)
    |> case do
      {%Issue{} = i, []} -> {:ok, i}
      {%Issue{} = i, vs} -> filter_by_strict(i, vs, opts)
    end
  end

  defp filter_by_strict(issue, violations, opts) do
    if Keyword.get(opts, :strict, false) do
      {:error, issue, violations}
    else
      blocking = Enum.filter(violations, &(&1.severity == :blocking))
      if blocking == [], do: {:ok, issue}, else: {:error, issue, blocking}
    end
  end
end
```

### 4.2 Mix Task — Phase 3.D

```bash
mix issue_intel.validate <issue_id>            # Validate single issue
mix issue_intel.validate <id> --strict          # Reject <75 score
mix issue_intel.validate <id> --explain-score   # Per-dimension breakdown
mix issue_intel.validate <id> --fail-under 60   # Custom threshold
mix issue_intel.validate.recent --since 7d      # Validate recent issues
mix issue_intel.validate.recent --since 7d --fail-under 75  # CI usage
```

Output (for `--explain-score`):

```text
Issue #1234: "fix(storage): kuzu SIGSEGV during real-backend tests"
Total Score: 82/100 (acceptable)

Dimension breakdown:
  D1 Specificity              :  9/10  (file paths cited)
  D2 Evidence density         :  8/10  (logs + repro present)
  D3 Architecture awareness   : 13/15  (Mermaid + blast_radius good)
  D4 Operational awareness    :  8/10
  D5 Implementation precision : 10/10  (regression test named)
  D6 Rollback clarity         :  4/5
  D7 Runtime intelligence     :  8/10
  D8 Traceability richness    :  9/10
  D9 Linked-context density   :  7/10
  D10 AI-agent readiness      :  6/10  (JSON payload missing)

Violations: 0 blocking, 2 advisory
  - [advisory/DOCS] Mermaid renders but adjacency list mismatch
  - [advisory/M5M] D10 < 7 — embed JSON payload to improve agent readiness
```

### 4.3 CI Integration

Added to `mix check.ci` pipeline (Phase 3.D+2mo):

```bash
mix issue_intel.validate.recent --since 7d --fail-under 75
```

### 4.4 Pre-Commit Pillar — IINTEL (NEW)

Per canonical-schema.md §9, **IINTEL is registered as the 23rd pillar** (per STEP 2.E migration plan). Pre-commit hook layer:

- **Phase 3.A–C**: not registered yet; no hook
- **Phase 3.D**: `.githooks/pre-commit.d/55-iintel-validate` (advisory only, runs `mix issue_intel.validate` on staged issue files)
- **Phase 3.D+2mo**: hook escalates to BLOCKING for staged issues scoring <60

The hook MUST honor TEAM no-bypass discipline: bypass via `[IINTEL:NARROW_CASE]` body tag only, NEVER via `--no-verify`.

---

## Part 5 — Worked Examples (Preview — Full in 2.F)

### 5.1 Score 95 (Gold) — Exemplar

> **Issue #4521**: `fix(storage_kuzudb): SIGSEGV in real-backend tests on macOS DirtyCpu NIF lock contention`

Top-3 dimensions:

- **D3 Architecture awareness (15/15)**: `affected_modules` lists 4 specific files with `lib/prismatic_storage_kuzudb.ex:142`. `blast_radius.transitive_module_count: 23` cross-validates with `mix git_trees`. Mermaid causal graph shows `KuzuNif.create_database/1 → File.lock → ContractTest.setup_all` chain.
- **D5 Implementation precision (10/10)**: `test_plan.tests_to_add` cites `apps/prismatic_storage_kuzudb/test/property/lock_contention_property_test.exs`. `regression_guarantee` references existing `:integration` moduletag pattern + names `KuzuRealBackendTest` as the regression boundary.
- **D2 Evidence density (10/10)**: SIGSEGV trace excerpt, `dtruss` output capturing `flock(LOCK_EX)` block, repro command `mix test apps/prismatic_storage_kuzudb` with timing data, link to `tmp/logs/2026-05-08-ws-troubleshoot.log`.

### 5.2 Score 45 (Rejected) — Failing

> **Issue #4099**: `fix things in storage`

Top-3 failing dimensions:

- **D1 Specificity (1/10)**: title and description are vague. Affected_modules lists `PrismaticStorage` (umbrella name, not specific module). No file paths.
- **D2 Evidence density (0/10)**: no logs, no repro steps, no traces. Description: "users report storage errors sometimes."
- **D3 Architecture awareness (3/15)**: blast_radius.worst_case_scenario reads "various services may break". transitive_module_count: 0. No Mermaid. No upstream/downstream populated.

Validator output: `{:error, %Issue{quality_score: 45}, [<7 blocking violations>]}` — rejected even outside `--strict` mode because of NMND/TACH/NLLB blocking rules from Part 1.

---

## 6. Open Items (deferred to 2.D / 2.E / 2.F)

- **2.D**: KuzuDB persistence model for `quality_score` (per-dimension breakdown stored as KG node attributes)
- **2.E**: IINTEL pillar registration + phased rollout calendar with concrete dates
- **2.F**: Full gold-standard issue body + full rejected example body + JSON payload pair

---

*Validation architecture + scoring rubric design complete. STEP 2.D (models), 2.E (migration), 2.F (examples) may now consume this as input.*
