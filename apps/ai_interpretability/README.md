# AI Interpretability - Model Explainability Engine

[![Status](https://img.shields.io/badge/status-MVP-yellow.svg)]()
[![Version](https://img.shields.io/badge/version-0.1.0-blue.svg)]()
[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)]()

## Navigation

| Link | Description |
|------|-------------|
| [Platform Root](../../README.md) | Main documentation |
| [CLAUDE.md](./CLAUDE.md) | Architecture & development guide |
| [AGENTS.md](./AGENTS.md) | Agent deployment patterns |
| [Platform CLAUDE.md](../../CLAUDE.md) | Platform documentation |
| [AIAD Standard](../../.aiad/README.md) | AI-Assisted Development |

---

## Overview

AI Interpretability is a model interpretability and explainability engine for AI systems providing SHAP value computation, LIME local explanations, feature importance ranking, decision path tracing, and counterfactual generation. Implements Alignable, Interpretable, Mycelializable, Measurable, and Observable traits from AiAlignmentCore.

## Key Features

| Feature | Description |
|---------|-------------|
| **SHAP Analysis** | Shapley Additive Explanations computing per-feature contribution values |
| **LIME Explanations** | Local Interpretable Model-agnostic Explanations with coefficients and R-squared |
| **Feature Importance** | Ranked feature importance using absolute, relative, or permutation methods |
| **Decision Path Tracing** | Trace and summarize paths through feature evaluations producing decisions |
| **Counterfactual Generation** | Identify minimal feature changes for different outcomes |
| **Mycelial Propagation** | Distribute explanations through the knowledge network |

## Quick Start

```bash
# Run tests
mix test --app ai_interpretability

# Quality checks
mix compile --warnings-as-errors --force
mix credo --strict
```

## Architecture

```
lib/ai_interpretability/
  analyzer.ex           # Counterfactual analysis engine
  application.ex        # OTP Application
  axiom_enforcer.ex     # NABLA axiom compliance
  decision_paths.ex     # Decision path tracing and summarization
  feature_importance.ex # Feature ranking with top-k selection
  lime.ex               # LIME local explanations
  mycelial_bridge.ex    # Mycelial network integration
  shap.ex               # SHAP value computation
```

## Explanation Methods

| Method | Best For | Approach |
|--------|----------|----------|
| `:shap` | Exact feature contributions | Shapley value computation |
| `:lime` | Local linear approximation | Perturbation-based surrogate model |
| `:auto` | General use (defaults to SHAP) | Automatic method selection |

## Dependencies

| Package | Purpose |
|---------|---------|
| `ai_alignment_core` | Trait definitions and adapter framework (umbrella) |
| `jason` ~> 1.4 | JSON serialization |
| `telemetry` ~> 1.2 | Telemetry events |
| `stream_data` ~> 1.1 | Property-based testing (dev/test) |

## Testing

```bash
cd apps/ai_interpretability && mix test
```

## Related Documentation

- [CLAUDE.md](./CLAUDE.md) - Full architecture and development guide
- [AI Alignment Core](../ai_alignment_core/CLAUDE.md) - Trait system foundation
- [AI Transparency](../ai_transparency/CLAUDE.md) - Audit trail for explanations
- [Platform Documentation](../../CLAUDE.md) - Main platform docs

---

*AI Interpretability v0.1.0 | Prismatic Platform*
