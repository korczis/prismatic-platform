# CLAUDE.md - Prismatic Bifurcation Engine

**Version**: 2.1.0
**Last Updated**: 2026-01-27
**Domain**: Dynamic Systems Analysis
**Doctrine**: NO MERCY, NO DOUBTS + NABLA INFINITY

---

## Navigation

| Level | Document | Description |
|-------|----------|-------------|
| **Platform** | [CLAUDE.md](../../CLAUDE.md) | Platform documentation |
| **Agents** | [AGENTS.md](../../AGENTS.md) | Platform agent ecosystem |
| **Registry** | [AGENT_REGISTRY.md](../../.claude/AGENT_REGISTRY.md) | All 393 agents |

### App Documentation

| Document | Purpose |
|----------|---------|
| [README.md](./README.md) | User-facing overview |
| [CLAUDE.md](./CLAUDE.md) | Development guide (this file) |
| [AGENTS.md](./AGENTS.md) | Agent deployment patterns |
| [ALGORITHMS.md](./ALGORITHMS.md) | Algorithm reference |

---

## Quick Reference

```bash
# Run all tests
mix test apps/prismatic_bifurcation

# Run with coverage
mix test apps/prismatic_bifurcation --cover

# Property tests only
mix test apps/prismatic_bifurcation --only property

# Benchmarks
mix bench.bifurcation

# Quality gates
mix credo apps/prismatic_bifurcation --strict
mix dialyzer
```

---

## Module Overview

**59 source modules** organized in 4 layers:

| Layer | Purpose | Key Modules |
|-------|---------|-------------|
| **L4: Platform** | MCP, AIAD, Quality | `Supreme.*` |
| **L3: Epistemic** | NABLA, VETO, HALT | `Nabla.*`, `Epistemic.*` |
| **L2: Verification** | Lean4, Prolog, DIL | `Lean4.*`, `Prolog.*`, `DecisionEnvelope.*` |
| **L1: Detection** | Core algorithms | `Detectors.*`, `Numerical.*` |

---

## Critical Development Rules

### 1. NO MERCY, NO DOUBTS Compliance

All bifurcation code MUST adhere to NM/ND doctrine:

```yaml
enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory
```

| Principle | Enforcement |
|-----------|-------------|
| **Zero Tolerance** | No incomplete detectors, no untested algorithms |
| **Complete Execution** | Every detection returns valid `DecisionEnvelope` |
| **Quality First** | 100% test coverage, all property tests pass |
| **No Excuses** | Fix immediately, no deferral to "later" |

### 2. NABLA Axiom Enforcement

Every bifurcation detection MUST satisfy all 7 axioms:

```elixir
# MANDATORY: Check before any detection
case AxiomEnforcement.enforce_all(detection_context) do
  :ok -> proceed_with_detection()
  {:violation, axiom, reason} ->
    # Trigger VETO - cannot proceed
    VetoAuthority.trigger_veto(axiom, reason)
end
```

| Axiom | Application | Enforcement |
|-------|-------------|-------------|
| Signal Plurality | Min 2 data points | HARD |
| Contradiction Evidence | Preserve conflicting results | HARD |
| Absence Informative | Track non-detections | SOFT |
| Time Decay | Confidence decays | HARD |
| Unknown Valid | Unknown type allowed | HARD |
| Source Independence | Multi-detector preferred | SOFT |
| Provenance Mandatory | Full traceability | HARD |

### 3. Decision Integrity Layer (DIL)

All outputs MUST flow through `DecisionEnvelope`:

```elixir
# REQUIRED: Wrap all detection results
envelope = DecisionEnvelope.new(
  decision_type: :bifurcation_detected,
  confidence: calculated_confidence,
  uncertainty: calculated_uncertainty,
  source: "#{__MODULE__}.detect/3",
  payload: detection_result,
  evidence: evidence_map,
  uncertainty_sources: sources
)

# REQUIRED: Validate before returning
{:ok, validated} = DecisionEnvelope.validate(envelope, level: :l2)
{:ok, sealed} = DecisionEnvelope.seal(validated)
```

### 4. Trinity Gate Validation

