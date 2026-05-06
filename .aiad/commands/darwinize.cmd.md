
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

**MANDATORY FIRST ACTION** (binding for `/darwinize`):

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


# /darwinize - Darwinian Natural Selection Command

**Command**: `/darwinize`
**Version**: 1.0.0
**Authority**: NATURAL SELECTION OPERATIONAL
**Classification**: EVOLUTIONARY ADAPTATION | ENVIRONMENTAL PRESSURE
**Created**: 2025-12-14 (ARCHER SUPREME EVOLUTION FRAMEWORK)

## Command Specification

```yaml
command-spec:
  id: "darwinize"
  name: "/darwinize"
  version: "1.0.0"
  agent: "darwinian-evolution-coordinator"

  invocation:
    prefix: "/"
    argument_hint: "[ACTION] [ENVIRONMENT] [OPTIONS]"
    model: "claude-opus-4.5"
    tools: [Task, Read, Write, Edit, Bash, Grep, Glob]

  mechanism:
    type: "darwinian"
    module: "Prismatic.Evolution.Mechanisms.Darwinian"

  parameters:
    - name: action
      position: 1
      required: false
      type: enum
      default: "adapt"
      values: ["adapt", "compete", "speciate", "radiate", "analyze", "status"]
      description: "Natural selection operation to perform"

    - name: environment
      position: 2
      required: false
      type: enum
      default: "production"
      values: ["production", "development", "testing", "research"]
      description: "Environmental context for selection pressure"

    - name: "--selection-pressure"
      type: float
      required: false
      default: 0.5
      min: 0.0
      max: 1.0
      description: "Intensity of natural selection (0.0-1.0)"

    - name: "--survival-rate"
      type: float
      required: false
      default: 0.5
      min: 0.1
      max: 0.9
      description: "Proportion of population that survives each generation"

    - name: "--niche-count"
      type: integer
      required: false
      default: 3
      min: 1
      max: 5
      description: "Number of ecological niches to maintain"

    - name: "--adaptation-rate"
      type: float
      required: false
      default: 0.1
      min: 0.0
      max: 0.5
      description: "Rate of adaptive changes"

    - name: "--population-size"
      type: integer
      required: false
      default: 50
      min: 10
      max: 500
      description: "Population size"

    - name: "--generations"
      type: integer
      required: false
      default: 10
      min: 1
      max: 100
      description: "Number of generations"

    - name: "--radiation"
      type: boolean
      required: false
      default: true
      description: "Enable adaptive radiation to new niches"

    - name: "--detailed"
      type: boolean
      required: false
      default: false
      description: "Show detailed evolution metrics"

    - name: "--dry-run"
      type: boolean
      required: false
      default: false
      description: "Preview operations without executing"

  outputs:
    - type: evolution_report
      format: markdown
      path: ".claude/reports/darwinize/"
      description: "Natural selection results"

    - type: niche_analysis
      format: json
      description: "Ecological niche distribution"

    - type: speciation_events
      format: telemetry
      description: "Speciation and extinction events"

  coordination:
    primary_agents:
      - "darwinian-evolution-coordinator"
      - "natural-selection-specialist"

    specialist_agents:
      - "environmental-pressure-analyst"
      - "niche-partition-specialist"
      - "speciation-detector"
      - "extinction-monitor"
      - "adaptive-radiation-specialist"

    blackboard_topics:
      - "mcp:darwinize:selection"
      - "mcp:darwinize:niches"
      - "mcp:darwinize:speciation"

  quality_gates:
    - "population_viable"
    - "diversity_maintained"
    - "niche_balance"

  telemetry_events:
    - "[:prismatic, :evolution, :darwinian, :evolved]"
    - "[:prismatic, :evolution, :darwinian, :selected]"
    - "[:prismatic, :evolution, :darwinian, :speciated]"
    - "[:prismatic, :evolution, :darwinian, :extinction]"

  metadata:
    category: "evolution"
    priority: "high"
    source: ".aiad/commands/darwinize.cmd.md"
    aiad_version: "1.0.0"

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Overview

| Attribute | Value |
|-----------|-------|
| **Classification** | EVOLUTIONARY ADAPTATION |
| **Operational Authority** | Darwinian Evolution Coordinator |
| **Mission Type** | Natural Selection & Adaptation |
| **Auto-Routing** | ENVIRONMENTAL FITNESS SELECTION |
| **Execution Model** | NICHE-BASED POPULATION DYNAMICS |

Central command for Darwinian natural selection operations enabling environmental-driven evolution, niche specialization, adaptive radiation, and speciation events across the Prismatic ecosystem.

## Core Principles

Darwinian evolution implements natural selection through:

| Principle | Implementation |
|-----------|----------------|
| **Variation** | Individuals vary in traits |
| **Selection** | Environment selects fitter individuals |
| **Inheritance** | Successful traits pass to offspring |
| **Time** | Evolution occurs over generations |

## Environmental Contexts

Different environments apply different selection pressures:

| Environment | Focus | Primary Traits |
|-------------|-------|----------------|
| **Production** | Stability & Performance | Performance 40%, Reliability 30% |
| **Development** | Innovation & Flexibility | Innovation 40%, Performance 20% |
| **Testing** | Reliability & Correctness | Reliability 40%, Performance 30% |
| **Research** | Innovation & Exploration | Innovation 60%, Performance 10% |

## Actions

### adapt
Apply environmental pressure and natural selection to population.

```bash
/darwinize adapt production --selection-pressure 0.7
/darwinize adapt development --adaptation-rate 0.2
```

### compete
Direct competition between individuals for survival.

```bash
/darwinize compete production --survival-rate 0.4
/darwinize compete testing --detailed
```

### speciate
Trigger speciation events and niche divergence.

```bash
/darwinize speciate --niche-count 5 --radiation
/darwinize speciate research --detailed
```

### radiate
Enable adaptive radiation into new ecological niches.

```bash
/darwinize radiate development --niche-count 4
/darwinize radiate production --adaptation-rate 0.15
```

### analyze
Analyze population dynamics and niche distribution.

```bash
/darwinize analyze --detailed
/darwinize analyze production
```

### status
Show current population status and evolutionary metrics.

```bash
/darwinize status
/darwinize status --detailed
```

## Command Workflow

```
USER INPUT (/darwinize [ACTION] [ENVIRONMENT] [OPTIONS])
    |
