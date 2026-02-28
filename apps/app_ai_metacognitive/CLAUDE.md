# CLAUDE.md - AI Metacognitive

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

**AI Metacognitive** is a metacognitive analysis engine for AI systems providing second-order reasoning about reasoning processes, including bias detection, uncertainty quantification, self-modeling, reasoning pattern analysis, and NABLA axiom compliance checking. Implements Alignable, EpistemicAware, Verifiable, Observable, and Configurable traits from `AiAlignmentCore`.

**Status**: MVP Complete
**Version**: 0.1.0
**Architecture**: Elixir/OTP

## Purpose

- **Reasoning Analysis** - Analyze reasoning traces for quality, coherence, completeness, and structural issues
- **Bias Detection** - Detect 8 cognitive biases with confidence scores, severity weights, and mitigation strategies
- **Uncertainty Quantification** - Separate epistemic (reducible) and aleatoric (inherent) uncertainty components
- **Self-Modeling** - Build self-models from trace history identifying strengths, weaknesses, and calibration
- **NABLA Axiom Compliance** - Validate operations against all 7 NABLA axioms
- **Reasoning Validation** - Detect circular reasoning, missing dependencies, and evidence gaps

## Architecture

### Directory Structure

```
apps/ai_metacognitive/
├── lib/ai_metacognitive/
│   ├── analyzer.ex                   # Core analysis coordination
│   ├── application.ex                # OTP Application
│   ├── axiom_enforcer.ex             # NABLA axiom compliance (7 axioms)
│   ├── bias_detection.ex             # 8-bias detection with mitigation
│   ├── mycelial_bridge.ex            # Mycelial network integration
│   ├── reasoning_patterns.ex         # Coherence, completeness, cycle/gap detection
│   ├── self_model.ex                 # Self-model construction from traces
│   └── uncertainty_quantification.ex # Epistemic/aleatoric uncertainty separation
├── test/
└── mix.exs
```

### Key Modules

| Module | Purpose |
|--------|---------|
| `AiMetacognitive` | Main API facade - orchestrates analysis pipeline |
| `AiMetacognitive.BiasDetection` | 8-bias detection with severity scoring and mitigation |
| `AiMetacognitive.UncertaintyQuantification` | Epistemic/aleatoric uncertainty separation |
| `AiMetacognitive.SelfModel` | Self-model construction from reasoning trace history |
| `AiMetacognitive.ReasoningPatterns` | Coherence, completeness, cycle detection, gap analysis |
| `AiMetacognitive.AxiomEnforcer` | NABLA axiom enforcement (7 axioms) |
| `AiMetacognitive.MycelialBridge` | Knowledge propagation via mycelial network |

## Reasoning Trace Format

All metacognitive analysis operates on reasoning traces with this structure:

```elixir
%{
  steps: [
    %{
      id: String.t(),           # Unique step identifier
      type: atom(),             # :observation | :inference | :conclusion | :hypothesis
      content: String.t(),      # Step description
      confidence: float(),      # 0.0-1.0 confidence in this step
      evidence: [String.t()],   # Source evidence references
      depends_on: [String.t()]  # IDs of prerequisite steps (optional)
    }
  ],
  context: %{
    domain: atom(),             # :classification | :regression | :decision | ...
    timestamp: DateTime.t()     # Optional
  },
  metadata: map()               # Additional context
}
```

## Bias Detection

### 8 Detected Cognitive Biases

| Bias | Severity Weight | Detection Signal |
|------|----------------|-----------------|
| Confirmation bias | 0.9 | >70% of steps have >0.85 confidence |
| Overconfidence bias | 0.8 | High average confidence with sparse evidence |
| Anchoring bias | 0.7 | Later steps clustered near first step's confidence |
| Availability bias | 0.6 | Average evidence count <= 1.0 per step |
| Survivorship bias | 0.6 | >90% of steps are positive/successful |
| Framing bias | 0.5 | All steps use identical reasoning type |
| Recency bias | 0.5 | Later steps systematically higher confidence |
| Hindsight bias | 0.4 | Monotonically increasing confidence without new evidence |

### Mitigation Strategies

Each detected bias includes a recommended mitigation:

| Bias | Strategy | Effectiveness |
|------|----------|---------------|
| Confirmation | Seek disconfirming evidence | 0.85 |
| Overconfidence | Calibration training | 0.80 |
| Framing | Reframe from multiple perspectives | 0.80 |
| Availability | Systematic evidence search | 0.75 |
| Survivorship | Include failure cases | 0.75 |
| Anchoring | Multiple starting points | 0.70 |
| Recency | Time-weighted analysis | 0.70 |
| Hindsight | Pre-register predictions | 0.65 |

