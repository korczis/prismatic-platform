# CLAUDE.md - AI Interpretability

## Quick Navigation

| Document | Description |
|----------|-------------|
| [Platform CLAUDE.md](../../CLAUDE.md) | Main platform documentation |
| [README.md](./README.md) | User-facing overview |
| [AGENTS.md](./AGENTS.md) | Agent deployment patterns |
| [Platform AGENTS.md](../../AGENTS.md) | Agent ecosystem |
| [Knowledge Index](../../.claude/KNOWLEDGE_INDEX.md) | Documentation cross-reference |

---

## Overview

**AI Interpretability** is a model interpretability and explainability engine for AI systems providing SHAP value computation, LIME local explanations, feature importance ranking, decision path tracing, and counterfactual generation. Implements Alignable, Interpretable, Mycelializable, Measurable, and Observable traits from `AiAlignmentCore`.

**Status**: MVP Complete
**Version**: 0.1.0
**Architecture**: Elixir/OTP

## Purpose

- **SHAP Analysis** - Shapley Additive Explanations computing per-feature contribution values
- **LIME Explanations** - Local Interpretable Model-agnostic Explanations with coefficients and R-squared fit
- **Feature Importance** - Ranked feature importance using absolute, relative, or permutation methods
- **Decision Path Tracing** - Trace and summarize the path through feature evaluations producing a decision
- **Counterfactual Generation** - Identify minimal feature changes that would produce a different outcome
- **Mycelial Propagation** - Distribute explanations through the knowledge network

## Architecture

### Directory Structure

```
apps/ai_interpretability/
├── lib/ai_interpretability/
│   ├── analyzer.ex           # Counterfactual analysis engine
│   ├── application.ex        # OTP Application
│   ├── axiom_enforcer.ex     # NABLA axiom compliance
│   ├── decision_paths.ex     # Decision path tracing and summarization
│   ├── feature_importance.ex # Feature ranking with top-k selection
│   ├── lime.ex               # LIME local explanations
│   ├── mycelial_bridge.ex    # Mycelial network integration
│   └── shap.ex               # SHAP value computation
├── test/
└── mix.exs
```

### Key Modules

| Module | Purpose |
|--------|---------|
| `AiInterpretability` | Main API facade with method routing |
| `AiInterpretability.SHAP` | SHAP value computation - feature contributions and baseline |
| `AiInterpretability.LIME` | LIME explanations - coefficients, intercept, R-squared |
| `AiInterpretability.FeatureImportance` | Feature ranking, sorting, and top-k selection |
| `AiInterpretability.DecisionPaths` | Path tracing through feature evaluations |
| `AiInterpretability.Analyzer` | Counterfactual explanation generation |
| `AiInterpretability.AxiomEnforcer` | NABLA axiom enforcement |
| `AiInterpretability.MycelialBridge` | Knowledge propagation via mycelial network |

## Explanation Methods

### SHAP (Shapley Additive Explanations)

Computes the contribution of each feature to the model output relative to a baseline.

```elixir
# SHAP result structure
%{
  contributions: %{"age" => 0.15, "income" => 0.25, ...},
  baseline: 0.4,
  # contributions sum + baseline = model output
}
```

### LIME (Local Interpretable Model-agnostic Explanations)

Fits a local linear model around the prediction to approximate feature effects.

```elixir
# LIME result structure
%{
  coefficients: %{"age" => 0.02, "income" => 0.003, ...},
  intercept: 0.12,
  r_squared: 0.89
}
```

### Method Selection

| Method | Best For | Approach |
|--------|----------|----------|
| `:shap` | Exact feature contributions | Shapley value computation |
| `:lime` | Local linear approximation | Perturbation-based surrogate model |
| `:auto` | General use (defaults to SHAP) | Automatic method selection |

### Feature Importance Methods

| Method | Description |
|--------|-------------|
| `:absolute` | Rank by absolute SHAP contribution (default) |
| `:relative` | Rank by relative contribution percentage |
| `:permutation` | Rank by output change when feature is permuted |

## Usage

### Explain a Decision

```elixir
subject = %{features: %{"age" => 35, "income" => 50000}, output: 0.8}

# SHAP explanation
{:ok, explanation} = AiInterpretability.explain(subject, method: :shap)
# => %{
#   method: :shap,
#   contributions: %{"age" => 0.15, "income" => 0.25},
#   baseline: 0.4,
#   subject: ...,
#   timestamp: ~U[...]
# }

# LIME explanation
{:ok, explanation} = AiInterpretability.explain(subject, method: :lime)
# => %{
#   method: :lime,
#   coefficients: %{"age" => 0.02, "income" => 0.003},
#   intercept: 0.12,
#   r_squared: 0.89,
#   subject: ...,
#   timestamp: ~U[...]
# }
```

### Feature Importance

```elixir
{:ok, rankings} = AiInterpretability.feature_importance(subject, top_k: 5)
# => [
#   %{feature: "income", importance: 0.25, rank: 1},
#   %{feature: "age", importance: 0.15, rank: 2},
#   ...
# ]
```

### Counterfactual Generation

```elixir
{:ok, counterfactuals} = AiInterpretability.counterfactuals(subject,
  target: :different_outcome,
  count: 3,
  max_changes: 3
)
# => [
#   %{changes: %{"income" => 70000}, predicted_output: 0.3, distance: 0.25},
#   ...
# ]
```

### Decision Path Tracing

```elixir
{:ok, path} = AiInterpretability.decision_path(subject)
# => %{
#   path: [%{feature: "income", contribution: 0.25, ...}, ...],
#   summary: %{dominant_feature: "income", path_length: 5},
#   subject: ...,
#   timestamp: ~U[...]
# }
```

### Mycelial Propagation

```elixir
:ok = AiInterpretability.propagate(explanation)
{:ok, state} = AiInterpretability.create_knowledge(:interpretability, %{method: :shap})
```

## Testing

```bash
# Run tests
mix test --app ai_interpretability

# Coverage
mix test --app ai_interpretability --cover
```

### Test Structure

- `test/ai_interpretability_test.exs` - Core API tests
- `test/ai_interpretability/` - Module-specific tests (SHAP, LIME, paths)

## Dependencies

| Package | Purpose |
|---------|---------|
| `ai_alignment_core` | Trait definitions and adapter framework (umbrella) |
| `jason` ~> 1.4 | JSON serialization |
| `telemetry` ~> 1.2 | Telemetry events |
| `stream_data` ~> 1.1 | Property-based testing (dev/test) |
| `ex_doc` ~> 0.31 | Documentation (dev) |

## Integration Points

| Dependency | Purpose |
|------------|---------|
| `ai_alignment_core` | Trait system (Interpretable, Measurable, etc.) |
| `ai_transparency` | Audit trail for explanations and feature analysis |
| `ai_metacognitive` | Reasoning validation for explanation coherence |

## Related Documentation

- [Main Project](../../CLAUDE.md)
- [AI Alignment Core](../ai_alignment_core/CLAUDE.md)
- [AI Transparency](../ai_transparency/CLAUDE.md)
- [AI Metacognitive](../ai_metacognitive/CLAUDE.md)

---

**Built for AI alignment. Making black boxes transparent.**

*AI Interpretability v0.1.0*
*Last Updated: 2026-02-07*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
