defmodule PrismaticDeduction.Findings do
  @moduledoc """
  Container for deduction results including contradictions, missing requirements,
  and other insights discovered through rule evaluation.

  This module integrates with the existing Prismatic ecosystem:
  - Uses PrismaticStorageCore patterns for persistence compatibility
  - Integrates with PrismaticBlackboard for knowledge sharing
  - Provides evolution hooks for DIL and Lean4 integration

  ## Structure

  Findings are organized into different categories:
  - `contradictions`: Logical contradictions detected
  - `missing_requirements`: Required claims that are absent
  - `implied_missing`: Implied claims that are absent
  - `notes`: Additional observations and metadata

  ## Evolution Integration

  This module is designed for seamless integration with:
  - Decision Integrity Layer (DIL) via blackboard pattern
  - Lean4 formal verification via proof generation hooks
  - Mycelial evolution patterns via adaptation suggestions
  """

  @type contradiction :: %{
          type: :implication_contradiction | :direct_contradiction,
          source_id: String.t(),
          target_id: String.t(),
          conflict_id: String.t() | nil,
          reason: String.t(),
          severity: float(),
          rule: String.t(),
          relation: map(),
          meta: map()
        }

  @type missing_requirement :: %{
          type: :missing_requirement,
          source_id: String.t(),
          missing_id: String.t(),
          reason: String.t(),
          severity: float(),
          rule: String.t(),
          relation: map(),
          meta: map()
        }

  @type implied_missing :: %{
          type: :implied_missing,
          source_id: String.t(),
          missing_id: String.t(),
          reason: String.t(),
          severity: float(),
          rule: String.t(),
          relation: map(),
          meta: map()
        }

  @type note :: %{
          type: atom(),
          message: binary(),
          severity: :info | :warning | :error,
          meta: map()
        }

  @type t :: %__MODULE__{
          contradictions: [contradiction()],
          missing_requirements: [missing_requirement()],
          implied_missing: [implied_missing()],
          notes: [note()],
          meta: map()
        }

  @enforce_keys []
  defstruct contradictions: [],
            missing_requirements: [],
            implied_missing: [],
            notes: [],
            meta: %{}

  @doc """
  Creates an empty findings structure.

  ## Examples

      iex> findings = PrismaticDeduction.Findings.empty()
      iex> findings.contradictions
      []
  """
  @spec empty() :: t()
  def empty do
    %__MODULE__{
      contradictions: [],
      missing_requirements: [],
      implied_missing: [],
      notes: [],
      meta: %{
        created_at: DateTime.utc_now(),
        evolution_ready: true
      }
    }
  end

  @doc """
  Returns the total count of all findings.
  """
  @spec total_count(t()) :: non_neg_integer()
  def total_count(%__MODULE__{} = findings) do
    length(findings.contradictions) +
      length(findings.missing_requirements) +
      length(findings.implied_missing)
  end

  @doc """
  Returns whether the findings contain any critical items.
  """
  @spec has_critical?(t(), float()) :: boolean()
  def has_critical?(%__MODULE__{} = findings, threshold \\ 0.8) do
    all_items =
      findings.contradictions ++
        findings.missing_requirements ++
        findings.implied_missing

    Enum.any?(all_items, fn item ->
      Map.get(item, :severity, 0) >= threshold
    end)
  end

  @doc """
  Merges two findings structures.
  """
  @spec merge(t(), t()) :: t()
  def merge(%__MODULE__{} = f1, %__MODULE__{} = f2) do
    %__MODULE__{
      contradictions: f1.contradictions ++ f2.contradictions,
      missing_requirements: f1.missing_requirements ++ f2.missing_requirements,
      implied_missing: f1.implied_missing ++ f2.implied_missing,
      meta: Map.merge(f1.meta, f2.meta)
    }
  end

  @doc """
  Filters findings by minimum severity threshold.
  """
  @spec filter_by_severity(t(), float()) :: t()
  def filter_by_severity(%__MODULE__{} = findings, min_severity) do
    filter_fn = fn item -> Map.get(item, :severity, 0) >= min_severity end

    %__MODULE__{
      contradictions: Enum.filter(findings.contradictions, filter_fn),
      missing_requirements: Enum.filter(findings.missing_requirements, filter_fn),
      implied_missing: Enum.filter(findings.implied_missing, filter_fn),
      meta: findings.meta
    }
  end

  @doc """
  Returns findings sorted by severity (highest first).
  """
  @spec sorted_by_severity(t()) :: [map()]
  def sorted_by_severity(%__MODULE__{} = findings) do
    all_items =
      findings.contradictions ++
        findings.missing_requirements ++
        findings.implied_missing

    Enum.sort_by(all_items, fn item -> Map.get(item, :severity, 0) end, :desc)
  end

  @doc """
  Groups findings by rule.
  """
  @spec group_by_rule(t()) :: map()
  def group_by_rule(%__MODULE__{} = findings) do
    all_items =
      findings.contradictions ++
        findings.missing_requirements ++
        findings.implied_missing

    Enum.group_by(all_items, fn item -> Map.get(item, :rule, "unknown") end)
  end

  @doc """
  Adds a note to the findings.
  """
  @spec add_note(t(), atom(), binary(), :info | :warning | :error, map()) :: t()
  def add_note(%__MODULE__{} = findings, type, message, severity \\ :info, meta \\ %{}) do
    note = %{
      type: type,
      message: message,
      severity: severity,
      meta: meta
    }

    %{findings | notes: [note | findings.notes]}
  end

  # Evolution Integration Functions
  # ===============================

  @doc """
  Converts findings to blackboard memory frames for knowledge sharing.
  Integrates with PrismaticBlackboard for multi-agent collaboration.
  """
  @spec to_blackboard_frames(t(), keyword()) :: [map()]
  def to_blackboard_frames(%__MODULE__{} = findings, opts \\ []) do
    session_id = Keyword.get(opts, :session_id, "deduction_session")
    timestamp = Keyword.get(opts, :timestamp, System.system_time(:millisecond))

    frames = []

    # Contradiction frames
    contradiction_frames =
      for {contradiction, index} <- Enum.with_index(findings.contradictions) do
        %{
          id: "contradiction_#{session_id}_#{index}",
          type: "deduction_finding",
          subtype: "contradiction",
          content: contradiction,
          metadata: %{
            session_id: session_id,
            timestamp: timestamp,
            severity: contradiction.severity,
            rule: contradiction.rule,
            evolution_pattern: contradiction.meta[:evolution_pattern]
          },
          tier: determine_memory_tier(contradiction.severity)
        }
      end

    # Gap frames for missing requirements/implications
    gap_frames =
      for {gap, index} <-
            Enum.with_index(findings.missing_requirements ++ findings.implied_missing) do
        %{
          id: "gap_#{session_id}_#{index}",
          type: "deduction_finding",
          subtype: "knowledge_gap",
          content: gap,
          metadata: %{
            session_id: session_id,
            timestamp: timestamp,
            severity: gap.severity,
            rule: gap.rule,
            opportunity_type: (gap.meta[:mycelial_growth_hint] && :growth) || :completion
          },
          tier: determine_memory_tier(gap.severity)
        }
      end

    # Summary frame
    summary_frame = %{
      id: "deduction_summary_#{session_id}",
      type: "deduction_summary",
      content: %{
        total_contradictions: length(findings.contradictions),
        total_gaps: length(findings.missing_requirements) + length(findings.implied_missing),
        max_severity: max_severity(findings),
        evolution_opportunities: count_evolution_opportunities(findings)
      },
      metadata: %{
        session_id: session_id,
        timestamp: timestamp,
        source: "prismatic_deduction"
      },
      tier: :pattern
    }

    frames ++ contradiction_frames ++ gap_frames ++ [summary_frame]
  end

  @doc """
  Converts findings to storage format using PrismaticStorageCore patterns.
  """
  @spec to_storage_entities(t(), keyword()) :: [map()]
  def to_storage_entities(%__MODULE__{} = findings, opts \\ []) do
    namespace = Keyword.get(opts, :namespace, "deduction")
    timestamp = Keyword.get(opts, :timestamp, System.system_time(:millisecond))

    # Generate deterministic IDs for storage entities
    entities = []

    # Contradiction entities
    contradiction_entities =
      for {contradiction, index} <- Enum.with_index(findings.contradictions) do
        id =
          generate_deterministic_id(
            "#{namespace}:contradiction:#{contradiction.source_id}:#{contradiction.target_id}:#{index}"
          )

        %{
          id: id,
          type: "deduction_contradiction",
          data: contradiction,
          metadata: %{
            namespace: namespace,
            created_at: timestamp,
            severity: contradiction.severity,
            evolution_hooks: extract_evolution_hooks(contradiction)
          },
          tags: ["deduction", "contradiction", contradiction.rule],
          canonical_type: "assertion"
        }
      end

    # Gap entities
    gap_entities =
      for {gap, index} <-
            Enum.with_index(findings.missing_requirements ++ findings.implied_missing) do
        id =
          generate_deterministic_id(
            "#{namespace}:gap:#{gap.source_id}:#{gap.missing_id}:#{index}"
          )

        %{
          id: id,
          type: "deduction_gap",
          data: gap,
          metadata: %{
            namespace: namespace,
            created_at: timestamp,
            severity: gap.severity,
            growth_potential: gap.meta[:mycelial_growth_hint] || false
          },
          tags: ["deduction", "gap", gap.rule],
          canonical_type: "assertion"
        }
      end

    entities ++ contradiction_entities ++ gap_entities
  end

  @doc """
  Generates adaptation suggestions for mycelial evolution.
  """
  @spec generate_adaptation_suggestions(t()) :: [map()]
  def generate_adaptation_suggestions(%__MODULE__{} = findings) do
    suggestions = []

    # Conflict resolution suggestions
    conflict_suggestions =
      for contradiction <- findings.contradictions,
          contradiction.meta[:evolution_pattern] do
        %{
          type: :conflict_resolution,
          pattern: contradiction.meta[:evolution_pattern],
          priority: contradiction.severity,
          description:
            "Implement mediation for #{contradiction.source_id} ↔ #{contradiction.target_id}",
          implementation_hints: [
            "Add confidence decay mechanisms",
            "Implement temporal validity windows",
            "Consider scope refinement"
          ],
          dil_integration: contradiction.meta[:dil_integration_hook] || false,
          lean_proof_required: contradiction.meta[:lean_proof_hook] || false
        }
      end

    # Knowledge expansion suggestions
    expansion_suggestions =
      for gap <- findings.missing_requirements ++ findings.implied_missing,
          gap.meta[:mycelial_growth_hint] do
        %{
          type: :knowledge_expansion,
          pattern: gap.meta[:evolution_pattern],
          priority: gap.severity,
          description: "Acquire missing knowledge: #{gap.missing_id}",
          implementation_hints: [
            "Query external knowledge sources",
            "Implement active learning mechanisms",
            "Consider probabilistic inference"
          ],
          growth_potential: gap.severity
        }
      end

    suggestions ++ conflict_suggestions ++ expansion_suggestions
  end

  @doc """
  Returns the highest severity level found.
  """
  @spec max_severity(t()) :: float()
  def max_severity(%__MODULE__{} = findings) do
    all_severities = [
      findings.contradictions |> Enum.map(& &1.severity),
      findings.missing_requirements |> Enum.map(& &1.severity),
      findings.implied_missing |> Enum.map(& &1.severity)
    ]

    case List.flatten(all_severities) do
      [] -> 0.0
      severities -> Enum.max(severities)
    end
  end

  # Private Helper Functions
  # ========================

  @spec determine_memory_tier(float()) :: atom()
  defp determine_memory_tier(severity) when severity >= 0.8, do: :hot
  defp determine_memory_tier(severity) when severity >= 0.5, do: :warm
  defp determine_memory_tier(_), do: :cold

  @spec count_evolution_opportunities(t()) :: non_neg_integer()
  defp count_evolution_opportunities(%__MODULE__{} = findings) do
    evolution_contradictions =
      Enum.count(findings.contradictions, fn c ->
        c.meta[:evolution_pattern] != nil
      end)

    evolution_gaps =
      Enum.count(findings.missing_requirements ++ findings.implied_missing, fn g ->
        g.meta[:mycelial_growth_hint] == true
      end)

    evolution_contradictions + evolution_gaps
  end

  @spec extract_evolution_hooks(map()) :: [atom()]
  defp extract_evolution_hooks(finding) do
    hooks = []

    hooks =
      if finding.meta[:dil_integration_hook], do: [:dil_integration | hooks], else: hooks

    hooks =
      if finding.meta[:lean_proof_hook], do: [:lean_proof | hooks], else: hooks

    hooks
  end

  @spec generate_deterministic_id(binary()) :: binary()
  defp generate_deterministic_id(input) do
    :crypto.hash(:sha256, input)
    |> Base.encode16(case: :lower)
    |> String.slice(0, 32)
  end
end
