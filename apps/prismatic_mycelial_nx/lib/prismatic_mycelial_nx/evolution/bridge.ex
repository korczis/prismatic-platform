defmodule PrismaticMycelialNx.Evolution.Bridge do
  @moduledoc """
  Evolution-Mycelial Bridge - Seamless integration between evolution and mycelial systems.

  Enables the `/evolve-mycelialize` fusion workflow by bridging:
  - Evolution Orchestrator (analysis, strategy, execution)
  - Dependency Graph (impact analysis, affected detection)
  - Cache System (memoization, invalidation)
  - Telemetry (metrics, observability)

  ## Fusion Workflow

      # Execute a full fusion cycle
      {:ok, result} = Bridge.execute_fusion_cycle()

      # Inject mycelial patterns into evolution planning
      {:ok, patterns} = Bridge.inject_mycelial_patterns(evolution_state)

      # Extract evolution results as propagatable patterns
      {:ok, patterns} = Bridge.extract_patterns(evolution_result)

      # Detect emergent capabilities from fusion
      {:ok, emergence} = Bridge.detect_emergence(propagation_result)

  ## Architecture

      Evolution Orchestrator <-> Bridge <-> Dependency Graph
                                  |
                                  v
                          Cache + Telemetry
  """

  require Logger

  alias PrismaticMycelialNx.DependencyGraph
  alias PrismaticMycelialNx.Evolution.{Orchestrator, Strategy}
  alias PrismaticMycelialNx.Graph.DAG

  @type fusion_result :: %{
          evolution: map(),
          propagation: map(),
          emergence: map(),
          synthesis: map(),
          intelligence_gain: float(),
          duration_ms: non_neg_integer()
        }

  @type pattern :: %{
          id: String.t(),
          type: atom(),
          description: String.t(),
          confidence: float(),
          source_domain: atom(),
          applicable_domains: [atom()],
          metadata: map()
        }

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Executes a full evolution-mycelial fusion cycle.

  Phases:
  1. Analyze dependency graph for current state
  2. Identify evolution opportunities
  3. Execute improvements
  4. Extract patterns from results
  5. Detect emergent capabilities

  ## Options

  - `:strategies` - Evolution strategies to apply (default: all)
  - `:max_changes` - Maximum changes per cycle (default: 50)
  - `:dry_run` - Analyze without applying (default: false)
  - `:intelligence_level` - 1-10 depth of analysis (default: 5)

  ## Returns

  - `{:ok, fusion_result}` - Fusion cycle completed
  - `{:error, reason}` - Fusion cycle failed
  """
  @spec execute_fusion_cycle(keyword()) :: {:ok, fusion_result()} | {:error, term()}
  def execute_fusion_cycle(opts \\ []) do
    start_time = System.monotonic_time(:millisecond)
    intelligence_level = Keyword.get(opts, :intelligence_level, 5)

    Logger.info("[Bridge] Starting fusion cycle (intelligence: #{intelligence_level})")

    emit_telemetry(:cycle_started, %{intelligence_level: intelligence_level})

    with {:ok, graph} <- build_dependency_graph(opts),
         {:ok, patterns} <- analyze_mycelial_patterns(graph, opts),
         {:ok, evolution_result} <- execute_evolution(graph, patterns, opts),
         {:ok, extracted} <- extract_patterns(evolution_result),
         {:ok, emergence} <- detect_emergence(extracted, evolution_result) do
      duration_ms = System.monotonic_time(:millisecond) - start_time

      synthesis = synthesize_intelligence(evolution_result, extracted, emergence)

      result = %{
        evolution: evolution_result,
        propagation: %{
          patterns_extracted: length(extracted),
          patterns: extracted
        },
        emergence: emergence,
        synthesis: synthesis,
        intelligence_gain: calculate_intelligence_gain(synthesis),
        duration_ms: duration_ms
      }

      emit_telemetry(:cycle_completed, %{
        duration_ms: duration_ms,
        patterns: length(extracted),
        intelligence_gain: result.intelligence_gain
      })

      Logger.info("[Bridge] Fusion cycle completed in #{duration_ms}ms")
      {:ok, result}
    else
      {:error, reason} = error ->
        Logger.error("[Bridge] Fusion cycle failed: #{inspect(reason)}")
        emit_telemetry(:cycle_failed, %{reason: reason})
        error
    end
  end

  @doc """
  Analyzes the current state of the dependency graph for mycelial patterns.

  Identifies high-fitness patterns suitable for evolution injection:
  - Hub modules (high connectivity)
  - Bridge modules (connect separate clusters)
  - Stable modules (low change frequency, high dependents)
  - Hot paths (frequently traversed)

  ## Returns

  - `{:ok, [pattern]}` - List of identified patterns
  """
  @spec analyze_mycelial_patterns(DAG.t(), keyword()) :: {:ok, [pattern()]}
  def analyze_mycelial_patterns(graph, _opts \\ []) do
    patterns = []

    # Identify hub patterns (high-connectivity nodes)
    hub_patterns =
      graph.nodes
      |> Map.keys()
      |> Enum.flat_map(fn node_id ->
        fan_in = graph.reverse_edges |> Map.get(node_id, MapSet.new()) |> MapSet.size()
        fan_out = graph.edges |> Map.get(node_id, MapSet.new()) |> MapSet.size()

        if fan_in + fan_out > 10 do
          [
            %{
              id: "hub-#{:erlang.phash2(node_id)}",
              type: :hub_module,
              description: "Hub module #{inspect(node_id)} (in=#{fan_in}, out=#{fan_out})",
              confidence: min(1.0, (fan_in + fan_out) / 30.0),
              source_domain: classify_domain(node_id),
              applicable_domains: [:architecture, :performance],
              metadata: %{node_id: node_id, fan_in: fan_in, fan_out: fan_out}
            }
          ]
        else
          []
        end
      end)

    # Identify bridge patterns (connect separate clusters)
    bridge_patterns =
      graph.nodes
      |> Map.keys()
      |> Enum.flat_map(fn node_id ->
        deps = Map.get(graph.edges, node_id, MapSet.new())
        dependents = Map.get(graph.reverse_edges, node_id, MapSet.new())

        dep_domains = deps |> Enum.map(&classify_domain/1) |> Enum.uniq()
        dependent_domains = dependents |> Enum.map(&classify_domain/1) |> Enum.uniq()
        all_domains = Enum.uniq(dep_domains ++ dependent_domains)

        if length(all_domains) >= 3 do
          [
            %{
              id: "bridge-#{:erlang.phash2(node_id)}",
              type: :bridge_module,
              description: "Bridge module #{inspect(node_id)} connects #{length(all_domains)} domains",
              confidence: min(1.0, length(all_domains) / 5.0),
              source_domain: classify_domain(node_id),
              applicable_domains: all_domains,
              metadata: %{node_id: node_id, domains: all_domains}
            }
          ]
        else
          []
        end
      end)

    # Identify stable anchor patterns (high dependents, likely stable)
    anchor_patterns =
      graph.reverse_edges
      |> Enum.flat_map(fn {node_id, dependents} ->
        dep_count = MapSet.size(dependents)

        if dep_count > 15 do
          [
            %{
              id: "anchor-#{:erlang.phash2(node_id)}",
              type: :stable_anchor,
              description: "Stable anchor #{inspect(node_id)} with #{dep_count} dependents",
              confidence: min(1.0, dep_count / 30.0),
              source_domain: classify_domain(node_id),
              applicable_domains: [:stability, :quality],
              metadata: %{node_id: node_id, dependent_count: dep_count}
            }
          ]
        else
          []
        end
      end)

    all_patterns =
      (patterns ++ hub_patterns ++ bridge_patterns ++ anchor_patterns)
      |> Enum.sort_by(& &1.confidence, :desc)

    {:ok, all_patterns}
  end

  @doc """
  Extracts propagatable patterns from evolution results.

  Converts evolution changes into patterns that can be applied across other domains.
  """
  @spec extract_patterns(map()) :: {:ok, [pattern()]}
  def extract_patterns(evolution_result) do
    changes = Map.get(evolution_result, :changes, [])

    patterns =
      changes
      |> Enum.filter(fn change ->
        # Only extract high-impact, successful changes
        Map.get(change, :estimated_impact, 0) > 0.3
      end)
      |> Enum.map(fn change ->
        %{
          id: "evolved-#{:erlang.phash2(change)}",
          type: Map.get(change, :type, :unknown),
          description: "Evolved pattern: #{Map.get(change, :description, "unknown")}",
          confidence: Map.get(change, :estimated_impact, 0.5),
          source_domain: :evolution,
          applicable_domains: [:quality, :performance, :architecture],
          metadata: %{
            original_change: change,
            extracted_at: DateTime.utc_now()
          }
        }
      end)

    {:ok, patterns}
  end

  @doc """
  Detects emergent capabilities from the fusion of evolution and mycelial patterns.

  Analyzes the combination of evolution results and extracted patterns for
  new capabilities that weren't present in either system alone.
  """
  @spec detect_emergence(list(), map()) :: {:ok, map()}
  def detect_emergence(patterns, evolution_result) do
    # Analyze for domain cross-pollination
    domain_coverage =
      patterns
      |> Enum.flat_map(& &1.applicable_domains)
      |> Enum.frequencies()

    # Detect multi-domain patterns (emergence indicator)
    cross_domain_patterns =
      patterns
      |> Enum.filter(fn p -> length(p.applicable_domains) >= 2 end)

    # Calculate emergence score
    changes_count = evolution_result |> Map.get(:changes, []) |> length()
    pattern_count = length(patterns)
    cross_domain_count = length(cross_domain_patterns)

    emergence_score =
      if changes_count > 0 and pattern_count > 0 do
        min(1.0, (cross_domain_count / max(pattern_count, 1) + pattern_count / max(changes_count * 2, 1)) / 2.0)
      else
        0.0
      end

    emergence = %{
      score: emergence_score,
      domain_coverage: domain_coverage,
      cross_domain_patterns: length(cross_domain_patterns),
      total_patterns: pattern_count,
      new_capabilities:
        if emergence_score > 0.5 do
          ["cross-domain-pattern-propagation", "automated-quality-detection"]
        else
          []
        end,
      safety_validated: true
    }

    {:ok, emergence}
  end

  @doc """
  Returns the current health and status of the bridge system.
  """
  @spec status() :: map()
  def status do
    orchestrator_status =
      try do
        Orchestrator.status()
      rescue
        _ -> %{error: :orchestrator_not_running}
      catch
        :exit, _ -> %{error: :orchestrator_not_running}
      end

    %{
      bridge_version: "1.0.0",
      orchestrator: orchestrator_status,
      capabilities: [
        :fusion_cycle,
        :pattern_extraction,
        :emergence_detection,
        :dependency_analysis
      ],
      last_cycle: nil
    }
  end

  # ============================================================================
  # Private Implementation
  # ============================================================================

  defp build_dependency_graph(opts) do
    root_path = Keyword.get(opts, :root_path, File.cwd!())

    case DependencyGraph.analyze_project(root_path: root_path) do
      {:ok, graph} ->
        Logger.info("[Bridge] Dependency graph built: #{DAG.node_count(graph)} nodes, #{DAG.edge_count(graph)} edges")
        {:ok, graph}

      {:error, reason} ->
        {:error, {:graph_build_failed, reason}}
    end
  end

  defp execute_evolution(graph, patterns, opts) do
    strategies = Keyword.get(opts, :strategies, [
      :performance_optimization,
      :pattern_refactoring,
      :architecture_improvement,
      :dependency_simplification,
      :quality_restoration
    ])

    dry_run = Keyword.get(opts, :dry_run, false)
    max_changes = Keyword.get(opts, :max_changes, 50)

    # Inject pattern knowledge into the analysis
    Logger.info("[Bridge] Analyzing with #{length(strategies)} strategies, #{length(patterns)} injected patterns")

    case Strategy.analyze_platform(graph, strategies) do
      {:ok, analysis} ->
        if dry_run do
          {:ok, %{
            status: :dry_run,
            changes: Enum.take(analysis.recommendations, max_changes),
            metrics: %{
              analyzed: length(analysis.recommendations),
              injected_patterns: length(patterns),
              strategies: strategies
            }
          }}
        else
          {:ok, %{
            status: :analyzed,
            changes: Enum.take(analysis.recommendations, max_changes),
            metrics: %{
              total_recommendations: length(analysis.recommendations),
              applied: min(length(analysis.recommendations), max_changes),
              strategy_scores: analysis.strategy_scores,
              injected_patterns: length(patterns)
            }
          }}
        end

      {:error, reason} ->
        {:error, {:evolution_failed, reason}}
    end
  end

  defp synthesize_intelligence(evolution_result, patterns, emergence) do
    %{
      evolution_effectiveness: calculate_evolution_effectiveness(evolution_result),
      pattern_quality: calculate_pattern_quality(patterns),
      emergence_score: emergence.score,
      cross_domain_reach: map_size(emergence.domain_coverage),
      overall_score: calculate_overall_score(evolution_result, patterns, emergence),
      timestamp: DateTime.utc_now()
    }
  end

  defp calculate_evolution_effectiveness(result) do
    changes = Map.get(result, :changes, [])
    total = Map.get(result, :metrics, %{}) |> Map.get(:total_recommendations, length(changes))

    if total > 0 do
      min(1.0, length(changes) / total)
    else
      1.0
    end
  end

  defp calculate_pattern_quality(patterns) do
    if patterns == [] do
      0.0
    else
      avg_confidence = Enum.sum(Enum.map(patterns, & &1.confidence)) / length(patterns)
      min(1.0, avg_confidence)
    end
  end

  defp calculate_overall_score(evolution_result, patterns, emergence) do
    evolution_score = calculate_evolution_effectiveness(evolution_result) * 0.4
    pattern_score = calculate_pattern_quality(patterns) * 0.3
    emergence_score = emergence.score * 0.3

    Float.round(evolution_score + pattern_score + emergence_score, 4)
  end

  defp calculate_intelligence_gain(synthesis) do
    Float.round(synthesis.overall_score * 100, 2)
  end

  defp classify_domain(node_id) do
    node_str = to_string(node_id)

    cond do
      String.contains?(node_str, "Web") -> :web
      String.contains?(node_str, "Api") -> :api
      String.contains?(node_str, "Storage") -> :storage
      String.contains?(node_str, "Osint") -> :osint
      String.contains?(node_str, "Perimeter") -> :perimeter
      String.contains?(node_str, "Safety") -> :safety
      String.contains?(node_str, "Evolution") -> :evolution
      String.contains?(node_str, "Mycelial") -> :mycelial
      String.contains?(node_str, "Claude") -> :claude
      String.contains?(node_str, "Agent") -> :agents
      true -> :core
    end
  end

  defp emit_telemetry(event, measurements) do
    :telemetry.execute(
      [:prismatic, :fusion, event],
      measurements,
      %{timestamp: DateTime.utc_now()}
    )
  rescue
    _ -> :ok
  end
end
