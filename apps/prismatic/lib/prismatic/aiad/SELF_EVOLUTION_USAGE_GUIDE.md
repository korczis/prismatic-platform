# AIAD Self-Evolution Coordinator - Usage Guide

## Overview

The **AIAD Self-Evolution Coordinator** is a revolutionary self-evolving AI-Assisted Development system that implements genetic algorithms, autonomous evolution triggers, and mycelial pattern propagation to continuously improve the entire AIAD ecosystem.

## Quick Start

### 1. Start the Self-Evolution Coordinator

```elixir
# In IEx console
{:ok, _pid} = Prismatic.AIAD.SelfEvolutionCoordinator.start_link([])
```

### 2. Enable Autonomous Evolution

```elixir
# Enable auto-evolution
:ok = Prismatic.AIAD.SelfEvolutionCoordinator.set_auto_evolve(true)

# Check current status
status = Prismatic.AIAD.SelfEvolutionCoordinator.get_status()
```

### 3. Trigger Manual Evolution

```elixir
# Evolve the entire ecosystem
{:ok, result} = Prismatic.AIAD.SelfEvolutionCoordinator.evolve_ecosystem([])

# Evolve specific agents
{:ok, result} = Prismatic.AIAD.SelfEvolutionCoordinator.evolve_agents(agents: ["agent1", "agent2"])

# Propagate patterns
{:ok, result} = Prismatic.AIAD.SelfEvolutionCoordinator.propagate_patterns([])
```

## Core Features

### 🧬 Genetic Algorithm Evolution

- **Tournament Selection**: Best agents compete and reproduce
- **Crossover Operations**: Combine successful agent traits
- **Mutation**: Introduce random variations for innovation
- **Elitism**: Preserve best agents across generations

### ⚡ Autonomous Evolution Triggers (5 Types)

1. **Time-Based Trigger**: Evolution after minimum interval (default: 5 minutes)
2. **Quality Degradation**: Triggered when quality drops below threshold
3. **Fitness Decline**: When average agent fitness falls below 70%
4. **Pattern Discovery**: When 3+ high-value patterns are discovered
5. **Mycelial Pressure**: When network has 10+ pending propagations

### 🌐 Enhanced Mycelial Network

- **Cross-Domain Propagation**: Spreads patterns across 8 domains
- **Network Density Effects**: Higher density = better propagation
- **Node Reach Calculation**: Based on pattern fitness and network state
- **Propagation History**: 20-entry rolling history with statistics

### 📊 Visualization & Monitoring

- **Network Topology**: Node distribution and connection analysis
- **Active Domains**: Track which domains are engaged
- **Propagation Statistics**: Success rates and network health
- **Bottleneck Detection**: Identify network performance issues

## API Reference

### Basic Operations

```elixir
# Start coordinator
{:ok, pid} = Prismatic.AIAD.SelfEvolutionCoordinator.start_link([])

# Get current status
status = Prismatic.AIAD.SelfEvolutionCoordinator.get_status()
# => %{
#   evolution_state: :ready,
#   agent_count: 150,
#   pattern_library_size: 25,
#   mycelial_health: 0.85,
#   last_evolution: ~U[2025-12-23 10:30:00Z]
# }

# Evolve ecosystem
{:ok, result} = Prismatic.AIAD.SelfEvolutionCoordinator.evolve_ecosystem([])
# => %{
#   success: true,
#   agents_evolved: 12,
#   patterns_propagated: 8,
#   total_nodes_reached: 67,
#   cross_domain_spread: [:agent_coordination, :llm_optimization, ...]
# }
```

### Autonomous Evolution Control

```elixir
# Enable auto-evolution
:ok = Prismatic.AIAD.SelfEvolutionCoordinator.set_auto_evolve(true)

# Configure triggers
:ok = Prismatic.AIAD.SelfEvolutionCoordinator.configure_triggers([
  min_evolution_interval_ms: 300_000,  # 5 minutes
  quality_degradation_threshold: 0.95,
  enable_pattern_trigger: true
])

# Get trigger status
trigger_status = Prismatic.AIAD.SelfEvolutionCoordinator.get_trigger_status()
# => %{
#   auto_evolve_enabled: true,
#   time_trigger: false,
#   quality_trigger: true,
#   fitness_trigger: false,
#   pattern_trigger: false,
#   mycelial_trigger: true
# }

# Force immediate evolution check
:ok = Prismatic.AIAD.SelfEvolutionCoordinator.force_evolution_check()
```

