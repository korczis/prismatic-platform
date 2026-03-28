# Prismatic Intelligence

[Parent](../README.md)

Intelligence Engine for the Prismatic Platform - unified decision-making, evaluation, and learning.

## Architecture

```
Input → Decision Coordinator → Strategy Evaluation → Decision
                                                        ↓
Feedback Loop ← Agent Profile ← Evaluation Pipeline ← Outcome
                    ↓
            Benchmark Suite → Kill Switch Metrics
```

## Components

| Component | Module | Purpose |
|-----------|--------|---------|
| Decision Coordinator | `Decision.Coordinator` | Orchestrates decisions with pluggable strategies |
| Bayesian Strategy | `Decision.Strategies.Bayesian` | Evidence-weighted Bayesian inference |
| ACH Strategy | `Decision.Strategies.CompetingHypotheses` | Analysis of Competing Hypotheses |
| Monte Carlo Strategy | `Decision.Strategies.MonteCarlo` | Stochastic simulation-based evaluation |
| Evaluation Pipeline | `Evaluation.Pipeline` | Measures decision quality against outcomes |
| Benchmark Suite | `Evaluation.Benchmark` | Systematic testing with ground truth |
| Feedback Loop | `Feedback.Loop` | Learns from evaluations, adapts weights |
| Agent Profile Registry | `AgentProfile.Registry` | ETS-backed per-agent performance tracking |

## Usage

```elixir
alias PrismaticIntelligence, as: Intel
alias PrismaticIntelligence.Types.Hypothesis

# 1. Create hypotheses
h1 = Hypothesis.new("Entity is legitimate", confidence: 0.6)
h2 = Hypothesis.new("Entity is shell company", confidence: 0.3)

# 2. Make decision
{:ok, decision} = Intel.decide("Is entity legitimate?", [h1, h2], evidence, :bayesian)

# 3. Evaluate against actual outcome
{:ok, eval} = Intel.evaluate(decision.id, %{risk: :low, confidence: 0.8})

# 4. Check agent performance
{:ok, profile} = Intel.agent_profile("osint-agent-1")
```

## Strategies

- **`:bayesian`** - Best for probabilistic evidence. Updates priors via Bayes' theorem.
- **`:competing_hypotheses`** - Best for intelligence analysis. Penalizes inconsistencies (ACH).
- **`:monte_carlo`** - Best for uncertainty quantification. Runs stochastic simulations.

## Benchmarking

```elixir
alias PrismaticIntelligence.Evaluation.Benchmark

# Run benchmark suite
cases = Benchmark.entity_risk_cases()
result = Benchmark.run_suite(cases, :bayesian)

result.accuracy         # Overall accuracy
result.brier_score      # Calibration quality (lower = better)
result.by_difficulty    # Per-difficulty breakdown
result.calibration_error # Confidence vs reality gap

# Check kill switches
triggers = Benchmark.check_kill_switches(result)
# => [] (healthy) or [:critical_accuracy, ...] (problems)
```

## Testing

```bash
cd apps/prismatic_intelligence
mix test
```

## Dependencies

- `phoenix_pubsub` - Event broadcasting
- `jason` - JSON encoding
- `uuid` - Unique identifiers
- `telemetry` - Observability

---

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)**
