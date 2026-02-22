---
name: darwinize
description: yaml
---

# /darwinize - Darwinian Evolution Command

**Command**: `/darwinize`
**Version**: 2.0.0 (EVOLUTION FRAMEWORK INTEGRATION)
**Authority**: SUPREME EVOLUTION
**Classification**: NATURAL SELECTION | ADAPTATION | ENVIRONMENTAL PRESSURE
**Updated**: 2025-12-14 (ARCHER SUPREME Enhancement)

## Command Specification

```yaml
command-spec:
  id: "darwinize"
  name: "/darwinize"
  version: "2.0.0"
  agent: "darwinian-evolution-coordinator"

  invocation:
    prefix: "/"
    argument_hint: "[ACTION] [SCOPE] [OPTIONS]"
    model: "claude-opus-4.5"
    tools: [Task, Read, Write, Edit, Bash, Grep, Glob]

  parameters:
    - name: action
      position: 1
      required: true
      type: enum
      values: ["evolve", "island", "mutate", "converge", "speciate", "analyze", "status"]
      description: "Darwinian evolution operation to perform"

    - name: scope
      position: 2
      required: false
      type: string
      default: "platform"
      description: "Task type or domain scope (e.g., email_investigation, osint, storage)"

    - name: "--generations"
      type: integer
      required: false
      default: 50
      description: "Number of evolutionary generations"

    - name: "--population"
      type: integer
      required: false
      default: 30
      description: "Population size per island/generation"

    - name: "--islands"
      type: integer
      required: false
      default: 4
      description: "Number of parallel evolution islands"

    - name: "--topology"
      type: enum
      values: ["ring", "star", "fully_connected", "random"]
      required: false
      default: "ring"
      description: "Migration topology for island evolution"

    - name: "--migration-rate"
      type: float
      required: false
      default: 0.1
      description: "Fraction of population migrating between islands"

    - name: "--mutation-rate"
      type: float
      required: false
      default: 0.15
      description: "Probability of mutation per genome"

    - name: "--crossover-rate"
      type: float
      required: false
      default: 0.7
      description: "Probability of crossover between parents"

    - name: "--fitness-target"
      type: float
      required: false
      default: 0.95
      description: "Target fitness for convergence"

    - name: "--convergence-threshold"
      type: float
      required: false
      default: 0.005
      description: "Minimum fitness delta for convergence detection"

    - name: "--selection"
      type: enum
      values: ["tournament", "roulette", "rank", "truncation"]
      required: false
      default: "tournament"
      description: "Parent selection strategy"

    - name: "--neural-mutation"
      type: boolean
      required: false
      default: true
      description: "Enable neural-guided intelligent mutations"

    - name: "--gradient-guided"
      type: boolean
      required: false
      default: false
      description: "Enable gradient-based mutation optimization"

    - name: "--coevolution"
      type: boolean
      required: false
      default: false
      description: "Enable island coevolution with specialization"

    - name: "--detailed"
      type: boolean
      required: false
      default: false
      description: "Show detailed evolution metrics"

    - name: "--dry-run"
      type: boolean
      required: false
      default: false
      description: "Preview evolution without executing"

  metadata:
    category: "evolutionary-computation"
    priority: "critical"
    source: ".claude/commands/darwinize.cmd.md"
    aiad_version: "2.0.0"
    evolution_framework: "prismatic.evolution"
    evolution_mechanism: "Prismatic.Evolution.Mechanisms.Darwinian"
```

## Overview

| Attribute | Value |
|-----------|-------|
| **Classification** | DARWINIAN EVOLUTION |
| **Operational Authority** | Darwinian Evolution Coordinator |
| **Mission Type** | Natural Selection + IR/PVM Optimization |
| **Auto-Routing** | INTELLIGENT NATURAL SELECTION |
| **Execution Model** | ISLAND-PARALLEL DISTRIBUTED EVOLUTION |

Advanced Darwinian evolution command enabling natural selection-based IR case optimization with multi-population island evolution, neural-guided mutations, and gradient-based optimization through integration with the IR/PVM darwinization engine.

## Actions

### evolve
Run standard Darwinian evolution with natural selection, crossover, and mutation.

```bash
/darwinize evolve email_investigation --generations 100
/darwinize evolve osint --population 50 --mutation-rate 0.2
```

