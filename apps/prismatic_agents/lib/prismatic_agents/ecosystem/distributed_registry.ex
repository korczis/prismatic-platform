# TACH:EXEMPT - Pre-existing module, 1-line PubSub name fix only
defmodule PrismaticAgents.Ecosystem.DistributedRegistry do
  @moduledoc """
  Distributed organism registry implementing neuroevolution doctrine
  across cluster nodes.

  Maps biological concepts to Horde distributed primitives:
  - Organism = Registered process with fitness metadata
  - Ecosystem = Cluster-wide registry state
  - Evolution = Dynamic registration/deregistration based on fitness
  """

  use Horde.Registry

  @vsn "1.0.0"

  require Logger

  @type organism_id :: String.t()
  @type biological_metadata :: %{
          food_chain_level: 0..5,
          organism_type: String.t(),
          fitness_score: float(),
          birth_node: node(),
          mutation_rate: float(),
          survival_target: float()
        }

  # =============================================================================
  # PUBLIC API
  # =============================================================================

  @doc """
  Start the distributed registry with cluster membership.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(init_arg) do
    Horde.Registry.start_link(__MODULE__, init_arg, name: __MODULE__)
  end

  @impl true
  def init(init_arg) do
    [members: :auto]
    |> Keyword.merge(init_arg)
    |> Horde.Registry.init()
  end

  # =============================================================================
  # ORGANISM MANAGEMENT
  # =============================================================================

  @doc """
  Register an organism in the distributed ecosystem.

  ## Examples

      iex> organism_spec = %{
      ...>   id: "supreme-coordinator",
      ...>   ecosystem: %{food_chain_level: 1},
      ...>   biological_properties: %{organism_type: "apex_predator"},
      ...>   mutation_rate: 0.03,
      ...>   fitness: %{survival_rate_target: 0.99}
      ...> }
      iex> start_organism(organism_spec)
      {:ok, pid}
  """
  @spec start_organism(map(), node() | nil) :: {:ok, pid()} | {:error, term()}
  def start_organism(organism_spec, node \\ nil) do
    organism_id = organism_spec.id

    biological_metadata = %{
      food_chain_level: organism_spec.ecosystem.food_chain_level,
      organism_type: organism_spec.biological_properties.organism_type,
      fitness_score: 0.0,
      birth_node: node || Node.self(),
      mutation_rate: organism_spec.mutation_rate,
      survival_target: organism_spec.fitness.survival_rate_target
    }

    case Horde.Registry.register(__MODULE__, organism_id, biological_metadata) do
      {:ok, pid} ->
        Logger.info(
          "Organism registered: #{organism_id} on #{node || Node.self()} " <>
            "(level #{biological_metadata.food_chain_level})"
        )

        {:ok, pid}

      {:error, {:already_registered, pid}} ->
        Logger.warning("Organism #{organism_id} already registered with pid #{inspect(pid)}")
        {:ok, pid}

      error ->
        error
    end
  end

  @doc """
  Find an organism anywhere in the distributed ecosystem.
  """
  @spec find_organism(organism_id()) :: {:ok, pid(), biological_metadata()} | {:error, :not_found}
  def find_organism(organism_id) do
    case Horde.Registry.lookup(__MODULE__, organism_id) do
      [{pid, metadata}] -> {:ok, pid, metadata}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  Update organism fitness score across the cluster.
  """
  @spec update_fitness(organism_id(), float()) :: :ok | {:error, term()}
  def update_fitness(organism_id, new_fitness) when is_float(new_fitness) do
    case Horde.Registry.update_value(__MODULE__, organism_id, fn metadata ->
           %{metadata | fitness_score: new_fitness}
         end) do
      {:ok, {_old_value, _new_value}} ->
        Logger.debug("Updated fitness for #{organism_id}: #{new_fitness}")
        :ok

      :error ->
        {:error, :organism_not_found}
    end
  end

  # =============================================================================
  # ECOSYSTEM HEALTH
  # =============================================================================

  @doc """
  Analyze ecosystem health across all cluster nodes.
  """
  @spec ecosystem_health() :: %{
          food_chain_levels: %{
            non_neg_integer() => %{
              count: non_neg_integer(),
              average_fitness: float(),
              node_distribution: %{node() => non_neg_integer()}
            }
          },
          total_organisms: non_neg_integer(),
          cluster_nodes: [node()],
          ecosystem_coherence: float()
        }
  def ecosystem_health do
    organisms =
      __MODULE__
      |> Horde.Registry.select([{{:"$1", :"$2", :"$3"}, [], [{{:"$1", :"$2", :"$3"}}]}])

    total_organisms = length(organisms)

    food_chain_levels =
      organisms
      |> Enum.group_by(fn {_id, _pid, metadata} -> metadata.food_chain_level end)
      |> Map.new(fn {level, level_organisms} ->
        {level,
         %{
           count: length(level_organisms),
           average_fitness: calculate_average_fitness(level_organisms),
           node_distribution: analyze_node_distribution(level_organisms)
         }}
      end)

    coherence = calculate_ecosystem_coherence(organisms)

    %{
      total_organisms: total_organisms,
      food_chain_levels: food_chain_levels,
      cluster_nodes: [Node.self() | Node.list()],
      ecosystem_coherence: coherence
    }
  end

  @doc """
  Apply selection pressure across the entire distributed ecosystem.
  """
  @spec apply_selection_pressure(float()) :: {:ok, non_neg_integer()} | {:error, term()}
  def apply_selection_pressure(fitness_threshold) when is_float(fitness_threshold) do
    Logger.info("Applying cluster-wide selection pressure with threshold: #{fitness_threshold}")

    weak_organisms =
      __MODULE__
      |> Horde.Registry.select([{{:"$1", :"$2", :"$3"}, [], [{{:"$1", :"$2", :"$3"}}]}])
      |> Enum.filter(fn {_id, _pid, metadata} ->
        metadata.fitness_score < fitness_threshold
      end)

    eliminated_count =
      Enum.reduce(weak_organisms, 0, fn {id, pid, metadata}, acc ->
        case GenServer.stop(pid, :selection_pressure) do
          :ok ->
            Logger.info(
              "Organism #{id} eliminated by selection pressure " <>
                "(fitness: #{metadata.fitness_score}, level: #{metadata.food_chain_level})"
            )

            acc + 1

          {:error, reason} ->
            Logger.warning("Failed to eliminate organism #{id}: #{inspect(reason)}")
            acc
        end
      end)

    Logger.info("Selection pressure eliminated #{eliminated_count} organisms cluster-wide")
    {:ok, eliminated_count}
  end

  # =============================================================================
  # DISTRIBUTED EVOLUTION
  # =============================================================================

  @doc """
  Trigger cross-cluster evolution event.
  """
  @spec trigger_evolution_event(atom(), map()) :: :ok
  def trigger_evolution_event(event_type, data \\ %{}) do
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "ecosystem:evolution",
      {:evolution_event, event_type, data}
    )
  end

  @doc """
  Get organisms by food chain level across cluster.
  """
  @spec get_organisms_by_level([non_neg_integer()]) :: [
          {organism_id(), pid(), biological_metadata()}
        ]
  def get_organisms_by_level(levels) when is_list(levels) do
    __MODULE__
    |> Horde.Registry.select([{{:"$1", :"$2", :"$3"}, [], [{{:"$1", :"$2", :"$3"}}]}])
    |> Enum.filter(fn {_id, _pid, metadata} ->
      metadata.food_chain_level in levels
    end)
  end

  # =============================================================================
  # PRIVATE HELPERS
  # =============================================================================

  @spec calculate_average_fitness([{organism_id(), pid(), biological_metadata()}]) :: float()
  defp calculate_average_fitness([]), do: 0.0

  defp calculate_average_fitness(organisms) do
    total_fitness =
      organisms
      |> Enum.map(fn {_id, _pid, metadata} -> metadata.fitness_score end)
      |> Enum.sum()

    total_fitness / length(organisms)
  end

  @spec analyze_node_distribution([{organism_id(), pid(), biological_metadata()}]) :: %{
          node() => non_neg_integer()
        }
  defp analyze_node_distribution(organisms) do
    organisms
    |> Enum.group_by(fn {_id, _pid, metadata} -> metadata.birth_node end)
    |> Map.new(fn {node, node_organisms} -> {node, length(node_organisms)} end)
  end

  @spec calculate_ecosystem_coherence([{organism_id(), pid(), biological_metadata()}]) :: float()
  defp calculate_ecosystem_coherence([]), do: 0.0

  defp calculate_ecosystem_coherence(organisms) do
    # Calculate coherence based on fitness distribution and level balance
    fitness_scores = Enum.map(organisms, fn {_id, _pid, metadata} -> metadata.fitness_score end)
    fitness_variance = calculate_variance(fitness_scores)

    # Lower variance = higher coherence
    # Note: Using comparison instead of pattern matching to avoid OTP 27+ float matching issues
    if fitness_variance == 0.0 do
      1.0
    else
      1.0 / (1.0 + fitness_variance)
    end
  end

  @spec calculate_variance([float()]) :: float()
  defp calculate_variance([]), do: 0.0
  defp calculate_variance([_single]), do: 0.0

  defp calculate_variance(values) do
    mean = Enum.sum(values) / length(values)

    variance =
      values
      |> Enum.map(fn value -> :math.pow(value - mean, 2) end)
      |> Enum.sum()
      |> then(&(&1 / length(values)))

    variance
  end
end
