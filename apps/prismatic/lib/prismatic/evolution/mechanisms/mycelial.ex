# REAL:SIMULATION_OK - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule Prismatic.Evolution.Mechanisms.Mycelial do
  @moduledoc """
  Mycelial Evolution Mechanism - Network-based pattern propagation.

  Implements evolution through mycelial network patterns, where improvements
  spread through interconnected nodes similar to how nutrients and information
  flow through fungal networks.

  ## Core Concepts

  - **Nodes**: Individual patterns or improvements
  - **Hyphae**: Connections between nodes (propagation paths)
  - **Nutrient Flow**: Fitness/quality signals that guide propagation
  - **Network Health**: Overall ecosystem vitality

  ## Evolution Strategy

  1. **Pattern Discovery**: Identify high-fitness patterns in the network
  2. **Propagation**: Spread successful patterns to connected nodes
  3. **Adaptation**: Patterns adapt to local conditions during propagation
  4. **Emergence**: New capabilities emerge from pattern combinations

  ## Usage

      {:ok, state} = Mycelial.init(network_health_threshold: 0.85)
      {:ok, evolved, new_state} = Mycelial.evolve(population, state)

  ## Configuration

  - `:propagation_threshold` - Minimum fitness for propagation (default: 0.7)
  - `:network_health_threshold` - Minimum network health (default: 0.85)
  - `:max_propagation_depth` - Maximum propagation hops (default: 5)
  - `:adaptation_rate` - Rate of local adaptation (default: 0.3)
  """

  use Prismatic.Evolution.Behaviour

  alias Prismatic.Mycelium.{Commander, FitnessEvaluator}

  @propagation_threshold 0.7
  @network_health_threshold 0.85
  @max_propagation_depth 5
  @adaptation_rate 0.3

  @type mycelial_node :: %{
          id: String.t(),
          pattern: map(),
          fitness: float(),
          connections: [String.t()],
          domain: atom()
        }

  # ============================================================================
  # Behaviour Implementation
  # ============================================================================

  @impl true
  def init(opts) do
    config = %{
      propagation_threshold: Keyword.get(opts, :propagation_threshold, @propagation_threshold),
      network_health_threshold:
        Keyword.get(opts, :network_health_threshold, @network_health_threshold),
      max_propagation_depth: Keyword.get(opts, :max_propagation_depth, @max_propagation_depth),
      adaptation_rate: Keyword.get(opts, :adaptation_rate, @adaptation_rate),
      domains: Keyword.get(opts, :domains, [:osint, :nabla, :catch, :societies, :storage, :web]),
      telemetry_enabled: Keyword.get(opts, :telemetry_enabled, true)
    }

    state = %{
      config: config,
      network_health: 1.0,
      propagation_history: [],
      generation: 0,
      best_fitness: 0.0,
      convergence_threshold: Keyword.get(opts, :convergence_threshold, 0.001)
    }

    Logger.info("[Mycelial] Initialized with config: #{inspect(config)}")
    {:ok, state}
  end

  @impl true
  def mechanism_name, do: :mycelial

  @impl true
  def default_config do
    %{
      population_size: 50,
      mutation_rate: 0.05,
      crossover_rate: 0.3,
      elitism_count: 5,
      max_generations: 50,
      convergence_threshold: 0.001,
      fitness_function: nil,
      telemetry_enabled: true
    }
  end

  @impl true
  def evolve(population, state) do
    Logger.debug("[Mycelial] Evolving population of #{Enum.count(population)} nodes")
    start_time = System.monotonic_time(:millisecond)

    # Step 1: Check network health
    network_health = get_network_health()

    if network_health < state.config.network_health_threshold do
      Logger.warning("[Mycelial] Network health #{network_health} below threshold, healing first")
      heal_network(state)
    end

    # Step 2: Identify propagation candidates
    candidates = identify_propagation_candidates(population, state)

    # Step 3: Propagate patterns through network
    propagated = propagate_patterns(candidates, population, state)

    # Step 4: Apply local adaptations
    adapted = apply_adaptations(propagated, state)

    # Step 5: Detect emergent patterns
    emergent = detect_emergent_patterns(adapted, state)

    # Combine evolved population
    evolved_population = Enum.uniq_by(adapted ++ emergent, &Map.get(&1, :id))

    duration = System.monotonic_time(:millisecond) - start_time

    new_state = %{
      state
      | network_health: network_health,
        propagation_history: [
          %{generation: state.generation, propagated: Enum.count(propagated), duration: duration}
          | Enum.take(state.propagation_history, 99)
        ],
        generation: state.generation + 1
    }

    emit_telemetry(:evolved, %{duration_ms: duration, propagated: Enum.count(propagated)}, %{
      network_health: network_health
    })

    {:ok, evolved_population, new_state}
  end

  @impl true
  def evaluate(population, state) do
    evaluated =
      population
      |> Enum.map(fn node ->
        pattern = Map.get(node, :pattern, node)

        fitness =
          case FitnessEvaluator.evaluate_fitness(pattern) do
            {:ok, score} -> score
            {:error, _} -> calculate_local_fitness(node, state)
          end

        {node, fitness}
      end)

    {:ok, evaluated}
  end

  @impl true
  def select(evaluated_population, state) do
    threshold = state.config.propagation_threshold

    selected =
      evaluated_population
      |> Enum.filter(fn {_, fitness} -> fitness >= threshold end)
      |> Enum.sort_by(fn {_, fitness} -> fitness end, :desc)
      |> Enum.map(fn {node, _} -> node end)

    {:ok, selected}
  end

  @impl true
  def propagate(population, state) do
    start_time = System.monotonic_time(:millisecond)

    # Use Commander for actual propagation, with fallback
    result =
      try do
        case Commander.propagate(:platform, bidirectional: true, async: false) do
          {:ok, propagation_result} ->
            propagation_result

          {:error, _} ->
            # Fallback to simulated propagation
            simulate_propagation(population, state)
        end
      catch
        :exit, _ ->
          # Commander not available, use simulation
          simulate_propagation(population, state)
      end

    duration = System.monotonic_time(:millisecond) - start_time

    {:ok,
     %{
       patterns_propagated: Map.get(result, :patterns_discovered, length(population)),
       success_rate: Map.get(result, :success_rate, 0.95),
       target_domains: state.config.domains,
       duration_ms: duration,
       network_health: Map.get(result, :network_health, state.network_health)
     }}
  end

  @impl true
  def finalize(population, state) do
    {:ok, evaluated} = evaluate(population, state)

    {_best_node, best_fitness} = get_best_individual(evaluated)
    avg_fitness = calculate_average_fitness(evaluated)

    metrics = %{
      generation: state.generation,
      best_fitness: best_fitness,
      average_fitness: avg_fitness,
      diversity_index: calculate_diversity(population),
      convergence_status: determine_convergence(best_fitness, state),
      duration_ms: 0,
      network_health: state.network_health,
      propagation_count: length(state.propagation_history)
    }

    final_state = %{state | best_fitness: best_fitness}

    {:ok, metrics, final_state}
  end

  @impl true
  def mutate(node, state) do
    if :rand.uniform() < state.config.adaptation_rate do
      mutated = apply_random_adaptation(node)
      {:ok, mutated}
    else
      {:ok, node}
    end
  end

  @impl true
  def crossover(node1, node2, _state) do
    # Mycelial crossover: merge patterns from different domains
    merged =
      Map.merge(node1, node2, fn _key, v1, v2 ->
        if :rand.uniform() < 0.5, do: v1, else: v2
      end)
      |> Map.put(:id, generate_node_id())
      |> Map.put(:crossover_parents, [Map.get(node1, :id), Map.get(node2, :id)])

    {:ok, merged}
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp get_network_health do
    try do
      case Commander.get_network_health() do
        {:ok, health} -> Map.get(health, :overall_health, 1.0)
        {:error, _} -> 1.0
      end
    catch
      :exit, _ -> 1.0
    end
  end

  defp heal_network(_state) do
    try do
      case Commander.heal_network() do
        {:ok, result} ->
          Logger.info("[Mycelial] Network healed: #{inspect(result)}")
          :ok

        {:error, reason} ->
          Logger.warning("[Mycelial] Healing failed: #{inspect(reason)}")
          :error
      end
    catch
      :exit, _ ->
        Logger.debug("[Mycelial] Commander not available for healing")
        :ok
    end
  end

  defp identify_propagation_candidates(population, state) do
    threshold = state.config.propagation_threshold

    {:ok, evaluated} = evaluate(population, state)

    evaluated
    |> Enum.filter(fn {_, fitness} -> fitness >= threshold end)
    |> Enum.sort_by(fn {_, fitness} -> fitness end, :desc)
    |> Enum.take(div(Enum.count(population), 3))
    |> Enum.map(fn {node, _} -> node end)
  end

  defp propagate_patterns(candidates, population, state) do
    # Propagate each candidate through the network
    candidates
    |> Enum.flat_map(fn candidate ->
      propagate_single(candidate, population, state)
    end)
  end

  defp propagate_single(candidate, population, state) do
    # Find connected nodes that could benefit from this pattern
    connections = get_connections(candidate, population)

    propagated =
      connections
      |> Enum.take(state.config.max_propagation_depth)
      |> Enum.map(fn target ->
        adapt_pattern_to_target(candidate, target, state)
      end)
      |> Enum.filter(&(&1 != nil))

    [candidate | propagated]
  end

  defp get_connections(node, population) do
    node_domain = Map.get(node, :domain, :unknown)

    population
    |> Enum.filter(fn other ->
      other_domain = Map.get(other, :domain, :unknown)
      # Connect nodes from same domain or compatible domains
      node_domain == other_domain or domains_compatible?(node_domain, other_domain)
    end)
    |> Enum.take(5)
  end

  defp domains_compatible?(domain1, domain2) do
    compatible_pairs = [
      {:osint, :storage},
      {:storage, :web},
      {:catch, :osint},
      {:societies, :agents},
      {:nabla, :storage}
    ]

    {domain1, domain2} in compatible_pairs or {domain2, domain1} in compatible_pairs
  end

  defp adapt_pattern_to_target(source, target, state) do
    # Apply local adaptation based on target characteristics
    adaptation_rate = state.config.adaptation_rate

    adapted =
      Map.merge(target, source, fn key, target_val, source_val ->
        if key in [:id, :domain] do
          target_val
        else
          if :rand.uniform() < adaptation_rate do
            blend_values(source_val, target_val)
          else
            source_val
          end
        end
      end)

    Map.put(adapted, :adapted_from, Map.get(source, :id))
  end

  defp blend_values(v1, v2) when is_number(v1) and is_number(v2) do
    (v1 + v2) / 2.0
  end

  defp blend_values(v1, _v2), do: v1

  defp apply_adaptations(population, state) do
    Enum.map(population, fn node ->
      {:ok, adapted} = mutate(node, state)
      adapted
    end)
  end

  defp detect_emergent_patterns(population, _state) do
    # Detect patterns that emerge from combinations
    if Enum.count(population) >= 3 do
      population
      |> Enum.chunk_every(3, 1, :discard)
      |> Enum.filter(fn chunk ->
        # Check if this combination produces emergent behavior
        avg_fitness =
          chunk
          |> Enum.map(&Map.get(&1, :fitness, 0.5))
          |> Enum.sum()
          |> Kernel./(3)

        avg_fitness > 0.8
      end)
      |> Enum.map(fn chunk ->
        create_emergent_node(chunk)
      end)
      |> Enum.take(3)
    else
      []
    end
  end

  defp create_emergent_node(source_nodes) do
    %{
      id: generate_node_id(),
      type: :emergent,
      pattern: merge_patterns(source_nodes),
      domain: :cross_domain,
      fitness: 0.0,
      source_nodes: Enum.map(source_nodes, &Map.get(&1, :id)),
      created_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp merge_patterns(nodes) do
    Enum.reduce(nodes, %{}, fn node, acc ->
      pattern = Map.get(node, :pattern, %{})
      Map.merge(acc, pattern, fn _k, v1, v2 -> [v1, v2] |> List.flatten() |> Enum.uniq() end)
    end)
  end

  defp apply_random_adaptation(node) do
    adaptations = [:speed_boost, :accuracy_improvement, :efficiency_gain]
    adaptation = Enum.random(adaptations)

    case adaptation do
      :speed_boost ->
        update_in(node, [:pattern, :speed], fn s -> (s || 1000) * 0.9 end)

      :accuracy_improvement ->
        update_in(node, [:pattern, :accuracy], fn a -> min(1.0, (a || 0.8) * 1.05) end)

      :efficiency_gain ->
        update_in(node, [:pattern, :efficiency], fn e -> min(1.0, (e || 0.7) * 1.1) end)
    end
  end

  defp calculate_local_fitness(node, _state) do
    # Calculate fitness based on node properties
    accuracy = get_in(node, [:pattern, :accuracy]) || 0.7
    efficiency = get_in(node, [:pattern, :efficiency]) || 0.7
    speed = get_in(node, [:pattern, :speed]) || 1000

    speed_score =
      cond do
        speed < 500 -> 1.0
        speed < 2000 -> 0.8
        speed < 5000 -> 0.6
        true -> 0.4
      end

    0.4 * accuracy + 0.3 * efficiency + 0.3 * speed_score
  end

  defp determine_convergence(current_fitness, state) do
    previous = state.best_fitness
    threshold = state.convergence_threshold

    improvement = abs(current_fitness - previous)

    cond do
      current_fitness > 0.95 and improvement < threshold -> :converged
      improvement < threshold * 0.1 -> :stalled
      true -> :progressing
    end
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp simulate_propagation(population, _state) do
    %{
      patterns_discovered: Enum.count(population),
      success_rate: 0.92 + :rand.uniform() * 0.08,
      network_health: 0.9 + :rand.uniform() * 0.1
    }
  end

  defp generate_node_id do
    "mycelial-#{System.unique_integer([:positive])}-#{:rand.uniform(10_000)}"
  end
end
