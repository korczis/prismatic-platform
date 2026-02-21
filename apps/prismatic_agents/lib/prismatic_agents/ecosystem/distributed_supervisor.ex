defmodule PrismaticAgents.Ecosystem.DistributedSupervisor do
  @moduledoc """
  Distributed supervision implementing biological food chain across cluster.

  Biological mapping:
  - Supervisor = Ecosystem niche coordinator
  - Child processes = Organisms in ecosystem
  - Restart strategy = Regeneration protocol
  - Node failure = Environmental pressure
  """

  use Horde.DynamicSupervisor

  @vsn "1.0.0"

  require Logger

  @type organism_spec :: %{
          id: String.t(),
          classification: String.t(),
          ecosystem: %{food_chain_level: 0..5},
          biological_properties: map(),
          fitness: %{survival_rate_target: float()},
          mutation_rate: float()
        }

  # =============================================================================
  # PUBLIC API
  # =============================================================================

  @doc """
  Start the distributed supervisor with cluster membership.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(init_arg) do
    Horde.DynamicSupervisor.start_link(__MODULE__, init_arg, name: __MODULE__)
  end

  @impl true
  def init(_init_arg) do
    [
      strategy: :one_for_one,
      members: :auto,
      distribution_strategy: Horde.UniformDistribution
    ]
    |> Horde.DynamicSupervisor.init()
  end

  # =============================================================================
  # ORGANISM LIFECYCLE
  # =============================================================================

  @doc """
  Start organism with biological supervision and distributed registry.

  ## Examples

      iex> organism_spec = %{
      ...>   id: "supreme-coordinator",
      ...>   classification: "apex_predator",
      ...>   ecosystem: %{food_chain_level: 1},
      ...>   biological_properties: %{organism_type: "apex_coordinator"},
      ...>   fitness: %{survival_rate_target: 0.99},
      ...>   mutation_rate: 0.03
      ...> }
      iex> start_organism(organism_spec)
      {:ok, pid}
  """
  @spec start_organism(organism_spec()) :: {:ok, pid()} | {:error, term()}
  def start_organism(organism_spec) do
    child_spec = %{
      id: organism_spec.id,
      start: {PrismaticAgents.Organism, :start_link, [organism_spec]},
      restart: biological_restart_strategy(organism_spec),
      type: :worker,
      modules: [PrismaticAgents.Organism]
    }

    Logger.info(
      "Starting organism: #{organism_spec.id} " <>
        "(#{organism_spec.classification}, level #{organism_spec.ecosystem.food_chain_level})"
    )

    case Horde.DynamicSupervisor.start_child(__MODULE__, child_spec) do
      {:ok, pid} ->
        # Register in distributed registry
        case PrismaticAgents.Ecosystem.DistributedRegistry.start_organism(organism_spec) do
          {:ok, _registry_pid} ->
            Logger.info("Organism #{organism_spec.id} registered in distributed ecosystem")

            # Emit ecosystem event
            PrismaticAgents.Ecosystem.DistributedRegistry.trigger_evolution_event(
              :organism_birth,
              %{
                organism_id: organism_spec.id,
                food_chain_level: organism_spec.ecosystem.food_chain_level,
                node: Node.self()
              }
            )

            {:ok, pid}

          {:error, registry_error} ->
            # Stop the started process if registry failed
            GenServer.stop(pid, :registry_failure)
            {:error, {:registry_failed, registry_error}}
        end

      error ->
        Logger.error("Failed to start organism #{organism_spec.id}: #{inspect(error)}")
        error
    end
  end

  @doc """
  Stop organism and clean up distributed registry.
  """
  @spec stop_organism(String.t(), term()) :: :ok | {:error, term()}
  def stop_organism(organism_id, reason \\ :normal) do
    case PrismaticAgents.Ecosystem.DistributedRegistry.find_organism(organism_id) do
      {:ok, pid, metadata} ->
        Logger.info(
          "Stopping organism: #{organism_id} " <>
            "(level #{metadata.food_chain_level}, reason: #{inspect(reason)})"
        )

        case Horde.DynamicSupervisor.terminate_child(__MODULE__, pid) do
          :ok ->
            # Emit ecosystem event
            PrismaticAgents.Ecosystem.DistributedRegistry.trigger_evolution_event(
              :organism_death,
              %{
                organism_id: organism_id,
                food_chain_level: metadata.food_chain_level,
                reason: reason,
                node: Node.self()
              }
            )

            :ok

          error ->
            Logger.error("Failed to stop organism #{organism_id}: #{inspect(error)}")
            error
        end

      {:error, :not_found} ->
        Logger.warning("Cannot stop organism #{organism_id}: not found in registry")
        {:error, :not_found}
    end
  end

  # =============================================================================
  # MIGRATION AND LOAD BALANCING
  # =============================================================================

  @doc """
  Migrate organism to target node for load balancing.
  """
  @spec migrate_organism(String.t(), node()) :: {:ok, pid()} | {:error, term()}
  def migrate_organism(organism_id, target_node) when is_atom(target_node) do
    case PrismaticAgents.Ecosystem.DistributedRegistry.find_organism(organism_id) do
      {:ok, pid, metadata} ->
        if metadata.birth_node == target_node do
          Logger.info("Organism #{organism_id} already on target node #{target_node}")
          {:ok, pid}
        else
          Logger.info(
            "Migrating organism #{organism_id} " <>
              "from #{metadata.birth_node} to #{target_node}"
          )

          perform_migration(organism_id, pid, target_node, metadata)
        end

      {:error, :not_found} ->
        Logger.error("Cannot migrate organism #{organism_id}: not found")
        {:error, :not_found}
    end
  end

  @doc """
  Rebalance ecosystem across cluster nodes.
  """
  @spec rebalance_ecosystem() :: {:ok, %{migrations: non_neg_integer()}} | {:error, term()}
  def rebalance_ecosystem do
    Logger.info("Starting ecosystem rebalancing across cluster")

    nodes = [Node.self() | Node.list()]
    ecosystem_state = PrismaticAgents.Ecosystem.DistributedRegistry.ecosystem_health()

    # Calculate optimal distribution
    optimal_distribution = calculate_optimal_distribution(ecosystem_state, nodes)

    # Execute migrations to achieve balance
    migration_results = execute_migrations(optimal_distribution)

    successful_migrations =
      migration_results
      |> Enum.count(fn {_organism_id, result} -> match?({:ok, _}, result) end)

    Logger.info("Ecosystem rebalancing completed: #{successful_migrations} migrations")

    PrismaticAgents.Ecosystem.DistributedRegistry.trigger_evolution_event(
      :ecosystem_rebalanced,
      %{migrations: successful_migrations, target_nodes: nodes}
    )

    {:ok, %{migrations: successful_migrations}}
  end

  # =============================================================================
  # BIOLOGICAL RESTART STRATEGIES
  # =============================================================================

  @doc """
  Get biological restart strategy based on organism classification.
  """
  @spec biological_restart_strategy(organism_spec()) :: :permanent | :transient | :temporary
  def biological_restart_strategy(organism_spec) do
    case organism_spec.classification do
      "ultimate_apex_predator" -> :permanent # Critical organisms always restart
      "apex_predator" -> :permanent
      "large_predator" -> :transient # Restart only if terminated normally
      "medium_predator" -> :transient
      "primary_producer" -> :transient
      "decomposer" -> :temporary # Don't restart - let ecosystem adapt
      _ -> :transient
    end
  end

  # =============================================================================
  # ECOSYSTEM MONITORING
  # =============================================================================

  @doc """
  Get current ecosystem process distribution across cluster.
  """
  @spec get_ecosystem_distribution() :: %{
          node() => %{
            organisms: non_neg_integer(),
            by_level: %{non_neg_integer() => non_neg_integer()}
          }
        }
  def get_ecosystem_distribution do
    ecosystem_health = PrismaticAgents.Ecosystem.DistributedRegistry.ecosystem_health()

    ecosystem_health.food_chain_levels
    |> Enum.flat_map(fn {level, level_data} ->
      Enum.map(level_data.node_distribution, fn {node, count} ->
        {node, level, count}
      end)
    end)
    |> Enum.group_by(fn {node, _level, _count} -> node end)
    |> Map.new(fn {node, node_data} ->
      total_organisms = Enum.sum(Enum.map(node_data, fn {_node, _level, count} -> count end))

      by_level =
        node_data
        |> Enum.map(fn {_node, level, count} -> {level, count} end)
        |> Map.new()

      {node, %{organisms: total_organisms, by_level: by_level}}
    end)
  end

  # =============================================================================
  # PRIVATE HELPERS
  # =============================================================================

  @spec perform_migration(String.t(), pid(), node(), map()) :: {:ok, pid()} | {:error, term()}
  defp perform_migration(organism_id, current_pid, target_node, metadata) do
    # Stop current process gracefully
    case GenServer.stop(current_pid, :migration) do
      :ok ->
        # Start on target node (Horde will handle distribution)
        organism_spec = reconstruct_organism_spec(organism_id, metadata)

        case start_organism(organism_spec) do
          {:ok, new_pid} ->
            Logger.info("Organism #{organism_id} successfully migrated to #{target_node}")

            PrismaticAgents.Ecosystem.DistributedRegistry.trigger_evolution_event(
              :organism_migrated,
              %{
                organism_id: organism_id,
                from_node: metadata.birth_node,
                to_node: target_node
              }
            )

            {:ok, new_pid}

          error ->
            Logger.error("Failed to restart organism #{organism_id} after migration: #{inspect(error)}")
            error
        end

      error ->
        Logger.error("Failed to stop organism #{organism_id} for migration: #{inspect(error)}")
        error
    end
  end

  @spec reconstruct_organism_spec(String.t(), map()) :: organism_spec()
  defp reconstruct_organism_spec(organism_id, metadata) do
    # Reconstruct organism spec from metadata
    # In production, this would be more sophisticated
    %{
      id: organism_id,
      classification: classify_from_metadata(metadata),
      ecosystem: %{food_chain_level: metadata.food_chain_level},
      biological_properties: %{organism_type: metadata.organism_type},
      fitness: %{survival_rate_target: metadata.survival_target},
      mutation_rate: metadata.mutation_rate
    }
  end

  @spec classify_from_metadata(map()) :: String.t()
  defp classify_from_metadata(metadata) do
    case metadata.food_chain_level do
      0 -> "ultimate_apex_predator"
      1 -> "apex_predator"
      2 -> "large_predator"
      3 -> "medium_predator"
      4 -> "primary_producer"
      5 -> "decomposer"
      _ -> "unknown"
    end
  end

  @spec calculate_optimal_distribution(map(), [node()]) :: [{String.t(), node()}]
  defp calculate_optimal_distribution(ecosystem_state, nodes) do
    target_per_node = div(ecosystem_state.total_organisms, length(nodes))

    current_distribution = get_ecosystem_distribution()

    # Find overloaded and underloaded nodes
    {overloaded, underloaded} =
      nodes
      |> Enum.split_with(fn node ->
        current_count = get_in(current_distribution, [node, :organisms]) || 0
        current_count > target_per_node
      end)

    # Calculate migrations needed
    calculate_migrations(overloaded, underloaded, target_per_node)
  end

  @spec calculate_migrations([node()], [node()], non_neg_integer()) :: [{String.t(), node()}]
  defp calculate_migrations(overloaded, underloaded, target_per_node) do
    # Simple algorithm: move organisms from overloaded to underloaded nodes
    # In production, this would consider organism types and dependencies

    overloaded
    |> Enum.flat_map(fn node ->
      current_distribution = get_ecosystem_distribution()
      current_count = get_in(current_distribution, [node, :organisms]) || 0
      excess = current_count - target_per_node

      if excess > 0 do
        # Get some organisms from this node to migrate
        organisms_to_migrate =
          PrismaticAgents.Ecosystem.DistributedRegistry.get_organisms_by_level([3, 4, 5])
          |> Enum.filter(fn {_id, _pid, metadata} -> metadata.birth_node == node end)
          |> Enum.take(excess)

        target_nodes = Enum.take(underloaded, excess)

        Enum.zip(organisms_to_migrate, target_nodes)
        |> Enum.map(fn {{organism_id, _pid, _metadata}, target_node} ->
          {organism_id, target_node}
        end)
      else
        []
      end
    end)
  end

  @spec execute_migrations([{String.t(), node()}]) :: [{String.t(), {:ok, pid()} | {:error, term()}}]
  defp execute_migrations(migrations) do
    Enum.map(migrations, fn {organism_id, target_node} ->
      result = migrate_organism(organism_id, target_node)
      {organism_id, result}
    end)
  end
end
