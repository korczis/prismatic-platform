# Horde Distributed Neuroevolution Architecture

**Version**: 1.0.0
**Status**: COSMIC CLEARANCE - Distributed Ecosystem Design
**Authority**: ARCHER SUPREME Mission
**Date**: 2025-12-14

---

## Overview

Revolutionary architecture transforming Prismatic's 312 evolutionary organisms from single-node ecosystem to **distributed swarm intelligence** using Horde.Registry and Horde.Supervisor.

---

## Distributed Ecosystem Architecture

### Core Components

#### 1. Horde.Registry Integration
```elixir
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

  # Organism registration with biological metadata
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

    Horde.Registry.register(__MODULE__, organism_id, biological_metadata)
  end

  # Distributed organism discovery
  def find_organism(organism_id) do
    case Horde.Registry.lookup(__MODULE__, organism_id) do
      [{pid, metadata}] -> {:ok, pid, metadata}
      [] -> {:error, :organism_not_found}
    end
  end

  # Ecosystem health monitoring across cluster
  def ecosystem_health() do
    __MODULE__
    |> Horde.Registry.select([{{:"$1", :"$2", :"$3"}, [], [{{:"$1", :"$2", :"$3"}}]}])
    |> Enum.group_by(fn {_id, _pid, metadata} -> metadata.food_chain_level end)
    |> Map.new(fn {level, organisms} ->
      {level, %{
        count: length(organisms),
        average_fitness: calculate_average_fitness(organisms),
        node_distribution: analyze_node_distribution(organisms)
      }}
    end)
  end

  # Evolution pressure: eliminate weak organisms cluster-wide
  def apply_selection_pressure(fitness_threshold) do
    weak_organisms =
      __MODULE__
      |> Horde.Registry.select([{{:"$1", :"$2", :"$3"}, [], [{{:"$1", :"$2", :"$3"}}]}])
      |> Enum.filter(fn {_id, _pid, metadata} ->
        metadata.fitness_score < fitness_threshold
      end)

    Enum.each(weak_organisms, fn {id, pid, _metadata} ->
      GenServer.stop(pid, :selection_pressure)
      Logger.info("Organism #{id} eliminated by selection pressure")
    end)

    length(weak_organisms)
  end
end
```

#### 2. Horde.Supervisor Integration
```elixir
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

  def start_link(init_arg) do
    Horde.DynamicSupervisor.start_link(__MODULE__, init_arg, name: __MODULE__)
  end

  @impl true
  def init(_init_arg) do
    [strategy: :one_for_one, members: :auto]
    |> Horde.DynamicSupervisor.init()
  end

  # Start organism with biological supervision
  def start_organism(organism_spec) do
    child_spec = %{
      id: organism_spec.id,
      start: {PrismaticAgents.Organism, :start_link, [organism_spec]},
      restart: biological_restart_strategy(organism_spec),
      type: :worker
    }

    case Horde.DynamicSupervisor.start_child(__MODULE__, child_spec) do
      {:ok, pid} ->
        # Register in distributed registry
        PrismaticAgents.Ecosystem.DistributedRegistry.start_organism(organism_spec)
        {:ok, pid}
      error -> error
    end
  end

  # Biological restart strategy based on organism type
  defp biological_restart_strategy(organism_spec) do
    case organism_spec.classification do
      "ultimate_apex_predator" -> :permanent  # Critical organisms always restart
      "apex_predator" -> :permanent
      "large_predator" -> :transient         # Restart only if terminated normally
      "primary_producer" -> :transient
      "decomposer" -> :temporary             # Don't restart - let ecosystem adapt
      _ -> :transient
    end
  end

  # Cross-node organism migration for load balancing
  def migrate_organism(organism_id, target_node) do
    with {:ok, pid, metadata} <- DistributedRegistry.find_organism(organism_id),
         :ok <- GenServer.stop(pid, :migration),
         {:ok, new_pid} <- start_organism_on_node(organism_id, target_node) do
      Logger.info("Organism #{organism_id} migrated from #{Node.self()} to #{target_node}")
      {:ok, new_pid}
    end
  end

  # Ecosystem rebalancing across nodes
  def rebalance_ecosystem() do
    nodes = [Node.self() | Node.list()]
    ecosystem_state = DistributedRegistry.ecosystem_health()

    # Calculate optimal distribution
    optimal_distribution = calculate_optimal_distribution(ecosystem_state, nodes)

    # Execute migrations to achieve balance
    execute_migrations(optimal_distribution)
  end
end
```

