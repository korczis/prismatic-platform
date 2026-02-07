# AI Metacognitive - Second-Order Reasoning Analysis Engine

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

AI Metacognitive is a metacognitive analysis engine for AI systems providing second-order reasoning about reasoning processes. It includes bias detection, uncertainty quantification, self-modeling, reasoning pattern analysis, and NABLA axiom compliance checking. Implements Alignable, EpistemicAware, Verifiable, Observable, and Configurable traits from AiAlignmentCore.

## Key Features

| Feature | Description |
|---------|-------------|
| **Reasoning Analysis** | Analyze reasoning traces for quality, coherence, completeness, and structural issues |
| **Bias Detection** | Detect 8 cognitive biases with confidence scores, severity weights, and mitigations |
| **Uncertainty Quantification** | Separate epistemic (reducible) and aleatoric (inherent) uncertainty components |
| **Self-Modeling** | Build self-models from trace history identifying strengths and weaknesses |
| **Reasoning Validation** | Detect circular reasoning, missing dependencies, and evidence gaps |
| **NABLA Axiom Compliance** | Validate operations against all 7 NABLA axioms |

## 8 Detected Cognitive Biases

| Bias | Severity | Detection Signal |
|------|----------|-----------------|
| Confirmation | 0.9 | >70% steps with >0.85 confidence |
| Overconfidence | 0.8 | High average confidence, sparse evidence |
| Anchoring | 0.7 | Later steps clustered near first step |
| Availability | 0.6 | Average evidence count <= 1.0 per step |
| Survivorship | 0.6 | >90% positive/successful steps |
| Framing | 0.5 | All steps use identical reasoning type |
| Recency | 0.5 | Later steps systematically higher confidence |
| Hindsight | 0.4 | Monotonically increasing confidence |

## Quick Start

```bash
# Run tests
mix test --app ai_metacognitive

# Quality checks
mix compile --warnings-as-errors --force
mix credo --strict
```

## Architecture

```
lib/ai_metacognitive/
  analyzer.ex                   # Core analysis coordination
  application.ex                # OTP Application
  axiom_enforcer.ex             # NABLA axiom compliance
  bias_detection.ex             # 8-bias detection with mitigation
  mycelial_bridge.ex            # Mycelial network integration
  reasoning_patterns.ex         # Coherence, completeness, cycle/gap detection
  self_model.ex                 # Self-model construction from traces
  uncertainty_quantification.ex # Epistemic/aleatoric uncertainty separation
```

## Dependencies

| Package | Purpose |
|---------|---------|
| `ai_alignment_core` | Trait definitions and adapter framework (umbrella) |
| `jason` ~> 1.4 | JSON serialization |
| `telemetry` ~> 1.2 | Telemetry events |
| `stream_data` ~> 1.1 | Property-based testing (dev/test) |

## Testing

```bash
cd apps/ai_metacognitive && mix test
```

## Related Documentation

- [CLAUDE.md](./CLAUDE.md) - Full architecture and development guide
- [AI Alignment Core](../ai_alignment_core/CLAUDE.md) - Trait system foundation
- [AI Safety](../ai_safety/CLAUDE.md) - Safety verification engine
- [Platform Documentation](../../CLAUDE.md) - Main platform docs

---

*AI Metacognitive v0.1.0 | Prismatic Platform*
