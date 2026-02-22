# CLAUDE.md - Prismatic Quality Intelligence

## Overview

**Prismatic Quality Intelligence** is a revolutionary self-evolving, self-healing quality system with deep 3NL (Three-Layer Neural Learning) integration. It autonomously monitors, predicts, evolves, and fixes quality violations across the Prismatic Platform.

## COSMIC MISSION

Create a quality management system that:
- **Never regresses** - Autonomous violation detection and prevention
- **Continuously improves** - Genetic algorithm evolution of quality rules
- **Self-heals** - Automatic fixing of quality violations
- **Integrates deeply** - Real-time GitLab synchronization

## Architecture

```
+------------------------------------------------------------------+
|                  QUALITY INTELLIGENCE SYSTEM                      |
+------------------------------------------------------------------+
|  +----------------------------------------------------------+    |
|  |                    3NL INTELLIGENCE CORE                  |    |
|  |  +------------+   +-----------+   +---------------+      |    |
|  |  | L1: LOGIC  |   | L2: NEURAL|   | L3: LINGUISTIC|      |    |
|  |  | Prolog KB  |   | Pattern   |   | NLP Analysis  |      |    |
|  |  | Inference  |   | Recogn.   |   | Commit Msgs   |      |    |
|  |  +-----+------+   +-----+-----+   +-------+-------+      |    |
|  |        |               |                 |               |    |
|  |        +---------------+-----------------+               |    |
|  |                        v                                 |    |
|  |              +-------------------+                       |    |
|  |              |   FUSION ENGINE   |                       |    |
|  |              | (Weighted/Consensus/Attention/Cascade)   |    |
|  |              +-------------------+                       |    |
|  +----------------------------------------------------------+    |
|                                                                   |
|  +----------------+  +----------------+  +------------------+    |
|  | SELF-EVOLUTION |  | SELF-HEALING   |  | GITLAB SYNC      |    |
|  | Genetic Algos  |  | Auto-fix       |  | Issue Creation   |    |
|  | Rule Mutation  |  | Rollback       |  | MR Integration   |    |
|  | Fitness Eval   |  | Security Patch |  | Quality Dash     |    |
|  +----------------+  +----------------+  +------------------+    |
+------------------------------------------------------------------+
```

## Components

### 1. Main Module (`PrismaticQualityIntelligence`)

The orchestrator GenServer that coordinates all subsystems.

**Key Functions:**
- `analyze/2` - 3NL quality analysis
- `evolve/1` - Trigger evolution cycle
- `heal/2` - Auto-heal violations
- `sync_gitlab/1` - GitLab synchronization
- `predict_degradation/1` - Quality predictions

### 2. ThreeNLCore (`PrismaticQualityIntelligence.ThreeNLCore`)

Deep 3NL integration providing multi-layer quality analysis.

**Layers:**
- **L1 Logic**: Prolog-based rule inference, constraint checking
- **L2 Neural**: Pattern recognition, anomaly detection
- **L3 Linguistic**: Commit/PR NLP analysis, sentiment

**Fusion Strategies:**
- Weighted (default)
- Consensus
- Attention
- Cascade

### 3. EvolutionEngine (`PrismaticQualityIntelligence.EvolutionEngine`)

Genetic algorithm engine for quality rule optimization.

**Features:**
- Population management (100 individuals default)
- Tournament/Roulette/Rank selection
- Single-point crossover (70% rate)
- Uniform mutation (15% rate)
- Elite preservation (top 10)

**Rule Chromosome:**
```elixir
%{
  id: "rule_123",
  type: :threshold | :pattern | :constraint,
  domain: :compilation | :credo | :tests | :dialyzer,
  parameters: %{threshold: 95, weight: 0.8},
  conditions: [...],
  fitness: 0.85
}
```

### 4. HealingEngine (`PrismaticQualityIntelligence.HealingEngine`)

Multi-level self-healing for quality violations.

**Healing Levels:**
1. **Reactive** - Fix current violations
2. **Predictive** - Fix before manifestation
3. **Preventive** - System hardening
4. **Autonomous** - Full self-management with rollback

**Fix Templates:**
- Format violations: `mix format`
- Unused variables: Prefix with `_`
- Credo issues: Auto-apply suggestions
- Dead code: Safe removal

### 5. GitLabSync (`PrismaticQualityIntelligence.GitLabSync`)

Real-time GitLab integration.

**Features:**
- Automatic issue creation for violations
- MR quality comments
- Pipeline integration
- Quality labels and milestones

## Usage

### Basic Analysis

```elixir
# Start the system (via Application)
{:ok, _} = Application.ensure_all_started(:prismatic_quality_intelligence)

# Run 3NL quality analysis
{:ok, analysis} = PrismaticQualityIntelligence.analyze(%{
  files: ["lib/my_app.ex"],
  commits: [%{sha: "abc123", message: "Fix bug"}],
  metrics: %{quality_score: 95, violation_count: 0}
})

# Check quality score
analysis.quality_score  # => 95
analysis.l1_findings    # => Logic layer results
analysis.l2_patterns    # => Neural layer results
analysis.l3_insights    # => Linguistic layer results
analysis.fused_analysis # => Combined analysis
```