PHASE 1: ENVIRONMENT INITIALIZATION
    |-- Configure environmental factors
    |-- Set selection pressure
    |-- Define ecological niches
    |-- Initialize population
    |
PHASE 2: ENVIRONMENTAL PRESSURE
    |-- Apply environmental stress
    |-- Evaluate fitness in context
    |-- Identify struggling individuals
    |-- Apply survival challenges
    |
PHASE 3: NATURAL SELECTION
    |-- Fitness-proportional selection
    |-- Competition for resources
    |-- Survival of the fittest
    |-- Removal of unfit individuals
    |
PHASE 4: NICHE DYNAMICS
    |-- Partition into niches
    |-- Reproduce within niches
    |-- Enable adaptive radiation
    |-- Track niche populations
    |
PHASE 5: POPULATION DYNAMICS
    |-- Detect speciation events
    |-- Record extinctions
    |-- Update population structure
    |-- Calculate diversity metrics
    |
PHASE 6: REPORTING
    |-- Generate evolution report
    |-- Emit telemetry events
    |-- Update niche maps
    |
OUTPUT (Adapted population + evolutionary metrics)
```

## Ecological Niches

The system maintains multiple ecological niches:

| Niche | Focus | Success Criteria |
|-------|-------|------------------|
| **Performance** | Speed & efficiency | Low latency, high throughput |
| **Reliability** | Stability & correctness | Low error rate, consistency |
| **Efficiency** | Resource optimization | Low memory, CPU efficiency |
| **Innovation** | Novel approaches | Creative solutions, uniqueness |
| **Hybrid** | Balanced approach | Multi-dimensional fitness |

## Elixir Integration

```elixir
# Direct mechanism usage
alias Prismatic.Evolution.{Engine, Mechanisms.Darwinian}

# Single cycle
{:ok, result} = Engine.run_cycle(Darwinian, population)

# Multiple generations
{:ok, result} = Engine.run_generations(Darwinian, population, generations: 20)

# Custom configuration
{:ok, state} = Darwinian.init(
  environment: :production,
  selection_pressure: 0.7,
  survival_rate: 0.4,
  niche_count: 4
)

# Run until convergence
{:ok, result} = Engine.run_until_convergence(Darwinian, population)
```

## Usage Examples

### Example 1: Production Environment Adaptation

```bash
/darwinize adapt production --selection-pressure 0.7 --generations 15 --detailed

# Output:
DARWINIAN EVOLUTION INITIATED
Environment: production
Selection Pressure: 0.7 (high)
Survival Rate: 50%
Niches: 3

ENVIRONMENTAL FACTORS:
  Performance Weight: 40%
  Reliability Weight: 30%
  Efficiency Weight: 20%
  Innovation Weight: 10%
  Harsh Threshold: 60%

