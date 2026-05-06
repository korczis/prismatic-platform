
<!-- ORCHESTRATION_FANOUT:BEGIN -->
## 🤖 Orchestration Runtime Contract

```yaml
orchestration:
  enabled: true
  selection: automatic
  execution: parallel
  min_agents: 3
  max_agents: 6
  require_task_fanout: true
  fallback: explicit_serial_reason_required
  protocol_ref: .aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md
```

**MANDATORY FIRST ACTION** (binding for `/mendelize`):

Before doing implementation work, launch parallel `Task`/`Agent` tool invocations for the selected agents in a SINGLE assistant message. Do not merely describe agents. Do not run serial-only analysis unless the user explicitly passes `--serial` and you state the reason. The command is **failed** if fewer than `min_agents` (3) are launched when `Task`/`Agent` is available.

**Selection algorithm** (full spec: `.aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md` §4):
1. Classify the mission (domain, complexity, risk).
2. Score agents from `.aiad/agents/registry.jsonl` by:
   explicit binding > capability match > domain match > priority (P1>P2>P3>P4) > tools availability > coordination role > safety/verification role.
3. Select between 3 and 6 top-scoring agents, ensuring **disjoint file scopes** to avoid lock contention.
4. Launch ALL selected agents in a SINGLE assistant message with multiple `Task`/`Agent` tool calls.
5. Synthesize the parallel results.
6. Enforce platform quality gates (ZERO/SEAL/PERF/HYGIENE/NMND/TACH/DEPS/RDME) before reporting completion.

**Anti-patterns (FORBIDDEN under this contract)**:
- Sequential agent launches when tracks are independent.
- Describing the orchestration plan in prose instead of executing it.
- Falling back to single-agent serial work without `--serial` plus a stated reason.
- Skipping the post-fanout quality gate run.

<!-- ORCHESTRATION_FANOUT:END -->


# /mendelize - Mendelian Genetic Algorithm Command

**Command**: `/mendelize`
**Version**: 2.0.0 (EVOLUTION FRAMEWORK INTEGRATION)
**Authority**: SUPREME EVOLUTION
**Classification**: GENETIC EVOLUTION | INHERITANCE PATTERNS | ADAPTIVE MUTATION
**Updated**: 2025-12-14 (ARCHER SUPREME Enhancement)

## Command Specification

```yaml
command-spec:
  id: "mendelize"
  name: "/mendelize"
  version: "1.0.0"
  agent: "mendelian-genetics-coordinator"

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
      values: ["breed", "mutate", "crossover", "select", "evolve", "analyze", "status"]
      description: "Genetic algorithm operation to perform"

    - name: scope
      position: 2
      required: false
      type: string
      default: "platform"
      description: "Scope of operation (platform, domain-specific, or gene-name)"

    - name: "--population-size"
      type: integer
      required: false
      default: 50
      description: "Size of genetic population for evolution"

    - name: "--generations"
      type: integer
      required: false
      default: 10
      description: "Number of evolutionary generations to run"

    - name: "--mutation-rate"
      type: float
      required: false
      default: 0.1
      description: "Probability of genetic mutation (0.0-1.0)"

    - name: "--crossover-rate"
      type: float
      required: false
      default: 0.7
      description: "Probability of genetic crossover (0.0-1.0)"

    - name: "--fitness-threshold"
      type: float
      required: false
      default: 0.9
      description: "Minimum fitness score for selection"

    - name: "--elitism"
      type: integer
      required: false
      default: 5
      description: "Number of elite individuals to preserve"

    - name: "--detailed"
      type: boolean
      required: false
      default: false
      description: "Show detailed genetic analysis and metrics"

    - name: "--async"
      type: boolean
      required: false
      default: true
      description: "Use async parallel genetic operations"

    - name: "--dry-run"
      type: boolean
      required: false
      default: false
      description: "Preview genetic operations without executing"

  metadata:
    category: "genetic-algorithms"
    priority: "high"
    source: ".aiad/commands/mendelize.cmd.md"
    aiad_version: "2.0.0"
    evolution_framework: "prismatic.evolution"
    evolution_mechanism: "Prismatic.Evolution.Mechanisms.Mendelian"

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Overview

| Attribute | Value |
|-----------|-------|
| **Classification** | EVOLUTIONARY COMPUTATION |
| **Operational Authority** | Mendelian Genetics Coordinator |
| **Mission Type** | Genetic Algorithm Optimization |
| **Auto-Routing** | INTELLIGENT GENETIC SELECTION |
| **Execution Model** | DISTRIBUTED GENETIC COMPUTATION |

Central command for Mendelian genetic algorithm operations enabling evolutionary code optimization, genetic pattern discovery, and adaptive system improvement through biologically-inspired genetic operations.

## Actions

### breed
Generate new genetic variants through controlled breeding of successful patterns.

```bash
/mendelize breed quality-functions --population-size 100
/mendelize breed osint-patterns --scope nabla,catch --generations 15
```

### mutate
Apply controlled mutations to genetic patterns for variation generation.

```bash
/mendelize mutate performance-algorithms --mutation-rate 0.15
/mendelize mutate error-handling --scope storage --detailed
```

### crossover
Combine genetic material from multiple successful patterns.

```bash
/mendelize crossover optimization-patterns --crossover-rate 0.8
/mendelize crossover query-algorithms --scope storage,search
```

### select
Apply selection pressure based on fitness functions and quality metrics.

```bash
/mendelize select high-performers --fitness-threshold 0.95
/mendelize select error-free --scope platform --elitism 10
```

### evolve
Run complete evolutionary cycles with all genetic operations.

```bash
/mendelize evolve --generations 20 --population-size 75
/mendelize evolve memory-patterns --scope agents --async
```

### analyze
Analyze genetic diversity, fitness landscapes, and evolutionary progress.

```bash
/mendelize analyze population-diversity --detailed
/mendelize analyze fitness-trends --scope platform
```

### status
Show genetic population health and evolutionary metrics.

```bash
/mendelize status
/mendelize status --detailed
```

## Command Workflow

```
USER INPUT (/mendelize [ACTION] [SCOPE] [OPTIONS])
    |
