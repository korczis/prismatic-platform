defmodule Prismatic.Epistemic.ReasoningTrace do
  @moduledoc """
  Reasoning Trace for Epistemic Engine
  ====================================

  Captures and analyzes reasoning chains from different epistemic sources.
  Provides step-by-step traceability of decision processes for audit and replay.

  ## Core Structure

  Each reasoning trace contains:
  - Ordered sequence of reasoning steps
  - Logical connections between steps
  - Evidence references at each step
  - Confidence progression through chain
  - Logical fallacy detection
  - Completeness assessment
  """

  @enforce_keys [:id, :source_system, :steps, :timestamp]
  defstruct [
    # Unique trace identifier
    :id,
    # System that generated reasoning
    :source_system,
    # List of reasoning steps
    :steps,
    # Logical connections between steps
    :connections,
    # Confidence at each step
    :confidence_progression,
    # Fallacy detection and validation
    :logical_analysis,
    # How complete the reasoning is
    :completeness_score,
    # Creation timestamp
    :timestamp,
    # Additional metadata
    :metadata
  ]

  @connection_type_map %{
    {:graph_query, :logical_inference} => :evidence_to_reasoning,
    {:logical_inference, :formal_proof} => :reasoning_to_proof,
    {:problem_analysis, :decision_scoring} => :analysis_to_evaluation,
    {:decision_scoring, :code_generation} => :evaluation_to_implementation,
    {:code_generation, :quality_verification} => :implementation_to_testing,
    {:source_discovery, :intelligence_gathering} => :preparation_to_execution,
    {:intelligence_gathering, :intelligence_assessment} => :data_to_analysis,
    {:context_understanding, :intent_analysis} => :context_to_intent,
    {:intent_analysis, :decision_synthesis} => :intent_to_decision
  }

  @type reasoning_step :: %{
          id: String.t(),
          type: atom(),
          content: String.t(),
          evidence_refs: [String.t()],
          confidence: float(),
          logical_form: String.t() | nil,
          timestamp: DateTime.t()
        }

  @type logical_connection :: %{
          from_step: String.t(),
          to_step: String.t(),
          connection_type: atom(),
          strength: float(),
          validity: boolean()
        }

  @type t :: %__MODULE__{
          id: String.t(),
          source_system: String.t(),
          steps: [reasoning_step()],
          connections: [logical_connection()] | nil,
          confidence_progression: [float()] | nil,
          logical_analysis: map() | nil,
          completeness_score: float() | nil,
          timestamp: DateTime.t(),
          metadata: map() | nil
        }

  # ============================================================================
  # CREATION API
  # ============================================================================

  @doc """
  Creates reasoning trace from Trinity Bridge verification process.
  """
  @spec from_trinity_bridge(map()) :: t()
  def from_trinity_bridge(trinity_result) do
    id = generate_trace_id("tb")

    # Extract reasoning steps from Trinity Bridge pipeline
    steps = extract_trinity_steps(trinity_result)

    # Analyze logical connections
    connections = analyze_step_connections(steps)

    # Calculate confidence progression
    confidence_progression = extract_confidence_progression(steps)

    # Perform logical analysis
    logical_analysis = analyze_logical_validity(steps, connections)

    # Calculate completeness
    completeness_score = calculate_completeness(steps, connections)

    %__MODULE__{
      id: id,
      source_system: "trinity_bridge",
      steps: steps,
      connections: connections,
      confidence_progression: confidence_progression,
      logical_analysis: logical_analysis,
      completeness_score: completeness_score,
      timestamp: DateTime.utc_now(),
      metadata: %{
        verification_id: Map.get(trinity_result, :verification_id),
        lean4_used: Map.get(trinity_result, :lean4_used, false),
        prolog_rules_applied: Map.get(trinity_result, :prolog_rules, []) |> Enum.count()
      }
    }
  end

  @doc """
  Creates reasoning trace from Autoevolve autonomous implementation.
  """
  @spec from_autoevolve(map()) :: t()
  def from_autoevolve(autoevolve_result) do
    id = generate_trace_id("ae")

    steps = extract_autoevolve_steps(autoevolve_result)
    connections = analyze_step_connections(steps)
    confidence_progression = extract_confidence_progression(steps)
    logical_analysis = analyze_logical_validity(steps, connections)
    completeness_score = calculate_completeness(steps, connections)

    %__MODULE__{
      id: id,
      source_system: "autoevolve",
      steps: steps,
      connections: connections,
      confidence_progression: confidence_progression,
      logical_analysis: logical_analysis,
      completeness_score: completeness_score,
      timestamp: DateTime.utc_now(),
      metadata: %{
        issue_id: Map.get(autoevolve_result, :issue_id),
        score: Map.get(autoevolve_result, :score),
        implementation_time: Map.get(autoevolve_result, :implementation_time)
      }
    }
  end

  @doc """
  Creates reasoning trace from OSINT intelligence assessment.
  """
  @spec from_osint(map()) :: t()
  def from_osint(osint_result) do
    id = generate_trace_id("os")

    steps = extract_osint_steps(osint_result)
    connections = analyze_step_connections(steps)
    confidence_progression = extract_confidence_progression(steps)
    logical_analysis = analyze_logical_validity(steps, connections)
    completeness_score = calculate_completeness(steps, connections)

    %__MODULE__{
      id: id,
      source_system: "osint",
      steps: steps,
      connections: connections,
      confidence_progression: confidence_progression,
      logical_analysis: logical_analysis,
      completeness_score: completeness_score,
      timestamp: DateTime.utc_now(),
      metadata: %{
        investigation_id: Map.get(osint_result, :investigation_id),
        engines_used: Map.get(osint_result, :engines_used, []),
        sources_count: Map.get(osint_result, :intelligence_sources, []) |> Enum.count()
      }
    }
  end

  @doc """
  Creates reasoning trace from UI interaction decision.
  """
  @spec from_ui_interaction(map()) :: t()
  def from_ui_interaction(ui_result) do
    id = generate_trace_id("ui")

    steps = extract_ui_steps(ui_result)
    connections = analyze_step_connections(steps)
    confidence_progression = extract_confidence_progression(steps)
    logical_analysis = analyze_logical_validity(steps, connections)
    completeness_score = calculate_completeness(steps, connections)

    %__MODULE__{
      id: id,
      source_system: "ui_interface",
      steps: steps,
      connections: connections,
      confidence_progression: confidence_progression,
      logical_analysis: logical_analysis,
      completeness_score: completeness_score,
      timestamp: DateTime.utc_now(),
      metadata: %{
        session_id: Map.get(ui_result, :session_id),
        interaction_type: Map.get(ui_result, :interaction_type),
        user_id: Map.get(ui_result, :user_id)
      }
    }
  end

  @doc """
  Creates reasoning trace from LLM reasoning chain.
  """
  @spec from_llm_reasoning(map()) :: t()
  def from_llm_reasoning(llm_result) do
    id = generate_trace_id("llm")

    steps = extract_llm_steps(llm_result)
    connections = analyze_step_connections(steps)
    confidence_progression = extract_confidence_progression(steps)
    logical_analysis = analyze_logical_validity(steps, connections)
    completeness_score = calculate_completeness(steps, connections)

    %__MODULE__{
      id: id,
      source_system: "llm_engine",
      steps: steps,
      connections: connections,
      confidence_progression: confidence_progression,
      logical_analysis: logical_analysis,
      completeness_score: completeness_score,
      timestamp: DateTime.utc_now(),
      metadata: %{
        model: Map.get(llm_result, :model),
        prompt_tokens: Map.get(llm_result, :prompt_tokens),
        completion_tokens: Map.get(llm_result, :completion_tokens),
        reasoning_depth: Map.get(llm_result, :reasoning_steps, []) |> Enum.count()
      }
    }
  end

  # ============================================================================
  # AGGREGATION API
  # ============================================================================

  @doc """
  Merges multiple reasoning traces into combined meta-trace.
  """
  @spec merge_traces([t()]) :: t()
  def merge_traces(traces) when is_list(traces) do
    id = generate_trace_id("merged")

    # Combine all steps with source labeling
    combined_steps =
      traces
      |> Enum.with_index()
      |> Enum.flat_map(fn {trace, index} ->
        label_steps_with_source(trace.steps, trace.source_system, index)
      end)

    # Merge connections
    combined_connections =
      traces
      |> Enum.flat_map(&(&1.connections || []))
      |> create_cross_trace_connections(combined_steps)

    # Combine confidence progressions
    combined_confidence =
      traces
      |> Enum.map(&(&1.confidence_progression || []))
      |> List.flatten()

    # Merge logical analyses
    merged_logical_analysis = merge_logical_analyses(Enum.map(traces, & &1.logical_analysis))

    # Calculate combined completeness
    completeness_score = calculate_merged_completeness(traces)

    %__MODULE__{
      id: id,
      source_system: "merged_reasoning",
      steps: combined_steps,
      connections: combined_connections,
      confidence_progression: combined_confidence,
      logical_analysis: merged_logical_analysis,
      completeness_score: completeness_score,
      timestamp: DateTime.utc_now(),
      metadata: %{
        source_traces: Enum.map(traces, & &1.id),
        source_systems: Enum.map(traces, & &1.source_system) |> Enum.uniq(),
        merge_timestamp: DateTime.utc_now()
      }
    }
  end

  # ============================================================================
  # ANALYSIS API
  # ============================================================================

  @doc """
  Checks if reasoning trace has logical gaps.
  """
  @spec has_logical_gaps?(t()) :: boolean()
  def has_logical_gaps?(%__MODULE__{logical_analysis: nil}), do: true

  def has_logical_gaps?(%__MODULE__{logical_analysis: analysis}) do
    Map.get(analysis, :has_gaps, true)
  end

  @doc """
  Checks if reasoning trace is complete.
  """
  @spec is_complete?(t()) :: boolean()
  def is_complete?(%__MODULE__{completeness_score: nil}), do: false

  def is_complete?(%__MODULE__{completeness_score: score}) do
    score >= 0.8
  end

  @doc """
  Identifies logical fallacies in reasoning trace.
  """
  @spec identify_fallacies(t()) :: {:ok, [map()]} | {:error, term()}
  def identify_fallacies(%__MODULE__{} = trace) do
    fallacies = []

    # Check for circular reasoning
    fallacies =
      if has_circular_reasoning?(trace) do
        [
          %{type: :circular_reasoning, severity: :medium, steps: detect_circular_steps(trace)}
          | fallacies
        ]
      else
        fallacies
      end

    # Check for non-sequitur
    fallacies =
      if has_non_sequitur?(trace) do
        [
          %{type: :non_sequitur, severity: :high, connections: detect_invalid_connections(trace)}
          | fallacies
        ]
      else
        fallacies
      end

    # Check for hasty generalization
    fallacies =
      if has_hasty_generalization?(trace) do
        [
          %{type: :hasty_generalization, severity: :medium, steps: detect_hasty_steps(trace)}
          | fallacies
        ]
      else
        fallacies
      end

    # Check for false dichotomy
    fallacies =
      if has_false_dichotomy?(trace) do
        [
          %{type: :false_dichotomy, severity: :low, steps: detect_dichotomy_steps(trace)}
          | fallacies
        ]
      else
        fallacies
      end

    {:ok, fallacies}
  end

  @doc """
  Validates logical consistency of reasoning chain.
  """
  @spec validate_consistency(t()) :: {:ok, map()} | {:error, term()}
  def validate_consistency(%__MODULE__{} = trace) do
    _validation_result = %{
      is_consistent: true,
      consistency_score: 1.0,
      violations: [],
      recommendations: []
    }

    # Check step-by-step logical flow
    {is_consistent, violations} = check_step_consistency(trace.steps, trace.connections)

    # Calculate consistency score
    consistency_score = calculate_consistency_score(trace.steps, violations)

    # Generate recommendations
    recommendations = generate_consistency_recommendations(violations)

    result = %{
      is_consistent: is_consistent,
      consistency_score: consistency_score,
      violations: violations,
      recommendations: recommendations
    }

    {:ok, result}
  end

  # ============================================================================
  # SERIALIZATION API
  # ============================================================================

  @doc """
  Converts reasoning trace to map for serialization.
  """
  @spec to_map(t()) :: map()
  def to_map(%__MODULE__{} = trace) do
    %{
      id: trace.id,
      source_system: trace.source_system,
      steps: trace.steps,
      connections: trace.connections,
      confidence_progression: trace.confidence_progression,
      logical_analysis: trace.logical_analysis,
      completeness_score: trace.completeness_score,
      timestamp: DateTime.to_iso8601(trace.timestamp),
      metadata: trace.metadata
    }
  end

  @doc """
  Creates reasoning trace from map.
  """
  @spec from_map(map()) :: t()
  def from_map(map) do
    {:ok, timestamp} = DateTime.from_iso8601(map["timestamp"])

    %__MODULE__{
      id: map["id"],
      source_system: map["source_system"],
      steps: map["steps"],
      connections: map["connections"],
      confidence_progression: map["confidence_progression"],
      logical_analysis: map["logical_analysis"],
      completeness_score: map["completeness_score"],
      timestamp: timestamp,
      metadata: map["metadata"]
    }
  end

  # ============================================================================
  # PRIVATE HELPER FUNCTIONS
  # ============================================================================

  defp generate_trace_id(prefix) do
    timestamp = System.system_time(:microsecond)
    random = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
    "rt_#{prefix}_#{timestamp}_#{random}"
  end

  # Step extraction for different systems
  defp extract_trinity_steps(result) do
    base_steps = [
      %{
        id: "step_kuzu",
        type: :graph_query,
        content: "Execute KuzuDB graph query",
        evidence_refs: ["kuzu_result"],
        confidence: if(Map.get(result, :kuzu_result), do: 0.9, else: 0.1),
        logical_form: "∃x: GraphQuery(x) ∧ Result(x)",
        timestamp: DateTime.utc_now()
      },
      %{
        id: "step_prolog",
        type: :logical_inference,
        content: "Apply Prolog logical rules",
        evidence_refs: ["prolog_result"],
        confidence: if(Map.get(result, :prolog_consistent, false), do: 0.85, else: 0.3),
        logical_form: "∀r: Rule(r) → Infer(r)",
        timestamp: DateTime.utc_now()
      }
    ]

    # Add Lean4 step if used
    if Map.get(result, :lean4_used, false) do
      lean4_step = %{
        id: "step_lean4",
        type: :formal_proof,
        content: "Lean4 formal verification",
        evidence_refs: ["lean4_result"],
        confidence: if(Map.get(result, :lean4_proof_valid, false), do: 0.95, else: 0.2),
        logical_form: "Proof(P) ∧ Valid(P) → Certain(P)",
        timestamp: DateTime.utc_now()
      }

      base_steps ++ [lean4_step]
    else
      base_steps
    end
  end

  defp extract_autoevolve_steps(result) do
    [
      %{
        id: "step_issue_analysis",
        type: :problem_analysis,
        content: "Analyze issue requirements and scope",
        evidence_refs: ["issue_analysis"],
        confidence: 0.8,
        logical_form: "Issue(I) ∧ Requirements(R) → Analysis(A)",
        timestamp: DateTime.utc_now()
      },
      %{
        id: "step_scoring",
        type: :decision_scoring,
        content: "Score issue using 5-factor model",
        evidence_refs: ["scoring_result"],
        confidence: Map.get(result, :score, 0.5),
        logical_form: "Factors(F) ∧ Weights(W) → Score(S)",
        timestamp: DateTime.utc_now()
      },
      %{
        id: "step_implementation",
        type: :code_generation,
        content: "Implement solution autonomously",
        evidence_refs: ["implementation_result"],
        confidence: if(Map.get(result, :implementation_successful, false), do: 0.9, else: 0.2),
        logical_form: "Plan(P) ∧ Execute(E) → Solution(S)",
        timestamp: DateTime.utc_now()
      },
      %{
        id: "step_testing",
        type: :quality_verification,
        content: "Run tests and quality gates",
        evidence_refs: ["test_results"],
        confidence: if(Map.get(result, :tests_failed, false), do: 0.1, else: 0.9),
        logical_form: "Tests(T) ∧ Gates(G) → Quality(Q)",
        timestamp: DateTime.utc_now()
      }
    ]
  end

  defp extract_osint_steps(result) do
    sources = Map.get(result, :intelligence_sources, [])

    base_steps = [
      %{
        id: "step_source_identification",
        type: :source_discovery,
        content: "Identify relevant intelligence sources",
        evidence_refs: ["source_list"],
        confidence: 0.7,
        logical_form: "Target(T) → Sources(S)",
        timestamp: DateTime.utc_now()
      }
    ]

    # Add steps for each intelligence source
    source_steps =
      sources
      |> Enum.with_index()
      |> Enum.map(fn {source, index} ->
        %{
          id: "step_source_#{index}",
          type: :intelligence_gathering,
          content: "Gather intelligence from #{Map.get(source, :engine, "unknown")}",
          evidence_refs: ["source_#{index}_result"],
          confidence: Map.get(source, :confidence, 0.5),
          logical_form: "Source(S) ∧ Query(Q) → Intelligence(I)",
          timestamp: DateTime.utc_now()
        }
      end)

    assessment_step = %{
      id: "step_assessment",
      type: :intelligence_assessment,
      content: "Assess and correlate intelligence findings",
      evidence_refs: ["assessment_result"],
      confidence: Map.get(result, :assessment_confidence, 0.6),
      logical_form: "∀i: Intelligence(i) → Assessment(A)",
      timestamp: DateTime.utc_now()
    }

    base_steps ++ source_steps ++ [assessment_step]
  end

  defp extract_ui_steps(result) do
    [
      %{
        id: "step_context_analysis",
        type: :context_understanding,
        content: "Analyze user interaction context",
        evidence_refs: ["context_analysis"],
        confidence: 0.8,
        logical_form: "Context(C) ∧ User(U) → Understanding(Un)",
        timestamp: DateTime.utc_now()
      },
      %{
        id: "step_intent_recognition",
        type: :intent_analysis,
        content: "Recognize user intent from interaction",
        evidence_refs: ["intent_analysis"],
        confidence: Map.get(result, :intent_confidence, 0.6),
        logical_form: "Interaction(I) ∧ Pattern(P) → Intent(In)",
        timestamp: DateTime.utc_now()
      },
      %{
        id: "step_decision_formation",
        type: :decision_synthesis,
        content: "Form decision based on context and intent",
        evidence_refs: ["decision_rationale"],
        confidence: Map.get(result, :decision_confidence, 0.7),
        logical_form: "Context(C) ∧ Intent(I) → Decision(D)",
        timestamp: DateTime.utc_now()
      }
    ]
  end

  defp extract_llm_steps(result) do
    reasoning_steps = Map.get(result, :reasoning_steps, [])

    case reasoning_steps do
      [] ->
        [
          %{
            id: "step_llm_inference",
            type: :llm_reasoning,
            content: "LLM reasoning process (details not available)",
            evidence_refs: ["llm_output"],
            confidence: Map.get(result, :confidence, 0.5),
            logical_form: "Prompt(P) ∧ Model(M) → Response(R)",
            timestamp: DateTime.utc_now()
          }
        ]

      [_ | _] ->
        reasoning_steps
        |> Enum.with_index()
        |> Enum.map(fn {step, index} ->
          %{
            id: "step_llm_#{index}",
            type: :llm_reasoning_step,
            content: step,
            evidence_refs: ["reasoning_step_#{index}"],
            confidence: Map.get(result, :step_confidences, []) |> Enum.at(index, 0.6),
            logical_form: "Step(S#{index}) ∧ Previous(S#{index - 1}) → Next(S#{index + 1})",
            timestamp: DateTime.utc_now()
          }
        end)
    end
  end

  defp analyze_step_connections(steps) do
    steps
    |> Enum.with_index()
    |> Enum.flat_map(fn {step, index} ->
      next_steps = Enum.drop(steps, index + 1)

      Enum.map(next_steps, fn next_step ->
        %{
          from_step: step.id,
          to_step: next_step.id,
          connection_type: infer_connection_type(step, next_step),
          strength: calculate_connection_strength(step, next_step),
          validity: validate_connection(step, next_step)
        }
      end)
    end)
  end

  defp infer_connection_type(from_step, to_step) do
    Map.get(@connection_type_map, {from_step.type, to_step.type}, :sequential)
  end

  defp calculate_connection_strength(from_step, to_step) do
    # Simple heuristic based on confidence difference and logical flow
    confidence_factor = 1.0 - abs(from_step.confidence - to_step.confidence)
    logical_factor = if validate_connection(from_step, to_step), do: 1.0, else: 0.5

    (confidence_factor + logical_factor) / 2.0
  end

  defp validate_connection(from_step, to_step) do
    # Basic validation - check if evidence from first step is used in second
    from_evidence = from_step.evidence_refs || []
    to_evidence = to_step.evidence_refs || []

    # Check if there's evidence overlap or logical progression
    evidence_overlap = not MapSet.disjoint?(MapSet.new(from_evidence), MapSet.new(to_evidence))
    logical_progression = from_step.confidence <= to_step.confidence + 0.2

    evidence_overlap or logical_progression
  end

  defp extract_confidence_progression(steps) do
    Enum.map(steps, & &1.confidence)
  end

  defp analyze_logical_validity(steps, connections) do
    %{
      has_gaps: detect_logical_gaps(steps, connections),
      fallacies: detect_fallacies_simple(steps),
      consistency_score: calculate_simple_consistency(steps, connections),
      evidence_support: analyze_evidence_support(steps)
    }
  end

  defp detect_logical_gaps(steps, connections) do
    # Check if all steps are connected
    step_ids = MapSet.new(Enum.map(steps, & &1.id))

    connected_steps =
      connections
      |> Enum.flat_map(fn conn -> [conn.from_step, conn.to_step] end)
      |> MapSet.new()

    not MapSet.subset?(step_ids, connected_steps)
  end

  defp detect_fallacies_simple(steps) do
    # Simple fallacy detection
    fallacies = []

    # Check for confidence jumps (possible hasty generalization)
    confidence_jumps =
      steps
      |> Enum.chunk_every(2, 1, :discard)
      |> Enum.any?(fn [step1, step2] ->
        step2.confidence - step1.confidence > 0.5
      end)

    if confidence_jumps do
      ["hasty_generalization" | fallacies]
    else
      fallacies
    end
  end

  defp calculate_simple_consistency(steps, connections) do
    case steps do
      [] ->
        0.0

      [_ | _] ->
        valid_connections = Enum.count(connections, & &1.validity)
        total_connections = Enum.count(connections)

        if total_connections == 0 do
          1.0
        else
          valid_connections / total_connections
        end
    end
  end

  defp analyze_evidence_support(steps) do
    %{
      steps_with_evidence:
        Enum.count(steps, fn step ->
          not Enum.empty?(step.evidence_refs || [])
        end),
      total_steps: Enum.count(steps),
      average_evidence_per_step: calculate_average_evidence(steps)
    }
  end

  defp calculate_average_evidence(steps) do
    case steps do
      [] ->
        0.0

      [_ | _] ->
        total_evidence =
          steps
          |> Enum.map(&Enum.count(&1.evidence_refs || []))
          |> Enum.sum()

        step_count = Enum.count(steps)
        total_evidence / step_count
    end
  end

  defp calculate_completeness(steps, connections) do
    case steps do
      [] ->
        0.0

      [_ | _] ->
        step_count = Enum.count(steps)

        factors = [
          # Normalized step count (5 steps = perfect)
          step_count / 5.0,
          calculate_simple_consistency(steps, connections),
          calculate_evidence_completeness(steps),
          calculate_logical_flow_completeness(connections)
        ]

        # Average of factors, capped at 1.0
        factor_count = Enum.count(factors)

        factors
        |> Enum.sum()
        |> Kernel./(factor_count)
        |> min(1.0)
    end
  end

  defp calculate_evidence_completeness(steps) do
    steps_with_evidence =
      Enum.count(steps, fn step ->
        case step.evidence_refs || [] do
          [] -> false
          [_ | _] -> true
        end
      end)

    case steps do
      [] ->
        0.0

      [_ | _] ->
        step_count = Enum.count(steps)
        steps_with_evidence / step_count
    end
  end

  defp calculate_logical_flow_completeness(connections) do
    case connections do
      [] ->
        0.0

      [_ | _] ->
        valid_connections = Enum.count(connections, & &1.validity)
        connection_count = Enum.count(connections)
        valid_connections / connection_count
    end
  end

  # Advanced fallacy detection functions
  defp has_circular_reasoning?(%{steps: steps, connections: connections}) do
    # Build adjacency list from connections
    adjacency =
      Enum.reduce(connections, %{}, fn conn, acc ->
        Map.update(acc, conn.from_step, [conn.to_step], &[conn.to_step | &1])
      end)

    # Check for cycles using DFS
    step_ids = Enum.map(steps, & &1.id)
    Enum.any?(step_ids, &has_cycle_from(&1, adjacency, [], []))
  end

  defp has_cycle_from(current, adjacency, visited, path) do
    cond do
      # Found cycle
      current in path ->
        true

      # Already explored
      current in visited ->
        false

      true ->
        new_path = [current | path]
        new_visited = [current | visited]

        children = Map.get(adjacency, current, [])
        Enum.any?(children, &has_cycle_from(&1, adjacency, new_visited, new_path))
    end
  end

  defp has_non_sequitur?(%{connections: connections}) do
    Enum.any?(connections, fn conn ->
      not conn.validity and conn.strength < 0.3
    end)
  end

  defp has_hasty_generalization?(%{steps: steps}) do
    Enum.any?(steps, fn step ->
      step.type in [:decision_synthesis, :intelligence_assessment] and
        step.confidence > 0.8 and
        Enum.count(step.evidence_refs || []) < 2
    end)
  end

  defp has_false_dichotomy?(%{steps: steps}) do
    Enum.any?(steps, fn step ->
      String.contains?(String.downcase(step.content), ["either", "or", "only two"]) and
        not String.contains?(String.downcase(step.content), ["alternative", "option"])
    end)
  end

  defp detect_circular_steps(%{steps: steps, connections: connections}) do
    adjacency = build_adjacency_map(connections)

    steps
    |> Enum.filter(fn step ->
      has_cycle_from(step.id, adjacency, [], [])
    end)
    |> Enum.map(& &1.id)
  end

  defp detect_invalid_connections(%{connections: connections}) do
    Enum.filter(connections, &(not &1.validity))
  end

  defp detect_hasty_steps(%{steps: steps}) do
    Enum.filter(steps, fn step ->
      step.confidence > 0.8 and Enum.count(step.evidence_refs || []) < 2
    end)
    |> Enum.map(& &1.id)
  end

  defp detect_dichotomy_steps(%{steps: steps}) do
    Enum.filter(steps, fn step ->
      content_lower = String.downcase(step.content)
      String.contains?(content_lower, ["either", "or", "only two"])
    end)
    |> Enum.map(& &1.id)
  end

  defp build_adjacency_map(connections) do
    Enum.reduce(connections, %{}, fn conn, acc ->
      Map.update(acc, conn.from_step, [conn.to_step], &[conn.to_step | &1])
    end)
  end

  # Consistency validation functions
  defp check_step_consistency(steps, connections) do
    violations = []

    # Check for confidence inconsistencies
    confidence_violations = detect_confidence_violations(steps, connections)
    violations = violations ++ confidence_violations

    # Check for logical inconsistencies
    logical_violations = detect_logical_violations(steps, connections)
    violations = violations ++ logical_violations

    # Check for evidence inconsistencies
    evidence_violations = detect_evidence_violations(steps)
    violations = violations ++ evidence_violations

    is_consistent = Enum.empty?(violations)
    {is_consistent, violations}
  end

  defp detect_confidence_violations(steps, connections) do
    connections
    |> Enum.filter(fn conn ->
      from_step = Enum.find(steps, &(&1.id == conn.from_step))
      to_step = Enum.find(steps, &(&1.id == conn.to_step))

      # Large confidence jump
      from_step && to_step &&
        to_step.confidence - from_step.confidence > 0.4
    end)
    |> Enum.map(fn conn ->
      %{type: :confidence_jump, connection: conn}
    end)
  end

  defp detect_logical_violations(_steps, connections) do
    connections
    |> Enum.filter(&(not &1.validity))
    |> Enum.map(fn conn ->
      %{type: :invalid_logical_connection, connection: conn}
    end)
  end

  defp detect_evidence_violations(steps) do
    steps
    |> Enum.filter(fn step ->
      step.confidence > 0.7 and Enum.empty?(step.evidence_refs || [])
    end)
    |> Enum.map(fn step ->
      %{type: :high_confidence_no_evidence, step: step.id}
    end)
  end

  defp calculate_consistency_score(steps, violations) do
    case steps do
      [] ->
        1.0

      [_ | _] ->
        violation_penalty = Enum.count(violations) * 0.1
        max(0.0, 1.0 - violation_penalty)
    end
  end

  defp generate_consistency_recommendations(violations) do
    violations
    |> Enum.group_by(& &1.type)
    |> Enum.map(fn {type, type_violations} ->
      violation_count = Enum.count(type_violations)

      case type do
        :confidence_jump ->
          "Consider adding intermediate reasoning steps to justify confidence increases"

        :invalid_logical_connection ->
          "Review logical connections - #{violation_count} invalid connections found"

        :high_confidence_no_evidence ->
          "Provide evidence for high-confidence claims in #{violation_count} steps"
      end
    end)
  end

  # Merge operations for trace aggregation
  defp label_steps_with_source(steps, source_system, index) do
    Enum.map(steps, fn step ->
      Map.put(step, :id, "#{source_system}_#{index}_#{step.id}")
    end)
  end

  defp create_cross_trace_connections(combined_connections, combined_steps) do
    # Add connections between final step of one trace and first step of next trace
    step_groups =
      combined_steps
      |> Enum.group_by(fn step ->
        step.id |> String.split("_") |> hd()
      end)

    cross_connections =
      step_groups
      |> Map.keys()
      |> Enum.chunk_every(2, 1, :discard)
      |> Enum.filter(fn [group1, group2] ->
        # Check both groups have valid steps
        group1_steps = Map.get(step_groups, group1, [])
        group2_steps = Map.get(step_groups, group2, [])
        group1_steps != [] and group2_steps != []
      end)
      |> Enum.map(fn [group1, group2] ->
        # Safe access with verified non-empty lists
        group1_steps = Map.get(step_groups, group1, [])
        group2_steps = Map.get(step_groups, group2, [])

        last_step = List.last(group1_steps)
        first_step = hd(group2_steps)

        %{
          from_step: last_step.id,
          to_step: first_step.id,
          connection_type: :cross_trace,
          strength: 0.5,
          validity: true
        }
      end)

    combined_connections ++ cross_connections
  end

  defp merge_logical_analyses(analyses) do
    analyses = Enum.reject(analyses, &is_nil/1)

    case analyses do
      [] ->
        %{}

      [_ | _] ->
        scores = Enum.map(analyses, &Map.get(&1, :consistency_score, 0.0))
        analysis_count = Enum.count(analyses)
        avg_consistency = Enum.sum(scores) / analysis_count

        %{
          has_gaps: Enum.any?(analyses, &Map.get(&1, :has_gaps, false)),
          fallacies: analyses |> Enum.flat_map(&Map.get(&1, :fallacies, [])) |> Enum.uniq(),
          consistency_score: avg_consistency,
          evidence_support: merge_evidence_support(analyses)
        }
    end
  end

  defp merge_evidence_support(analyses) do
    evidence_supports = Enum.map(analyses, &Map.get(&1, :evidence_support, %{}))

    total_steps = evidence_supports |> Enum.map(&Map.get(&1, :total_steps, 0)) |> Enum.sum()

    steps_with_evidence =
      evidence_supports |> Enum.map(&Map.get(&1, :steps_with_evidence, 0)) |> Enum.sum()

    %{
      steps_with_evidence: steps_with_evidence,
      total_steps: total_steps,
      average_evidence_per_step:
        if(total_steps > 0, do: steps_with_evidence / total_steps, else: 0.0)
    }
  end

  defp calculate_merged_completeness(traces) do
    scores = Enum.map(traces, &(&1.completeness_score || 0.0))

    case scores do
      [] ->
        0.0

      [_ | _] ->
        score_count = Enum.count(scores)
        Enum.sum(scores) / score_count
    end
  end
end