For high-confidence decisions (confidence > 0.8), Trinity Gate MUST pass:

```elixir
# REQUIRED for high-confidence results
if confidence > 0.8 do
  case UnifiedEngine.trinity_gate_validate(engine, entity) do
    {:ok, validation} -> proceed()
    {:error, layer, reason} -> reject_decision()
  end
end
```

---

## Module-Specific Guidelines

### Detectors (`lib/prismatic_bifurcation/detectors/`)

Creating new detectors:

```elixir
defmodule PrismaticBifurcation.Detectors.NewType do
  use PrismaticBifurcation.Core.Behaviours.Detector

  @impl true
  def new(opts \\ []) do
    # Initialize with validated options
  end

  @impl true
  def detect(detector, time_series, opts \\ []) do
    # MUST return {:ok, result} | {:error, reason}
    # Result MUST contain :bifurcation_type, :confidence, :evidence
  end

  @impl true
  def supported_bifurcations(_detector) do
    # Return list of supported bifurcation atoms
  end

  @impl true
  def validate(detector) do
    # Return :ok | {:error, reason}
  end
end
```

**Requirements**:
- Implement all 4 callbacks
- Include comprehensive doctests
- Add property-based tests
- Document mathematical background

### Numerical Modules (`lib/prismatic_bifurcation/numerical/`)

Guidelines for numerical algorithms:

```elixir
defmodule PrismaticBifurcation.Numerical.NewAlgorithm do
  @moduledoc """
  Algorithm Name - Brief description.

  ## Mathematical Background
  [Document the theory]

  ## API Reference
  [List all functions with types]

  ## Examples
  [Comprehensive examples]

  ## References
  [Academic citations]
  """

  @type result(t) :: {:ok, t} | {:error, atom()}

  @doc """
  Primary function documentation.

  ## Parameters
  - `data` - Input data description
  - `opts` - Option descriptions

  ## Returns
  `{:ok, result}` or `{:error, reason}`

  ## Examples
      iex> NewAlgorithm.compute([1, 2, 3])
      {:ok, 6.0}
  """
  @spec compute([number()], keyword()) :: result(float())
  def compute(data, opts \\ []) do
    # Implementation with proper error handling
  end
end
```

**Requirements**:
- All functions return `{:ok, result} | {:error, reason}`
- Comprehensive typespecs on all public functions
- Property-based tests for mathematical properties
- Benchmark tests for performance validation

### Supreme Engine (`lib/prismatic_bifurcation/supreme/`)

Integration with platform:

```elixir
# ALWAYS use UnifiedEngine for platform-wide operations
alias PrismaticBifurcation.Supreme.UnifiedEngine

# Full DIL-compliant analysis
{:ok, envelope} = UnifiedEngine.analyze_dil(engine, data, context)

# Quick analysis for real-time
{:ok, envelope} = UnifiedEngine.quick_analyze_dil(engine, data, opts)

# Platform status check
status = UnifiedEngine.platform_status(engine)
```

### Decision Envelope (`lib/prismatic_bifurcation/decision_envelope.ex`)

Invariant compliance checklist:

| Invariant | How to Ensure |
|-----------|---------------|
| I1: Confidence Bounds | `confidence in 0.0..1.0` |
| I2: Uncertainty Bounds | `uncertainty in 0.0..1.0` |
| I3: Epistemic Cap | `confidence + uncertainty <= 1.0` |
| I4: Temporal Ordering | Use `DateTime.utc_now()` sequentially |
| I5: Source Provenance | Always set `source` field |
| I6: Decision Type | Use allowed atoms only |
| I7: Payload Presence | Set payload for non-trivial decisions |
| I8: Lineage Chain | Track parent_ids correctly |
| I9: Semantic Consistency | Match payload to decision_type |
| I10: Evidence Support | Add evidence for confidence > 0.8 |
| I11: Uncertainty Sourced | List uncertainty_sources |
| I12: Version Monotonicity | Increment version on updates |
| I13: Signature Valid | Use `seal(_, sign: true)` |
| I14: Immutability | Never modify after `seal/2` |

---

## Testing Requirements

### Unit Tests

Every module requires:

