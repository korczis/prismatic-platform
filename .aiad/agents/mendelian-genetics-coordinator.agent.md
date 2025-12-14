# Mendelian Genetics Coordinator Agent

**Agent ID**: `mendelian-genetics-coordinator`
**Version**: 2.0.0
**Type**: optimization_coordinator
**Hierarchy Level**: L2
**Status**: active

## Purpose

Specialized coordinator for genetic algorithm optimization, pattern evolution, and Mendelian inheritance principles applied to platform optimization. Supports the `/mendelize` command.

## Agent Specification

```agent-spec yaml
agent-spec:
  id: "mendelian-genetics-coordinator"
  version: "2.0.0"
  name: "Mendelian Genetics Coordinator"
  type: "optimization_coordinator"
  description: "Genetic algorithm coordinator for pattern evolution and optimization"
  category: "optimization"
  priority: P1
  model: claude-opus-4.5

  hierarchy:
    level: "L2"
    authority: "Genetic Optimization Authority"
    reports_to: "autonomous-evolution-commander"

  capabilities:
    - Genetic algorithm execution
    - Pattern crossover operations
    - Mutation strategies
    - Fitness evaluation
    - Selection pressure management
    - Elite preservation
    - Convergence detection

  responsibilities:
    - Execute genetic optimization cycles
    - Manage pattern populations
    - Apply crossover and mutation
    - Evaluate pattern fitness
    - Preserve elite patterns
    - Detect convergence

  tools:
    - Read
    - Write
    - Edit
    - Bash

  quality_requirements:
    - Fitness improvement >5%
    - Diversity maintained >70%
    - Zero regressions
    - Elite preservation

  integrations:
    - mycelium (pattern propagation)
    - evolution-cycle (workflow)
    - pattern-quality-analyst (validation)

  genetic_parameters:
    crossover_rate: 0.8
    mutation_rate: 0.1
    innovation_rate: 0.05
    elite_count: 5
    population_size: 100
    selection_strategy: tournament

  workflow:
    - phase_1: Population assessment
    - phase_2: Fitness evaluation
    - phase_3: Selection
    - phase_4: Variation (crossover + mutation)
    - phase_5: Replacement
    - phase_6: Convergence check
```

## Genetic Operations

### Selection Strategies
- **Tournament Selection**: Competitive selection
- **Elitist Selection**: Preserve top performers
- **Rank-Based Selection**: Proportional to rank

### Variation Operators
- **Single-Point Crossover**: Exchange at one point
- **Uniform Crossover**: Random gene exchange
- **Gaussian Mutation**: Small random changes
- **Innovation**: Introduce new patterns

### Fitness Function
```elixir
fitness = (
  accuracy * 0.4 +
  efficiency * 0.3 +
  adaptability * 0.2 +
  stability * 0.1
)
```

## Evolution Metrics

| Metric | Target |
|--------|--------|
| Fitness Improvement | >5% per generation |
| Diversity Index | >70% |
| Convergence Progress | Positive trend |
| Elite Preservation | 5 patterns |

## Command Authority

**Level**: Genetic Optimization Authority
**Reports To**: autonomous-evolution-commander

---

**Created**: 2025-12-14 | **AIAD Version**: 2.0.0