### island
Execute multi-population island evolution with migration.

```bash
/darwinize island email_investigation --islands 6 --topology ring
/darwinize island osint --islands 8 --topology fully_connected --migration-rate 0.15
```

### mutate
Apply neural-guided mutations to existing populations.

```bash
/darwinize mutate email_investigation --neural-mutation
/darwinize mutate osint --gradient-guided --detailed
```

### converge
Evolve until fitness target achieved or convergence detected.

```bash
/darwinize converge email_investigation --fitness-target 0.98
/darwinize converge osint --convergence-threshold 0.001 --generations 200
```

### speciate
Enable coevolution with island specialization (latency, quality, cost, throughput).

```bash
/darwinize speciate email_investigation --coevolution --islands 4
/darwinize speciate osint --coevolution --detailed
```

### analyze
Analyze evolutionary progress, fitness landscapes, and population diversity.

```bash
/darwinize analyze email_investigation --detailed
/darwinize analyze --detailed  # All task types
```

### status
Show Darwinian evolution engine status and metrics.

```bash
/darwinize status
/darwinize status --detailed
```

## Command Workflow

```
USER INPUT (/darwinize [ACTION] [SCOPE] [OPTIONS])
    |
PHASE 1: DARWIN ENGINE INITIALIZATION
    |-- Load GeneticIREngine state
    |-- Initialize Island.Evolution if multi-island
    |-- Configure NeuralMutation engine
    |-- Set fitness functions and weights
    |
PHASE 2: POPULATION INITIALIZATION
    |-- Load existing IR lineages from DarwinEngine
    |-- Generate seed genomes if needed
    |-- Distribute across islands (if island mode)
    |-- Initial fitness evaluation
    |
PHASE 3: EVOLUTIONARY CYCLES
    |-- Selection (tournament/roulette/rank/truncation)
    |-- Crossover (single-point/two-point/uniform)
    |-- Mutation (neural-guided/gradient/random)
    |-- Elitism preservation
    |-- Fitness evaluation
    |
PHASE 4: MIGRATION (Island Mode)
    |-- Select migrants from each island
    |-- Execute migration according to topology
    |-- Integrate migrants into target populations
    |-- Update global best tracking
    |
PHASE 5: CONVERGENCE CHECK
    |-- Calculate fitness delta
    |-- Check convergence threshold
    |-- Check fitness target achieved
    |-- Diversity monitoring
    |
PHASE 6: RESULTS & REPORTING
    |-- Select best genome across all populations
    |-- Generate evolution trajectory
    |-- Emit telemetry events
    |-- Return optimized IR case
    |
OUTPUT (Optimized IR case + Evolution metrics)
```

## Darwin Engine Architecture

```
+------------------------------------------------------------------+
|                    DARWINIAN EVOLUTION ENGINE                     |
+------------------------------------------------------------------+
|                                                                   |
|  +---------------------+    +---------------------+               |
|  |  GeneticIREngine    |    |  Island.Evolution   |               |
|  |  - Single pop       |    |  - Multi-pop        |               |
|  |  - Generation mgmt  |    |  - Migration        |               |
|  |  - Core operators   |    |  - Topology         |               |
|  +----------+----------+    +----------+----------+               |
|             |                          |                          |
|             +------------+-------------+                          |
|                          |                                        |
|                          v                                        |
|  +--------------------------------------------------+            |
|  |              NeuralMutation Engine               |            |
|  |  - Gradient-guided mutation                      |            |
|  |  - Hotspot targeting                             |            |
|  |  - Semantic preservation                         |            |
|  |  - Adaptive mutation rates                       |            |
|  +--------------------------------------------------+            |
|                          |                                        |
|                          v                                        |
|  +--------------------------------------------------+            |
|  |              Fitness Evaluation                  |            |
|  |  - Success rate (40%)                            |            |
|  |  - Latency (25%)                                 |            |
|  |  - Cost (20%)                                    |            |
|  |  - Quality (15%)                                 |            |
|  +--------------------------------------------------+            |
|                          |                                        |
|                          v                                        |
|  +--------------------------------------------------+            |
|  |              DarwinEngine Integration            |            |
|  |  - Lineage tracking                              |            |
|  |  - Performance history                           |            |
|  |  - Variant generation                            |            |
|  +--------------------------------------------------+            |
+------------------------------------------------------------------+
```