PHASE 1: GENETIC INITIALIZATION
    |-- Load Genetics.Commander state
    |-- Validate genetic parameters
    |-- Initialize genetic population
    |-- Configure fitness functions
    |
PHASE 2: GENETIC ANALYSIS (analyze/status)
    |-- Scan genetic material across domains
    |-- Calculate fitness scores
    |-- Analyze genetic diversity metrics
    |-- Build genetic lineage graphs
    |
PHASE 3: GENETIC OPERATIONS (breed/mutate/crossover)
    |-- Select parent individuals
    |-- Apply genetic operators
    |-- Generate offspring variants
    |-- Evaluate fitness of new individuals
    |
PHASE 4: EVOLUTIONARY CYCLES (select/evolve)
    |-- Apply selection pressure
    |-- Preserve elite individuals
    |-- Replace weak performers
    |-- Advance to next generation
    |
PHASE 5: VALIDATION & REPORTING
    |-- Validate quality gates
    |-- Generate evolutionary report
    |-- Emit genetic telemetry
    |-- Update population statistics
    |
OUTPUT (Genetic optimization results + evolutionary metrics)
```

## Genetic Algorithm Components

### Genetic Representation

```elixir
# Gene: Individual code pattern
%Gene{
  id: "pattern-abc123",
  sequence: [pattern_elements],
  fitness: 0.87,
  domain: :osint,
  generation: 5,
  lineage: ["parent1", "parent2"]
}

# Chromosome: Collection of related genes
%Chromosome{
  id: "chromo-xyz789",
  genes: [gene1, gene2, gene3],
  fitness: 0.92,
  length: 3,
  mutations: 2
}

# Individual: Complete genetic unit
%Individual{
  id: "indiv-def456",
  chromosomes: [chromo1, chromo2],
  fitness: 0.89,
  age: 3,
  traits: %{performance: 0.91, readability: 0.86}
}

# Population: Set of individuals
%Population{
  individuals: [indiv1, indiv2, ...],
  size: 50,
  generation: 10,
  diversity: 0.73,
  avg_fitness: 0.84
}
```

### Fitness Functions

```elixir
# Multi-objective fitness evaluation
fitness_components = %{
  performance: 0.40,     # Execution speed, memory usage
  quality: 0.25,         # Code quality metrics
  maintainability: 0.20, # Readability, complexity
  reliability: 0.15      # Error rates, test coverage
}

