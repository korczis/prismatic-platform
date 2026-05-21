# Prismatic Issue Intelligence — Canonical Schema

**Version**: 1.0.0 (initial schema)
**Date**: 2026-05-10
**Status**: STEP 2 design — DESIGN ONLY, no implementation
**Authors**: orchestrator (Claude Opus 4.7)
**Inputs**: STEP 1 audit (`docs/architecture/issue-intelligence/audit-2026-05-10.md`) + 5 user-resolved fork-points
**Constraint**: 22-pillar doctrine compliance · M5M sections · CZE bilingual headers · NMND honest uncertainty fields · TEAM no-bypass

---

## 🇨🇿 Manažerské shrnutí (CZ)

Tento dokument definuje **kanonickou schému issue artifactu** pro `apps/prismatic_issue_intel/`. Schema specifikuje:

- **Elixir struct** `PrismaticIssueIntel.Issue.t()` se všemi povinnými + nepovinnými poli
- **Behaviour `Renderer`** s funkcemi `to_markdown/2`, `to_json/2`, `to_kg_node/2`
- **Markdown strukturu** se 22 sekcemi (~14 mandatory + 8 conditional)
- **Versioning** přes per-issue `schema_version: "1.0.0"` field (per fork-point #1)
- **Substrate split** podle [feedback_git_trees_vs_worktree.md] — Source Cognition vs Execution Isolation

Cíl: každý issue je **engineering memory node** + execution contract + runtime intelligence artifact + traceability anchor + multi-agent coordination primitive (per user spec STEP 2).

---

## 1. Substrate Model (recap from audit)

Per [memory:feedback_git_trees_vs_worktree.md], the issue intelligence layer rests on TWO cooperating-but-separate substrates:

### A) Source Cognition Substrate
- **Backed by**: `mix git_trees`, `mix git_forensics`, `PrismaticIssueIntel.SourceGraph` (NEW), `PrismaticIssueIntel.Graph` (NEW, KuzuDB)
- **Responsibilities**: know what exists, know where it lives, know how files relate, enrich issues with module-level dep graph data, persist issue as KG node
- **Consumed by issue GENERATION**

### B) Execution Isolation Substrate
- **Backed by**: WOS (`just wt-*`), `claimed_paths` metadata, `wt_risk` heuristic
- **Responsibilities**: safely perform work, isolate agents, prevent dirty-state collisions, coordinate parallel sessions
- **Consumed by issue IMPLEMENTATION (NOT generation)**

Issue body MAY reference Execution Isolation signals (e.g., `Recommended Claimed Paths`, `High Conflict Files`) but these are **advisory metadata**, NOT primary structure.

---

## 2. Elixir Struct — `PrismaticIssueIntel.Issue.t()`

```elixir
defmodule PrismaticIssueIntel.Issue do
  @moduledoc """
  Canonical Prismatic Issue Intelligence struct.

  Every issue artifact (whether emitted to GitLab, GitHub, or persisted in
  KuzuDB) MUST be rendered from this struct via the Renderer behaviour.

  Schema version is per-issue (`schema_version` field), enabling graceful
  schema evolution without forced migration of legacy issues.
  """

  use TypedStruct
  alias PrismaticIssueIntel.Issue.{Confidence, BlastRadius, Pattern, RuntimeState, Recovery, Coordination}

  typedstruct enforce: true do
    # ── Core identity ────────────────────────────────────────
    field :schema_version, String.t(), default: "1.0.0"      # Per fork-point #1
    field :id, String.t() | nil                              # GitLab/GitHub issue ID, nil before persist
    field :title, String.t()                                 # ≤72 chars, no trailing period
    field :severity, severity_t()                            # :p0 | :p1 | :p2 | :p3
    field :issue_type, issue_type_t()                        # :bug | :feature | :refactor | :doctrine_drift | :incident | :infrastructure
    field :status, status_t()                                # :draft | :open | :in_progress | :review | :closed
    field :created_at, DateTime.t()
    field :updated_at, DateTime.t()
    field :ownership, %{required(:team) => atom(), required(:individual) => String.t() | nil}

    # ── Mandatory sections (always present) ──────────────────
    field :description, %{required(:what) => String.t(), required(:why) => String.t(), required(:current_behavior) => String.t()}
    field :affected_modules, [%{module: String.t(), file: String.t(), confidence: confidence_level_t()}]  # Source-Cognition derived
    field :confidence, Confidence.t()                        # NEW per upgrade #2
    field :blast_radius, BlastRadius.t()                     # NEW per upgrade #3
    field :runtime_state, RuntimeState.t()                   # NEW per upgrade #4
    field :recovery_playbook, Recovery.t()                   # NEW per upgrade #12
    field :explicit_non_goals, [String.t()]                  # NEW per upgrade #11
    field :autonomous_execution, autonomous_execution_t()    # NEW per upgrade #10
    field :test_plan, %{required(:tests_to_add) => [String.t()], required(:regression_guarantee) => String.t()}
    field :causal_graph, %{required(:upstream) => [String.t()], required(:downstream) => [String.t()], required(:shared_deps) => [String.t()], required(:mermaid) => String.t()}  # NEW per upgrade #1
    field :validation_commands, [String.t()]                 # NEW per upgrade #5

    # ── Conditional sections (emitted when applicable) ───────
    field :coordination, Coordination.t() | nil              # When wt_risk > 0 — multi-agent metadata per upgrade #13
    field :historical_context, historical_context_t() | nil  # When pattern recurrence detected per upgrade #6
    field :patterns, [Pattern.t()]                           # Multi-dim classification per upgrade #7 (always at least 1)
    field :architecture_drift, [String.t()]                  # When drift detected per upgrade #8
    field :change_surface, change_surface_t() | nil          # Estimated patch size etc per upgrade #9
    field :expected_telemetry, [String.t()] | nil            # Expected signals after fix per upgrade #18
    field :user_journeys, [String.t()] | nil                 # Affected user journeys per upgrade #19 (P3, optional)
    field :lifecycle, lifecycle_t() | nil                    # Recurring/systemic/architectural classification per upgrade #17
    field :recurrence_probability, recurrence_t() | nil      # Per upgrade #15

    # ── Indexing & graph integration ─────────────────────────
    field :keywords, [String.t()]                            # Semantic search metadata per upgrade #14
    field :linked_artifacts, [linked_artifact_t()]           # ADR/doc/commit/test/incident/telemetry edges per upgrade #20
    field :kg_node_id, String.t() | nil                      # KuzuDB node UUID after persist (sync per fork-point #5)

    # ── Quality scoring (computed at validation time) ────────
    field :quality_score, %{required(:total) => integer(), required(:dimensions) => %{atom() => integer()}}  # 0-100 per upgrade #16

    # ── Compliance metadata ──────────────────────────────────
    field :pillars_applicable, [pillar_t()]                  # Which of 22 pillars apply
    field :doctrine_compliance, doctrine_compliance_t()      # Compliance state per applicable pillar
  end

  # Type aliases (each has dedicated module — see §3)
  @type severity_t :: :p0 | :p1 | :p2 | :p3
  @type issue_type_t :: :bug | :feature | :refactor | :doctrine_drift | :incident | :infrastructure
  @type status_t :: :draft | :open | :in_progress | :review | :closed
  @type confidence_level_t :: :high | :medium | :low | :unknown
  @type pillar_t :: :three_nl | :nmnd | :nwb | :fllm | :m5m | :nclb | :tach | :zero | :perf | :seal | :deps | :docs | :otel | :gitl | :know | :rdme | :nllb | :hygiene | :cze | :burl | :cdup | :team | :iintel
  @type autonomous_execution_t :: %{
    safe_for_autonomous_implementation: boolean(),
    requires_human_review: boolean(),
    requires_production_validation: boolean(),
    requires_migration_supervision: boolean()
  }
  @type historical_context_t :: %{
    possible_origin_commits: [String.t()],
    related_fixes: [String.t()],
    similar_patterns_in: [String.t()]
  }
  @type change_surface_t :: %{
    estimated_files: String.t(),  # "3-7", "10+", etc
    expected_domains: [atom()],
    review_complexity: :low | :medium | :high,
    merge_conflict_probability: :low | :medium | :high
  }
  @type lifecycle_t :: :newly_introduced | :recurring | :partially_fixed | :systemic | :architectural
  @type recurrence_t :: %{likelihood: :low | :medium | :high, reason: String.t(), neighbor_modules: [String.t()]}
  @type linked_artifact_t :: %{
    type: :adr | :doc | :commit | :test | :incident | :telemetry_event | :issue,
    id: String.t(),
    relevance: float(),  # 0.0-1.0
    relation: :references | :fixes | :derived_from | :affects | :regresses | :blocks | :duplicates
  }
  @type doctrine_compliance_t :: %{atom() => :compliant | :violating | :advisory | :unknown}
end
```

---

## 3. Sub-Schema Modules (per major field)

### 3.1 `PrismaticIssueIntel.Issue.Confidence`

```elixir
defmodule PrismaticIssueIntel.Issue.Confidence do
  use TypedStruct

  typedstruct enforce: true do
    field :root_cause, confidence_level_t()
    field :architectural_understanding, confidence_level_t()
    field :runtime_behavior, confidence_level_t()
    field :regression_risk, confidence_level_t()
    field :unknowns, [String.t()]                            # Specific items, not vague "I'm unsure"
  end

  @type confidence_level_t :: :high | :medium | :low | :unknown

  # NMND enforcement: unknowns must be specific (>=10 chars each, not "TBD" or empty)
  @doc "Validates per NMND pillar — rejects empty/vague unknowns."
  @spec validate(t()) :: :ok | {:error, [String.t()]}
  def validate(%__MODULE__{unknowns: unknowns}) when is_list(unknowns) do
    bad = Enum.reject(unknowns, fn u -> is_binary(u) and byte_size(u) >= 10 and not String.match?(u, ~r/^(tbd|n\/a|none|unknown)$/i) end)
    if bad == [], do: :ok, else: {:error, ["non-specific unknowns: #{inspect(bad)}"]}
  end
end
```

### 3.2 `PrismaticIssueIntel.Issue.BlastRadius`

```elixir
defmodule PrismaticIssueIntel.Issue.BlastRadius do
  use TypedStruct

  typedstruct enforce: true do
    field :potentially_affected_systems, [String.t()]        # Module names, services, supervision trees
    field :worst_case_scenario, String.t()                   # ≥40 chars
    field :transitive_module_count, non_neg_integer()        # Source-Cognition computed via SourceGraph
    field :external_consumer_impact, :none | :degraded | :outage
    field :data_at_risk, [String.t()]                        # PII/secrets/audit-trails affected
  end
end
```

### 3.3 `PrismaticIssueIntel.Issue.RuntimeState`

```elixir
defmodule PrismaticIssueIntel.Issue.RuntimeState do
  use TypedStruct

  typedstruct enforce: true do
    field :cold_startup, %{expected: String.t(), risk: risk_level_t()}
    field :hot_reload, %{expected: String.t(), risk: risk_level_t()}
    field :missing_config, %{expected: String.t(), risk: risk_level_t()}
    field :partial_dependency_outage, %{expected: String.t(), risk: risk_level_t()}
    field :supervision_tree_impact, [String.t()]             # Supervisor names that could restart
    field :distributed_node_behavior, String.t() | nil       # nil if not applicable to distributed setup
  end

  @type risk_level_t :: :low | :medium | :high | :critical
end
```

### 3.4 `PrismaticIssueIntel.Issue.Recovery`

```elixir
defmodule PrismaticIssueIntel.Issue.Recovery do
  use TypedStruct

  typedstruct enforce: true do
    field :failure_mode, String.t()                          # "If deployment causes X..."
    field :revert_steps, [String.t()]                        # Ordered, executable
    field :verification_commands, [String.t()]               # mix tasks / curl / etc
    field :estimated_recovery_minutes, pos_integer()
    field :requires_manual_intervention, boolean()
  end
end
```

### 3.5 `PrismaticIssueIntel.Issue.Pattern`

```elixir
defmodule PrismaticIssueIntel.Issue.Pattern do
  use TypedStruct

  typedstruct enforce: true do
    field :primary, atom()                                   # :unsafe_fallback, :doctrine_drift, :race_condition, ...
    field :secondary, [atom()]
    field :category, atom()                                  # :determinism_violation, :resource_leak, :security_boundary, ...
    field :similarity_to_prior, [%{issue_id: String.t(), similarity: float()}]  # Cluster D5 + Phase 4 semantic search
  end

  @canonical_primary_patterns [
    :unsafe_fallback, :implicit_nil_acceptance, :hidden_runtime_branching,
    :doctrine_drift, :race_condition, :resource_leak, :security_boundary_crossing,
    :determinism_violation, :supervisor_restart_loop, :unbounded_growth,
    :startup_ordering, :hot_reload_state_loss, :distributed_inconsistency,
    :api_contract_violation, :silent_failure, :performance_regression
  ]

  @doc "Returns the canonical taxonomy of primary patterns."
  @spec canonical_primary_patterns() :: [atom()]
  def canonical_primary_patterns, do: @canonical_primary_patterns
end
```

### 3.6 `PrismaticIssueIntel.Issue.Coordination`

```elixir
defmodule PrismaticIssueIntel.Issue.Coordination do
  use TypedStruct

  typedstruct enforce: true do
    field :recommended_claimed_paths, [String.t()]           # Execution Isolation signal
    field :high_conflict_files, [String.t()]                 # router.ex, endpoint.ex, runtime.exs, etc
    field :wt_risk_score, 0..100
    field :overlapping_worktrees, [String.t()]               # Currently-active worktree IDs with overlapping scope
    field :recommended_isolation, :strict | :relaxed | :none
  end
end
```

---

## 4. Renderer Behaviour

```elixir
defmodule PrismaticIssueIntel.Renderer do
  @moduledoc """
  Behaviour for canonical issue rendering.

  All adapters (GitLab, GitHub, Jira, Linear, bash wrapper) MUST consume the
  same Renderer to ensure consistency. Adapters are NOT permitted to
  construct issue bodies independently.
  """

  alias PrismaticIssueIntel.Issue

  @callback to_markdown(Issue.t(), opts :: keyword()) :: String.t()
  @callback to_json(Issue.t(), opts :: keyword()) :: map()
  @callback to_kg_node(Issue.t(), opts :: keyword()) :: %{node: map(), edges: [map()]}

  # Optional: provider-specific tweaks (e.g., GitLab task lists, GitHub ## H2 headers)
  @callback to_provider_markdown(Issue.t(), provider :: atom(), opts :: keyword()) :: String.t()
  @optional_callbacks to_provider_markdown: 3
end
```

**Reference impl** lives in `PrismaticIssueIntel.Renderer.Default` (Phase 3.A). Bash wrapper `scripts/gitl-create-issue.sh` becomes ~50-line shell calling `mix issue_intel.create` (per fork-point #4).

---

## 5. Markdown Section Structure

### 5.1 Section Order (mandatory parts first)

```text
1.  ## Title (H2 not H1; H1 reserved for issue subject)
2.  ## 🇨🇿 Shrnutí (CZ)         ← when severity ≥ P1 OR pillars include CZE-applicable areas
3.  ## Description
    ### What
    ### Why
    ### Current Behavior
4.  ## Affected Modules            ← Source-Cognition derived (SourceGraph)
5.  ## Confidence Analysis         ← upgrade #2 (NMND-honest unknowns)
    ### Confidence Levels
    ### Unknowns
6.  ## Blast Radius Assessment     ← upgrade #3 (Source-Cognition transitive)
7.  ## Runtime State Matrix        ← upgrade #4 (OTP-aware)
8.  ## Causal / Dependency Graph   ← upgrade #1 (Mermaid auto-gen)
9.  ## Test Plan
    ### Tests to Add
    ### Regression Guarantee
10. ## Validation Commands         ← upgrade #5 (AI execution hints)
11. ## Recovery Playbook           ← upgrade #12
12. ## Explicit Non-Goals          ← upgrade #11 (DO NOT...)
13. ## Autonomous Execution Constraints  ← upgrade #10
14. ## Pattern Classification      ← upgrade #7 (multi-dim taxonomy)
15. ## Coordination Metadata       ← conditional (wt_risk > 0)
16. ## Historical Context          ← conditional (pattern recurrence detected)
17. ## Architecture Drift Detection ← conditional (drift detected)
18. ## Change Surface Estimation   ← conditional
19. ## Expected Observability Signals ← conditional (telemetry events affected)
20. ## User Journey Impact         ← conditional (external surface affected, P3)
21. ## Lifecycle Classification    ← conditional (history sufficient)
22. ## Linked Artifacts            ← always (KG-node edges)
    ### ADRs
    ### Documentation
    ### Related Issues
    ### Tests
    ### Telemetry Events
23. <!-- machine-readable JSON payload (HTML comment, hidden in render) -->
```

### 5.2 Section Conventions

- **Heading levels**: `## H2` for top-level, `### H3` for sub-sections, `#### H4` for fine-grained. **NO H1** (reserved for issue title).
- **Lists**: bullet `-` (not `*`), 2-space indent for nested. Numbered lists for ordered playbooks.
- **Code blocks**: triple-backtick with language tag (`elixir`, `bash`, `json`, `mermaid`, `text`).
- **Tables**: GFM pipe tables. Alignment markers (`:--`, `:-:`, `--:`) where helpful.
- **Mermaid**: required for §8 Causal Graph; OPTIONAL elsewhere. Always inside ` ```mermaid ` fence.
- **Links**: relative paths for in-repo files (`docs/...`, `apps/...`); absolute URLs for external.
- **CZE compliance**: §2 (Shrnutí CZ) emitted for P0/P1 issues; English used everywhere else for technical interoperability.
- **Line length**: soft 100 chars, hard 120 chars (markdownlint MD013 advisory only).

### 5.3 Mandatory vs Conditional Decision Logic

| Section | Mandatory? | Condition |
|---------|:----------:|-----------|
| Title, Description, Affected Modules, Test Plan | **Always** | — |
| Confidence Analysis | **Always** | — (per NMND pillar) |
| Blast Radius | **Always** | — |
| Runtime State Matrix | Severity ≥ P2 | P3 issues skip (lower risk) |
| Causal Graph | **Always** | — (always at least adjacency list; Mermaid for ≥P2) |
| Validation Commands | **Always** | — (machine-actionable per NMND) |
| Recovery Playbook | Severity ≥ P2 | P3 skips |
| Explicit Non-Goals | **Always** | — (anti-scope-creep; required even when "none") |
| Autonomous Execution | **Always** | — |
| Pattern Classification | **Always** | At least primary required |
| Coordination Metadata | Conditional | `wt_risk > 0` OR multi-agent claim overlap detected |
| Historical Context | Conditional | Recurrence/similarity score > 0.6 (Phase 4 semantic search) |
| Architecture Drift | Conditional | DriftDetector finds ≥1 drift vector |
| Change Surface | Conditional | Repository/PR sized OR estimated impact > 5 files |
| Expected Telemetry | Conditional | Affected modules emit telemetry events |
| User Journey Impact | Conditional | External surface affected (P3 default skip) |
| Lifecycle | Conditional | Sufficient history (≥3 prior similar issues OR ≥6mo project age) |
| Linked Artifacts | **Always** | — (at least 1 link required for ≥P2; advisory for P3) |

---

## 6. Schema Versioning & Evolution

Per fork-point #1 (per-issue field):

- Every issue carries `schema_version: "1.0.0"` in its struct + JSON payload
- Validator dispatches per version: `ValidateV1.run(%Issue{schema_version: "1.0.0"} = i)` vs `ValidateV2.run(...)`
- Renderer selects markdown layout per version: `RendererV1.to_markdown/2` vs future `RendererV2`
- Legacy issues (pre-v1.0.0) get `schema_version: "legacy"` and pass through `LegacyAdapter`

### 6.1 Version Bump Triggers

- **Patch (1.0.x)**: clarifications, copy edits, no field changes
- **Minor (1.x.0)**: new optional/conditional fields, expanded enums, no removed fields
- **Major (x.0.0)**: removed fields, renamed fields, semantic changes, breaking validation

### 6.2 Migration Tool (deferred to Phase 3.D / STEP 4)

`mix issue_intel.migrate --from 1.0.0 --to 1.1.0 --backfill` reads existing issues from KG, applies field transformations, re-persists. **Read-only on legacy** by default (no auto-update unless `--force`).

---

## 7. Reserved Metadata Fields

These struct fields are reserved for system use; user-supplied data MUST NOT collide:

- `kg_node_id` — UUID assigned by `Graph.persist_node/1`
- `quality_score` — computed by Validator at validation time
- `created_at`, `updated_at` — managed by persistence layer
- `doctrine_compliance` — computed by `mix check.doctrines` integration

User-extensible metadata goes in dedicated `:custom_metadata` field (NOT in core struct, added in Phase 3.E).

---

## 8. CZE Compliance (Pillar #19)

Per CZE Level 3 STRICT:

- **Mandatory CZ sections**: §2 (Shrnutí CZ) for P0/P1 issues, headlines bilingual
- **English-always**: code blocks, identifiers, file paths, log severity tokens, conventional commit prefixes (feat:/fix:/...), Mermaid node names
- **Technical interoperability**: tables and structured data stay English (sortable, parseable)
- **Bypass marker**: `[skip-cze]` in commit message (machine-verifiable, narrow case)

The Renderer enforces CZE by **conditional emission of Shrnutí section** based on `severity` field. P2/P3 issues do NOT need CZ summary (advisory only).

---

## 9. Schema-Wide Doctrine Pillar Mapping

| Pillar | Schema Touch-Point | Enforcement |
|--------|-------------------|:-----------:|
| **3NL** | Architectural — N/A | — |
| **NMND** | Confidence.unknowns must be specific; no "TBD"/"N/A" | Validator BLOCK |
| **NWB** | schema_version migration; no shims after window | Migration tool BLOCK |
| **FLLM** | N/A (UI-side pillar) | — |
| **M5M** | Each section ≤ rendering 5 min | Advisory |
| **NCLB** | linked_artifacts must back claims in description | Validator advisory |
| **TACH** | test_plan.regression_guarantee mandatory for bug fixes | Validator BLOCK |
| **ZERO** | runtime_state.partial_dependency_outage handling | Validator advisory |
| **PERF** | blast_radius.transitive_module_count budget | Advisory |
| **SEAL** | data_at_risk field; CWE/OWASP linkage if security | Validator BLOCK if data_at_risk has PII |
| **DEPS** | dependency edges in linked_artifacts | Validator advisory |
| **DOCS** | linked_artifacts must include ≥1 doc OR ADR for ≥P1 | Validator BLOCK at P0/P1 |
| **OTEL** | expected_telemetry conditional emission | Renderer-driven |
| **GITL** | issue ID format `#NNN` matches GitLab | Renderer formats; commit-msg hook BLOCKs at use site |
| **KNOW** | linked_artifacts.relevance > 0 cited | Validator advisory |
| **RDME** | New apps need README — checked at app-create time, not per-issue | — |
| **NLLB** | All linked_artifacts URLs MUST resolve | Validator BLOCK on broken links |
| **HYGIENE** | tmp/ files NOT linked from issue body | Renderer rejects |
| **CZE** | §2 Shrnutí CZ for ≥P1 | Renderer-driven, validator BLOCK at P0 |
| **BURL** | base_url consistency in linked_artifacts URLs | Validator advisory |
| **CDUP** | Component duplication — N/A at issue layer (code layer) | — |
| **TEAM** | No bypass markers in issue body — issues describe problems, never bypass them | Validator BLOCK |
| **IINTEL (NEW)** | Schema compliance itself — issue must conform to vN.N.N | Validator BLOCK in Phase 3.D+ |

---

## 10. Open Items (deferred to sub-streams 2.B-F)

- **2.B**: full JSON Schema draft-2020-12 file with all `$defs` and validation rules
- **2.C**: 0-100 scoring rubric (10 dimensions × weights), rejection thresholds, grace-period semantics
- **2.D**: KuzuDB node/edge models, runtime intelligence model details, drift detector design, pattern taxonomy
- **2.E**: phased migration plan (advisory → grace → BLOCKING), legacy issue handling, IINTEL pillar registration
- **2.F**: gold-standard issue example (full populated), rejected issue + diagnosis, JSON payload pair

---

## 11. Validation Sketch (preview for 2.C)

```elixir
defmodule PrismaticIssueIntel.Validator do
  @doc "Returns :ok or {:error, [violations]}; computes quality_score in either case."
  @spec validate(Issue.t(), opts :: keyword()) :: {:ok, Issue.t()} | {:error, Issue.t(), [violation()]}
  def validate(%Issue{} = issue, opts \\ []) do
    issue
    |> compute_quality_score()
    |> apply_rejection_rules(opts)
    |> case do
      {%Issue{} = i, []} -> {:ok, i}
      {%Issue{} = i, violations} -> {:error, i, violations}
    end
  end
end
```

Threshold: **default reject < 75** (gold ≥90, acceptable 75-89, draft 60-74, rejected <60). Tunable via `mix.exs` config.

---

## 12. Implementation Note (FOR STEP 3, NOT NOW)

This document defines the SCHEMA, not the implementation.

STEP 3 will:
- Create `apps/prismatic_issue_intel/` umbrella app
- Implement `PrismaticIssueIntel.Issue` + sub-schemas + behaviour
- Wire to `PrismaticIssueIntel.Renderer.Default`
- Integrate with `mix git_trees` + new `SourceGraph` + KuzuDB
- Port bash `gitl-create-issue.sh` to `mix issue_intel.create` task

**STEP 2 ends with this document + JSON Schema (2.B) + validation/scoring (2.C) + models (2.D) + migration (2.E) + examples (2.F) + consolidated canonical-architecture.md (2.synth).**

---

*Schema design complete. STEP 2 sub-streams 2.B–F may now proceed in parallel using this as input.*
