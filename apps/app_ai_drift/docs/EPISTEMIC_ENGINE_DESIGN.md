# Epistemic Engine Design Documentation

## Overview

The Epistemic Engine provides a deterministic state machine for tracking epistemic confidence states in the AI Drift platform. It processes multiple input metrics to determine the current epistemic state of monitored AI systems, with built-in hysteresis to prevent state flapping and evidence generation for interpretability.

## Architecture

### Core Components

1. **EpistemicEngine** (`lib/ai_drift/analytics/epistemic_engine.ex`)
   - GenServer-based state machine
   - Manages epistemic states for multiple systems
   - Provides deterministic state transitions
   - Generates structured evidence

2. **EpistemicIntegration** (`lib/ai_drift/analytics/epistemic_integration.ex`)
   - Orchestration layer for metric collection
   - Integrates with existing Analytics pipeline
   - Provides high-level evaluation and reporting APIs
   - Supports automated monitoring

3. **Analytics.Supervisor** (`lib/ai_drift/analytics/supervisor.ex`)
   - OTP supervisor for analytics subsystem
   - Ensures proper startup and restart strategies
   - Manages ETS tables for fast lookups

## State Model

### Epistemic States

The engine maintains four distinct epistemic states:

| State | Description | Typical Conditions |
|-------|-------------|-------------------|
| `:stable` | System operating within expected parameters | Low drift, low risk, high baseline stability |
| `:watch` | Early warning signs detected | Moderate drift or risk, sustained over time |
| `:unstable` | Significant drift or risk detected | High drift, high risk, immediate attention needed |
| `:unknown` | Insufficient data or contradictory signals | Low baseline stability, missing metrics |

### State Transition Rules

Transitions are deterministic and based on threshold crossings with persistence requirements:

```elixir
# Example transition rule structure
stable: %{
  to_watch: %{
    required_metrics: [
      {"drift_magnitude", :gt, 0.3},
      {"cumulative_risk", :gt, 0.4}
    ],
    persistence_required: 2,  # Need 2 consecutive intervals
    confidence_threshold: 0.7
  }
}
```

### Hysteresis Mechanism

The engine implements hysteresis through:

1. **Persistence Requirements**: State changes require N consecutive intervals meeting conditions
2. **Different Thresholds**: Entry and exit thresholds differ (e.g., enter watch at 0.3, exit at 0.24)
3. **Persistence Counters**: Track how long conditions have been met

This prevents rapid state oscillations when metrics hover near thresholds.

## Input Metrics

### Required Metrics

| Metric | Range | Source | Description |
|--------|-------|--------|-------------|
| `drift_magnitude` | 0.0-1.0 | DriftDetector | Magnitude of detected drift |
| `cumulative_risk` | 0.0-1.0 | RiskAccumulation | Accumulated risk score with decay |
| `baseline_stability` | 0.0-1.0 | BaselineManager | Stability of baseline measurements |

### Optional Metrics

| Metric | Range | Source | Description |
|--------|-------|--------|-------------|
| `confidence_trend` | -1.0 to 1.0 | Analytics.Engine | Trend of model confidence (slope) |
| `human_timing_context` | Map | TimingContext | Human interaction patterns |

## Deterministic Behavior

### Threshold Configuration

```elixir
@drift_threshold_watch 0.3
@drift_threshold_unstable 0.6
@risk_threshold_watch 0.4
@risk_threshold_unstable 0.7
@baseline_stability_threshold 0.7
@confidence_trend_negative -0.1
@unknown_data_threshold 0.2
```

### Transition Matrix

| From State | To State | Drift | Risk | Stability | Persistence |
|------------|----------|-------|------|-----------|-------------|
| stable | watch | >0.3 | >0.4 | - | 2 intervals |
| stable | unstable | >0.6 | >0.7 | - | 1 interval |
| stable | unknown | - | - | <0.2 | 3 intervals |
| watch | stable | <0.24 | <0.32 | - | 3 intervals |
| watch | unstable | >0.6 | >0.7 | - | 2 intervals |
| watch | unknown | - | - | <0.2 | 2 intervals |
| unstable | watch | 0.3-0.6 | <0.7 | - | 3 intervals |
| unstable | stable | <0.21 | <0.28 | >0.8 | 5 intervals |
| unstable | unknown | - | - | <0.2 | 1 interval |
| unknown | stable | <0.3 | <0.4 | >0.7 | 3 intervals |
| unknown | watch | >0.3 | - | >0.5 | 2 intervals |
| unknown | unstable | >0.6 | >0.7 | - | 1 interval |

## Evidence Generation

The engine generates structured evidence for each state transition:

### Evidence Structure

```elixir
%{
  timestamp: DateTime.t(),
  evidence: [
    "Drift magnitude above threshold (0.45 > 0.3)",
    "Cumulative risk above threshold (0.52 > 0.4)",
    "Baseline stability below threshold (0.65 < 0.7)"
  ],
  metrics: %{
    drift: 0.45,
    risk: 0.52,
    stability: 0.65
  }
}
```

### Top-3 Evidence Selection

The engine selects the top 3 most relevant evidence items based on:
1. Metrics that triggered the transition
2. Magnitude of threshold violations
3. Recency of the evidence

## Epistemic Confidence Calculation

The optional epistemic confidence score (0.0-1.0) reflects:

1. **State Persistence** (30%): How long the system has been in current state
2. **Evidence Consistency** (40%): Consistency of evidence over time
3. **Metrics Stability** (30%): Low variance in recent metrics