# Domain-specific fitness
domain_fitness = %{
  osint: [:intel_quality, :data_coverage, :source_reliability],
  storage: [:throughput, :latency, :consistency],
  web: [:response_time, :user_experience, :accessibility],
  agents: [:task_completion, :coordination_efficiency, :adaptability]
}
```

### Genetic Operators

#### Mutation Operators
- **Point Mutation**: Single element changes
- **Insertion Mutation**: Add new elements
- **Deletion Mutation**: Remove elements
- **Inversion Mutation**: Reverse sequence order
- **Scramble Mutation**: Random reordering

#### Crossover Operators
- **Single-Point Crossover**: Split and combine at one point
- **Multi-Point Crossover**: Multiple crossover points
- **Uniform Crossover**: Element-by-element selection
- **Semantic Crossover**: Meaning-preserving combination
- **Domain-Aware Crossover**: Context-sensitive merging

#### Selection Methods
- **Tournament Selection**: Competition-based selection
- **Roulette Wheel Selection**: Fitness-proportionate selection
- **Rank Selection**: Rank-based selection
- **Elitist Selection**: Preserve best individuals
- **Diversity Selection**: Maintain genetic diversity

## Domain Compatibility Matrix

Genetic material routes based on domain compatibility:

| Source Domain | Compatible Targets | Genetic Material Type |
|---------------|-------------------|----------------------|
| OSINT         | Nabla, CATCH, Societies | Intelligence patterns, Query optimization |
| Nabla         | OSINT, CATCH, Societies | Algorithm optimization, Data processing |
| CATCH         | OSINT, Nabla, Societies | Security patterns, Threat detection |
| Societies     | ALL domains | Coordination patterns, Communication |
| Storage       | Web, Agents | Data structures, Access patterns |
| Web           | Storage, Agents | UI patterns, User interaction |
| Agents        | ALL domains | Behavioral patterns, Decision making |

## MCP Integration

### Blackboard Coordination
```elixir
# Create genetic session
blackboard.create("genetic_session:#{session_id}")

# Append genetic discoveries
blackboard.append("genetic_session:#{session_id}", %{
  type: :genetic_improvement,
  individual_id: "indiv-abc123",
  fitness_gain: 0.15,
  generation: 12
})

# Read population state
blackboard.get("genetic_population")
```

### Telemetry Events
```elixir
[:prismatic, :genetics, :breeding, :completed]
[:prismatic, :genetics, :mutation, :applied]
[:prismatic, :genetics, :selection, :performed]
[:prismatic, :genetics, :evolution, :generation_complete]
```

## Agent Coordination

### Genetic Agent Ecosystem (8 Agents)

#### Supreme Coordinator
- **mendelian-genetics-coordinator**: Central genetic intelligence. Orchestrates breeding, mutation, selection, evolution. Routes genetic operations to specialized agents.

#### Specialist Agents
- **genetic-breeder-specialist**: Controlled breeding operations. Parent selection, mating strategies, offspring generation. Maintains genetic lineages.
- **mutation-engineer-specialist**: Applies targeted mutations. Point mutations, insertions, deletions. Maintains mutation rate balance.
- **crossover-specialist**: Genetic recombination operations. Single/multi-point crossover, uniform crossover. Preserves beneficial gene combinations.
- **fitness-evaluator-specialist**: Multi-objective fitness assessment. Performance, quality, maintainability scoring. Domain-specific fitness functions.
- **selection-pressure-specialist**: Applies evolutionary pressure. Tournament, roulette, rank-based selection. Maintains population diversity.
- **genetic-analyzer-specialist**: Population analysis and metrics. Diversity measurement, fitness landscapes, convergence detection.
- **evolutionary-historian**: Tracks genetic lineages and evolutionary progress. Maintains genealogy, identifies successful patterns.

### Genetic Signaling
```yaml
signals:
  high_fitness_detected: "Superior genetic material found"
  diversity_low: "Genetic diversity below threshold"
  convergence_detected: "Population converging to optimum"
  mutation_beneficial: "Positive mutation effect observed"
  crossover_successful: "Beneficial genetic recombination"
```

## Performance Characteristics

- **Gene Encoding**: <10ms per gene
- **Fitness Evaluation**: <5ms per individual
- **Genetic Operations**: 10,000 operations/sec (parallel mode)
- **Population Evolution**: <500ms per generation
- **Memory**: O(population_size × chromosome_length)
- **Convergence**: Typically 20-100 generations

## Usage Examples

### Example 1: Platform-Wide Genetic Optimization
```bash
/mendelize evolve --generations 25 --population-size 100 --mutation-rate 0.12

# Output:
GENETIC EVOLUTION INITIATED
Population Size: 100 individuals
Generations: 25
Mutation Rate: 12%
Crossover Rate: 70%

