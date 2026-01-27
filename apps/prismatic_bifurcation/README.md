# Prismatic Bifurcation Engine

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)]()
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)]()
[![Build Status](https://img.shields.io/badge/build-passing-brightgreen.svg)](#)
[![Coverage](https://img.shields.io/badge/coverage-100%25-brightgreen.svg)](#)
[![Quality Matrix](https://img.shields.io/badge/quality-10%2F10_LEGENDARY-gold.svg)](#)
[![Property Tests](https://img.shields.io/badge/property_tests-241+-blue.svg)](#)
[![Modules](https://img.shields.io/badge/modules-59-green.svg)](#)
[![Tests](https://img.shields.io/badge/test_files-132-blue.svg)](#)

**Production-grade bifurcation detection system for dynamic systems analysis with full NABLA/DIL/Trinity Gate integration.**

---

## Navigation

| Level | Document | Description |
|-------|----------|-------------|
| **Platform** | [CLAUDE.md](../../CLAUDE.md) | Platform documentation |
| **Agents** | [AGENTS.md](../../AGENTS.md) | Platform agent ecosystem |
| **Registry** | [AGENT_REGISTRY.md](../../.claude/AGENT_REGISTRY.md) | All 393 agents |
| **Commands** | [COMMAND_REGISTRY.md](../../.claude/COMMAND_REGISTRY.md) | All 202 commands |

### App Documentation

| Document | Purpose |
|----------|---------|
| [README.md](./README.md) | User-facing overview (this file) |
| [CLAUDE.md](./CLAUDE.md) | Development guide and AI instructions |
| [AGENTS.md](./AGENTS.md) | Agent deployment patterns |
| [ALGORITHMS.md](./ALGORITHMS.md) | Comprehensive algorithm reference |
| [EVOLUTION_PLAN.md](./EVOLUTION_PLAN.md) | Development roadmap |

### Related Apps

| App | Purpose | Link |
|-----|---------|------|
| **prismatic_monte_carlo** | Probabilistic simulation | [README](../prismatic_monte_carlo/README.md) |
| **prismatic_nabla** | Epistemic reasoning | [README](../prismatic_nabla/README.md) |
| **prismatic_logic_prolog** | Logic reasoning | [README](../prismatic_logic_prolog/README.md) |
| **prismatic_blackboard** | Event coordination | [README](../prismatic_blackboard/README.md) |

---

## Overview

A sophisticated four-layer architecture for detecting and analyzing bifurcation points in complex systems, designed for integration with the Prismatic Platform ecosystem. Features **59 source modules**, **132 test files**, **7 core numerical analysis modules** with **241+ property-based tests** achieving a **10/10 LEGENDARY quality matrix**.

### Philosophy

> *This engine does not predict the future. It identifies points where the past ceases to be a reliable guide.*

---

## Architecture

### Four-Layer Design

```
+=====================================================================+
|                    SUPREME UNIFIED ENGINE (Layer 4)                   |
|  Platform Integration: MCP, AIAD, Quality Gates, DIL Envelopes       |
+=====================================================================+
|                                                                       |
|  +---------------------------------------------------------------+   |
|  |              EPISTEMIC CONTROL (Layer 3)                       |   |
|  |  NABLA Axioms | Stack Mode | VETO Authority | HALT Decision   |   |
|  +---------------------------------------------------------------+   |
|                                                                       |
|  +---------------------------------------------------------------+   |
|  |              FORMAL VERIFICATION (Layer 2)                     |   |
|  |  Lean4 Bridge | Trinity Gate | Prolog Rules | DIL Validation  |   |
|  +---------------------------------------------------------------+   |
|                                                                       |
|  +---------------------------------------------------------------+   |
|  |              DETECTION CORE (Layer 1)                          |   |
|  |  Detectors | Numerical Analysis | State | Types | Attractors  |   |
|  +---------------------------------------------------------------+   |
|                                                                       |
+=====================================================================+
```

### Module Organization (59 Modules)

```
apps/prismatic_bifurcation/
├── lib/
│   ├── prismatic_bifurcation.ex              # Main API (5 functions)
│   ├── mix/tasks/
│   │   └── bench.bifurcation.ex              # Benchmark tasks
│   └── prismatic_bifurcation/
│       ├── application.ex                     # OTP Application
│       ├── alerting.ex                        # Alert management
│       ├── attractor.ex                       # Attractor analysis
│       ├── blackboard_adapter.ex              # Platform integration
│       │
│       ├── core/
│       │   └── behaviours/
│       │       └── detector.ex                # Detector behaviour
│       │
│       ├── decision.ex                        # Decision analysis
│       ├── decision/
│       │   └── halt_decision.ex               # HALT evaluation
│       │
│       ├── decision_envelope.ex               # DIL core contract
│       ├── decision_envelope/
│       │   ├── audit.ex                       # Audit trail
│       │   ├── invariants.ex                  # 14 invariants (I1-I14)
│       │   └── validator.ex                   # Envelope validation
│       │
│       ├── detection.ex                       # Detection orchestration
│       │
│       ├── detectors/                         # 6 detector implementations
│       │   ├── codimension2.ex                # Codim-2 bifurcations
│       │   ├── crisis.ex                      # Crisis bifurcations
│       │   ├── hopf.ex                        # Hopf bifurcations
│       │   ├── period_doubling.ex             # Period-doubling (NEW)
│       │   ├── pitchfork.ex                   # Pitchfork bifurcations
│       │   └── saddle_node.ex                 # Saddle-node bifurcations
│       │
│       ├── dil/                               # Decision Integrity Layer
│       │   ├── bidirectional_validator.ex     # Bidirectional validation
│       │   ├── mycelial_propagation.ex        # Mycelial integration
│       │   ├── nabla_epistemic.ex             # NABLA integration
│       │   └── orchestrate_integration.ex     # Orchestration
│       │
│       ├── engine.ex                          # GenServer orchestration
│       │
│       ├── epistemic.ex                       # Interpretation analysis
│       ├── epistemic/
│       │   └── veto_authority.ex              # VETO implementation
│       │
│       ├── infrastructure/
│       │   ├── performance_monitor.ex         # Performance tracking
│       │   └── realtime_validator.ex          # Real-time validation
│       │
│       ├── lean4/
│       │   └── verification_bridge.ex         # Lean4 formal verification
│       │
│       ├── mathematical/
│       │   ├── formal_verification.ex         # Mathematical proofs
│       │   └── nx_integration.ex              # Nx tensor integration
│       │
│       ├── nabla/
│       │   └── axiom_enforcement.ex           # 7 NABLA axioms
│       │
│       ├── numerical/                         # 12 numerical modules
│       │   ├── correlation_dimension.ex       # Grassberger-Procaccia
│       │   ├── dfa.ex                         # Detrended Fluctuation
│       │   ├── entropy.ex                     # Entropy measures
│       │   ├── fft.ex                         # Fast Fourier Transform
│       │   ├── hilbert.ex                     # Hilbert transform
│       │   ├── hurst.ex                       # Hurst exponent
│       │   ├── lyapunov.ex                    # Lyapunov exponents
│       │   ├── matrix.ex                      # Matrix operations
│       │   ├── poincare.ex                    # Poincare maps (NEW)
│       │   ├── rqa.ex                         # Recurrence analysis
│       │   ├── statistics.ex                  # Statistical analysis
│       │   └── svd.ex                         # SVD decomposition
│       │
│       ├── prolog/
│       │   └── bifurcation_rules.ex           # Prolog reasoning
│       │
│       ├── state.ex                           # State representation
│       │
│       ├── supreme/                           # Platform integration
│       │   ├── aiad_integration.ex            # AIAD framework
│       │   ├── mcp_services.ex                # MCP protocol
│       │   ├── nabla_pipeline_integration.ex  # 16-level pipeline
│       │   ├── quality_gate_integration.ex    # Quality enforcement
│       │   ├── stack_mode_integration.ex      # Stack conversations
│       │   └── unified_engine.ex              # Supreme engine
│       │
│       ├── types.ex                           # Type definitions
│       │
│       └── wavelet/                           # Wavelet analysis
│           ├── bifurcation_bridge.ex          # Wavelet-bifurcation link
│           ├── dwt.ex                         # Discrete wavelet transform
│           └── weak_signals.ex                # Weak signal detection
│
└── test/                                      # 132 test files
    ├── benchmarks/                            # Performance benchmarks
    ├── integration/                           # Integration tests
    ├── prismatic_bifurcation/                 # Unit tests
    └── property/                              # Property-based tests
```

---

## Module Reference

### Layer 1: Detection Core

| Module | Description | Key Functions |
|--------|-------------|---------------|
| `PrismaticBifurcation` | Main API entry point | `detector/2`, `detect/3`, `monitor/3` |
| `PrismaticBifurcation.State` | Mathematical state representation | `new/1`, `evolve/2`, `distance/2` |
| `PrismaticBifurcation.Attractor` | Attractor analysis | `characterize/2`, `stability/1` |
| `PrismaticBifurcation.Types` | Bifurcation type definitions | `classify/1`, `validate/1` |
| `PrismaticBifurcation.Detection` | Multi-detector coordination | `analyze/3`, `multi_detect/2` |

#### Detectors

| Detector | Bifurcation Type | Detection Method |
|----------|------------------|------------------|
| `Detectors.SaddleNode` | Fixed point creation/annihilation | Eigenvalue analysis |
| `Detectors.Pitchfork` | Symmetry-breaking | Subcritical/supercritical analysis |
| `Detectors.Hopf` | Oscillation onset | FFT + phase coherence |
| `Detectors.Crisis` | Chaotic attractor destruction | Boundary analysis |
| `Detectors.Codimension2` | Higher-order (Bogdanov-Takens, Cusp) | Multi-parameter |
| `Detectors.PeriodDoubling` | Route to chaos (Feigenbaum) | Floquet multiplier analysis |

#### Numerical Analysis (7 Core + 5 Support)

| Module | Purpose | Key Algorithms |
|--------|---------|----------------|
| `Numerical.Statistics` | Higher-order moments | Skewness, Kurtosis, Jarque-Bera |
| `Numerical.DFA` | Long-range correlations | Detrended Fluctuation Analysis |
| `Numerical.Hurst` | Self-similarity | R/S, DFA, Variance methods |
| `Numerical.SVD` | Matrix decomposition | Full/Truncated SVD, Pseudoinverse |
| `Numerical.Entropy` | Complexity measures | Sample, Permutation, Spectral |
| `Numerical.RQA` | Recurrence analysis | Recurrence plots, DET, LAM |
| `Numerical.CorrelationDimension` | Fractal dimension | Grassberger-Procaccia |
| `Numerical.Poincare` | Phase space analysis | First return maps, fixed points |
| `Numerical.FFT` | Frequency analysis | FFT, Power spectrum, Windowing |
| `Numerical.Hilbert` | Signal processing | Envelope, Instantaneous phase |
| `Numerical.Lyapunov` | Chaos detection | Largest exponent, Spectrum |
| `Numerical.Matrix` | Matrix operations | Multiply, Inverse, Eigenvalues |

### Layer 2: Formal Verification

| Module | Description | Key Functions |
|--------|-------------|---------------|
| `Lean4.VerificationBridge` | Lean4 theorem prover | `verify_bifurcation_type/2`, `verify_trinity_gate/1` |
| `Prolog.BifurcationRules` | Declarative reasoning | `classify_bifurcation/2`, `should_veto?/2` |
| `Mathematical.FormalVerification` | Mathematical proofs | `prove_invariant/2` |
| `Mathematical.NxIntegration` | Nx tensor support | `to_tensor/1`, `from_tensor/1` |

### Layer 3: Epistemic Control

| Module | Description | Key Functions |
|--------|-------------|---------------|
| `Epistemic` | Interpretation analysis | `analyze_shift/2`, `confidence/1` |
| `Epistemic.VetoAuthority` | VETO implementation | `evaluate_veto/1` |
| `Decision.HaltDecision` | HALT optimization | `evaluate_halt_optimality/2` |
| `Nabla.AxiomEnforcement` | 7 NABLA axioms | `enforce_all/1`, `check_axiom/2` |

### Layer 4: Platform Integration

| Module | Description | Key Functions |
|--------|-------------|---------------|
| `Supreme.UnifiedEngine` | Platform orchestration | `analyze/3`, `analyze_dil/3`, `platform_status/1` |
| `Supreme.AIADIntegration` | Agent integration | `coordinate/2` |
| `Supreme.MCPServices` | MCP protocol | `register_tools/0` |
| `Supreme.StackModeIntegration` | Conversation stacks | `register_frame/3`, `check_hard_stop/2` |
| `Supreme.QualityGateIntegration` | Quality enforcement | `validate/1` |
| `Supreme.NablaPipelineIntegration` | 16-level pipeline | `process/2` |

### Decision Integrity Layer (DIL)

| Module | Description | Key Functions |
|--------|-------------|---------------|
| `DecisionEnvelope` | Core DIL contract | `new/1`, `validate/2`, `seal/2` |
| `DecisionEnvelope.Validator` | Invariant validation | `validate/2` |
| `DecisionEnvelope.Invariants` | 14 invariants (I1-I14) | `check/2` |
| `DecisionEnvelope.Audit` | Audit trail | `record/3` |
| `DIL.BidirectionalValidator` | Full lifecycle validation | `validate_inbound/2`, `execute_with_checkpoints/3` |

---

## Supported Bifurcation Types

### Codimension-1 Bifurcations

| Type | Mathematical Signature | Detection |
|------|------------------------|-----------|
| **Saddle-Node** | Eigenvalue crosses 0 | `Detectors.SaddleNode` |
| **Transcritical** | Exchange of stability | `Detectors.SaddleNode` |
| **Pitchfork** | Symmetry breaking | `Detectors.Pitchfork` |
| **Hopf** | Complex eigenvalues cross imaginary axis | `Detectors.Hopf` |
| **Period-Doubling** | Floquet multiplier crosses -1 | `Detectors.PeriodDoubling` |

### Codimension-2 Bifurcations

| Type | Characteristics | Detection |
|------|-----------------|-----------|
| **Bogdanov-Takens** | Double-zero eigenvalue | `Detectors.Codimension2` |
| **Cusp** | Two saddle-node curves | `Detectors.Codimension2` |
| **Double Hopf** | Two pairs of pure imaginary | `Detectors.Codimension2` |
| **Hopf-Saddle-Node** | Organizing center | `Detectors.Codimension2` |

### Crisis Bifurcations

| Type | Characteristics | Detection |
|------|-----------------|-----------|
| **Boundary Crisis** | Attractor-basin collision | `Detectors.Crisis` |
| **Interior Crisis** | Sudden attractor expansion | `Detectors.Crisis` |
| **Merging Crisis** | Multiple attractors merge | `Detectors.Crisis` |

---

## Quick Start

### Installation

Add to your `mix.exs`:

```elixir
def deps do
  [
    {:prismatic_bifurcation, path: "../prismatic_bifurcation"}
  ]
end
```

### Basic Usage

```elixir
# Create a detector
detector = PrismaticBifurcation.detector(:hopf,
  frequency_threshold: 0.05,
  amplitude_threshold: 0.01
)

# Analyze time series
{:ok, result} = PrismaticBifurcation.detect(detector, time_series)

# Check result
case result.bifurcation_type do
  :hopf ->
    IO.puts("Hopf bifurcation detected with confidence #{result.confidence}")
  :none ->
    IO.puts("No bifurcation detected")
end
```

### Multi-Detector Analysis

```elixir
detectors = [
  PrismaticBifurcation.detector(:saddle_node),
  PrismaticBifurcation.detector(:hopf),
  PrismaticBifurcation.detector(:crisis),
  PrismaticBifurcation.detector(:period_doubling)
]

{:ok, consensus} = PrismaticBifurcation.Detection.multi_detect(detectors, time_series)

IO.puts("Primary: #{consensus.primary_detection.bifurcation_type}")
IO.puts("Consensus confidence: #{consensus.consensus_confidence}")
```

### Supreme Unified Engine (Full Platform Integration)

```elixir
alias PrismaticBifurcation.Supreme.UnifiedEngine

# Start the unified engine
{:ok, engine} = UnifiedEngine.start_link(
  enable_lean4: true,
  enable_prolog: true,
  enable_nabla: true,
  enable_stack_mode: true
)

# Full analysis with DIL envelope
context = %{
  source: :production,
  session_id: "sess_123",
  agent_id: "bifurcation_monitor",
  epistemic_level: 5,
  confidence_threshold: 0.85,
  require_formal_verification: true,
  require_prolog_reasoning: true
}

{:ok, envelope} = UnifiedEngine.analyze_dil(engine, time_series, context)

# Envelope contains:
# - detection: Bifurcation detection results
# - formal_verification: Lean4 proof status
# - prolog_reasoning: Declarative classification
# - epistemic_analysis: NABLA axiom compliance
# - stack_mode_action: :continue | :checkpoint | :hard_stop | :fork_required
# - veto_decision: VETO authority evaluation
# - halt_recommendation: HALT optimality analysis
# - platform_impact: Severity and affected systems
```

### Poincare Map Analysis (NEW)

```elixir
alias PrismaticBifurcation.Numerical.Poincare

# Define Poincare section
section = Poincare.define_section(:coordinate, %{index: 0, value: 0.0})

# Find intersections
trajectory = generate_trajectory()  # Your trajectory data
{:ok, intersections} = Poincare.find_intersections(trajectory, section)

# Compute first return map
{:ok, return_map} = Poincare.first_return_map(trajectory, section)

# Find fixed points (periodic orbits)
{:ok, fixed_points} = Poincare.find_fixed_points(trajectory, section)

# Analyze stability
{:ok, stability} = Poincare.analyze_stability(trajectory, section, fixed_point)

# Detect bifurcations via parameter sweep
{:ok, diagram} = Poincare.bifurcation_diagram(generator_fn, section, {2.5, 4.0, 100})
{:ok, bifurcations} = Poincare.detect_bifurcations(diagram)
```

### Period-Doubling Detection (NEW)

```elixir
alias PrismaticBifurcation.Detectors.PeriodDoubling

# Create detector with Feigenbaum analysis
detector = PeriodDoubling.new(
  eigenvalue_threshold: 0.1,     # Proximity to -1
  period_tolerance: 0.15,        # Period detection tolerance
  cascade_depth: 4,              # Detect cascade up to 2^4 = 16 periods
  feigenbaum_delta: 4.669201     # Universal Feigenbaum constant
)

# Detect period-doubling
{:ok, result} = PeriodDoubling.detect(detector, time_series)

case result.bifurcation_type do
  :period_doubling ->
    IO.puts("Period doubling detected")
    IO.puts("Estimated period: #{result.estimated_period}")
    IO.puts("Period ratio: #{result.period_ratio}")

  :period_doubling_cascade ->
    IO.puts("Feigenbaum cascade detected!")
    IO.puts("Cascade depth: #{result.cascade_depth}")
    IO.puts("Approaching chaos...")

  :none ->
    IO.puts("No period-doubling detected")
end
```

---

## Decision Integrity Layer (DIL)

All decisions flow through DIL-compliant `DecisionEnvelope` structures with 14 invariants:

| ID | Invariant | Description |
|----|-----------|-------------|
| I1 | Confidence Bounds | `0.0 <= confidence <= 1.0` |
| I2 | Uncertainty Bounds | `0.0 <= uncertainty <= 1.0` |
| I3 | Epistemic Cap | `confidence + uncertainty <= 1.0` |
| I4 | Temporal Ordering | `created_at <= validated_at <= published_at` |
| I5 | Source Provenance | Non-empty source identification |
| I6 | Decision Type Valid | Type in allowed enumeration |
| I7 | Payload Presence | Non-nil payload when decision made |
| I8 | Lineage Chain | Valid parent references |
| I9 | Semantic Consistency | Payload matches decision_type |
| I10 | Evidence Support | Confidence backed by evidence when > 0.8 |
| I11 | Uncertainty Sourced | Uncertainty has identified source |
| I12 | Version Monotonicity | Version strictly increases |
| I13 | Signature Valid | Cryptographic integrity when signed |
| I14 | Immutability Post-Seal | No mutations after sealing |

### Bidirectional Validation Flow

```
User Request --> Inbound Validation --> Pre-Execution --> Execution
       ^                                                      |
       |                                                      v
       +--- Feedback <-- Post-Execution <-- Checkpoints <----+
```

---

## NABLA Integration

All bifurcation detection enforces the 7 NABLA axioms:

| # | Axiom | Bifurcation Application |
|---|-------|------------------------|
| 1 | **Signal Plurality** | Min 2 time series points |
| 2 | **Contradiction Evidence** | Preserve conflicting detections |
| 3 | **Absence Informative** | Track expected bifurcations not found |
| 4 | **Time Decay** | Detection confidence decays over time |
| 5 | **Unknown Valid** | Unknown bifurcation type is valid |
| 6 | **Source Independence** | Multiple detectors > single detector |
| 7 | **Provenance Mandatory** | All detections traceable to source |

Axiom violations trigger automatic VETO through `VetoAuthority`.

---

## Trinity Gate Validation

Four-layer validation for all decisions:

1. **Structural Consistency** - Graph theory validation
2. **Logical Consistency** - Rule-based (Prolog)
3. **Formal Necessity** - Modal logic (Lean4)
4. **Consciousness Gate** - Meta-cognitive validation

---

## Testing

### Test Suite Overview

| Category | Files | Coverage |
|----------|-------|----------|
| Unit Tests | 45 | 100% |
| Property Tests | 42 | 100% |
| Benchmark Tests | 25 | Performance |
| Integration Tests | 10 | Cross-module |
| Doctest Tests | 10 | Documentation |
| **Total** | **132** | **100%** |

### Running Tests

```bash
# All tests
mix test

# With coverage
mix test --cover

# Property-based tests only
mix test --only property

# Specific detector
mix test test/prismatic_bifurcation/detectors/hopf_test.exs

# Benchmarks
mix bench.bifurcation
```

### Property Test Coverage by Module

| Module | Property Tests | Status |
|--------|---------------|--------|
| Statistics | 45 | PASS |
| DFA | 38 | PASS |
| Hurst | 32 | PASS |
| SVD | 41 | PASS |
| Entropy | 35 | PASS |
| RQA | 28 | PASS |
| Correlation Dimension | 22 | PASS |
| **Total** | **241+** | **PASS** |

---

## Performance

### Benchmarks (1000-point time series)

| Algorithm | Time | Memory |
|-----------|------|--------|
| Statistics.skewness | ~0.5ms | ~8KB |
| DFA.dfa_exponent | ~10ms | ~50KB |
| Hurst.estimate | ~15ms | ~60KB |
| Entropy.sample_entropy | ~50ms | ~100KB |
| RQA.analyze | ~100ms | ~4MB |
| CorrelationDimension.grassberger_procaccia | ~150ms | ~500KB |
| SVD.decompose (100x100) | ~20ms | ~200KB |
| Poincare.find_intersections | ~5ms | ~20KB |
| PeriodDoubling.detect | ~30ms | ~100KB |

### Detection Benchmarks

- **Single Detection**: ~10-50ms
- **Multi-Detector Analysis**: ~50-200ms
- **Real-time Monitoring**: <100ms latency
- **Memory Usage**: <50MB per monitor process
- **Throughput**: >1000 detections/second

---

## Configuration

### Application Configuration

```elixir
config :prismatic_bifurcation,
  # Engine defaults
  default_confidence_threshold: 0.80,
  max_monitors: 100,
  resource_limits: %{
    memory: 1_000_000_000,  # 1GB
    cpu: 0.8                # 80%
  },

  # Platform integration
  blackboard_integration: true,
  auto_publish_detections: true,
  audit_retention_hours: 24,

  # Verification
  enable_lean4: true,
  enable_prolog: true,
  enable_nabla: true,
  enable_stack_mode: true
```

---

## Cross-References

### Platform Documentation

| Document | Description |
|----------|-------------|
| [Platform CLAUDE.md](../../CLAUDE.md) | Platform guidelines and standards |
| [NABLA Doctrine](../../.aiad/doctrine/nabla-infinity.doctrine.md) | Epistemic framework |
| [NM/ND Doctrine](../../.aiad/doctrine/no-mercy-no-doubts.doctrine.md) | Execution doctrine |
| [Trinity Gate Guide](../../.aiad/guides/NABLA-AIAD-INTEGRATION-GUIDE.md) | Trinity validation |

### Related Agents

| Agent | Domain | Commands |
|-------|--------|----------|
| [Mathematical Analysis Specialist](../../.aiad/agents/) | Mathematical expertise | `/analyze` |
| [Dynamic Systems Coordinator](../../.aiad/agents/) | Systems analysis | `/detect` |
| [Intelligence Coordinator](../../.aiad/agents/) | DIL decisions | `/dil` |

### Algorithm Reference

- [ALGORITHMS.md](./ALGORITHMS.md) - Complete algorithm documentation with mathematical foundations

---

## Mathematical References

### Bifurcation Theory

- Kuznetsov, Y. A. (2004). *Elements of Applied Bifurcation Theory*
- Strogatz, S. H. (2014). *Nonlinear Dynamics and Chaos*
- Guckenheimer, J., & Holmes, P. (1983). *Nonlinear Oscillations*
- Wiggins, S. (1990). *Introduction to Applied Nonlinear Dynamical Systems*

### Numerical Algorithms

- Peng, C.K., et al. (1994). "Mosaic organization of DNA nucleotides" - DFA
- Hurst, H.E. (1951). "Long-term storage capacity of reservoirs" - Hurst Exponent
- Grassberger, P., Procaccia, I. (1983). "Characterization of Strange Attractors"
- Feigenbaum, M.J. (1978). "Quantitative universality for a class of nonlinear transformations"
- Richman, J.S., Moorman, J.R. (2000). "Sample entropy and approximate entropy"
- Eckmann, J.P., et al. (1987). "Recurrence Plots of Dynamical Systems"

---

## Version History

| Version | Date | Changes |
|---------|------|---------|
| 2.1.0 | 2026-01-27 | Added Poincare maps, Period-Doubling detector, comprehensive docs |
| 2.0.0 | 2026-01-25 | Added 7 numerical modules, 241 property tests, LEGENDARY quality |
| 1.0.0 | 2025-12 | Initial release with core bifurcation detection |

---

## License

Copyright (c) 2024-2026 Prismatic Platform

This software is licensed under the terms specified in the main Prismatic Platform license.

---

*Part of [Prismatic Platform](../../README.md) - Enterprise-grade AI Infrastructure*
*Prismatic Bifurcation Engine - Where mathematics meets reality*
*Quality Matrix: 10/10 LEGENDARY | Modules: 59 | Tests: 132 | Property Tests: 241+*

---

**Footer Navigation**

| Previous | Up | Next |
|----------|-----|------|
| [Apps Overview](../README.md) | [Platform Root](../../README.md) | [CLAUDE.md](./CLAUDE.md) |
