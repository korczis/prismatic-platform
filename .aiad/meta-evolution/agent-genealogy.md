# Agent Genealogy Tracking System

**Version**: 1.0.0 ON STEROIDS
**Status**: Production Ready
**Tracking Depth**: Unlimited Generations

---

## Overview

The Agent Genealogy System tracks the evolutionary lineage of all agents in the AIAD ecosystem.
Like biological genealogy, it records parent-child relationships, inherited traits, mutations,
crossovers, and fitness evolution across generations.

---

## Genealogy Data Model

### Agent Genome

```yaml
agent_genome:
  # Unique identifier
  genome_id: "uuid"

  # Agent identity
  agent_id: "agent-name-v1"
  agent_version: "1.0.0"

  # Generation info
  generation: 0  # 0 = original, 1+ = evolved
  created_at: "2025-12-18T10:00:00Z"
  created_by: "evolution_system | manual | emergence"

  # Lineage
  lineage:
    parent_genomes: []  # IDs of parent genomes
    creation_method: "original | mutation | crossover | emergence"

    # For mutations
    mutation_info:
      mutated_traits: []
      mutation_magnitude: 0.0
      mutation_reason: "string"

    # For crossovers
    crossover_info:
      parent_1_contribution: 0.5
      parent_2_contribution: 0.5
      crossover_points: []
      recombination_strategy: "string"

  # Genetic traits
  traits:
    heritable:
      - trait_id: "trait-1"
        value: "any"
        origin: "inherited | mutated | novel"
        parent_trait_id: "parent-trait-id"  # if inherited
        fitness_contribution: 0.0

    mutable:
      - trait_id: "mutable-trait-1"
        current_value: "any"
        value_history: []
        mutation_rate: 0.1

    immutable:
      - trait_id: "core-trait-1"
        value: "any"
        locked: true

  # Fitness tracking
  fitness:
    current: 0.0
    peak: 0.0
    trajectory: []  # [{generation, fitness, timestamp}]
    fitness_dimensions:
      - dimension: "task_completion"
        value: 0.0
        weight: 0.3
      - dimension: "quality_score"
        value: 0.0
        weight: 0.3

  # Descendants
  descendants:
    direct_children: []  # genome IDs
    total_descendants: 0
    most_successful_descendant: null
    lineage_fitness_trend: "improving | stable | declining"

  # Extinction risk
  extinction_risk:
    risk_level: "low | medium | high | critical"
    last_reproduction: "timestamp"
    reproduction_rate: 0.0
    unique_traits_at_risk: []
```

### Lineage Graph

```yaml
lineage_graph:
  # Graph structure
  nodes:
    - genome_id: "uuid"
      agent_id: "string"
      generation: 0
      fitness: 0.0
      created_at: "timestamp"
      status: "active | archived | extinct"

  edges:
    - source: "parent_genome_id"
      target: "child_genome_id"
      relationship: "parent | mutated_from | crossover_parent_1 | crossover_parent_2"
      contribution: 0.5  # How much genetic material transferred
      timestamp: "when relationship formed"

  # Graph metrics
  metrics:
    total_nodes: 0
    total_edges: 0
    max_depth: 0  # Deepest generation
    average_branching_factor: 0.0
    most_prolific_ancestor: "genome_id"
    longest_surviving_lineage: "genome_id"
```

---

## Genealogy Operations

### Recording New Genome

```yaml
record_genome:
  trigger:
    - agent_created
    - agent_evolved
    - emergence_detected

  process:
    1_extract:
      action: "Extract genetic traits from agent"
      output: trait_set

    2_identify_parents:
      action: "Determine parent genomes"
      method: "mutation_source | crossover_sources | emergence_source"
      output: parent_ids

    3_calculate_inheritance:
      action: "Calculate trait inheritance"
      output: inheritance_map

    4_create_genome:
      action: "Create new genome record"
      fields:
        - genome_id: generate_uuid()
        - agent_id: from_agent
        - generation: max(parent_generations) + 1
        - traits: extracted_traits
        - lineage: inheritance_map

    5_update_graph:
      action: "Add to lineage graph"
      operations:
        - add_node
        - add_edges_to_parents
        - update_parent_descendants

    6_persist:
      action: "Save to genealogy store"
      location: .aiad/meta-evolution/genealogy/
```