```elixir
defmodule PrismaticBifurcation.NewModuleTest do
  use ExUnit.Case, async: true

  describe "function_name/2" do
    test "handles valid input" do
      # Test normal cases
    end

    test "handles edge cases" do
      # Test boundaries
    end

    test "returns error for invalid input" do
      # Test error paths
    end
  end
end
```

### Property Tests

Required for all numerical modules:

```elixir
defmodule PrismaticBifurcation.Numerical.NewAlgorithmPropertyTest do
  use ExUnit.Case, async: true
  use ExUnitProperties

  property "maintains mathematical property X" do
    check all data <- list_of(float(min: -1000.0, max: 1000.0), min_length: 10) do
      {:ok, result} = NewAlgorithm.compute(data)
      assert result_satisfies_property?(result)
    end
  end

  property "is numerically stable" do
    check all data <- list_of(float(), min_length: 10),
              scale <- float(min: 0.001, max: 1000.0) do
      {:ok, r1} = NewAlgorithm.compute(data)
      scaled = Enum.map(data, &(&1 * scale))
      {:ok, r2} = NewAlgorithm.compute(scaled)
      assert_in_delta(r1, r2 / scale, 0.01)
    end
  end
end
```

### Benchmark Tests

Performance validation:

```elixir
defmodule PrismaticBifurcation.NewAlgorithmBenchmarkTest do
  use ExUnit.Case

  @tag :benchmark
  test "meets performance requirements" do
    data = generate_test_data(1000)

    {time, _result} = :timer.tc(fn ->
      NewAlgorithm.compute(data)
    end)

    # Must complete in reasonable time
    assert time < 100_000  # 100ms
  end
end
```

---

## Common Patterns

### Error Handling Pattern

```elixir
def analyze(data, opts \\ []) do
  with :ok <- validate_input(data),
       {:ok, preprocessed} <- preprocess(data, opts),
       {:ok, result} <- compute(preprocessed),
       {:ok, validated} <- validate_result(result) do
    {:ok, validated}
  else
    {:error, reason} -> {:error, reason}
  end
end
```

### Detector Implementation Pattern

```elixir
def detect(%__MODULE__{} = detector, time_series, opts \\ []) do
  with :ok <- validate_time_series(time_series),
       {:ok, preprocessed} <- preprocess(time_series, detector),
       {:ok, analysis} <- perform_analysis(preprocessed, detector),
       {:ok, classification} <- classify_result(analysis, detector) do
    confidence = compute_confidence(analysis, classification)

    result = %{
      bifurcation_type: classification.type,
      detected: classification.type != :none,
      confidence: confidence,
      evidence: build_evidence(analysis, classification)
    }

    {:ok, result}
  end
end
```

### DIL Wrapping Pattern

```elixir
def analyze_with_dil(data, context) do
  with {:ok, result} <- perform_analysis(data),
       envelope <- build_envelope(result, context),
       {:ok, validated} <- DecisionEnvelope.validate(envelope, level: :l2),
       {:ok, sealed} <- DecisionEnvelope.seal(validated) do
    {:ok, sealed}
  end
end

defp build_envelope(result, context) do
  DecisionEnvelope.new(
    decision_type: determine_type(result),
    confidence: result.confidence,
    uncertainty: calculate_uncertainty(result),
    source: "#{__MODULE__}.analyze_with_dil/2",
    payload: result,
    evidence: result.evidence,
    uncertainty_sources: identify_sources(result),
    metadata: %{context: context}
  )
end
```

---

## File Organization

### New Module Checklist

When adding a new module:

1. [ ] Create source file in appropriate directory
2. [ ] Add comprehensive `@moduledoc`
3. [ ] Add `@spec` for all public functions
4. [ ] Create unit test file
5. [ ] Create property test file (if numerical)
6. [ ] Create benchmark test file (if performance-critical)
7. [ ] Update this CLAUDE.md if needed
8. [ ] Update README.md module tables

### Directory Structure

