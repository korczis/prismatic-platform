defmodule PrismaticIssueIntel.Issue do
  @moduledoc """
  Canonical Prismatic Issue Intelligence struct.

  Every issue artifact (whether emitted to GitLab, GitHub, or persisted in
  KuzuDB) MUST be rendered from this struct via `PrismaticIssueIntel.Renderer`
  behaviour implementations.

  Schema version is per-issue (`schema_version` field), enabling graceful
  schema evolution without forced migration of legacy issues.

  ## Sub-schemas

  Sections that warrant their own struct live in dedicated sub-modules:

    * `PrismaticIssueIntel.Issue.Confidence` — root-cause / runtime / regression confidence + unknowns
    * `PrismaticIssueIntel.Issue.BlastRadius` — affected systems + worst-case + transitive count
    * `PrismaticIssueIntel.Issue.RuntimeState` — cold-start / hot-reload / missing-config / outage matrix
    * `PrismaticIssueIntel.Issue.Recovery` — failure mode + revert steps + verification
    * `PrismaticIssueIntel.Issue.Pattern` — multi-dim pattern classification + similarity-to-prior
    * `PrismaticIssueIntel.Issue.Coordination` — multi-agent metadata (Execution Isolation signals)
  """

  use TypedStruct

  alias PrismaticIssueIntel.Issue.{
    Confidence,
    BlastRadius,
    RuntimeState,
    Recovery,
    Pattern,
    Coordination
  }

  @typedoc "Severity level — drives mandatory/conditional section logic."
  @type severity_t :: :p0 | :p1 | :p2 | :p3

  @typedoc "Type of issue — classifies the work being tracked."
  @type issue_type_t ::
          :bug | :feature | :refactor | :doctrine_drift | :incident | :infrastructure

  @typedoc "Lifecycle status of the issue artifact."
  @type status_t :: :draft | :open | :in_progress | :review | :closed

  @typedoc "Confidence level for a stated belief about the issue."
  @type confidence_level_t :: :high | :medium | :low | :unknown

  @typedoc "Doctrine pillar atom — one of the 22+1 Prismatic pillars."
  @type pillar_t ::
          :three_nl
          | :nmnd
          | :nwb
          | :fllm
          | :m5m
          | :nclb
          | :tach
          | :zero
          | :perf
          | :seal
          | :deps
          | :docs
          | :otel
          | :gitl
          | :know
          | :rdme
          | :nllb
          | :hygiene
          | :cze
          | :burl
          | :cdup
          | :team
          | :iintel

  @typedoc "Lifecycle classification — how this issue relates to historical patterns."
  @type lifecycle_t ::
          :newly_introduced
          | :recurring
          | :partially_fixed
          | :systemic
          | :architectural
          | :legacy_unmapped

  @typedoc "Recurrence-probability metadata."
  @type recurrence_t :: %{
          likelihood: :low | :medium | :high,
          reason: String.t(),
          neighbor_modules: [String.t()]
        }

  @typedoc "Autonomous-execution constraints — drives AI-agent decisions."
  @type autonomous_execution_t :: %{
          safe_for_autonomous_implementation: boolean(),
          requires_human_review: boolean(),
          requires_production_validation: boolean(),
          requires_migration_supervision: boolean()
        }

  @typedoc "Historical context summary."
  @type historical_context_t :: %{
          possible_origin_commits: [String.t()],
          related_fixes: [String.t()],
          similar_patterns_in: [String.t()]
        }

  @typedoc "Change-surface estimate."
  @type change_surface_t :: %{
          estimated_files: String.t(),
          expected_domains: [atom()],
          review_complexity: :low | :medium | :high,
          merge_conflict_probability: :low | :medium | :high
        }

  @typedoc "Linked artifact — issue↔ADR/doc/commit/test/incident/telemetry edge."
  @type linked_artifact_t :: %{
          type: :adr | :doc | :commit | :test | :incident | :telemetry_event | :issue,
          id: String.t(),
          relevance: float(),
          relation:
            :references | :fixes | :derived_from | :affects | :regresses | :blocks | :duplicates
        }

  @typedoc "Doctrine compliance state per applicable pillar."
  @type doctrine_compliance_t :: %{atom() => :compliant | :violating | :advisory | :unknown}

  @typedoc "Affected-module entry — Source-Cognition derived."
  @type affected_module_t :: %{
          module: String.t(),
          file: String.t(),
          confidence: confidence_level_t()
        }

  @typedoc "Module ownership metadata."
  @type ownership_t :: %{team: atom(), individual: String.t() | nil}

  @typedoc "Causal / dependency graph (upstream + downstream + shared deps + Mermaid)."
  @type causal_graph_t :: %{
          upstream: [String.t()],
          downstream: [String.t()],
          shared_deps: [String.t()],
          mermaid: String.t()
        }

  @typedoc "Test plan — Tests to add + regression guarantee."
  @type test_plan_t :: %{
          tests_to_add: [String.t()],
          regression_guarantee: String.t()
        }

  @typedoc "Description triplet — what + why + current behavior."
  @type description_t :: %{
          what: String.t(),
          why: String.t(),
          current_behavior: String.t()
        }

  @typedoc "Quality score result — total + per-dimension breakdown."
  @type quality_score_t :: %{
          total: integer(),
          dimensions: %{atom() => integer()}
        }

  typedstruct do
    # ── Core identity ────────────────────────────────────────
    field :schema_version, String.t(), default: "1.0.0"
    field :id, String.t() | nil
    field :title, String.t(), enforce: true
    field :severity, severity_t(), enforce: true
    field :issue_type, issue_type_t(), enforce: true
    field :status, status_t(), default: :draft
    field :created_at, DateTime.t() | nil
    field :updated_at, DateTime.t() | nil
    field :ownership, ownership_t() | nil

    # ── Mandatory sections (always present) ──────────────────
    field :description, description_t(), enforce: true
    field :affected_modules, [affected_module_t()], default: []
    field :confidence, Confidence.t() | nil
    field :blast_radius, BlastRadius.t() | nil
    field :runtime_state, RuntimeState.t() | nil
    field :recovery_playbook, Recovery.t() | nil
    field :explicit_non_goals, [String.t()], default: []
    field :autonomous_execution, autonomous_execution_t() | nil
    field :test_plan, test_plan_t() | nil
    field :causal_graph, causal_graph_t() | nil
    field :validation_commands, [String.t()], default: []

    # ── Conditional sections (emitted when applicable) ───────
    field :coordination, Coordination.t() | nil
    field :historical_context, historical_context_t() | nil
    field :patterns, [Pattern.t()], default: []
    field :architecture_drift, [String.t()], default: []
    field :change_surface, change_surface_t() | nil
    field :expected_telemetry, [String.t()], default: []
    field :user_journeys, [String.t()], default: []
    field :lifecycle, lifecycle_t() | nil
    field :recurrence_probability, recurrence_t() | nil

    # ── Indexing & graph integration ─────────────────────────
    field :keywords, [String.t()], default: []
    field :linked_artifacts, [linked_artifact_t()], default: []
    field :kg_node_id, String.t() | nil

    # ── Quality scoring (computed at validation time) ────────
    field :quality_score, quality_score_t() | nil

    # ── Compliance metadata ──────────────────────────────────
    field :pillars_applicable, [pillar_t()], default: []
    field :doctrine_compliance, doctrine_compliance_t(), default: %{}
  end

  @doc """
  Returns the canonical schema version targeted by this struct definition.

  Issues carry their own `schema_version` field; this function returns the
  version matching the current Elixir struct shape.
  """
  @spec current_schema_version() :: String.t()
  def current_schema_version, do: "1.0.0"
end