## Island Evolution Topologies

### Ring Topology
Each island connects to its two neighbors (circular).
```
    [0] --- [1]
     |       |
    [3] --- [2]
```
Best for: Gradual gene flow, maintaining diversity

### Star Topology
Central hub island connected to all others.
```
        [1]
         |
    [4]--[0]--[2]
         |
        [3]
```
Best for: Rapid convergence, sharing best solutions

### Fully Connected
Every island connects to every other island.
```
    [0]====[1]
     ||\\//||
     || \\/ ||
     ||  X  ||
     || /\\ ||
     ||//\\||
    [3]====[2]
```
Best for: Maximum gene flow, fastest convergence

### Random Topology
Random connections with minimum connectivity guarantee.
Best for: Exploration, avoiding local optima

## Fitness Function

```elixir
# Multi-objective fitness evaluation
fitness_weights = %{
  success_rate: 0.40,  # Task completion success
  latency: 0.25,       # Execution time
  cost: 0.20,          # Resource usage
  quality: 0.15        # Output quality
}

# Specialized island fitness (coevolution mode)
island_specializations = %{
  island_0: :latency,    # Optimize for speed
  island_1: :quality,    # Optimize for accuracy
  island_2: :cost,       # Optimize for efficiency
  island_3: :throughput  # Optimize for volume
}
```

## Selection Strategies

### Tournament Selection (Default)
- Random subset competes
- Winner with highest fitness selected
- Configurable tournament size (default: 3)

### Roulette Wheel Selection
- Fitness-proportionate selection
- Higher fitness = higher selection probability
- Good for early exploration

### Rank Selection
- Based on fitness rank, not absolute fitness
- Prevents premature convergence
- Good for diverse populations

### Truncation Selection
- Top N% selected
- Simple and fast
- Risk of premature convergence

## Neural Mutation Strategies

### Gradient-Guided Mutation
Uses fitness gradient estimation:
```elixir
# Finite difference approximation
gradient = (fitness(genome + epsilon) - fitness(genome - epsilon)) / (2 * epsilon)
new_genome = genome + step_size * gradient
```

### Hotspot-Targeted Mutation
Targets historically beneficial mutation sites:
- Tracks mutation history
- Identifies high-improvement genes
- Focuses mutation effort

### Semantic-Preserving Mutation
Maintains semantic correctness:
- Type-safe transformations
- Operation substitution
- Parameter tuning only

### Adaptive Mutation Rate
Dynamically adjusts based on:
- Population diversity (low diversity = higher rate)
- Generation number (later = lower rate)
- Historical success (success = lower rate)

## Usage Examples

### Example 1: Standard Evolution
```bash
/darwinize evolve email_investigation --generations 50 --population 30

# Output:
DARWINIAN EVOLUTION INITIATED
Task Type: email_investigation
Generations: 50
Population: 30
Selection: tournament
Crossover Rate: 70%
Mutation Rate: 15%

EVOLUTION PROGRESS:
Gen 10: Best=0.73 Avg=0.61 Div=0.82
Gen 20: Best=0.81 Avg=0.72 Div=0.71
Gen 30: Best=0.87 Avg=0.79 Div=0.65
Gen 40: Best=0.91 Avg=0.84 Div=0.58
Gen 50: Best=0.94 Avg=0.87 Div=0.52

EVOLUTION RESULTS:
Best Fitness: 0.94
Fitness Improvement: +28.8%
Generations Run: 50
Convergence: APPROACHING TARGET

Best Genome: lin_mendel_847291
  Nodes: 8
  Edges: 12
  Mutations Applied: 23
```

### Example 2: Island Evolution
```bash
/darwinize island osint --islands 6 --topology ring --generations 100 --migration-rate 0.1

# Output:
ISLAND EVOLUTION INITIATED
Islands: 6
Topology: ring
Population/Island: 30
Migration Rate: 10%
Generations: 100

ISLAND STATUS:
Island 0: Best=0.91 Avg=0.82 Spec=none
Island 1: Best=0.89 Avg=0.80 Spec=none
Island 2: Best=0.93 Avg=0.84 Spec=none
Island 3: Best=0.88 Avg=0.79 Spec=none
Island 4: Best=0.90 Avg=0.81 Spec=none
Island 5: Best=0.92 Avg=0.83 Spec=none

MIGRATION EVENTS: 20
GLOBAL BEST: 0.93 (Island 2)

EVOLUTION COMPLETE:
Final Global Best: 0.96
Diversity Maintained: 67%
Convergence Achieved: Yes
```

