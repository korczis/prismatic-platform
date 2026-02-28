# Authentication Security Monitoring - Setup Guide

**Version**: 1.0
**Date**: 2025-10-11
**Status**: Production-Ready

## Overview

This document provides complete setup instructions for the authentication security monitoring infrastructure in Prismatic Platform.

## Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                  Authentication Security Monitoring              │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│  ┌──────────────────┐      ┌──────────────────┐                │
│  │ User Cache       │──────│ Token Cleanup    │                │
│  │ (ETS)            │      │ (GenServer)      │                │
│  └────────┬─────────┘      └────────┬─────────┘                │
│           │                         │                           │
│           │  Telemetry Events       │                           │
│           └──────────┬──────────────┘                           │
│                      ▼                                           │
│         ┌────────────────────────┐                              │
│         │  AuthMetrics Handler   │                              │
│         │  (Telemetry.Metrics)   │                              │
│         └──────────┬─────────────┘                              │
│                    │                                             │
│         ┌──────────┼──────────────────────┐                     │
│         ▼          ▼                      ▼                      │
│  ┌──────────┐ ┌─────────┐      ┌──────────────────┐            │
│  │ Alerts   │ │ Prometheus│      │ LiveDashboard    │            │
│  │ Engine   │ │ Exporter │      │ Custom Page      │            │
│  └──────────┘ └─────────┘      └──────────────────┘            │
│       │             │                     │                      │
│       ▼             ▼                     ▼                      │
│  PagerDuty      Grafana           Browser UI                    │
│                                                                  │
└─────────────────────────────────────────────────────────────────┘
```

## Components

### 1. Telemetry Handler (`AuthMetrics`)

**File**: `apps/prismatic_web/lib/prismatic_web/telemetry/auth_metrics.ex`

**Purpose**: Collects and aggregates authentication metrics in real-time.

**Metrics Tracked**:
- Cache performance (hit rate, latency, memory)
- Token cleanup (runs, deletions, duration)
- Rate limiting (blocks, lockouts, attacks)
- Account security (lockouts, failed logins)

**Storage**: ETS table for high-performance counters and state

### 2. Alert Engine (`AuthAlerts`)

**File**: `apps/prismatic_web/lib/prismatic_web/alerts/auth_alerts.ex`

**Purpose**: Monitors metrics and triggers alerts on threshold violations.

**Alert Definitions**:
- Cache hit rate < 90% (Warning)
- Cache memory > 100MB (Warning)
- Token cleanup delay > 25 hours (Critical)
- Brute force attack detected > 100 blocks/5min (Critical)
- Mass account lockout > 50 accounts/hour (Critical)

**Delivery**: PubSub broadcast to `auth:alerts` topic

### 3. Health Check API (`AuthHealthController`)

**File**: `apps/prismatic_web/lib/prismatic_web/controllers/auth_health_controller.ex`

**Purpose**: HTTP endpoints for external monitoring systems.

**Endpoints**:
- `GET /api/auth/health` - Overall system health (200 or 503)
- `GET /api/auth/health/cache` - Cache subsystem health
- `GET /api/auth/health/cleanup` - Token cleanup health
- `GET /api/auth/health/rate-limit` - Rate limiting health
- `GET /api/auth/health/lockout` - Account lockout health

### 4. LiveDashboard Integration

**File**: `apps/prismatic_web/lib/prismatic_web/telemetry/auth_security_page.ex`

**Purpose**: Real-time web UI for operators.

**Tabs**:
- Overview - System health summary
- Cache - Detailed cache metrics
- Token Cleanup - Cleanup status and history
- Rate Limiting - Attack detection and blocks
- Account Security - Lockout statistics

### 5. Prometheus Exporter (Optional)

**File**: `apps/prismatic_web/lib/prismatic_web/telemetry/prometheus_exporter.ex`

**Purpose**: Export metrics in Prometheus format.

**Endpoint**: `/metrics` (Prometheus scrape target)

**Metrics**: 25+ counters, gauges, and histograms

### 6. Grafana Dashboard

**File**: `ops/grafana/dashboards/auth_security.json`

**Purpose**: Production-grade visualization and alerting.

**Panels**: 20+ panels across 5 sections (cache, cleanup, rate limiting, account security, attack detection)

## Installation

### Step 1: Add to Supervision Tree

Edit `apps/prismatic_web/lib/prismatic_web/application.ex`:

```elixir
defmodule PrismaticWeb.Application do
  use Application

  def start(_type, _args) do
    children = [
      # ... existing children

      # Authentication security monitoring
      PrismaticWeb.Telemetry.AuthMetrics,
      PrismaticWeb.Alerts.AuthAlerts,

      # Or use centralized setup (recommended)
      PrismaticWeb.Monitoring.AuthSecuritySetup

      # ... rest of children
    ]

    opts = [strategy: :one_for_one, name: PrismaticWeb.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
```

### Step 2: Add Routes to Router

Edit `apps/prismatic_web/lib/prismatic_web/router.ex`:

```elixir
scope "/api", PrismaticWeb do
  pipe_through :secure_api

  # Existing routes
  get "/health", ApiController, :health
  get "/metrics", ApiController, :metrics

  # Add authentication security health endpoints
  get "/auth/health", AuthHealthController, :auth_health
  get "/auth/health/cache", AuthHealthController, :cache_health
  get "/auth/health/cleanup", AuthHealthController, :cleanup_health
  get "/auth/health/rate-limit", AuthHealthController, :rate_limit_health
  get "/auth/health/lockout", AuthHealthController, :lockout_health
end
```

### Step 3: Configure LiveDashboard

Edit `config/config.exs`:

```elixir
config :prismatic_web, :live_dashboard,
  additional_pages: [
    # ... existing pages
    auth_security: {PrismaticWeb.Telemetry.AuthSecurityPage, []}
  ]
```

### Step 4: Configure Prometheus (Optional)

If using Prometheus, add to `mix.exs`:

```elixir
defp deps do
  [
    # ... existing deps
    {:prometheus_ex, "~> 3.0"},
    {:prometheus_plugs, "~> 1.1"}
  ]
end
```

Then in router:

```elixir
scope "/metrics" do
  pipe_through :api
  forward "/", PrismaticWeb.Telemetry.PrometheusExporter
end
```

### Step 5: Import Grafana Dashboard

1. Open Grafana
2. Navigate to Dashboards → Import
3. Upload `ops/grafana/dashboards/auth_security.json`
4. Configure Prometheus data source
5. Save dashboard

### Step 6: Configure Alerts

#### PagerDuty Integration

```elixir
# In config/runtime.exs
config :prismatic_web, :alerting,
  pagerduty_integration_key: System.get_env("PAGERDUTY_INTEGRATION_KEY")
```

#### Subscribe to Alerts

```elixir
# In your monitoring application
PrismaticWeb.Alerts.AuthAlerts.subscribe()

# Handle alerts
def handle_info({:alert, :triggered, alert}, state) do
  case alert.severity do
    :critical -> send_to_pagerduty(alert)
    :warning -> send_to_slack(alert)
    :info -> Logger.info("Alert: #{alert.message}")
  end

  {:noreply, state}
end
```

## Verification

### 1. Check Component Status

```elixir
# In IEx console
iex> PrismaticWeb.Monitoring.AuthSecuritySetup.status()
%{
  metrics: %{status: :running, pid: "#PID<0.1234.0>", ...},
  alerts: %{status: :running, active_alerts: 0, ...},
  prometheus: %{status: :configured, available: true},
  timestamp: ~U[2025-10-11 12:00:00Z]
}
```

### 2. Test Health Endpoints

```bash
# Overall health
curl http://localhost:4000/api/auth/health | jq '.'

# Expected output:
# {
#   "status": 200,
#   "health": "healthy",
#   "details": { ... },
#   "timestamp": "2025-10-11T12:00:00Z"
# }

# Cache health
curl http://localhost:4000/api/auth/health/cache | jq '.metrics'

# Token cleanup health
curl http://localhost:4000/api/auth/health/cleanup | jq '.metrics'
```

### 3. Verify Metrics Collection

```elixir
# Get current metrics
iex> PrismaticWeb.Telemetry.AuthMetrics.get_stats()
%{
  cache: %{
    hits: 1250,
    misses: 150,
    hit_rate: 89.29,
    memory_mb: 45.2
  },
  token_cleanup: %{
    total_runs: 48,
    last_run_at: ~U[2025-10-11 10:00:00Z]
  },
  # ... etc
}
```

### 4. Test Alert Triggering

```elixir
# Manually trigger alert evaluation
iex> PrismaticWeb.Alerts.AuthAlerts.evaluate_now()
:ok

# Check active alerts
iex> PrismaticWeb.Alerts.AuthAlerts.active_alerts()
[]  # Empty if all systems healthy
```

### 5. Access LiveDashboard

1. Navigate to `http://localhost:4000/dashboard`
2. Click "Auth Security" tab
3. Verify all panels display data
4. Check for any error messages

### 6. Test Prometheus Export

```bash
curl http://localhost:4000/metrics | grep "^auth_"

# Expected output:
# auth_cache_hits_total{cache_type="default"} 1250
# auth_cache_misses_total{cache_type="default"} 150
# auth_cache_size 342
# auth_cache_memory_bytes 47448064
# ... etc
```

### 7. Verify Grafana Dashboard

1. Open Grafana dashboard
2. Check all panels display data
3. Verify alerts are configured
4. Test time range selection

## Configuration Reference

### AuthMetrics Configuration

```elixir
# config/config.exs
config :prismatic_web, PrismaticWeb.Telemetry.AuthMetrics,
  update_interval: :timer.seconds(10),  # Gauge update frequency
  table_name: :auth_metrics_state       # ETS table name
```

### AuthAlerts Configuration

```elixir
# config/config.exs
config :prismatic_web, PrismaticWeb.Alerts.AuthAlerts,
  check_interval: :timer.minutes(1),     # Alert evaluation frequency
  history_limit: 100,                    # Max alerts in history
  pubsub_topic: "auth:alerts"            # PubSub broadcast topic
```

### Health Check Configuration

```elixir
# config/config.exs
config :prismatic_web, :auth_health,
  cache_hit_rate_threshold: 0.9,         # 90% minimum
  cache_memory_mb_threshold: 100,        # 100MB maximum
  cleanup_delay_hours_threshold: 25,     # 25 hours maximum
  lockout_count_threshold: 50            # 50 accounts maximum
```

## Monitoring Best Practices

### 1. Alert Fatigue Prevention

- Set appropriate thresholds to avoid false positives
- Use warning vs. critical severity appropriately
- Implement alert deduplication (built-in)
- Review and tune alerts monthly

### 2. Dashboard Organization

- Use Grafana for historical analysis
- Use LiveDashboard for real-time debugging
- Keep dashboards focused and actionable
- Document expected metric ranges

### 3. Health Check Integration

- Poll `/api/auth/health` every 30 seconds
- Alert on 503 status OR "degraded"/"critical" health
- Use subsystem endpoints for detailed diagnosis
- Set appropriate timeouts (5 seconds recommended)

### 4. Prometheus Scraping

- Scrape `/metrics` every 15 seconds
- Use service discovery for multiple instances
- Configure appropriate retention (30 days minimum)
- Use recording rules for complex queries

### 5. Incident Response

- Follow runbook: `ops/runbooks/auth-security-monitoring.md`
- Check LiveDashboard first for quick diagnosis
- Use Grafana for historical context
- Review alert history for patterns

## Troubleshooting

### Metrics Not Updating

**Symptom**: Stats remain at zero or don't change

**Diagnosis**:
```elixir
# Check if AuthMetrics is running
iex> Process.whereis(PrismaticWeb.Telemetry.AuthMetrics)
#PID<0.1234.0>  # Should return PID, not nil

# Check ETS table
iex> :ets.tab2list(:auth_metrics_state)
[{:cache_hits, 0}, {:cache_misses, 0}, ...]
```

**Solution**:
```elixir
# Restart metrics handler
iex> Supervisor.restart_child(PrismaticWeb.Supervisor, PrismaticWeb.Telemetry.AuthMetrics)
{:ok, #PID<0.5678.0>}
```

### Alerts Not Triggering

**Symptom**: No alerts despite degraded metrics

**Diagnosis**:
```elixir
# Check if AuthAlerts is running
iex> Process.whereis(PrismaticWeb.Alerts.AuthAlerts)
#PID<0.2345.0>

# Manually trigger evaluation
iex> PrismaticWeb.Alerts.AuthAlerts.evaluate_now()
:ok

# Check result
iex> PrismaticWeb.Alerts.AuthAlerts.active_alerts()
[%Alert{...}]
```

**Solution**: Review alert thresholds and metric values

### Health Endpoint Returns 500

**Symptom**: `/api/auth/health` crashes

**Diagnosis**: Check logs for errors

**Solution**:
```elixir
# Likely missing dependency (UserCache or TokenCleanup)
# Ensure all security features are enabled
```

### Grafana Dashboard Empty

**Symptom**: Panels show "No data"

**Diagnosis**:
- Check Prometheus is scraping `/metrics`
- Verify metric names match dashboard queries
- Check Prometheus data source configuration

**Solution**:
```bash
# Test Prometheus scrape
curl http://localhost:4000/metrics | grep auth_

# Check Prometheus targets
# Navigate to Prometheus UI → Status → Targets
```

## Performance Impact

### Resource Usage

- **Memory**: ~5-10MB for ETS tables and process state
- **CPU**: <1% average, spikes during alert evaluation
- **Network**: ~2KB/s for Prometheus scraping
- **Disk**: Negligible (metrics are in-memory)

### Telemetry Overhead

- **Per Event**: <0.1ms processing time
- **Total**: <0.5% application overhead
- **Mitigation**: Batched updates, async processing

## Security Considerations

### Access Control

- Health endpoints: Public (no auth required)
- LiveDashboard: Requires authentication (configured)
- Prometheus `/metrics`: Public (contains no sensitive data)
- Alert PubSub: Internal only (not exposed via HTTP)

### Data Exposure

- Metrics contain no PII or sensitive data
- IP addresses aggregated to /24 prefixes
- Email addresses not included in metrics
- Attack patterns sanitized before export

## Maintenance

### Weekly Tasks

- Review alert history
- Check for false positives
- Update IP blocklists
- Validate dashboard accuracy

### Monthly Tasks

- Tune alert thresholds
- Review metric retention
- Update Grafana dashboards
- Capacity planning review

### Quarterly Tasks

- Security posture assessment
- Runbook updates
- Disaster recovery drills
- Monitoring infrastructure upgrades

## Support

- **Documentation**: `ops/runbooks/auth-security-monitoring.md`
- **Issues**: GitHub Issues
- **Urgent**: PagerDuty escalation
- **Email**: platform-team@example.com

## Changelog

| Version | Date       | Changes                           |
|---------|------------|-----------------------------------|
| 1.0     | 2025-10-11 | Initial production-ready release  |

---

**Next Steps**: See `ops/runbooks/auth-security-monitoring.md` for operational procedures.

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../docs/ghl/README.md)