```elixir
confidence = persistence_factor * 0.3 +
             evidence_factor * 0.4 +
             stability_factor * 0.3
```

## Integration Patterns

### With Analytics Pipeline

```elixir
# Evaluation flow
{:ok, metrics} = EpistemicIntegration.collect_metrics(system_id, tenant_id)
{:ok, state} = EpistemicEngine.update_metrics(system_id, metrics)
```

### With Risk Accumulation

```elixir
# Risk data flows into epistemic evaluation
{:ok, risk} = RiskAccumulation.get_accumulated_risk(system_id)
metrics = %{cumulative_risk: risk.compound_score, ...}
```

### With Drift Detection

```elixir
# Drift events trigger epistemic updates
{:ok, drift} = DriftDetector.detect(events)
metrics = %{drift_magnitude: drift.magnitude, ...}
```

## OTP Integration

### Supervision Tree

```
AiDrift.Application
└── AiDrift.Analytics.Supervisor
    └── AiDrift.Analytics.EpistemicEngine
```

### Restart Strategy

- Strategy: `:one_for_one`
- Max restarts: 10 in 60 seconds
- Shutdown: 5000ms graceful shutdown

### Telemetry Events

The engine emits telemetry events for observability:

```elixir
[:ai_drift, :epistemic_engine, :update]
# Metadata: system_id, duration, transition, state
```

## Usage Examples

### Basic Evaluation

```elixir
# Update with new metrics
{:ok, result} = EpistemicEngine.update_metrics("system_001", %{
  drift_magnitude: 0.45,
  cumulative_risk: 0.52,
  baseline_stability: 0.73
})

# Result structure
%{
  state: :watch,
  confidence: 0.78,
  evidence: ["Drift magnitude above threshold..."],
  persistence: 2,
  last_transition: ~U[2024-01-20 15:30:00Z],
  previous_state: :stable
}
```

### Monitoring Setup

```elixir
# Set up automatic monitoring
{:ok, pid} = EpistemicIntegration.monitor_system(
  "system_001",
  "tenant_123",
  interval: 60_000,  # Check every minute
  callback: fn system_id, result ->
    if result.state == :unstable do
      send_alert(system_id, result)
    end
  end
)
```

### Report Generation

```elixir
# Generate comprehensive report
{:ok, report} = EpistemicIntegration.generate_epistemic_report(
  "system_001",
  "tenant_123",
  from: ~U[2024-01-01 00:00:00Z],
  to: ~U[2024-01-20 00:00:00Z]
)
```

## Testing Strategy

### Unit Tests

- State transition correctness
- Hysteresis behavior
- Evidence generation
- Confidence calculation

### Property Tests

```elixir
property "deterministic transitions" do
  forall metrics <- metrics_generator() do
    result1 = evaluate(metrics)
    result2 = evaluate(metrics)
    assert result1 == result2
  end
end
```

### Integration Tests

- Full pipeline evaluation
- Multi-system handling
- Supervisor restart behavior
- Telemetry event emission

## Performance Characteristics

| Operation | Complexity | Typical Time |
|-----------|------------|--------------|
| Update metrics | O(1) | <1ms |
| State transition check | O(n) | <5ms |
| Evidence generation | O(m) | <2ms |
| Get state | O(1) | <0.1ms |
| Generate report | O(h) | <50ms |

Where:
- n = persistence window size (typically 3-5)
- m = number of metrics (typically 4-5)
- h = history size (typically 100-1000)

## Configuration

### Application Config

```elixir
config :ai_drift, AiDrift.Analytics.EpistemicEngine,
  persistence_window: 3,
  initial_state: :unknown,
  max_evidence_buffer: 100,
  max_history_size: 1000
```

### Runtime Configuration

```elixir
# Start with custom settings
EpistemicEngine.start_link(
  persistence_window: 5,
  initial_state: :stable
)
```

## Future Enhancements

1. **Machine Learning Integration**: Use ML models to predict state transitions
2. **Adaptive Thresholds**: Dynamically adjust thresholds based on historical patterns
3. **Multi-dimensional States**: Expand beyond 4 states to capture more nuanced conditions
4. **Causal Analysis**: Track causal chains between state transitions
5. **Distributed Consensus**: Coordinate epistemic states across distributed systems

## Appendix: State Diagram

```mermaid
stateDiagram-v2
    [*] --> unknown: Initial

    stable --> watch: drift>0.3 & risk>0.4 (2x)
    stable --> unstable: drift>0.6 & risk>0.7 (1x)
    stable --> unknown: stability<0.2 (3x)

    watch --> stable: drift<0.24 & risk<0.32 (3x)
    watch --> unstable: drift>0.6 & risk>0.7 (2x)
    watch --> unknown: stability<0.2 (2x)

    unstable --> watch: 0.3<drift<0.6 & risk<0.7 (3x)
    unstable --> stable: drift<0.21 & risk<0.28 & stability>0.8 (5x)
    unstable --> unknown: stability<0.2 (1x)

    unknown --> stable: drift<0.3 & risk<0.4 & stability>0.7 (3x)
    unknown --> watch: drift>0.3 & stability>0.5 (2x)
    unknown --> unstable: drift>0.6 & risk>0.7 (1x)
```

---

*Epistemic Engine v1.0.0 - Deterministic State Machine for AI Drift*
*Last Updated: 2024-01-20*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
