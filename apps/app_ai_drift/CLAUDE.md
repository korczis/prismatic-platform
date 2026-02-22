# CLAUDE.md - AI Drift

## Overview

**AI Drift** is an AI Drift Detection and Monitoring Platform designed to detect and track behavioral changes in AI systems through statistical analysis, probabilistic data structures, and multi-dimensional risk scoring.

**Status**: MVP Complete (100%), Governance-Ready (100%)
**Version**: 0.2.0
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
│   ├── governance.ex            # Unified governance interface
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
│   ├── governance/              # HRAiME Governance Framework
│   │   ├── decision_registry.ex     # System identity management
│   │   ├── intent_classifier.ex     # Change intent classification
│   │   ├── risk_accumulation.ex     # Cumulative risk tracking
│   │   ├── timing_context.ex        # Notification scheduling
│   │   ├── narrative_generator.ex   # Human-readable reports
│   │   ├── non_conclusion_registry.ex # Explicit boundaries
│   │   └── alert_router.ex          # Role-based routing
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

## Governance Framework (HRAiME Compliant)

### Governance Components

| Component | Purpose | GitLab Issue |
|-----------|---------|--------------|
| **DecisionRegistry** | System identity and lifecycle management | #1396 |
| **IntentClassifier** | Categorize drift by governance intent | #1397 |
| **RiskAccumulation** | Track cumulative risk with decay | #1398 |
| **TimingContext** | Intelligent notification scheduling | #1399 |
| **NarrativeGenerator** | Human-readable governance reports | #1400 |
| **NonConclusionRegistry** | Explicit boundary definitions | #1401 |
| **AlertRouter** | Role-based stakeholder notification | #1402 |

### Governance Workflow

```elixir
# Complete governance pipeline
{:ok, result} = AiDrift.Governance.process_drift_event(drift_event, system_context)
# => %{
#   classification: :performance_optimization,
#   risk_level: :medium,
#   narrative_id: "narr_abc123",
#   alerts_sent: [:risk_manager, :technical_lead]
# }
```

### Intent Classification Categories

- `routine_maintenance` - Regular updates, retraining
- `performance_optimization` - Accuracy improvements
- `policy_change` - Business rule updates
- `emergency_response` - Critical fixes
- `regulatory_compliance` - Compliance changes
- `data_distribution_shift` - Natural drift
- `unclassified` - Requires review

### Non-Conclusion Boundaries

The system explicitly does NOT:
- Analyze individual behavior
- Evaluate performance
- Infer intent or motivation
- Make predictions about individuals
- Establish causal relationships
- Make value judgments

### Alert Routing Roles

| Role | Responsibilities |
|------|------------------|
| Executive | Critical issues only |
| Compliance Officer | Regulatory matters |
| Risk Manager | High severity events |
| Technical Lead | All drift events |
| Data Scientist | Technical details |
| Auditor | Read-only access |
| Operations | Operational alerts |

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

## Implementation Status

### Phase 1 - Infrastructure (100%) ✅
- [x] Complete supervision tree in application.ex
- [x] All GenServers configured with restart strategies
- [x] Phoenix.PubSub integrated

### Phase 2 - Features (100%) ✅
- [x] Complete drift algorithms (KS, PSI, JS, Wasserstein, A-D)
- [x] Risk scoring with multi-dimensional assessment
- [x] Baseline management (initial, rolling, seasonal)
- [x] Feature extraction pipeline

### Phase 3 - Governance (100%) ✅
- [x] Decision System Registry (#1396)
- [x] Intent Classification (#1397)
- [x] Risk Accumulation Engine (#1398)
- [x] Timing Context (#1399)
- [x] Narrative Generator (#1400)
- [x] Non-Conclusion Registry (#1401)
- [x] Alert Router (#1402)

### Phase 4 - Enterprise API Contract (100%) ✅
- [x] REST API endpoints (Swagger/OpenAPI)
- [x] Enterprise controller with compliance, oversight, risk management
- [x] Rate limiting (standard/high-throughput/enterprise tiers)
- [x] API key authentication with RBAC scopes

### Phase 5 - Standalone Product Positioning (100%) ✅
- [x] Enterprise API Contract (`AppAiDrift.Product.Contract`)
- [x] Product Facade (`AppAiDrift.Product.Facade`)
- [x] DD Pipeline Integration (`AppAiDrift.Product.DDPipeline`)
- [x] Immutable report artifacts with SHA-512 Merkle proofs
- [x] Replay mode for audit verification
- [x] Deterministic batch processing
- [x] Confidence levels on every response
- [x] Compliance mapping: EU AI Act, ISO 42001, NIST AI RMF, SOC 2
- [x] Enterprise demo scenario specification
- [x] Product information API endpoints

## Product Architecture

### Positioning

**"The only audit-grade AI governance layer with statistical correction"**

AI Drift is the flagship product of the Prismatic Platform:
- **DD Engine** = powered by Drift (drift assessment for investigations)
- **Capital Scoring** = protected by Drift (risk-aware scoring adjustment)
- **Web UI** = Drift Command Center (read-only consumer)

### Integration Points

| Module | Purpose | Consumer |
|--------|---------|----------|
| `AppAiDrift.Product.Facade` | Unified product entry point | DD, Capital, Web UI |
| `AppAiDrift.Product.Contract` | Enterprise API specification | External integrations |
| `AppAiDrift.Product.DDPipeline` | Immutable artifacts + replay | DD Engine, Auditors |

### Product API Endpoints

| Method | Path | Description |
|--------|------|-------------|
| GET | `/api/v1/product/contract` | Enterprise API contract |
| GET | `/api/v1/product/capabilities` | Product capabilities with status |
| GET | `/api/v1/product/compliance-frameworks` | Compliance framework mappings |
| GET | `/api/v1/product/manifest` | Complete product manifest |
| GET | `/api/v1/product/demo-scenario` | Enterprise demo walkthrough |
| GET | `/api/v1/product/telemetry` | Real-time subsystem telemetry |
| GET | `/api/v1/product/compliance/:tenant_id` | Per-tenant compliance overview |

### Tests

81 product-specific tests covering Contract, Facade, and DDPipeline.

## Related Documentation

- [Main Project](../../CLAUDE.md)
- [AI Drift Web](../app_ai_drift_web/CLAUDE.md)
- [Prismatic Core](../prismatic_core/CLAUDE.md)
- [DD Engine](../prismatic_dd/CLAUDE.md)

---

**The only audit-grade AI governance layer with statistical correction.**

*AI Drift v2.0.0 | Enterprise Governance Product*
*Last Updated: 2026-02-18*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