EVOLUTION PROGRESS:
Generation 1: Population 50 | Best 0.78 | Niches [P:18, R:15, E:17]
Generation 5: Population 48 | Best 0.85 | Niches [P:22, R:14, E:12]
Generation 10: Population 45 | Best 0.91 | Niches [P:25, R:12, E:8]
Generation 15: Population 42 | Best 0.94 | Niches [P:28, R:10, E:4]

SELECTION EVENTS:
  Survived: 312 individuals (over all generations)
  Eliminated: 138 individuals
  Adapted: 89 individuals
  Radiated: 23 individuals

NICHE DYNAMICS:
  Performance: DOMINANT (67% of population)
  Reliability: STABLE (24% of population)
  Efficiency: DECLINING (9% of population)
  Extinctions: 0
  Speciations: 1

FINAL POPULATION:
  Size: 42 individuals
  Best Fitness: 0.94
  Average Fitness: 0.82
  Diversity: 0.58
```

### Example 2: Research Environment Exploration

```bash
/darwinize adapt research --selection-pressure 0.3 --radiation --detailed

# Output:
DARWINIAN EVOLUTION INITIATED
Environment: research (low pressure, high innovation)
Selection Pressure: 0.3 (exploratory)

ENVIRONMENTAL FACTORS:
  Innovation Weight: 60%
  Efficiency Weight: 20%
  Performance Weight: 10%
  Reliability Weight: 10%
  Harsh Threshold: 30%

EVOLUTION PROGRESS:
Generation 1: Population 50 | Best 0.72 | Diversity 0.89
Generation 5: Population 55 | Best 0.79 | Diversity 0.85
Generation 10: Population 58 | Best 0.84 | Diversity 0.82

ADAPTIVE RADIATION:
  New Niches Explored: 4
  Radiation Events: 12
  Novel Traits: 8

SPECIATION EVENTS:
  Generation 4: Innovation niche split into 2 sub-niches
  Generation 8: Efficiency specialists emerged

FINAL POPULATION:
  Size: 58 individuals (population growth)
  Best Fitness: 0.84
  Average Fitness: 0.71
  Diversity: 0.82 (high - exploration mode)
  Active Niches: 5
```

### Example 3: Competition Analysis

```bash
/darwinize compete production --survival-rate 0.3 --detailed

# Output:
COMPETITIVE SELECTION INITIATED
Survival Rate: 30% (intense competition)

COMPETITION RESULTS:
  Initial Population: 50
  Survivors: 15
  Eliminated: 35

FITNESS DISTRIBUTION:
  Top 10%: 0.90 - 0.98 (all survived)
  Top 25%: 0.82 - 0.89 (mostly survived)
  Middle: 0.65 - 0.81 (few survived)
  Bottom 50%: < 0.65 (eliminated)

SURVIVOR PROFILES:
  1. indiv-xyz789: Fitness 0.98 (performance niche)
  2. indiv-abc123: Fitness 0.96 (reliability niche)
  3. indiv-def456: Fitness 0.95 (hybrid niche)
  ...

COMPETITION INTENSITY: Very High
  Selection Coefficient: 0.73
  Genetic Load: 0.18
```

## Population Dynamics

### Speciation Events

Speciation occurs when:
- Niche populations diverge
- Fitness landscapes separate
- Adaptive radiation succeeds

### Extinction Events

Extinction occurs when:
- Niche population drops to 0
- Environmental pressure too high
- Competition eliminates specialists

## Quality Gates

### Mandatory Gates
1. **Population Viability**: Minimum population size maintained
2. **Diversity Preservation**: Prevent genetic bottleneck
3. **Niche Balance**: At least 2 active niches
4. **Fitness Progress**: Positive selection effect

### Success Criteria
- Population adapts to environment
- Diversity maintained above 0.5
- No unexpected extinctions
- Speciation events documented

## Integration with Evolution Framework

The Darwinian mechanism integrates with the unified Evolution Framework:

```elixir
# Use via Engine
alias Prismatic.Evolution.Engine

# Can combine with other mechanisms
{:ok, darwinian_result} = Engine.run_cycle(Darwinian, population)
{:ok, mycelial_result} = Engine.run_cycle(Mycelial, darwinian_result.population)
{:ok, mendelian_result} = Engine.run_cycle(Mendelian, mycelial_result.population)
```

## Mix Tasks

```bash
mix darwinize adapt production --generations 20
mix darwinize status --detailed
mix darwinize speciate --niche-count 4 --dry-run
```

---

**Authority**: NATURAL SELECTION OPERATIONAL | **Domain**: Darwinian Evolution + Environmental Adaptation
**Integration**: Evolution Framework | **Status**: Production Ready

*Nature-inspired natural selection command enabling environmental-driven evolution, niche specialization, adaptive radiation, and speciation dynamics for ecosystem optimization.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
