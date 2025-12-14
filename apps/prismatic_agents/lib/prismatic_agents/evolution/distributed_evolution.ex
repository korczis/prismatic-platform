defmodule PrismaticAgents.Evolution.DistributedEvolution do
  @moduledoc """
  Implements distributed evolution across cluster nodes.

  Coordinates:
  - Cluster-wide selection pressure
  - Cross-node organism migration
  - Distributed genetic operations
  - Ecosystem optimization
  """

  use GenServer

  @vsn "1.0.0"

  require Logger

  @type intensity :: :light | :moderate | :heavy | :extreme
  @type evolution_result :: %{
          eliminated: non_neg_integer(),
          migrated: non_neg_integer(),
          mutations: non_neg_integer(),
          hybrids_created: non_neg_integer()
        }

  # Evolution intervals
  @selection_pressure_interval :timer.minutes(10)
  @migration_check_interval :timer.minutes(5)
  @ecosystem_optimization_interval :timer.minutes(15)

  # =============================================================================
  # PUBLIC API
  # =============================================================================

  @doc """
  Start the distributed evolution coordinator.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Apply cluster-wide selection pressure.
  """
  @spec apply_cluster_selection_pressure(intensity()) :: {:ok, evolution_result()} | {:error, term()}
  def apply_cluster_selection_pressure(intensity \\ :moderate) do
    GenServer.call(__MODULE__, {:apply_selection_pressure, intensity}, :timer.minutes(2))
  end

  @doc """
  Trigger cross-node organism migration for evolution.
  """
  @spec evolve_through_migration() :: {:ok, evolution_result()} | {:error, term()}
  def evolve_through_migration do
    GenServer.call(__MODULE__, :evolve_migration, :timer.minutes(2))
  end

  @doc """
  Perform distributed genetic crossover between two organisms.
  """
  @spec cluster_genetic_crossover(String.t(), String.t()) :: {:ok, String.t()} | {:error, term()}
  def cluster_genetic_crossover(parent1_id, parent2_id) do
    GenServer.call(__MODULE__, {:genetic_crossover, parent1_id, parent2_id}, :timer.minutes(1))
  end

  @doc """
  Get current evolution metrics across cluster.
  """
  @spec get_evolution_metrics() :: {:ok, map()} | {:error, term()}
  def get_evolution_metrics do
    GenServer.call(__MODULE__, :get_metrics)
  end

  # =============================================================================
  # GENSERVER CALLBACKS
  # =============================================================================

  @impl true
  def init(_opts) do
    Logger.info("Starting distributed evolution coordinator")

    # Schedule periodic evolution activities
    schedule_selection_pressure()
    schedule_migration_check()
    schedule_ecosystem_optimization()

    state = %{
      evolution_cycles: 0,
      last_selection: nil,
      last_migration: nil,
      metrics: %{
        total_eliminated: 0,
        total_migrated: 0,
        total_mutations: 0,
        total_hybrids: 0
      }
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:apply_selection_pressure, intensity}, _from, state) do
    Logger.info("Applying cluster-wide selection pressure: #{intensity}")

    result =
      case perform_selection_pressure(intensity) do
        {:ok, eliminated_count} ->
          new_metrics = %{
            state.metrics
            | total_eliminated: state.metrics.total_eliminated + eliminated_count
          }

          new_state = %{
            state
            | last_selection: DateTime.utc_now(),
              metrics: new_metrics,
              evolution_cycles: state.evolution_cycles + 1
          }

          evolution_result = %{
            eliminated: eliminated_count,
            migrated: 0,
            mutations: 0,
            hybrids_created: 0
          }

          {:ok, evolution_result, new_state}

        {:error, reason} ->
          {{:error, reason}, state}
      end

    case result do
      {:ok, evolution_result, new_state} ->
        {:reply, {:ok, evolution_result}, new_state}

      {{:error, reason}, state} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call(:evolve_migration, _from, state) do
    Logger.info("Triggering evolution through migration")

    result =
      case perform_evolution_migration() do
        {:ok, migrated_count} ->
          new_metrics = %{
            state.metrics
            | total_migrated: state.metrics.total_migrated + migrated_count
          }

          new_state = %{
            state
            | last_migration: DateTime.utc_now(),
              metrics: new_metrics
          }

          evolution_result = %{
            eliminated: 0,
            migrated: migrated_count,
            mutations: 0,
            hybrids_created: 0
          }

          {:ok, evolution_result, new_state}

        {:error, reason} ->
          {{:error, reason}, state}
      end

    case result do
      {:ok, evolution_result, new_state} ->
        {:reply, {:ok, evolution_result}, new_state}

      {{:error, reason}, state} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:genetic_crossover, parent1_id, parent2_id}, _from, state) do
    result = perform_genetic_crossover(parent1_id, parent2_id)

    case result do
      {:ok, hybrid_id} ->
        new_metrics = %{
          state.metrics
          | total_hybrids: state.metrics.total_hybrids + 1
        }

        new_state = %{state | metrics: new_metrics}
        {:reply, {:ok, hybrid_id}, new_state}

      error ->
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call(:get_metrics, _from, state) do
    ecosystem_health = PrismaticAgents.Ecosystem.DistributedRegistry.ecosystem_health()

    metrics = %{
      evolution_cycles: state.evolution_cycles,
      last_selection: state.last_selection,
      last_migration: state.last_migration,
      totals: state.metrics,
      ecosystem: ecosystem_health,
      cluster_status: %{
        nodes: [Node.self() | Node.list()],
        node_count: length([Node.self() | Node.list()])
      }
    }

    {:reply, {:ok, metrics}, state}
  end

  @impl true
  def handle_info(:selection_pressure_check, state) do
    # Periodic selection pressure based on ecosystem health
    ecosystem_health = PrismaticAgents.Ecosystem.DistributedRegistry.ecosystem_health()

    if should_apply_selection_pressure?(ecosystem_health) do
      intensity = calculate_selection_intensity(ecosystem_health)
      Logger.info("Automatic selection pressure triggered: #{intensity}")

      case perform_selection_pressure(intensity) do
        {:ok, eliminated} ->
          Logger.info("Automatic selection eliminated #{eliminated} organisms")

        {:error, reason} ->
          Logger.error("Automatic selection failed: #{inspect(reason)}")
      end
    end

    schedule_selection_pressure()
    {:noreply, state}
  end

  @impl true
  def handle_info(:migration_check, state) do
    # Check if migration would improve ecosystem balance
    ecosystem_distribution = PrismaticAgents.Ecosystem.DistributedSupervisor.get_ecosystem_distribution()

    if should_trigger_migration?(ecosystem_distribution) do
      Logger.info("Triggering automatic ecosystem rebalancing")

      case PrismaticAgents.Ecosystem.DistributedSupervisor.rebalance_ecosystem() do
        {:ok, result} ->
          Logger.info("Ecosystem rebalanced: #{result.migrations} migrations")

        {:error, reason} ->
          Logger.error("Ecosystem rebalancing failed: #{inspect(reason)}")
      end
    end

    schedule_migration_check()
    {:noreply, state}
  end

  @impl true
  def handle_info(:ecosystem_optimization, state) do
    # Periodic ecosystem optimization
    perform_ecosystem_optimization()
    schedule_ecosystem_optimization()
    {:noreply, state}
  end

  # =============================================================================
  # SELECTION PRESSURE
  # =============================================================================

  @spec perform_selection_pressure(intensity()) :: {:ok, non_neg_integer()} | {:error, term()}
  defp perform_selection_pressure(intensity) do
    nodes = [Node.self() | Node.list()]
    threshold = calculate_selection_threshold(intensity)

    Logger.info(
      "Applying selection pressure across #{length(nodes)} nodes with threshold #{threshold}"
    )

    # Gather fitness data from all nodes
    cluster_fitness = gather_cluster_fitness(nodes)

    case cluster_fitness do
      {:ok, fitness_data} ->
        # Calculate adjusted threshold based on cluster-wide fitness distribution
        adjusted_threshold = adjust_threshold_for_cluster(threshold, fitness_data)

        # Apply selection pressure across all nodes
        eliminated_count =
          Enum.reduce(nodes, 0, fn node, acc ->
            case apply_selection_on_node(node, adjusted_threshold) do
              {:ok, eliminated} -> acc + eliminated
              {:error, reason} ->
                Logger.warning("Selection failed on node #{node}: #{inspect(reason)}")
                acc
            end
          end)

        Logger.info("Cluster-wide selection eliminated #{eliminated_count} organisms")

        # Broadcast evolution event
        PrismaticAgents.Ecosystem.DistributedRegistry.trigger_evolution_event(
          :cluster_selection_pressure,
          %{
            intensity: intensity,
            threshold: adjusted_threshold,
            eliminated: eliminated_count,
            nodes: nodes
          }
        )

        {:ok, eliminated_count}

      {:error, reason} ->
        Logger.error("Failed to gather cluster fitness data: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @spec calculate_selection_threshold(intensity()) :: float()
  defp calculate_selection_threshold(:light), do: 0.3
  defp calculate_selection_threshold(:moderate), do: 0.5
  defp calculate_selection_threshold(:heavy), do: 0.7
  defp calculate_selection_threshold(:extreme), do: 0.9

  @spec gather_cluster_fitness([node()]) :: {:ok, [%{node: node(), organisms: [map()]}]} | {:error, term()}
  defp gather_cluster_fitness(nodes) do
    results =
      Enum.map(nodes, fn node ->
        case :rpc.call(node, PrismaticAgents.Ecosystem.DistributedRegistry, :ecosystem_health, []) do
          {:badrpc, reason} ->
            Logger.warning("Failed to get health from node #{node}: #{inspect(reason)}")
            {:error, {:node_unreachable, node}}

          health_data ->
            organisms =
              health_data.food_chain_levels
              |> Enum.flat_map(fn {level, level_data} ->
                Enum.map(level_data.node_distribution || %{}, fn {organism_node, count} ->
                  %{
                    food_chain_level: level,
                    node: organism_node,
                    count: count,
                    average_fitness: level_data.average_fitness
                  }
                end)
              end)

            {:ok, %{node: node, organisms: organisms}}
        end
      end)

    errors = Enum.filter(results, &match?({:error, _}, &1))

    if length(errors) > length(nodes) / 2 do
      {:error, :too_many_node_failures}
    else
      successful_results = Enum.filter(results, &match?({:ok, _}, &1))
      {:ok, Enum.map(successful_results, fn {:ok, data} -> data end)}
    end
  end

  @spec adjust_threshold_for_cluster(float(), [map()]) :: float()
  defp adjust_threshold_for_cluster(base_threshold, fitness_data) do
    all_fitness_scores =
      fitness_data
      |> Enum.flat_map(fn %{organisms: organisms} ->
        Enum.map(organisms, fn organism -> organism.average_fitness end)
      end)

    case all_fitness_scores do
      [] ->
        base_threshold

      scores ->
        cluster_mean = Enum.sum(scores) / length(scores)
        cluster_std = calculate_standard_deviation(scores)

        # Adjust threshold based on cluster fitness distribution
        adjusted = base_threshold * cluster_mean - cluster_std * 0.1
        max(0.1, min(0.9, adjusted))
    end
  end

  @spec apply_selection_on_node(node(), float()) :: {:ok, non_neg_integer()} | {:error, term()}
  defp apply_selection_on_node(node, threshold) do
    :rpc.call(
      node,
      PrismaticAgents.Ecosystem.DistributedRegistry,
      :apply_selection_pressure,
      [threshold]
    )
  end

  # =============================================================================
  # EVOLUTION MIGRATION
  # =============================================================================

  @spec perform_evolution_migration() :: {:ok, non_neg_integer()} | {:error, term()}
  defp perform_evolution_migration do
    # Identify organisms that would benefit from different node environments
    migration_candidates = identify_migration_candidates()

    Logger.info("Found #{length(migration_candidates)} migration candidates")

    migrated_count =
      migration_candidates
      |> Enum.reduce(0, fn {organism_id, optimal_node}, acc ->
        case PrismaticAgents.Ecosystem.DistributedSupervisor.migrate_organism(
               organism_id,
               optimal_node
             ) do
          {:ok, _pid} ->
            Logger.debug("Successfully migrated #{organism_id} to #{optimal_node}")
            acc + 1

          {:error, reason} ->
            Logger.warning("Failed to migrate #{organism_id}: #{inspect(reason)}")
            acc
        end
      end)

    Logger.info("Evolution migration completed: #{migrated_count} organisms migrated")

    PrismaticAgents.Ecosystem.DistributedRegistry.trigger_evolution_event(
      :evolution_migration,
      %{
        candidates: length(migration_candidates),
        successful_migrations: migrated_count
      }
    )

    {:ok, migrated_count}
  end

  @spec identify_migration_candidates() :: [{String.t(), node()}]
  defp identify_migration_candidates do
    ecosystem_health = PrismaticAgents.Ecosystem.DistributedRegistry.ecosystem_health()
    nodes = ecosystem_health.cluster_nodes

    # For now, simple strategy: identify organisms on overloaded nodes
    ecosystem_distribution = PrismaticAgents.Ecosystem.DistributedSupervisor.get_ecosystem_distribution()

    avg_organisms_per_node = div(ecosystem_health.total_organisms, length(nodes))

    overloaded_nodes =
      ecosystem_distribution
      |> Enum.filter(fn {_node, data} -> data.organisms > avg_organisms_per_node * 1.2 end)
      |> Enum.map(fn {node, _data} -> node end)

    underloaded_nodes =
      ecosystem_distribution
      |> Enum.filter(fn {_node, data} -> data.organisms < avg_organisms_per_node * 0.8 end)
      |> Enum.map(fn {node, _data} -> node end)

    # Select organisms from overloaded nodes to migrate to underloaded nodes
    candidates =
      overloaded_nodes
      |> Enum.flat_map(fn overloaded_node ->
        # Get organisms from this node (prefer decomposers and primary producers for migration)
        candidates_from_node =
          PrismaticAgents.Ecosystem.DistributedRegistry.get_organisms_by_level([4, 5])
          |> Enum.filter(fn {_id, _pid, metadata} ->
            metadata.birth_node == overloaded_node
          end)
          |> Enum.take(2) # Limit migrations per node

        target_nodes = Enum.take(underloaded_nodes, length(candidates_from_node))

        Enum.zip(candidates_from_node, target_nodes)
        |> Enum.map(fn {{organism_id, _pid, _metadata}, target_node} ->
          {organism_id, target_node}
        end)
      end)

    candidates
  end

  # =============================================================================
  # GENETIC CROSSOVER
  # =============================================================================

  @spec perform_genetic_crossover(String.t(), String.t()) :: {:ok, String.t()} | {:error, term()}
  defp perform_genetic_crossover(parent1_id, parent2_id) do
    with {:ok, _pid1, metadata1} <-
           PrismaticAgents.Ecosystem.DistributedRegistry.find_organism(parent1_id),
         {:ok, _pid2, metadata2} <-
           PrismaticAgents.Ecosystem.DistributedRegistry.find_organism(parent2_id) do
      # Perform genetic crossover across potentially different nodes
      hybrid_spec = create_hybrid_spec(metadata1, metadata2)

      # Start hybrid on optimal node
      optimal_node = calculate_optimal_node_for_hybrid(hybrid_spec)

      case start_hybrid_organism(hybrid_spec, optimal_node) do
        {:ok, hybrid_id} ->
          Logger.info(
            "Created hybrid organism #{hybrid_id} from parents #{parent1_id} + #{parent2_id}"
          )

          PrismaticAgents.Ecosystem.DistributedRegistry.trigger_evolution_event(
            :genetic_crossover,
            %{
              parent1: parent1_id,
              parent2: parent2_id,
              hybrid: hybrid_id,
              target_node: optimal_node
            }
          )

          {:ok, hybrid_id}

        {:error, reason} ->
          Logger.error("Failed to create hybrid organism: #{inspect(reason)}")
          {:error, reason}
      end
    else
      {:error, :not_found} ->
        {:error, :parent_not_found}
    end
  end

  @spec create_hybrid_spec(map(), map()) :: map()
  defp create_hybrid_spec(metadata1, metadata2) do
    # Simple genetic crossover: average properties and select random characteristics
    hybrid_id = "hybrid_#{:erlang.system_time(:nanosecond)}"

    # Average fitness targets
    avg_survival_target = (metadata1.survival_target + metadata2.survival_target) / 2

    # Average mutation rates
    avg_mutation_rate = (metadata1.mutation_rate + metadata2.mutation_rate) / 2

    # Choose food chain level (favor the higher one for better survival)
    hybrid_level = max(metadata1.food_chain_level, metadata2.food_chain_level)

    # Combine organism types
    hybrid_type =
      case {metadata1.organism_type, metadata2.organism_type} do
        {same, same} -> same
        {type1, type2} -> "hybrid_#{type1}_#{type2}"
      end

    %{
      id: hybrid_id,
      classification: classify_hybrid_level(hybrid_level),
      ecosystem: %{food_chain_level: hybrid_level},
      biological_properties: %{organism_type: hybrid_type},
      fitness: %{survival_rate_target: avg_survival_target},
      mutation_rate: avg_mutation_rate
    }
  end

  @spec classify_hybrid_level(0..5) :: String.t()
  defp classify_hybrid_level(0), do: "ultimate_apex_predator"
  defp classify_hybrid_level(1), do: "apex_predator"
  defp classify_hybrid_level(2), do: "large_predator"
  defp classify_hybrid_level(3), do: "medium_predator"
  defp classify_hybrid_level(4), do: "primary_producer"
  defp classify_hybrid_level(5), do: "decomposer"

  @spec calculate_optimal_node_for_hybrid(map()) :: node()
  defp calculate_optimal_node_for_hybrid(hybrid_spec) do
    # Select node with least organisms of the same level
    ecosystem_distribution = PrismaticAgents.Ecosystem.DistributedSupervisor.get_ecosystem_distribution()
    target_level = hybrid_spec.ecosystem.food_chain_level

    ecosystem_distribution
    |> Enum.min_by(fn {_node, data} ->
      Map.get(data.by_level, target_level, 0)
    end)
    |> elem(0)
  end

  @spec start_hybrid_organism(map(), node()) :: {:ok, String.t()} | {:error, term()}
  defp start_hybrid_organism(hybrid_spec, target_node) do
    case PrismaticAgents.Ecosystem.DistributedSupervisor.start_organism(hybrid_spec) do
      {:ok, _pid} -> {:ok, hybrid_spec.id}
      error -> error
    end
  end

  # =============================================================================
  # ECOSYSTEM OPTIMIZATION
  # =============================================================================

  @spec perform_ecosystem_optimization() :: :ok
  defp perform_ecosystem_optimization do
    Logger.debug("Performing periodic ecosystem optimization")

    ecosystem_health = PrismaticAgents.Ecosystem.DistributedRegistry.ecosystem_health()

    # Check ecosystem balance
    check_ecosystem_balance(ecosystem_health)

    # Monitor cluster coherence
    monitor_cluster_coherence(ecosystem_health)

    # Cleanup stale organisms
    cleanup_stale_organisms()

    :ok
  end

  @spec check_ecosystem_balance(map()) :: :ok
  defp check_ecosystem_balance(ecosystem_health) do
    food_chain_levels = ecosystem_health.food_chain_levels

    # Check if we have proper pyramid structure (more producers than consumers)
    level_counts =
      food_chain_levels
      |> Enum.map(fn {level, data} -> {level, data.count} end)
      |> Map.new()

    apex_count = Map.get(level_counts, 0, 0) + Map.get(level_counts, 1, 0)
    producer_count = Map.get(level_counts, 4, 0) + Map.get(level_counts, 5, 0)

    if producer_count < apex_count * 2 do
      Logger.warning(
        "Ecosystem imbalance detected: " <>
          "#{apex_count} apex organisms vs #{producer_count} producers"
      )

      PrismaticAgents.Ecosystem.DistributedRegistry.trigger_evolution_event(
        :ecosystem_imbalance,
        %{
          apex_count: apex_count,
          producer_count: producer_count,
          recommendation: :increase_producers
        }
      )
    end

    :ok
  end

  @spec monitor_cluster_coherence(map()) :: :ok
  defp monitor_cluster_coherence(ecosystem_health) do
    coherence = ecosystem_health.ecosystem_coherence

    case coherence do
      c when c < 0.3 ->
        Logger.warning("Low cluster coherence detected: #{coherence}")

        PrismaticAgents.Ecosystem.DistributedRegistry.trigger_evolution_event(
          :low_coherence_warning,
          %{coherence: coherence, recommendation: :increase_migration}
        )

      _ ->
        :ok
    end
  end

  @spec cleanup_stale_organisms() :: :ok
  defp cleanup_stale_organisms do
    # In a more sophisticated implementation, this would:
    # 1. Find organisms that haven't updated fitness in a long time
    # 2. Check for orphaned registry entries
    # 3. Clean up zombie processes
    Logger.debug("Stale organism cleanup completed")
    :ok
  end

  # =============================================================================
  # HELPERS
  # =============================================================================

  @spec should_apply_selection_pressure?(map()) :: boolean()
  defp should_apply_selection_pressure?(ecosystem_health) do
    # Apply selection pressure if:
    # 1. Total organisms exceed some threshold
    # 2. Average fitness is dropping
    # 3. Ecosystem coherence is low

    ecosystem_health.total_organisms > 50 or
      ecosystem_health.ecosystem_coherence < 0.4
  end

  @spec calculate_selection_intensity(map()) :: intensity()
  defp calculate_selection_intensity(ecosystem_health) do
    coherence = ecosystem_health.ecosystem_coherence
    total_organisms = ecosystem_health.total_organisms

    cond do
      coherence < 0.2 or total_organisms > 200 -> :extreme
      coherence < 0.4 or total_organisms > 150 -> :heavy
      coherence < 0.6 or total_organisms > 100 -> :moderate
      true -> :light
    end
  end

  @spec should_trigger_migration?(map()) :: boolean()
  defp should_trigger_migration?(ecosystem_distribution) do
    if map_size(ecosystem_distribution) < 2 do
      false
    else
      organism_counts = Enum.map(ecosystem_distribution, fn {_node, data} -> data.organisms end)
      max_count = Enum.max(organism_counts)
      min_count = Enum.min(organism_counts)

      # Trigger if imbalance is > 50%
      max_count > min_count * 1.5
    end
  end

  @spec calculate_standard_deviation([float()]) :: float()
  defp calculate_standard_deviation([]), do: 0.0
  defp calculate_standard_deviation([_single]), do: 0.0

  defp calculate_standard_deviation(values) do
    mean = Enum.sum(values) / length(values)

    variance =
      values
      |> Enum.map(fn value -> :math.pow(value - mean, 2) end)
      |> Enum.sum()
      |> then(&(&1 / length(values)))

    :math.sqrt(variance)
  end

  # =============================================================================
  # SCHEDULING
  # =============================================================================

  @spec schedule_selection_pressure() :: reference()
  defp schedule_selection_pressure do
    Process.send_after(self(), :selection_pressure_check, @selection_pressure_interval)
  end

  @spec schedule_migration_check() :: reference()
  defp schedule_migration_check do
    Process.send_after(self(), :migration_check, @migration_check_interval)
  end

  @spec schedule_ecosystem_optimization() :: reference()
  defp schedule_ecosystem_optimization do
    Process.send_after(self(), :ecosystem_optimization, @ecosystem_optimization_interval)
  end
end