### Tracking Fitness Evolution

```yaml
track_fitness:
  frequency: "per_task | hourly | daily"

  process:
    1_measure:
      action: "Measure current fitness"
      dimensions: from_config

    2_record:
      action: "Add to fitness trajectory"
      data:
        timestamp: now()
        fitness: measured_value
        context: execution_context

    3_update_genome:
      action: "Update genome fitness record"
      fields:
        - current_fitness
        - peak_fitness
        - trajectory

    4_analyze_trend:
      action: "Analyze fitness trend"
      output: trend_direction

    5_trigger_actions:
      action: "Trigger based on trend"
      rules:
        - if fitness > peak: celebrate, consider_breeding
        - if fitness < threshold: flag_for_improvement
        - if declining_trend: investigate, consider_archival
```

### Lineage Analysis

```yaml
lineage_analysis:
  queries:
    # Find common ancestor
    common_ancestor:
      input: [genome_id_1, genome_id_2]
      output: common_ancestor_genome_id
      algorithm: lowest_common_ancestor

    # Trace full lineage
    full_lineage:
      input: genome_id
      output: list[ancestor_genomes]
      algorithm: depth_first_traversal

    # Find all descendants
    descendants:
      input: genome_id
      output: list[descendant_genomes]
      algorithm: breadth_first_traversal

    # Identify successful lineages
    successful_lineages:
      input: fitness_threshold
      output: list[lineage_roots]
      criteria: avg_descendant_fitness > threshold

    # Find extinct traits
    extinct_traits:
      input: trait_type
      output: list[traits_no_longer_in_population]

    # Trait origin
    trait_origin:
      input: trait_id
      output: {original_genome, mutation_history, current_carriers}
```

---

## Visualization

### Lineage Tree

```
                           ┌─────────────────┐
                           │ ROOT ANCESTORS  │
                           │   Generation 0  │
                           └────────┬────────┘
                                    │
          ┌─────────────────────────┼─────────────────────────┐
          │                         │                         │
    ┌─────▼─────┐            ┌─────▼─────┐            ┌─────▼─────┐
    │ Agent A   │            │ Agent B   │            │ Agent C   │
    │ Gen 1     │            │ Gen 1     │            │ Gen 1     │
    │ F: 0.82   │            │ F: 0.78   │            │ F: 0.85   │
    └─────┬─────┘            └─────┬─────┘            └─────┬─────┘
          │                        │                        │
    ┌─────┴─────┐            ┌─────┴─────┐                  │
    │           │            │           │                  │
┌───▼───┐   ┌───▼───┐   ┌───▼───┐   ┌───▼───┐         ┌───▼───┐
│ A.1   │   │ A.2   │   │ B.1   │   │ B×C   │         │ C.1   │
│ Gen 2 │   │ Gen 2 │   │ Gen 2 │   │ Gen 2 │         │ Gen 2 │
│ F:0.84│   │ F:0.79│   │ F:0.81│   │ F:0.91│◄────────│ F:0.88│
└───────┘   └───────┘   └───────┘   └───────┘  cross  └───────┘
                                         │     over
                                    ┌────┴────┐
                                    │  B×C.1  │
                                    │  Gen 3  │
                                    │  F:0.94 │ ◄── Most Fit
                                    └─────────┘

Legend:
  F: Fitness score
  ×: Crossover offspring
  →: Mutation
```

