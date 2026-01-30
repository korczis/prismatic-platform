# CLAUDE.md - AI Drift

## Overview

**AI Drift** is an AI Drift Detection and Monitoring Platform designed to detect and track behavioral changes in AI systems through statistical analysis, probabilistic data structures, and multi-dimensional risk scoring.

**Status**: MVP Infrastructure (95%), Features Partial (40%)
**Version**: 0.1.0
**Architecture**: Elixir/OTP with PostgreSQL backend
**Statistics**: 20+ modules | 3,120 LOC tests | 9 database tables

## Purpose

Monitor AI system decisions for:

- **Distribution Shifts** - Detect when model outputs deviate from baselines
- **Model Degradation** - Track confidence decay and performance drift
- **Policy Drift** - Identify behavioral changes over time
- **Risk Assessment** - Multi-dimensional risk scoring with evidence

## Architecture

### Directory Structure

```
apps/ai_drift/
├── lib/ai_drift/
│   ├── application.ex           # OTP Application
│   ├── core/                    # Domain models
│   │   ├── event.ex             # Event Ecto schema
│   │   └── event_schema.ex      # Validation
│   ├── detection/               # Drift detection engine
│   │   ├── drift_detector.ex    # GenServer: main detector
│   │   ├── baseline_manager.ex  # GenServer: baselines
│   │   ├── drift_algorithms.ex  # Statistical algorithms
│   │   └── window_manager.ex    # Sliding windows
│   ├── features/                # Feature extraction
│   │   └── extractor.ex         # Stats/content/temporal
│   ├── ingestion/               # Event pipeline
│   │   ├── event_processor.ex   # GenServer: high-throughput
│   │   └── api.ex               # REST API (pending)
│   ├── risk/                    # Risk scoring
│   │   ├── risk_scorer.ex       # GenServer: calculation
│   │   ├── impact_analyzer.ex   # Business impact
│   │   └── threshold_manager.ex # Dynamic thresholds
│   ├── security/                # Multi-tenant
│   │   ├── multi_tenant.ex      # GenServer: isolation
│   │   └── access_control.ex    # RBAC
│   ├── statistics/              # Advanced tests
│   │   ├── anderson_darling.ex  # A-D test
│   │   └── cramer_von_mises.ex  # C-vM test
│   └── utils/
│       └── hyperloglog.ex       # Cardinality estimation
├── test/                        # 3,120 LOC
└── priv/repo/migrations/        # 9 tables
```

### GenServer Components

| GenServer | State | Responsibilities |
|-----------|-------|-----------------|
| `DriftDetector` | baselines, windows | Multi-algorithm detection |
| `BaselineManager` | baselines, sketches | Initial/rolling/seasonal baselines |
| `EventProcessor` | batch_buffer | High-throughput ingestion |
| `RiskScorer` | accumulators | Risk calculation with decay |
| `MultiTenant` | contexts | Tenant isolation, encryption |
| `WebhookNotifier` | webhooks | Alert dispatch |

### Supervision Tree (Intended)

```
AiDrift.Supervisor
├── AiDrift.EventProcessor (priority: 100)
├── AiDrift.DriftDetector (priority: 100)
├── AiDrift.BaselineManager (priority: 90)
├── AiDrift.RiskScorer (priority: 80)
├── AiDrift.MultiTenant (priority: 110)
└── AiDrift.WebhookNotifier (priority: 60)
```

## Detection Algorithms

### Statistical Tests

| Algorithm | Purpose | Complexity |
|-----------|---------|------------|
| Kolmogorov-Smirnov | Distribution comparison | O(n log n) |
| PSI | Categorical drift | O(n) |
| Jensen-Shannon | Symmetric KL divergence | O(n) |
| Wasserstein | Optimal transport | O(n log n) |
| Anderson-Darling | Tail-sensitive testing | O(n log n) |

### Baseline Types

```elixir
# Baseline configurations
@initial_baseline_days 30    # First 30 days of data
@rolling_window_days 7       # 7-day rolling window
@seasonal_lookback_weeks 52  # 52-week seasonality
```

### Detection Thresholds

```elixir
@detection_threshold 0.95
@min_samples 100
@window_size 1000
```

## Risk Scoring

### Risk Components (Weighted)

| Component | Weight | Description |
|-----------|--------|-------------|
| Drift Magnitude | 30% | Size of detected drift |
| Confidence Impact | 25% | Effect on model confidence |
| Temporal Risk | 20% | Time-based risk factors |
| Business Impact | 15% | Financial/operational impact |
| Data Quality | 10% | Input data quality |

### Severity Levels

| Level | Threshold | Action |
|-------|-----------|--------|
| Critical | ≥0.9 | Immediate alert |
| High | ≥0.7 | Escalation |
| Medium | ≥0.5 | Investigation |
| Low | ≥0.3 | Monitoring |
| Negligible | <0.3 | Logging |

## Feature Extraction

### Extracted Features

```elixir
%{
  statistical: %{
    mean: float, std: float, skew: float,
    kurtosis: float, percentiles: map, range: float
  },
  content: %{
    unique_values: integer, entropy: float,
    complexity: float, patterns: list
  },
  confidence: %{
    avg: float, min: float, max: float,
    variance: float, distribution: map
  },
  temporal: %{
    event_rate: float, variance: float,
    trend: atom, seasonality: boolean
  }
}
```

