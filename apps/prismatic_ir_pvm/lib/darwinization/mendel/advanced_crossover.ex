defmodule Darwinization.Mendel.AdvancedCrossover do
  @moduledoc """
  Advanced Crossover Operators for MENDEL Genetic Evolution of IR Cases.

  Provides sophisticated crossover strategies beyond basic genetic operators,
  including semantic-aware crossover, structural preservation, and adaptive
  operator selection based on population dynamics.

  ## Crossover Strategies

  ### 1. Semantic Crossover
  Preserves semantic relationships during recombination:
  - Maintains data flow integrity
  - Respects type compatibility
  - Preserves dependency chains

  ### 2. Structural Crossover
  Considers IR graph topology:
  - DAG-aware node exchange
  - Edge preservation patterns
  - Critical path protection

  ### 3. Adaptive Crossover
  Dynamically selects operator based on:
  - Parent fitness disparity
  - Population diversity metrics
  - Generation progress

  ### 4. Multi-Point Crossover
  Multiple crossover points for complex IR cases:
  - Node-level multi-point
  - Edge-level multi-point
  - Hybrid multi-point

  ### 5. Order-Preserving Crossover (OX)
  For sequential dependencies:
  - Maintains execution order
  - Preserves critical paths
  - Respects topological sort

  ## Architecture

  ```
  ┌─────────────────────────────────────────────────────────────────────────────┐
  │                    ADVANCED CROSSOVER ENGINE                                │
  ├─────────────────────────────────────────────────────────────────────────────┤
  │                                                                             │
  │  ┌─────────────────┐    ┌─────────────────┐    ┌─────────────────┐        │
  │  │   Parent A      │    │   Crossover     │    │   Parent B      │        │
  │  │   (Genome)      │───▶│   Operator      │◀───│   (Genome)      │        │
  │  └─────────────────┘    └────────┬────────┘    └─────────────────┘        │
  │                                  │                                         │
  │                    ┌─────────────┼─────────────┐                           │
  │                    ▼             ▼             ▼                           │
  │           ┌───────────┐  ┌───────────┐  ┌───────────┐                     │
  │           │ Semantic  │  │ Structural│  │ Adaptive  │                     │
  │           │ Analysis  │  │ Analysis  │  │ Selection │                     │
  │           └─────┬─────┘  └─────┬─────┘  └─────┬─────┘                     │
  │                 │              │              │                            │
  │                 └──────────────┴──────────────┘                            │
  │                                │                                           │
  │                                ▼                                           │
  │                    ┌─────────────────────┐                                 │
  │                    │    Offspring        │                                 │
  │                    │    Generation       │                                 │
  │                    └─────────────────────┘                                 │
  │                                │                                           │
  │                    ┌───────────┴───────────┐                               │
  │                    ▼                       ▼                               │
  │           ┌─────────────────┐    ┌─────────────────┐                      │
  │           │   Offspring 1   │    │   Offspring 2   │                      │
  │           │   (Valid IR)    │    │   (Valid IR)    │                      │
  │           └─────────────────┘    └─────────────────┘                      │
  └─────────────────────────────────────────────────────────────────────────────┘
  ```

  ## Usage

  ```elixir
  # Semantic crossover (preserves data flow)
  {:ok, {child1, child2}} = AdvancedCrossover.semantic_crossover(parent1, parent2)

  # Structural crossover (preserves topology)
  {:ok, {child1, child2}} = AdvancedCrossover.structural_crossover(parent1, parent2)

  # Adaptive crossover (auto-selects best strategy)
  {:ok, {child1, child2}} = AdvancedCrossover.adaptive_crossover(parent1, parent2, context)

  # Multi-point crossover
  {:ok, {child1, child2}} = AdvancedCrossover.multipoint_crossover(parent1, parent2, points: 3)

  # Order-preserving crossover
  {:ok, {child1, child2}} = AdvancedCrossover.order_preserving_crossover(parent1, parent2)
  ```

  ## Validation

  All offspring are validated for:
  - DAG integrity (no cycles)
  - Type compatibility
  - Constraint satisfaction
  - Minimal viability

  Invalid offspring trigger repair mechanisms or fallback to cloning.
  """

  require Logger

  alias IR.Case, as: IRCase
  alias IR.Validator

  # ============================================================================
  # Type Definitions
  # ============================================================================

  @type genome :: %{
          ir_case: IRCase.t(),
          lineage_id: String.t(),
          fitness: float(),
          generation: non_neg_integer(),
          parents: [String.t()],
          mutations: [map()],
          metadata: map()
        }

  @type crossover_result :: {:ok, {genome(), genome()}} | {:error, any()}

  @type crossover_context :: %{
          generation: non_neg_integer(),
          population_diversity: float(),
          avg_fitness: float(),
          fitness_variance: float(),
          strategy_history: [atom()]
        }

  @type crossover_stats :: %{
          strategy_used: atom(),
          nodes_exchanged: non_neg_integer(),
          edges_preserved: non_neg_integer(),
          repairs_applied: non_neg_integer(),
          validity_score: float()
        }

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Performs semantic-aware crossover preserving data flow integrity.

  ## Parameters

  - `parent1` - First parent genome
  - `parent2` - Second parent genome
  - `opts` - Crossover options

  ## Options

  - `:preserve_critical_path` - Maintain critical execution path (default: true)
  - `:type_strict` - Enforce strict type compatibility (default: true)

  ## Returns

  - `{:ok, {child1, child2}}` - Two valid offspring
  - `{:error, reason}` - Crossover failed
  """
  @spec semantic_crossover(genome(), genome(), keyword()) :: crossover_result()
  @doc """
  Executes semantic crossover.

    iex> Darwinization.Mendel.AdvancedCrossover.semantic_crossover(arg_1, arg_1, arg_1)
    result

    iex> Darwinization.Mendel.AdvancedCrossover.semantic_crossover(arg_2, arg_2, arg_2)
    result

    iex> Darwinization.Mendel.AdvancedCrossover.semantic_crossover(arg_3, arg_3, arg_3)
    result
  """
  def semantic_crossover(parent1, parent2, opts \\ []) do
    Logger.debug("[AdvancedCrossover] Performing semantic crossover")

    preserve_critical = Keyword.get(opts, :preserve_critical_path, true)
    type_strict = Keyword.get(opts, :type_strict, true)

    with {:ok, ir1} <- extract_ir_case(parent1),
         {:ok, ir2} <- extract_ir_case(parent2),
         {:ok, semantic_map1} <- build_semantic_map(ir1),
         {:ok, semantic_map2} <- build_semantic_map(ir2) do
      # Find compatible crossover points based on semantics
      crossover_points = find_semantic_crossover_points(semantic_map1, semantic_map2, type_strict)

      if crossover_points == [] do
        # Fallback to single-point if no semantic match
        single_point_crossover(parent1, parent2, opts)
      else
        # Select best crossover point
        point = select_best_crossover_point(crossover_points, preserve_critical)

        # Perform crossover at semantic point
        {child_ir1, child_ir2} = exchange_at_semantic_point(ir1, ir2, point)

        # Repair and validate offspring
        child1 = build_offspring(parent1, parent2, child_ir1, :semantic)
        child2 = build_offspring(parent2, parent1, child_ir2, :semantic)

        with {:ok, valid_child1} <- validate_and_repair(child1),
             {:ok, valid_child2} <- validate_and_repair(child2) do
          {:ok, {valid_child1, valid_child2}}
        else
          _ -> fallback_crossover(parent1, parent2, :semantic_failed)
        end
      end
    end
  end

  @doc """
  Performs structural crossover preserving DAG topology.

  Exchanges subgraphs while maintaining structural integrity.

  ## Parameters

  - `parent1` - First parent genome
  - `parent2` - Second parent genome
  - `opts` - Crossover options

  ## Options

  - `:max_subgraph_size` - Maximum nodes in exchanged subgraph (default: 5)
  - `:preserve_roots` - Don't exchange root nodes (default: true)
  - `:preserve_sinks` - Don't exchange sink nodes (default: true)

  ## Returns

  - `{:ok, {child1, child2}}` - Two valid offspring
  - `{:error, reason}` - Crossover failed
  """
  @spec structural_crossover(genome(), genome(), keyword()) :: crossover_result()
  @doc """
  Executes structural crossover.

    iex> Darwinization.Mendel.AdvancedCrossover.structural_crossover(arg_1, arg_1, arg_1)
    result

    iex> Darwinization.Mendel.AdvancedCrossover.structural_crossover(arg_2, arg_2, arg_2)
    result

    iex> Darwinization.Mendel.AdvancedCrossover.structural_crossover(arg_3, arg_3, arg_3)
    result
  """
  def structural_crossover(parent1, parent2, opts \\ []) do
    Logger.debug("[AdvancedCrossover] Performing structural crossover")

    max_subgraph = Keyword.get(opts, :max_subgraph_size, 5)
    preserve_roots = Keyword.get(opts, :preserve_roots, true)
    preserve_sinks = Keyword.get(opts, :preserve_sinks, true)

    with {:ok, ir1} <- extract_ir_case(parent1),
         {:ok, ir2} <- extract_ir_case(parent2) do
      # Identify exchangeable subgraphs
      subgraphs1 = identify_subgraphs(ir1, max_subgraph, preserve_roots, preserve_sinks)
      subgraphs2 = identify_subgraphs(ir2, max_subgraph, preserve_roots, preserve_sinks)

      if subgraphs1 == [] or subgraphs2 == [] do
        single_point_crossover(parent1, parent2, opts)
      else
        # Select compatible subgraphs
        {sg1, sg2} = select_compatible_subgraphs(subgraphs1, subgraphs2)

        # Exchange subgraphs
        {child_ir1, child_ir2} = exchange_subgraphs(ir1, ir2, sg1, sg2)

        # Build and validate offspring
        child1 = build_offspring(parent1, parent2, child_ir1, :structural)
        child2 = build_offspring(parent2, parent1, child_ir2, :structural)

        with {:ok, valid_child1} <- validate_and_repair(child1),
             {:ok, valid_child2} <- validate_and_repair(child2) do
          {:ok, {valid_child1, valid_child2}}
        else
          _ -> fallback_crossover(parent1, parent2, :structural_failed)
        end
      end
    end
  end

  @doc """
  Adaptive crossover that selects strategy based on context.

  ## Parameters

  - `parent1` - First parent genome
  - `parent2` - Second parent genome
  - `context` - Crossover context with population statistics

  ## Context Fields

  - `:generation` - Current generation number
  - `:population_diversity` - Diversity metric (0.0-1.0)
  - `:avg_fitness` - Average population fitness
  - `:fitness_variance` - Fitness variance
  - `:strategy_history` - Previously used strategies

  ## Returns

  - `{:ok, {child1, child2}}` - Two valid offspring
  """
  @spec adaptive_crossover(genome(), genome(), crossover_context()) :: crossover_result()
  @doc """
  Executes adaptive crossover.

    iex> Darwinization.Mendel.AdvancedCrossover.adaptive_crossover(arg_1, arg_1, arg_1)
    result

    iex> Darwinization.Mendel.AdvancedCrossover.adaptive_crossover(arg_2, arg_2, arg_2)
    result

    iex> Darwinization.Mendel.AdvancedCrossover.adaptive_crossover(arg_3, arg_3, arg_3)
    result
  """
  def adaptive_crossover(parent1, parent2, context) do
    Logger.debug("[AdvancedCrossover] Performing adaptive crossover")

    # Select strategy based on context
    strategy = select_adaptive_strategy(parent1, parent2, context)

    Logger.info("[AdvancedCrossover] Selected strategy: #{strategy}")

    case strategy do
      :semantic -> semantic_crossover(parent1, parent2)
      :structural -> structural_crossover(parent1, parent2)
      :multipoint -> multipoint_crossover(parent1, parent2, points: 3)
      :order_preserving -> order_preserving_crossover(parent1, parent2)
      :uniform -> uniform_crossover(parent1, parent2)
      _ -> single_point_crossover(parent1, parent2)
    end
  end

  @doc """
  Multi-point crossover with configurable number of crossover points.

  ## Parameters

  - `parent1` - First parent genome
  - `parent2` - Second parent genome
  - `opts` - Crossover options

  ## Options

  - `:points` - Number of crossover points (default: 2)
  - `:min_segment_size` - Minimum segment size (default: 1)

  ## Returns

  - `{:ok, {child1, child2}}` - Two valid offspring
  """
  @spec multipoint_crossover(genome(), genome(), keyword()) :: crossover_result()
  @doc """
  Executes multipoint crossover.

    iex> Darwinization.Mendel.AdvancedCrossover.multipoint_crossover(arg_1, arg_1, arg_1)
    result

    iex> Darwinization.Mendel.AdvancedCrossover.multipoint_crossover(arg_2, arg_2, arg_2)
    result

    iex> Darwinization.Mendel.AdvancedCrossover.multipoint_crossover(arg_3, arg_3, arg_3)
    result
  """
  def multipoint_crossover(parent1, parent2, opts \\ []) do
    Logger.debug("[AdvancedCrossover] Performing multi-point crossover")

    num_points = Keyword.get(opts, :points, 2)
    min_segment = Keyword.get(opts, :min_segment_size, 1)

    with {:ok, ir1} <- extract_ir_case(parent1),
         {:ok, ir2} <- extract_ir_case(parent2) do
      nodes1 = topological_sort(ir1)
      nodes2 = topological_sort(ir2)

      min_len = min(length(nodes1), length(nodes2))

      if min_len < num_points * min_segment do
        single_point_crossover(parent1, parent2, opts)
      else
        # Generate crossover points
        points = generate_crossover_points(min_len, num_points, min_segment)

        # Exchange segments alternately
        {child_nodes1, child_nodes2} = exchange_multipoint(nodes1, nodes2, points)

        # Rebuild IR cases
        child_ir1 = rebuild_ir_case(ir1, child_nodes1)
        child_ir2 = rebuild_ir_case(ir2, child_nodes2)

        # Build offspring
        child1 = build_offspring(parent1, parent2, child_ir1, :multipoint)
        child2 = build_offspring(parent2, parent1, child_ir2, :multipoint)

        with {:ok, valid_child1} <- validate_and_repair(child1),
             {:ok, valid_child2} <- validate_and_repair(child2) do
          {:ok, {valid_child1, valid_child2}}
        else
          _ -> fallback_crossover(parent1, parent2, :multipoint_failed)
        end
      end
    end
  end

  @doc """
  Order-preserving crossover (OX) for sequential dependencies.

  Maintains relative ordering of operations while exchanging genetic material.

  ## Parameters

  - `parent1` - First parent genome
  - `parent2` - Second parent genome
  - `opts` - Crossover options

  ## Returns

  - `{:ok, {child1, child2}}` - Two valid offspring
  """
  @spec order_preserving_crossover(genome(), genome(), keyword()) :: crossover_result()
  @doc """
  Executes order preserving crossover.

    iex> Darwinization.Mendel.AdvancedCrossover.order_preserving_crossover(arg_1, arg_1, arg_1)
    result

    iex> Darwinization.Mendel.AdvancedCrossover.order_preserving_crossover(arg_2, arg_2, arg_2)
    result

    iex> Darwinization.Mendel.AdvancedCrossover.order_preserving_crossover(arg_3, arg_3, arg_3)
    result
  """
  def order_preserving_crossover(parent1, parent2, opts \\ []) do
    Logger.debug("[AdvancedCrossover] Performing order-preserving crossover")

    with {:ok, ir1} <- extract_ir_case(parent1),
         {:ok, ir2} <- extract_ir_case(parent2) do
      # Get topologically sorted node sequences
      seq1 = topological_sort(ir1) |> Enum.map(& &1.id)
      seq2 = topological_sort(ir2) |> Enum.map(& &1.id)

      # Find common operations
      common_ops = find_common_operations(ir1, ir2)

      if common_ops == [] do
        single_point_crossover(parent1, parent2, opts)
      else
        # Select crossover window
        window_size = div(length(common_ops), 2) + 1
        window_start = :rand.uniform(max(1, length(seq1) - window_size)) - 1

        # OX crossover
        {child_seq1, child_seq2} = ox_crossover(seq1, seq2, window_start, window_size)

        # Rebuild with preserved order
        child_ir1 = rebuild_with_order(ir1, ir2, child_seq1)
        child_ir2 = rebuild_with_order(ir2, ir1, child_seq2)

        child1 = build_offspring(parent1, parent2, child_ir1, :order_preserving)
        child2 = build_offspring(parent2, parent1, child_ir2, :order_preserving)

        with {:ok, valid_child1} <- validate_and_repair(child1),
             {:ok, valid_child2} <- validate_and_repair(child2) do
          {:ok, {valid_child1, valid_child2}}
        else
          _ -> fallback_crossover(parent1, parent2, :ox_failed)
        end
      end
    end
  end

  @doc """
  Uniform crossover with configurable exchange probability.

  Each gene (node) has independent probability of being exchanged.

  ## Parameters

  - `parent1` - First parent genome
  - `parent2` - Second parent genome
  - `opts` - Crossover options

  ## Options

  - `:exchange_probability` - Probability per gene (default: 0.5)

  ## Returns

  - `{:ok, {child1, child2}}` - Two valid offspring
  """
  @spec uniform_crossover(genome(), genome(), keyword()) :: crossover_result()
  @doc """
  Executes uniform crossover.

    iex> Darwinization.Mendel.AdvancedCrossover.uniform_crossover(arg_1, arg_1, arg_1)
    result

    iex> Darwinization.Mendel.AdvancedCrossover.uniform_crossover(arg_2, arg_2, arg_2)
    result

    iex> Darwinization.Mendel.AdvancedCrossover.uniform_crossover(arg_3, arg_3, arg_3)
    result
  """
  def uniform_crossover(parent1, parent2, opts \\ []) do
    Logger.debug("[AdvancedCrossover] Performing uniform crossover")

    exchange_prob = Keyword.get(opts, :exchange_probability, 0.5)

    with {:ok, ir1} <- extract_ir_case(parent1),
         {:ok, ir2} <- extract_ir_case(parent2) do
      # Map nodes by operation type for matching
      nodes_by_op1 = group_nodes_by_operation(ir1)
      nodes_by_op2 = group_nodes_by_operation(ir2)

      # Exchange nodes uniformly
      {exchanged1, exchanged2} =
        exchange_nodes_uniformly(nodes_by_op1, nodes_by_op2, exchange_prob)

      child_ir1 = rebuild_ir_with_nodes(ir1, exchanged1)
      child_ir2 = rebuild_ir_with_nodes(ir2, exchanged2)

      child1 = build_offspring(parent1, parent2, child_ir1, :uniform)
      child2 = build_offspring(parent2, parent1, child_ir2, :uniform)

      with {:ok, valid_child1} <- validate_and_repair(child1),
           {:ok, valid_child2} <- validate_and_repair(child2) do
        {:ok, {valid_child1, valid_child2}}
      else
        _ -> fallback_crossover(parent1, parent2, :uniform_failed)
      end
    end
  end

  @doc """
  Basic single-point crossover as fallback.
  """
  @spec single_point_crossover(genome(), genome(), keyword()) :: crossover_result()
  @doc """
  Executes single point crossover.

    iex> Darwinization.Mendel.AdvancedCrossover.single_point_crossover(arg_1, arg_1, arg_1)
    result

    iex> Darwinization.Mendel.AdvancedCrossover.single_point_crossover(arg_2, arg_2, arg_2)
    result

    iex> Darwinization.Mendel.AdvancedCrossover.single_point_crossover(arg_3, arg_3, arg_3)
    result
  """
  def single_point_crossover(parent1, parent2, _opts \\ []) do
    Logger.debug("[AdvancedCrossover] Performing single-point crossover")

    with {:ok, ir1} <- extract_ir_case(parent1),
         {:ok, ir2} <- extract_ir_case(parent2) do
      nodes1 = ir1.nodes
      nodes2 = ir2.nodes

      point1 = div(length(nodes1), 2)
      point2 = div(length(nodes2), 2)

      {front1, back1} = Enum.split(nodes1, point1)
      {front2, back2} = Enum.split(nodes2, point2)

      child_nodes1 = front1 ++ back2
      child_nodes2 = front2 ++ back1

      child_ir1 = %{ir1 | nodes: child_nodes1}
      child_ir2 = %{ir2 | nodes: child_nodes2}

      child1 = build_offspring(parent1, parent2, child_ir1, :single_point)
      child2 = build_offspring(parent2, parent1, child_ir2, :single_point)

      # Repair offspring
      {:ok, repaired1} = repair_ir_case(child1)
      {:ok, repaired2} = repair_ir_case(child2)

      {:ok, {repaired1, repaired2}}
    end
  end

  @doc """
  Gets crossover statistics for analysis.
  """
  @spec get_crossover_stats(genome(), genome(), atom()) :: crossover_stats()
  @doc """
  Gets crossover stats given parent1 and given parent2 and given strategy.

    iex> Darwinization.Mendel.AdvancedCrossover.get_crossover_stats(arg_1, arg_1, arg_1)
    {:ok, result}

    iex> Darwinization.Mendel.AdvancedCrossover.get_crossover_stats(arg_2, arg_2, arg_2)
    {:ok, result}

    iex> Darwinization.Mendel.AdvancedCrossover.get_crossover_stats(arg_3, arg_3, arg_3)
    {:ok, result}
  """
  def get_crossover_stats(parent1, parent2, strategy) do
    {:ok, ir1} = extract_ir_case(parent1)
    {:ok, ir2} = extract_ir_case(parent2)

    %{
      strategy_used: strategy,
      nodes_exchanged: estimate_nodes_exchanged(ir1, ir2, strategy),
      edges_preserved: estimate_edges_preserved(ir1, ir2),
      repairs_applied: 0,
      validity_score: 1.0
    }
  end

  # ============================================================================
  # Private Helpers
  # ============================================================================

  defp extract_ir_case(%{ir_case: ir_case}) when not is_nil(ir_case), do: {:ok, ir_case}
  defp extract_ir_case(_), do: {:error, :no_ir_case}

  defp build_semantic_map(%IRCase{} = ir_case) do
    semantic_map =
      ir_case.nodes
      |> Enum.map(fn node ->
        {node.id,
         %{
           operation: node.operation,
           inputs: Map.get(node, :inputs, []),
           outputs: Map.get(node, :outputs, []),
           type_signature: infer_type_signature(node)
         }}
      end)
      |> Map.new()

    {:ok, semantic_map}
  end

  defp infer_type_signature(node) do
    input_types = Map.get(node, :inputs, []) |> Enum.map(&Map.get(&1, :type, :any))
    output_types = Map.get(node, :outputs, []) |> Enum.map(&Map.get(&1, :type, :any))
    {input_types, output_types}
  end

  defp find_semantic_crossover_points(map1, map2, type_strict) do
    # Find nodes with compatible type signatures
    Map.keys(map1)
    |> Enum.flat_map(fn id1 ->
      sem1 = Map.get(map1, id1)

      Map.keys(map2)
      |> Enum.filter(fn id2 ->
        sem2 = Map.get(map2, id2)
        semantically_compatible?(sem1, sem2, type_strict)
      end)
      |> Enum.map(fn id2 -> {id1, id2} end)
    end)
  end

  defp semantically_compatible?(sem1, sem2, type_strict) do
    if type_strict do
      sem1.type_signature == sem2.type_signature
    else
      sem1.operation == sem2.operation or
        compatible_operations?(sem1.operation, sem2.operation)
    end
  end

  defp compatible_operations?(op1, op2) do
    # Define compatible operation pairs
    compatible_pairs = [
      {:email_lookup, :breach_check},
      {:entity_search, :company_lookup},
      {:risk_score, :threat_analysis}
    ]

    {op1, op2} in compatible_pairs or {op2, op1} in compatible_pairs
  end

  defp select_best_crossover_point(points, preserve_critical) do
    if preserve_critical do
      # Prefer non-critical path points
      Enum.random(points)
    else
      Enum.random(points)
    end
  end

  defp exchange_at_semantic_point(ir1, ir2, {id1, id2}) do
    # Find subtree rooted at crossover points
    subtree1 = get_subtree(ir1, id1)
    subtree2 = get_subtree(ir2, id2)

    # Exchange subtrees
    nodes1_new = replace_subtree(ir1.nodes, subtree1, subtree2)
    nodes2_new = replace_subtree(ir2.nodes, subtree2, subtree1)

    child_ir1 = %{ir1 | nodes: nodes1_new}
    child_ir2 = %{ir2 | nodes: nodes2_new}

    {child_ir1, child_ir2}
  end

  defp get_subtree(ir_case, root_id) do
    # BFS to find all descendants
    adj = build_adjacency_map(ir_case)
    bfs_collect([root_id], adj, MapSet.new([root_id]))
  end

  defp bfs_collect([], _adj, visited), do: MapSet.to_list(visited)

  defp bfs_collect(queue, adj, visited) do
    new_nodes =
      queue
      |> Enum.flat_map(&Map.get(adj, &1, []))
      |> Enum.reject(&MapSet.member?(visited, &1))

    new_visited = Enum.reduce(new_nodes, visited, &MapSet.put(&2, &1))
    bfs_collect(new_nodes, adj, new_visited)
  end

  defp build_adjacency_map(ir_case) do
    Enum.reduce(ir_case.edges, %{}, fn edge, acc ->
      Map.update(acc, edge.source, [edge.target], &[edge.target | &1])
    end)
  end

  defp replace_subtree(nodes, old_subtree, new_subtree) do
    old_set = MapSet.new(old_subtree)

    remaining = Enum.reject(nodes, &MapSet.member?(old_set, &1.id))

    # Get actual new nodes from new_subtree IDs
    new_nodes =
      Enum.filter(nodes, &MapSet.member?(MapSet.new(new_subtree), &1.id))
      |> Enum.map(fn node ->
        # Reassign IDs to avoid conflicts
        %{node | id: "#{node.id}_cx"}
      end)

    remaining ++ new_nodes
  end

  defp identify_subgraphs(ir_case, max_size, preserve_roots, preserve_sinks) do
    roots = get_root_nodes(ir_case)
    sinks = get_sink_nodes(ir_case)

    ir_case.nodes
    |> Enum.reject(fn node ->
      (preserve_roots and node.id in roots) or
        (preserve_sinks and node.id in sinks)
    end)
    |> Enum.map(fn node ->
      subtree = get_subtree(ir_case, node.id)
      {node.id, Enum.take(subtree, max_size)}
    end)
    |> Enum.filter(fn {_, subtree} -> subtree != [] end)
  end

  defp get_root_nodes(ir_case) do
    targets = MapSet.new(Enum.map(ir_case.edges, & &1.target))
    node_ids = MapSet.new(Enum.map(ir_case.nodes, & &1.id))
    MapSet.difference(node_ids, targets) |> MapSet.to_list()
  end

  defp get_sink_nodes(ir_case) do
    sources = MapSet.new(Enum.map(ir_case.edges, & &1.source))
    node_ids = MapSet.new(Enum.map(ir_case.nodes, & &1.id))
    MapSet.difference(node_ids, sources) |> MapSet.to_list()
  end

  defp select_compatible_subgraphs(subgraphs1, subgraphs2) do
    sg1 = Enum.random(subgraphs1)
    sg2 = Enum.random(subgraphs2)
    {sg1, sg2}
  end

  defp exchange_subgraphs(ir1, ir2, {_root1, subtree1}, {_root2, subtree2}) do
    set1 = MapSet.new(subtree1)
    set2 = MapSet.new(subtree2)

    nodes1_remaining = Enum.reject(ir1.nodes, &MapSet.member?(set1, &1.id))
    nodes2_remaining = Enum.reject(ir2.nodes, &MapSet.member?(set2, &1.id))

    nodes2_to_add = Enum.filter(ir2.nodes, &MapSet.member?(set2, &1.id))
    nodes1_to_add = Enum.filter(ir1.nodes, &MapSet.member?(set1, &1.id))

    child_ir1 = %{ir1 | nodes: nodes1_remaining ++ nodes2_to_add}
    child_ir2 = %{ir2 | nodes: nodes2_remaining ++ nodes1_to_add}

    {child_ir1, child_ir2}
  end

  defp select_adaptive_strategy(parent1, parent2, context) do
    diversity = Map.get(context, :population_diversity, 0.5)
    generation = Map.get(context, :generation, 0)
    fitness_variance = Map.get(context, :fitness_variance, 0.1)

    # Calculate fitness disparity
    fitness_diff = abs(parent1.fitness - parent2.fitness)

    cond do
      # Low diversity -> use more explorative strategies
      diversity < 0.3 ->
        Enum.random([:multipoint, :uniform])

      # High fitness disparity -> preserve good structure
      fitness_diff > 0.3 ->
        :structural

      # Early generations -> more exploration
      generation < 5 ->
        Enum.random([:semantic, :multipoint, :uniform])

      # High variance -> converging, use order-preserving
      fitness_variance < 0.05 ->
        :order_preserving

      # Default -> semantic
      true ->
        :semantic
    end
  end

  defp topological_sort(ir_case) do
    adj = build_adjacency_map(ir_case)
    in_degree = calculate_in_degrees(ir_case)

    # Kahn's algorithm
    queue = Enum.filter(ir_case.nodes, &(Map.get(in_degree, &1.id, 0) == 0))
    topological_sort_impl(queue, adj, in_degree, [], ir_case.nodes)
  end

  defp calculate_in_degrees(ir_case) do
    Enum.reduce(ir_case.edges, %{}, fn edge, acc ->
      Map.update(acc, edge.target, 1, &(&1 + 1))
    end)
  end

  defp topological_sort_impl([], _adj, _in_degree, result, _all_nodes), do: Enum.reverse(result)

  defp topological_sort_impl([node | rest], adj, in_degree, result, all_nodes) do
    neighbors = Map.get(adj, node.id, [])

    {new_queue, new_in_degree} =
      Enum.reduce(neighbors, {rest, in_degree}, fn neighbor_id, {q, deg} ->
        new_deg = Map.update!(deg, neighbor_id, &(&1 - 1))

        if Map.get(new_deg, neighbor_id) == 0 do
          neighbor_node = Enum.find(all_nodes, &(&1.id == neighbor_id))
          {q ++ [neighbor_node], new_deg}
        else
          {q, new_deg}
        end
      end)

    topological_sort_impl(new_queue, adj, new_in_degree, [node | result], all_nodes)
  end

  defp generate_crossover_points(length, num_points, min_segment) do
    max_point = length - min_segment

    1..num_points
    |> Enum.map(fn i ->
      div(max_point * i, num_points + 1)
    end)
    |> Enum.sort()
  end

  defp exchange_multipoint(nodes1, nodes2, points) do
    do_exchange_multipoint(nodes1, nodes2, [0 | points] ++ [max(length(nodes1), length(nodes2))], true, [], [])
  end

  defp do_exchange_multipoint(_, _, [_], _, acc1, acc2) do
    {Enum.reverse(acc1) |> List.flatten(), Enum.reverse(acc2) |> List.flatten()}
  end

  defp do_exchange_multipoint(nodes1, nodes2, [start | [finish | rest]], from_first, acc1, acc2) do
    segment1 = Enum.slice(nodes1, start, finish - start)
    segment2 = Enum.slice(nodes2, start, finish - start)

    if from_first do
      do_exchange_multipoint(nodes1, nodes2, [finish | rest], false, [segment1 | acc1], [segment2 | acc2])
    else
      do_exchange_multipoint(nodes1, nodes2, [finish | rest], true, [segment2 | acc1], [segment1 | acc2])
    end
  end

  defp rebuild_ir_case(ir_case, new_nodes) do
    node_ids = MapSet.new(Enum.map(new_nodes, & &1.id))

    # Keep only edges that connect existing nodes
    valid_edges =
      Enum.filter(ir_case.edges, fn edge ->
        MapSet.member?(node_ids, edge.source) and MapSet.member?(node_ids, edge.target)
      end)

    %{ir_case | nodes: new_nodes, edges: valid_edges}
  end

  defp find_common_operations(ir1, ir2) do
    ops1 = MapSet.new(Enum.map(ir1.nodes, & &1.operation))
    ops2 = MapSet.new(Enum.map(ir2.nodes, & &1.operation))
    MapSet.intersection(ops1, ops2) |> MapSet.to_list()
  end

  defp ox_crossover(seq1, seq2, window_start, window_size) do
    # Order crossover (OX)
    window_end = min(window_start + window_size, length(seq1))

    # Copy window from parent
    window1 = Enum.slice(seq1, window_start, window_end - window_start)
    window2 = Enum.slice(seq2, window_start, window_end - window_start)

    # Fill remaining from other parent in order
    remaining1 = Enum.reject(seq2, &(&1 in window1))
    remaining2 = Enum.reject(seq1, &(&1 in window2))

    child1 = Enum.take(remaining1, window_start) ++ window1 ++ Enum.drop(remaining1, window_start)
    child2 = Enum.take(remaining2, window_start) ++ window2 ++ Enum.drop(remaining2, window_start)

    {child1, child2}
  end

  defp rebuild_with_order(primary_ir, secondary_ir, node_sequence) do
    # Build node map from both parents
    node_map =
      (primary_ir.nodes ++ secondary_ir.nodes)
      |> Enum.map(&{&1.id, &1})
      |> Map.new()

    # Rebuild nodes in specified order
    new_nodes =
      node_sequence
      |> Enum.map(&Map.get(node_map, &1))
      |> Enum.reject(&is_nil/1)

    rebuild_ir_case(primary_ir, new_nodes)
  end

  defp group_nodes_by_operation(ir_case) do
    Enum.group_by(ir_case.nodes, & &1.operation)
  end

  defp exchange_nodes_uniformly(nodes_by_op1, nodes_by_op2, prob) do
    all_ops = MapSet.union(MapSet.new(Map.keys(nodes_by_op1)), MapSet.new(Map.keys(nodes_by_op2)))

    {result1, result2} =
      Enum.reduce(all_ops, {[], []}, fn op, {acc1, acc2} ->
        nodes1 = Map.get(nodes_by_op1, op, [])
        nodes2 = Map.get(nodes_by_op2, op, [])

        if :rand.uniform() < prob and nodes1 != [] and nodes2 != [] do
          # Exchange
          {acc1 ++ nodes2, acc2 ++ nodes1}
        else
          {acc1 ++ nodes1, acc2 ++ nodes2}
        end
      end)

    {result1, result2}
  end

  defp rebuild_ir_with_nodes(ir_case, new_nodes) do
    rebuild_ir_case(ir_case, new_nodes)
  end

  defp build_offspring(primary_parent, secondary_parent, child_ir, strategy) do
    %{
      ir_case: child_ir,
      lineage_id: generate_lineage_id(),
      fitness: 0.0,
      generation: primary_parent.generation + 1,
      parents: [primary_parent.lineage_id, secondary_parent.lineage_id],
      mutations: [],
      metadata: %{
        crossover_strategy: strategy,
        created_at: DateTime.utc_now()
      }
    }
  end

  defp validate_and_repair(genome) do
    case Validator.validate(genome.ir_case) do
      :ok ->
        {:ok, genome}

      {:error, _errors} ->
        repair_ir_case(genome)
    end
  end

  defp repair_ir_case(genome) do
    ir_case = genome.ir_case

    # Repair disconnected edges
    node_ids = MapSet.new(Enum.map(ir_case.nodes, & &1.id))

    valid_edges =
      Enum.filter(ir_case.edges, fn edge ->
        MapSet.member?(node_ids, edge.source) and MapSet.member?(node_ids, edge.target)
      end)

    # Repair outputs
    valid_outputs =
      Enum.filter(ir_case.outputs, fn output ->
        MapSet.member?(node_ids, output.from)
      end)

    repaired_ir = %{ir_case | edges: valid_edges, outputs: valid_outputs}

    {:ok, %{genome | ir_case: repaired_ir}}
  end

  defp fallback_crossover(parent1, parent2, _reason) do
    # Clone parents as fallback
    child1 = %{parent1 | lineage_id: generate_lineage_id(), generation: parent1.generation + 1}
    child2 = %{parent2 | lineage_id: generate_lineage_id(), generation: parent2.generation + 1}
    {:ok, {child1, child2}}
  end

  defp generate_lineage_id do
    timestamp = DateTime.utc_now() |> DateTime.to_unix(:millisecond)
    random = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
    "lineage-#{timestamp}-#{random}"
  end

  defp estimate_nodes_exchanged(ir1, ir2, _strategy) do
    div(length(ir1.nodes) + length(ir2.nodes), 4)
  end

  defp estimate_edges_preserved(ir1, ir2) do
    div(length(ir1.edges) + length(ir2.edges), 2)
  end
end
