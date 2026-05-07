defmodule PrismaticAgents.Organism do
  @moduledoc """
  Base organism implementing neuroevolution doctrine in distributed environment.

  Each organism:
  - Operates under doctrine axioms
  - Communicates via distributed registry
  - Measures fitness across cluster
  - Participates in distributed evolution
  """

  use GenServer

  @vsn "1.0.0"

  require Logger

  @type t :: %__MODULE__{
          id: String.t(),
          spec: map(),
          fitness_score: float(),
          birth_time: DateTime.t(),
          mutation_count: non_neg_integer(),
          epistemological_state: map(),
          ecosystem_connections: [String.t()]
        }

  defstruct [
    :id,
    :spec,
    :fitness_score,
    :birth_time,
    :mutation_count,
    :epistemological_state,
    :ecosystem_connections
  ]

  @fitness_evaluation_interval :timer.seconds(60)
  @runtime_evolution_interval :timer.seconds(300)

  # =============================================================================
  # PUBLIC API
  # =============================================================================

  @doc """
  Start an organism process with neuroevolution capabilities.
  """
  @spec start_link(map()) :: GenServer.on_start()
  def start_link(organism_spec) do
    GenServer.start_link(__MODULE__, organism_spec, name: via_registry(organism_spec.id))
  end

  @doc """
  Send signal to another organism in the distributed ecosystem.
  """
  @spec send_signal(String.t(), map()) :: :ok | {:error, :target_not_found}
  def send_signal(target_organism_id, signal) do
    case PrismaticAgents.Ecosystem.DistributedRegistry.find_organism(target_organism_id) do
      {:ok, pid, _metadata} ->
        GenServer.cast(pid, {:ecosystem_signal, signal})
        :ok

      {:error, :not_found} ->
        {:error, :target_not_found}
    end
  end

  @doc """
  Get current organism state for monitoring.
  """
  @spec get_state(String.t()) :: {:ok, t()} | {:error, :not_found}
  def get_state(organism_id) do
    case PrismaticAgents.Ecosystem.DistributedRegistry.find_organism(organism_id) do
      {:ok, pid, _metadata} ->
        {:ok, GenServer.call(pid, :get_state, 5_000)}

      {:error, :not_found} ->
        {:error, :not_found}
    end
  end

  # =============================================================================
  # GENSERVER CALLBACKS
  # =============================================================================

  @impl true
  def init(organism_spec) do
    Logger.info("Initializing organism: #{organism_spec.id}")

    state = %__MODULE__{
      id: organism_spec.id,
      spec: organism_spec,
      fitness_score: 0.0,
      birth_time: DateTime.utc_now() |> DateTime.truncate(:second),
      mutation_count: 0,
      epistemological_state: initialize_epistemological_state(organism_spec),
      ecosystem_connections: []
    }

    # Schedule first fitness evaluation
    schedule_fitness_evaluation()

    # Schedule first evolution cycle
    schedule_runtime_evolution()

    # Establish ecosystem connections
    establish_ecosystem_connections(state)

    {:ok, state}
  end

  @impl true
  def handle_call(:get_state, _from, state) do
    {:reply, state, state}
  end

  @impl true
  def handle_cast({:ecosystem_signal, signal}, state) do
    new_state = process_ecosystem_signal(signal, state)
    {:noreply, new_state}
  end

  @impl true
  def handle_info(:evaluate_fitness, state) do
    cluster_fitness = evaluate_cluster_fitness(state)

    # Update fitness in distributed registry
    case PrismaticAgents.Ecosystem.DistributedRegistry.update_fitness(
           state.id,
           cluster_fitness
         ) do
      :ok ->
        Logger.debug("Updated fitness for #{state.id}: #{cluster_fitness}")

      {:error, reason} ->
        Logger.warning("Failed to update fitness for #{state.id}: #{inspect(reason)}")
    end

    # Apply selection pressure if fitness too low
    if cluster_fitness < state.spec.fitness.survival_rate_target do
      apply_evolutionary_pressure(state, cluster_fitness)
    end

    schedule_fitness_evaluation()
    {:noreply, %{state | fitness_score: cluster_fitness}}
  end

  @impl true
  def handle_info(:runtime_evolution, state) do
    new_state =
      if should_mutate?(state) do
        apply_runtime_mutation(state)
      else
        state
      end

    schedule_runtime_evolution()
    {:noreply, new_state}
  end

  @impl true
  def terminate(reason, state) do
    Logger.info(
      "Organism #{state.id} terminating: #{inspect(reason)} " <>
        "(lifetime: #{DateTime.diff(DateTime.utc_now(), state.birth_time)} seconds)"
    )

    # Emit death telemetry
    :telemetry.execute(
      [:prismatic_agents, :organism, :death],
      %{count: 1, lifetime_seconds: DateTime.diff(DateTime.utc_now(), state.birth_time)},
      %{organism_id: state.id, reason: reason, food_chain_level: state.spec.ecosystem.food_chain_level}
    )

    :ok
  end

  # =============================================================================
  # CODE CHANGE SUPPORT (HOT SWAP)
  # =============================================================================

  @impl true
  def code_change("1.1.0", old_state, _extra) do
    Logger.info("Upgrading organism #{old_state.id} to v1.1.0")

    new_state = %{
      old_state
      | epistemological_state:
          Map.put_new(old_state.epistemological_state, :version, "1.1.0")
    }

    {:ok, new_state}
  end

  def code_change(old_vsn, state, _extra) do
    Logger.warning("Unsupported version upgrade: #{old_vsn} for organism #{state.id}")
    {:ok, state}
  end

  # =============================================================================
  # PRIVATE FUNCTIONS - INITIALIZATION
  # =============================================================================

  @spec via_registry(String.t()) :: {:via, Horde.Registry, {module(), String.t()}}
  defp via_registry(organism_id) do
    {:via, Horde.Registry, {PrismaticAgents.Ecosystem.DistributedRegistry, organism_id}}
  end

  @spec initialize_epistemological_state(map()) :: map()
  defp initialize_epistemological_state(organism_spec) do
    %{
      belief_graph: "#{organism_spec.classification}_operations",
      modalities: ["domain_specific", "adaptation", "survival"],
      trust_network: "ecosystem_local",
      global_truth_access: false,
      inference_capabilities: ["domain_ir", "fitness_pvm"],
      knowledge_base: %{},
      current_hypotheses: []
    }
  end

  @spec establish_ecosystem_connections(t()) :: :ok
  defp establish_ecosystem_connections(state) do
    # Find symbiotic organisms in the ecosystem based on food chain relationships
    symbiotic_organisms = find_symbiotic_organisms(state.spec)

    # Establish connections
    Enum.each(symbiotic_organisms, fn organism_id ->
      send_signal(organism_id, %{
        type: :establish_symbiosis,
        from: state.id,
        metadata: %{
          food_chain_level: state.spec.ecosystem.food_chain_level,
          organism_type: state.spec.biological_properties.organism_type
        }
      })
    end)

    Logger.debug(
      "Established #{length(symbiotic_organisms)} ecosystem connections for #{state.id}"
    )

    :ok
  end

  # =============================================================================
  # PRIVATE FUNCTIONS - FITNESS EVALUATION
  # =============================================================================

  @spec evaluate_cluster_fitness(t()) :: float()
  defp evaluate_cluster_fitness(state) do
    # Measure fitness across multiple dimensions:
    # 1. Local performance
    # 2. Ecosystem integration
    # 3. Cross-node communication efficiency
    # 4. Distributed coherence contribution

    local_fitness = evaluate_local_fitness(state)
    ecosystem_fitness = evaluate_ecosystem_integration(state)
    communication_fitness = evaluate_cross_node_communication(state)
    coherence_fitness = evaluate_distributed_coherence(state)

    # Weighted combination based on organism classification
    weights = get_fitness_weights(state.spec.classification)

    weighted_fitness =
      local_fitness * weights.local +
        ecosystem_fitness * weights.ecosystem +
        communication_fitness * weights.communication +
        coherence_fitness * weights.coherence

    # Ensure fitness is between 0.0 and 1.0
    max(0.0, min(1.0, weighted_fitness))
  end

  @spec evaluate_local_fitness(t()) :: float()
  defp evaluate_local_fitness(state) do
    # Simple fitness based on age and mutation adaptability
    age_factor = min(1.0, DateTime.diff(DateTime.utc_now(), state.birth_time) / 3600.0)
    mutation_factor = 1.0 / (1.0 + state.mutation_count * 0.1)

    (age_factor * 0.7) + (mutation_factor * 0.3)
  end

  @spec evaluate_ecosystem_integration(t()) :: float()
  defp evaluate_ecosystem_integration(state) do
    # Fitness based on ecosystem connections and communication
    connection_count = length(state.ecosystem_connections)
    max_expected_connections = get_expected_connections(state.spec.ecosystem.food_chain_level)

    min(1.0, connection_count / max(1.0, max_expected_connections))
  end

  @spec evaluate_cross_node_communication(t()) :: float()
  defp evaluate_cross_node_communication(_state) do
    # Simple metric - in production would measure actual communication patterns
    cluster_size = length([Node.self() | Node.list()])

    case cluster_size do
      size when size > 1 -> 0.8 # Bonus for being in distributed environment
      _ -> 0.5 # Single node penalty
    end
  end

  @spec evaluate_distributed_coherence(t()) :: float()
  defp evaluate_distributed_coherence(_state) do
    # Measure how well this organism contributes to ecosystem coherence
    ecosystem_health = PrismaticAgents.Ecosystem.DistributedRegistry.ecosystem_health()

    case ecosystem_health.ecosystem_coherence do
      coherence when coherence > 0.8 -> 1.0
      coherence when coherence > 0.6 -> 0.8
      coherence when coherence > 0.4 -> 0.6
      _ -> 0.4
    end
  end

  @spec get_fitness_weights(String.t()) :: %{
          local: float(),
          ecosystem: float(),
          communication: float(),
          coherence: float()
        }
  defp get_fitness_weights(classification) do
    case classification do
      "ultimate_apex_predator" ->
        %{local: 0.4, ecosystem: 0.3, communication: 0.2, coherence: 0.1}

      "apex_predator" ->
        %{local: 0.3, ecosystem: 0.4, communication: 0.2, coherence: 0.1}

      "large_predator" ->
        %{local: 0.3, ecosystem: 0.3, communication: 0.3, coherence: 0.1}

      "medium_predator" ->
        %{local: 0.4, ecosystem: 0.2, communication: 0.3, coherence: 0.1}

      "primary_producer" ->
        %{local: 0.5, ecosystem: 0.2, communication: 0.2, coherence: 0.1}

      "decomposer" ->
        %{local: 0.6, ecosystem: 0.1, communication: 0.2, coherence: 0.1}

      _ ->
        %{local: 0.4, ecosystem: 0.3, communication: 0.2, coherence: 0.1}
    end
  end

  @spec get_expected_connections(0..5) :: non_neg_integer()
  defp get_expected_connections(food_chain_level) do
    case food_chain_level do
      0 -> 3 # Ultimate apex predators connect to few but critical organisms
      1 -> 5 # Apex predators coordinate broadly
      2 -> 4 # Large predators have moderate connections
      3 -> 3 # Medium predators focus on specific areas
      4 -> 2 # Primary producers have focused connections
      5 -> 1 # Decomposers have minimal connections
    end
  end

  # =============================================================================
  # PRIVATE FUNCTIONS - EVOLUTION
  # =============================================================================

  @spec apply_evolutionary_pressure(t(), float()) :: :ok
  defp apply_evolutionary_pressure(state, current_fitness) do
    survival_target = state.spec.fitness.survival_rate_target
    fitness_gap = survival_target - current_fitness

    Logger.warning(
      "Organism #{state.id} under evolutionary pressure " <>
        "(fitness: #{current_fitness}, target: #{survival_target}, gap: #{fitness_gap})"
    )

    # Emit pressure event
    PrismaticAgents.Ecosystem.DistributedRegistry.trigger_evolution_event(
      :survival_pressure,
      %{
        organism_id: state.id,
        current_fitness: current_fitness,
        target_fitness: survival_target,
        pressure_level: classify_pressure_level(fitness_gap)
      }
    )

    :ok
  end

  @spec classify_pressure_level(float()) :: atom()
  defp classify_pressure_level(fitness_gap) when fitness_gap > 0.3, do: :critical
  defp classify_pressure_level(fitness_gap) when fitness_gap > 0.2, do: :high
  defp classify_pressure_level(fitness_gap) when fitness_gap > 0.1, do: :medium
  defp classify_pressure_level(_), do: :low

  @spec should_mutate?(t()) :: boolean()
  defp should_mutate?(state) do
    mutation_rate = state.spec.mutation_rate
    :rand.uniform() < mutation_rate
  end

  @spec apply_runtime_mutation(t()) :: t()
  defp apply_runtime_mutation(state) do
    Logger.debug("Applying runtime mutation to organism #{state.id}")

    new_epistemological_state =
      state.epistemological_state
      |> Map.update(:knowledge_base, %{}, fn kb ->
        # Simple mutation: add random knowledge entry
        mutation_key = "mutation_#{:erlang.system_time(:nanosecond)}"
        Map.put(kb, mutation_key, %{discovered_at: DateTime.utc_now(), type: :adaptive})
      end)

    new_state = %{
      state
      | mutation_count: state.mutation_count + 1,
        epistemological_state: new_epistemological_state
    }

    # Emit mutation event
    PrismaticAgents.Ecosystem.DistributedRegistry.trigger_evolution_event(
      :organism_mutation,
      %{
        organism_id: state.id,
        mutation_count: new_state.mutation_count,
        mutation_type: :knowledge_expansion
      }
    )

    new_state
  end

  # =============================================================================
  # PRIVATE FUNCTIONS - ECOSYSTEM COMMUNICATION
  # =============================================================================

  @spec process_ecosystem_signal(map(), t()) :: t()
  defp process_ecosystem_signal(signal, state) do
    case signal.type do
      :establish_symbiosis ->
        handle_symbiosis_request(signal, state)

      :fitness_sharing ->
        handle_fitness_sharing(signal, state)

      :evolution_pressure ->
        handle_evolution_pressure(signal, state)

      _ ->
        Logger.debug("Unknown signal type: #{inspect(signal.type)} for organism #{state.id}")
        state
    end
  end

  @spec handle_symbiosis_request(map(), t()) :: t()
  defp handle_symbiosis_request(signal, state) do
    requesting_organism = signal.from

    # Check compatibility based on food chain levels
    if symbiosis_compatible?(state.spec, signal.metadata) do
      new_connections = [requesting_organism | state.ecosystem_connections] |> Enum.uniq()

      Logger.debug(
        "Established symbiosis: #{state.id} ↔ #{requesting_organism}"
      )

      %{state | ecosystem_connections: new_connections}
    else
      Logger.debug(
        "Rejected symbiosis request from #{requesting_organism} " <>
          "(incompatible food chain levels)"
      )

      state
    end
  end

  @spec handle_fitness_sharing(map(), t()) :: t()
  defp handle_fitness_sharing(signal, state) do
    shared_fitness = signal.fitness

    # Update epistemological state with shared knowledge
    new_epistemological_state =
      state.epistemological_state
      |> Map.update(:knowledge_base, %{}, fn kb ->
        Map.put(kb, "shared_fitness_#{signal.from}", shared_fitness)
      end)

    %{state | epistemological_state: new_epistemological_state}
  end

  @spec handle_evolution_pressure(map(), t()) :: t()
  defp handle_evolution_pressure(signal, state) do
    pressure_level = signal.pressure_level

    # Adjust mutation rate based on pressure
    new_mutation_rate =
      case pressure_level do
        :critical -> state.spec.mutation_rate * 2.0
        :high -> state.spec.mutation_rate * 1.5
        :medium -> state.spec.mutation_rate * 1.2
        :low -> state.spec.mutation_rate
      end

    new_spec = put_in(state.spec, [:mutation_rate], new_mutation_rate)

    Logger.debug(
      "Adjusted mutation rate for #{state.id}: #{state.spec.mutation_rate} → #{new_mutation_rate}"
    )

    %{state | spec: new_spec}
  end

  # =============================================================================
  # PRIVATE FUNCTIONS - HELPERS
  # =============================================================================

  @spec find_symbiotic_organisms(map()) :: [String.t()]
  defp find_symbiotic_organisms(organism_spec) do
    current_level = organism_spec.ecosystem.food_chain_level

    # Find organisms in adjacent food chain levels for potential symbiosis
    target_levels =
      case current_level do
        0 -> [1] # Ultimate apex connects down
        1 -> [0, 2] # Apex connects up and down
        level when level in 2..4 -> [level - 1, level + 1] # Connect adjacent
        5 -> [4] # Decomposers connect up
      end

    PrismaticAgents.Ecosystem.DistributedRegistry.get_organisms_by_level(target_levels)
    |> Enum.take(get_expected_connections(current_level))
    |> Enum.map(fn {organism_id, _pid, _metadata} -> organism_id end)
  end

  @spec symbiosis_compatible?(map(), map()) :: boolean()
  defp symbiosis_compatible?(my_spec, other_metadata) do
    my_level = my_spec.ecosystem.food_chain_level
    other_level = other_metadata.food_chain_level

    # Allow symbiosis with adjacent food chain levels
    abs(my_level - other_level) <= 1
  end

  @spec schedule_fitness_evaluation() :: reference()
  defp schedule_fitness_evaluation do
    Process.send_after(self(), :evaluate_fitness, @fitness_evaluation_interval)
  end

  @spec schedule_runtime_evolution() :: reference()
  defp schedule_runtime_evolution do
    Process.send_after(self(), :runtime_evolution, @runtime_evolution_interval)
  end
end
