defmodule Prismatic.Epistemic.VerdictSchema do
  @moduledoc """
  Epistemic Engine Verdict Schema
  ===============================

  Production verdict schema for epistemic decisions with full traceability,
  metrics tracking, and replay capability. Fulfills C3 requirements for
  measurable, explainable, and replayable epistemic verdicts.

  ## Core Verdict Structure

      verdict = %EpistemicVerdict{
        id: "ev_2025_001",
        type: :epistemic_claim_verification,
        decision: :accept,
        confidence: 0.85,
        sources: [trinity_bridge, autoevolve, osint],
        evidence: [evidence_nodes],
        reasoning: %ReasoningTrace{},
        metrics: %VerdictMetrics{},
        replay_data: %ReplayData{}
      }

  ## Verdict Types

  - `:epistemic_claim_verification` - Trinity Bridge verification verdicts
  - `:autonomous_implementation` - Autoevolve implementation decisions
  - `:osint_assessment` - OSINT intelligence verdicts
  - `:ui_interaction` - User interface decision verdicts
  - `:llm_reasoning` - LLM-generated epistemic conclusions

  ## Decision Values

  - `:accept` - Claim/action accepted with sufficient evidence
  - `:reject` - Claim/action rejected with contradictory evidence
  - `:undecidable` - Insufficient evidence for definitive decision
  - `:escalate` - Requires human intervention or higher authority

  ## Integration Points

  - Trinity Bridge: Verification pipeline verdicts
  - Autoevolve: Implementation decision tracking
  - OSINT: Intelligence assessment verdicts
  - UI: User interaction decision logging
  - LLM: Reasoning chain verdict capture
  """

  alias Prismatic.Formal.EpistemicIR
  alias Prismatic.Epistemic.{State, ReasoningTrace, VerdictMetrics, ReplayData}

  require Logger

  @enforce_keys [:id, :type, :decision, :confidence, :timestamp, :version]
  defstruct [
    # Core identification
    # Unique verdict identifier
    :id,
    # Verdict type (see above)
    :type,
    # Decision value (:accept, :reject, :undecidable, :escalate)
    :decision,
    # Confidence score (0.0 - 1.0)
    :confidence,

    # Content and evidence
    # Original claim being evaluated
    :claim,
    # Data source identifiers
    :sources,
    # List of EpistemicIR evidence nodes
    :evidence,
    # ReasoningTrace struct
    :reasoning,

    # Epistemic state integration (STEP 1)
    # First-class epistemic state
    :epistemic_state,
    # State transition history
    :state_transitions,

    # Metrics and tracking
    # VerdictMetrics struct
    :metrics,
    # Decision context
    :context,
    # Related verdict IDs
    :dependencies,

    # Audit and replay
    # Full replay information
    :replay_data,
    # Source system tracking
    :provenance,
    # Decision step audit
    :audit_trail,

    # Metadata
    # Decision timestamp
    :timestamp,
    # Schema version
    :version,
    # Additional metadata map
    :metadata
  ]

  @type verdict_type ::
          :epistemic_claim_verification
          | :autonomous_implementation
          | :osint_assessment
          | :ui_interaction
          | :llm_reasoning

  @type decision :: :accept | :reject | :undecidable | :escalate

  @type t :: %__MODULE__{
          id: String.t(),
          type: verdict_type(),
          decision: decision(),
          confidence: float(),
          claim: String.t() | nil,
          sources: [String.t()] | nil,
          evidence: [EpistemicIR.t()] | nil,
          reasoning: ReasoningTrace.t() | nil,
          epistemic_state: State.state() | nil,
          state_transitions: [map()] | nil,
          metrics: VerdictMetrics.t() | nil,
          context: map() | nil,
          dependencies: [String.t()] | nil,
          replay_data: ReplayData.t() | nil,
          provenance: map() | nil,
          audit_trail: [map()] | nil,
          timestamp: DateTime.t(),
          version: String.t(),
          metadata: map() | nil
        }

  # ============================================================================
  # VERDICT CREATION API
  # ============================================================================

  @doc """
  Creates a new epistemic verdict from Trinity Bridge verification.

  ## Parameters

  - `trinity_result` - Result from Trinity Bridge verification
  - `confidence` - Confidence score (0.0 - 1.0)
  - `options` - Additional verdict options

  ## Returns

  Epistemic verdict with full traceability and replay data.
  """
  @spec from_trinity_bridge(map(), float(), keyword()) :: t()
  def from_trinity_bridge(trinity_result, confidence, options \\ []) do
    id = generate_verdict_id("tb")
    claim = Map.get(trinity_result, :claim, "Unknown claim")

    # Extract evidence from Trinity Bridge results
    evidence =
      trinity_result
      |> extract_trinity_evidence()
      |> Enum.map(&EpistemicIR.from_trinity_result/1)

    # Generate reasoning trace
    reasoning = ReasoningTrace.from_trinity_bridge(trinity_result)

    # Calculate metrics
    metrics = VerdictMetrics.calculate_trinity_metrics(trinity_result, confidence)

    # Create replay data
    replay_data = ReplayData.from_trinity_bridge(trinity_result)

    # Determine decision based on Trinity Bridge outcome
    decision = determine_trinity_decision(trinity_result, confidence)

    %__MODULE__{
      id: id,
      type: :epistemic_claim_verification,
      decision: decision,
      confidence: confidence,
      claim: claim,
      sources: ["trinity_bridge", "kuzu_db", "prolog", "lean4"],
      evidence: evidence,
      reasoning: reasoning,
      epistemic_state: State.from_verdict(decision, confidence),
      state_transitions: [],
      metrics: metrics,
      context: Map.get(trinity_result, :context, %{}),
      dependencies: [],
      replay_data: replay_data,
      provenance: %{
        system: "trinity_bridge",
        verification_id: Map.get(trinity_result, :verification_id),
        lean4_used: Map.get(trinity_result, :lean4_used, false)
      },
      audit_trail: create_trinity_audit_trail(trinity_result),
      timestamp: DateTime.utc_now(),
      version: "1.0.0",
      metadata: Keyword.get(options, :metadata, %{})
    }
  end

  @doc """
  Creates verdict from Autoevolve autonomous implementation.
  """
  @spec from_autoevolve(map(), float(), keyword()) :: t()
  def from_autoevolve(autoevolve_result, confidence, options \\ []) do
    id = generate_verdict_id("ae")

    # Extract implementation claim
    claim = Map.get(autoevolve_result, :issue_title, "Autonomous implementation")

    # Create evidence from implementation steps
    evidence =
      autoevolve_result
      |> extract_autoevolve_evidence()
      |> Enum.map(&EpistemicIR.from_autoevolve_result/1)

    # Generate reasoning trace
    reasoning = ReasoningTrace.from_autoevolve(autoevolve_result)

    # Calculate metrics
    metrics = VerdictMetrics.calculate_autoevolve_metrics(autoevolve_result, confidence)

    # Create replay data
    replay_data = ReplayData.from_autoevolve(autoevolve_result)

    # Determine decision based on test results and quality gates
    decision = determine_autoevolve_decision(autoevolve_result, confidence)

    %__MODULE__{
      id: id,
      type: :autonomous_implementation,
      decision: decision,
      confidence: confidence,
      claim: claim,
      sources: ["gitlab", "autoevolve_engine", "scoring_model", "test_suite"],
      evidence: evidence,
      reasoning: reasoning,
      epistemic_state: State.from_verdict(decision, confidence),
      state_transitions: [],
      metrics: metrics,
      context: Map.get(autoevolve_result, :context, %{}),
      dependencies: [],
      replay_data: replay_data,
      provenance: %{
        system: "autoevolve",
        issue_id: Map.get(autoevolve_result, :issue_id),
        gitlab_project: Map.get(autoevolve_result, :project_id)
      },
      audit_trail: create_autoevolve_audit_trail(autoevolve_result),
      timestamp: DateTime.utc_now(),
      version: "1.0.0",
      metadata: Keyword.get(options, :metadata, %{})
    }
  end

  @doc """
  Creates verdict from OSINT intelligence assessment.
  """
  @spec from_osint(map(), float(), keyword()) :: t()
  def from_osint(osint_result, confidence, options \\ []) do
    id = generate_verdict_id("os")

    claim = Map.get(osint_result, :assessment_claim, "OSINT assessment")

    # Extract intelligence evidence
    evidence =
      osint_result
      |> extract_osint_evidence()
      |> Enum.map(&EpistemicIR.from_osint_result/1)

    reasoning = ReasoningTrace.from_osint(osint_result)
    metrics = VerdictMetrics.calculate_osint_metrics(osint_result, confidence)
    replay_data = ReplayData.from_osint(osint_result)

    decision = determine_osint_decision(osint_result, confidence)

    %__MODULE__{
      id: id,
      type: :osint_assessment,
      decision: decision,
      confidence: confidence,
      claim: claim,
      sources: extract_osint_sources(osint_result),
      evidence: evidence,
      reasoning: reasoning,
      epistemic_state: State.from_verdict(decision, confidence),
      state_transitions: [],
      metrics: metrics,
      context: Map.get(osint_result, :context, %{}),
      dependencies: [],
      replay_data: replay_data,
      provenance: %{
        system: "osint",
        investigation_id: Map.get(osint_result, :investigation_id),
        engines_used: Map.get(osint_result, :engines_used, [])
      },
      audit_trail: create_osint_audit_trail(osint_result),
      timestamp: DateTime.utc_now(),
      version: "1.0.0",
      metadata: Keyword.get(options, :metadata, %{})
    }
  end

  @doc """
  Creates verdict from UI interaction decision.
  """
  @spec from_ui_interaction(map(), float(), keyword()) :: t()
  def from_ui_interaction(ui_result, confidence, options \\ []) do
    id = generate_verdict_id("ui")

    claim = Map.get(ui_result, :interaction_claim, "UI interaction decision")

    evidence =
      ui_result
      |> extract_ui_evidence()
      |> Enum.map(&EpistemicIR.from_ui_result/1)

    reasoning = ReasoningTrace.from_ui_interaction(ui_result)
    metrics = VerdictMetrics.calculate_ui_metrics(ui_result, confidence)
    replay_data = ReplayData.from_ui_interaction(ui_result)

    decision = determine_ui_decision(ui_result, confidence)

    %__MODULE__{
      id: id,
      type: :ui_interaction,
      decision: decision,
      confidence: confidence,
      claim: claim,
      sources: ["user_interface", "interaction_log", "context_analyzer"],
      evidence: evidence,
      reasoning: reasoning,
      epistemic_state: State.from_verdict(decision, confidence),
      state_transitions: [],
      metrics: metrics,
      context: Map.get(ui_result, :context, %{}),
      dependencies: [],
      replay_data: replay_data,
      provenance: %{
        system: "ui",
        session_id: Map.get(ui_result, :session_id),
        user_id: Map.get(ui_result, :user_id)
      },
      audit_trail: create_ui_audit_trail(ui_result),
      timestamp: DateTime.utc_now(),
      version: "1.0.0",
      metadata: Keyword.get(options, :metadata, %{})
    }
  end

  @doc """
  Creates verdict from LLM reasoning chain.
  """
  @spec from_llm_reasoning(map(), float(), keyword()) :: t()
  def from_llm_reasoning(llm_result, confidence, options \\ []) do
    id = generate_verdict_id("llm")

    claim = Map.get(llm_result, :reasoning_claim, "LLM reasoning conclusion")

    evidence =
      llm_result
      |> extract_llm_evidence()
      |> Enum.map(&EpistemicIR.from_llm_result/1)

    reasoning = ReasoningTrace.from_llm_reasoning(llm_result)
    metrics = VerdictMetrics.calculate_llm_metrics(llm_result, confidence)
    replay_data = ReplayData.from_llm_reasoning(llm_result)

    decision = determine_llm_decision(llm_result, confidence)

    %__MODULE__{
      id: id,
      type: :llm_reasoning,
      decision: decision,
      confidence: confidence,
      claim: claim,
      sources: ["llm_engine", "reasoning_chain", "context_window"],
      evidence: evidence,
      reasoning: reasoning,
      epistemic_state: State.from_verdict(decision, confidence),
      state_transitions: [],
      metrics: metrics,
      context: Map.get(llm_result, :context, %{}),
      dependencies: [],
      replay_data: replay_data,
      provenance: %{
        system: "llm",
        model: Map.get(llm_result, :model),
        reasoning_steps: Map.get(llm_result, :steps_count)
      },
      audit_trail: create_llm_audit_trail(llm_result),
      timestamp: DateTime.utc_now(),
      version: "1.0.0",
      metadata: Keyword.get(options, :metadata, %{})
    }
  end

  # ============================================================================
  # VERDICT AGGREGATION API
  # ============================================================================

  @doc """
  Aggregates multiple verdicts into compound epistemic decision.

  Uses weighted confidence scoring and consensus analysis to produce
  meta-verdict from multiple epistemic sources.
  """
  @spec aggregate_verdicts([t()], keyword()) :: t()
  def aggregate_verdicts(verdicts, options \\ []) when is_list(verdicts) do
    id = generate_verdict_id("agg")

    # Calculate weighted confidence and consensus
    {aggregate_decision, aggregate_confidence} = calculate_verdict_consensus(verdicts)

    # Combine all evidence
    combined_evidence =
      verdicts
      |> Enum.flat_map(&(&1.evidence || []))
      |> Enum.uniq_by(& &1.id)

    # Merge reasoning traces
    combined_reasoning = ReasoningTrace.merge_traces(Enum.map(verdicts, & &1.reasoning))

    # Aggregate metrics
    combined_metrics = VerdictMetrics.aggregate_metrics(Enum.map(verdicts, & &1.metrics))

    # Create aggregate replay data
    aggregate_replay = ReplayData.aggregate_replays(Enum.map(verdicts, & &1.replay_data))

    # Combine all sources
    all_sources =
      verdicts
      |> Enum.flat_map(&(&1.sources || []))
      |> Enum.uniq()

    # Create dependency chain
    verdict_dependencies = Enum.map(verdicts, & &1.id)

    %__MODULE__{
      id: id,
      # Meta type for aggregated verdicts
      type: :epistemic_claim_verification,
      decision: aggregate_decision,
      confidence: aggregate_confidence,
      claim: Keyword.get(options, :claim, "Aggregated epistemic verdict"),
      sources: all_sources,
      evidence: combined_evidence,
      reasoning: combined_reasoning,
      epistemic_state: State.from_verdict(aggregate_decision, aggregate_confidence),
      state_transitions: [],
      metrics: combined_metrics,
      context: merge_verdict_contexts(verdicts),
      dependencies: verdict_dependencies,
      replay_data: aggregate_replay,
      provenance: %{
        system: "epistemic_engine_aggregator",
        source_verdicts: verdict_dependencies,
        aggregation_method: "weighted_consensus"
      },
      audit_trail: create_aggregation_audit_trail(verdicts),
      timestamp: DateTime.utc_now(),
      version: "1.0.0",
      metadata: Keyword.get(options, :metadata, %{})
    }
  end

  # ============================================================================
  # VERDICT ANALYSIS API
  # ============================================================================

  @doc """
  Analyzes verdict for false positive indicators.
  """
  @spec analyze_false_positive(t()) :: {:ok, boolean(), map()} | {:error, term()}
  def analyze_false_positive(%__MODULE__{} = verdict) do
    indicators = %{
      confidence_mismatch: check_confidence_mismatch(verdict),
      evidence_contradiction: check_evidence_contradiction(verdict),
      reasoning_gaps: check_reasoning_gaps(verdict),
      temporal_inconsistency: check_temporal_inconsistency(verdict),
      source_reliability: check_source_reliability(verdict)
    }

    false_positive_score = calculate_false_positive_score(indicators)
    is_false_positive = false_positive_score > 0.7

    {:ok, is_false_positive,
     %{
       score: false_positive_score,
       indicators: indicators,
       recommendation: recommend_false_positive_action(false_positive_score)
     }}
  end

  @doc """
  Checks if verdict is undecidable due to insufficient evidence.
  """
  @spec check_undecidable_status(t()) :: {:ok, boolean(), map()} | {:error, term()}
  def check_undecidable_status(%__MODULE__{} = verdict) do
    factors = %{
      evidence_sufficiency: assess_evidence_sufficiency(verdict),
      confidence_threshold: verdict.confidence >= 0.6,
      reasoning_completeness: assess_reasoning_completeness(verdict),
      source_diversity: assess_source_diversity(verdict)
    }

    should_be_undecidable =
      not factors.evidence_sufficiency or
        not factors.confidence_threshold or
        not factors.reasoning_completeness

    {:ok, should_be_undecidable,
     %{
       factors: factors,
       current_decision: verdict.decision,
       recommendation: recommend_undecidable_action(should_be_undecidable, verdict.decision)
     }}
  end

  @doc """
  Determines if verdict requires escalation to human authority.
  """
  @spec check_escalation_required(t()) :: {:ok, boolean(), map()} | {:error, term()}
  def check_escalation_required(%__MODULE__{} = verdict) do
    escalation_triggers = %{
      high_stakes: check_high_stakes_decision(verdict),
      low_confidence: verdict.confidence < 0.5,
      conflicting_evidence: check_conflicting_evidence(verdict),
      novel_situation: check_novel_situation(verdict),
      safety_critical: check_safety_critical(verdict)
    }

    requires_escalation = Enum.any?(escalation_triggers, fn {_key, value} -> value end)

    {:ok, requires_escalation,
     %{
       triggers: escalation_triggers,
       escalation_priority: calculate_escalation_priority(escalation_triggers),
       recommended_authority: recommend_escalation_authority(escalation_triggers)
     }}
  end

  # ============================================================================
  # VALIDATION HELPERS
  # ============================================================================

  @valid_types [
    :epistemic_claim_verification,
    :autonomous_implementation,
    :osint_assessment,
    :ui_interaction,
    :llm_reasoning
  ]

  @valid_decisions [:accept, :reject, :undecidable, :escalate]

  @spec validate_type(String.t() | nil) :: {:ok, verdict_type()} | {:error, term()}
  defp validate_type(nil), do: {:error, :missing_type}

  defp validate_type(type_str) when is_binary(type_str) do
    try do
      atom_type = String.to_existing_atom(type_str)

      if atom_type in @valid_types do
        {:ok, atom_type}
      else
        {:error, {:invalid_type, type_str}}
      end
    rescue
      ArgumentError -> {:error, {:unknown_type, type_str}}
    end
  end

  defp validate_type(type), do: {:error, {:invalid_type_format, type}}

  @spec validate_decision(String.t() | nil) :: {:ok, decision()} | {:error, term()}
  defp validate_decision(nil), do: {:error, :missing_decision}

  defp validate_decision(decision_str) when is_binary(decision_str) do
    try do
      atom_decision = String.to_existing_atom(decision_str)

      if atom_decision in @valid_decisions do
        {:ok, atom_decision}
      else
        {:error, {:invalid_decision, decision_str}}
      end
    rescue
      ArgumentError -> {:error, {:unknown_decision, decision_str}}
    end
  end

  defp validate_decision(decision), do: {:error, {:invalid_decision_format, decision}}

  # VERDICT SERIALIZATION API
  # ============================================================================

  @doc """
  Exports verdict to JSON format for storage and transmission.
  """
  @spec to_json(t()) :: {:ok, String.t()} | {:error, term()}
  def to_json(%__MODULE__{} = verdict) do
    json_map = %{
      id: verdict.id,
      type: verdict.type,
      decision: verdict.decision,
      confidence: verdict.confidence,
      claim: verdict.claim,
      sources: verdict.sources,
      evidence: serialize_evidence(verdict.evidence),
      reasoning: serialize_reasoning(verdict.reasoning),
      metrics: serialize_metrics(verdict.metrics),
      context: verdict.context,
      dependencies: verdict.dependencies,
      replay_data: serialize_replay_data(verdict.replay_data),
      provenance: verdict.provenance,
      audit_trail: verdict.audit_trail,
      timestamp: DateTime.to_iso8601(verdict.timestamp),
      version: verdict.version,
      metadata: verdict.metadata
    }

    Jason.encode(json_map)
  end

  @doc """
  Imports verdict from JSON format.
  """
  @spec from_json(String.t()) :: {:ok, t()} | {:error, term()}
  def from_json(json_string) when is_binary(json_string) do
    with {:ok, json_map} <- Jason.decode(json_string),
         {:ok, timestamp} <- DateTime.from_iso8601(Map.get(json_map, "timestamp", "")),
         {:ok, type} <- validate_type(Map.get(json_map, "type", "")),
         {:ok, decision} <- validate_decision(Map.get(json_map, "decision", "")) do
      verdict = %__MODULE__{
        id: Map.get(json_map, "id", generate_verdict_id("json")),
        type: type,
        decision: decision,
        confidence: Map.get(json_map, "confidence", 0.5),
        claim: Map.get(json_map, "claim", ""),
        sources: Map.get(json_map, "sources", []),
        evidence: deserialize_evidence(Map.get(json_map, "evidence", %{})),
        reasoning: deserialize_reasoning(Map.get(json_map, "reasoning", %{})),
        metrics: deserialize_metrics(Map.get(json_map, "metrics", %{})),
        context: Map.get(json_map, "context", %{}),
        dependencies: Map.get(json_map, "dependencies", []),
        replay_data: deserialize_replay_data(Map.get(json_map, "replay_data", %{})),
        provenance: Map.get(json_map, "provenance", "unknown"),
        audit_trail: Map.get(json_map, "audit_trail", []),
        timestamp: timestamp,
        version: Map.get(json_map, "version", "1.0.0"),
        metadata: Map.get(json_map, "metadata", %{})
      }

      {:ok, verdict}
    else
      {:error, reason} -> {:error, "JSON import failed: #{inspect(reason)}"}
    end
  end

  # ============================================================================
  # PRIVATE HELPER FUNCTIONS
  # ============================================================================

  defp generate_verdict_id(prefix) do
    timestamp = System.system_time(:microsecond)
    random = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)

    "#{prefix}_#{Date.utc_today() |> Date.to_string() |> String.replace("-", "")}_#{timestamp}_#{random}"
  end

  # Trinity Bridge decision determination
  defp determine_trinity_decision(result, confidence) do
    cond do
      confidence < 0.3 -> :reject
      confidence < 0.6 -> :undecidable
      Map.get(result, :lean4_proof_valid, false) -> :accept
      Map.get(result, :prolog_consistent, false) and confidence > 0.8 -> :accept
      true -> :undecidable
    end
  end

  # Autoevolve decision determination
  defp determine_autoevolve_decision(result, confidence) do
    cond do
      Map.get(result, :tests_failed, false) -> :reject
      Map.get(result, :quality_gates_failed, false) -> :reject
      confidence < 0.6 -> :undecidable
      Map.get(result, :implementation_successful, false) -> :accept
      true -> :undecidable
    end
  end

  # OSINT decision determination
  defp determine_osint_decision(result, confidence) do
    cond do
      confidence < 0.4 -> :undecidable
      Map.get(result, :conflicting_sources, false) -> :escalate
      confidence > 0.8 -> :accept
      true -> :undecidable
    end
  end

  # UI decision determination
  defp determine_ui_decision(result, confidence) do
    cond do
      Map.get(result, :user_explicit_choice, false) -> :accept
      confidence < 0.5 -> :escalate
      confidence > 0.7 -> :accept
      true -> :undecidable
    end
  end

  # LLM decision determination
  defp determine_llm_decision(result, confidence) do
    cond do
      confidence < 0.6 -> :undecidable
      Map.get(result, :reasoning_complete, false) and confidence > 0.8 -> :accept
      Map.get(result, :hallucination_detected, false) -> :reject
      true -> :undecidable
    end
  end

  # Evidence extraction functions
  defp extract_trinity_evidence(result) do
    [
      %{type: :kuzu_result, data: Map.get(result, :kuzu_result)},
      %{type: :prolog_result, data: Map.get(result, :prolog_result)},
      %{type: :lean4_result, data: Map.get(result, :lean4_result)}
    ]
    |> Enum.filter(fn %{data: data} -> not is_nil(data) end)
  end

  defp extract_autoevolve_evidence(result) do
    [
      %{type: :issue_analysis, data: Map.get(result, :issue_analysis)},
      %{type: :implementation_plan, data: Map.get(result, :implementation_plan)},
      %{type: :test_results, data: Map.get(result, :test_results)},
      %{type: :quality_gates, data: Map.get(result, :quality_gates)}
    ]
    |> Enum.filter(fn %{data: data} -> not is_nil(data) end)
  end

  defp extract_osint_evidence(result) do
    Map.get(result, :intelligence_sources, [])
    |> Enum.map(fn source -> %{type: :osint_source, data: source} end)
  end

  defp extract_ui_evidence(result) do
    [
      %{type: :user_input, data: Map.get(result, :user_input)},
      %{type: :interaction_context, data: Map.get(result, :context)},
      %{type: :ui_state, data: Map.get(result, :ui_state)}
    ]
    |> Enum.filter(fn %{data: data} -> not is_nil(data) end)
  end

  defp extract_llm_evidence(result) do
    [
      %{type: :prompt, data: Map.get(result, :prompt)},
      %{type: :reasoning_steps, data: Map.get(result, :reasoning_steps)},
      %{type: :model_output, data: Map.get(result, :model_output)}
    ]
    |> Enum.filter(fn %{data: data} -> not is_nil(data) end)
  end

  defp extract_osint_sources(result) do
    Map.get(result, :engines_used, ["osint_engine"])
  end

  # Audit trail creation functions
  defp create_trinity_audit_trail(result) do
    [
      %{
        step: "kuzu_query",
        timestamp: DateTime.utc_now(),
        result: Map.get(result, :kuzu_result),
        success: not is_nil(Map.get(result, :kuzu_result))
      },
      %{
        step: "prolog_inference",
        timestamp: DateTime.utc_now(),
        result: Map.get(result, :prolog_result),
        success: Map.get(result, :prolog_consistent, false)
      },
      %{
        step: "lean4_verification",
        timestamp: DateTime.utc_now(),
        result: Map.get(result, :lean4_result),
        success: Map.get(result, :lean4_proof_valid, false)
      }
    ]
  end

  defp create_autoevolve_audit_trail(result) do
    [
      %{
        step: "issue_scoring",
        timestamp: DateTime.utc_now(),
        score: Map.get(result, :score),
        success: true
      },
      %{
        step: "implementation",
        timestamp: DateTime.utc_now(),
        result: Map.get(result, :implementation_result),
        success: Map.get(result, :implementation_successful, false)
      },
      %{
        step: "testing",
        timestamp: DateTime.utc_now(),
        test_results: Map.get(result, :test_results),
        success: not Map.get(result, :tests_failed, true)
      }
    ]
  end

  defp create_osint_audit_trail(result) do
    sources = Map.get(result, :intelligence_sources, [])

    Enum.map(sources, fn source ->
      %{
        step: "osint_query",
        engine: Map.get(source, :engine),
        timestamp: DateTime.utc_now(),
        result: Map.get(source, :data),
        success: not is_nil(Map.get(source, :data))
      }
    end)
  end

  defp create_ui_audit_trail(result) do
    [
      %{
        step: "user_interaction",
        timestamp: DateTime.utc_now(),
        interaction_type: Map.get(result, :interaction_type),
        user_input: Map.get(result, :user_input),
        success: true
      }
    ]
  end

  defp create_llm_audit_trail(result) do
    steps = Map.get(result, :reasoning_steps, [])

    Enum.with_index(steps, 1)
    |> Enum.map(fn {step, index} ->
      %{
        step: "reasoning_step_#{index}",
        timestamp: DateTime.utc_now(),
        reasoning: step,
        success: not is_nil(step)
      }
    end)
  end

  defp create_aggregation_audit_trail(verdicts) do
    [
      %{
        step: "verdict_aggregation",
        timestamp: DateTime.utc_now(),
        input_verdicts: Enum.map(verdicts, & &1.id),
        aggregation_method: "weighted_consensus",
        success: true
      }
    ]
  end

  # Verdict consensus calculation
  defp calculate_verdict_consensus([]), do: {:undecidable, 0.0}

  defp calculate_verdict_consensus(verdicts) do
    decision_weights = %{accept: 1.0, reject: -1.0, undecidable: 0.0, escalate: 0.5}

    total_weighted_score =
      verdicts
      |> Enum.map(fn v ->
        weight = Map.get(decision_weights, v.decision, 0.0)
        weight * v.confidence
      end)
      |> Enum.sum()

    total_weight =
      verdicts
      |> Enum.map(& &1.confidence)
      |> Enum.sum()

    count = Enum.count(verdicts)
    average_confidence = if count > 0, do: total_weight / count, else: 0.0
    normalized_score = if total_weight > 0, do: total_weighted_score / total_weight, else: 0.0

    decision =
      cond do
        normalized_score > 0.7 -> :accept
        normalized_score < -0.7 -> :reject
        average_confidence < 0.5 -> :escalate
        true -> :undecidable
      end

    {decision, average_confidence}
  end

  defp merge_verdict_contexts(verdicts) do
    verdicts
    |> Enum.map(&(&1.context || %{}))
    |> Enum.reduce(%{}, &Map.merge/2)
  end

  # Serialization helpers
  defp serialize_evidence(nil), do: nil

  defp serialize_evidence(evidence) when is_list(evidence) do
    Enum.map(evidence, &EpistemicIR.to_map/1)
  end

  defp deserialize_evidence(nil), do: nil

  defp deserialize_evidence(evidence_maps) when is_list(evidence_maps) do
    Enum.map(evidence_maps, &EpistemicIR.from_map/1)
  end

  defp serialize_reasoning(nil), do: nil
  defp serialize_reasoning(reasoning), do: ReasoningTrace.to_map(reasoning)

  defp deserialize_reasoning(nil), do: nil
  defp deserialize_reasoning(reasoning_map), do: ReasoningTrace.from_map(reasoning_map)

  defp serialize_metrics(nil), do: nil
  defp serialize_metrics(metrics), do: VerdictMetrics.to_map(metrics)

  defp deserialize_metrics(nil), do: nil
  defp deserialize_metrics(metrics_map), do: VerdictMetrics.from_map(metrics_map)

  defp serialize_replay_data(nil), do: nil
  defp serialize_replay_data(replay_data), do: ReplayData.to_map(replay_data)

  defp deserialize_replay_data(nil), do: nil
  defp deserialize_replay_data(replay_map), do: ReplayData.from_map(replay_map)

  # False positive analysis
  defp check_confidence_mismatch(%{confidence: confidence, decision: decision}) do
    case decision do
      :accept when confidence < 0.6 -> true
      :reject when confidence > 0.4 -> true
      _ -> false
    end
  end

  defp check_evidence_contradiction(%{evidence: nil}), do: false

  defp check_evidence_contradiction(%{evidence: evidence}) do
    # Simple heuristic: check if evidence contains contradictory claims
    evidence_types = Enum.map(evidence, & &1.type)
    Enum.count(Enum.uniq(evidence_types)) != Enum.count(evidence_types)
  end

  defp check_reasoning_gaps(%{reasoning: nil}), do: true

  defp check_reasoning_gaps(%{reasoning: reasoning}) do
    ReasoningTrace.has_logical_gaps?(reasoning)
  end

  defp check_temporal_inconsistency(%{timestamp: timestamp, evidence: evidence}) do
    if is_list(evidence) do
      evidence_timestamps = Enum.map(evidence, & &1.timestamp)
      Enum.any?(evidence_timestamps, fn et -> DateTime.diff(timestamp, et, :minute) > 60 end)
    else
      false
    end
  end

  defp check_source_reliability(%{sources: nil}), do: false

  defp check_source_reliability(%{sources: sources}) do
    unreliable_sources = ["unknown", "unverified", "test"]
    Enum.any?(sources, &(&1 in unreliable_sources))
  end

  defp calculate_false_positive_score(indicators) do
    weights = %{
      confidence_mismatch: 0.3,
      evidence_contradiction: 0.3,
      reasoning_gaps: 0.2,
      temporal_inconsistency: 0.1,
      source_reliability: 0.1
    }

    Enum.reduce(indicators, 0.0, fn {key, value}, acc ->
      if value do
        acc + Map.get(weights, key, 0.0)
      else
        acc
      end
    end)
  end

  defp recommend_false_positive_action(score) when score > 0.8, do: "immediate_review"
  defp recommend_false_positive_action(score) when score > 0.5, do: "flagged_monitoring"
  defp recommend_false_positive_action(_), do: "acceptable"

  # Undecidable analysis
  defp assess_evidence_sufficiency(%{evidence: nil}), do: false

  defp assess_evidence_sufficiency(%{evidence: evidence}) do
    Enum.count(evidence) >= 2
  end

  defp assess_reasoning_completeness(%{reasoning: nil}), do: false

  defp assess_reasoning_completeness(%{reasoning: reasoning}) do
    ReasoningTrace.is_complete?(reasoning)
  end

  defp assess_source_diversity(%{sources: nil}), do: false

  defp assess_source_diversity(%{sources: sources}) do
    Enum.count(sources) >= 2
  end

  defp recommend_undecidable_action(true, current) when current != :undecidable,
    do: "change_to_undecidable"

  defp recommend_undecidable_action(false, :undecidable), do: "reevaluate_decision"
  defp recommend_undecidable_action(_, _), do: "maintain_current"

  # Escalation analysis
  defp check_high_stakes_decision(%{context: context}) do
    high_stakes_keywords = ["security", "safety", "financial", "legal", "critical"]
    context_text = inspect(context) |> String.downcase()
    Enum.any?(high_stakes_keywords, &String.contains?(context_text, &1))
  end

  defp check_conflicting_evidence(%{evidence: nil}), do: false

  defp check_conflicting_evidence(%{evidence: evidence}) do
    # Check if evidence contains contradictory claims
    Enum.count(evidence) > 1 and check_evidence_contradiction(%{evidence: evidence})
  end

  defp check_novel_situation(%{context: context}) do
    novel_indicators = ["first_time", "unknown", "unprecedented", "novel"]
    context_text = inspect(context) |> String.downcase()
    Enum.any?(novel_indicators, &String.contains?(context_text, &1))
  end

  defp check_safety_critical(%{type: type}) do
    # Autoevolve decisions may affect system safety
    type in [:autonomous_implementation]
  end

  defp calculate_escalation_priority(triggers) do
    active_triggers = Enum.count(triggers, fn {_key, value} -> value end)

    case active_triggers do
      n when n >= 3 -> :urgent
      n when n >= 2 -> :high
      n when n >= 1 -> :medium
      _ -> :low
    end
  end

  defp recommend_escalation_authority(triggers) do
    cond do
      triggers.safety_critical -> "safety_authority"
      triggers.high_stakes -> "senior_authority"
      triggers.novel_situation -> "domain_expert"
      true -> "standard_review"
    end
  end
end