### Mycelial Network Operations

```elixir
# Get network visualization
network_viz = Prismatic.AIAD.SelfEvolutionCoordinator.get_mycelial_network_visualization()
# => %{
#   network_overview: %{
#     density: 0.82,
#     health: 0.91,
#     total_nodes: 234,
#     total_propagations: 156
#   },
#   active_domains: %{
#     count: 6,
#     domains: [:agent_coordination, :llm_optimization, ...]
#   },
#   propagation_statistics: %{
#     success_rate: 0.87,
#     average_nodes_per_propagation: 7.3
#   }
# }

# Inject patterns for testing
test_patterns = [
  %{type: :capability_pattern, fitness: 0.9},
  %{type: :parameter_pattern, fitness: 0.7}
]

{:ok, result} = Prismatic.AIAD.SelfEvolutionCoordinator.inject_patterns(test_patterns)
# => %{
#   patterns_injected: 2,
#   patterns_propagated: 2,
#   propagation_results: [{:ok, %{nodes_reached: 8, ...}}, ...]
# }
```

### Agent Genealogy

```elixir
# Get agent genealogy tree
{:ok, genealogy} = Prismatic.AIAD.SelfEvolutionCoordinator.get_agent_genealogy("agent_123")
# => %{
#   id: "agent_123",
#   generation: 5,
#   parent_ids: ["agent_101", "agent_102"],
#   fitness: 0.87,
#   mutations: [%{type: :capability_added, value: :pattern_recognition}],
#   children: ["agent_150", "agent_151"]
# }

# Record evolution outcome for learning
outcome = %{
  agents_evolved: 5,
  fitness_improvement: 0.12,
  successful_patterns: 3,
  timestamp: DateTime.utc_now()
}
:ok = Prismatic.AIAD.SelfEvolutionCoordinator.record_evolution_outcome(outcome)
```

### Registry Synchronization

```elixir
# Sync with AIAD registries (.aiad/agents/, .aiad/patterns/)
{:ok, sync_result} = Prismatic.AIAD.SelfEvolutionCoordinator.sync_registries()
# => %{
#   agents_indexed: 347,
#   patterns_indexed: 89,
#   status: :success,
#   sync_time_ms: 234
# }
```

## Configuration Options

### Auto-Evolution Triggers

```elixir
# Time-based trigger
configure_triggers(min_evolution_interval_ms: 600_000)  # 10 minutes

# Quality trigger
configure_triggers(quality_degradation_threshold: 0.90)  # 90% threshold

# Enable/disable specific triggers
configure_triggers([
  enable_time_trigger: true,
  enable_quality_trigger: true,
  enable_fitness_trigger: false,
  enable_pattern_trigger: true,
  enable_mycelial_trigger: true
])
```

### Evolution Parameters

```elixir
# Evolution with specific parameters
{:ok, result} = Prismatic.AIAD.SelfEvolutionCoordinator.evolve_ecosystem([
  force: true,              # Force evolution regardless of triggers
  generations: 5,           # Number of genetic algorithm generations
  target_agents: :all,      # Or specific agent IDs
  quality_baseline: 95.0    # Minimum quality requirement
])

# Agent-specific evolution
{:ok, result} = Prismatic.AIAD.SelfEvolutionCoordinator.evolve_agents([
  agents: ["high_priority_agent_1", "experimental_agent_2"],
  force: true
])

# Pattern propagation with threshold
{:ok, result} = Prismatic.AIAD.SelfEvolutionCoordinator.propagate_patterns([
  threshold: 0.8  # Only propagate patterns with fitness >= 0.8
])
```

## Monitoring & Debugging

### Evolution Status

```elixir
# Get detailed status
status = Prismatic.AIAD.SelfEvolutionCoordinator.get_status()

IO.inspect(status, label: "Evolution Status")
```

### Network Health Monitoring