## Event Schema

### Event Types

- `:inference` - Model prediction events
- `:decision` - Business decision events
- `:feedback` - Outcome feedback events
- `:baseline` - Baseline update events
- `:drift` - Detected drift events

### Required Fields

```elixir
%{
  event_type: atom,      # Required: event category
  system_id: string,     # Required: source system
  tenant_id: string,     # Required: tenant isolation
  timestamp: datetime,   # Required: event time
  payload: map,          # Required: event data
  confidence: float      # Optional: 0.0-1.0
}
```

## Security Features

### Multi-Tenant Isolation

```elixir
# Tenant context management
AiDrift.Security.MultiTenant.with_tenant(tenant_id, fn ->
  # All operations scoped to tenant
  DriftDetector.detect(events)
end)
```

### Access Control (RBAC)

| Role | Permissions |
|------|-------------|
| Admin | Full access |
| Analyst | Read + analyze |
| Viewer | Read only |
| Auditor | Audit trail access |

### Data Retention

- 90-day retention for raw events
- Automatic TTL cleanup
- Zero-training guarantee option

## Database Schema

### Tables (9)

| Table | Purpose |
|-------|---------|
| `ai_drift_events` | Event ingestion |
| `ai_drift_baselines` | Baseline storage |
| `ai_drift_detections` | Drift records |
| `ai_drift_risk_scores` | Risk calculations |
| `ai_drift_alerts` | Alert management |
| `ai_drift_audit_trail` | Compliance logging |
| `ai_drift_lineage` | Governance tracking |

### Indexes

- 20+ indexes on tenant_id, system_id, timestamp, severity
- GIN indexes on JSONB features
- Monthly time-based partitioning

## Usage

### Event Processing

```elixir
# Ingest events
{:ok, _} = AiDrift.Ingestion.EventProcessor.process_event(%{
  event_type: :inference,
  system_id: "model-v2",
  tenant_id: "tenant-123",
  timestamp: DateTime.utc_now(),
  payload: %{prediction: 0.85, input_hash: "abc123"},
  confidence: 0.92
})
```

### Drift Detection

```elixir
# Detect drift
{:ok, drift} = AiDrift.Detection.DriftDetector.detect(events)
# => %{
#   detected: true,
#   magnitude: 0.45,
#   confidence: 0.97,
#   algorithm: :ks_test,
#   details: %{...}
# }
```

### Risk Assessment

```elixir
# Score risk
{:ok, risk} = AiDrift.Risk.RiskScorer.score(drift)
# => %{
#   score: 0.72,
#   severity: :high,
#   components: %{...},
#   recommendations: [...]
# }
```

## Configuration

```elixir
config :ai_drift,
  # Detection
  detection_threshold: 0.95,
  min_samples: 100,
  window_size: 1000,

  # Processing
  max_batch_size: 1000,
  batch_timeout_ms: 100,

  # Risk
  risk_decay_factor: 0.95,
  accumulation_window: 3600_000
```

## Testing

```bash
# Run tests
mix test --app ai_drift

# Coverage
mix test --app ai_drift --cover
```

### Test Structure

- `test/ai_drift/core/` - Schema validation
- `test/ai_drift/detection/` - Algorithm correctness
- `test/ai_drift/features/` - Feature extraction
- `test/ai_drift/risk/` - Risk scoring
- `test/ai_drift/security/` - Tenant isolation
- `test/ai_drift/utils/` - Utilities

## Dependencies

| Package | Purpose |
|---------|---------|
| `ecto_sql` | Database abstraction |
| `postgrex` | PostgreSQL driver |
| `timex` | DateTime utilities |
| `decimal` | Numeric precision |
| `libgraph` | Graph structures |

## Probabilistic Data Structures

### HyperLogLog

```elixir
# Cardinality estimation (4-16 bit precision)
hll = AiDrift.Utils.HyperLogLog.new(14)
hll = HyperLogLog.add(hll, "item")
count = HyperLogLog.count(hll)  # ~2-3% error
```

## Integration Points

| Dependency | Purpose |
|------------|---------|
| `prismatic_core` | Core traits |
| `prismatic_storage_core` | Storage abstraction |
| `prismatic_storage_ecto` | Ecto adapter |
| `prismatic_telemetry` | Telemetry integration |
| `ai_drift_web` | LiveView dashboard |

## Pending Implementation

### Phase 1 - Infrastructure (95%)
- [ ] Complete supervision tree in application.ex
- [ ] Connect EventStore to Repo
- [ ] Integrate Phoenix.PubSub

### Phase 2 - Features (40%)
- [ ] Complete drift algorithms
- [ ] Webhook HTTP dispatch
- [ ] REST API endpoints
- [ ] Dashboard connection

### Phase 3 - Quality (15%)
- [ ] Comprehensive unit tests
- [ ] Integration tests
- [ ] Performance benchmarks

## Related Documentation

- [Main Project](../../CLAUDE.md)
- [AI Drift Web](../ai_drift_web/CLAUDE.md)
- [Prismatic Core](../prismatic_core/CLAUDE.md)

---

**Built for AI governance. Drift detection at scale.**

*AI Drift v0.1.0 | MVP Infrastructure*
*Last Updated: 2026-01-30*
