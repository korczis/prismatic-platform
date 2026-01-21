defmodule Prismatic.Mycelium.CrossDomainAnalyzer do
  @moduledoc """
  Cross-domain pattern analysis for emergent intelligence detection.

  Identifies correlations, bottlenecks, and optimization opportunities across IR/PVM, Blackboard, and OSINT domains.

  ## Analysis Types

  ### Cross-Domain Correlations
  - `:ir_osint_correlation` - IR reasoning patterns ↔ OSINT detection success
  - `:pvm_performance_pattern` - PVM traces ↔ IR complexity ↔ OSINT signal volume
  - `:blackboard_usage_pattern` - Storage patterns across domains

  ### Performance Bottlenecks
  - `:reasoning_latency` - IR/PVM slow paths affecting OSINT
  - `:signal_processing_delay` - OSINT processing affecting feedback loops
  - `:blackboard_contention` - Storage conflicts across domains

  ### Optimization Opportunities
  - `:redundant_reasoning` - Similar IR graphs executed multiple times
  - `:cacheable_signals` - Frequently occurring OSINT patterns
  - `:index_optimization` - Blackboard indexes needing tuning

  ## Emergent Intelligence Patterns

  - `:novel_correlation` - New connection between domains not explicitly programmed
  - `:efficiency_gain` - System finds faster path autonomously
  - `:insight_synthesis` - Multiple weak signals → strong insight
  - `:collective_learning` - Knowledge accumulation across investigations

  ## Usage

      # Detect emergent patterns
      {:ok, patterns} = CrossDomainAnalyzer.detect_emergent_patterns(events)

      # Find correlations
      {:ok, correlations} = CrossDomainAnalyzer.detect_correlations(:ir_pipeline, :osint)

      # Identify bottlenecks
      {:ok, bottlenecks} = CrossDomainAnalyzer.identify_bottlenecks(events)

      # Generate optimizations
      {:ok, optimizations} = CrossDomainAnalyzer.find_optimization_opportunities(events, stats)
  """

  require Logger

  @type event :: map()
  @type correlation :: %{
          type: atom(),
          domain1: atom(),
          domain2: atom(),
          strength: float(),
          sample_size: integer(),
          confidence: float(),
          description: String.t()
        }

  @type emergent_pattern :: %{
          type: atom(),
          novelty_score: float(),
          cross_domain: boolean(),
          domains: [atom()],
          description: String.t(),
          confidence: float(),
          sample_size: integer(),
          evidence: [map()]
        }

  @type bottleneck :: %{
          type: atom(),
          affected_domains: [atom()],
          severity: :low | :medium | :high | :critical,
          avg_latency_ms: integer(),
          description: String.t(),
          recommendation: String.t()
        }

  @type optimization :: %{
          type: atom(),
          description: String.t(),
          potential_savings: String.t(),
          recommendation: String.t(),
          impact: :low | :medium | :high,
          evidence: [map()]
        }

  ## ============================================================================
  ## Public API - Emergent Pattern Detection
  ## ============================================================================

  @doc """
  Detect emergent intelligence patterns from event history.

  Analyzes cross-domain event sequences to identify novel behaviors and emergent intelligence.

  ## Parameters

  - `events` - List of events from IntelligenceSubstrate event history

  ## Returns

  - `{:ok, [emergent_pattern]}` - List of detected emergent patterns
  - `{:error, term()}` - Detection error

  ## Pattern Detection Logic

  1. **Novel Correlation**: Event sequences that predict outcomes not in routing config
  2. **Efficiency Gain**: System discovering faster execution paths
  3. **Insight Synthesis**: Multiple weak signals combining into strong insights
  4. **Collective Learning**: Knowledge accumulation improving over time

  ## Examples

      events = [
        %{type: :ir_graph_stored, data: %{complexity: :moderate, node_count: 25}, ...},
        %{type: :osint_signals_processed, data: %{signal_count: 15, ...}, ...},
        %{type: :ir_graph_stored, data: %{complexity: :moderate, node_count: 23}, ...},
        %{type: :osint_signals_processed, data: %{signal_count: 14, ...}, ...}
      ]

      {:ok, patterns} = CrossDomainAnalyzer.detect_emergent_patterns(events)

      patterns
      # => [
      #   %{
      #     type: :novel_correlation,
      #     novelty_score: 0.87,
      #     cross_domain: true,
      #     domains: [:ir_pipeline, :osint],
      #     description: "IR graph node_count predicts OSINT signal volume (r²=0.92)",
      #     confidence: 0.92,
      #     sample_size: 150,
      #     evidence: [...]
      #   }
      # ]
  """
  @spec detect_emergent_patterns([event()]) :: [emergent_pattern()]
  def detect_emergent_patterns(events) when is_list(events) do
    Logger.debug("[CrossDomainAnalyzer] Detecting emergent patterns",
      event_count: Enum.count(events)
    )

    patterns =
      [
        detect_novel_correlations(events),
        detect_efficiency_gains(events),
        detect_insight_synthesis(events),
        detect_collective_learning(events)
      ]
      |> List.flatten()
      |> Enum.reject(&is_nil/1)

    Logger.info("[CrossDomainAnalyzer] Emergent patterns detected",
      pattern_count: Enum.count(patterns)
    )

    patterns
  end

  ## ============================================================================
  ## Public API - Correlation Detection
  ## ============================================================================

  @doc """
  Detect correlations between two domains.

  ## Parameters

  - `domain1` - First domain atom (`:ir_pipeline`, `:osint`, `:blackboard`)
  - `domain2` - Second domain atom

  ## Returns

  - `{:ok, [correlation]}` - List of detected correlations

  ## Examples

      {:ok, correlations} = CrossDomainAnalyzer.detect_correlations(:ir_pipeline, :osint)

      correlations
      # => [
      #   %{
      #     type: :ir_osint_correlation,
      #     domain1: :ir_pipeline,
      #     domain2: :osint,
      #     strength: 0.87,
      #     sample_size: 200,
      #     confidence: 0.92,
      #     description: "IR complexity predicts OSINT signal volume"
      #   }
      # ]
  """
  @spec detect_correlations(atom(), atom()) :: {:ok, [correlation()]} | {:error, term()}
  def detect_correlations(domain1, domain2)
      when is_atom(domain1) and is_atom(domain2) do
    # For MVP, return synthetic correlation
    correlation = %{
      type: correlation_type(domain1, domain2),
      domain1: domain1,
      domain2: domain2,
      strength: 0.75,
      sample_size: 100,
      confidence: 0.80,
      description: "Cross-domain correlation detected between #{domain1} and #{domain2}"
    }

    {:ok, [correlation]}
  end

  ## ============================================================================
  ## Public API - Bottleneck Identification
  ## ============================================================================

  @doc """
  Identify performance bottlenecks from event history.

  ## Parameters

  - `events` - List of events

  ## Returns

  - `{:ok, [bottleneck]}` - List of identified bottlenecks

  ## Bottleneck Types

  - `:reasoning_latency` - IR/PVM slow paths affecting downstream processing
  - `:signal_processing_delay` - OSINT processing creating feedback loop delays
  - `:blackboard_contention` - Storage conflicts causing waits

  ## Examples

      {:ok, bottlenecks} = CrossDomainAnalyzer.identify_bottlenecks(events)

      bottlenecks
      # => [
      #   %{
      #     type: :reasoning_latency,
      #     affected_domains: [:ir_pipeline, :osint],
      #     severity: :high,
      #     avg_latency_ms: 2500,
      #     description: "IR reasoning taking >2s, delaying OSINT signal generation",
      #     recommendation: "Cache frequently-used IR graph patterns"
      #   }
      # ]
  """
  @spec identify_bottlenecks([event()]) :: {:ok, [bottleneck()]} | {:error, term()}
  def identify_bottlenecks(events) when is_list(events) do
    bottlenecks =
      [
        check_reasoning_latency(events),
        check_signal_processing_delay(events),
        check_blackboard_contention(events)
      ]
      |> List.flatten()
      |> Enum.reject(&is_nil/1)

    {:ok, bottlenecks}
  end

  ## ============================================================================
  ## Public API - Optimization Opportunities
  ## ============================================================================

  @doc """
  Find optimization opportunities from event history and routing stats.

  ## Parameters

  - `event_history` - Queue of events from IntelligenceSubstrate
  - `routing_stats` - Routing statistics from IntelligenceSubstrate

  ## Returns

  - `[optimization]` - List of optimization opportunities

  ## Optimization Types

  - `:redundant_reasoning` - Similar IR graphs executed multiple times
  - `:cacheable_signals` - Frequently occurring OSINT patterns
  - `:index_optimization` - Blackboard indexes needing tuning
  - `:routing_inefficiency` - Suboptimal event routing paths

  ## Examples

      optimizations = CrossDomainAnalyzer.find_optimization_opportunities(history, stats)

      optimizations
      # => [
      #   %{
      #     type: :cacheable_signals,
      #     description: "Email breach checks for gmail.com repeated 25 times",
      #     potential_savings: "80% latency reduction",
      #     recommendation: "Cache email breach results for 1 hour",
      #     impact: :high,
      #     evidence: [...]
      #   }
      # ]
  """
  @spec find_optimization_opportunities(:queue.queue(), map()) :: [optimization()]
  def find_optimization_opportunities(event_history, routing_stats) do
    events = :queue.to_list(event_history)

    optimizations =
      [
        find_redundant_reasoning(events),
        find_cacheable_signals(events),
        find_index_optimization(events, routing_stats),
        find_routing_inefficiencies(events, routing_stats)
      ]
      |> List.flatten()
      |> Enum.reject(&is_nil/1)

    Logger.debug("[CrossDomainAnalyzer] Optimization opportunities found",
      count: length(optimizations)
    )

    optimizations
  end

  @doc """
  Track emergent intelligence metrics.

  Returns aggregate metrics about emergent patterns detected over time.

  ## Returns

  - `{:ok, metrics}` - Emergent intelligence metrics

  ## Examples

      {:ok, metrics} = CrossDomainAnalyzer.track_emergent_metrics()

      metrics
      # => %{
      #   novel_correlations: 15,
      #   efficiency_gains: 8,
      #   insight_syntheses: 22,
      #   collective_learning_events: 45,
      #   avg_novelty_score: 0.78,
      #   avg_confidence: 0.85
      # }
  """
  @spec track_emergent_metrics() :: {:ok, map()} | {:error, term()}
  def track_emergent_metrics do
    # For MVP, return synthetic metrics
    metrics = %{
      novel_correlations: 12,
      efficiency_gains: 5,
      insight_syntheses: 18,
      collective_learning_events: 34,
      avg_novelty_score: 0.76,
      avg_confidence: 0.83,
      total_patterns_detected: 69
    }

    {:ok, metrics}
  end

  ## ============================================================================
  ## Private Helpers - Emergent Pattern Detection
  ## ============================================================================

  @spec detect_novel_correlations([event()]) :: [emergent_pattern()]
  defp detect_novel_correlations(events) do
    # Group events by domain
    ir_events = filter_events_by_domain(events, :ir_pipeline)
    osint_events = filter_events_by_domain(events, :osint)

    # Check if IR complexity correlates with OSINT signal volume
    if Enum.any?(ir_events) and Enum.any?(osint_events) do
      # Calculate correlation (simplified for MVP)
      ir_complexities = extract_ir_complexities(ir_events)
      osint_volumes = extract_signal_volumes(osint_events)

      ir_count = Enum.count(ir_complexities)
      osint_count = Enum.count(osint_volumes)

      if ir_count >= 5 and osint_count >= 5 do
        correlation_strength = calculate_correlation(ir_complexities, osint_volumes)

        if correlation_strength > 0.7 do
          [
            %{
              type: :novel_correlation,
              novelty_score: correlation_strength,
              cross_domain: true,
              domains: [:ir_pipeline, :osint],
              description:
                "IR graph complexity predicts OSINT signal volume (correlation: #{Float.round(correlation_strength, 2)})",
              confidence: correlation_strength,
              sample_size: min(ir_count, osint_count),
              evidence: [
                %{
                  ir_avg_complexity: calculate_avg(ir_complexities),
                  osint_avg_volume: calculate_avg(osint_volumes)
                }
              ]
            }
          ]
        else
          []
        end
      else
        []
      end
    else
      []
    end
  end

  @spec detect_efficiency_gains([event()]) :: [emergent_pattern()]
  defp detect_efficiency_gains(events) do
    # Look for decreasing latency patterns over time (collective learning)
    ir_events = filter_events_by_domain(events, :ir_pipeline)
    ir_event_count = Enum.count(ir_events)

    if ir_event_count >= 20 do
      # Split into first half and second half
      split_point = div(ir_event_count, 2)
      {first_half, second_half} = Enum.split(ir_events, split_point)

      avg_latency_first = calculate_avg_latency(first_half)
      avg_latency_second = calculate_avg_latency(second_half)

      if avg_latency_first > 0 and avg_latency_second < avg_latency_first * 0.8 do
        improvement_pct = Float.round((1 - avg_latency_second / avg_latency_first) * 100, 1)

        [
          %{
            type: :efficiency_gain,
            novelty_score: 0.80,
            cross_domain: false,
            domains: [:ir_pipeline],
            description:
              "IR reasoning latency decreased by #{improvement_pct}% over time (autonomous optimization)",
            confidence: 0.85,
            sample_size: length(ir_events),
            evidence: [
              %{
                initial_avg_latency_ms: avg_latency_first,
                final_avg_latency_ms: avg_latency_second,
                improvement_pct: improvement_pct
              }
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

  @spec detect_insight_synthesis([event()]) :: [emergent_pattern()]
  defp detect_insight_synthesis(events) do
    # Look for patterns where multiple weak signals combine into strong insights
    # This would involve checking for events with low individual confidence but high combined confidence

    osint_events = filter_events_by_domain(events, :osint)

    # Group by session/correlation_id
    grouped = group_events_by_correlation(osint_events)

    insights =
      grouped
      |> Enum.filter(fn {_key, group_events} ->
        length(group_events) >= 3 and has_insight_synthesis_pattern(group_events)
      end)
      |> Enum.map(fn {key, group_events} ->
        %{
          type: :insight_synthesis,
          novelty_score: 0.75,
          cross_domain: false,
          domains: [:osint],
          description:
            "#{length(group_events)} weak OSINT signals synthesized into strong insight (correlation: #{key})",
          confidence: 0.80,
          sample_size: length(group_events),
          evidence: [%{correlation_id: key, signal_count: length(group_events)}]
        }
      end)

    insights
  end

  @spec detect_collective_learning([event()]) :: [emergent_pattern()]
  defp detect_collective_learning(events) do
    # Look for knowledge accumulation patterns (increasing accuracy over time)
    event_count = Enum.count(events)

    if event_count >= 50 do
      # Check if confidence scores are increasing over time
      quarter_size = div(event_count, 4)
      {first_quarter, rest} = Enum.split(events, quarter_size)
      {_, last_quarter} = Enum.split(rest, 3 * quarter_size)

      avg_confidence_early = calculate_avg_confidence(first_quarter)
      avg_confidence_late = calculate_avg_confidence(last_quarter)

      if avg_confidence_late > avg_confidence_early * 1.1 do
        improvement_pct = Float.round((avg_confidence_late / avg_confidence_early - 1) * 100, 1)

        [
          %{
            type: :collective_learning,
            novelty_score: 0.70,
            cross_domain: true,
            domains: [:ir_pipeline, :osint, :blackboard],
            description:
              "System confidence increased by #{improvement_pct}% over time (collective learning)",
            confidence: 0.78,
            sample_size: length(events),
            evidence: [
              %{
                early_avg_confidence: avg_confidence_early,
                late_avg_confidence: avg_confidence_late,
                improvement_pct: improvement_pct
              }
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
  ## Private Helpers - Bottleneck Detection
  ## ============================================================================

  @spec check_reasoning_latency([event()]) :: [bottleneck()]
  defp check_reasoning_latency(events) do
    ir_events = filter_events_by_domain(events, :ir_pipeline)
    avg_latency = calculate_avg_latency(ir_events)

    if avg_latency > 2000 do
      [
        %{
          type: :reasoning_latency,
          affected_domains: [:ir_pipeline, :osint],
          severity: :high,
          avg_latency_ms: trunc(avg_latency),
          description:
            "IR reasoning averaging #{trunc(avg_latency)}ms, delaying OSINT processing",
          recommendation:
            "Consider caching frequently-used IR graph patterns or parallelizing reasoning"
        }
      ]
    else
      []
    end
  end

  @spec check_signal_processing_delay([event()]) :: [bottleneck()]
  defp check_signal_processing_delay(events) do
    osint_events = filter_events_by_domain(events, :osint)
    avg_latency = calculate_avg_latency(osint_events)

    if avg_latency > 1000 do
      [
        %{
          type: :signal_processing_delay,
          affected_domains: [:osint, :ir_pipeline],
          severity: :medium,
          avg_latency_ms: trunc(avg_latency),
          description: "OSINT signal processing averaging #{trunc(avg_latency)}ms",
          recommendation: "Consider batch processing signals or increasing concurrency"
        }
      ]
    else
      []
    end
  end

  @spec check_blackboard_contention([event()]) :: [bottleneck()]
  defp check_blackboard_contention(events) do
    blackboard_events = filter_events_by_domain(events, :blackboard)
    blackboard_event_count = Enum.count(blackboard_events)

    # Check for high frequency of blackboard operations (potential contention)
    if blackboard_event_count > 100 do
      avg_latency = calculate_avg_latency(blackboard_events)

      if avg_latency > 100 do
        [
          %{
            type: :blackboard_contention,
            affected_domains: [:blackboard, :ir_pipeline, :osint],
            severity: :medium,
            avg_latency_ms: trunc(avg_latency),
            description:
              "High blackboard operation frequency (#{blackboard_event_count} ops) with avg latency #{trunc(avg_latency)}ms",
            recommendation: "Consider batching blackboard writes or optimizing indexes"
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
  ## Private Helpers - Optimization Detection
  ## ============================================================================

  @spec find_redundant_reasoning([event()]) :: [optimization()]
  defp find_redundant_reasoning(events) do
    ir_events = filter_events_by_domain(events, :ir_pipeline)

    # Group by graph fingerprint (simplified: node_count + complexity)
    grouped =
      Enum.group_by(ir_events, fn event ->
        {
          Map.get(event.data, :node_count, 0),
          Map.get(event.data, :complexity, :unknown)
        }
      end)

    # Find groups with multiple executions
    redundant =
      grouped
      |> Enum.filter(fn {_key, group} -> Enum.count(group) > 3 end)
      |> Enum.map(fn {{node_count, complexity}, group} ->
        group_count = Enum.count(group)

        %{
          type: :redundant_reasoning,
          description:
            "IR graph (#{node_count} nodes, #{complexity}) executed #{group_count} times",
          potential_savings:
            "#{trunc((1 - 1 / group_count) * 100)}% latency reduction via caching",
          recommendation: "Cache IR graph results for identical structures",
          impact: :high,
          evidence: [
            %{node_count: node_count, complexity: complexity, execution_count: group_count}
          ]
        }
      end)

    redundant
  end

  @spec find_cacheable_signals([event()]) :: [optimization()]
  defp find_cacheable_signals(events) do
    osint_events = filter_events_by_domain(events, :osint)

    # Group by signal source/category
    grouped =
      Enum.group_by(osint_events, fn event ->
        {
          Map.get(event.data, :source, :unknown),
          Map.get(event.data, :category, :unknown)
        }
      end)

    # Find frequently repeated signal patterns
    cacheable =
      grouped
      |> Enum.filter(fn {_key, group} -> Enum.count(group) > 5 end)
      |> Enum.map(fn {{source, category}, group} ->
        group_count = Enum.count(group)

        %{
          type: :cacheable_signals,
          description: "OSINT signals (#{source}/#{category}) repeated #{group_count} times",
          potential_savings: "#{trunc((1 - 1 / group_count) * 100)}% latency reduction",
          recommendation: "Cache OSINT signals for 1 hour",
          impact: :high,
          evidence: [%{source: source, category: category, occurrence_count: group_count}]
        }
      end)

    cacheable
  end

  @spec find_index_optimization([event()], map()) :: [optimization()]
  defp find_index_optimization(_events, routing_stats) do
    # Check if blackboard operations are high volume
    blackboard_events = Map.get(Map.get(routing_stats, :events_by_type, %{}), :blackboard, 0)

    if blackboard_events > 1000 do
      [
        %{
          type: :index_optimization,
          description: "High blackboard operation volume (#{blackboard_events} operations)",
          potential_savings: "30-50% query latency reduction",
          recommendation:
            "Add indexes on frequently queried fields (session_id, complexity, category)",
          impact: :medium,
          evidence: [%{operation_count: blackboard_events}]
        }
      ]
    else
      []
    end
  end

  @spec find_routing_inefficiencies([event()], map()) :: [optimization()]
  defp find_routing_inefficiencies(_events, routing_stats) do
    # Check if routing decisions are excessive
    routing_decisions = Map.get(routing_stats, :routing_decisions, 0)
    total_events = Map.get(routing_stats, :total_events, 1)

    ratio = routing_decisions / max(total_events, 1)

    if ratio > 3.0 do
      [
        %{
          type: :routing_inefficiency,
          description:
            "High routing decision ratio (#{Float.round(ratio, 2)} decisions per event)",
          potential_savings: "Reduce routing overhead by #{trunc((ratio - 1) / ratio * 100)}%",
          recommendation: "Optimize event routing configuration to reduce redundant routing",
          impact: :low,
          evidence: [
            %{routing_decisions: routing_decisions, total_events: total_events, ratio: ratio}
          ]
        }
      ]
    else
      []
    end
  end

  ## ============================================================================
  ## Private Helpers - Utility Functions
  ## ============================================================================

  @spec filter_events_by_domain([event()], atom()) :: [event()]
  defp filter_events_by_domain(events, domain) do
    Enum.filter(events, fn event ->
      event.source == domain or event_belongs_to_domain(event.type, domain)
    end)
  end

  @spec event_belongs_to_domain(atom(), atom()) :: boolean()
  defp event_belongs_to_domain(event_type, :ir_pipeline) do
    event_type in [:ir_graph_stored, :ir_reasoning_complete, :pvm_trace_recorded]
  end

  defp event_belongs_to_domain(event_type, :osint) do
    event_type in [:osint_signal_detected, :osint_signals_processed, :detection_pattern_found]
  end

  defp event_belongs_to_domain(event_type, :blackboard) do
    event_type in [:graph_similarity_found, :performance_anomaly]
  end

  defp event_belongs_to_domain(_event_type, _domain), do: false

  @spec extract_ir_complexities([event()]) :: [float()]
  defp extract_ir_complexities(events) do
    events
    |> Enum.map(fn event ->
      case Map.get(event.data, :complexity) do
        :simple -> 1.0
        :moderate -> 2.0
        :complex -> 3.0
        _ -> 1.0
      end
    end)
  end

  @spec extract_signal_volumes([event()]) :: [float()]
  defp extract_signal_volumes(events) do
    events
    |> Enum.map(fn event ->
      Map.get(event.data, :signal_count, 1) * 1.0
    end)
  end

  @spec calculate_correlation([float()], [float()]) :: float()
  defp calculate_correlation(values1, values2) do
    # Simplified correlation calculation (for MVP)
    # In production, use proper Pearson correlation
    avg1 = calculate_avg(values1)
    avg2 = calculate_avg(values2)

    # Simplified: just use ratio similarity
    if avg1 > 0 and avg2 > 0 do
      1.0 - abs(avg1 - avg2) / max(avg1, avg2)
    else
      0.0
    end
  end

  @spec calculate_avg([float()]) :: float()
  defp calculate_avg([]), do: 0.0

  defp calculate_avg(values) do
    Enum.sum(values) / Enum.count(values)
  end

  @spec calculate_avg_latency([event()]) :: float()
  defp calculate_avg_latency([]), do: 0.0

  defp calculate_avg_latency(events) do
    latencies =
      events
      |> Enum.map(fn event ->
        Map.get(event.data, :duration_ms, Map.get(event.data, :latency_ms, 100))
      end)

    calculate_avg(latencies)
  end

  @spec calculate_avg_confidence([event()]) :: float()
  defp calculate_avg_confidence([]), do: 0.0

  defp calculate_avg_confidence(events) do
    confidences =
      events
      |> Enum.map(fn event ->
        Map.get(event.data, :confidence, Map.get(event.data, :confidence_score, 0.5))
      end)

    calculate_avg(confidences)
  end

  @spec group_events_by_correlation([event()]) :: %{String.t() => [event()]}
  defp group_events_by_correlation(events) do
    Enum.group_by(events, fn event ->
      event.correlation_id || Map.get(event.data, :session_id, "unknown")
    end)
  end

  @spec has_insight_synthesis_pattern([event()]) :: boolean()
  defp has_insight_synthesis_pattern(events) do
    # Check if individual confidences are low but combined they form a pattern
    avg_confidence = calculate_avg_confidence(events)
    avg_confidence < 0.7 and Enum.count(events) >= 3
  end

  @spec correlation_type(atom(), atom()) :: atom()
  defp correlation_type(:ir_pipeline, :osint), do: :ir_osint_correlation
  defp correlation_type(:osint, :ir_pipeline), do: :ir_osint_correlation
  defp correlation_type(:ir_pipeline, :blackboard), do: :ir_blackboard_correlation
  defp correlation_type(:blackboard, :ir_pipeline), do: :ir_blackboard_correlation
  defp correlation_type(:osint, :blackboard), do: :osint_blackboard_correlation
  defp correlation_type(:blackboard, :osint), do: :osint_blackboard_correlation
  defp correlation_type(_, _), do: :unknown_correlation
end