#### 3. Distributed Organism Protocol
```elixir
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
  require Logger

  defstruct [
    :id, :spec, :fitness_score, :birth_time, :mutation_count,
    :epistemological_state, :ecosystem_connections
  ]

  def start_link(organism_spec) do
    GenServer.start_link(__MODULE__, organism_spec, name: via_registry(organism_spec.id))
  end

  # Distributed organism addressing via Horde.Registry
  defp via_registry(organism_id) do
    {:via, Horde.Registry, {PrismaticAgents.Ecosystem.DistributedRegistry, organism_id}}
  end

  @impl true
  def init(organism_spec) do
    state = %__MODULE__{
      id: organism_spec.id,
      spec: organism_spec,
      fitness_score: 0.0,
      birth_time: DateTime.utc_now(),
      mutation_count: 0,
      epistemological_state: initialize_epistemological_state(organism_spec),
      ecosystem_connections: []
    }

    # Schedule distributed fitness evaluation
    schedule_fitness_evaluation()

    # Establish ecosystem connections
    establish_ecosystem_connections(state)

    {:ok, state}
  end

  # Distributed communication with other organisms
  def send_signal(target_organism_id, signal) do
    case DistributedRegistry.find_organism(target_organism_id) do
      {:ok, pid, _metadata} ->
        GenServer.cast(pid, {:ecosystem_signal, signal})
        :ok
      {:error, :organism_not_found} ->
        {:error, :target_not_found}
    end
  end

  @impl true
  def handle_cast({:ecosystem_signal, signal}, state) do
    # Process signal according to neuroevolution doctrine
    new_state = process_ecosystem_signal(signal, state)
    {:noreply, new_state}
  end

  # Distributed fitness evaluation
  @impl true
  def handle_info(:evaluate_fitness, state) do
    cluster_fitness = evaluate_cluster_fitness(state)

    # Update fitness in distributed registry
    Horde.Registry.update_value(
      PrismaticAgents.Ecosystem.DistributedRegistry,
      state.id,
      fn metadata ->
        %{metadata | fitness_score: cluster_fitness}
      end
    )

    # Apply selection pressure if fitness too low
    if cluster_fitness < state.spec.fitness.survival_rate_target do
      apply_evolutionary_pressure(state)
    end

    schedule_fitness_evaluation()
    {:noreply, %{state | fitness_score: cluster_fitness}}
  end

  # Runtime evolution implementation (Axiom 1)
  def handle_info(:runtime_evolution, state) do
    if should_mutate?(state) do
      mutated_state = apply_runtime_mutation(state)
      schedule_runtime_evolution()
      {:noreply, mutated_state}
    else
      schedule_runtime_evolution()
      {:noreply, state}
    end
  end

  # Distributed ecosystem establishment
  defp establish_ecosystem_connections(state) do
    # Find symbiotic organisms across cluster
    symbiotic_organisms = find_symbiotic_organisms(state.spec.ecosystem.symbiosis)

    # Establish cross-node connections
    Enum.each(symbiotic_organisms, fn organism_id ->
      send_signal(organism_id, {:establish_symbiosis, state.id})
    end)
  end

  # Cross-cluster fitness evaluation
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

    # Weighted combination based on organism type
    weights = get_fitness_weights(state.spec.classification)

    local_fitness * weights.local +
    ecosystem_fitness * weights.ecosystem +
    communication_fitness * weights.communication +
    coherence_fitness * weights.coherence
  end
end
```

---

## Distributed Ecosystem Features

### 1. Cross-Node Evolution
```elixir
defmodule PrismaticAgents.Evolution.DistributedEvolution do
  @moduledoc """
  Implements distributed evolution across cluster nodes.
  """

  # Cluster-wide selection pressure
  def apply_cluster_selection_pressure(intensity \\ :moderate) do
    nodes = [Node.self() | Node.list()]

    # Gather fitness data from all nodes
    cluster_fitness = gather_cluster_fitness(nodes)

    # Calculate selection threshold
    threshold = calculate_selection_threshold(cluster_fitness, intensity)

    # Apply selection pressure across all nodes
    eliminated = Enum.reduce(nodes, 0, fn node, acc ->
      eliminated_count = :rpc.call(node, DistributedRegistry, :apply_selection_pressure, [threshold])
      acc + eliminated_count
    end)

    Logger.info("Cluster-wide selection eliminated #{eliminated} organisms")
    eliminated
  end

  # Cross-node organism migration for evolution
  def evolve_through_migration() do
    # Identify organisms that would benefit from different node environments
    migration_candidates = identify_migration_candidates()

    Enum.each(migration_candidates, fn {organism_id, optimal_node} ->
      DistributedSupervisor.migrate_organism(organism_id, optimal_node)
    end)
  end

  # Distributed genetic operations
  def cluster_genetic_crossover(parent1_id, parent2_id) do
    with {:ok, pid1, metadata1} <- DistributedRegistry.find_organism(parent1_id),
         {:ok, pid2, metadata2} <- DistributedRegistry.find_organism(parent2_id) do

      # Perform genetic crossover across potentially different nodes
      hybrid_spec = perform_genetic_crossover(metadata1, metadata2)

      # Start hybrid on optimal node
      optimal_node = calculate_optimal_node_for_hybrid(hybrid_spec)
      start_hybrid_organism(hybrid_spec, optimal_node)
    end
  end
end
```

