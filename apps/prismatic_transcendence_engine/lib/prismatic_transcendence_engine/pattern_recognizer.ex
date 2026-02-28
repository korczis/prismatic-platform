defmodule PrismaticTranscendenceEngine.PatternRecognizer do
  @moduledoc """
  Advanced Pattern Recognition Module

  Detects and analyzes interaction patterns across the platform
  to identify opportunities for new capabilities and optimizations.

  Uses sophisticated pattern matching algorithms to recognize:
  - Component interaction patterns
  - User behavior patterns
  - Performance patterns
  - Data flow patterns
  - Error patterns
  """

  require Logger

  @doc """
  Detect patterns from system analysis data.
  """
  @spec detect_patterns(map()) :: list()
  def detect_patterns(system_analysis) do
    Logger.debug("🔍 PATTERN RECOGNIZER: Detecting interaction patterns...")

    [
      detect_component_patterns(system_analysis),
      detect_performance_patterns(system_analysis),
      detect_resource_patterns(system_analysis),
      detect_communication_patterns(system_analysis),
      detect_error_patterns(system_analysis)
    ]
    |> List.flatten()
    |> Enum.filter(&is_significant_pattern?/1)
  end

  @doc """
  Analyze specific patterns for capability insights.
  """
  @spec analyze_specific_patterns(list()) :: map()
  def analyze_specific_patterns(patterns) do
    Logger.debug("📊 PATTERN RECOGNIZER: Analyzing #{length(patterns)} patterns...")

    %{
      pattern_classifications: classify_patterns(patterns),
      capability_insights: extract_capability_insights(patterns),
      optimization_opportunities: identify_optimizations(patterns),
      architectural_implications: analyze_architectural_impact(patterns),
      confidence_scores: calculate_pattern_confidence(patterns)
    }
  end

  # ============================================================================
  # Pattern Detection Functions
  # ============================================================================

  defp detect_component_patterns(analysis) do
    genserver_count = get_in(analysis, [:component_topology, :genserver_processes]) || 0
    _supervisor_count = get_in(analysis, [:component_topology, :supervision_trees, :total_supervisors]) || 0

    patterns = []

    # High GenServer density pattern
    patterns = if genserver_count > 100 do
      [%{
        type: :high_genserver_density,
        severity: :medium,
        description: "High number of GenServer processes detected",
        data: %{count: genserver_count},
        implications: [:coordination_complexity, :supervision_overhead],
        confidence: 0.85
      } | patterns]
    else
      patterns
    end

    # Supervision depth pattern
    supervision_depth = get_in(analysis, [:component_topology, :supervision_trees, :max_depth]) || 0
    patterns = if supervision_depth > 6 do
      [%{
        type: :deep_supervision_tree,
        severity: :high,
        description: "Deep supervision tree detected",
        data: %{depth: supervision_depth},
        implications: [:restart_cascades, :performance_impact],
        confidence: 0.90
      } | patterns]
    else
      patterns
    end

    patterns
  end

  defp detect_performance_patterns(analysis) do
    patterns = []

    # Memory usage pattern
    memory_info = get_in(analysis, [:resource_utilization, :memory_usage]) || %{}
    total_memory = Map.get(memory_info, :total, 0)

    patterns = if total_memory > 1_000_000_000 do  # > 1GB
      [%{
        type: :high_memory_usage,
        severity: :medium,
        description: "High memory usage detected",
        data: %{total_memory: total_memory},
        implications: [:gc_pressure, :performance_degradation],
        confidence: 0.80
      } | patterns]
    else
      patterns
    end

    # Process count pattern
    process_count = get_in(analysis, [:active_processes, :total_processes]) || 0
    patterns = if process_count > 10_000 do
      [%{
        type: :high_process_count,
        severity: :high,
        description: "Very high process count",
        data: %{count: process_count},
        implications: [:scheduler_contention, :context_switching_overhead],
        confidence: 0.88
      } | patterns]
    else
      patterns
    end

    patterns
  end

  defp detect_resource_patterns(analysis) do
    patterns = []

    # ETS table pattern
    ets_count = get_in(analysis, [:component_topology, :ets_tables, :total_tables]) || 0
    ets_memory = get_in(analysis, [:component_topology, :ets_tables, :memory_usage]) || 0

    patterns = if ets_count > 50 do
      [%{
        type: :high_ets_usage,
        severity: :medium,
        description: "High number of ETS tables",
        data: %{count: ets_count, memory: ets_memory},
        implications: [:memory_fragmentation, :lookup_performance],
        confidence: 0.75
      } | patterns]
    else
      patterns
    end

    # Message queue pattern
    queue_stats = get_in(analysis, [:active_processes, :message_queue_lengths]) || %{}
    max_queue = Map.get(queue_stats, :max_queue_length, 0)

    patterns = if max_queue > 1000 do
      [%{
        type: :large_message_queues,
        severity: :high,
        description: "Large message queues detected",
        data: queue_stats,
        implications: [:latency_spikes, :memory_pressure, :backpressure_needed],
        confidence: 0.92
      } | patterns]
    else
      patterns
    end

    patterns
  end

  defp detect_communication_patterns(analysis) do
    patterns = []

    # PubSub pattern
    pubsub_stats = get_in(analysis, [:component_topology, :pubsub_topics]) || %{}
    topic_count = Map.get(pubsub_stats, :topics, 0)
    _subscriber_count = Map.get(pubsub_stats, :subscribers, 0)

    patterns = if topic_count > 20 do
      [%{
        type: :high_pubsub_activity,
        severity: :medium,
        description: "High PubSub activity detected",
        data: pubsub_stats,
        implications: [:event_coordination_opportunities, :decoupling_benefits],
        confidence: 0.78
      } | patterns]
    else
      patterns
    end

    # Inter-app communication pattern
    internal_deps = get_in(analysis, [:component_topology, :component_dependencies, :internal_dependencies]) || 0

    patterns = if internal_deps > 30 do
      [%{
        type: :high_inter_app_coupling,
        severity: :medium,
        description: "High coupling between umbrella apps",
        data: %{dependencies: internal_deps},
        implications: [:coordination_overhead, :change_propagation],
        confidence: 0.82
      } | patterns]
    else
      patterns
    end

    patterns
  end

  defp detect_error_patterns(analysis) do
    patterns = []

    # Error rate patterns from performance characteristics
    error_rates = get_in(analysis, [:performance_characteristics, :error_rates]) || %{}
    error_rate = Map.get(error_rates, :error_rate_percentage, 0)

    patterns = if error_rate > 1.0 do
      [%{
        type: :elevated_error_rate,
        severity: :high,
        description: "Elevated error rate detected",
        data: error_rates,
        implications: [:reliability_concerns, :monitoring_gaps],
        confidence: 0.90
      } | patterns]
    else
      patterns
    end

    patterns
  end

  # ============================================================================
  # Pattern Analysis Functions
  # ============================================================================

  defp classify_patterns(patterns) do
    Enum.group_by(patterns, &Map.get(&1, :type))
  end

  defp extract_capability_insights(patterns) do
    patterns
    |> Enum.map(&pattern_to_capability_insight/1)
    |> Enum.filter(&(&1 != nil))
  end

  defp pattern_to_capability_insight(pattern) do
    case pattern.type do
      :high_genserver_density ->
        %{
          type: :genserver_coordinator,
          confidence: 0.80,
          description: "Coordinator for managing high GenServer density",
          suggested_implementation: "Central coordination GenServer with load balancing"
        }

      :deep_supervision_tree ->
        %{
          type: :supervision_optimizer,
          confidence: 0.85,
          description: "Optimizer for flattening supervision trees",
          suggested_implementation: "Dynamic supervision tree restructuring"
        }

      :large_message_queues ->
        %{
          type: :backpressure_controller,
          confidence: 0.90,
          description: "Automatic backpressure control system",
          suggested_implementation: "Flow control with adaptive rate limiting"
        }

      :high_pubsub_activity ->
        %{
          type: :event_router_optimizer,
          confidence: 0.78,
          description: "Optimized event routing for high PubSub activity",
          suggested_implementation: "Smart routing with topic clustering"
        }

      _ -> nil
    end
  end

  defp identify_optimizations(patterns) do
    patterns
    |> Enum.map(&pattern_to_optimization/1)
    |> Enum.filter(&(&1 != nil))
  end

  defp pattern_to_optimization(pattern) do
    case pattern.type do
      :high_memory_usage ->
        %{
          type: :memory_optimization,
          target: "memory_usage",
          estimated_improvement: "15-25% reduction",
          approach: "garbage collection tuning, process pooling"
        }

      :high_process_count ->
        %{
          type: :process_consolidation,
          target: "process_count",
          estimated_improvement: "30-40% reduction",
          approach: "process pooling, worker consolidation"
        }

      :high_ets_usage ->
        %{
          type: :ets_optimization,
          target: "ets_performance",
          estimated_improvement: "20-30% faster lookups",
          approach: "table consolidation, indexing strategy"
        }

      _ -> nil
    end
  end

  defp analyze_architectural_impact(patterns) do
    impact_levels = Enum.map(patterns, &calculate_architectural_impact/1)

    %{
      overall_impact: calculate_overall_impact(impact_levels),
      critical_patterns: Enum.filter(patterns, &(&1.severity == :high)),
      architectural_debt: calculate_architectural_debt(patterns),
      refactoring_priority: determine_refactoring_priority(patterns)
    }
  end

  defp calculate_architectural_impact(pattern) do
    base_impact = case pattern.severity do
      :high -> 0.8
      :medium -> 0.5
      :low -> 0.2
    end

    # Adjust by confidence
    base_impact * pattern.confidence
  end

  defp calculate_overall_impact(impact_levels) do
    if length(impact_levels) > 0 do
      Enum.sum(impact_levels) / length(impact_levels)
    else
      0.0
    end
  end

  defp calculate_architectural_debt(patterns) do
    debt_patterns = Enum.filter(patterns, fn pattern ->
      pattern.type in [:deep_supervision_tree, :high_inter_app_coupling, :high_genserver_density]
    end)

    length(debt_patterns) * 0.1  # 0.1 debt points per pattern
  end

  defp determine_refactoring_priority(patterns) do
    critical_count = Enum.count(patterns, &(&1.severity == :high))
    medium_count = Enum.count(patterns, &(&1.severity == :medium))

    cond do
      critical_count >= 3 -> :urgent
      critical_count >= 1 or medium_count >= 5 -> :high
      medium_count >= 2 -> :medium
      true -> :low
    end
  end

  defp calculate_pattern_confidence(patterns) do
    if length(patterns) > 0 do
      confidence_sum = Enum.reduce(patterns, 0, &(&2 + &1.confidence))
      %{
        average_confidence: confidence_sum / length(patterns),
        high_confidence_patterns: Enum.count(patterns, &(&1.confidence >= 0.8)),
        total_patterns: length(patterns)
      }
    else
      %{average_confidence: 0.0, high_confidence_patterns: 0, total_patterns: 0}
    end
  end

  defp is_significant_pattern?(pattern) do
    # Filter out patterns below minimum significance threshold
    pattern.confidence >= 0.6 and pattern.severity in [:medium, :high]
  end
end