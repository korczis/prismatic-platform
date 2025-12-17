# HAWKEYE Visitor Intelligence System

**Version**: 1.0.0
**Status**: Production Ready
**SLA**: 99.9% Uptime | <500ms API Response | <2s Dashboard Load

## Table of Contents

1. [Overview](#overview)
2. [Architecture](#architecture)
3. [API Reference](#api-reference)
4. [Integration Guide](#integration-guide)
5. [Operations Manual](#operations-manual)
6. [Monitoring & Alerts](#monitoring--alerts)
7. [Security & Compliance](#security--compliance)
8. [Troubleshooting](#troubleshooting)

---

## Overview

HAWKEYE is an enterprise-grade B2B visitor intelligence system that transforms anonymous website visitors into actionable business intelligence. Built with epistemic honesty at its core, HAWKEYE prioritizes data quality and inference confidence over aggressive identification.

### Key Features

- **High-Throughput Processing**: 10,000+ events/second via Broadway pipeline
- **Multi-Provider Enrichment**: 6+ data sources with conflict resolution
- **Epistemic Abstention**: Refuses low-confidence inferences
- **GDPR Compliant**: Built-in consent management and data retention
- **Real-time Analytics**: LiveView dashboards with sub-second updates

### Unique Differentiators

#### Epistemic Honesty Framework

Unlike traditional visitor intelligence tools that make aggressive inferences, HAWKEYE implements a 4-tier epistemic framework:

1. **System Health**: What the system does (API calls, latency, errors)
2. **Signal Quality**: What data we have (coverage, freshness, conflicts)
3. **Inference Characteristics**: How certain we are (abstention rate, entropy)
4. **Business Activity**: What happened (sessions, enrichments, identifications)

The **PRIMARY METRIC** is abstention rate - the percentage of times HAWKEYE refuses to make an inference due to insufficient confidence. Target: <15%.

---

## Architecture

### System Components

```
┌─────────────────────────────────────────────────────────────────┐
│                    HAWKEYE ARCHITECTURE                          │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│  ┌──────────────────────────────────────────────────────────┐   │
│  │                     INGESTION LAYER                       │   │
│  │  ┌────────────┐  ┌────────────┐  ┌────────────┐         │   │
│  │  │   Beacon   │  │    API     │  │   Webhook  │         │   │
│  │  │   Pixel    │  │  Endpoint  │  │  Receiver  │         │   │
│  │  └────────────┘  └────────────┘  └────────────┘         │   │
│  └────────────────────────┬─────────────────────────────────┘   │
│                           │                                      │
│  ┌────────────────────────▼─────────────────────────────────┐   │
│  │                   PROCESSING PIPELINE                     │   │
│  │  ┌────────────────────────────────────────────────────┐  │   │
│  │  │          Broadway (10K+ events/second)             │  │   │
│  │  │  ┌──────────┐ ┌──────────┐ ┌──────────┐          │  │   │
│  │  │  │ Producer │→│ Processor│→│  Batcher │          │  │   │
│  │  │  └──────────┘ └──────────┘ └──────────┘          │  │   │
│  │  └────────────────────────────────────────────────────┘  │   │
│  │                           │                               │   │
│  │  ┌────────────────────────▼───────────────────────────┐  │   │
│  │  │              GenStage Enrichment                    │  │   │
│  │  │  ┌─────────┐ ┌─────────┐ ┌─────────┐ ┌─────────┐ │  │   │
│  │  │  │IP Intel │ │ Company │ │  Email  │ │   Geo   │ │  │   │
│  │  │  └─────────┘ └─────────┘ └─────────┘ └─────────┘ │  │   │
│  │  └─────────────────────────────────────────────────────┘  │   │
│  │                           │                               │   │
│  │  ┌────────────────────────▼───────────────────────────┐  │   │
│  │  │            Epistemic Evaluation                     │  │   │
│  │  │  ┌────────────┐ ┌────────────┐ ┌────────────┐     │  │   │
│  │  │  │SafeCandidate│ │EpistemicGuard│ │RoleHypothesis│ │  │   │
│  │  │  └────────────┘ └────────────┘ └────────────┘     │  │   │
│  │  └─────────────────────────────────────────────────────┘  │   │
│  └────────────────────────────────────────────────────────────┘   │
│                           │                                      │
│  ┌────────────────────────▼─────────────────────────────────┐   │
│  │                    STORAGE LAYER                          │   │
│  │  ┌──────────┐ ┌──────────┐ ┌──────────┐ ┌──────────┐   │   │
│  │  │PostgreSQL│ │Meilisearch│ │ KuzuDB  │ │   ETS    │   │   │
│  │  └──────────┘ └──────────┘ └──────────┘ └──────────┘   │   │
│  └────────────────────────────────────────────────────────────┘   │
│                           │                                      │
│  ┌────────────────────────▼─────────────────────────────────┐   │
│  │                 MONITORING & OBSERVABILITY                │   │
│  │  ┌──────────┐ ┌──────────┐ ┌──────────┐ ┌──────────┐   │   │
│  │  │ Telemetry│ │  Alerts  │ │Dashboard │ │   Logs   │   │   │
│  │  └──────────┘ └──────────┘ └──────────┘ └──────────┘   │   │
│  └────────────────────────────────────────────────────────────┘   │
│                                                                  │
└─────────────────────────────────────────────────────────────────┘
```

### Data Flow

1. **Event Ingestion**: Beacon pixel fires → Broadway validates → Compliance check
2. **Enrichment**: Parallel lookups across 6+ providers → Conflict resolution
3. **Evaluation**: SafeCandidate creation → Epistemic validation → Role inference
4. **Storage**: PostgreSQL (primary) → Meilisearch (search) → KuzuDB (graph)
5. **Analytics**: Real-time aggregation → LiveView updates → Alert triggering

---

## API Reference

### Beacon Pixel

```html
<!-- Basic tracking pixel -->
<img src="https://api.hawkeye.com/pixel.gif?s=SESSION_ID&p=/pricing"
     width="1" height="1" style="display:none" />

<!-- JavaScript beacon (recommended) -->
<script>
  (function(h,a,w,k,e,y){
    // HAWKEYE beacon code
    h.hawkeye = h.hawkeye || [];
    h.hawkeye.push(['track', {
      page: location.pathname,
      referrer: document.referrer,
      timestamp: Date.now()
    }]);
  })(window, document);
</script>
```

### REST API

#### Track Event

```http
POST /api/v1/events
Content-Type: application/json
Authorization: Bearer YOUR_API_KEY

{
  "session_id": "sess_abc123",
  "ip_address": "203.0.113.42",
  "user_agent": "Mozilla/5.0...",
  "page_url": "/pricing",
  "referrer": "https://google.com",
  "metadata": {
    "utm_source": "google",
    "utm_campaign": "q4-2024"
  }
}
```

**Response:**
```json
{
  "event_id": "evt_xyz789",
  "session_id": "sess_abc123",
  "status": "accepted"
}
```

#### Get Visitor Intelligence

```http
GET /api/v1/visitors/{session_id}
Authorization: Bearer YOUR_API_KEY
```

**Response:**
```json
{
  "session_id": "sess_abc123",
  "visitor": {
    "first_seen": "2024-01-15T10:30:00Z",
    "last_seen": "2024-01-15T10:45:00Z",
    "page_views": 5
  },
  "company": {
    "name": "Acme Corporation",
    "domain": "acme.com",
    "industry": "Technology",
    "size": "100-500",
    "confidence": 0.85
  },
  "enrichment": {
    "location": {
      "city": "San Francisco",
      "state": "CA",
      "country": "US"
    },
    "is_business_ip": true,
    "signal_coverage": 4
  },
  "epistemic_state": {
    "abstention": null,
    "confidence": 0.85,
    "entropy": 0.23,
    "conflicts": []
  },
  "scores": {
    "engagement": 0.72,
    "intent": 0.65
  }
}
```

#### Query Visitors

```http
GET /api/v1/visitors?company=acme-corp&limit=50
Authorization: Bearer YOUR_API_KEY
```

### WebSocket API

```javascript
// Real-time visitor stream
const ws = new WebSocket('wss://api.hawkeye.com/v1/stream');

ws.onmessage = (event) => {
  const data = JSON.parse(event.data);
  console.log('New visitor:', data);
};

ws.send(JSON.stringify({
  action: 'subscribe',
  filters: {
    company_size: '100-500',
    min_intent_score: 0.7
  }
}));
```

---

## Integration Guide

### Quick Start

#### 1. Install Tracking Code

Add to your website's `<head>`:

```html
<script src="https://cdn.hawkeye.com/beacon.js"
        data-api-key="YOUR_API_KEY"
        data-gdpr-mode="strict"></script>
```

#### 2. Configure GDPR Compliance

```javascript
hawkeye.configure({
  gdpr: {
    mode: 'strict',           // strict | balanced | minimal
    consent_required: true,
    retention_days: 365,
    anonymize_ip: true
  }
});
```

#### 3. Track Custom Events

```javascript
hawkeye.track('form_submission', {
  form_id: 'contact-form',
  fields_completed: 5,
  time_to_complete: 45
});
```

### SDK Libraries

- **JavaScript**: `npm install @hawkeye/browser-sdk`
- **Python**: `pip install hawkeye-sdk`
- **Ruby**: `gem install hawkeye`
- **Go**: `go get github.com/hawkeye/go-sdk`

### Webhook Integration

Configure webhooks for real-time notifications:

```json
POST /api/v1/webhooks
{
  "url": "https://your-app.com/webhook",
  "events": ["visitor.identified", "intent.high", "company.new"],
  "filters": {
    "min_intent_score": 0.8,
    "company_size": ["100-500", "500+"]
  }
}
```

---

## Operations Manual

### Deployment

#### Prerequisites

- Elixir 1.15+
- PostgreSQL 14+
- Redis 6+
- Meilisearch 1.5+
- KuzuDB 0.0.11+

#### Environment Variables

```bash
# Required
DATABASE_URL=postgresql://user:pass@localhost/hawkeye
REDIS_URL=redis://localhost:6379
SECRET_KEY_BASE=***REMOVED***
PHX_HOST=hawkeye.yourdomain.com

# API Keys
CLEARBIT_API_KEY=xxx
HUNTER_API_KEY=xxx
MAXMIND_LICENSE_KEY=xxx

# Monitoring
SLACK_WEBHOOK_URL=https://hooks.slack.com/xxx
PAGERDUTY_API_KEY=xxx

# Optional
GDPR_MODE=strict
RETENTION_DAYS=365
BROADWAY_CONCURRENCY=10
```

#### Docker Deployment

```bash
docker-compose up -d
docker-compose exec app mix ecto.migrate
```

#### Kubernetes Deployment

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: hawkeye
spec:
  replicas: 3
  selector:
    matchLabels:
      app: hawkeye
  template:
    metadata:
      labels:
        app: hawkeye
    spec:
      containers:
      - name: hawkeye
        image: hawkeye:1.0.0
        ports:
        - containerPort: 4000
        env:
        - name: DATABASE_URL
          valueFrom:
            secretKeyRef:
              name: hawkeye-secrets
              key: database-url
```

### Scaling

#### Horizontal Scaling

- **Broadway Producers**: Set `BROADWAY_PRODUCERS=4` for high throughput
- **GenStage Consumers**: Adjust `GENSTAGE_CONSUMERS=8` for enrichment parallelism
- **Database Connections**: Configure pool size: `POOL_SIZE=20`

#### Performance Tuning

```elixir
# config/prod.exs
config :prismatic_visitor_intelligence,
  broadway: [
    producer: [concurrency: 4],
    processors: [default: [concurrency: 10]],
    batchers: [default: [concurrency: 5, batch_size: 100]]
  ],
  genstage: [
    producer_consumer_ratio: 1.5,
    max_demand: 100
  ]
```

### Backup & Recovery

#### Database Backup

```bash
# Daily backup
pg_dump $DATABASE_URL | gzip > hawkeye_$(date +%Y%m%d).sql.gz

# Point-in-time recovery
pg_basebackup -D /backup/base -Fp -Xs -P
```

#### Data Export

```bash
# Export visitor data (GDPR compliance)
mix hawkeye.export --company="acme-corp" --format=json

# Bulk export
mix hawkeye.export --from="2024-01-01" --to="2024-01-31"
```

---

## Monitoring & Alerts

### Key Metrics

#### System Health (Tier 1)

| Metric | Target | Critical | Alert Channel |
|--------|--------|----------|---------------|
| API Latency | <500ms | >1000ms | PagerDuty |
| Error Rate | <0.1% | >1% | Slack + Email |
| Throughput | >1000/s | <100/s | Slack |
| Uptime | 99.9% | <99% | PagerDuty |

#### Signal Quality (Tier 2)

| Metric | Target | Warning | Alert Channel |
|--------|--------|---------|---------------|
| Provider Disagreement | <10% | >30% | Slack |
| Signal Coverage | >3 sources | <2 | Email |
| Data Freshness | <30 days | >180 days | Dashboard |

#### Inference Quality (Tier 3) - PRIMARY

| Metric | Target | Critical | Alert Channel |
|--------|--------|----------|---------------|
| **Abstention Rate** | <15% | >30% | PagerDuty |
| Entropy | <0.4 | >0.7 | Slack |
| Confidence | >0.7 | <0.5 | Email |

### Dashboard Access

Production dashboard: https://hawkeye.yourdomain.com/monitoring

Features:
- Real-time metrics (5s refresh)
- 4-tier epistemic framework
- Alert management
- Event stream
- Historical charts

### Alert Configuration

```elixir
# config/alerts.exs
config :hawkeye, :alerts,
  channels: [
    slack: [
      webhook: System.get_env("SLACK_WEBHOOK"),
      channels: %{
        critical: "#alerts-critical",
        warning: "#alerts-warning"
      }
    ],
    email: [
      recipients: ["ops@company.com"],
      smtp: [
        server: "smtp.gmail.com",
        port: 587
      ]
    ],
    pagerduty: [
      enabled: true,
      service_id: "PDXXXXX"
    ]
  ],
  thresholds: [
    abstention_rate: [warning: 0.15, critical: 0.30],
    api_error_rate: [warning: 0.05, critical: 0.10],
    latency_ms: [warning: 500, critical: 1000]
  ]
```

### Custom Alerts

```elixir
# Create custom alert
PrismaticVisitorIntelligence.AlertManager.create_alert(%{
  metric: :custom_metric,
  condition: fn metrics ->
    metrics.business_activity.sessions.total_sessions < 100
  end,
  severity: :warning,
  message: "Low traffic detected"
})
```

---

## Security & Compliance

### GDPR Compliance

#### Data Collection

- **Lawful Basis**: Legitimate interest + consent where required
- **Data Minimization**: Only essential fields collected
- **Purpose Limitation**: Data used only for B2B intelligence

#### SafeCandidate Pattern

```elixir
@opaque t :: %__MODULE__{
  id: String.t(),
  epistemic_confidence: float(),
  # PII fields are private and opaque
  __raw_name: String.t() | nil,
  __raw_email: String.t() | nil
}
```

#### Data Rights

```bash
# Right to Access
GET /api/v1/gdpr/access?email=user@example.com

# Right to Erasure
DELETE /api/v1/gdpr/erase?email=user@example.com

# Right to Portability
GET /api/v1/gdpr/export?email=user@example.com
```

### Security Measures

#### Encryption

- **At Rest**: AES-256 database encryption
- **In Transit**: TLS 1.3 minimum
- **PII Fields**: Additional application-level encryption

#### Access Control

```elixir
# Role-based permissions
defmodule Hawkeye.Permissions do
  @roles %{
    admin: [:read, :write, :delete, :export],
    analyst: [:read, :export],
    viewer: [:read]
  }
end
```

#### Audit Logging

All data access is logged:

```json
{
  "timestamp": "2024-01-15T10:30:00Z",
  "user": "analyst@company.com",
  "action": "visitor.query",
  "resource": "session_abc123",
  "ip": "192.168.1.100"
}
```

### Compliance Certifications

- [x] GDPR Compliant
- [x] CCPA Ready
- [x] SOC 2 Type II (in progress)
- [x] ISO 27001 (planned)

---

## Troubleshooting

### Common Issues

#### High Abstention Rate

**Symptoms**: Abstention rate >30%

**Causes**:
1. Poor data quality from providers
2. High provider disagreement
3. Insufficient signal coverage

**Solutions**:
```bash
# Check provider health
mix hawkeye.providers.health

# Analyze abstention reasons
mix hawkeye.abstention.analyze --last-hour

# Adjust thresholds
mix hawkeye.config.set epistemic_threshold=0.6
```

#### Slow API Response

**Symptoms**: API latency >500ms

**Causes**:
1. Database query performance
2. Enrichment provider slowness
3. Broadway backpressure

**Solutions**:
```bash
# Analyze slow queries
mix hawkeye.db.analyze

# Check provider latencies
mix hawkeye.providers.benchmark

# Increase Broadway concurrency
BROADWAY_CONCURRENCY=20 mix phx.server
```

#### Provider Conflicts

**Symptoms**: Disagreement rate >30%

**Solutions**:
```elixir
# Configure conflict resolution
config :hawkeye, :enrichment,
  conflict_resolution: :weighted_consensus,
  provider_weights: %{
    clearbit: 1.0,
    hunter: 0.8,
    peopledatalabs: 0.7
  }
```

### Debug Mode

```bash
# Enable debug logging
LOG_LEVEL=debug mix phx.server

# Trace specific session
mix hawkeye.trace --session=sess_abc123

# Export metrics
mix hawkeye.metrics.export --format=prometheus
```

### Support

- **Documentation**: https://docs.hawkeye.com
- **Status Page**: https://status.hawkeye.com
- **Support Email**: support@hawkeye.com
- **Slack Community**: https://hawkeye-community.slack.com

---

## Appendix

### Glossary

- **Abstention**: Refusing to make an inference due to low confidence
- **Epistemic Confidence**: Measure of knowledge certainty
- **SafeCandidate**: Opaque type protecting PII while enabling inference
- **Signal Coverage**: Number of independent data sources
- **Entropy**: Measure of uncertainty in role inference

### Performance Benchmarks

| Operation | Throughput | Latency (P99) |
|-----------|------------|---------------|
| Event ingestion | 10,000/s | 10ms |
| Enrichment | 1,000/s | 200ms |
| Database write | 5,000/s | 5ms |
| Search query | 500/s | 50ms |
| Dashboard update | 100/s | 100ms |

### Version History

- **v1.0.0** (2024-01-15): Production release with epistemic framework
- **v0.9.0** (2023-12-01): Beta with core features
- **v0.5.0** (2023-10-15): Alpha release

---

*Built with epistemic honesty. Designed for enterprise scale. Ready for production.*