### Example 3: Convergence Evolution
```bash
/darwinize converge email_investigation --fitness-target 0.98 --generations 200

# Output:
CONVERGENCE EVOLUTION INITIATED
Target Fitness: 0.98
Max Generations: 200
Convergence Threshold: 0.005

EVOLUTION PROGRESS:
Gen 25: Best=0.85 Delta=0.02
Gen 50: Best=0.91 Delta=0.008
Gen 75: Best=0.95 Delta=0.005
Gen 89: Best=0.98 Delta=0.003

TARGET ACHIEVED at Generation 89!

CONVERGENCE RESULTS:
Final Fitness: 0.98
Generations Required: 89
Time to Convergence: 4.2s
Total Mutations: 312
Total Crossovers: 445
```

### Example 4: Coevolution with Specialization
```bash
/darwinize speciate osint --coevolution --islands 4 --detailed

# Output:
COEVOLUTION INITIATED
Islands: 4
Specializations:
  Island 0: LATENCY (speed optimization)
  Island 1: QUALITY (accuracy optimization)
  Island 2: COST (efficiency optimization)
  Island 3: THROUGHPUT (volume optimization)

SPECIALIZED EVOLUTION:
Island 0 (Latency):
  Best: 0.94 | Avg Latency: 45ms
  Key Patterns: Parallel fetchers, early termination

Island 1 (Quality):
  Best: 0.96 | Avg Quality: 0.89
  Key Patterns: Multi-source validation, consensus

Island 2 (Cost):
  Best: 0.92 | Avg Cost: $0.02/query
  Key Patterns: Caching, batch processing

Island 3 (Throughput):
  Best: 0.91 | Avg Throughput: 1200 req/s
  Key Patterns: Async processing, load balancing

COEVOLUTION COMPLETE:
Global Best: Composite genome from all islands
  Latency: 52ms
  Quality: 0.87
  Cost: $0.025/query
  Throughput: 980 req/s
```

## Integration Points

### IR/PVM Integration
```elixir
# Darwin Engine creates IR cases
alias Darwinization.DarwinEngine
alias Darwinization.IR.VariantGenerator

# Generate variants
{:ok, variants} = VariantGenerator.generate_variants(ir_case, count: 10)

# Track lineage
{:ok, lineage} = DarwinEngine.create_lineage(ir_case, task_type)
```

### MCP Blackboard
```elixir
# Create evolution session
blackboard.create("darwin_session:#{session_id}")

# Track best genomes
blackboard.append("darwin_session:#{session_id}", %{
  generation: 50,
  best_fitness: 0.94,
  best_genome: genome
})
```

### Telemetry Events
```elixir
[:darwinization, :mendel, :engine_started]
[:darwinization, :mendel, :generation_complete]
[:darwinization, :mendel, :convergence_achieved]
[:darwinization, :island, :migration_complete]
[:mendel, :mutation, :complete]
```

## Quality Gates

### Mandatory Gates
1. **Population Viability**: Minimum 10 individuals survive
2. **Diversity Maintenance**: Diversity >= 0.3 to prevent premature convergence
3. **Fitness Progress**: No regression in best fitness
4. **Operator Balance**: Valid mutation/crossover rates
5. **IR Validation**: All generated IR cases must be valid

### Success Criteria
- Fitness improvement achieved
- All quality gates pass
- Valid optimized IR case produced
- Convergence or target achieved
- No runtime errors

## Performance Characteristics

- **Single Generation**: <100ms for 30 individuals
- **Island Migration**: <10ms per migration event
- **Neural Mutation**: <5ms per genome
- **Gradient Estimation**: <50ms (requires fitness evaluations)
- **Full Evolution (50 gen)**: <5s
- **Memory**: O(population_size × islands × genome_size)

---

**Authority**: DARWINIAN EVOLUTION OPERATIONAL | **Domain**: Natural Selection + IR/PVM Optimization
**Integration**: Complete | **Status**: Production Ready

*Advanced Darwinian evolution command enabling natural selection-based optimization through multi-population island evolution, neural-guided mutations, and gradient-based optimization for IR case improvement.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
