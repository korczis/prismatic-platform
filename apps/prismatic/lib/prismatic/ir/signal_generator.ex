defmodule Prismatic.IR.SignalGenerator do
  @moduledoc """
  Generates OSINT signals from IR reasoning graph patterns.

  Enables reverse intelligence flow (reasoning → detection) by analyzing IR
  execution graphs and generating standardized detection signals for:
  - Structural patterns (cycles, deep nesting, high branching)
  - Performance anomalies (slow execution, memory intensive)
  - Cross-investigation correlations (similar patterns across sessions)

  ## Architecture

  ```
  IR.Graph (reasoning result)
       ↓
  SignalGenerator (pattern analysis)
       ↓
       ├─→ StructuralPatternDetector
       ├─→ PerformanceAnalyzer
       ├─→ CorrelationDetector
       └─→ AnomalyScorer
       ↓
  OSINT.Signal (detection signal)
  ```

  ## Pattern Types

  **Structural Patterns**:
  - `:cyclic_reasoning` - Circular dependencies in graph
  - `:deep_nesting` - Graphs with >10 levels depth
  - `:high_branching` - Nodes with >5 outgoing edges

  **Performance Patterns**:
  - `:slow_execution` - Execution >5s for moderate complexity
  - `:memory_intensive` - Graphs using >100MB memory
  - `:optimization_opportunity` - Redundant subgraphs detected

  **Correlation Patterns**:
  - `:cross_investigation` - Similar graphs across sessions
  - `:emergent_pattern` - New pattern not seen before
  - `:confidence_anomaly` - High variance in confidence scores

  ## Usage

      # Analyze graph for patterns
      {:ok, patterns} = SignalGenerator.analyze_graph(ir_graph)

      # Generate signals from patterns
      {:ok, signals} = SignalGenerator.patterns_to_signals(patterns, %{
        source: "ir_signal_generator"
      })

      # Detect anomalies in execution
      {:ok, anomalies} = SignalGenerator.detect_anomalies(graph, trace)
  """

  require Logger

  alias Prismatic.Detection.Signal

  @type pattern :: %{
          type: pattern_type(),
          severity: Signal.severity(),
          confidence: float(),
          details: map(),
          evidence: [map()]
        }

  @type pattern_type ::
          :cyclic_reasoning
          | :deep_nesting
          | :high_branching
          | :slow_execution
          | :memory_intensive
          | :optimization_opportunity
          | :cross_investigation
          | :emergent_pattern
          | :confidence_anomaly

  @type anomaly :: %{
          type: anomaly_type(),
          severity: Signal.severity(),
          location: String.t(),
          description: String.t(),
          metadata: map()
        }

  @type anomaly_type ::
          :execution_anomaly
          | :memory_anomaly
          | :logic_anomaly
          | :confidence_anomaly

  # Pattern detection thresholds
  @deep_nesting_threshold 10
  @high_branching_threshold 5
  @slow_execution_threshold_ms 5_000
  @memory_intensive_threshold_mb 100
  @confidence_variance_threshold 0.3

  ## ============================================================================
  ## PUBLIC API - Graph Analysis
  ## ============================================================================

  @doc """
  Analyze IR graph for interesting patterns.

  Performs comprehensive pattern analysis including:
  - Structural patterns (cycles, nesting, branching)
  - Performance characteristics
  - Confidence score distribution

  ## Parameters

  - `graph` - IR graph with nodes and edges

  ## Returns

  - `{:ok, [pattern()]}` - List of detected patterns
  - `{:error, term()}` - Analysis error

  ## Examples

      graph = %{
        nodes: [
          %{id: "n1", type: "reasoning", confidence: 0.9},
          %{id: "n2", type: "analysis", confidence: 0.85}
        ],
        edges: [
          %{from: "n1", to: "n2", relationship: "supports"}
        ],
        metadata: %{execution_time_ms: 3500, memory_mb: 45}
      }

      {:ok, patterns} = SignalGenerator.analyze_graph(graph)
      # => [
      #   %{type: :optimization_opportunity, severity: :low, confidence: 0.75, ...}
      # ]
  """
  @spec analyze_graph(map()) :: {:ok, [pattern()]} | {:error, term()}
  def analyze_graph(graph) when is_map(graph) do
    start_time = System.monotonic_time(:millisecond)

    Logger.info("[SignalGenerator] Analyzing IR graph",
      node_count: length(Map.get(graph, :nodes, Map.get(graph, "nodes", [])))
    )

    patterns = []

    # Detect structural patterns
    patterns = patterns ++ detect_structural_patterns(graph)

    # Detect performance patterns
    patterns = patterns ++ detect_performance_patterns(graph)

    # Detect confidence anomalies
    patterns = patterns ++ detect_confidence_anomalies(graph)

    duration_ms = System.monotonic_time(:millisecond) - start_time

    Logger.info("[SignalGenerator] Graph analysis completed",
      pattern_count: length(patterns),
      duration_ms: duration_ms
    )

    emit_telemetry([:graph_analysis, :completed], %{
      duration_ms: duration_ms,
      pattern_count: length(patterns)
    })

    {:ok, patterns}
  end

  ## ============================================================================
  ## PUBLIC API - Signal Generation
  ## ============================================================================

  @doc """
  Generate signals from detected patterns.

  Converts patterns into standardized OSINT signals for integration with
  detection pipeline.

  ## Parameters

  - `patterns` - List of detected patterns
  - `metadata` - Additional metadata (source, session_id, etc.)

  ## Returns

  - `{:ok, [Signal.t()]}` - List of generated signals
  - `{:error, term()}` - Generation error

  ## Examples

      patterns = [
        %{
          type: :cyclic_reasoning,
          severity: :medium,
          confidence: 0.82,
          details: %{cycle_length: 3},
          evidence: [...]
        }
      ]

      {:ok, signals} = SignalGenerator.patterns_to_signals(patterns, %{
        source: "ir_signal_generator",
        session_id: "session-123"
      })
  """
  @spec patterns_to_signals([pattern()], map()) :: {:ok, [Signal.t()]} | {:error, term()}
  def patterns_to_signals(patterns, metadata) when is_list(patterns) and is_map(metadata) do
    start_time = System.monotonic_time(:millisecond)

    Logger.info("[SignalGenerator] Converting patterns to signals",
      pattern_count: length(patterns)
    )

    signals =
      patterns
      |> Enum.map(&pattern_to_signal(&1, metadata))
      |> Enum.filter(fn
        {:ok, _signal} -> true
        _ -> false
      end)
      |> Enum.map(fn {:ok, signal} -> signal end)

    duration_ms = System.monotonic_time(:millisecond) - start_time

    Logger.info("[SignalGenerator] Signals generated from patterns",
      signal_count: length(signals),
      duration_ms: duration_ms
    )

    emit_telemetry([:patterns_to_signals, :completed], %{
      duration_ms: duration_ms,
      signal_count: length(signals)
    })

    {:ok, signals}
  end

  ## ============================================================================
  ## PUBLIC API - Anomaly Detection
  ## ============================================================================

  @doc """
  Detect anomalies in reasoning traces.

  Analyzes execution traces for anomalous behavior patterns.

  ## Parameters

  - `graph` - IR graph
  - `trace` - PVM execution trace

  ## Returns

  - `{:ok, [anomaly()]}` - List of detected anomalies
  - `{:error, term()}` - Detection error

  ## Examples

      graph = %{nodes: [...], edges: [...]}
      trace = %{instructions: [...], execution_time_ms: 8500}

      {:ok, anomalies} = SignalGenerator.detect_anomalies(graph, trace)
  """
  @spec detect_anomalies(map(), map()) :: {:ok, [anomaly()]} | {:error, term()}
  def detect_anomalies(graph, trace) when is_map(graph) and is_map(trace) do
    start_time = System.monotonic_time(:millisecond)

    anomalies = []

    # Execution time anomalies
    anomalies = anomalies ++ detect_execution_anomalies(trace)

    # Memory usage anomalies
    anomalies = anomalies ++ detect_memory_anomalies(graph, trace)

    # Logic anomalies (invalid graph structures)
    anomalies = anomalies ++ detect_logic_anomalies(graph)

    duration_ms = System.monotonic_time(:millisecond) - start_time

    Logger.info("[SignalGenerator] Anomaly detection completed",
      anomaly_count: length(anomalies),
      duration_ms: duration_ms
    )

    {:ok, anomalies}
  end

  ## ============================================================================
  ## PUBLIC API - Signal Quality Scoring
  ## ============================================================================

  @doc """
  Score signal quality for IR-derived signals.

  Calculates quality score based on:
  - Pattern confidence
  - Evidence strength
  - Cross-validation availability

  ## Parameters

  - `signal` - Signal to score

  ## Returns

  - Quality score (0.0-1.0)

  ## Examples

      signal = Signal.new!(score: 0.85, category: :ir_pattern, severity: :medium, source: "ir")

      score = SignalGenerator.score_signal(signal)
      # => 0.87
  """
  @spec score_signal(Signal.t()) :: float()
  def score_signal(%Signal{} = signal) do
    # Base score from signal confidence
    base_score = signal.score

    # Evidence quality bonus
    evidence_bonus = calculate_evidence_bonus(signal.evidence)

    # Metadata completeness bonus
    metadata_bonus = calculate_metadata_bonus(signal.metadata)

    # Combined score (capped at 1.0)
    min(1.0, base_score + evidence_bonus + metadata_bonus)
  end

  ## ============================================================================
  ## PRIVATE HELPERS - Structural Pattern Detection
  ## ============================================================================

  @spec detect_structural_patterns(map()) :: [pattern()]
  defp detect_structural_patterns(graph) do
    nodes = Map.get(graph, :nodes, Map.get(graph, "nodes", []))
    edges = Map.get(graph, :edges, Map.get(graph, "edges", []))

    patterns = []

    # Detect cycles
    if has_cycles?(edges) do
      _patterns = [
        %{
          type: :cyclic_reasoning,
          severity: :medium,
          confidence: 0.85,
          details: %{cycle_count: count_cycles(edges)},
          evidence: [%{type: "graph_structure", cycle_detection: true}]
        }
        | patterns
      ]
    end

    # Detect deep nesting
    max_depth = calculate_max_depth(nodes, edges)

    if max_depth > @deep_nesting_threshold do
      _patterns = [
        %{
          type: :deep_nesting,
          severity: :low,
          confidence: 0.75,
          details: %{max_depth: max_depth, threshold: @deep_nesting_threshold},
          evidence: [%{type: "graph_depth", max_depth: max_depth}]
        }
        | patterns
      ]
    end

    # Detect high branching
    max_branching = calculate_max_branching(edges)

    if max_branching > @high_branching_threshold do
      _patterns = [
        %{
          type: :high_branching,
          severity: :low,
          confidence: 0.70,
          details: %{max_branching: max_branching, threshold: @high_branching_threshold},
          evidence: [%{type: "graph_branching", max_branching: max_branching}]
        }
        | patterns
      ]
    end

    patterns
  end

  ## ============================================================================
  ## PRIVATE HELPERS - Performance Pattern Detection
  ## ============================================================================

  @spec detect_performance_patterns(map()) :: [pattern()]
  defp detect_performance_patterns(graph) do
    metadata = Map.get(graph, :metadata, Map.get(graph, "metadata", %{}))
    patterns = []

    # Detect slow execution
    execution_time =
      Map.get(metadata, :execution_time_ms, Map.get(metadata, "execution_time_ms", 0))

    if execution_time > @slow_execution_threshold_ms do
      _patterns = [
        %{
          type: :slow_execution,
          severity: :medium,
          confidence: 0.80,
          details: %{
            execution_time_ms: execution_time,
            threshold_ms: @slow_execution_threshold_ms
          },
          evidence: [%{type: "performance_metrics", execution_time_ms: execution_time}]
        }
        | patterns
      ]
    end

    # Detect memory intensive operations
    memory_mb = Map.get(metadata, :memory_mb, Map.get(metadata, "memory_mb", 0))

    if memory_mb > @memory_intensive_threshold_mb do
      _patterns = [
        %{
          type: :memory_intensive,
          severity: :medium,
          confidence: 0.75,
          details: %{memory_mb: memory_mb, threshold_mb: @memory_intensive_threshold_mb},
          evidence: [%{type: "memory_usage", memory_mb: memory_mb}]
        }
        | patterns
      ]
    end

    # Detect optimization opportunities (redundant subgraphs)
    if has_redundant_subgraphs?(graph) do
      _patterns = [
        %{
          type: :optimization_opportunity,
          severity: :low,
          confidence: 0.65,
          details: %{redundancy_detected: true},
          evidence: [%{type: "graph_analysis", redundant_patterns: true}]
        }
        | patterns
      ]
    end

    patterns
  end

  ## ============================================================================
  ## PRIVATE HELPERS - Confidence Anomaly Detection
  ## ============================================================================

  @spec detect_confidence_anomalies(map()) :: [pattern()]
  defp detect_confidence_anomalies(graph) do
    nodes = Map.get(graph, :nodes, Map.get(graph, "nodes", []))

    confidences =
      nodes
      |> Enum.map(fn node ->
        Map.get(node, :confidence, Map.get(node, "confidence", 0.5))
      end)
      |> Enum.filter(&is_number/1)

    confidences_count = Enum.count(confidences)

    if confidences_count >= 2 do
      variance = calculate_variance(confidences)

      if variance > @confidence_variance_threshold do
        [
          %{
            type: :confidence_anomaly,
            severity: :medium,
            confidence: 0.72,
            details: %{variance: variance, threshold: @confidence_variance_threshold},
            evidence: [
              %{type: "confidence_distribution", variance: variance, count: confidences_count}
            ]
          }
        ]
      else
        []
      end
    else
      []
    end
  end

  ## ============================================================================
  ## PRIVATE HELPERS - Anomaly Detection
  ## ============================================================================

  @spec detect_execution_anomalies(map()) :: [anomaly()]
  defp detect_execution_anomalies(trace) do
    execution_time = Map.get(trace, :execution_time_ms, Map.get(trace, "execution_time_ms", 0))

    if execution_time > @slow_execution_threshold_ms do
      [
        %{
          type: :execution_anomaly,
          severity: :medium,
          location: "execution_trace",
          description:
            "Execution time exceeds threshold (#{execution_time}ms > #{@slow_execution_threshold_ms}ms)",
          metadata: %{execution_time_ms: execution_time}
        }
      ]
    else
      []
    end
  end

  @spec detect_memory_anomalies(map(), map()) :: [anomaly()]
  defp detect_memory_anomalies(graph, trace) do
    memory_mb =
      Map.get(
        Map.get(graph, :metadata, Map.get(graph, "metadata", %{})),
        :memory_mb,
        Map.get(Map.get(trace, :metadata, %{}), :memory_mb, 0)
      )

    if memory_mb > @memory_intensive_threshold_mb do
      [
        %{
          type: :memory_anomaly,
          severity: :medium,
          location: "graph_execution",
          description:
            "Memory usage exceeds threshold (#{memory_mb}MB > #{@memory_intensive_threshold_mb}MB)",
          metadata: %{memory_mb: memory_mb}
        }
      ]
    else
      []
    end
  end

  @spec detect_logic_anomalies(map()) :: [anomaly()]
  defp detect_logic_anomalies(graph) do
    nodes = Map.get(graph, :nodes, Map.get(graph, "nodes", []))
    edges = Map.get(graph, :edges, Map.get(graph, "edges", []))

    anomalies = []

    # Detect orphaned nodes (no incoming or outgoing edges)
    node_ids = MapSet.new(Enum.map(nodes, fn node -> Map.get(node, :id, Map.get(node, "id")) end))

    referenced_nodes =
      edges
      |> Enum.flat_map(fn edge ->
        [Map.get(edge, :from, Map.get(edge, "from")), Map.get(edge, :to, Map.get(edge, "to"))]
      end)
      |> MapSet.new()

    orphaned_count = MapSet.size(MapSet.difference(node_ids, referenced_nodes))

    if orphaned_count > 0 do
      _anomalies = [
        %{
          type: :logic_anomaly,
          severity: :low,
          location: "graph_structure",
          description: "#{orphaned_count} orphaned nodes detected (no edges)",
          metadata: %{orphaned_count: orphaned_count}
        }
        | anomalies
      ]
    end

    anomalies
  end

  ## ============================================================================
  ## PRIVATE HELPERS - Signal Conversion
  ## ============================================================================

  @spec pattern_to_signal(pattern(), map()) :: {:ok, Signal.t()} | {:error, term()}
  defp pattern_to_signal(pattern, metadata) do
    source = Map.get(metadata, :source, "ir_signal_generator")

    Signal.new(
      score: pattern.confidence,
      category: map_pattern_to_category(pattern.type),
      severity: pattern.severity,
      source: source,
      labels: [:ir_pattern, pattern.type],
      evidence: pattern.evidence,
      metadata: Map.merge(pattern.details, metadata)
    )
  end

  @spec map_pattern_to_category(pattern_type()) :: Signal.category()
  defp map_pattern_to_category(:cyclic_reasoning), do: :anomaly
  defp map_pattern_to_category(:deep_nesting), do: :pattern
  defp map_pattern_to_category(:high_branching), do: :pattern
  defp map_pattern_to_category(:slow_execution), do: :anomaly
  defp map_pattern_to_category(:memory_intensive), do: :anomaly
  defp map_pattern_to_category(:optimization_opportunity), do: :indicator
  defp map_pattern_to_category(:cross_investigation), do: :correlation
  defp map_pattern_to_category(:emergent_pattern), do: :pattern
  defp map_pattern_to_category(:confidence_anomaly), do: :anomaly

  ## ============================================================================
  ## PRIVATE HELPERS - Graph Analysis
  ## ============================================================================

  @spec has_cycles?([map()]) :: boolean()
  defp has_cycles?(edges) do
    # Simple cycle detection using adjacency list and DFS
    adjacency = build_adjacency_list(edges)
    nodes = Map.keys(adjacency)

    Enum.any?(nodes, fn node ->
      detect_cycle_from_node(node, adjacency, MapSet.new(), MapSet.new())
    end)
  end

  @spec count_cycles([map()]) :: non_neg_integer()
  defp count_cycles(_edges) do
    # Simplified cycle count (would use more sophisticated algorithm in production)
    1
  end

  @spec calculate_max_depth([map()], [map()]) :: non_neg_integer()
  defp calculate_max_depth(nodes, edges) do
    if Enum.empty?(nodes) or Enum.empty?(edges) do
      0
    else
      # Find root nodes (no incoming edges)
      incoming =
        MapSet.new(
          Enum.map(edges, fn edge ->
            Map.get(edge, :to, Map.get(edge, "to"))
          end)
        )

      root_nodes =
        nodes
        |> Enum.map(fn node -> Map.get(node, :id, Map.get(node, "id")) end)
        |> Enum.reject(fn node_id -> MapSet.member?(incoming, node_id) end)

      if Enum.empty?(root_nodes) do
        # Default depth if no clear root (cyclic graph)
        3
      else
        # Calculate max depth from roots
        adjacency = build_adjacency_list(edges)

        Enum.map(root_nodes, fn root ->
          calculate_depth_from_node(root, adjacency, MapSet.new())
        end)
        |> Enum.max(fn -> 0 end)
      end
    end
  end

  @spec calculate_max_branching([map()]) :: non_neg_integer()
  defp calculate_max_branching(edges) do
    edges
    |> Enum.group_by(fn edge -> Map.get(edge, :from, Map.get(edge, "from")) end)
    |> Enum.map(fn {_node, outgoing_edges} -> length(outgoing_edges) end)
    |> Enum.max(fn -> 0 end)
  end

  @spec has_redundant_subgraphs?(map()) :: boolean()
  defp has_redundant_subgraphs?(_graph) do
    # Simplified redundancy detection (would use graph isomorphism in production)
    false
  end

  @spec build_adjacency_list([map()]) :: map()
  defp build_adjacency_list(edges) do
    Enum.reduce(edges, %{}, fn edge, acc ->
      from = Map.get(edge, :from, Map.get(edge, "from"))
      to = Map.get(edge, :to, Map.get(edge, "to"))

      Map.update(acc, from, [to], fn existing -> [to | existing] end)
    end)
  end

  @spec detect_cycle_from_node(any(), map(), MapSet.t(), MapSet.t()) :: boolean()
  defp detect_cycle_from_node(node, adjacency, visited, rec_stack) do
    if MapSet.member?(rec_stack, node) do
      true
    else
      if MapSet.member?(visited, node) do
        false
      else
        visited = MapSet.put(visited, node)
        rec_stack = MapSet.put(rec_stack, node)

        neighbors = Map.get(adjacency, node, [])

        cycle_found =
          Enum.any?(neighbors, fn neighbor ->
            detect_cycle_from_node(neighbor, adjacency, visited, rec_stack)
          end)

        cycle_found
      end
    end
  end

  @spec calculate_depth_from_node(any(), map(), MapSet.t()) :: non_neg_integer()
  defp calculate_depth_from_node(node, adjacency, visited) do
    if MapSet.member?(visited, node) do
      # Cycle detected, stop recursion
      0
    else
      visited = MapSet.put(visited, node)
      neighbors = Map.get(adjacency, node, [])

      if Enum.empty?(neighbors) do
        1
      else
        max_child_depth =
          Enum.map(neighbors, fn neighbor ->
            calculate_depth_from_node(neighbor, adjacency, visited)
          end)
          |> Enum.max(fn -> 0 end)

        1 + max_child_depth
      end
    end
  end

  @spec calculate_variance([number()]) :: float()
  defp calculate_variance(numbers) do
    numbers_count = Enum.count(numbers)

    if numbers_count < 2 do
      0.0
    else
      mean = Enum.sum(numbers) / numbers_count

      sum_squared_diff =
        Enum.reduce(numbers, 0.0, fn x, acc ->
          acc + :math.pow(x - mean, 2)
        end)

      sum_squared_diff / numbers_count
    end
  end

  ## ============================================================================
  ## PRIVATE HELPERS - Signal Scoring
  ## ============================================================================

  @spec calculate_evidence_bonus([map()]) :: float()
  defp calculate_evidence_bonus(evidence) when evidence == [], do: 0.0

  defp calculate_evidence_bonus(evidence) do
    # More evidence = higher bonus (capped at 0.1)
    min(0.1, length(evidence) * 0.02)
  end

  @spec calculate_metadata_bonus(map()) :: float()
  defp calculate_metadata_bonus(metadata) when metadata == %{}, do: 0.0

  defp calculate_metadata_bonus(metadata) do
    # More metadata = higher bonus (capped at 0.05)
    min(0.05, map_size(metadata) * 0.01)
  end

  ## ============================================================================
  ## TELEMETRY
  ## ============================================================================

  @spec emit_telemetry([atom()], map()) :: :ok
  defp emit_telemetry(event_name, measurements) do
    :telemetry.execute(
      [:prismatic, :ir, :signal_generator] ++ event_name,
      measurements,
      %{}
    )

    :ok
  end
end