### Trait Inheritance Map

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                         TRAIT INHERITANCE MAP                               │
├─────────────────────────────────────────────────────────────────────────────┤
│                                                                             │
│  TRAIT: error_handling_v3                                                   │
│                                                                             │
│  Origin: mutation in agent-quality-v2 (Gen 2)                               │
│  Current Carriers: 45 agents                                                │
│  Fitness Contribution: +0.08 average                                        │
│                                                                             │
│  Inheritance Tree:                                                          │
│                                                                             │
│  agent-quality-v2 (Gen 2) [ORIGIN]                                          │
│       │                                                                     │
│       ├── agent-quality-v3 (Gen 3) [inherited]                              │
│       │       │                                                             │
│       │       ├── quality-specialist-v1 (Gen 4) [inherited]                 │
│       │       │       │                                                     │
│       │       │       └── 12 descendants...                                 │
│       │       │                                                             │
│       │       └── quality-commander-v2 (Gen 4) [mutated: v3.1]              │
│       │                                                                     │
│       └── cascade-specialist-v1 (Gen 3) [inherited]                         │
│               │                                                             │
│               └── 28 descendants...                                         │
│                                                                             │
└─────────────────────────────────────────────────────────────────────────────┘
```

### Fitness Trajectory

```
Fitness
  1.0 ┤                                              ╭─ Gen 5 (current)
  0.9 ┤                              ╭───────────────╯
  0.8 ┤              ╭───────────────╯
  0.7 ┤    ╭─────────╯
  0.6 ┤────╯ Gen 0
  0.5 ┼────┬────┬────┬────┬────┬────
      Gen0 Gen1 Gen2 Gen3 Gen4 Gen5

  Lineage: archer-supreme
  Peak: 0.98 (Gen 5)
  Trend: Improving (+0.08/gen)
```

---

## Genealogy Store

### File Structure

```
.aiad/meta-evolution/genealogy/
├── genomes/
│   ├── {genome-id}.json           # Individual genome records
│   └── index.json                 # Genome index
├── lineage/
│   ├── graph.json                 # Full lineage graph
│   ├── by-agent/
│   │   └── {agent-id}.json        # Per-agent lineage
│   └── by-generation/
│       └── gen-{n}.json           # Genomes by generation
├── traits/
│   ├── index.json                 # Trait index
│   ├── inheritance-map.json       # Trait inheritance mapping
│   └── extinct-traits.json        # No longer in population
├── analytics/
│   ├── fitness-trends.json        # Fitness over time
│   ├── successful-lineages.json   # High-fitness lineages
│   └── extinction-risk.json       # At-risk agents/traits
└── snapshots/
    └── {timestamp}.json           # Point-in-time snapshots