### Evolution

```elixir
# Run evolution cycle
{:ok, result} = PrismaticQualityIntelligence.evolve(generations: 10)

# Check improvement
result.improvement  # => Percentage improvement
result.generation   # => Current generation number

# Get best rule
{:ok, best} = PrismaticQualityIntelligence.EvolutionEngine.get_best_rule()
```

### Healing

```elixir
# Reactive healing (fix current issues)
{:ok, result} = PrismaticQualityIntelligence.heal([], level: :reactive)

# Autonomous healing with rollback capability
{:ok, result} = PrismaticQualityIntelligence.HealingEngine.run_cycle(:autonomous)

# Rollback last fix if needed
{:ok, _} = PrismaticQualityIntelligence.HealingEngine.rollback(1)
```

### GitLab Integration

```elixir
# Sync with GitLab
{:ok, result} = PrismaticQualityIntelligence.sync_gitlab()

# Create issue manually
{:ok, issue} = PrismaticQualityIntelligence.GitLabSync.create_issue(%{
  id: "v_123",
  type: :credo,
  severity: :high,
  message: "Trailing whitespace detected",
  file: "lib/app.ex",
  line: 42,
  details: %{}
})
```

## Configuration

```elixir
# config/config.exs
config :prismatic_quality_intelligence,
  # Evolution settings
  evolution_interval: :timer.hours(1),
  population_size: 100,
  mutation_rate: 0.15,
  crossover_rate: 0.70,
  elite_size: 10,

  # Healing settings
  healing_interval: :timer.minutes(15),
  max_fixes_per_cycle: 50,
  rollback_enabled: true,

  # GitLab settings
  gitlab_sync_interval: :timer.minutes(5),
  auto_create_issues: true,
  auto_close_issues: true,

  # 3NL settings
  fusion_strategy: :weighted,
  l1_weight: 0.30,
  l2_weight: 0.40,
  l3_weight: 0.30
```

**Environment Variables:**
```bash
export GITLAB_TOKEN="glpat-xxxx"
export GITLAB_PROJECT_ID="korczis/prismatic-platform"
export GITLAB_BASE_URL="https://gitlab.com/api/v4"
```

## Telemetry Events

```elixir
# Application lifecycle
[:prismatic_quality_intelligence, :application, :started]
[:prismatic_quality_intelligence, :application, :stopped]

# Main operations
[:prismatic_quality_intelligence, :analyze]
[:prismatic_quality_intelligence, :evolve]
[:prismatic_quality_intelligence, :heal]
[:prismatic_quality_intelligence, :initialized]

# Evolution
[:prismatic_quality_intelligence, :evolution, :evolution_completed]

# Healing
[:prismatic_quality_intelligence, :healing, :heal_completed]

# GitLab
[:prismatic_quality_intelligence, :gitlab_sync, :sync_completed]
```

## Integration Points

### With Prismatic Platform

```elixir
# Via AutoEvolution
Prismatic.AutoEvolution.mega_evolve()  # Triggers QI evolution

# Via QualityFloorGuardian
PrismaticSafety.QualityFloorGuardian.get_status()  # Shares quality state
```

### With 3NL Framework

```elixir
# Uses Prismatic3NL for NLP
Prismatic3NL.process("Analyze commit message")

# Uses L1Logic for Prolog inference
Prismatic3NL.L1Logic.query(engine, :quality_violation, [:Score])
```

## Testing

```bash
cd apps/prismatic_quality_intelligence
mix test

# With coverage
mix test --cover

# Quality checks
mix quality
```

## Files

| File | Purpose |
|------|---------|
| `lib/prismatic_quality_intelligence.ex` | Main orchestrator GenServer |
| `lib/.../application.ex` | OTP Application |
| `lib/.../three_nl_core.ex` | 3NL Intelligence Core |
| `lib/.../evolution_engine.ex` | Genetic Algorithm Engine |
| `lib/.../healing_engine.ex` | Self-Healing Engine |
| `lib/.../gitlab_sync.ex` | GitLab Integration |

## Dependencies

- `prismatic` - Main platform
- `prismatic_3nl` - 3NL framework
- `prismatic_safety` - Safety guardrails
- `prismatic_storage` - Data storage
- `jason` - JSON encoding
- `telemetry` - Observability

## Related Documentation

- **[Main Platform](../../CLAUDE.md)** - Platform overview
- **[3NL Framework](../prismatic_3nl/CLAUDE.md)** - 3NL documentation
- **[Safety](../prismatic_safety/CLAUDE.md)** - Safety guardrails
- **[AutoEvolution](../prismatic/lib/prismatic/auto_evolution.ex)** - Evolution integration

---

*Part of the Prismatic Platform - Enterprise-grade AI Infrastructure*
*COSMIC MISSION: Self-Evolving Quality Intelligence*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