EVOLUTION PROGRESS:
Generation 1: Avg Fitness 0.73 | Best 0.89 | Diversity 0.85
Generation 5: Avg Fitness 0.79 | Best 0.92 | Diversity 0.78
Generation 10: Avg Fitness 0.84 | Best 0.94 | Diversity 0.71
Generation 15: Avg Fitness 0.87 | Best 0.96 | Diversity 0.68
Generation 20: Avg Fitness 0.89 | Best 0.97 | Diversity 0.65
Generation 25: Avg Fitness 0.91 | Best 0.98 | Diversity 0.62

EVOLUTION RESULTS:
Best Individual: indiv-xyz789 (fitness 0.98)
Fitness Improvement: +25.3%
Successful Mutations: 147
Beneficial Crossovers: 89
Elite Preservation: 5 per generation

Population Health: 96%
Genetic Diversity: 62% (optimal range)
Convergence: Approaching optimum
```

### Example 2: Targeted Genetic Breeding
```bash
/mendelize breed osint-algorithms --scope nabla,catch --detailed

# Output:
GENETIC BREEDING INITIATED

PARENT SELECTION:
Elite Parents: 12 individuals
Selection Method: Tournament (k=3)
Breeding Pool: High-performance OSINT patterns

BREEDING OPERATIONS:
Crossover Events: 156
  Single-point: 89 (57%)
  Multi-point: 45 (29%)
  Uniform: 22 (14%)

Mutation Events: 47
  Point mutations: 28 (60%)
  Insertions: 12 (26%)
  Inversions: 7 (14%)

OFFSPRING ANALYSIS:
Total Offspring: 203
Fitness > Parents: 127 (63%)
Novel Patterns: 34
Beneficial Traits: intelligence_quality +15%, data_coverage +22%

GENETIC LINEAGE:
Generation 0 → 1: 89% fitness retention
Successful Lineages: 8 bloodlines
Extinct Lineages: 3 bloodlines
```

### Example 3: Genetic Analysis
```bash
/mendelize analyze population-diversity --detailed

# Output:
GENETIC POPULATION ANALYSIS

DIVERSITY METRICS:
Genetic Diversity Index: 0.74 (healthy)
Allele Frequency Distribution: Uniform
Genetic Distance: Avg 0.31, Max 0.67
Lineage Diversity: 12 distinct bloodlines

FITNESS LANDSCAPE:
Fitness Range: 0.52 - 0.97
Mean Fitness: 0.84 ± 0.11
Median Fitness: 0.86
Modal Fitness: 0.89 (peak at high performance)

GENETIC HOTSPOTS:
  1. OSINT Query Optimization
     Fitness Impact: +18%
     Prevalence: 67% of population

  2. Memory Management Patterns
     Fitness Impact: +14%
     Prevalence: 52% of population

  3. Error Recovery Algorithms
     Fitness Impact: +11%
     Prevalence: 43% of population

EVOLUTIONARY PRESSURE:
Selection Intensity: 0.73 (high)
Mutation Load: 0.08 (optimal)
Genetic Drift: Minimal
Population Bottlenecks: None detected
```

## Quality Gates

### Mandatory Gates
1. **Population Viability**: Minimum 20 individuals survive each generation
2. **Fitness Progress**: Average fitness improvement >= 1% per 5 generations
3. **Genetic Diversity**: Diversity index >= 0.5 to prevent premature convergence
4. **Operator Balance**: Mutation rate 0.05-0.3, Crossover rate 0.5-0.9
5. **Elite Preservation**: Top 10% individuals protected from replacement

### Success Criteria
- Population fitness improvement
- All quality gates pass
- Genetic diversity maintained
- Evolutionary convergence toward optimum
- Novel beneficial patterns discovered

## Integration Points

### Mix Tasks
```bash
mix mendelize evolve --generations 30
mix mendelize status --detailed
mix mendelize breed osint-patterns --dry-run
```

### Elixir API
```elixir
alias Prismatic.Genetics.Commander

{:ok, result} = Commander.evolve_population(generations: 20, scope: :platform)
{:ok, stats} = Commander.get_population_stats()
{:ok, individuals} = Commander.breed_patterns(:osint, parents: elite_parents)
```

---

**Authority**: GENETIC ALGORITHM OPERATIONAL | **Domain**: Mendelian Genetics + Code Evolution
**Integration**: Complete | **Status**: Production Ready

*Biologically-inspired genetic algorithm command enabling evolutionary code optimization through breeding, mutation, crossover, and natural selection of code patterns.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