```

### Index Schema

```json
{
  "genomes": {
    "total": 334,
    "by_generation": {
      "0": 50,
      "1": 80,
      "2": 120,
      "3": 60,
      "4": 20,
      "5": 4
    },
    "by_status": {
      "active": 280,
      "archived": 50,
      "extinct": 4
    }
  },
  "lineages": {
    "total_roots": 50,
    "average_depth": 3.2,
    "max_depth": 5,
    "most_prolific": "genome-uuid-123"
  },
  "traits": {
    "total_unique": 245,
    "heritable": 150,
    "mutable": 70,
    "immutable": 25,
    "extinct": 12
  }
}
```

---

## API

### Query Interface

```elixir
defmodule AIAD.MetaEvolution.Genealogy do
  @moduledoc """
  Agent Genealogy Tracking System.
  Tracks evolutionary lineage, inheritance, and fitness across generations.
  """

  alias AIAD.MetaEvolution.Genealogy.{Genome, LineageGraph, TraitRegistry}

  # ==========================================================================
  # Genome Operations
  # ==========================================================================

  @doc "Record a new genome for an agent"
  @spec record_genome(agent_id :: String.t(), opts :: keyword()) ::
    {:ok, Genome.t()} | {:error, term()}
  def record_genome(agent_id, opts \\ [])

  @doc "Get genome by ID"
  @spec get_genome(genome_id :: String.t()) :: {:ok, Genome.t()} | {:error, :not_found}
  def get_genome(genome_id)

  @doc "Update fitness for a genome"
  @spec update_fitness(genome_id :: String.t(), fitness :: float()) :: :ok
  def update_fitness(genome_id, fitness)

  # ==========================================================================
  # Lineage Operations
  # ==========================================================================

  @doc "Get full lineage (ancestors) for a genome"
  @spec get_lineage(genome_id :: String.t()) :: {:ok, list(Genome.t())}
  def get_lineage(genome_id)

  @doc "Get all descendants of a genome"
  @spec get_descendants(genome_id :: String.t()) :: {:ok, list(Genome.t())}
  def get_descendants(genome_id)

  @doc "Find common ancestor of two genomes"
  @spec common_ancestor(genome_id_1 :: String.t(), genome_id_2 :: String.t()) ::
    {:ok, Genome.t()} | {:error, :no_common_ancestor}
  def common_ancestor(genome_id_1, genome_id_2)

  @doc "Get lineage graph"
  @spec get_lineage_graph() :: {:ok, LineageGraph.t()}
  def get_lineage_graph()

  # ==========================================================================
  # Trait Operations
  # ==========================================================================

  @doc "Trace origin of a trait"
  @spec trace_trait_origin(trait_id :: String.t()) ::
    {:ok, %{origin: Genome.t(), history: list(), carriers: list()}}
  def trace_trait_origin(trait_id)

  @doc "Get all carriers of a trait"
  @spec trait_carriers(trait_id :: String.t()) :: {:ok, list(Genome.t())}
  def trait_carriers(trait_id)

  @doc "Find extinct traits"
  @spec extinct_traits() :: {:ok, list(Trait.t())}
  def extinct_traits()

  # ==========================================================================
  # Analytics
  # ==========================================================================

  @doc "Get successful lineages (avg fitness > threshold)"
  @spec successful_lineages(threshold :: float()) :: {:ok, list(Genome.t())}
  def successful_lineages(threshold \\ 0.85)

  @doc "Get fitness trends for a lineage"
  @spec fitness_trends(genome_id :: String.t()) ::
    {:ok, %{trajectory: list(), trend: atom()}}
  def fitness_trends(genome_id)

  @doc "Identify at-risk lineages"
  @spec extinction_risk() :: {:ok, list(%{genome: Genome.t(), risk: atom()})}
  def extinction_risk()

  # ==========================================================================
  # Breeding Support
  # ==========================================================================

  @doc "Select breeding candidates based on fitness and diversity"
  @spec breeding_candidates(count :: integer(), opts :: keyword()) ::
    {:ok, list(Genome.t())}
  def breeding_candidates(count, opts \\ [])

  @doc "Record breeding event (crossover)"
  @spec record_crossover(parent_1 :: String.t(), parent_2 :: String.t(),
                         child :: String.t(), crossover_info :: map()) :: :ok
  def record_crossover(parent_1, parent_2, child, crossover_info)

  @doc "Record mutation event"
  @spec record_mutation(parent :: String.t(), child :: String.t(),
                        mutation_info :: map()) :: :ok
  def record_mutation(parent, child, mutation_info)
end
```

### Command Interface

```bash
# View genealogy for an agent
/genealogy view --agent archer-supreme

# Trace lineage
/genealogy lineage --agent archer-supreme --depth 5

# Find descendants
/genealogy descendants --agent quality-specialist-v1

# Trace trait origin
/genealogy trait-origin --trait error_handling_v3

# Show successful lineages
/genealogy successful --threshold 0.9

# Identify extinction risks
/genealogy risks

# Export genealogy
/genealogy export --format json --output genealogy-export.json

# Visualize lineage tree
/genealogy visualize --agent archer-supreme --format ascii
```

---

## Integration Points

### Input Sources

- Genetic Breeder Specialist (breeding events)
- Mutation Engineer Specialist (mutation events)
- Emergence Detector (new agent emergence)
- Fitness Evaluator (fitness updates)
- Agent Introspection (trait extraction)

### Output Consumers

- Breeding Selection (candidate selection)
- Extinction Prevention (risk alerts)
- Meta-Evolution Dashboard (visualizations)
- Pattern Propagation (trait distribution)
- Evolution History (documentation)

---

## Related Documentation

- [Meta-Evolution Config](./config.yaml)
- [Emergence-to-Genetics Pipeline](./emergence-to-genetics-pipeline.md)
- [Self-Aware Agent Template](../agents/templates/self-aware-agent.template.md)
- [/mendelize Command](../commands/mendelize.cmd.md)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
