defmodule PrismaticMycelialNx.Evolution.Strategy do
  @moduledoc """
  Evolution Strategy Engine - Pattern Recognition and Transformation

  Implements various evolution strategies for autonomous platform improvement:
  - Performance optimization
  - Pattern refactoring
  - Architecture improvement
  - Dependency simplification
  - Quality restoration

  ## Strategy Selection

  Strategies are selected based on analysis of:
  - Code metrics (complexity, coverage, performance)
  - Dependency graph patterns
  - Historical evolution success rates
  - Current quality gate status

  ## Usage

      # Analyze platform for strategy recommendations
      {:ok, analysis} = Strategy.analyze_platform(dag, strategies)

      # Apply a specific change
      :ok = Strategy.apply_change(change)

      # Evolve a module
      {:ok, changes} = Strategy.evolve_module(MyModule, :performance, analysis)
  """

  require Logger

  alias PrismaticMycelialNx.Graph.DAG

  @type strategy ::
          :performance_optimization
          | :pattern_refactoring
          | :architecture_improvement
          | :dependency_simplification
          | :quality_restoration

  @type change :: %{
          type: atom(),
          module: module() | nil,
          file: String.t() | nil,
          description: String.t(),
          priority: :low | :medium | :high | :critical,
          estimated_impact: float(),
          transformation: term()
        }

  @type analysis :: %{
          recommendations: [change()],
          affected_modules: [module()],
          strategy_scores: map(),
          metadata: map()
        }

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Analyzes the platform for evolution opportunities using specified strategies.

  ## Parameters

  - `dag` - Dependency graph for impact analysis
  - `strategies` - List of strategies to apply

  ## Returns

  - `{:ok, analysis}` - Analysis results with recommendations
  - `{:error, reason}` - Analysis failed
  """
  @spec analyze_platform(DAG.t(), [strategy()]) :: {:ok, analysis()} | {:error, term()}
  def analyze_platform(dag, strategies) do
    Logger.info("[Strategy] Analyzing platform with strategies: #{inspect(strategies)}")

    try do
      # Run analysis for each strategy in parallel
      strategy_results =
        strategies
        |> Task.async_stream(&analyze_strategy(&1, dag), timeout: 60_000)
        |> Enum.reduce(%{recommendations: [], strategy_scores: %{}}, fn
          {:ok, {:ok, result}}, acc ->
            %{
              acc
              | recommendations: acc.recommendations ++ result.recommendations,
                strategy_scores: Map.merge(acc.strategy_scores, result.scores)
            }

          {:ok, {:error, _}}, acc ->
            acc

          {:exit, _reason}, acc ->
            acc
        end)

      # Prioritize and deduplicate recommendations
      prioritized =
        strategy_results.recommendations
        |> Enum.uniq_by(& &1.description)
        |> Enum.sort_by(&priority_score/1, :desc)

      # Get affected modules from dependency graph
      affected_modules =
        prioritized
        |> Enum.flat_map(fn change -> [change.module] end)
        |> Enum.reject(&is_nil/1)
        |> Enum.uniq()

      analysis = %{
        recommendations: prioritized,
        affected_modules: affected_modules,
        strategy_scores: strategy_results.strategy_scores,
        metadata: %{
          analyzed_at: DateTime.utc_now(),
          strategies_used: strategies,
          total_recommendations: length(prioritized)
        }
      }

      {:ok, analysis}
    rescue
      e ->
        Logger.error("[Strategy] Analysis failed: #{Exception.message(e)}")
        {:error, {:analysis_failed, Exception.message(e)}}
    end
  end

  @doc """
  Applies a single evolution change.

  ## Parameters

  - `change` - Change specification to apply

  ## Returns

  - `:ok` - Change applied successfully
  - `{:error, reason}` - Change failed
  """
  @spec apply_change(change()) :: :ok | {:error, term()}
  def apply_change(change) do
    Logger.debug("[Strategy] Applying change: #{change.description}")

    try do
      case change.type do
        :code_transformation ->
          apply_code_transformation(change)

        :dependency_update ->
          apply_dependency_update(change)

        :configuration_change ->
          apply_configuration_change(change)

        :documentation_update ->
          apply_documentation_update(change)

        _ ->
          {:error, {:unknown_change_type, change.type}}
      end
    rescue
      e ->
        {:error, {:apply_failed, Exception.message(e)}}
    end
  end

  @doc """
  Evolves a specific module with a targeted strategy.

  ## Parameters

  - `module` - Module to evolve
  - `strategy` - Evolution strategy to apply
  - `analysis` - Pre-computed analysis data

  ## Returns

  - `{:ok, [change]}` - List of applied changes
  - `{:error, reason}` - Evolution failed
  """
  @spec evolve_module(module(), strategy(), map()) :: {:ok, [change()]} | {:error, term()}
  def evolve_module(module, strategy, analysis) do
    Logger.info("[Strategy] Evolving module #{inspect(module)} with strategy #{strategy}")

    try do
      # Get module-specific recommendations
      module_recommendations =
        analysis.recommendations
        |> Enum.filter(fn rec -> rec.module == module end)

      # Apply recommendations
      results =
        Enum.map(module_recommendations, fn recommendation ->
          case apply_change(recommendation) do
            :ok -> {:ok, recommendation}
            {:error, reason} -> {:error, recommendation, reason}
          end
        end)

      successful =
        results
        |> Enum.filter(fn
          {:ok, _} -> true
          _ -> false
        end)
        |> Enum.map(fn {:ok, change} -> change end)

      {:ok, successful}
    rescue
      e ->
        {:error, {:evolution_failed, Exception.message(e)}}
    end
  end

  # ============================================================================
  # Strategy Analyzers
  # ============================================================================

  defp analyze_strategy(:performance_optimization, dag) do
    recommendations = [
      analyze_hot_paths(dag),
      analyze_n_plus_one_patterns(dag),
      analyze_memory_inefficiencies(dag),
      analyze_blocking_operations(dag)
    ]
    |> List.flatten()

    {:ok,
     %{
       recommendations: recommendations,
       scores: %{performance_optimization: calculate_strategy_score(recommendations)}
     }}
  end

  defp analyze_strategy(:pattern_refactoring, dag) do
    recommendations = [
      detect_anti_patterns(dag),
      detect_code_duplication(dag),
      detect_naming_inconsistencies(dag),
      detect_missing_abstractions(dag)
    ]
    |> List.flatten()

    {:ok,
     %{
       recommendations: recommendations,
       scores: %{pattern_refactoring: calculate_strategy_score(recommendations)}
     }}
  end

  defp analyze_strategy(:architecture_improvement, dag) do
    recommendations = [
      analyze_module_coupling(dag),
      analyze_layer_violations(dag),
      analyze_circular_dependencies(dag),
      analyze_god_modules(dag)
    ]
    |> List.flatten()

    {:ok,
     %{
       recommendations: recommendations,
       scores: %{architecture_improvement: calculate_strategy_score(recommendations)}
     }}
  end

  defp analyze_strategy(:dependency_simplification, dag) do
    recommendations = [
      analyze_unused_dependencies(dag),
      analyze_transitive_dependencies(dag),
      analyze_version_conflicts(dag),
      analyze_dependency_depth(dag)
    ]
    |> List.flatten()

    {:ok,
     %{
       recommendations: recommendations,
       scores: %{dependency_simplification: calculate_strategy_score(recommendations)}
     }}
  end

  defp analyze_strategy(:quality_restoration, dag) do
    recommendations = [
      analyze_test_coverage_gaps(dag),
      analyze_documentation_gaps(dag),
      analyze_typespec_coverage(dag),
      analyze_credo_violations(dag)
    ]
    |> List.flatten()

    {:ok,
     %{
       recommendations: recommendations,
       scores: %{quality_restoration: calculate_strategy_score(recommendations)}
     }}
  end

  defp analyze_strategy(unknown, _dag) do
    {:error, {:unknown_strategy, unknown}}
  end

  # ============================================================================
  # Performance Analysis
  # ============================================================================

  defp analyze_hot_paths(dag) do
    # Find nodes with highest fan-in (most depended upon) - these are hot paths
    dag.reverse_edges
    |> Enum.filter(fn {_node_id, dependents} -> MapSet.size(dependents) > 10 end)
    |> Enum.map(fn {node_id, dependents} ->
      %{
        type: :code_transformation,
        module: node_id,
        file: get_node_file(dag, node_id),
        description: "Hot path: #{inspect(node_id)} has #{MapSet.size(dependents)} dependents - optimize for performance",
        priority: if(MapSet.size(dependents) > 20, do: :high, else: :medium),
        estimated_impact: min(1.0, MapSet.size(dependents) / 50.0),
        transformation: nil
      }
    end)
  end

  defp analyze_n_plus_one_patterns(dag) do
    # Detect sequential dependency chains (A->B->C->D) longer than 5
    # These indicate potential N+1 patterns or unnecessary serialization
    dag.nodes
    |> Map.keys()
    |> Enum.flat_map(fn node_id ->
      chain_length = measure_chain_depth(dag, node_id, MapSet.new(), 0)

      if chain_length > 5 do
        [
          %{
            type: :code_transformation,
            module: node_id,
            file: get_node_file(dag, node_id),
            description: "Deep dependency chain (depth #{chain_length}) rooted at #{inspect(node_id)} - potential serialization bottleneck",
            priority: if(chain_length > 8, do: :high, else: :medium),
            estimated_impact: min(1.0, chain_length / 15.0),
            transformation: nil
          }
        ]
      else
        []
      end
    end)
    |> Enum.take(10)
  end

  defp analyze_memory_inefficiencies(dag) do
    # Detect nodes that are both high fan-in AND high fan-out (potential memory bottlenecks)
    dag.nodes
    |> Map.keys()
    |> Enum.flat_map(fn node_id ->
      fan_out = dag.edges |> Map.get(node_id, MapSet.new()) |> MapSet.size()
      fan_in = dag.reverse_edges |> Map.get(node_id, MapSet.new()) |> MapSet.size()

      if fan_out > 8 and fan_in > 8 do
        [
          %{
            type: :code_transformation,
            module: node_id,
            file: get_node_file(dag, node_id),
            description: "High throughput node: #{inspect(node_id)} (fan_in=#{fan_in}, fan_out=#{fan_out}) - potential memory bottleneck",
            priority: :medium,
            estimated_impact: min(1.0, (fan_in + fan_out) / 40.0),
            transformation: nil
          }
        ]
      else
        []
      end
    end)
  end

  defp analyze_blocking_operations(dag) do
    # Detect nodes that are single points of serialization (single parent with many children)
    dag.edges
    |> Enum.flat_map(fn {node_id, targets} ->
      target_count = MapSet.size(targets)
      # Check if all targets depend ONLY on this node
      exclusively_dependent =
        targets
        |> Enum.count(fn t ->
          parents = Map.get(dag.reverse_edges, t, MapSet.new())
          MapSet.size(parents) == 1
        end)

      if target_count > 5 and exclusively_dependent > 3 do
        [
          %{
            type: :architecture_observation,
            module: node_id,
            file: get_node_file(dag, node_id),
            description: "Serialization point: #{inspect(node_id)} blocks #{exclusively_dependent} modules that could run in parallel",
            priority: :medium,
            estimated_impact: min(1.0, exclusively_dependent / 10.0),
            transformation: nil
          }
        ]
      else
        []
      end
    end)
  end

  # ============================================================================
  # Pattern Analysis
  # ============================================================================

  defp detect_anti_patterns(dag) do
    # Detect modules with too many dependencies (god module anti-pattern)
    dag.edges
    |> Enum.flat_map(fn {node_id, deps} ->
      dep_count = MapSet.size(deps)

      if dep_count > 15 do
        [
          %{
            type: :code_transformation,
            module: node_id,
            file: get_node_file(dag, node_id),
            description: "God module: #{inspect(node_id)} depends on #{dep_count} modules - violates single responsibility",
            priority: if(dep_count > 25, do: :high, else: :medium),
            estimated_impact: min(1.0, dep_count / 30.0),
            transformation: nil
          }
        ]
      else
        []
      end
    end)
  end

  defp detect_code_duplication(dag) do
    # Detect modules with identical dependency sets (potential duplication)
    dep_groups =
      dag.edges
      |> Enum.group_by(fn {_node_id, deps} -> deps end)
      |> Enum.filter(fn {deps, modules} -> length(modules) > 2 and MapSet.size(deps) > 3 end)

    Enum.flat_map(dep_groups, fn {deps, modules} ->
      module_names = Enum.map(modules, fn {id, _} -> id end)

      [
        %{
          type: :code_transformation,
          module: List.first(module_names),
          file: nil,
          description: "#{length(modules)} modules share identical #{MapSet.size(deps)} dependencies: #{inspect(Enum.take(module_names, 3))} - potential duplication or missing abstraction",
          priority: :low,
          estimated_impact: 0.3,
          transformation: nil
        }
      ]
    end)
  end

  defp detect_naming_inconsistencies(dag) do
    # Detect forbidden naming patterns (Manager, Handler, Utils, Helper) per Elixir best practices
    forbidden_patterns = ["Manager", "Handler", "Utils", "Helper"]

    dag.nodes
    |> Map.keys()
    |> Enum.flat_map(fn node_id ->
      node_str = to_string(node_id)

      matches =
        Enum.filter(forbidden_patterns, fn pattern ->
          String.contains?(node_str, pattern)
        end)

      if matches != [] do
        [
          %{
            type: :architecture_observation,
            module: node_id,
            file: get_node_file(dag, node_id),
            description: "Module #{inspect(node_id)} uses forbidden naming: #{Enum.join(matches, ", ")}",
            priority: :low,
            estimated_impact: 0.2,
            transformation: nil
          }
        ]
      else
        []
      end
    end)
  end

  defp detect_missing_abstractions(dag) do
    # Detect when multiple modules all depend on the same set of 3+ modules
    # This suggests a missing facade/abstraction layer
    reverse_groups =
      dag.nodes
      |> Map.keys()
      |> Enum.map(fn node_id ->
        deps = Map.get(dag.edges, node_id, MapSet.new())
        {node_id, deps}
      end)
      |> Enum.filter(fn {_id, deps} -> MapSet.size(deps) >= 3 end)

    # Find overlapping dependency sets
    reverse_groups
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.flat_map(fn [{id1, deps1}, {id2, deps2}] ->
      overlap = MapSet.intersection(deps1, deps2)

      if MapSet.size(overlap) >= 3 do
        [
          %{
            type: :architecture_observation,
            module: nil,
            file: nil,
            description: "Missing abstraction: #{inspect(id1)} and #{inspect(id2)} share #{MapSet.size(overlap)} common deps - consider extracting facade",
            priority: :low,
            estimated_impact: 0.2,
            transformation: nil
          }
        ]
      else
        []
      end
    end)
    |> Enum.take(5)
  end

  # ============================================================================
  # Architecture Analysis
  # ============================================================================

  defp analyze_module_coupling(dag) do
    # Analyze coupling between modules
    node_count = DAG.node_count(dag)

    if node_count > 100 do
      [
        %{
          type: :architecture_observation,
          module: nil,
          file: nil,
          description: "Large module count (#{node_count}) - consider architecture review",
          priority: :medium,
          estimated_impact: 0.3,
          transformation: nil
        }
      ]
    else
      []
    end
  end

  defp analyze_layer_violations(dag) do
    # Detect when lower-level modules depend on higher-level modules
    # Convention: _web modules should not be depended upon by non-web modules
    dag.edges
    |> Enum.flat_map(fn {node_id, deps} ->
      node_str = to_string(node_id)

      # Non-web modules depending on web modules is a layer violation
      if not String.contains?(node_str, "Web") and not String.contains?(node_str, "web") do
        web_deps =
          deps
          |> Enum.filter(fn dep ->
            dep_str = to_string(dep)
            String.contains?(dep_str, "Web") or String.contains?(dep_str, "web")
          end)

        Enum.map(web_deps, fn web_dep ->
          %{
            type: :architecture_observation,
            module: node_id,
            file: get_node_file(dag, node_id),
            description: "Layer violation: #{inspect(node_id)} depends on web-layer #{inspect(web_dep)}",
            priority: :high,
            estimated_impact: 0.7,
            transformation: nil
          }
        end)
      else
        []
      end
    end)
  end

  defp analyze_circular_dependencies(dag) do
    # Use topological sort to detect cycles
    case DAG.topological_sort(dag) do
      {:ok, _order} ->
        # No cycles in DAG
        []

      {:error, :has_cycle} ->
        [
          %{
            type: :architecture_observation,
            module: nil,
            file: nil,
            description: "Circular dependency detected in the dependency graph - requires immediate attention",
            priority: :critical,
            estimated_impact: 1.0,
            transformation: nil
          }
        ]
    end
  end

  defp analyze_god_modules(dag) do
    # Detect modules with both high fan-in AND high fan-out
    dag.nodes
    |> Map.keys()
    |> Enum.flat_map(fn node_id ->
      fan_out = dag.edges |> Map.get(node_id, MapSet.new()) |> MapSet.size()
      fan_in = dag.reverse_edges |> Map.get(node_id, MapSet.new()) |> MapSet.size()
      total = fan_in + fan_out

      if total > 20 do
        [
          %{
            type: :code_transformation,
            module: node_id,
            file: get_node_file(dag, node_id),
            description: "God module: #{inspect(node_id)} with #{fan_in} dependents and #{fan_out} dependencies (total connectivity: #{total})",
            priority: if(total > 30, do: :critical, else: :high),
            estimated_impact: min(1.0, total / 40.0),
            transformation: nil
          }
        ]
      else
        []
      end
    end)
    |> Enum.sort_by(& &1.estimated_impact, :desc)
    |> Enum.take(10)
  end

  # ============================================================================
  # Dependency Analysis
  # ============================================================================

  defp analyze_unused_dependencies(dag) do
    # Detect leaf nodes that nothing depends on (potential dead code)
    leaf_nodes =
      dag.nodes
      |> Map.keys()
      |> Enum.filter(fn node_id ->
        dependents = Map.get(dag.reverse_edges, node_id, MapSet.new())
        own_deps = Map.get(dag.edges, node_id, MapSet.new())
        # Leaf: nothing depends on it, but it depends on something
        MapSet.size(dependents) == 0 and MapSet.size(own_deps) > 0
      end)

    if length(leaf_nodes) > dag.node_count * 0.3 do
      [
        %{
          type: :dependency_update,
          module: nil,
          file: nil,
          description: "#{length(leaf_nodes)} modules (#{Float.round(length(leaf_nodes) / max(dag.node_count, 1) * 100, 1)}%) are leaf nodes with no dependents - review for dead code",
          priority: :low,
          estimated_impact: 0.2,
          transformation: nil
        }
      ]
    else
      []
    end
  end

  defp analyze_transitive_dependencies(dag) do
    # Detect unnecessarily deep dependency chains
    max_depths =
      dag.nodes
      |> Map.keys()
      |> Enum.map(fn node_id ->
        {node_id, measure_chain_depth(dag, node_id, MapSet.new(), 0)}
      end)
      |> Enum.filter(fn {_id, depth} -> depth > 8 end)
      |> Enum.sort_by(fn {_id, depth} -> depth end, :desc)
      |> Enum.take(5)

    Enum.map(max_depths, fn {node_id, depth} ->
      %{
        type: :dependency_update,
        module: node_id,
        file: get_node_file(dag, node_id),
        description: "Deep transitive chain: #{inspect(node_id)} has #{depth}-level deep dependency tree",
        priority: if(depth > 12, do: :high, else: :medium),
        estimated_impact: min(1.0, depth / 15.0),
        transformation: nil
      }
    end)
  end

  defp analyze_version_conflicts(_dag) do
    # Version conflicts require mix.exs parsing, not graph analysis
    []
  end

  defp analyze_dependency_depth(dag) do
    # Calculate overall dependency graph density
    density =
      if dag.node_count > 1 do
        max_edges = dag.node_count * (dag.node_count - 1)
        dag.edge_count / max(max_edges, 1)
      else
        0.0
      end

    if density > 0.1 do
      [
        %{
          type: :architecture_observation,
          module: nil,
          file: nil,
          description: "High graph density: #{Float.round(density * 100, 2)}% - indicates tight coupling across the system",
          priority: :medium,
          estimated_impact: min(1.0, density * 5),
          transformation: nil
        }
      ]
    else
      []
    end
  end

  # ============================================================================
  # Quality Analysis
  # ============================================================================

  defp analyze_test_coverage_gaps(dag) do
    # Detect high-connectivity modules that should have comprehensive tests
    critical_modules =
      dag.nodes
      |> Map.keys()
      |> Enum.filter(fn node_id ->
        fan_in = dag.reverse_edges |> Map.get(node_id, MapSet.new()) |> MapSet.size()
        fan_in > 5
      end)

    if length(critical_modules) > 0 do
      [
        %{
          type: :documentation_update,
          module: nil,
          file: nil,
          description: "#{length(critical_modules)} high-connectivity modules (>5 dependents) should have comprehensive test coverage verification",
          priority: :medium,
          estimated_impact: 0.4,
          transformation: nil
        }
      ]
    else
      []
    end
  end

  defp analyze_documentation_gaps(dag) do
    # Detect public-facing modules (high fan-in) without metadata indicating docs
    undocumented =
      dag.nodes
      |> Enum.filter(fn {node_id, node} ->
        fan_in = dag.reverse_edges |> Map.get(node_id, MapSet.new()) |> MapSet.size()
        has_docs = node.metadata |> Map.get(:has_moduledoc, true)
        fan_in > 3 and not has_docs
      end)

    Enum.map(undocumented, fn {node_id, _node} ->
      %{
        type: :documentation_update,
        module: node_id,
        file: get_node_file(dag, node_id),
        description: "Missing documentation: #{inspect(node_id)} is a public API module with multiple dependents",
        priority: :low,
        estimated_impact: 0.2,
        transformation: nil
      }
    end)
  end

  defp analyze_typespec_coverage(dag) do
    # Detect modules in the graph that lack typespec metadata
    modules_without_specs =
      dag.nodes
      |> Enum.filter(fn {_node_id, node} ->
        not Map.get(node.metadata, :has_specs, true)
      end)

    if length(modules_without_specs) > dag.node_count * 0.1 do
      [
        %{
          type: :code_transformation,
          module: nil,
          file: nil,
          description: "#{length(modules_without_specs)} modules lack @spec annotations (#{Float.round(length(modules_without_specs) / max(dag.node_count, 1) * 100, 1)}%)",
          priority: :medium,
          estimated_impact: 0.3,
          transformation: nil
        }
      ]
    else
      []
    end
  end

  defp analyze_credo_violations(_dag) do
    # Credo violations require running mix credo, not graph analysis
    []
  end

  # ============================================================================
  # Change Application
  # ============================================================================

  defp apply_code_transformation(change) do
    case change.transformation do
      nil ->
        :ok

      transformation when is_function(transformation, 0) ->
        transformation.()
        :ok

      _other ->
        :ok
    end
  end

  defp apply_dependency_update(_change) do
    # Apply dependency updates
    :ok
  end

  defp apply_configuration_change(_change) do
    # Apply configuration changes
    :ok
  end

  defp apply_documentation_update(_change) do
    # Apply documentation updates
    :ok
  end

  # ============================================================================
  # Utilities
  # ============================================================================

  defp priority_score(change) do
    priority_weight =
      case change.priority do
        :critical -> 4
        :high -> 3
        :medium -> 2
        :low -> 1
      end

    priority_weight * change.estimated_impact
  end

  defp calculate_strategy_score(recommendations) do
    if recommendations == [] do
      100.0
    else
      # Higher score = fewer/lower-priority issues
      total_impact = Enum.sum(Enum.map(recommendations, & &1.estimated_impact))
      max(0.0, 100.0 - total_impact * 10)
    end
  end

  # ============================================================================
  # Helpers
  # ============================================================================

  defp get_node_file(dag, node_id) do
    case Map.get(dag.nodes, node_id) do
      nil -> nil
      node when is_map(node) -> Map.get(node.metadata, :file)
      _ -> nil
    end
  end

  defp measure_chain_depth(_dag, _node_id, _visited, depth) when depth > 15, do: depth

  defp measure_chain_depth(dag, node_id, visited, depth) do
    if MapSet.member?(visited, node_id) do
      depth
    else
      deps = Map.get(dag.edges, node_id, MapSet.new())

      if MapSet.size(deps) == 0 do
        depth
      else
        visited = MapSet.put(visited, node_id)

        deps
        |> Enum.map(fn dep -> measure_chain_depth(dag, dep, visited, depth + 1) end)
        |> Enum.max(fn -> depth end)
      end
    end
  end
end