```
lib/prismatic_bifurcation/
├── core/behaviours/     # Behaviour definitions
├── decision_envelope/   # DIL components
├── detectors/           # Bifurcation detectors
├── dil/                 # Decision Integrity Layer
├── epistemic/           # Epistemic analysis
├── infrastructure/      # Monitoring, validation
├── lean4/               # Formal verification
├── mathematical/        # Mathematical foundations
├── nabla/               # NABLA axiom enforcement
├── numerical/           # Numerical algorithms
├── prolog/              # Logic reasoning
├── supreme/             # Platform integration
└── wavelet/             # Wavelet analysis
```

---

## Debugging Tips

### Common Issues

| Issue | Solution |
|-------|----------|
| `{:error, :insufficient_data}` | Need more data points (usually 10+) |
| `{:error, :constant_time_series}` | Data has no variance |
| `{:violation, :signal_plurality, _}` | Need 2+ signals |
| `{:error, :invalid_phase}` | DIL phase mismatch |

### Debugging Commands

```elixir
# Check axiom compliance
AxiomEnforcement.enforce_all(context) |> IO.inspect(label: "Axioms")

# Validate envelope
DecisionEnvelope.violations(envelope) |> IO.inspect(label: "Violations")

# Check platform status
UnifiedEngine.platform_status(engine) |> IO.inspect(label: "Status")
```

---

## Performance Optimization

### Guidelines

1. **DFA/Hurst**: Reduce `num_windows` for speed
2. **Entropy**: Lower embedding dimension `m`
3. **RQA**: Increase threshold, lower embedding
4. **SVD**: Use `truncated_svd` for top-k only
5. **Detection**: Use `quick_analyze` for real-time

### Memory Management

```elixir
# Use Flow for large datasets
data
|> Flow.from_enumerable()
|> Flow.partition()
|> Flow.map(&process_chunk/1)
|> Flow.reduce(fn -> [] end, &aggregate/2)
|> Enum.to_list()
```

---

## Cross-References

### Related Modules in Platform

| Module | Purpose | Link |
|--------|---------|------|
| `PrismaticNabla` | Epistemic framework | [CLAUDE.md](../prismatic_nabla/CLAUDE.md) |
| `PrismaticMonteCarlo` | Probabilistic simulation | [CLAUDE.md](../prismatic_monte_carlo/CLAUDE.md) |
| `PrismaticLogicProlog` | Logic reasoning | [CLAUDE.md](../prismatic_logic_prolog/CLAUDE.md) |
| `PrismaticBlackboard` | Event coordination | [CLAUDE.md](../prismatic_blackboard/CLAUDE.md) |

### Doctrine References

| Document | Description |
|----------|-------------|
| [NM/ND Doctrine](../../.aiad/doctrine/no-mercy-no-doubts.doctrine.md) | Execution standards |
| [NABLA Doctrine](../../.aiad/doctrine/nabla-infinity.doctrine.md) | Epistemic framework |
| [Trinity Gate](../../.aiad/guides/NABLA-AIAD-INTEGRATION-GUIDE.md) | 4-layer validation |

---

## API Quick Reference

### Main Entry Points

```elixir
# Simple detection
PrismaticBifurcation.detect(detector, data, opts)

# Multi-detector
PrismaticBifurcation.Detection.multi_detect(detectors, data)

# Full platform integration
PrismaticBifurcation.Supreme.UnifiedEngine.analyze_dil(engine, data, context)

# Quick analysis
PrismaticBifurcation.Supreme.UnifiedEngine.quick_analyze_dil(engine, data, opts)
```

### Key Types

```elixir
@type detector :: struct()
@type time_series :: [number()]
@type detection_result :: %{
  bifurcation_type: atom(),
  confidence: float(),
  evidence: map()
}
@type decision_envelope :: DecisionEnvelope.t()
```

---

## Version History

| Version | Date | Changes |
|---------|------|---------|
| 2.1.0 | 2026-01-27 | Added Poincare, PeriodDoubling, comprehensive docs |
| 2.0.0 | 2026-01-25 | 7 numerical modules, 241 property tests |
| 1.0.0 | 2025-12 | Initial release |

---

**Footer Navigation**

| Previous | Up | Next |
|----------|-----|------|
| [README.md](./README.md) | [Platform CLAUDE.md](../../CLAUDE.md) | [AGENTS.md](./AGENTS.md) |

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
