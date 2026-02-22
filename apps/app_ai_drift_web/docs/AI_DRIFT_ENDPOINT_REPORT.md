# AI Drift - Exhaustive Endpoint Report

**Generated**: 2026-02-05
**Version**: 0.2.0
**Base URL**: `http://localhost:4005` (standalone) / `http://localhost:4000` (umbrella)
**OpenAPI Spec**: `GET /api/drift/openapi`
**Swagger UI**: `GET /api/drift/docs`

---

## Table of Contents

1. [Authentication & Rate Limiting](#1-authentication--rate-limiting)
2. [Health Check](#2-health-check)
3. [Events API](#3-events-api)
4. [Baselines API](#4-baselines-api)
5. [Drift Detection API](#5-drift-detection-api)
6. [Risk Assessment API](#6-risk-assessment-api)
7. [Analytics API](#7-analytics-api)
8. [Alerts API](#8-alerts-api)
9. [Governance API](#9-governance-api)
10. [OpenAPI / Swagger](#10-openapi--swagger)
11. [LiveView Dashboards](#11-liveview-dashboards)
12. [Schemas Reference](#12-schemas-reference)
13. [Backend Module Map](#13-backend-module-map)

---

## 1. Authentication & Rate Limiting

### API Authentication (`AiDriftWeb.Plugs.APIAuth`)

**File**: `apps/ai_drift_web/lib/ai_drift_web/plugs/api_auth.ex`

All `/api/v1/*` endpoints require authentication via:
- `Authorization: Bearer <token>` header (preferred)
- `X-API-Key: <key>` header (fallback)

**Configuration**:
- `AI_DRIFT_REQUIRE_AUTH=false` bypasses auth in dev/test
- Dev token: `dev-token-123` (auto-configured)
- API keys env: `AI_DRIFT_API_KEYS=key1:user1:tenant1:read|write,key2:user2:tenant2`

**Assigns to conn**: `:current_user`, `:api_scopes`, `:tenant_id`

**Error**: `401 Unauthorized` with `{"error": "Unauthorized", "message": "...", "timestamp": "..."}`

### Rate Limiter (`AiDriftWeb.Plugs.RateLimiter`)

**File**: `apps/ai_drift_web/lib/ai_drift_web/plugs/rate_limiter.ex`

Token bucket algorithm per IP/user/combined key.

| Pipeline | Requests/min | Burst Size | Key Type |
|----------|-------------|------------|----------|
| `:api` | 60 | 10 | `:combined` |
| `:api_high_rate` | 300 | 50 | `:combined` |

**Response Headers**: `X-RateLimit-Limit`, `X-RateLimit-Remaining`, `X-RateLimit-Reset`, `Retry-After` (on 429)

**Error**: `429 Too Many Requests` with `{"error": "Too Many Requests", "retry_after": N}`

**Disable**: `AI_DRIFT_RATE_LIMITING=false`

---

## 2. Health Check

### `GET /health` - Basic Health

**Controller**: `AiDriftWeb.HealthController.index/2`
**File**: `apps/ai_drift_web/lib/ai_drift_web/controllers/health_controller.ex:12`
**Pipeline**: `:api`
**Auth**: Required (via api pipeline)

**Response** `200 OK`:
```json
{
  "status": "healthy",
  "service": "ai_drift_web",
  "version": "1.0.0",
  "timestamp": "2026-02-05T10:00:00Z"
}
```

**Backend**: None (static response)

---

## 3. Events API

### `POST /api/v1/events` - Ingest Events

**Controller**: `AiDriftWeb.EventController.create/2`
**File**: `apps/ai_drift_web/lib/ai_drift_web/controllers/event_controller.ex:27`
**OpenApiSpex**: Summary "Ingest events", Schema `EventApi.EventRequest` -> `EventApi.EventResponse`

**Request Body**:
```json
{
  "events": [
    {
      "event_type": "inference",        // Required: inference|decision|feedback|baseline|drift
      "system_id": "model-v2",          // Required
      "tenant_id": "tenant-123",        // Optional (auto from auth header)
      "timestamp": "2026-02-05T10:00:00Z", // Optional (auto-generated)
      "confidence": 0.92,               // Optional: 0.0-1.0
      "payload": {"prediction": 0.85},  // Required: arbitrary JSON
      "features": {},                   // Optional
      "metadata": {}                    // Optional
    }
  ]
}
```

**Backend Chain**:
1. `AiDrift.Auth.RBAC.enforce_resource!/3` - Permission check
2. `AiDrift.Audit.Logger.log_api_call/1` - Audit logging
3. `AiDrift.Ingestion.EventProcessor.process_batch/1` - Batch processing (validate, tenant-isolate, store, extract features, broadcast to detection pipeline)

**Response** `200 OK`:
```json
{
  "success": true,
  "processed": 5,
  "failed": 0,
  "event_ids": ["uuid-1", "uuid-2", "..."],
  "errors": []
}
```

**Errors**: `422` (validation failed), `500` (processing error)

---

### `GET /api/v1/events` - List Events

**Controller**: `AiDriftWeb.EventController.index/2`
**File**: `apps/ai_drift_web/lib/ai_drift_web/controllers/event_controller.ex:118`
**OpenApiSpex**: Summary "List events", Schema -> `EventApi.EventList`

**Query Parameters**:
| Param | Type | Default | Description |
|-------|------|---------|-------------|
| `page` | integer | 1 | Page number |
| `per_page` | integer | 50 (max 100) | Items per page |
| `system_id` | string | - | Filter by system |
| `event_type` | string | - | Filter by type |

**Backend**: Direct Ecto query on `AiDrift.Core.Event` (tenant scoped via auth)

**Response** `200 OK`:
```json
{
  "events": [
    {
      "id": "uuid",
      "event_type": "inference",
      "system_id": "model-v2",
      "tenant_id": "tenant-123",
      "timestamp": "2026-02-05T10:00:00Z",
      "confidence": 0.92,
      "payload": {},
      "features": {},
      "inserted_at": "2026-02-05T10:00:01Z"
    }
  ],
  "meta": {
    "total": 150,
    "page": 1,
    "per_page": 50,
    "total_pages": 3
  }
}
```

---

### `GET /api/v1/events/:id` - Get Event Details

**Controller**: `AiDriftWeb.EventController.show/2`
**File**: `apps/ai_drift_web/lib/ai_drift_web/controllers/event_controller.ex:217`
**OpenApiSpex**: Summary "Get event details"

**Path Params**: `id` (UUID, required)

**Backend**: `AiDrift.Repo.get_by/2` (tenant scoped)

**Response** `200 OK`: Full event object
**Errors**: `404` (not found), `500`

---

## 4. Baselines API

### `POST /api/v1/baselines` - Create Baseline

**Controller**: `AiDriftWeb.BaselineController.create/2`
**File**: `apps/ai_drift_web/lib/ai_drift_web/controllers/baseline_controller.ex:29`
**OpenApiSpex**: Schema `BaselineApi.BaselineRequest` -> `BaselineApi.BaselineResponse`

**Request Body**:
```json
{
  "system_id": "model-v2",
  "tenant_id": "tenant-123",
  "baseline_type": "rolling",   // initial|rolling|seasonal
  "start_date": "2026-01-01",   // Optional
  "end_date": "2026-02-01"      // Optional
}
```

**Backend Chain** (varies by `baseline_type`):
- **initial**: `BaselineManager.compute_initial_baseline/1` (30-day historical data)
- **seasonal**: `BaselineManager.detect_seasonal_patterns/1` (52-week lookback)
- **rolling**: `EventStore.get_events/3` -> `BaselineManager.compute_baseline/1` -> `BaselineStore.store_baseline/1` (7-day window)

**Response** `200 OK`:
```json
{
  "baseline": {
    "id": "uuid",
    "system_id": "model-v2",
    "tenant_id": "tenant-123",
    "baseline_type": "rolling",
    "statistics": {
      "mean": 0.85,
      "std": 0.05,
      "min": 0.72,
      "max": 0.98,
      "percentiles": {"p25": 0.82, "p50": 0.86, "p75": 0.90, "p95": 0.95}
    },
    "event_count": 1500,
    "start_date": "2026-01-25T00:00:00Z",
    "end_date": "2026-02-01T00:00:00Z",
    "created_at": "2026-02-01T00:00:00Z"
  },
  "message": "Baseline created successfully"
}
```

**Errors**: `422` (missing params, creation failed)

---

### `GET /api/v1/baselines` - List Baselines

**Controller**: `AiDriftWeb.BaselineController.index/2`
**File**: `apps/ai_drift_web/lib/ai_drift_web/controllers/baseline_controller.ex:101`

**Query Parameters**:
| Param | Type | Default | Description |
|-------|------|---------|-------------|
| `tenant_id` | string | Required (or X-Tenant-Id header) | Tenant filter |
| `system_id` | string | - | Filter by system |
| `baseline_type` | string | - | initial/rolling/seasonal |
| `limit` | integer | 100 | Max items |
| `offset` | integer | 0 | Offset |

**Backend**: `BaselineStore.list_baselines/2`

**Errors**: `400` (missing tenant_id), `500`

---

### `GET /api/v1/baselines/:id` - Get Baseline Details

**Controller**: `AiDriftWeb.BaselineController.show/2`
**File**: `apps/ai_drift_web/lib/ai_drift_web/controllers/baseline_controller.ex:156`

**Headers Required**: `X-Tenant-Id`
**Backend**: `BaselineStore.get_baseline/2`

**Errors**: `400` (missing tenant_id), `404`, `500`

---

## 5. Drift Detection API

### `POST /api/v1/drift/analyze` - Analyze Drift

**Controller**: `AiDriftWeb.DriftController.analyze/2`
**File**: `apps/ai_drift_web/lib/ai_drift_web/controllers/drift_controller.ex:29`
**OpenApiSpex**: Schema `DriftApi.DriftAnalysisRequest` -> `DriftApi.DriftAnalysisResponse`

**Request Body**:
```json
{
  "system_id": "model-v2",
  "tenant_id": "tenant-123",
  "algorithm": "auto",           // auto|ks_test|psi|jensen_shannon|wasserstein|anderson_darling
  "start_time": "2026-01-01T00:00:00Z",  // Optional
  "end_time": "2026-02-01T00:00:00Z",    // Optional
  "min_confidence": 0.0          // Optional: filter threshold
}
```

**Backend Chain**:
1. `validate_analyze_params/1` - Validates required fields
2. `EventStore.get_events/4` - Fetches events for time window
3. `BaselineManager.get_baseline/2` or `compute_initial_baseline/1` - Ensures baseline exists
4. `DriftDetector.detect/3` - Multi-algorithm ensemble detection:
   - **KS Test** (Kolmogorov-Smirnov): Distribution comparison, O(n log n)
   - **PSI** (Population Stability Index): Categorical drift, O(n)
   - **Jensen-Shannon**: Symmetric KL divergence, O(n)
   - **Wasserstein**: Optimal transport distance, O(n log n)
   - **Anderson-Darling**: Tail-sensitive testing, O(n log n)
5. `generate_recommendations/1` - Confidence-based recommendations

**Response** `200 OK`:
```json
{
  "detection": {
    "id": "uuid",
    "system_id": "model-v2",
    "tenant_id": "tenant-123",
    "detected": true,
    "magnitude": 0.45,
    "confidence": 0.97,
    "algorithm": "ks_test",
    "details": {
      "statistic": 0.234,
      "p_value": 0.001,
      "threshold": 0.05
    },
    "detected_at": "2026-02-05T10:00:00Z"
  },
  "recommendations": [
    "Significant drift detected - review model performance",
    "Consider retraining with recent data"
  ]
}
```

**Errors**: `422` (no baseline, insufficient data, validation error)

---

### `GET /api/v1/drift/detections` - List Drift Detections

**Controller**: `AiDriftWeb.DriftController.index/2`
**File**: `apps/ai_drift_web/lib/ai_drift_web/controllers/drift_controller.ex:200`

**Query Parameters**:
| Param | Type | Default | Description |
|-------|------|---------|-------------|
| `tenant_id` | string | Required (or auth) | Tenant filter |
| `system_id` | string | - | Filter by system |
| `detected` | boolean | - | Filter by detection status |
| `severity` | string | - | Filter by severity |
| `start_time` | ISO8601 | - | Time range start |
| `end_time` | ISO8601 | - | Time range end |
| `limit` | integer | 100 (max 1000) | Max items |
| `offset` | integer | 0 | Offset |

**Backend**: `DriftDetectionStore.get_detections/2`

**Errors**: `400` (missing tenant_id), `500`

---

## 6. Risk Assessment API

### `GET /api/v1/risk` - Get Current Risk Score

**Controller**: `AiDriftWeb.RiskController.show/2`
**File**: `apps/ai_drift_web/lib/ai_drift_web/controllers/risk_controller.ex:32`
**OpenApiSpex**: Schema -> `RiskApi.RiskScore`

**Query Parameters**:
| Param | Type | Required | Description |
|-------|------|----------|-------------|
| `system_id` | string | Yes | System to assess |
| `tenant_id` | string | Yes (or X-Tenant-Id) | Tenant |

**Backend Chain**:
1. `RiskScoreStore.get_current_risk/2` - Check for recent (< 1 hour) cached score
2. If stale: `DriftDetectionStore.get_recent_detections/2` -> `RiskScorer.calculate_risk/3`
3. `RiskScoreStore.store_risk_score/1` - Cache new score

**Risk Scoring Weights**:
| Component | Weight | Description |
|-----------|--------|-------------|
| Drift Magnitude | 30% | Size of detected drift |
| Confidence Impact | 25% | Effect on model confidence |
| Temporal Risk | 20% | Time-based risk factors (sudden/gradual/cyclic) |
| Business Impact | 15% | Financial/operational impact |
| Data Quality | 10% | Input data quality |

**Severity Levels**: `critical` (>=0.9), `high` (>=0.7), `medium` (>=0.5), `low` (>=0.3), `negligible` (<0.3)

**Response** `200 OK`:
```json
{
  "risk_score": {
    "id": "uuid",
    "system_id": "model-v2",
    "tenant_id": "tenant-123",
    "score": 0.72,
    "severity": "high",
    "components": [
      {"name": "drift_magnitude", "score": 0.8, "weight": 0.3, "evidence": ["..."]},
      {"name": "confidence_impact", "score": 0.6, "weight": 0.25, "evidence": ["..."]},
      {"name": "temporal_risk", "score": 0.7, "weight": 0.2, "evidence": ["..."]},
      {"name": "business_impact", "score": 0.5, "weight": 0.15, "evidence": ["..."]},
      {"name": "data_quality", "score": 0.3, "weight": 0.1, "evidence": ["..."]}
    ],
    "recommendations": ["Investigate model performance", "Review data pipeline"],
    "calculated_at": "2026-02-05T10:00:00Z"
  }
}
```

**Errors**: `400` (missing params), `500`

---

### `GET /api/v1/risk/history` - Risk Score History

**Controller**: `AiDriftWeb.RiskController.index/2`
**File**: `apps/ai_drift_web/lib/ai_drift_web/controllers/risk_controller.ex:105`

**Query Parameters**:
| Param | Type | Default | Description |
|-------|------|---------|-------------|
| `tenant_id` | string | Required | Tenant |
| `system_id` | string | - | Filter by system |
| `severity` | string | - | Filter by severity |
| `start_time` | ISO8601 | - | Time range start |
| `end_time` | ISO8601 | - | Time range end |
| `limit` | integer | 100 | Max items |
| `offset` | integer | 0 | Offset |

**Backend**: `RiskScoreStore.list_risk_scores/2` + `RiskScoreStore.get_statistics/2`

**Response** `200 OK`:
```json
{
  "risk_scores": [...],
  "statistics": {
    "average_score": 0.45,
    "max_score": 0.89,
    "trend": "increasing"
  }
}
```

---

## 7. Analytics API

### `GET /api/v1/analytics/trends` - Get Trend Data

**Controller**: `AiDriftWeb.AnalyticsController.trends/2`
**File**: `apps/ai_drift_web/lib/ai_drift_web/controllers/analytics_controller.ex:33`
**OpenApiSpex**: Schema -> `AnalyticsApi.TrendData`

**Query Parameters**:
| Param | Type | Required | Description |
|-------|------|----------|-------------|
| `system_id` | string | Yes | System |
| `tenant_id` | string | Yes | Tenant |
| `metric` | string | Yes | confidence/prediction/drift_magnitude/event_rate |
| `start_date` | ISO8601 | No | Start date |
| `end_date` | ISO8601 | No | End date |

**Backend**: `AiDrift.Analytics.Engine.calculate_trends/1`

**Response** `200 OK`:
```json
{
  "system_id": "model-v2",
  "tenant_id": "tenant-123",
  "metric": "confidence",
  "data_points": [
    {"timestamp": "2026-02-01T00:00:00Z", "value": 0.92, "count": 150}
  ],
  "trend": "stable",
  "statistics": {"mean": 0.91, "std": 0.03, "slope": -0.001}
}
```

**Errors**: `400` (missing params, invalid date format), `500`

---

### `GET /api/v1/analytics/distribution` - Get Distribution Data

**Controller**: `AiDriftWeb.AnalyticsController.distribution/2`
**File**: `apps/ai_drift_web/lib/ai_drift_web/controllers/analytics_controller.ex:90`
**OpenApiSpex**: Schema -> `AnalyticsApi.DistributionData`

**Query Parameters**: `system_id` (required), `tenant_id` (required), `metric` (required)

**Backend**: `AiDrift.Analytics.Engine.calculate_distribution/1`

**Response** `200 OK`:
```json
{
  "system_id": "model-v2",
  "metric": "confidence",
  "histogram": [
    {"bin_start": 0.8, "bin_end": 0.85, "count": 120, "frequency": 0.24}
  ],
  "percentiles": {"p25": 0.82, "p50": 0.86, "p75": 0.90, "p95": 0.95},
  "statistics": {
    "mean": 0.86,
    "median": 0.86,
    "std": 0.05,
    "skewness": -0.3,
    "kurtosis": 2.8
  }
}
```

---

## 8. Alerts API

### `POST /api/v1/alerts` - Configure Alert

**Controller**: `AiDriftWeb.AlertController.create/2`
**File**: `apps/ai_drift_web/lib/ai_drift_web/controllers/alert_controller.ex:27`
**OpenApiSpex**: Schema `AlertApi.AlertRequest` -> `AlertApi.AlertResponse`

**Request Body**:
```json
{
  "system_id": "model-v2",
  "tenant_id": "tenant-123",
  "alert_type": "drift_detected",   // drift_detected|high_risk|confidence_drop|anomaly
  "severity": "high",               // critical|high|medium|low
  "name": "High drift alert",
  "description": "Triggers on significant drift",
  "threshold": 0.7,
  "conditions": {},
  "webhook_url": "https://hooks.example.com/drift",
  "email_recipients": ["team@example.com"],
  "slack_channel": "#alerts",
  "enabled": true
}
```

**Backend**: `AiDrift.Alerting.AlertManager.create_alert/1`

**Response** `200 OK`:
```json
{
  "alert": {
    "id": "uuid",
    "system_id": "model-v2",
    "alert_type": "drift_detected",
    "severity": "high",
    "status": "pending",
    "threshold": 0.7,
    "created_at": "2026-02-05T10:00:00Z"
  },
  "message": "Alert configured successfully"
}
```

**Errors**: `422` (validation error)

---

### `GET /api/v1/alerts` - List Alerts

**Controller**: `AiDriftWeb.AlertController.index/2`
**File**: `apps/ai_drift_web/lib/ai_drift_web/controllers/alert_controller.ex:102`

**Query Parameters**: `system_id`, `tenant_id`, `severity`, `status` (all optional)

**Backend**: `AiDrift.Alerting.AlertManager.list_alerts/1`

---

### `GET /api/v1/alerts/:id` - Get Alert Details

**Controller**: `AiDriftWeb.AlertController.show/2`
**File**: `apps/ai_drift_web/lib/ai_drift_web/controllers/alert_controller.ex:156`

**Headers Required**: `X-Tenant-Id` or `tenant_id` query param
**Backend**: `AiDrift.Alerting.AlertManager.get_alert/2`

**Errors**: `400` (missing tenant_id), `404`

---

### `PUT /api/v1/alerts/:id` - Update Alert

**Controller**: `AiDriftWeb.AlertController.update/2`
**File**: `apps/ai_drift_web/lib/ai_drift_web/controllers/alert_controller.ex:235`

**Request Body**: Any alert fields to update + `status` (pending|sent|acknowledged|resolved)
**Headers Required**: `X-Tenant-Id` or `tenant_id` query param
**Backend**: `AiDrift.Alerting.AlertManager.update_alert/3`

**Errors**: `400` (missing tenant_id), `404`, `422`

---

## 9. Governance API

All governance endpoints implement the **HRAiME** (Human Rights and AI Monitoring in Employment) compliance framework.

### `GET /api/v1/governance/decisions` - List Decisions

**Controller**: `AiDriftWeb.GovernanceController.list_decisions/2`
**File**: `apps/ai_drift_web/lib/ai_drift_web/controllers/governance_controller.ex:28`

**Query Parameters**: `tenant_id` (default "default")
**Backend**: `AiDrift.Governance.DecisionRegistry.list_systems/1`

**Response** `200 OK`:
```json
{
  "data": [
    {
      "id": "uuid",
      "model_id": "hiring-model-v3",
      "decision_type": "hiring",
      "confidence_score": 0.87,
      "risk_level": "medium",
      "compliance_status": "compliant"
    }
  ],
  "meta": {"count": 42}
}
```

---

### `POST /api/v1/governance/decisions` - Create Decision

**Controller**: `AiDriftWeb.GovernanceController.create_decision/2`
**File**: `apps/ai_drift_web/lib/ai_drift_web/controllers/governance_controller.ex:57`

**Request Body**:
```json
{
  "tenant_id": "default",
  "model_id": "hiring-model-v3",
  "decision_type": "hiring",           // hiring|screening|scoring|recommendation|classification
  "confidence_score": 0.87,            // 0.0-1.0
  "intent_classification": {},
  "timing_context": {},
  "metadata": {}
}
```

**Backend**: `AiDrift.Governance.DecisionRegistry.register_system/2`

**Response** `201 Created`: `{"data": {...}}`
**Errors**: `422`

---

### `GET /api/v1/governance/decisions/:id` - Get Decision

**Controller**: `AiDriftWeb.GovernanceController.get_decision/2`
**File**: `apps/ai_drift_web/lib/ai_drift_web/controllers/governance_controller.ex:87`

**Backend**: `AiDrift.Governance.DecisionRegistry.get_system/1`

**Errors**: `404`, `400`

---

### `GET /api/v1/governance/non-conclusions` - List Non-Conclusions

**Controller**: `AiDriftWeb.GovernanceController.list_non_conclusions/2`
**File**: `apps/ai_drift_web/lib/ai_drift_web/controllers/governance_controller.ex:115`

Non-conclusions define what the system explicitly does NOT do (HRAiME compliance):
- NO individual behavior analysis
- NO performance evaluation
- NO intent/motivation inference
- NO predictions about individuals
- NO causal relationships
- NO value judgments

**Backend**: `AiDrift.Governance.NonConclusionRegistry.list_non_conclusions/1`

**Response** `200 OK`:
```json
{
  "data": [
    {
      "id": "nc_001",
      "category": "behavioral",
      "statement": "This system does not analyze individual behavior",
      "rationale": "HRAiME compliance - no individual evaluation",
      "active": true
    }
  ],
  "meta": {"count": 6}
}
```

---

### `POST /api/v1/governance/non-conclusions` - Create Non-Conclusion

**Controller**: `AiDriftWeb.GovernanceController.create_non_conclusion/2`
**File**: `apps/ai_drift_web/lib/ai_drift_web/controllers/governance_controller.ex:142`

**Request Body**:
```json
{
  "category": "behavioral",  // behavioral|performance|intent|predictive|causal|evaluative|discriminative
  "statement": "Does not analyze individual behavior",
  "rationale": "HRAiME compliance requirement",
  "examples": ["Example boundary case"],
  "legal_reference": "EU AI Act Article 6"
}
```

**Backend**: `AiDrift.Governance.NonConclusionRegistry.register_non_conclusion/2` (takes `category` atom + `attrs` map)

**Response** `201 Created`: `{"data": {...}}`
**Errors**: `422`

---

### `POST /api/v1/governance/intent/classify` - Classify Intent

**Controller**: `AiDriftWeb.GovernanceController.classify_intent/2`
**File**: `apps/ai_drift_web/lib/ai_drift_web/controllers/governance_controller.ex:171`

**Request Body**:
```json
{
  "event_data": {
    "drift_type": "distribution_shift",
    "magnitude": 0.45,
    "system_id": "model-v2"
  },
  "context": {}
}
```

**Backend**: `AiDrift.Governance.IntentClassifier.classify_intent/2`

**Intent Categories**:
- `routine_maintenance` - Regular updates, retraining
- `performance_optimization` - Accuracy improvements
- `policy_change` - Business rule updates
- `emergency_response` - Critical fixes
- `regulatory_compliance` - Compliance changes
- `data_distribution_shift` - Natural drift
- `unclassified` - Requires review

**Response** `200 OK`:
```json
{
  "data": {
    "category": "performance_optimization",
    "confidence": 0.85,
    "notification_priority": "medium",
    "requires_review": false
  }
}
```

---

### `GET /api/v1/governance/risk-accumulation` - Get Risk Accumulation

**Controller**: `AiDriftWeb.GovernanceController.get_risk_accumulation/2`
**File**: `apps/ai_drift_web/lib/ai_drift_web/controllers/governance_controller.ex:201`

**Query Parameters**: `system_id` (optional), `time_window` (default "24h")

**Backend**: `AiDrift.Governance.RiskAccumulation.get_accumulated_risk/1`

Tracks cumulative risk with exponential decay across 4 time windows (1h, 24h, 7d, 30d).

**Response** `200 OK`:
```json
{
  "data": {
    "system_id": "model-v2",
    "compound_score": 0.45,
    "velocity": 0.02,
    "trend": "increasing",
    "windows": {
      "1h": {"score": 0.3, "events": 5},
      "24h": {"score": 0.45, "events": 23},
      "7d": {"score": 0.4, "events": 89},
      "30d": {"score": 0.35, "events": 312}
    }
  },
  "meta": {"time_window": "24h"}
}
```

---

### `GET /api/v1/governance/timing/:decision_id` - Get Timing Context

**Controller**: `AiDriftWeb.GovernanceController.get_timing_context/2`
**File**: `apps/ai_drift_web/lib/ai_drift_web/controllers/governance_controller.ex:233`

**Path Params**: `decision_id` (string)

**Backend**: `AiDrift.Governance.TimingContext.get_queue_status/0`

Returns notification queue status (pending count, next batch time, priority breakdown).

**Response** `200 OK`:
```json
{
  "data": {
    "pending_count": 3,
    "next_batch_time": "2026-02-05T10:30:00Z",
    "by_priority": {"critical": 1, "high": 1, "medium": 1},
    "oldest_pending": "2026-02-05T09:45:00Z"
  }
}
```

---

### `POST /api/v1/governance/narrative` - Generate Narrative

**Controller**: `AiDriftWeb.GovernanceController.generate_narrative/2`
**File**: `apps/ai_drift_web/lib/ai_drift_web/controllers/governance_controller.ex:257`

Generates human-readable, legally defensible narratives (facts-only, no speculation).

**Request Body**:
```json
{
  "event_data": {"drift_event": "..."},
  "narrative_type": "executive",  // executive_summary|technical_report|compliance_documentation|incident_report|trend_analysis
  "context": {}
}
```

**Backend**: `AiDrift.Governance.NarrativeGenerator.generate_narrative/3`

**Response** `200 OK`:
```json
{
  "data": {
    "id": "narr_uuid",
    "title": "AI System Drift Report",
    "sections": [...],
    "evidence_references": [...],
    "confidence_statement": "Based on 312 observed events",
    "limitations": ["Does not assess individual performance"]
  }
}
```

---

### `POST /api/v1/governance/alerts/route` - Route Alert

**Controller**: `AiDriftWeb.GovernanceController.route_alert/2`
**File**: `apps/ai_drift_web/lib/ai_drift_web/controllers/governance_controller.ex:285`

Routes governance alerts to appropriate stakeholders based on role and severity.

**Request Body**:
```json
{
  "alert_type": "risk_threshold_breach",
  "severity_level": "high",        // low|medium|high|critical
  "data": {"system_id": "model-v2", "score": 0.85},
  "recipients": ["risk_manager", "technical_lead"],
  "channels": ["email", "slack"]    // email|slack|webhook|sms
}
```

**Backend**: `AiDrift.Governance.AlertRouter.route_alert/1`

**Alert Routing Roles**:
| Role | Responsibilities |
|------|-----------------|
| Executive | Critical issues only |
| Compliance Officer | Regulatory matters |
| Risk Manager | High severity events |
| Technical Lead | All drift events |
| Data Scientist | Technical details |
| Auditor | Read-only access |
| Operations | Operational alerts |

**Response** `200 OK`:
```json
{
  "data": {
    "alert_id": "alert_uuid",
    "routed_to": ["risk_manager", "technical_lead"]
  }
}
```

---

## 10. OpenAPI / Swagger

### `GET /api/drift/openapi` - OpenAPI 3.0 JSON Specification

**Controller**: `AiDriftWeb.OpenApiController.spec/2` (custom, replaces `OpenApiSpex.Plug.RenderSpec`)
**File**: `apps/ai_drift_web/lib/ai_drift_web/controllers/openapi_controller.ex:15`
**Pipeline**: `:api`

Post-processes the OpenAPI spec to convert Elixir module name strings (e.g. `"Elixir.AiDriftWeb.Schemas.AlertApi.Alert"`) into proper `$ref` objects (`{"$ref": "#/components/schemas/Alert"}`).

---

### `GET /api/drift/docs` - Swagger UI

**Controller**: `OpenApiSpex.Plug.SwaggerUI`
**Pipeline**: `:browser`

Interactive API documentation. Points to `/api/drift/openapi` for spec.

---

## 11. LiveView Dashboards

All dashboards use Phoenix.PubSub for real-time updates.

### `/drift` - Main Dashboard (`AiDriftWeb.DashboardLive`)

**File**: `apps/ai_drift_web/lib/ai_drift_web/live/dashboard_live.ex`
**Refresh**: 5s periodic + PubSub real-time
**PubSub Topics**: `drift:#{tenant_id}`, `alerts:#{tenant_id}`, `risk:#{tenant_id}`

**Features**:
- 4 metric cards: Active Systems, Drift Events (24h), Avg Risk Score, Critical Alerts
- Drift Detection Timeline chart (24h)
- Risk Score Distribution chart
- Recent Drifts table with detail view
- Risk Summary (overall score, trend, top risks)
- Active Alerts list
- Time range selector (1h, 24h, 7d, 30d)
- System selector dropdown

**User Events**: `change_time_range`, `select_system`, `view_drift`

---

### `/drift/analysis` - Drift Analysis (`AiDriftWeb.DriftDashboardLive`)

**File**: `apps/ai_drift_web/lib/ai_drift_web/live/drift_dashboard_live.ex`
**Refresh**: 5s + PubSub
**PubSub Topics**: `drift:#{tenant_id}`, `drift:metrics:#{tenant_id}`

**Features**:
- 3 metric cards: KL Divergence, PSI Score, Active Alerts
- Confidence Trend chart (30-day, with JS hook `ConfidenceChart`)

---

### `/drift/alerts` - Alert Management (`AiDriftWeb.AlertDashboardLive`)

**File**: `apps/ai_drift_web/lib/ai_drift_web/live/alert_dashboard_live.ex`
**Refresh**: 10s (stats) + PubSub
**PubSub Topics**: `alerts:#{tenant_id}`, `drift:#{tenant_id}`

**Features**:
- 4 stat cards: Total Alerts, Critical, Unacknowledged, Resolved (24h)
- Severity filter dropdown
- System filter text input
- Active Alerts list (scrollable, max 50)
- Recent Alert History table with severity/status badges

**User Events**: `filter_severity`, `filter_system`, `clear_filters`, `acknowledge_alert`

---

### `/drift/governance` - Governance Dashboard (`AiDriftWeb.GovernanceDashboardLive`)

**File**: `apps/ai_drift_web/lib/ai_drift_web/live/governance_dashboard_live.ex`
**Refresh**: 5s + PubSub
**PubSub Topics**: `governance:updates`

**Features**:
- 4 key metrics: Total Decisions, Compliance Rate, Risk Score, Non-Conclusions
- Risk Accumulation Trend Chart (24h canvas with JS hook `RiskTrendChart`)
- Recent Decisions list
- Non-Conclusions Pending Review (with "Review" buttons)
- Model Performance Matrix (6 columns: Model, Decisions/24h, Confidence, Risk, Non-Conclusion Rate, Status)
- Active Alerts panel

**User Events**: `review_non_conclusion`, `dismiss_alert`

---

### `/drift/jobs` - Background Jobs (`AiDriftWeb.JobsLive`)

**File**: `apps/ai_drift_web/lib/ai_drift_web/live/jobs_live.ex`
**Refresh**: 5s + Oban telemetry events

**Features**:
- 6 overview cards: Total, Completed, Failed, Executing, Available, Scheduled
- Queue Status with progress bars
- Manual triggers: TTL Cleanup, Recompute Baselines, Manage Partitions
- Tabbed tables: Recent Jobs, Failed Jobs (with Retry), Scheduled Jobs (with Cancel)

**User Events**: `select_tab`, `retry_job`, `cancel_job`, `run_ttl_cleanup`, `run_baseline_recompute`, `run_partition_manager`

**Oban Integration**: Direct SQL queries on `oban_jobs` table for stats

---

### Standalone-Only Routes (Additional)

The standalone app (`ai_drift_standalone`) adds these extra LiveView routes:

| Route | LiveView | Live Action |
|-------|----------|-------------|
| `/` | DashboardLive | `:index` |
| `/drift/analysis/:id` | DriftDashboardLive | `:show` |
| `/drift/governance/decisions` | GovernanceDashboardLive | `:decisions` |
| `/drift/governance/risk` | GovernanceDashboardLive | `:risk` |
| `/drift/alerts/:id` | AlertDashboardLive | `:show` |
| `/dashboard` | Phoenix LiveDashboard | (metrics, ecto_repos) |

---

## 12. Schemas Reference

All schemas are defined in `apps/ai_drift_web/lib/ai_drift_web/schemas/` using OpenApiSpex.

### Event Schemas (`EventApi`)
| Schema | Key Fields |
|--------|-----------|
| `Event` | id, event_type (inference/decision/feedback/baseline/drift), system_id, tenant_id, timestamp, confidence (0-1), payload, features |
| `EventRequest` | events (array of event objects) |
| `EventResponse` | success, processed, failed, event_ids, errors |
| `EventList` | events, meta (pagination) |

### Baseline Schemas (`BaselineApi`)
| Schema | Key Fields |
|--------|-----------|
| `Baseline` | id, system_id, tenant_id, baseline_type (initial/rolling/seasonal), statistics (mean/std/min/max/percentiles), event_count, dates |
| `BaselineRequest` | system_id, tenant_id, baseline_type, start_date, end_date |
| `BaselineResponse` | baseline, message |

### Drift Schemas (`DriftApi`)
| Schema | Key Fields |
|--------|-----------|
| `DriftDetection` | id, detected (bool), magnitude (0-1), confidence (0-1), algorithm (ks_test/psi/jensen_shannon/wasserstein/anderson_darling), details (statistic/p_value/threshold) |
| `DriftAnalysisRequest` | system_id, tenant_id, algorithm, baseline_id, window_size |
| `DriftAnalysisResponse` | detection, recommendations |

### Risk Schemas (`RiskApi`)
| Schema | Key Fields |
|--------|-----------|
| `RiskScore` | id, score (0-1), severity (critical/high/medium/low/negligible), components (array), recommendations |
| `RiskComponent` | name, score, weight, evidence |

### Alert Schemas (`AlertApi`)
| Schema | Key Fields |
|--------|-----------|
| `Alert` | id, alert_type (drift_detected/high_risk/confidence_drop/anomaly), severity, status (pending/sent/acknowledged/resolved), threshold, actual_value, webhook_url |
| `AlertRequest` | system_id, tenant_id, alert_type, severity, threshold, webhook_url |
| `AlertResponse` | alert, message |

### Analytics Schemas (`AnalyticsApi`)
| Schema | Key Fields |
|--------|-----------|
| `TrendData` | metric (confidence/prediction/drift_magnitude/event_rate), data_points, trend (increasing/decreasing/stable/volatile), statistics |
| `DistributionData` | histogram (bins), percentiles, statistics (mean/median/std/skewness/kurtosis) |

### Governance Schemas (`GovernanceSchemas`)
| Schema | Key Fields |
|--------|-----------|
| `Decision` | model_id, decision_type (hiring/screening/scoring/recommendation/classification), confidence_score, risk_level, compliance_status |
| `NonConclusion` | decision_id, uncertainty_type (low_confidence/ambiguous_input/conflicting_signals/out_of_distribution), uncertainty_score, missing_context, human_review_required, escalation_level |
| `RiskAccumulation` | total_decisions, accumulated_risk_score, average_confidence, non_conclusion_rate, risk_trends |
| `IntentClassification` | intent_type (informational/decisional/discriminatory/evaluative), confidence_score, compliance_implications, recommended_guardrails |
| `TimingContext` | decision_id, processing_duration_ms, business_context, temporal_patterns |
| `Narrative` | content, narrative_type, audience, key_points, compliance_statements, evidence_references |
| `AlertRoute` | route_type, severity_level, recipients, channels, delivery_status |

### Common Schemas
| Schema | Key Fields |
|--------|-----------|
| `ErrorResponse` | error.code, error.message, error.details |
| `PaginationMeta` | total, page, per_page, total_pages |

---

## 13. Backend Module Map

### Processing Pipeline

```
HTTP Request
  -> APIAuth Plug (authentication)
  -> RateLimiter Plug (token bucket)
  -> Controller (validation, formatting)
  -> Backend Module (business logic)
  -> Storage (Ecto/ETS/PubSub)
  -> Response JSON
```

### Controller -> Backend Mapping

| Controller | Backend Module | GenServer |
|-----------|---------------|-----------|
| EventController | `AiDrift.Ingestion.EventProcessor` | Yes (batch buffer, auto-flush at 1000 events or 100ms) |
| BaselineController | `AiDrift.Detection.BaselineManager` | Yes (initial/rolling/seasonal baselines) |
| DriftController | `AiDrift.Detection.DriftDetector` | Yes (multi-algorithm ensemble) |
| RiskController | `AiDrift.Risk.RiskScorer` | Yes (weighted multi-dimensional scoring with decay) |
| AnalyticsController | `AiDrift.Analytics.Engine` | Yes (trends, distributions) |
| AlertController | `AiDrift.Alerting.AlertManager` | Yes (CRUD + notifications) |
| GovernanceController | Multiple governance modules | Yes (7 GenServers) |

### Governance Backend Modules

| Module | GenServer | Purpose |
|--------|-----------|---------|
| `AiDrift.Governance.DecisionRegistry` | Yes | System identity, lifecycle, audit trail |
| `AiDrift.Governance.IntentClassifier` | Yes | Drift event intent categorization (7 categories) |
| `AiDrift.Governance.RiskAccumulation` | Yes | Cumulative risk tracking with decay (4 windows) |
| `AiDrift.Governance.TimingContext` | Yes | Notification scheduling (business hours, quiet periods) |
| `AiDrift.Governance.NarrativeGenerator` | Yes | Human-readable governance reports (5 types) |
| `AiDrift.Governance.NonConclusionRegistry` | Yes | Explicit boundary definitions (7 categories) |
| `AiDrift.Governance.AlertRouter` | Yes | Role-based stakeholder notification (7 roles) |

### Storage Modules

| Module | Purpose |
|--------|---------|
| `AiDrift.Storage.EventStore` | Event persistence and retrieval |
| `AiDrift.Storage.BaselineStore` | Baseline persistence |
| `AiDrift.Storage.DriftDetectionStore` | Drift detection results |
| `AiDrift.Storage.RiskScoreStore` | Risk score caching and history |
| `AiDrift.Repo` | Ecto repo (PostgreSQL) |

### Database Tables

| Table | Purpose |
|-------|---------|
| `ai_drift_events` | Event ingestion (partitioned by month) |
| `ai_drift_baselines` | Baseline storage |
| `ai_drift_detections` | Drift detection records |
| `ai_drift_risk_scores` | Risk score calculations |
| `ai_drift_alerts` | Alert management |
| `ai_drift_audit_trail` | Compliance audit logging |
| `ai_drift_lineage` | Governance tracking |
| `oban_jobs` | Background job queue (Oban) |

### Feature Extraction (`AiDrift.Features.Extractor`)

Extracts 4 feature dimensions from events:

| Dimension | Features | Weight |
|-----------|----------|--------|
| Statistical | mean, std, skewness, kurtosis, percentiles, range | 0.25 (mean) |
| Content | unique_values, entropy, complexity, patterns | 0.10 (entropy) |
| Confidence | avg, min, max, variance, distribution | 0.30 (avg) |
| Temporal | event_rate, variance, trend, seasonality | 0.15 (variance) |

---

## Route Summary Table

| # | Method | Path | Controller.Action | Auth | Description |
|---|--------|------|------------------|------|-------------|
| 1 | GET | `/health` | HealthController.index | API | Basic health check |
| 2 | GET | `/api/drift/docs` | SwaggerUI | Browser | Interactive API docs |
| 3 | GET | `/api/drift/openapi` | OpenApiController.spec | API | OpenAPI 3.0 JSON |
| 4 | POST | `/api/v1/events` | EventController.create | API | Ingest events batch |
| 5 | GET | `/api/v1/events` | EventController.index | API | List events (paginated) |
| 6 | GET | `/api/v1/events/:id` | EventController.show | API | Get event details |
| 7 | POST | `/api/v1/baselines` | BaselineController.create | API | Create baseline |
| 8 | GET | `/api/v1/baselines` | BaselineController.index | API | List baselines |
| 9 | GET | `/api/v1/baselines/:id` | BaselineController.show | API | Get baseline details |
| 10 | POST | `/api/v1/drift/analyze` | DriftController.analyze | API | Run drift analysis |
| 11 | GET | `/api/v1/drift/detections` | DriftController.index | API | List drift detections |
| 12 | GET | `/api/v1/risk` | RiskController.show | API | Current risk score |
| 13 | GET | `/api/v1/risk/history` | RiskController.index | API | Risk score history |
| 14 | GET | `/api/v1/analytics/trends` | AnalyticsController.trends | API | Trend data |
| 15 | GET | `/api/v1/analytics/distribution` | AnalyticsController.distribution | API | Distribution data |
| 16 | POST | `/api/v1/alerts` | AlertController.create | API | Configure alert |
| 17 | GET | `/api/v1/alerts` | AlertController.index | API | List alerts |
| 18 | GET | `/api/v1/alerts/:id` | AlertController.show | API | Get alert details |
| 19 | PUT | `/api/v1/alerts/:id` | AlertController.update | API | Update alert |
| 20 | GET | `/api/v1/governance/decisions` | GovernanceController.list_decisions | API | List decisions |
| 21 | POST | `/api/v1/governance/decisions` | GovernanceController.create_decision | API | Create decision |
| 22 | GET | `/api/v1/governance/decisions/:id` | GovernanceController.get_decision | API | Get decision |
| 23 | GET | `/api/v1/governance/non-conclusions` | GovernanceController.list_non_conclusions | API | List non-conclusions |
| 24 | POST | `/api/v1/governance/non-conclusions` | GovernanceController.create_non_conclusion | API | Create non-conclusion |
| 25 | POST | `/api/v1/governance/intent/classify` | GovernanceController.classify_intent | API | Classify intent |
| 26 | GET | `/api/v1/governance/risk-accumulation` | GovernanceController.get_risk_accumulation | API | Risk accumulation |
| 27 | GET | `/api/v1/governance/timing/:decision_id` | GovernanceController.get_timing_context | API | Timing context |
| 28 | POST | `/api/v1/governance/narrative` | GovernanceController.generate_narrative | API | Generate narrative |
| 29 | POST | `/api/v1/governance/alerts/route` | GovernanceController.route_alert | API | Route alert |
| 30 | LIVE | `/drift` | DashboardLive | Browser | Main dashboard |
| 31 | LIVE | `/drift/analysis` | DriftDashboardLive | Browser | Drift analysis |
| 32 | LIVE | `/drift/alerts` | AlertDashboardLive | Browser | Alert management |
| 33 | LIVE | `/drift/governance` | GovernanceDashboardLive | Browser | Governance dashboard |
| 34 | LIVE | `/drift/jobs` | JobsLive | Browser | Background jobs |

**Total**: 29 REST endpoints + 5 LiveView dashboards = 34 routes

---

*AI Drift v0.2.0 | HRAiME Governance Compliant | 2026-02-05*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