## Usage

### Analyze Reasoning

```elixir
trace = %{
  steps: [
    %{id: "s1", type: :observation, content: "data observed",
      confidence: 0.9, evidence: ["source1"]},
    %{id: "s2", type: :inference, content: "pattern detected",
      confidence: 0.8, evidence: ["s1"], depends_on: ["s1"]}
  ],
  context: %{domain: :classification},
  metadata: %{}
}

{:ok, analysis} = AiMetacognitive.analyze_reasoning(trace)
# => %{
#   patterns: %{type: :deductive, coherence: 0.85, completeness: 0.7},
#   biases: [%{type: :overconfidence_bias, confidence: 0.76, ...}],
#   bias_severity: 0.38,
#   uncertainty: %{epistemic: 0.15, aleatoric: 0.08, total: 0.23},
#   step_count: 2,
#   timestamp: ~U[...]
# }
```

### Detect Biases

```elixir
{:ok, biases} = AiMetacognitive.detect_biases(trace)
# => [
#   %{type: :confirmation_bias, confidence: 0.82, severity_weight: 0.9,
#     description: "...", affected_steps: ["s1", "s2"]},
#   ...
# ]
```

### Quantify Uncertainty

```elixir
{:ok, uncertainty} = AiMetacognitive.quantify_uncertainty(trace)
# => %{
#   epistemic: 0.15,    # Reducible with more data
#   aleatoric: 0.08,    # Inherent randomness
#   total: 0.23,
#   sources: [%{type: :sparse_evidence, contribution: 0.12}, ...]
# }
```

### Build Self-Model

```elixir
{:ok, model} = AiMetacognitive.build_self_model([trace1, trace2, trace3])
# => %{
#   strengths: [:deductive_reasoning, :evidence_gathering],
#   weaknesses: [:overconfidence, :limited_perspectives],
#   dominant_patterns: [:observation_then_inference],
#   bias_susceptibilities: [:confirmation_bias],
#   calibration: 0.78,
#   awareness_score: 0.82
# }
```

### Validate Reasoning

```elixir
{:ok, validation} = AiMetacognitive.validate_reasoning(trace)
# => %{
#   valid: true,
#   coherence: 0.85,
#   completeness: 0.7,
#   cycles: [],         # Circular reasoning detected
#   gaps: [],           # Missing evidence/dependencies
#   timestamp: ~U[...]
# }
```

### Check NABLA Axiom Compliance

```elixir
{:ok, compliance} = AiMetacognitive.check_axioms(operation)
# Validates all 7 axioms: signal plurality, contradiction evidence,
# absence informative, time decay, unknown valid, source independence,
# provenance mandatory
```

### Mycelial Propagation

```elixir
:ok = AiMetacognitive.propagate(analysis)
{:ok, state} = AiMetacognitive.create_knowledge(:metacognitive, %{domain: :classification})
```

## Reasoning Validation Checks

| Check | Description | Failure Condition |
|-------|-------------|-------------------|
| Circular reasoning | Detect dependency cycles in step graph | Any cycle found |
| Missing dependencies | Steps referencing non-existent predecessors | Unresolvable `depends_on` |
| Evidence gaps | Steps with high confidence but no evidence | confidence > 0.8, evidence empty |
| Coherence | Overall reasoning chain consistency | Score below 0.3 threshold |
| Completeness | Coverage of domain-relevant reasoning types | Missing required step types |

## Testing

```bash
# Run tests
mix test --app ai_metacognitive

# Coverage
mix test --app ai_metacognitive --cover
```

### Test Structure

- `test/ai_metacognitive_test.exs` - Core API tests
- `test/ai_metacognitive/` - Module-specific tests (bias, uncertainty, patterns)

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
| `ai_alignment_core` | Trait system (EpistemicAware, Verifiable, etc.) |
| `ai_safety` | Reasoning validation before safety-critical decisions |
| `ai_interpretability` | Coherence checking for model explanations |
| `ai_transparency` | Audit trail for metacognitive analyses |

## Related Documentation

- [Main Project](../../CLAUDE.md)
- [AI Alignment Core](../ai_alignment_core/CLAUDE.md)
- [AI Safety](../ai_safety/CLAUDE.md)
- [AI Interpretability](../ai_interpretability/CLAUDE.md)

---

**Built for AI alignment. Reasoning about reasoning.**

*AI Metacognitive v0.1.0*
*Last Updated: 2026-02-07*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
