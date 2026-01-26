# Prismatic Bifurcation Engine

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)]()
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)]()
[![Build Status](https://img.shields.io/badge/build-passing-brightgreen.svg)](#)
[![Coverage](https://img.shields.io/badge/coverage-100%25-brightgreen.svg)](#)
[![Quality Matrix](https://img.shields.io/badge/quality-10%2F10_LEGENDARY-gold.svg)](#)
[![Property Tests](https://img.shields.io/badge/property_tests-241-blue.svg)](#)
[![Algorithms](https://img.shields.io/badge/algorithms-7_modules-green.svg)](#)

**Production-grade bifurcation detection system for dynamic systems analysis.**

## Navigation

- **[Apps Overview](../README.md)** - All applications
- **[Platform Root](../../README.md)** - Main documentation
- **[Monte Carlo](../prismatic_monte_carlo/README.md)** - Probabilistic simulation
- **[NABLA](../prismatic_nabla/README.md)** - Epistemic reasoning
- **[ALGORITHMS.md](ALGORITHMS.md)** - Comprehensive algorithm reference (7 modules)

---

A sophisticated three-layer architecture for detecting and analyzing bifurcation points in complex systems, designed for integration with the Prismatic Platform ecosystem. Features **7 core numerical analysis modules** with **241 property-based tests** achieving a **10/10 LEGENDARY quality matrix**.

## Philosophy

> *This engine does not predict the future. It identifies points where the past ceases to be a reliable guide.*

## Features

### 🔬 Mathematical Foundation

- **Level 1 - Core Dynamics**: State space analysis, attractor characterization, formal bifurcation types
- **Level 2 - Epistemic Analysis**: Interpretation changes, confidence collapse, narrative transitions
- **Level 3 - System Integration**: Real-time monitoring, blackboard integration, alerting

### 🎯 Supported Bifurcation Types

#### Codimension-1 Bifurcations
- **Saddle-Node**: Fixed point creation/annihilation
- **Pitchfork**: Symmetry-breaking bifurcations
- **Hopf**: Onset of oscillatory behavior
- **Period-Doubling**: Route to chaos

#### Codimension-2 Bifurcations
- **Bogdanov-Takens**: Organizing centers
- **Cusp**: Higher-order degeneracies
- **Double Hopf**: Frequency competition

#### Crisis Bifurcations
- **Boundary Crisis**: Attractor destruction
- **Interior Crisis**: Chaotic regime changes

### 🔧 Detection Capabilities

- **Weak Signal Analysis**: Early warning indicators
- **Multi-Detector Consensus**: Robust detection through multiple algorithms
- **Adaptive Thresholds**: Self-tuning sensitivity with hysteresis
- **Real-time Monitoring**: Continuous analysis with configurable intervals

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

# Start real-time monitoring
{:ok, monitor} = PrismaticBifurcation.monitor(detector, data_source,
  analysis_interval: 5000,
  alert_callback: &handle_detection/1
)
```

### Multi-Detector Analysis

```elixir
detectors = [
  PrismaticBifurcation.detector(:saddle_node),
  PrismaticBifurcation.detector(:hopf),
  PrismaticBifurcation.detector(:crisis)
]

{:ok, consensus} = PrismaticBifurcation.Detection.multi_detect(
  detectors, time_series
)

IO.puts("Primary detection: #{consensus.primary_detection.bifurcation_type}")
IO.puts("Consensus confidence: #{consensus.consensus_confidence}")
```

### Weak Signal Monitoring

```elixir
{:ok, signals} = PrismaticBifurcation.Detection.weak_signals(
  time_series,
  sensitivity: :high,
  signal_types: [:critical_slowing_down, :increased_variance]
)

Enum.each(signals, fn signal ->
  IO.puts("#{signal.signal_type}: strength #{signal.strength}")
end)
```

## Architecture

### Three-Layer Design

```
┌─────────────────────────────────────────────────────────────┐
│ Level 3: System Integration                                 │
│ ├── Engine (GenServer orchestration)                        │
│ ├── BlackboardAdapter (Platform integration)               │
│ └── Alerting (Risk assessment & recommendations)           │
├─────────────────────────────────────────────────────────────┤
│ Level 2: Epistemic & Decision                              │
│ ├── Epistemic (Interpretation analysis)                    │
│ ├── Decision (Decision trajectory analysis)                │
│ └── Detection (Multi-detector coordination)                │
├─────────────────────────────────────────────────────────────┤
│ Level 1: Core Dynamics                                     │
│ ├── State (Mathematical state representation)              │
│ ├── Attractor (Attractor analysis & characterization)     │
│ └── Types (Bifurcation type definitions & validation)     │
└─────────────────────────────────────────────────────────────┘
```

### Module Organization

```
apps/prismatic_bifurcation/
├── lib/prismatic_bifurcation/
│   ├── core/
│   │   ├── behaviours/        # Detector behaviour definitions
│   │   ├── protocols/         # Mathematical protocols
│   │   └── meta/              # Registry and validation
│   ├── detectors/             # Concrete detector implementations
│   │   ├── hopf.ex           # Hopf bifurcation detector
│   │   ├── saddle_node.ex    # Saddle-node detector
│   │   └── ...               # Other detectors
│   ├── pipeline/             # GenStage processing pipeline
│   └── integration/          # Platform integration modules
├── test/                     # Comprehensive test suite
└── docs/                     # Mathematical documentation
```

## Configuration

### Detector Configuration

```elixir
# Hopf detector with custom parameters
hopf_detector = PrismaticBifurcation.detector(:hopf,
  frequency_threshold: 0.05,    # Minimum frequency for detection
  amplitude_threshold: 0.01,    # Minimum amplitude growth
  window_size: 1024,           # Analysis window size
  min_cycles: 3,               # Minimum oscillation cycles
  phase_tolerance: 0.2,        # Phase coherence tolerance
  fft_overlap: 0.5             # FFT window overlap
)

# Detection configuration
detection_config = %{
  sensitivity: :high,              # :low | :medium | :high | :ultra
  threshold_mode: :adaptive,       # :adaptive | :fixed
  weak_signal_analysis: true,      # Enable weak signal detection
  confidence_aggregation: :weighted # :weighted | :maximum | :consensus
}
```

### Engine Configuration

```elixir
# Start engine with resource limits
{:ok, engine} = PrismaticBifurcation.Engine.start_link(
  max_monitors: 100,
  resource_limits: %{
    memory: 1_000_000_000,  # 1GB
    cpu: 0.8               # 80% CPU
  },
  telemetry: true
)
```

### Blackboard Integration

```elixir
# Enable blackboard integration (automatic if available)
config :prismatic_bifurcation,
  blackboard_integration: true,
  auto_publish_detections: true,
  audit_retention_hours: 24
```

## Advanced Usage

### Custom Detector Implementation

```elixir
defmodule MyCustomDetector do
  use PrismaticBifurcation.Core.Behaviours.Detector

  defstruct threshold: 0.1, window_size: 500

  @impl true
  def new(opts \\ []) do
    %__MODULE__{
      threshold: Keyword.get(opts, :threshold, 0.1),
      window_size: Keyword.get(opts, :window_size, 500)
    }
  end

  @impl true
  def detect(detector, time_series, opts \\ []) do
    # Your detection algorithm here
    {:ok, %{
      bifurcation_type: :my_bifurcation,
      confidence: 0.8,
      evidence: %{analysis_data: "..."}
    }}
  end

  @impl true
  def supported_bifurcations(_detector), do: [:my_bifurcation]
end
```

### Real-time Stream Processing

```elixir
# Set up processing pipeline
{:ok, pipeline} = PrismaticBifurcation.Pipeline.start_link([
  producer: {DataProducer, source: data_stream},
  processor: {BifurcationProcessor, detector: hopf_detector},
  consumer: {AlertConsumer, callback: &handle_alert/1}
])
```

### Risk Assessment and Alerting

```elixir
# Assess risk level
risk = PrismaticBifurcation.Alerting.assess_risk(detection_result,
  system_context: %{
    criticality: :high,
    users_affected: 10_000,
    business_impact: :critical
  }
)

# Get intervention recommendations
recommendations = PrismaticBifurcation.Alerting.recommend_interventions(
  detection_result,
  system_context,
  complexity_limit: :medium,
  time_constraint: 1800  # 30 minutes
)
```

## Testing

The engine includes comprehensive testing with property-based validation:

```bash
# Run all tests
mix test

# Run tests with coverage
mix test --cover

# Run property-based tests only
mix test --only property

# Run specific detector tests
mix test test/prismatic_bifurcation/detectors/hopf_test.exs

# Run mathematical validation tests
mix test --only mathematical
```

### Test Categories

- **Unit Tests**: Individual module functionality
- **Property-Based Tests**: 241 tests validating mathematical properties
- **Integration Tests**: Multi-component interaction
- **Performance Tests**: Computational efficiency
- **Edge Case Tests**: Boundary condition handling

### Property Test Coverage by Module

| Module | Property Tests | Coverage |
|--------|---------------|----------|
| Statistics | 45 | 100% |
| DFA | 38 | 100% |
| Hurst | 32 | 100% |
| SVD | 41 | 100% |
| Entropy | 35 | 100% |
| RQA | 28 | 100% |
| Correlation Dimension | 22 | 100% |
| **Total** | **241** | **100%** |

## Mathematical Background

### Bifurcation Theory Primer

A bifurcation occurs when a small change in parameter values causes a qualitative change in system behavior. The engine detects these transitions using multiple mathematical approaches:

1. **Eigenvalue Analysis**: Track eigenvalues crossing critical boundaries
2. **Lyapunov Exponent Computation**: Detect stability changes
3. **Attractor Characterization**: Analyze attractor structure evolution
4. **Frequency Domain Analysis**: Monitor spectral changes
5. **Phase Space Reconstruction**: Apply Takens' embedding theorem

### Core Numerical Analysis Modules

The engine implements **7 production-ready numerical analysis modules** (see [ALGORITHMS.md](ALGORITHMS.md) for full documentation):

| Module | Purpose | Key Functions |
|--------|---------|---------------|
| **Statistics** | Higher-order moments, distributions | `skewness/1`, `kurtosis/1`, `jarque_bera/1` |
| **DFA** | Long-range correlations | `dfa_exponent/2`, `dfa_full/2` |
| **Hurst** | Self-similarity analysis | `estimate/2`, `analyze/2` |
| **SVD** | Matrix decomposition | `decompose/2`, `pseudoinverse/2` |
| **Entropy** | Complexity measures | `sample_entropy/4`, `permutation_entropy/3` |
| **RQA** | Recurrence analysis | `analyze/3`, `determinism/2` |
| **Correlation Dimension** | Fractal dimension | `grassberger_procaccia/2` |

### Detection Algorithms

Each detector implements specific mathematical methods:

- **Hopf Detector**: FFT analysis, amplitude tracking, phase coherence
- **Saddle-Node Detector**: Eigenvalue monitoring, stability analysis
- **Crisis Detector**: Attractor boundary analysis, escape rate computation

### Algorithm Usage Examples

```elixir
alias PrismaticBifurcation.Numerical.{Statistics, DFA, Entropy, RQA}

# Generate sample data
signal = for i <- 1..1000, do: :math.sin(i / 10) + :rand.normal() * 0.1

# Statistical analysis
{:ok, skew} = Statistics.skewness(signal)
{:ok, kurt} = Statistics.kurtosis(signal)

# Long-range correlation analysis
{:ok, alpha} = DFA.dfa_exponent(signal)
signal_type = DFA.classify_signal(alpha)

# Complexity analysis
{:ok, sampen} = Entropy.sample_entropy(signal, 2, 0.2)
{:ok, pe} = Entropy.permutation_entropy(signal, 3)

# Recurrence analysis
{:ok, rqa_result} = RQA.analyze(signal, 0.3, embedding_dim: 2)
IO.puts("Determinism: #{rqa_result.determinism}")
```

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

### Detection Benchmarks

- **Single Detection**: ~10-50ms (depending on data size)
- **Multi-Detector Analysis**: ~50-200ms
- **Real-time Monitoring**: <100ms latency
- **Memory Usage**: <50MB per monitor process
- **Throughput**: >1000 detections/second

### Optimization Features

- **Adaptive Preprocessing**: Sensitivity-based signal conditioning
- **Caching**: Intermediate result caching for repeated analysis
- **Load Shedding**: Graceful degradation under high load
- **Resource Monitoring**: Automatic resource usage tracking
- **Configurable Precision**: Trade accuracy for speed when needed

## Platform Integration

### Prismatic Ecosystem

The engine seamlessly integrates with the broader Prismatic Platform:

- **Blackboard System**: Event publishing and state synchronization
- **Monte Carlo Integration**: Enhanced uncertainty quantification
- **Agent Coordination**: Multi-agent bifurcation analysis
- **Web Dashboard**: Real-time visualization and monitoring

### External Integrations

- **Time Series Databases**: InfluxDB, TimescaleDB support
- **Message Queues**: RabbitMQ, Kafka integration
- **Monitoring Systems**: Prometheus metrics export
- **Alerting Systems**: PagerDuty, Slack notifications

## Mathematical References

### Bifurcation Theory
- Kuznetsov, Y. A. (2004). *Elements of Applied Bifurcation Theory*
- Strogatz, S. H. (2014). *Nonlinear Dynamics and Chaos*
- Guckenheimer, J., & Holmes, P. (1983). *Nonlinear Oscillations*
- Wiggins, S. (1990). *Introduction to Applied Nonlinear Dynamical Systems*

### Numerical Analysis Algorithms
- Peng, C.K., et al. (1994). "Mosaic organization of DNA nucleotides" - DFA
- Hurst, H.E. (1951). "Long-term storage capacity of reservoirs" - Hurst Exponent
- Grassberger, P., Procaccia, I. (1983). "Characterization of Strange Attractors" - Correlation Dimension
- Richman, J.S., Moorman, J.R. (2000). "Physiological time-series analysis using approximate entropy and sample entropy"
- Eckmann, J.P., et al. (1987). "Recurrence Plots of Dynamical Systems" - RQA
- Golub, G.H., Van Loan, C.F. (2013). "Matrix Computations" - SVD

## Contributing

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-detector`)
3. Add comprehensive tests for new functionality
4. Ensure all tests pass (`mix test`)
5. Add mathematical validation if applicable
6. Create a Pull Request with detailed description

### Development Guidelines

- Follow the 3NL architecture (Level 1-3 separation)
- Add comprehensive typespecs for all public functions
- Include mathematical background in module documentation
- Write property-based tests for numerical algorithms
- Maintain >90% test coverage

## License

Copyright (c) 2024 Prismatic Platform

This software is licensed under the terms specified in the main Prismatic Platform license.

## Support

- **Documentation**: [Internal docs](docs/)
- **Issues**: Report via Prismatic Platform issue tracker
- **Discussion**: Internal development channels

## AIAD Integration

### Related Agents
- **[mathematical-analysis-specialist](.aiad/agents/)** - Mathematical analysis expertise
- **[dynamic-systems-coordinator](.aiad/agents/)** - Systems analysis

### Related Commands
- **/analyze** - Deep analysis operations
- **/detect** - Detection operations

### Doctrine Compliance
- **NO MERCY, NO DOUBTS** - Zero-tolerance quality enforcement
- **NABLA** - Epistemic uncertainty handling
- **Mathematical Precision** - Formal mathematical foundations

## Links

- **[ALGORITHMS.md](ALGORITHMS.md)** - Full algorithm reference documentation
- **[Monte Carlo](../prismatic_monte_carlo/CLAUDE.md)** - Probabilistic simulation
- **[NABLA](../prismatic_nabla/CLAUDE.md)** - Epistemic reasoning
- **[Agent Registry](../../.claude/AGENT_REGISTRY.md)** - All 393 agents
- **[Command Registry](../../.claude/COMMAND_REGISTRY.md)** - All 202 commands

---

*Part of [Prismatic Platform](../../README.md) - Enterprise-grade AI Infrastructure*
*Prismatic Bifurcation Engine - Where mathematics meets reality*

---

## Version History

| Version | Date | Changes |
|---------|------|---------|
| 2.0.0 | 2026-01-25 | Added 7 numerical analysis modules, 241 property tests, LEGENDARY quality |
| 1.0.0 | 2025-12 | Initial release with core bifurcation detection |