### 2. Distributed Ecosystem Health
```elixir
defmodule PrismaticAgents.Ecosystem.Health do
  @moduledoc """
  Monitors and maintains distributed ecosystem health.
  """

  # Cluster-wide ecosystem health monitoring
  def monitor_distributed_health() do
    nodes = [Node.self() | Node.list()]

    health_reports = Enum.map(nodes, fn node ->
      {node, :rpc.call(node, DistributedRegistry, :ecosystem_health, [])}
    end)

    analyze_cluster_health(health_reports)
  end

  # Cross-node load balancing for ecosystem optimization
  def optimize_ecosystem_distribution() do
    current_distribution = get_current_distribution()
    optimal_distribution = calculate_optimal_distribution()

    if significant_imbalance?(current_distribution, optimal_distribution) do
      DistributedSupervisor.rebalance_ecosystem()
    end
  end

  # Distributed coherence measurement
  def measure_distributed_coherence() do
    # Measure coherence across all organisms in cluster
    all_organisms = gather_all_organisms_metadata()

    coherence_score = calculate_coherence_score(all_organisms)

    %{
      cluster_coherence: coherence_score,
      node_coherence: calculate_per_node_coherence(),
      ecosystem_stability: assess_ecosystem_stability()
    }
  end
end
```

---

## Migration Benefits

### Performance Benefits
- **Horizontal Scaling**: Ecosystem scales across multiple nodes
- **Load Distribution**: Organisms distributed based on computational needs
- **Fault Tolerance**: Node failures don't destroy entire ecosystem
- **Resource Optimization**: Organisms migrate to optimal nodes

### Neuroevolution Enhancements
- **Distributed Selection**: Selection pressure across entire cluster
- **Cross-Node Evolution**: Organisms can evolve between different environments
- **Ecosystem Resilience**: Multi-node ecosystem survives individual failures
- **Swarm Intelligence**: Collective intelligence emerges from distributed coordination

### Biological Architecture Improvements
- **Distributed Food Chain**: Food chain levels can span multiple nodes
- **Environmental Diversity**: Different nodes provide different "environments"
- **Migration Patterns**: Organisms can migrate like biological species
- **Ecosystem Specialization**: Nodes can specialize in different organism types

---

## Implementation Strategy

### Phase 1: Foundation
1. Add Horde dependencies
2. Implement DistributedRegistry
3. Implement DistributedSupervisor
4. Create base Organism protocol

### Phase 2: Migration
1. Migrate apex predators first (L0-L1)
2. Migrate strategic coordinators (L2)
3. Migrate specialists (L3-L4)
4. Migrate utility organisms (L5)

### Phase 3: Optimization
1. Implement cross-node evolution
2. Add ecosystem health monitoring
3. Optimize organism distribution
4. Implement distributed genetic operations

---

## Configuration

### Cluster Setup
```elixir
# config/config.exs
config :prismatic_agents,
  distributed_ecosystem: true,
  cluster_nodes: [:node1@host1, :node2@host2, :node3@host3],
  ecosystem_distribution: %{
    apex_predators: [:node1],           # Critical organisms on dedicated node
    coordinators: [:node1, :node2],     # Redundant coordination
    specialists: [:node2, :node3],      # Knowledge production distributed
    utilities: [:node3]                 # Utilities on separate node
  }
```

### Horde Configuration
```elixir
# In application.ex
children = [
  {Horde.Registry, [name: PrismaticAgents.Ecosystem.DistributedRegistry, keys: :unique]},
  {Horde.DynamicSupervisor, [name: PrismaticAgents.Ecosystem.DistributedSupervisor, strategy: :one_for_one]},
  {PrismaticAgents.Ecosystem.Health, []},
  {PrismaticAgents.Evolution.DistributedEvolution, []}
]
```

---

## Success Metrics

### Distributed Performance
- **Ecosystem Scalability**: Linear scaling across nodes
- **Fault Tolerance**: <5% performance impact on node failure
- **Load Balance**: <10% variance in node utilization
- **Migration Efficiency**: <100ms organism migration time

### Neuroevolution Enhancement
- **Distributed Fitness**: Accurate fitness across cluster
- **Cross-Node Evolution**: Successful organism migration and evolution
- **Ecosystem Health**: Maintained across all nodes
- **Swarm Intelligence**: Emergent collective behaviors

---

**Status**: Architecture Design Complete
**Authority**: ARCHER SUPREME Command
**Implementation**: Ready for Phase 3 - Horde Migration Strategy

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
