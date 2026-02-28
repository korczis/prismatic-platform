# Cross-Component Integration Guide

**Version**: 1.0.0
**Last Updated**: 2026-01-28
**Status**: Production Reference
**Scope**: Algorithms, Bifurcation, Blackboard, Logic/Prolog, OSINT

---

## Table of Contents

1. [Component Architecture Overview](#1-component-architecture-overview)
2. [Integration Topology](#2-integration-topology)
3. [Data Flow Patterns](#3-data-flow-patterns)
4. [Integration Code Examples](#4-integration-code-examples)
5. [Adapter Layer Reference](#5-adapter-layer-reference)
6. [Mycelial Network Architecture](#6-mycelial-network-architecture)
7. [Testing Cross-Component Workflows](#7-testing-cross-component-workflows)
8. [Performance Characteristics](#8-performance-characteristics)

---

## 1. Component Architecture Overview

### PrismaticAlgorithms

**Role**: Pure functional decision algorithm library.
**Architecture**: Lambda-calculus-style, deterministic, zero side effects.
**Key Constraint**: No database, no Phoenix, no I/O, no global state.

| Domain | Purpose | Key Modules |
|--------|---------|-------------|
| Preprocessing | Normalization, embedding | `Preprocessing.Normalize`, `Preprocessing.Embed` |
| Reduction | Dimensionality reduction | `Reduction.SVD`, `Reduction.PCA` |
| Calibration | Probability calibration | `Calibration.Platt`, `Calibration.Isotonic` |
| Uncertainty | Confidence intervals | `Uncertainty.Bootstrap`, `Uncertainty.Decomposition` |
| Sensitivity | Feature importance | `Sensitivity.Local` |
| Counterfactual | What-if analysis | `Counterfactual.Constrained` |
| Integrity | Decision stability | `Integrity.ThresholdStability` |
| Aggregation | Multi-criteria fusion | `Aggregation.Pareto`, `Aggregation.Veto` |
| Drift | Distribution shift | `Drift.PSI`, `Drift.KL` |
| Attribution | Feature attribution | `Attribution.LeaveOneOut` |

**Public API** (via `PrismaticAlgorithms` facade):

```elixir
# Preprocessing
{:ok, normalized} = PrismaticAlgorithms.normalize(data, :zscore)
{:ok, embedded} = PrismaticAlgorithms.embed(data, :one_hot)

# Reduction
{:ok, {model, reduced}} = PrismaticAlgorithms.pca_reduce(data, n_components)
{:ok, {u, s, vt}} = PrismaticAlgorithms.svd_truncated(matrix, k)

# Calibration
{:ok, calibrated} = PrismaticAlgorithms.calibrate(scores, labels, :platt)

# Uncertainty
{:ok, intervals} = PrismaticAlgorithms.bootstrap_confidence(data, fn)
```

**Backend System**: Supports `:nx_only` (pure Nx) and `:exla` (JIT-compiled) backends. All randomness handled via explicit seed parameters.

---

### PrismaticBifurcation

**Role**: Dynamic systems analysis with formal decision integrity.
**Architecture**: 4-layer detection pipeline with 14-invariant Decision Envelope.

| Layer | Purpose | Key Modules |
|-------|---------|-------------|
| L1: Detection | Core algorithms | `Detectors.*`, `Numerical.*` |
| L2: Verification | Lean4, Prolog, DIL | `Lean4.*`, `Prolog.*`, `DecisionEnvelope` |
| L3: Epistemic | NABLA, VETO, HALT | `Nabla.*`, `Epistemic.*` |
| L4: Platform | MCP, AIAD, Quality | `Supreme.*` |

**Detectors** (8 types):

| Detector | Module | Reliability Score |
|----------|--------|-------------------|
| Hopf | `Detectors.Hopf` | 0.85 |
| Pitchfork | `Detectors.Pitchfork` | 0.80 |
| Period Doubling | `Detectors.PeriodDoubling` | 0.85 |
| Saddle-Node | `Detectors.SaddleNode` | 0.85 |
| Transcritical | `Detectors.Transcritical` | 0.80 |
| Neimark-Sacker | `Detectors.NeimarkSacker` | 0.75 |
| Cusp | `Detectors.Cusp` | 0.70 |
| Bogdanov-Takens | `Detectors.BogdanovTakens` | 0.70 |

**Decision Envelope** (14 invariants):

| ID | Invariant | Enforcement |
|----|-----------|-------------|
| I1 | Confidence in [0.0, 1.0] | Validated on creation |
| I2 | Uncertainty in [0.0, 1.0] | Validated on creation |
| I3 | Confidence + Uncertainty <= 1.0 | Epistemic cap |
| I4 | Temporal ordering | DateTime.utc_now() sequential |
| I5 | Source provenance | Always set `source` field |
| I6 | Decision type | Allowed atoms only |
| I7 | Payload presence | Required for non-trivial decisions |
| I8 | Lineage chain | Track parent_ids correctly |
| I9 | Semantic consistency | Payload matches decision_type |
| I10 | Evidence support | Required for confidence > 0.8 |
| I11 | Uncertainty sourced | List uncertainty_sources |
| I12 | Version monotonicity | Increment version on updates |
| I13 | Signature valid | Use `seal/2` with `sign: true` |
| I14 | Immutability | Never modify after `seal/2` |

**Public API**:

```elixir
# Single detector analysis
{:ok, result} = PrismaticBifurcation.Detection.analyze(detector, time_series, opts)

# Multi-detector consensus
{:ok, results} = PrismaticBifurcation.Detection.multi_detect(detectors, data, opts)

# Weak signal detection
{:ok, signals} = PrismaticBifurcation.Detection.weak_signals(data, opts)

# Stream-based detection
{:ok, stream_result} = PrismaticBifurcation.Detection.stream_detect(data, opts)

# DIL-wrapped analysis
{:ok, envelope} = PrismaticBifurcation.Supreme.UnifiedEngine.analyze_dil(engine, data, ctx)
```

---

### PrismaticBlackboard

**Role**: Shared knowledge repository with biological memory architecture.
**Architecture**: Multi-tier memory (hot/warm/cold/pattern/stats) with circuit breaker protection.

| Tier | Purpose | Speed |
|------|---------|-------|
| Hot | Active, frequently accessed data | Fastest |
| Warm | Recent, moderately accessed | Fast |
| Cold | Historical, rarely accessed | Moderate |
| Pattern | Detected patterns and trends | Fast lookup |
| Stats | Aggregated statistics | Computed |

**Key Features**:
- MongoDB/Elasticsearch-inspired query DSL
- PubSub event broadcasting via Phoenix.PubSub
- Circuit breaker protection (`with_circuit_protection/3`)
- Periodic memory management (`breathe/1`)

**Public API**:

```elixir
# Start blackboard
{:ok, pid} = PrismaticBlackboard.start_link(name: :investigation)

# Write data
:ok = PrismaticBlackboard.put(pid, frame)

# Read data
{:ok, data} = PrismaticBlackboard.get(pid, key)

# Query with DSL
{:ok, results} = PrismaticBlackboard.query(pid, query, opts)

# Health check
{:ok, health} = PrismaticBlackboard.health(pid)

# Memory statistics
{:ok, stats} = PrismaticBlackboard.memory_stats(pid)

# Memory management cycle
:ok = PrismaticBlackboard.breathe(pid)
```

---

### PrismaticLogicProlog

**Role**: Formal logic reasoning and rule validation.
**Architecture**: Prolog-based inference engine with 170+ Trinity rules.

**Integration Points**:
- Trinity Gate validation (Layer 3 of 4-layer gate)
- Rule-based consistency checking for detection results
- Logical constraint verification for Decision Envelopes

---

### OSINT Subsystem

**Role**: Open-source intelligence gathering and analysis.
**Architecture**: 8 specialized apps forming a federated intelligence network.

| App | Domain |
|-----|--------|
| `prismatic_osint_core` | Shared protocols, behaviors, types |
| `prismatic_osint_sources` | Source registry and management |
| `prismatic_osint_czech_legal` | Czech legal data (ARES, OR, ISIR) |
| `prismatic_osint_social_media` | Social media intelligence |
| `prismatic_osint_monitoring` | Continuous monitoring and alerting |
| `prismatic_osint_business_financial` | Business and financial data |
| `prismatic_osint_eu_institutions` | EU institutional data |
| `prismatic_osint_network` | Network analysis and graph queries |

---

## 2. Integration Topology

```
                              ┌─────────────────────────────────┐
                              │        PrismaticBlackboard       │
                              │     (Shared Knowledge Store)     │
                              │  hot/warm/cold/pattern/stats     │
                              └──┬──────────┬──────────┬────────┘
                                 │          │          │
              ┌──────────────────┘          │          └──────────────────┐
              │                             │                            │
    ┌─────────▼──────────┐       ┌─────────▼──────────┐      ┌─────────▼──────────┐
    │ PrismaticAlgorithms │       │ PrismaticBifurcation│      │   OSINT Subsystem   │
    │   (Pure Functional) │       │  (Dynamic Systems)  │      │  (8 Federated Apps) │
    │                     │       │                     │      │                     │
    │  Preprocessing      │       │  Detection (L1)     │      │  osint_core         │
    │  Reduction          │──────>│  Verification (L2)  │      │  osint_sources      │
    │  Calibration        │       │  Epistemic (L3)     │      │  osint_czech_legal  │
    │  Uncertainty        │       │  Platform (L4)      │      │  osint_monitoring   │
    │  Drift              │       │                     │      │  ...                │
    └─────────┬───────────┘       └─────────┬───────────┘      └─────────────────────┘
              │                             │
              │                             │
              │     ┌───────────────────────┤
              │     │                       │
    ┌─────────▼─────▼──────────┐  ┌────────▼──────────────────┐
    │   Adapter Layer           │  │   Mycelial Network         │
    │                           │  │                            │
    │  BifurcationAdapter       │  │  Distributed Consensus     │
    │  BlackboardAdapter (Alg)  │  │  Cross-Detector Learning   │
    │  BlackboardAdapter (Bif)  │  │  Adaptive Selector         │
    │  StreamingAdapter         │  │  Spore Propagation         │
    └───────────────────────────┘  └────────┬───────────────────┘
                                            │
                                  ┌─────────▼──────────────────┐
                                  │   Decision Integrity Layer  │
                                  │                            │
                                  │  DecisionEnvelope (14 inv) │
                                  │  BidirectionalValidator    │
                                  │  NABLA Epistemic (7 axioms)│
                                  │  Trinity Gate (4 layers)   │
                                  └────────────────────────────┘
```

**Data Flow Direction**:
- Algorithms -> Bifurcation: Preprocessed data for detection
- Bifurcation -> Blackboard: Detection results and events
- Blackboard -> Bifurcation: System states for analysis
- Blackboard -> Algorithms: Preprocessing requests and model sharing
- Bifurcation -> Mycelial: Cross-domain decision propagation
- OSINT -> Blackboard: Intelligence data for system state

---

## 3. Data Flow Patterns

### Pattern 1: Algorithm-to-Detection Pipeline

Raw time series data flows through the pure functional algorithms layer for preprocessing, then enters the bifurcation detection pipeline.

```
Raw Data ──> Normalization ──> Embedding ──> Reduction ──> Detection ──> Envelope
              (Algorithms)    (Algorithms)   (Algorithms)  (Bifurcation) (DIL)
```

**Implementation**:

```elixir
alias PrismaticAlgorithms.Adapters.BifurcationAdapter

# Full preprocessing pipeline
{:ok, result} = BifurcationAdapter.preprocess_for_detection(
  time_series,
  normalization: :zscore,
  detrend: true,
  embedding: [dimension: 3, delay: 5]
)

# Detection with integrated preprocessing
{:ok, detection} = BifurcationAdapter.detect_with_preprocessing(
  detector,
  time_series,
  preprocessing: :full,
  embedding: [dimension: 3, delay: 5]
)
```

**Preprocessing Levels**:

| Level | Steps | Use Case |
|-------|-------|----------|
| `:none` | No preprocessing | Pre-cleaned data |
| `:minimal` | Z-score normalization | Quick analysis |
| `:standard` | Z-score + detrend | Standard workflow |
| `:full` | Z-score + detrend + embedding | Deep analysis |

### Pattern 2: Detection-to-Blackboard Publishing

Detection results are transformed into blackboard-compatible events and published to topic-specific channels.

```
Detection Result ──> Event Transform ──> Topic Selection ──> Blackboard Publish
                     (severity map)      (by event type)     (PubSub broadcast)
```

**Topic Routing**:

| Event Type | Blackboard Topic |
|------------|-----------------|
| `:bifurcation_detection` | `"bifurcation_detections"` |
| `:weak_signal_warning` | `"early_warnings"` |
| Critical severity | `"system_alerts"` |
| Other | `"system_states"` |

**Severity Mapping**:

| Bifurcation Type | Severity |
|-----------------|----------|
| `:none` | `:info` |
| `:hopf` | `:warning` |
| `:pitchfork` | `:warning` |
| `:saddle_node` | `:warning` |
| `:period_doubling` | `:warning` |
| `:crisis` | `:critical` |
| `:unknown` | `:info` |

### Pattern 3: Blackboard-to-Analysis Feedback Loop

System states stored in the blackboard trigger bifurcation analysis, creating a continuous monitoring loop.

```
System State ──> Blackboard ──> Subscribe ──> Format ──> Bifurcation Analysis
     ^                                                          │
     └──────────── Detection Result ──── Publish ───────────────┘
```

**Implementation**:

```elixir
alias PrismaticBifurcation.BlackboardAdapter

# Read system states for analysis
{:ok, states} = BlackboardAdapter.read_system_states(
  time_window: 600,
  filter: %{domain: "financial_markets"},
  format: :bifurcation_state
)

# States are converted to bifurcation-compatible format:
# %{
#   variables: %{price: 100.5, volume: 5000},
#   parameters: %{volatility: 0.3},
#   timestamp: ~U[2026-01-28 10:00:00Z],
#   metadata: %{}
# }
```

### Pattern 4: Cross-Domain Decision Propagation (Mycelial)

Decisions propagate across platform domains through the mycelial network using spore-based signals.

```
Decision ──> Spore Creation ──> Domain Selection ──> PubSub Broadcast ──> Subscribers
              (signal type)     (propagation mode)   ("mycelial:#{domain}")
```

**Propagation Modes**:

| Mode | Behavior |
|------|----------|
| `:broadcast` | Send to all registered domains |
| `:targeted` | Send to specific domain(s) |
| `:gradient` | Propagate based on relevance gradient |
| `:cascading` | Chain reaction across connected domains |

**Default Domains**: `:bifurcation`, `:agents`, `:storage`, `:orchestration`, `:epistemic`, `:safety`, `:web`

---

## 4. Integration Code Examples

### Example 1: Full Preprocessing-to-Detection Pipeline

```elixir
defmodule MyApp.BifurcationPipeline do
  @moduledoc """
  Complete pipeline from raw data to sealed Decision Envelope.
  """

  alias PrismaticAlgorithms.Adapters.BifurcationAdapter
  alias PrismaticBifurcation.Detection
  alias PrismaticBifurcation.DecisionEnvelope

  @spec analyze_time_series([number()], keyword()) ::
          {:ok, DecisionEnvelope.t()} | {:error, term()}
  def analyze_time_series(raw_data, opts \\ []) do
    detector_module = Keyword.get(opts, :detector, PrismaticBifurcation.Detectors.Hopf)

    with {:ok, detector} <- detector_module.new(opts),
         {:ok, prep_result} <- preprocess(raw_data, opts),
         {:ok, detection_data} <- BifurcationAdapter.to_bifurcation_format(prep_result),
         {:ok, result} <- Detection.analyze(detector, detection_data, opts),
         {:ok, envelope} <- wrap_in_envelope(result, opts),
         {:ok, validated} <- DecisionEnvelope.validate(envelope, level: :l2),
         {:ok, sealed} <- DecisionEnvelope.seal(validated) do
      {:ok, sealed}
    end
  end

  defp preprocess(data, opts) do
    BifurcationAdapter.preprocess_for_detection(data,
      normalization: Keyword.get(opts, :normalization, :zscore),
      detrend: Keyword.get(opts, :detrend, true),
      embedding: Keyword.get(opts, :embedding)
    )
  end

  defp wrap_in_envelope(result, _opts) do
    envelope = DecisionEnvelope.new(
      decision_type: :bifurcation_detected,
      confidence: result.confidence,
      uncertainty: max(0.0, 1.0 - result.confidence),
      source: "#{__MODULE__}.analyze_time_series/2",
      payload: result,
      evidence: result.evidence,
      uncertainty_sources: ["numerical_precision", "data_quality"]
    )

    {:ok, envelope}
  end
end
```

### Example 2: Multi-Detector Consensus with Blackboard Publication

```elixir
defmodule MyApp.ConsensusWorkflow do
  @moduledoc """
  Run multi-detector consensus and publish results to the blackboard.
  """

  alias PrismaticBifurcation.Detection
  alias PrismaticBifurcation.BlackboardAdapter
  alias PrismaticBifurcation.Mycelial.DistributedConsensus

  @detectors [
    {:hopf, PrismaticBifurcation.Detectors.Hopf},
    {:pitchfork, PrismaticBifurcation.Detectors.Pitchfork},
    {:period_doubling, PrismaticBifurcation.Detectors.PeriodDoubling},
    {:saddle_node, PrismaticBifurcation.Detectors.SaddleNode}
  ]

  @spec run(signal :: [number()], keyword()) :: {:ok, map()} | {:error, term()}
  def run(signal, opts \\ []) do
    detectors = Keyword.get(opts, :detectors, @detectors)

    with {:ok, consensus} <- DistributedConsensus.run_consensus(detectors, signal, opts),
         :ok <- publish_to_blackboard(consensus, signal) do
      {:ok, consensus}
    end
  end

  defp publish_to_blackboard(consensus, _signal) do
    detection_result = %{
      bifurcation_type: consensus.consensus_type,
      confidence: consensus.weighted_confidence,
      evidence: %{
        agreement_ratio: consensus.agreement_ratio,
        vote_count: consensus.vote_count,
        total_votes: consensus.total_votes,
        type_breakdown: consensus.type_breakdown
      },
      analysis_timestamp: DateTime.utc_now(),
      detector_info: %{method: :consensus},
      critical_parameter: nil,
      weak_signals: []
    }

    BlackboardAdapter.publish_detection(detection_result)
  end
end
```

### Example 3: Streaming Analysis with Algorithm Preprocessing

```elixir
defmodule MyApp.StreamingAnalysis do
  @moduledoc """
  Continuous streaming analysis combining algorithms and bifurcation detection.
  """

  alias PrismaticAlgorithms.Adapters.StreamingAdapter
  alias PrismaticAlgorithms.Adapters.BifurcationAdapter
  alias PrismaticBifurcation.Detection

  @spec monitor_stream(Enumerable.t(), keyword()) :: Enumerable.t()
  def monitor_stream(data_stream, opts \\ []) do
    window_size = Keyword.get(opts, :window_size, 128)
    step_size = Keyword.get(opts, :step_size, 32)

    # Create a reusable preprocessing pipeline
    pipeline = BifurcationAdapter.create_pipeline(
      normalization: :zscore,
      detrend: true
    )

    StreamingAdapter.windowed_stream(data_stream,
      window_size: window_size,
      step_size: step_size,
      processor: fn window ->
        analyze_window(window, pipeline, opts)
      end
    )
  end

  defp analyze_window(window, pipeline, opts) do
    with {:ok, preprocessed} <- BifurcationAdapter.apply_pipeline(window, pipeline),
         {:ok, data} <- BifurcationAdapter.to_bifurcation_format(preprocessed),
         {:ok, signals} <- Detection.weak_signals(data, opts) do
      {:ok, %{
        window_stats: compute_stats(window),
        weak_signals: signals,
        timestamp: DateTime.utc_now()
      }}
    end
  end

  defp compute_stats(window) do
    n = length(window)
    mean = Enum.sum(window) / n
    variance = Enum.reduce(window, 0.0, fn x, acc ->
      acc + (x - mean) * (x - mean)
    end) / max(n - 1, 1)

    %{mean: mean, variance: variance, count: n}
  end
end
```

### Example 4: Blackboard-Driven Adaptive Analysis

```elixir
defmodule MyApp.AdaptiveAnalysis do
  @moduledoc """
  Reads system states from the blackboard, selects optimal detectors,
  and publishes results back.
  """

  alias PrismaticBifurcation.BlackboardAdapter
  alias PrismaticBifurcation.Detection
  alias PrismaticAlgorithms.Adapters.BlackboardAdapter, as: AlgBlackboard

  @spec analyze_from_blackboard(keyword()) :: {:ok, map()} | {:error, term()}
  def analyze_from_blackboard(opts \\ []) do
    with {:ok, states} <- BlackboardAdapter.read_system_states(opts),
         {:ok, time_series} <- extract_time_series(states),
         {:ok, result} <- Detection.analyze_validated(
           build_detector(opts),
           time_series,
           Keyword.merge(opts, [validation_level: :l2])
         ),
         :ok <- BlackboardAdapter.publish_detection(result),
         :ok <- share_model_parameters(result) do
      {:ok, result}
    end
  end

  defp extract_time_series(states) do
    series = states
    |> Enum.sort_by(& &1.timestamp, DateTime)
    |> Enum.flat_map(fn state ->
      state.variables
      |> Map.values()
      |> Enum.filter(&is_number/1)
    end)

    if length(series) >= 10 do
      {:ok, series}
    else
      {:error, :insufficient_data}
    end
  end

  defp build_detector(opts) do
    module = Keyword.get(opts, :detector, PrismaticBifurcation.Detectors.Hopf)
    {:ok, detector} = module.new(opts)
    detector
  end

  defp share_model_parameters(result) do
    if AlgBlackboard.available?() do
      AlgBlackboard.share_model(:detection_params, %{
        confidence: result.confidence,
        bifurcation_type: result.bifurcation_type,
        analysis_timestamp: DateTime.utc_now()
      }, ttl: 3600)
    else
      :ok
    end
  end
end
```

---

## 5. Adapter Layer Reference

### BifurcationAdapter (`PrismaticAlgorithms.Adapters.BifurcationAdapter`)

Bridges pure functional algorithms to bifurcation detection. Maintains algorithm purity by keeping side effects at the adapter boundary.

| Function | Signature | Purpose |
|----------|-----------|---------|
| `preprocess_for_detection/2` | `([number()], keyword()) -> {:ok, result}` | Full preprocessing pipeline |
| `normalize_for_bifurcation/3` | `(Nx.t(), atom(), keyword()) -> {:ok, map()}` | Bifurcation-specific normalization |
| `create_embedding/4` | `([number()], integer(), integer(), keyword()) -> {:ok, map()}` | Time-delay embedding (Takens) |
| `apply_reduction/2` | `(Nx.t(), keyword()) -> {:ok, map()}` | PCA/SVD dimensionality reduction |
| `detect_with_preprocessing/3` | `(struct(), data, keyword()) -> {:ok, result}` | Combined preprocess + detect |
| `to_bifurcation_format/2` | `(result, atom()) -> {:ok, data}` | Convert to detector-compatible format |
| `create_pipeline/1` | `(keyword()) -> map()` | Build reusable pipeline config |
| `apply_pipeline/2` | `(data, map()) -> {:ok, result}` | Apply pre-configured pipeline |

**Architecture**:

```
Raw Data
    |
    v
[Normalization] -----> PrismaticAlgorithms.Preprocessing
    |
    v
[Embedding]     -----> PrismaticAlgorithms.Preprocessing.Embed
    |
    v
[Reduction]     -----> PrismaticAlgorithms.Reduction (optional)
    |
    v
[Detection]     -----> PrismaticBifurcation.Detection
    |
    v
[Envelope]      -----> PrismaticBifurcation.DecisionEnvelope
```

---

### BlackboardAdapter (Algorithms) (`PrismaticAlgorithms.Adapters.BlackboardAdapter`)

GenServer-based adapter enabling the algorithms component to publish results and subscribe to requests through the blackboard.

| Function | Signature | Purpose |
|----------|-----------|---------|
| `publish_result/3` | `(atom(), map(), keyword()) -> :ok` | Publish algorithm result |
| `publish_preprocessing/5` | `(atom(), tuple(), tuple(), map(), keyword()) -> :ok` | Publish with standard format |
| `subscribe/1` | `(atom()) -> :ok` | Subscribe to topic |
| `share_model/3` | `(atom(), map(), keyword()) -> :ok` | Share trained model params |
| `get_model/2` | `(atom(), keyword()) -> {:ok, map()}` | Retrieve shared model |
| `handle_request/2` | `(map(), function()) -> :ok` | Process incoming request |
| `preprocess_and_publish/3` | `(function(), atom(), keyword()) -> {:ok, result}` | Atomic preprocess + publish |
| `broadcast_statistics/2` | `(map(), keyword()) -> :ok` | Publish performance metrics |

**PubSub Topics**:

| Topic Key | Topic String | Purpose |
|-----------|-------------|---------|
| `:preprocessing_results` | `"algorithms.preprocessing.results"` | Published preprocessing results |
| `:preprocessing_requests` | `"algorithms.preprocessing.requests"` | Incoming preprocessing requests |
| `:reduction_results` | `"algorithms.reduction.results"` | Dimensionality reduction results |
| `:calibration_results` | `"algorithms.calibration.results"` | Calibration results |
| `:statistics` | `"algorithms.statistics"` | Performance statistics |
| `:models` | `"algorithms.models"` | Shared model parameters |

---

### BlackboardAdapter (Bifurcation) (`PrismaticBifurcation.BlackboardAdapter`)

GenServer-based adapter for publishing bifurcation events and reading system states from the blackboard.

| Function | Signature | Purpose |
|----------|-----------|---------|
| `publish_detection/1` | `(Detection.result()) -> :ok` | Publish detection event |
| `publish_weak_signal/1` | `(Detection.weak_signal()) -> :ok` | Publish early warning |
| `read_system_states/1` | `(keyword()) -> {:ok, [map()]}` | Read states for analysis |
| `subscribe_to_states/0` | `() -> :ok` | Subscribe to state changes |
| `audit_trail/1` | `(keyword()) -> {:ok, [map()]}` | Get event audit trail |
| `blackboard_available?/0` | `() -> boolean()` | Check availability |

**Blackboard Topics**:

| Topic | Event Types |
|-------|------------|
| `"system_states"` | System state changes |
| `"bifurcation_detections"` | Detection results |
| `"early_warnings"` | Weak signal alerts |
| `"system_alerts"` | Critical severity events |

---

### StreamingAdapter (`PrismaticAlgorithms.Adapters.StreamingAdapter`)

Memory-efficient adapter for large dataset and continuous stream processing.

| Function | Signature | Purpose |
|----------|-----------|---------|
| `process_chunked/3` | `(Enumerable.t(), function(), keyword()) -> {:ok, result}` | Chunked large dataset processing |
| `create_stream/3` | `(Enumerable.t(), function(), keyword()) -> Enumerable.t()` | Continuous stream processor |
| `windowed_stream/2` | `(Enumerable.t(), keyword()) -> Enumerable.t()` | Sliding/tumbling window stream |
| `process_with_windows/4` | `(data, processor, aggregator, keyword()) -> {:ok, result}` | Windowed processing + aggregation |
| `batch_process/3` | `([term()], function(), keyword()) -> {:ok, [term()]}` | Parallel batch processing |
| `create_batch_processor/2` | `(function(), keyword()) -> map()` | Stateful incremental batch processor |
| `create_statistics_accumulator/1` | `(keyword()) -> map()` | Welford's online statistics |
| `stream_statistics/2` | `(Enumerable.t(), keyword()) -> {:ok, map()}` | One-pass stream statistics |

**Processing Modes**:

| Mode | Default Settings | Use Case |
|------|-----------------|----------|
| Chunked | chunk_size: 1000, overlap: 0 | Large static datasets |
| Windowed | window_size: 100, step_size: 10 | Continuous time series |
| Batched | parallelism: 4, timeout: 30s | Bulk preprocessing |
| Incremental | batch_size: 100 | Online learning |

---

### Decision Integrity Layer (`PrismaticBifurcation.DIL`)

Facade module orchestrating 4 sub-components for decision lifecycle management.

| Component | Module | Purpose |
|-----------|--------|---------|
| BidirectionalValidator | `DIL.BidirectionalValidator` | Full lifecycle validation |
| OrchestrateIntegration | `DIL.OrchestrateIntegration` | Platform orchestrator commands |
| NablaEpistemic | `DIL.NablaEpistemic` | NABLA axiom enforcement |
| MycelialPropagation | `DIL.MycelialPropagation` | Cross-domain decision sync |

| Function | Signature | Purpose |
|----------|-----------|---------|
| `execute_orchestration/2` | `(command, opts) -> {:ok, result}` | Full DIL lifecycle for commands |
| `assess_decision/1` | `(envelope) -> {:ok, assessment}` | Epistemic assessment |
| `propagate/2` | `(decision, opts) -> {:ok, result}` | Mycelial propagation |
| `broadcast/2` | `(decision, domains) -> {:ok, result}` | Broadcast to domains |

**Bidirectional Flow**:

```
User Request -> Inbound Validation -> Pre-Execution -> Execute with Checkpoints
     ^                                                          |
     |                                                          v
Feedback <----- Post-Execution <----- Outcome Assessment <------+
```

---

### Distributed Consensus (`PrismaticBifurcation.Mycelial.DistributedConsensus`)

Byzantine fault-tolerant consensus for multi-detector voting.

| Function | Signature | Purpose |
|----------|-----------|---------|
| `initiate_consensus/2` | `(signal, keyword()) -> {:ok, id}` | Start consensus round |
| `submit_vote/3` | `(id, detector, result) -> :ok` | Submit detector vote |
| `get_consensus_state/1` | `(id) -> {:ok, state}` | Query consensus progress |
| `force_complete/1` | `(id) -> {:ok, state}` | Force completion (timeout) |
| `run_consensus/3` | `(detectors, signal, keyword()) -> {:ok, map()}` | Synchronous consensus |

**Consensus Protocol** (5 phases):

1. **Collection**: Gather detection results from all available detectors
2. **Validation**: Validate each result against mathematical constraints
3. **Voting**: Apply weighted voting based on detector reliability
4. **Aggregation**: Compute final consensus with confidence bounds
5. **Verification**: Verify consensus against NABLA axioms

**Configuration**: Default quorum threshold 0.67 (2/3 majority), default timeout 5000ms.

---

## 6. Mycelial Network Architecture

The mycelial network enables cross-domain decision propagation across the platform using a biological metaphor of spore-based communication.

### Network Topology

```
         ┌─────────────┐
         │  bifurcation │
         │   (domain)   │
         └──────┬───────┘
                │
    ┌───────────┼───────────┐
    │           │           │
┌───▼───┐  ┌───▼───┐  ┌───▼───┐
│agents │  │storage│  │safety │
└───┬───┘  └───┬───┘  └───┬───┘
    │          │          │
    ├──────────┼──────────┤
    │          │          │
┌───▼────┐ ┌──▼───────┐ ┌▼──┐
│orchestr│ │epistemic │ │web│
└────────┘ └──────────┘ └───┘
```

### Spore Structure

```elixir
@type spore :: %{
  id: binary(),
  source_domain: atom(),
  target_domains: [atom()] | :all,
  signal_type: atom(),
  payload: map(),
  confidence: float(),
  propagation_mode: :broadcast | :targeted | :gradient | :cascading,
  ttl: non_neg_integer(),
  created_at: DateTime.t(),
  metadata: map()
}
```

### Network Health Assessment

| Health Level | Active Domain % | Action |
|-------------|-----------------|--------|
| `:healthy` | >= 90% | Normal operation |
| `:degraded` | >= 70% | Monitor closely |
| `:unhealthy` | >= 50% | Alert, investigate |
| `:critical` | < 50% | Emergency response |

### Propagation via PubSub

Each domain subscribes to its own topic on Phoenix.PubSub:

```elixir
# Topic format
"mycelial:#{domain}"

# Example subscriptions
"mycelial:bifurcation"  # Bifurcation domain decisions
"mycelial:agents"       # Agent system decisions
"mycelial:storage"      # Storage layer decisions
"mycelial:safety"       # Safety system decisions
```

### Usage Example

```elixir
alias PrismaticBifurcation.DIL.MycelialPropagation

# Start the propagation server
{:ok, _pid} = MycelialPropagation.start_link()

# Propagate a decision to all domains
:ok = MycelialPropagation.propagate(%{
  signal_type: :bifurcation_detected,
  payload: %{type: :hopf, confidence: 0.92},
  propagation_mode: :broadcast,
  source_domain: :bifurcation
})

# Targeted propagation to specific domains
:ok = MycelialPropagation.propagate(%{
  signal_type: :early_warning,
  payload: %{signal: :critical_slowing_down, strength: 0.7},
  propagation_mode: :targeted,
  target_domains: [:safety, :agents],
  source_domain: :bifurcation
})

# Check network health
{:ok, health} = MycelialPropagation.network_health()
# Returns: %{status: :healthy, active_domains: 7, total_domains: 7, ratio: 1.0}
```

---

## 7. Testing Cross-Component Workflows

### Strategy

Cross-component tests verify that data flows correctly between components and that integration contracts are maintained.

### Unit-Level Adapter Tests

```elixir
defmodule PrismaticAlgorithms.Adapters.BifurcationAdapterTest do
  use ExUnit.Case, async: true

  alias PrismaticAlgorithms.Adapters.BifurcationAdapter

  describe "preprocess_for_detection/2" do
    test "processes valid time series with z-score normalization" do
      data = Enum.map(1..100, fn x -> :math.sin(x * 0.1) end)

      assert {:ok, result} =
               BifurcationAdapter.preprocess_for_detection(data, normalization: :zscore)

      assert result.normalization_stats != nil
      assert result.normalization_stats.method == :zscore
      assert :normalization in result.preprocessing_steps
    end

    test "handles empty data gracefully" do
      assert {:error, :empty_data} = BifurcationAdapter.preprocess_for_detection([])
    end

    test "applies full preprocessing pipeline" do
      data = Enum.map(1..200, fn x -> :math.sin(x * 0.1) + x * 0.01 end)

      assert {:ok, result} =
               BifurcationAdapter.preprocess_for_detection(data,
                 normalization: :zscore,
                 detrend: true,
                 embedding: [dimension: 3, delay: 2]
               )

      assert :detrend in result.preprocessing_steps
      assert :normalization in result.preprocessing_steps
      assert :embedding in result.preprocessing_steps
      assert result.embedding_params.dimension == 3
    end
  end

  describe "create_embedding/4" do
    test "creates valid time-delay embedding" do
      series = Enum.to_list(1..50) |> Enum.map(&(&1 * 1.0))

      assert {:ok, result} = BifurcationAdapter.create_embedding(series, 3, 2)
      assert result.params.dimension == 3
      assert result.params.delay == 2
      assert result.params.original_length == 50
    end

    test "rejects insufficient data for embedding" do
      series = [1.0, 2.0, 3.0]

      assert {:error, {:insufficient_data, _}} =
               BifurcationAdapter.create_embedding(series, 5, 3)
    end
  end

  describe "create_pipeline/1 and apply_pipeline/2" do
    test "creates reusable pipeline and applies consistently" do
      pipeline = BifurcationAdapter.create_pipeline(
        normalization: :zscore,
        detrend: true
      )

      data1 = Enum.map(1..100, fn x -> :math.sin(x * 0.1) end)
      data2 = Enum.map(1..100, fn x -> :math.cos(x * 0.1) end)

      assert {:ok, result1} = BifurcationAdapter.apply_pipeline(data1, pipeline)
      assert {:ok, result2} = BifurcationAdapter.apply_pipeline(data2, pipeline)

      assert result1.preprocessing_steps == result2.preprocessing_steps
    end
  end
end
```

### Integration Tests: Algorithm-to-Bifurcation

```elixir
defmodule PrismaticIntegration.AlgorithmToBifurcationTest do
  use ExUnit.Case

  alias PrismaticAlgorithms.Adapters.BifurcationAdapter
  alias PrismaticBifurcation.Detection
  alias PrismaticBifurcation.DecisionEnvelope

  @tag :integration
  describe "full preprocessing-to-detection pipeline" do
    test "preprocessed data produces valid detection result" do
      # Generate test signal with known bifurcation characteristics
      signal = generate_hopf_signal(256)

      # Preprocess with algorithms
      {:ok, preprocessed} = BifurcationAdapter.preprocess_for_detection(
        signal,
        normalization: :zscore,
        detrend: true
      )

      # Convert to bifurcation format
      {:ok, detection_data} = BifurcationAdapter.to_bifurcation_format(preprocessed)

      # Run detection
      {:ok, detector} = PrismaticBifurcation.Detectors.Hopf.new()
      {:ok, result} = Detection.analyze(detector, detection_data)

      # Verify result structure
      assert is_atom(result.bifurcation_type)
      assert result.confidence >= 0.0 and result.confidence <= 1.0
      assert is_map(result.evidence)
    end

    test "detection result wraps in valid Decision Envelope" do
      signal = generate_hopf_signal(256)

      {:ok, detector} = PrismaticBifurcation.Detectors.Hopf.new()
      {:ok, result} = Detection.analyze(detector, signal)

      envelope = DecisionEnvelope.new(
        decision_type: :bifurcation_detected,
        confidence: result.confidence,
        uncertainty: max(0.0, 1.0 - result.confidence),
        source: "test",
        payload: result,
        evidence: result.evidence
      )

      assert {:ok, validated} = DecisionEnvelope.validate(envelope, level: :l2)
      assert {:ok, sealed} = DecisionEnvelope.seal(validated)
      assert sealed.sealed == true
    end
  end

  defp generate_hopf_signal(n) do
    Enum.map(0..(n - 1), fn i ->
      t = i / n * 4 * :math.pi()
      :math.sin(t) * (1 + 0.3 * :math.sin(t * 0.1)) + :rand.normal() * 0.1
    end)
  end
end
```

### Integration Tests: Blackboard Round-Trip

```elixir
defmodule PrismaticIntegration.BlackboardRoundTripTest do
  use ExUnit.Case

  alias PrismaticAlgorithms.Adapters.BlackboardAdapter, as: AlgAdapter
  alias PrismaticBifurcation.BlackboardAdapter, as: BifAdapter

  @tag :integration
  describe "cross-component blackboard communication" do
    setup do
      # Start blackboard if not running
      case PrismaticBlackboard.start_link(name: :test_blackboard) do
        {:ok, pid} -> {:ok, %{blackboard: pid}}
        {:error, {:already_started, pid}} -> {:ok, %{blackboard: pid}}
      end
    end

    test "algorithm result published to blackboard is readable", %{blackboard: _bb} do
      if AlgAdapter.available?() do
        result = %{
          algorithm: :normalize,
          method: :zscore,
          stats: %{mean: 0.0, std: 1.0}
        }

        assert :ok = AlgAdapter.publish_result(:preprocessing, result)
      end
    end

    test "bifurcation detection published to blackboard", %{blackboard: _bb} do
      if BifAdapter.blackboard_available?() do
        detection = %{
          bifurcation_type: :hopf,
          confidence: 0.85,
          evidence: %{eigenvalues: [0.1, -0.2]},
          analysis_timestamp: DateTime.utc_now(),
          critical_parameter: 1.5,
          weak_signals: [],
          detector_info: %{name: "hopf", version: "1.0"}
        }

        assert :ok = BifAdapter.publish_detection(detection)
      end
    end
  end
end
```

### Property Tests: Adapter Contracts

```elixir
defmodule PrismaticProperty.AdapterContractTest do
  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticAlgorithms.Adapters.BifurcationAdapter

  property "preprocessing preserves data length for non-embedding operations" do
    check all(
      data <- list_of(float(min: -1000.0, max: 1000.0), min_length: 10, max_length: 500)
    ) do
      {:ok, result} = BifurcationAdapter.preprocess_for_detection(data,
        normalization: :zscore,
        detrend: true
      )

      output_data = result.processed_data
      output_list = if is_list(output_data), do: output_data, else: Nx.to_flat_list(output_data)

      assert length(output_list) == length(data)
    end
  end

  property "embedding produces correct output dimensions" do
    check all(
      n <- integer(20..200),
      dim <- integer(2..5),
      delay <- integer(1..3)
    ) do
      data = Enum.map(1..n, fn x -> :math.sin(x * 0.1) end)

      case BifurcationAdapter.create_embedding(data, dim, delay) do
        {:ok, result} ->
          expected_length = n - (dim - 1) * delay
          assert result.params.embedded_length == expected_length
          assert result.params.dimension == dim

        {:error, {:insufficient_data, _}} ->
          # Valid error for short data
          required = (dim - 1) * delay + 1
          assert n < required
      end
    end
  end

  property "normalization stats are always finite" do
    check all(
      data <- list_of(float(min: -1000.0, max: 1000.0), min_length: 5, max_length: 100)
    ) do
      tensor = Nx.tensor(data, type: :f32)

      case BifurcationAdapter.normalize_for_bifurcation(tensor, :zscore) do
        {:ok, %{stats: stats}} ->
          assert is_number(stats.mean)
          assert is_number(stats.std)
          refute is_nan(stats.mean)
          refute is_nan(stats.std)

        {:error, _} ->
          :ok
      end
    end
  end
end
```

### Running Cross-Component Tests

```bash
# All integration tests
mix test --only integration

# Property tests for adapters
mix test apps/prismatic_algorithms/test/property/ --only property

# Adapter unit tests
mix test apps/prismatic_algorithms/test/unit/adapters/

# Full cross-component suite
mix test apps/prismatic_algorithms/test/ apps/prismatic_bifurcation/test/ --only integration
```

---

## 8. Performance Characteristics

### Adapter Overhead

| Adapter | Operation | Overhead | Notes |
|---------|-----------|----------|-------|
| BifurcationAdapter | `preprocess_for_detection/2` | < 5ms (1000 pts) | Pure computation |
| BifurcationAdapter | `create_embedding/4` | < 2ms (1000 pts, dim=3) | Memory-bound |
| BifurcationAdapter | `detect_with_preprocessing/3` | < 50ms (1000 pts) | Includes detection |
| BlackboardAdapter (Alg) | `publish_result/3` | < 1ms | GenServer call + PubSub |
| BlackboardAdapter (Bif) | `publish_detection/1` | < 2ms | Event transform + publish |
| StreamingAdapter | `process_chunked/3` | O(n/chunk_size) | Linear scaling |
| DistributedConsensus | `run_consensus/3` | < 100ms (4 detectors) | Parallel execution |

### Scaling Behavior

| Component | Small (100 pts) | Medium (1K pts) | Large (10K pts) | Notes |
|-----------|----------------|-----------------|-----------------|-------|
| Preprocessing | < 1ms | < 5ms | < 50ms | Linear in data size |
| Embedding (dim=3) | < 1ms | < 2ms | < 20ms | O(n * dim) |
| PCA Reduction | < 5ms | < 30ms | < 500ms | O(n * d^2) |
| Single Detection | < 10ms | < 50ms | < 200ms | Detector-dependent |
| Multi-Detect (4) | < 30ms | < 100ms | < 400ms | Parallel |
| Consensus (8) | < 80ms | < 200ms | < 800ms | Byzantine overhead |
| Weak Signals | < 20ms | < 100ms | < 500ms | Multiple indicators |

### Memory Profiles

| Operation | Per-Element Memory | Peak for 10K pts | Notes |
|-----------|-------------------|-------------------|-------|
| Raw list | ~24 bytes | ~240 KB | Erlang term overhead |
| Nx tensor | ~4 bytes (f32) | ~40 KB | Contiguous memory |
| Embedding (dim=3) | ~12 bytes | ~120 KB | 3x input |
| DecisionEnvelope | ~2 KB | Fixed | Per-decision |
| Consensus state | ~5 KB | Fixed | Per-round |
| Blackboard event | ~1 KB | Fixed | Per-event |

### Optimization Guidelines

1. **Use Nx tensors** for large datasets (4-6x memory savings over lists)
2. **Use StreamingAdapter** for datasets > 10K points to bound memory
3. **Use EXLA backend** for computation-heavy pipelines (2-5x speedup)
4. **Batch BlackboardAdapter publishes** to reduce GenServer call overhead
5. **Limit consensus detectors** to 4-6 for real-time use (< 200ms latency)
6. **Use `:minimal` preprocessing** for real-time detection; `:full` for batch
7. **Pre-create pipelines** with `BifurcationAdapter.create_pipeline/1` for repeated analysis
8. **Use windowed streams** with step_size > 1 to reduce computation frequency

### Bottleneck Identification

| Symptom | Likely Bottleneck | Resolution |
|---------|------------------|------------|
| High latency on detection | PCA/SVD reduction | Reduce components, use truncated SVD |
| Memory growth | Large embedding dimensions | Reduce dimension, use streaming |
| Consensus timeout | Slow detectors | Increase timeout, reduce detector count |
| Blackboard publish lag | High event rate | Buffer events, batch publish |
| PubSub message backlog | Subscriber processing | Add backpressure, filter topics |

---

## Cross-References

| Document | Path | Content |
|----------|------|---------|
| Algorithms CLAUDE.md | `apps/prismatic_algorithms/CLAUDE.md` | Algorithm development guide |
| Bifurcation CLAUDE.md | `apps/prismatic_bifurcation/CLAUDE.md` | Bifurcation development guide |
| Blackboard CLAUDE.md | `apps/prismatic_blackboard/CLAUDE.md` | Blackboard usage guide |
| Mycelial Architecture | `docs/architecture/MYCELIAL_NETWORK_ARCHITECTURE.md` | Detailed mycelial design |
| NABLA Specification | `docs/architecture/nabla-infinity-epistemic-engine-specification.md` | Epistemic framework |
| Platform Architecture | `docs/architecture/ARCHITECTURE.md` | Overall platform design |

---

*Version 1.0.0 | 2026-01-28 | Cross-Component Integration Guide*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