```elixir
# Monitor network health
viz = Prismatic.AIAD.SelfEvolutionCoordinator.get_mycelial_network_visualization()

# Check for bottlenecks
bottlenecks = viz.network_topology.bottlenecks
if length(bottlenecks) > 0 do
  IO.puts("Network bottlenecks detected: #{inspect(bottlenecks)}")
end

# Monitor propagation success rate
success_rate = viz.propagation_statistics.success_rate
if success_rate < 0.7 do
  IO.puts("Low propagation success rate: #{Float.round(success_rate * 100, 1)}%")
end
```

### Telemetry Integration

The coordinator emits telemetry events for monitoring:

```elixir
# Listen to evolution events
:telemetry.attach(
  "evolution_monitor",
  [:prismatic, :aiad, :self_evolution, :config_changed],
  fn event_name, measurements, metadata, _config ->
    IO.puts("Evolution config changed: #{inspect(measurements)}")
  end,
  nil
)
```

## Advanced Usage

### Custom Pattern Injection

```elixir
# Create custom high-value patterns
custom_patterns = [
  %{
    type: :high_value_pattern,
    fitness: 0.95,
    domain_preference: [:agent_coordination, :quality_monitoring],
    metadata: %{
      source: :manual_injection,
      priority: :high,
      description: "Enhanced collaboration pattern"
    }
  }
]

{:ok, result} = Prismatic.AIAD.SelfEvolutionCoordinator.inject_patterns(custom_patterns)
```

### Evolution Analytics

```elixir
# Analyze evolution trends
status = Prismatic.AIAD.SelfEvolutionCoordinator.get_status()
network_viz = Prismatic.AIAD.SelfEvolutionCoordinator.get_mycelial_network_visualization()

evolution_analytics = %{
  agent_population: status.agent_registry_size,
  average_fitness: calculate_average_fitness(status),
  network_density: network_viz.network_overview.density,
  active_domains: network_viz.active_domains.count,
  propagation_efficiency: network_viz.propagation_statistics.success_rate
}

IO.inspect(evolution_analytics, label: "Evolution Analytics")
```

## Production Considerations

### Memory Management

The coordinator maintains rolling histories with limits:
- **Propagation History**: 20 entries
- **Evolution History**: 100 entries
- **Agent Genealogy**: Configurable depth limit

### Performance Optimization

```elixir
# Configure for high-performance environments
:ok = Prismatic.AIAD.SelfEvolutionCoordinator.configure_triggers([
  min_evolution_interval_ms: 900_000,  # 15 minutes for production
  quality_degradation_threshold: 0.92  # Stricter threshold
])
```

### Error Handling

All functions return `{:ok, result}` or `{:error, reason}` tuples:

```elixir
case Prismatic.AIAD.SelfEvolutionCoordinator.evolve_ecosystem([]) do
  {:ok, result} ->
    IO.puts("Evolution successful: #{result.agents_evolved} agents evolved")
  {:error, reason} ->
    Logger.error("Evolution failed: #{inspect(reason)}")
end
```

## Enhanced Features (v2.0.0)

### 🎯 Adaptive Mutation Rates

The mutation rate automatically adjusts based on evolution progress:

```elixir
# Get adaptive mutation status
status = Prismatic.AIAD.SelfEvolutionCoordinator.get_adaptive_mutation_status()
# => %{
#   current_mutation_rate: 0.15,
#   adaptation_phase: :stable,
#   generations_processed: 25,
#   rate_adjustment_history: [...]
# }
```

- **Increases** when evolution is stagnating
- **Decreases** when rapid improvement is detected
- Bounded between 0.05 and 0.40

### 🦠 Species Differentiation

Agents are classified into 5 species with specialized fitness functions:

```elixir
# Get species analysis
analysis = Prismatic.AIAD.SelfEvolutionCoordinator.get_species_analysis()
# => %{
#   total_species: 5,
#   species_distribution: [
#     %{species: :coordinator, population: 45, fitness_avg: 0.82},
#     %{species: :specialist, population: 120, fitness_avg: 0.75},
#     %{species: :explorer, population: 30, fitness_avg: 0.68},
#     %{species: :optimizer, population: 25, fitness_avg: 0.79},
#     %{species: :guardian, population: 15, fitness_avg: 0.85}
#   ],
#   diversity_index: 1.45,
#   dominant_species: :specialist
# }
```

Species types:
- **:coordinator** - Orchestration and coordination agents
- **:specialist** - Domain-specific experts
- **:explorer** - Innovation and discovery agents
- **:optimizer** - Performance optimization agents
- **:guardian** - Quality and safety agents

