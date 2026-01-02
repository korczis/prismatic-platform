defmodule Darwinization.Mendel.Island.Migration do
  @moduledoc """
  MENDEL Island Migration Controller - Gene Flow Management

  This module manages the migration of genetic material between islands
  in the Island Model Genetic Evolution system, implementing various
  migration strategies and protocols.

  ## Migration Strategies

  1. **Best-to-Random** - Best individuals migrate to random positions
  2. **Best-to-Worst** - Best individuals replace worst in target
  3. **Random-to-Random** - Random selection and placement
  4. **Tournament** - Tournament selection for migrants

  ## Migration Topologies

  - **Ring** - Unidirectional flow around the ring
  - **Star** - Central hub distributes to all islands
  - **Random** - Random target selection
  - **Bidirectional Ring** - Flow in both directions

  ## Usage

  ```elixir
  # Create migration plan
  {:ok, plan} = Migration.plan_migration(islands, topology, %{
    count: 5,
    strategy: :best_to_worst
  })

  # Execute migration
  {:ok, result} = Migration.execute(plan)

  # Get migration statistics
  stats = Migration.get_stats(result)
  ```
  """

  require Logger

  @type island_id :: non_neg_integer()
  @type genome :: map()
  @type topology :: :ring | :star | :random | :fully_connected | :bidirectional_ring

  @type migration_plan :: %{
    source: island_id(),
    target: island_id(),
    migrants: [genome()],
    strategy: atom(),
    timestamp: DateTime.t()
  }

  @type migration_result :: %{
    successful_migrations: non_neg_integer(),
    failed_migrations: non_neg_integer(),
    diversity_change: float(),
    fitness_improvement: float(),
    duration_ms: non_neg_integer()
  }

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Plan migrations between islands based on topology and configuration.

  ## Parameters

  - `islands` - Map of island_id -> island state
  - `topology_graph` - Map of island_id -> [connected_island_ids]
  - `opts` - Migration options

  ## Options

  - `:count` - Number of individuals to migrate (default: 3)
  - `:strategy` - Migration strategy (default: :best_to_worst)
  - `:bidirectional` - Enable bidirectional migration (default: false)

  ## Returns

  - `{:ok, [migration_plan]}` - List of planned migrations
  """
  @spec plan_migration(map(), map(), keyword()) :: {:ok, [migration_plan()]}
  @doc """
  Executes plan migration.

    iex> Darwinization.Mendel.Island.Migration.plan_migration(arg_1, arg_1, arg_1)
    result

    iex> Darwinization.Mendel.Island.Migration.plan_migration(arg_2, arg_2, arg_2)
    result

    iex> Darwinization.Mendel.Island.Migration.plan_migration(arg_3, arg_3, arg_3)
    result
  """
  def plan_migration(islands, topology_graph, opts \\ []) do
    count = Keyword.get(opts, :count, 3)
    strategy = Keyword.get(opts, :strategy, :best_to_worst)
    bidirectional = Keyword.get(opts, :bidirectional, false)

    plans =
      Enum.flat_map(topology_graph, fn {source_id, target_ids} ->
        source_island = Map.get(islands, source_id)

        if source_island && length(source_island.population) > count do
          Enum.map(target_ids, fn target_id ->
            migrants = select_migrants(source_island, count, strategy)

            plan = %{
              source: source_id,
              target: target_id,
              migrants: migrants,
              strategy: strategy,
              timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
            }

            if bidirectional do
              # Also plan reverse migration
              target_island = Map.get(islands, target_id)

              if target_island && length(target_island.population) > count do
                reverse_migrants = select_migrants(target_island, count, strategy)

                reverse_plan = %{
                  source: target_id,
                  target: source_id,
                  migrants: reverse_migrants,
                  strategy: strategy,
                  timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
                }

                [plan, reverse_plan]
              else
                [plan]
              end
            else
              [plan]
            end
          end)
          |> List.flatten()
        else
          []
        end
      end)

    Logger.debug("[Migration] Planned #{length(plans)} migrations")

    {:ok, plans}
  end

  @doc """
  Execute a list of migration plans.

  ## Parameters

  - `plans` - List of migration plans
  - `islands` - Current island states

  ## Returns

  - `{:ok, updated_islands, migration_result}` - Migration completed
  """
  @spec execute([migration_plan()], map()) :: {:ok, map(), migration_result()}
  @doc """
  Executes execute.

    iex> Darwinization.Mendel.Island.Migration.execute(arg_1, arg_1)
    result

    iex> Darwinization.Mendel.Island.Migration.execute(arg_2, arg_2)
    result

    iex> Darwinization.Mendel.Island.Migration.execute(arg_3, arg_3)
    result
  """
  def execute(plans, islands) do
    start_time = System.monotonic_time(:millisecond)

    # Calculate pre-migration diversity
    pre_diversity = calculate_overall_diversity(islands)

    # Calculate pre-migration best fitness
    pre_best = calculate_overall_best_fitness(islands)

    # Execute each migration
    {updated_islands, stats} =
      Enum.reduce(plans, {islands, %{successful: 0, failed: 0}}, fn plan, {current_islands, acc_stats} ->
        case execute_single_migration(plan, current_islands) do
          {:ok, new_islands} ->
            {new_islands, %{acc_stats | successful: acc_stats.successful + 1}}

          {:error, _reason} ->
            {current_islands, %{acc_stats | failed: acc_stats.failed + 1}}
        end
      end)

    # Calculate post-migration metrics
    post_diversity = calculate_overall_diversity(updated_islands)
    post_best = calculate_overall_best_fitness(updated_islands)

    end_time = System.monotonic_time(:millisecond)

    result = %{
      successful_migrations: stats.successful,
      failed_migrations: stats.failed,
      diversity_change: post_diversity - pre_diversity,
      fitness_improvement: post_best - pre_best,
      duration_ms: end_time - start_time
    }

    Logger.info("[Migration] Completed: #{stats.successful} successful, #{stats.failed} failed, #{result.duration_ms}ms")

    {:ok, updated_islands, result}
  end

  @doc """
  Execute adaptive migration based on population dynamics.

  Adjusts migration rate and selection based on:
  - Diversity levels
  - Fitness convergence
  - Island specializations

  ## Parameters

  - `islands` - Current island states
  - `topology_graph` - Topology connections
  - `opts` - Adaptive options

  ## Returns

  - `{:ok, updated_islands, result}` - Adaptive migration completed
  """
  @spec adaptive_migration(map(), map(), keyword()) :: {:ok, map(), migration_result()}
  @doc """
  Executes adaptive migration.

    iex> Darwinization.Mendel.Island.Migration.adaptive_migration(arg_1, arg_1, arg_1)
    result

    iex> Darwinization.Mendel.Island.Migration.adaptive_migration(arg_2, arg_2, arg_2)
    result

    iex> Darwinization.Mendel.Island.Migration.adaptive_migration(arg_3, arg_3, arg_3)
    result
  """
  def adaptive_migration(islands, topology_graph, opts \\ []) do
    base_count = Keyword.get(opts, :base_count, 3)

    # Analyze current state
    diversities = Enum.map(islands, fn {_id, island} -> island.diversity end)
    avg_diversity = Enum.sum(diversities) / max(1, length(diversities))

    # Adjust migration count based on diversity
    adjusted_count =
      cond do
        avg_diversity < 0.2 ->
          # Low diversity - increase migration to inject variety
          min(base_count * 2, 10)

        avg_diversity > 0.8 ->
          # High diversity - reduce migration to allow specialization
          max(base_count - 1, 1)

        true ->
          base_count
      end

    # Select strategy based on fitness distribution
    fitness_values = Enum.map(islands, fn {_id, island} -> island.avg_fitness end)
    fitness_variance = calculate_variance(fitness_values)

    strategy =
      cond do
        fitness_variance < 0.05 ->
          # Converged - use random migration to explore
          :random_to_random

        fitness_variance > 0.3 ->
          # High variance - use best-to-worst to share good genes
          :best_to_worst

        true ->
          :tournament
      end

    Logger.debug("[Migration] Adaptive: count=#{adjusted_count}, strategy=#{strategy}, diversity=#{Float.round(avg_diversity, 3)}")

    # Plan and execute
    {:ok, plans} = plan_migration(islands, topology_graph, count: adjusted_count, strategy: strategy)
    execute(plans, islands)
  end

  @doc """
  Calculate migration statistics.
  """
  @spec get_stats(migration_result()) :: map()
  @doc """
  Gets stats given result.

    iex> Darwinization.Mendel.Island.Migration.get_stats(arg_1)
    {:ok, result}

    iex> Darwinization.Mendel.Island.Migration.get_stats(arg_2)
    {:ok, result}

    iex> Darwinization.Mendel.Island.Migration.get_stats(arg_3)
    {:ok, result}
  """
  def get_stats(result) do
    total = result.successful_migrations + result.failed_migrations

    %{
      total_migrations: total,
      success_rate: if(total > 0, do: result.successful_migrations / total, else: 0.0),
      diversity_impact: categorize_diversity_change(result.diversity_change),
      fitness_impact: categorize_fitness_change(result.fitness_improvement),
      efficiency_ms_per_migration: if(total > 0, do: result.duration_ms / total, else: 0)
    }
  end

  # ============================================================================
  # Private Implementation
  # ============================================================================

  defp select_migrants(island, count, strategy) do
    population = island.population

    case strategy do
      :best_to_worst ->
        population
        |> Enum.sort_by(& &1.fitness, :desc)
        |> Enum.take(count)

      :best_to_random ->
        population
        |> Enum.sort_by(& &1.fitness, :desc)
        |> Enum.take(count)

      :random_to_random ->
        Enum.take_random(population, count)

      :tournament ->
        1..count
        |> Enum.map(fn _ ->
          population
          |> Enum.take_random(3)
          |> Enum.max_by(& &1.fitness)
        end)

      :diverse ->
        # Select to maximize diversity in migrants
        select_diverse_migrants(population, count)

      _ ->
        Enum.take_random(population, count)
    end
  end

  defp select_diverse_migrants(population, count) do
    # Select migrants that are maximally different from each other
    if length(population) <= count do
      population
    else
      # Use greedy selection for diversity
      sorted = Enum.sort_by(population, & &1.fitness, :desc)
      initial = [hd(sorted)]

      Enum.reduce_while(tl(sorted), initial, fn candidate, selected ->
        if length(selected) >= count do
          {:halt, selected}
        else
          # Check if candidate is different enough from already selected
          min_distance = calculate_min_distance(candidate, selected)

          if min_distance > 0.1 do
            {:cont, [candidate | selected]}
          else
            {:cont, selected}
          end
        end
      end)
    end
  end

  defp calculate_min_distance(candidate, selected) do
    Enum.map(selected, fn s ->
      abs(candidate.fitness - s.fitness)
    end)
    |> Enum.min(fn -> 1.0 end)
  end

  defp execute_single_migration(plan, islands) do
    target_island = Map.get(islands, plan.target)

    if target_island == nil do
      {:error, :target_island_not_found}
    else
      # Integrate migrants into target population
      updated_population = integrate_migrants(
        target_island.population,
        plan.migrants,
        plan.strategy
      )

      # Update target island
      best = Enum.max_by(updated_population, & &1.fitness, fn -> nil end)
      avg = Enum.sum(Enum.map(updated_population, & &1.fitness)) / max(1, length(updated_population))
      diversity = calculate_diversity(updated_population)

      updated_island = %{target_island |
        population: updated_population,
        best_genome: best,
        avg_fitness: avg,
        diversity: diversity
      }

      {:ok, Map.put(islands, plan.target, updated_island)}
    end
  end

  defp integrate_migrants(population, migrants, strategy) do
    case strategy do
      :best_to_worst ->
        # Replace worst individuals with migrants
        num_to_keep = length(population) - length(migrants)

        population
        |> Enum.sort_by(& &1.fitness, :desc)
        |> Enum.take(num_to_keep)
        |> Kernel.++(assign_new_lineages(migrants))

      :best_to_random ->
        # Replace random individuals
        indices_to_replace = Enum.take_random(0..(length(population) - 1), length(migrants))

        population
        |> Enum.with_index()
        |> Enum.reject(fn {_, idx} -> idx in indices_to_replace end)
        |> Enum.map(fn {genome, _} -> genome end)
        |> Kernel.++(assign_new_lineages(migrants))

      :random_to_random ->
        # Same as best_to_random
        indices_to_replace = Enum.take_random(0..(length(population) - 1), length(migrants))

        population
        |> Enum.with_index()
        |> Enum.reject(fn {_, idx} -> idx in indices_to_replace end)
        |> Enum.map(fn {genome, _} -> genome end)
        |> Kernel.++(assign_new_lineages(migrants))

      _ ->
        # Default: add to population then trim
        combined = population ++ assign_new_lineages(migrants)

        combined
        |> Enum.sort_by(& &1.fitness, :desc)
        |> Enum.take(length(population))
    end
  end

  defp assign_new_lineages(migrants) do
    Enum.map(migrants, fn migrant ->
      %{migrant |
        lineage_id: "migrant-#{generate_id()}",
        metadata: Map.put(migrant.metadata || %{}, :migrated_at, DateTime.utc_now())
      }
    end)
  end

  defp calculate_overall_diversity(islands) do
    diversities = Enum.map(Map.values(islands), & &1.diversity)

    if diversities == [] do
      1.0
    else
      Enum.sum(diversities) / length(diversities)
    end
  end

  defp calculate_overall_best_fitness(islands) do
    fitness_values =
      islands
      |> Map.values()
      |> Enum.map(fn island ->
        if island.best_genome, do: island.best_genome.fitness, else: 0.0
      end)

    if fitness_values == [] do
      0.0
    else
      Enum.max(fitness_values)
    end
  end

  defp calculate_diversity(population) do
    if length(population) < 2 do
      1.0
    else
      fitness_values = Enum.map(population, & &1.fitness)
      variance = calculate_variance(fitness_values)
      min(variance * 10, 1.0)
    end
  end

  defp calculate_variance(values) when length(values) < 2, do: 0.0

  defp calculate_variance(values) do
    mean = Enum.sum(values) / length(values)
    variance = Enum.sum(Enum.map(values, &(:math.pow(&1 - mean, 2)))) / length(values)
    :math.sqrt(variance)
  end

  defp categorize_diversity_change(change) do
    cond do
      change > 0.1 -> :significant_increase
      change > 0.02 -> :slight_increase
      change < -0.1 -> :significant_decrease
      change < -0.02 -> :slight_decrease
      true -> :stable
    end
  end

  defp categorize_fitness_change(change) do
    cond do
      change > 0.05 -> :significant_improvement
      change > 0.01 -> :slight_improvement
      change < -0.05 -> :significant_decline
      change < -0.01 -> :slight_decline
      true -> :stable
    end
  end

  defp generate_id do
    :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
  end
end
