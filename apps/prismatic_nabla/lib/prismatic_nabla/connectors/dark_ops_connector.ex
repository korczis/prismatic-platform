defmodule PrismaticNabla.Connectors.DarkOpsConnector do
  @moduledoc """
  Dark Ops Connector - Bridges NABLA levels with structural crisis detection.

  This connector integrates critical NABLA levels (L4, L7, L10, L11) with the
  Dark Ops operational mode for detecting ∇∞ (nabla-infinity) states where
  conventional optimization fails.

  ## Key Levels for Dark Ops

  | Level | Name | Dark Ops Role |
  |-------|------|---------------|
  | L4 | Contradiction Detection | Identifies structural contradictions |
  | L7 | Paradox Mapping | Maps unresolvable paradoxes |
  | L10 | Belief Decomposition | Crisis handling and reconstruction |
  | L11 | Pattern Recognition | Detects crisis patterns |
  | L∞ | Recursive Convergence | Determines attractor class |

  ## ∇∞ Detection

  The system enters ∇∞ state when:
  - Attractor class is :chaotic or :critical
  - Contradiction density exceeds threshold
  - Pattern recognition detects crisis signatures
  - Paradox count indicates structural instability

  ## Usage

      # Analyze input for Dark Ops indicators
      {:ok, analysis} = DarkOpsConnector.analyze(input, context)

      # Check if Dark Ops mode should activate
      {:activate, :critical} = DarkOpsConnector.should_activate?(analysis)

      # Get intervention recommendations
      {:ok, recommendations} = DarkOpsConnector.recommend_interventions(analysis)

  """

  alias PrismaticNabla.Core.{ConvergenceDetector, LevelCoordinator}
  alias PrismaticNabla.GraphEvidence

  require Logger

  # ===========================================================================
  # Types
  # ===========================================================================

  @type attractor_class :: :stable | :chaotic | :critical | :unknown

  @type dark_ops_analysis :: %{
          attractor_class: attractor_class(),
          nabla_infinity_detected: boolean(),
          contradiction_density: float(),
          paradox_count: non_neg_integer(),
          crisis_patterns: [crisis_pattern()],
          decision_topology: decision_topology(),
          confidence: float(),
          level_outputs: map(),
          recommendations: [intervention()]
        }

  @type crisis_pattern :: %{
          type: atom(),
          severity: :low | :medium | :high | :critical,
          description: String.t(),
          entities: [String.t()],
          confidence: float()
        }

  @type decision_topology :: %{
          centrality_nodes: [String.t()],
          cycles: [[String.t()]],
          contradictions: [map()],
          authority_concentration: float()
        }

  @type intervention :: %{
          type: atom(),
          priority: :immediate | :short_term | :long_term,
          description: String.t(),
          risk_level: :low | :medium | :high,
          contraindicated: boolean()
        }

  @type activation_decision ::
          {:activate, attractor_class()} | {:monitor, attractor_class()} | :stable

  # ===========================================================================
  # Constants
  # ===========================================================================

  @contradiction_threshold 0.3
  @paradox_threshold 5
  @critical_confidence_threshold 0.7

  @critical_levels [4, 7, 10, 11, :infinity]

  # ===========================================================================
  # Public API
  # ===========================================================================

  @doc """
  Performs comprehensive Dark Ops analysis on input.

  Processes input through critical NABLA levels and aggregates results
  for ∇∞ detection and intervention recommendation.

  ## Options

  - `:depth` - Maximum NABLA level depth (default: :infinity)
  - `:timeout` - Processing timeout in ms (default: 60_000)
  - `:include_topology` - Include decision topology analysis (default: true)
  - `:graph_adapter` - KuzuDB adapter for graph analysis (optional)

  ## Returns

  Complete Dark Ops analysis with attractor class, crisis patterns,
  and intervention recommendations.
  """
  @spec analyze(term(), map(), keyword()) :: {:ok, dark_ops_analysis()} | {:error, term()}
  def analyze(input, context \\ %{}, opts \\ []) do
    depth = Keyword.get(opts, :depth, :infinity)
    include_topology = Keyword.get(opts, :include_topology, true)
    graph_adapter = Keyword.get(opts, :graph_adapter)

    with {:ok, pipeline_result} <- process_critical_levels(input, context, depth),
         {:ok, convergence} <- analyze_convergence(pipeline_result),
         {:ok, level_analysis} <- analyze_critical_levels(pipeline_result),
         {:ok, topology} <-
           maybe_analyze_topology(graph_adapter, level_analysis, include_topology) do
      analysis = build_analysis(convergence, level_analysis, topology)
      {:ok, analysis}
    end
  end

  @doc """
  Determines if Dark Ops mode should be activated based on analysis.

  Returns:
  - `{:activate, :critical}` - Immediate Dark Ops activation required
  - `{:activate, :chaotic}` - Dark Ops activation recommended
  - `{:monitor, class}` - Continue monitoring, approaching threshold
  - `:stable` - System stable, no action needed
  """
  @spec should_activate?(dark_ops_analysis()) :: activation_decision()
  def should_activate?(%{attractor_class: :critical, confidence: conf})
      when conf >= @critical_confidence_threshold do
    {:activate, :critical}
  end

  def should_activate?(%{attractor_class: :chaotic, nabla_infinity_detected: true}) do
    {:activate, :chaotic}
  end

  def should_activate?(%{
        attractor_class: class,
        contradiction_density: density,
        paradox_count: paradoxes
      })
      when density > @contradiction_threshold or paradoxes > @paradox_threshold do
    {:monitor, class}
  end

  def should_activate?(%{attractor_class: class}) when class in [:chaotic, :critical] do
    {:monitor, class}
  end

  def should_activate?(_analysis), do: :stable

  @doc """
  Generates intervention recommendations based on analysis.

  Recommendations are prioritized by impact and safety, with
  contraindicated actions clearly marked.
  """
  @spec recommend_interventions(dark_ops_analysis()) :: {:ok, [intervention()]}
  def recommend_interventions(analysis) do
    interventions =
      []
      |> add_structural_interventions(analysis)
      |> add_communication_interventions(analysis)
      |> add_contraindicated_actions(analysis)
      |> prioritize_interventions()

    {:ok, interventions}
  end

  @doc """
  Extracts L4 Contradiction Detection output from analysis.
  """
  @spec get_contradictions(dark_ops_analysis()) :: [map()]
  def get_contradictions(%{level_outputs: outputs}) do
    case Map.get(outputs, 4) do
      %{contradictions: contradictions} -> contradictions
      _ -> []
    end
  end

  @doc """
  Extracts L7 Paradox Mapping output from analysis.
  """
  @spec get_paradoxes(dark_ops_analysis()) :: [map()]
  def get_paradoxes(%{level_outputs: outputs}) do
    case Map.get(outputs, 7) do
      %{paradoxes: paradoxes} -> paradoxes
      _ -> []
    end
  end

  @doc """
  Extracts L10 Belief Decomposition output from analysis.
  """
  @spec get_belief_decomposition(dark_ops_analysis()) :: map()
  def get_belief_decomposition(%{level_outputs: outputs}) do
    Map.get(outputs, 10, %{})
  end

  @doc """
  Extracts L11 Pattern Recognition output from analysis.
  """
  @spec get_patterns(dark_ops_analysis()) :: [map()]
  def get_patterns(%{level_outputs: outputs}) do
    case Map.get(outputs, 11) do
      %{patterns: patterns} -> patterns
      _ -> []
    end
  end

  @doc """
  Connects to a specific NABLA level for targeted analysis.

  This is used for focused Dark Ops queries on specific levels
  without running the full pipeline.
  """
  @spec connect_level(non_neg_integer() | :infinity, term(), map()) ::
          {:ok, map()} | {:error, term()}
  def connect_level(level, input, context \\ %{})

  def connect_level(level, input, context) when level in @critical_levels do
    LevelCoordinator.process_level(level, input, context: context)
  end

  def connect_level(level, _input, _context) do
    {:error, {:invalid_dark_ops_level, level, @critical_levels}}
  end

  # ===========================================================================
  # Private - Pipeline Processing
  # ===========================================================================

  defp process_critical_levels(input, context, depth) do
    opts = [
      max_level: depth,
      context: Map.put(context, :mode, :dark_ops)
    ]

    case LevelCoordinator.process_pipeline(input, opts) do
      {:ok, result} -> {:ok, result}
      {:error, reason} -> {:error, {:pipeline_failed, reason}}
    end
  rescue
    e -> {:error, {:pipeline_exception, e}}
  end

  defp analyze_convergence(pipeline_result) do
    epistemic_state = Map.get(pipeline_result, :epistemic_state)
    level_results = Map.get(pipeline_result, :level_results, %{})

    detector = ConvergenceDetector.new(%{threshold: 0.85})
    ConvergenceDetector.analyze(detector, epistemic_state, level_results)
  rescue
    _ -> {:ok, default_convergence()}
  end

  defp default_convergence do
    %{
      converged: false,
      confidence: 0.5,
      attractor_class: :unknown,
      stability_score: 0.5,
      consistency_score: 0.5,
      iterations_to_converge: nil,
      metrics: %{}
    }
  end

  defp analyze_critical_levels(pipeline_result) do
    level_results = Map.get(pipeline_result, :level_results, %{})

    analysis = %{
      contradictions: extract_level_data(level_results, 4, :contradictions, []),
      contradiction_count: extract_level_data(level_results, 4, :contradiction_count, 0),
      consistency_score: extract_level_data(level_results, 4, :consistency_score, 1.0),
      paradoxes: extract_level_data(level_results, 7, :paradoxes, []),
      paradox_count: extract_level_data(level_results, 7, :paradox_count, 0),
      decomposition: extract_level_data(level_results, 10, :decomposition, %{}),
      crisis_detected: extract_level_data(level_results, 10, :crisis_detected, false),
      patterns: extract_level_data(level_results, 11, :patterns, []),
      crisis_patterns: extract_crisis_patterns(level_results),
      level_outputs: extract_all_outputs(level_results)
    }

    {:ok, analysis}
  end

  defp extract_level_data(level_results, level, key, default) do
    case Map.get(level_results, level) do
      %{output: output} when is_map(output) -> Map.get(output, key, default)
      _ -> default
    end
  end

  defp extract_all_outputs(level_results) do
    Map.new(level_results, fn {level, result} ->
      {level, Map.get(result, :output, %{})}
    end)
  end

  defp extract_crisis_patterns(level_results) do
    patterns = extract_level_data(level_results, 11, :patterns, [])

    patterns
    |> Enum.filter(&is_crisis_pattern?/1)
    |> Enum.map(&normalize_crisis_pattern/1)
  end

  defp is_crisis_pattern?(pattern) do
    Map.get(pattern, :type) in [:crisis, :instability, :fragmentation, :conflict] or
      Map.get(pattern, :severity) in [:high, :critical]
  end

  defp normalize_crisis_pattern(pattern) do
    %{
      type: Map.get(pattern, :type, :unknown),
      severity: Map.get(pattern, :severity, :medium),
      description: Map.get(pattern, :description, ""),
      entities: Map.get(pattern, :entities, []),
      confidence: Map.get(pattern, :confidence, 0.5)
    }
  end

  # ===========================================================================
  # Private - Topology Analysis
  # ===========================================================================

  defp maybe_analyze_topology(nil, _level_analysis, _include) do
    {:ok, default_topology()}
  end

  defp maybe_analyze_topology(_adapter, _level_analysis, false) do
    {:ok, default_topology()}
  end

  defp maybe_analyze_topology(adapter, level_analysis, true) do
    entities = extract_entities_from_analysis(level_analysis)

    with {:ok, centrality} <- analyze_centrality(adapter, entities),
         {:ok, cycles} <- detect_cycles(adapter, entities),
         {:ok, contradictions} <- detect_graph_contradictions(adapter, entities) do
      topology = %{
        centrality_nodes: centrality,
        cycles: cycles,
        contradictions: contradictions,
        authority_concentration: calculate_authority_concentration(centrality)
      }

      {:ok, topology}
    else
      _ -> {:ok, default_topology()}
    end
  end

  defp default_topology do
    %{
      centrality_nodes: [],
      cycles: [],
      contradictions: [],
      authority_concentration: 0.0
    }
  end

  defp extract_entities_from_analysis(level_analysis) do
    contradictions = Map.get(level_analysis, :contradictions, [])
    patterns = Map.get(level_analysis, :patterns, [])

    entities_from_contradictions =
      Enum.flat_map(contradictions, fn c ->
        [Map.get(c, :subject), Map.get(c, :belief_a_id), Map.get(c, :belief_b_id)]
      end)

    entities_from_patterns =
      Enum.flat_map(patterns, fn p ->
        Map.get(p, :entities, [])
      end)

    (entities_from_contradictions ++ entities_from_patterns)
    |> Enum.filter(&is_binary/1)
    |> Enum.uniq()
  end

  defp analyze_centrality(adapter, entities) do
    case GraphEvidence.query_structural_evidence(adapter, "dark_ops:#{Enum.join(entities, "_")}",
           include_centrality: true
         ) do
      {:ok, evidence} ->
        centrality_nodes =
          evidence
          |> Enum.filter(&(Map.get(&1, :type) == :centrality_indicator))
          |> Enum.map(&Map.get(&1, :entities, []))
          |> List.flatten()
          |> Enum.uniq()

        {:ok, centrality_nodes}

      _ ->
        {:ok, []}
    end
  end

  defp detect_cycles(adapter, entities) do
    hypothesis_id = "cycle_check:#{Enum.join(entities, "_")}"

    case GraphEvidence.detect_graph_contradictions(adapter, hypothesis_id) do
      {:ok, contradictions} ->
        cycles =
          contradictions
          |> Enum.filter(&(Map.get(&1, :type) == :circular_reference))
          |> Enum.map(&Map.get(&1, :cycle_path, []))

        {:ok, cycles}

      _ ->
        {:ok, []}
    end
  end

  defp detect_graph_contradictions(adapter, entities) do
    hypothesis_id = "contradiction_check:#{Enum.join(entities, "_")}"

    case GraphEvidence.detect_graph_contradictions(adapter, hypothesis_id) do
      {:ok, contradictions} -> {:ok, contradictions}
      _ -> {:ok, []}
    end
  end

  defp calculate_authority_concentration([]), do: 0.0

  defp calculate_authority_concentration(centrality_nodes) do
    # Higher concentration if fewer nodes hold more centrality
    node_count = length(centrality_nodes)

    cond do
      node_count == 0 -> 0.0
      node_count == 1 -> 1.0
      node_count <= 3 -> 0.8
      node_count <= 5 -> 0.5
      true -> 0.3
    end
  end

  # ===========================================================================
  # Private - Analysis Building
  # ===========================================================================

  defp build_analysis(convergence, level_analysis, topology) do
    attractor_class = Map.get(convergence, :attractor_class, :unknown)
    contradiction_density = calculate_contradiction_density(level_analysis)
    paradox_count = Map.get(level_analysis, :paradox_count, 0)

    nabla_infinity = detect_nabla_infinity(attractor_class, contradiction_density, paradox_count)

    confidence = calculate_analysis_confidence(convergence, level_analysis)

    %{
      attractor_class: attractor_class,
      nabla_infinity_detected: nabla_infinity,
      contradiction_density: contradiction_density,
      paradox_count: paradox_count,
      crisis_patterns: Map.get(level_analysis, :crisis_patterns, []),
      decision_topology: topology,
      confidence: confidence,
      level_outputs: Map.get(level_analysis, :level_outputs, %{}),
      recommendations: []
    }
  end

  defp calculate_contradiction_density(level_analysis) do
    count = Map.get(level_analysis, :contradiction_count, 0)
    consistency = Map.get(level_analysis, :consistency_score, 1.0)

    # Higher count and lower consistency = higher density
    density = count * 0.1 * (1.0 - consistency)
    Float.round(min(1.0, density), 4)
  end

  defp detect_nabla_infinity(attractor_class, contradiction_density, paradox_count) do
    attractor_class in [:chaotic, :critical] or
      contradiction_density > @contradiction_threshold or
      paradox_count > @paradox_threshold
  end

  defp calculate_analysis_confidence(convergence, level_analysis) do
    base_confidence = Map.get(convergence, :confidence, 0.5)
    stability = Map.get(convergence, :stability_score, 0.5)
    consistency = Map.get(level_analysis, :consistency_score, 0.5)

    # Weight factors
    combined = base_confidence * 0.4 + stability * 0.3 + consistency * 0.3
    Float.round(combined, 4)
  end

  # ===========================================================================
  # Private - Interventions
  # ===========================================================================

  defp add_structural_interventions(interventions, analysis) do
    cond do
      analysis.attractor_class == :critical ->
        [
          %{
            type: :structural_reform,
            priority: :immediate,
            description:
              "Critical structural instability detected. Immediate structural intervention required.",
            risk_level: :high,
            contraindicated: false
          }
          | interventions
        ]

      analysis.contradiction_density > @contradiction_threshold ->
        [
          %{
            type: :contradiction_resolution,
            priority: :short_term,
            description: "High contradiction density. Address root cause contradictions.",
            risk_level: :medium,
            contraindicated: false
          }
          | interventions
        ]

      true ->
        interventions
    end
  end

  defp add_communication_interventions(interventions, analysis) do
    if analysis.attractor_class in [:chaotic, :critical] do
      [
        %{
          type: :communication_reduction,
          priority: :immediate,
          description:
            "Reduce communication complexity. In ∇∞ states, more explanation increases chaos.",
          risk_level: :low,
          contraindicated: false
        }
        | interventions
      ]
    else
      interventions
    end
  end

  defp add_contraindicated_actions(interventions, analysis) do
    if analysis.nabla_infinity_detected do
      contraindicated = [
        %{
          type: :incremental_optimization,
          priority: :immediate,
          description:
            "CONTRAINDICATED: Standard optimization approaches. They worsen ∇∞ states.",
          risk_level: :high,
          contraindicated: true
        },
        %{
          type: :additional_meetings,
          priority: :immediate,
          description:
            "CONTRAINDICATED: Adding more meetings/communication. Amplifies dysfunction.",
          risk_level: :medium,
          contraindicated: true
        }
      ]

      interventions ++ contraindicated
    else
      interventions
    end
  end

  defp prioritize_interventions(interventions) do
    interventions
    |> Enum.sort_by(fn i ->
      priority_order = %{immediate: 0, short_term: 1, long_term: 2}
      {Map.get(priority_order, i.priority, 3), i.contraindicated}
    end)
  end
end