### 🏝️ Island Model Evolution

Maintains separate sub-populations that occasionally exchange individuals:

```elixir
# Get island model status
status = Prismatic.AIAD.SelfEvolutionCoordinator.get_island_model_status()
# => %{
#   total_islands: 4,
#   migration_enabled: true,
#   islands: [
#     %{id: 1, population_size: 50, fitness_avg: 0.75},
#     %{id: 2, population_size: 45, fitness_avg: 0.78},
#     ...
#   ],
#   total_migrations: 12,
#   migration_strategy: :ring_topology
# }

# Trigger manual migration
{:ok, result} = Prismatic.AIAD.SelfEvolutionCoordinator.trigger_island_migration()
# => %{
#   migrations_performed: 8,
#   agents_migrated: ["agent_1", "agent_2", ...],
#   source_islands: [1, 2, 3, 4],
#   target_islands: [2, 3, 4, 1]
# }
```

### 🤝 Symbiotic Co-Evolution

Paired agent types receive fitness bonuses when evolving together:

```elixir
# Get symbiotic analysis
analysis = Prismatic.AIAD.SelfEvolutionCoordinator.get_symbiotic_analysis()
# => %{
#   total_relationships: 3,
#   relationship_types: [:mutualistic, :commensal, :competitive],
#   active_symbioses: [
#     {{:coordinator, :specialist}, strength: 0.85},
#     {{:explorer, :optimizer}, strength: 0.72},
#     {{:guardian, :coordinator}, strength: 0.68}
#   ],
#   symbiotic_fitness_boost: 0.15,
#   network_connectivity: 0.72
# }
```

Symbiotic pairs:
- **coordinator <-> specialist**: Coordinators need specialists for domain expertise
- **explorer <-> optimizer**: Explorers find opportunities, optimizers refine them
- **guardian <-> coordinator**: Guardians protect coordinator integrity

### 🧠 Evolution Learning Model

ML-based learning from evolution history:

```elixir
# Get learning model status
status = Prismatic.AIAD.SelfEvolutionCoordinator.get_evolution_learning_status()
# => %{
#   model_type: :gradient_free,
#   training_iterations: 15,
#   learning_rate: 0.01,
#   model_accuracy: 0.78,
#   last_training: ~U[2025-12-23 10:30:00Z],
#   features_extracted: [:fitness_trend, :diversity_score, ...]
# }

# Train the model with evolution history
{:ok, result} = Prismatic.AIAD.SelfEvolutionCoordinator.train_evolution_model()
# => %{
#   training_completed: true,
#   iterations_added: 1,
#   new_accuracy: 0.82
# }
```

### 📊 Comprehensive Analytics

Get all enhanced analytics in one call:

```elixir
analytics = Prismatic.AIAD.SelfEvolutionCoordinator.get_enhanced_analytics()
# => %{
#   evolution_metrics: %{...},
#   mycelial_metrics: %{...},
#   quality_metrics: %{...},
#   agent_metrics: %{...}
# }
```

## Integration with AIAD Standard

The Self-Evolution Coordinator is fully integrated with the AIAD standard:

- **Agent Registry**: Syncs with `.aiad/agents/`
- **Pattern Library**: Updates `.aiad/patterns/`
- **Command Integration**: Works with `/evolve` commands
- **Quality Gates**: Respects AIAD quality standards

## Troubleshooting

### Common Issues

1. **Low Evolution Frequency**
   ```elixir
   # Check trigger status
   triggers = Prismatic.AIAD.SelfEvolutionCoordinator.get_trigger_status()
   IO.inspect(triggers)
   ```

2. **Poor Network Health**
   ```elixir
   # Get network visualization
   network = Prismatic.AIAD.SelfEvolutionCoordinator.get_mycelial_network_visualization()
   IO.inspect(network.network_topology.bottlenecks)
   ```

3. **Agent Registry Issues**
   ```elixir
   # Force registry sync
   {:ok, sync_result} = Prismatic.AIAD.SelfEvolutionCoordinator.sync_registries()
   IO.inspect(sync_result)
   ```

---

**Generated with Claude Code**
**Co-Authored-By: Claude Opus 4.5 <noreply@anthropic.com>**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
