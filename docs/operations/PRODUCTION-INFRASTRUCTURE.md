# Production Infrastructure Guide

**UNIVERSE ECHO ENHANCEMENT** - Production Infrastructure Excellence

**Created**: 2025-12-05
**Version**: 1.0.0
**Classification**: Operations Documentation

---

## Table of Contents

1. [Overview](#overview)
2. [CI/CD Pipeline](#cicd-pipeline)
3. [Health Monitoring](#health-monitoring)
4. [Zero-Downtime Deployment](#zero-downtime-deployment)
5. [Disaster Recovery](#disaster-recovery)
6. [Metrics & Observability](#metrics--observability)
7. [Alerting](#alerting)
8. [Runbooks](#runbooks)

---

## Overview

The Prismatic Platform production infrastructure is built on Fly.io with comprehensive monitoring, alerting, and disaster recovery capabilities. This guide covers operational procedures for maintaining production excellence.

### Architecture Overview

```
                                    +------------------+
                                    |   GitLab CI/CD   |
                                    +--------+---------+
                                             |
                    +------------------------+------------------------+
                    |                        |                        |
           +--------v--------+      +--------v--------+      +--------v--------+
           |   Quality       |      |     Build       |      |    Deploy       |
           |   (Credo,Test)  |      |    (Docker)     |      |   (Fly.io)      |
           +-----------------+      +-----------------+      +--------+--------+
                                                                      |
                    +------------------------+------------------------+
                    |                        |                        |
           +--------v--------+      +--------v--------+      +--------v--------+
           |   Primary       |      |   Staging       |      |   Database      |
           |   (fra)         |      |   (staging)     |      |   (Postgres)    |
           +-----------------+      +-----------------+      +-----------------+
                    |
           +--------v--------+
           |   Monitoring    |
           |   & Alerting    |
           +-----------------+
```

### Key Components

| Component | Purpose | Location |
|-----------|---------|----------|
| GitLab CI/CD | Automated testing and deployment | `.gitlab-ci/` |
| Fly.io | Production hosting | `fly.production.toml` |
| Health Monitor | Production health checks | `scripts/production/health-monitor.sh` |
| Zero-Downtime Deploy | Safe deployment strategies | `scripts/production/zero-downtime-deploy.sh` |
| Disaster Recovery | Backup and restore | `scripts/production/disaster-recovery.sh` |
| Metrics Exporter | Observability metrics | `lib/prismatic/production/metrics_exporter.ex` |
| Alerting | Notification system | `lib/prismatic/production/alerting.ex` |

---

## CI/CD Pipeline

### Pipeline Architecture

```yaml
stages:
  - quality      # Code quality checks
  - test         # Automated tests
  - build        # Docker image build
  - deploy       # Production deployment
  - verify       # Post-deployment verification
```

### Pipeline Files

| File | Purpose |
|------|---------|
| `.gitlab-ci.yml` | Main pipeline configuration |
| `.gitlab-ci/templates.yml` | Reusable job templates |
| `.gitlab-ci/quality.yml` | Quality gates (format, compile, credo) |
| `.gitlab-ci/test.yml` | Parallel test execution |
| `.gitlab-ci/deploy.yml` | Canary deployment with auto-rollback |
| `.gitlab-ci/monitoring.yml` | Performance benchmarks, security audit |

### Quality Gates

Every merge request must pass:

1. **Format Check** - `mix format --check-formatted`
2. **Compilation** - `mix compile --warnings-as-errors`
3. **Credo** - `mix credo --strict`
4. **Tests** - `mix test` (4-way parallel)
5. **Security Audit** - `mix hex.audit`

### Deployment Flow

```
1. Push to main branch
   |
2. Quality checks pass
   |
3. Tests pass (parallel)
   |
4. Docker image built
   |
5. Canary deployment (10% traffic)
   |
6. Health monitoring (5 minutes)
   |
7. Full promotion (2 instances)
   |
8. Post-deployment verification
```

### Required CI/CD Variables

Set in GitLab Settings -> CI/CD -> Variables:

| Variable | Description | Protected |
|----------|-------------|-----------|
| `FLY_API_TOKEN` | Fly.io deploy token | Yes |
| `SLACK_WEBHOOK_URL` | Slack alerts webhook | Yes |
| `PAGERDUTY_ROUTING_KEY` | PagerDuty integration | Yes |

---

## Health Monitoring

### Usage

```bash
# Single health check
./scripts/production/health-monitor.sh

# Continuous monitoring
./scripts/production/health-monitor.sh --continuous

# JSON output for scripting
./scripts/production/health-monitor.sh --json

# Alert only on failure
./scripts/production/health-monitor.sh --continuous --alert-only
```

### Monitored Endpoints

| Endpoint | Purpose | Criticality |
|----------|---------|-------------|
| `/health` | Basic application health | Critical |
| `/api/health` | API health | Critical |
| `/api/health/database` | Database connectivity | Critical |
| `/api/health/ready` | Readiness probe | High |

### Health Status Levels

- **healthy** - All components operational
- **degraded** - Non-critical components failed
- **unhealthy** - Critical components failed

### Configuration

| Environment Variable | Default | Description |
|---------------------|---------|-------------|
| `PRODUCTION_URL` | `https://prismatic-prod.fly.dev` | Production URL |
| `HEALTH_CHECK_INTERVAL` | `60` | Check interval (seconds) |
| `ALERT_THRESHOLD` | `3` | Failures before alerting |
| `TIMEOUT` | `30` | Request timeout (seconds) |
| `SLACK_WEBHOOK_URL` | - | Slack webhook for alerts |
| `PAGERDUTY_KEY` | - | PagerDuty integration key |

---

## Zero-Downtime Deployment

### Deployment Strategies

#### 1. Rolling Deployment (Default)

Gradual instance replacement with health checks:

```bash
./scripts/production/zero-downtime-deploy.sh --strategy rolling
```

- Replaces instances one at a time
- Maintains minimum instances throughout
- Automatic rollback on health check failure

#### 2. Canary Deployment

Deploy single instance, monitor, then promote:

```bash
./scripts/production/zero-downtime-deploy.sh --strategy canary --percentage 20
```

- Deploy canary with specified traffic percentage
- Monitor for 5 minutes
- Promote to full deployment on success
- Automatic rollback on failure

#### 3. Blue-Green Deployment

Full environment switch:

```bash
./scripts/production/zero-downtime-deploy.sh --strategy blue-green
```

- Deploy complete new environment
- Switch traffic atomically
- Keep previous environment for instant rollback

### Configuration

| Option | Default | Description |
|--------|---------|-------------|
| `--strategy` | `rolling` | Deployment strategy |
| `--percentage` | `10` | Canary traffic percentage |
| `--app` | `prismatic-prod` | Fly.io app name |
| `--region` | `fra` | Deployment region |
| `--timeout` | `300` | Health check timeout |
| `--no-rollback` | - | Disable automatic rollback |

### Pre-Deployment Checklist

1. All CI/CD tests passing
2. Database migrations tested on staging
3. Feature flags configured
4. Monitoring alerts configured
5. Rollback procedure verified

---

## Disaster Recovery

### Backup Operations

#### Create Backup

```bash
./scripts/production/disaster-recovery.sh backup
```

Creates:
- Fly.io database snapshot
- pg_dump backup (fallback)
- Application data backup
- Backup manifest (JSON)

#### List Backups

```bash
./scripts/production/disaster-recovery.sh list
```

Shows:
- Local backups
- Fly.io snapshots
- S3 backups (if configured)

### Restore Operations

#### Restore from Snapshot

```bash
./scripts/production/disaster-recovery.sh restore --snapshot snap_12345
```

#### Restore from Dump

```bash
./scripts/production/disaster-recovery.sh restore --dump /path/to/backup.dump
```

### Failover Operations

#### Initiate Regional Failover

```bash
./scripts/production/disaster-recovery.sh failover --region iad
```

Failover process:
1. Scale up instances in target region
2. Verify health in target region
3. Scale down instances in old region
4. Update DNS (if applicable)

### DR Readiness Check

```bash
./scripts/production/disaster-recovery.sh check
```

Verifies:
- Latest backup age
- Fly.io snapshots available
- Secondary region configured
- Application health
- Database health

### Backup Retention

| Type | Retention | Location |
|------|-----------|----------|
| Local backups | 30 days | `/tmp/prismatic-backups/` |
| Fly.io snapshots | 7 days | Fly.io |
| S3 backups | 90 days | S3 bucket |

---

## Metrics & Observability

### Metrics Exporter

The `Prismatic.Production.MetricsExporter` module collects and exports metrics:

```elixir
# Get all metrics
metrics = MetricsExporter.get_metrics()

# Record custom metric
MetricsExporter.record("custom_metric", 42, type: :gauge)

# Export Prometheus format
prometheus_text = MetricsExporter.export_prometheus()
```

### Collected Metrics

#### System Metrics

| Metric | Type | Description |
|--------|------|-------------|
| `system_memory_total_bytes` | gauge | Total memory |
| `system_memory_processes_bytes` | gauge | Process memory |
| `system_process_count` | gauge | BEAM process count |
| `system_run_queue` | gauge | Scheduler run queue |

#### Application Metrics

| Metric | Type | Description |
|--------|------|-------------|
| `app_uptime_seconds` | gauge | Application uptime |
| `app_node_name` | gauge | Node identifier |

#### Health Metrics

| Metric | Type | Description |
|--------|------|-------------|
| `health_overall` | gauge | Overall health (0-1) |
| `health_component_*` | gauge | Per-component health |

### Prometheus Integration

Metrics endpoint: `/metrics` (when enabled)

Example Prometheus scrape config:

```yaml
scrape_configs:
  - job_name: 'prismatic'
    static_configs:
      - targets: ['prismatic-prod.fly.dev']
    metrics_path: '/metrics'
    scheme: https
```

---

## Alerting

### Configuration

Configure channels via environment variables:

```bash
# Slack
export SLACK_WEBHOOK_URL="https://hooks.slack.com/services/..."
export SLACK_ALERT_CHANNEL="#alerts"

# PagerDuty
export PAGERDUTY_ROUTING_KEY="..."
```

Or programmatically:

```elixir
Alerting.configure_channel(:slack, %{
  enabled: true,
  webhook_url: "https://hooks.slack.com/...",
  channel: "#alerts"
})
```

### Sending Alerts

```elixir
# Critical alert (pages on-call)
Alerting.send_alert(:critical, "Database connection failed",
  details: %{error: "connection refused"},
  component: "database"
)

# Warning alert
Alerting.send_alert(:warning, "High memory usage",
  details: %{memory_pct: 85},
  component: "system"
)
```

### Alert Deduplication

- Duplicate alerts suppressed for 5 minutes (configurable)
- Same severity + component + title = duplicate

### Alert Management

```elixir
# Get active alerts
alerts = Alerting.get_active_alerts()

# Acknowledge alert
Alerting.acknowledge_alert("alert_id")

# Get history
history = Alerting.get_alert_history(limit: 50)
```

---

## Runbooks

### Runbook: High Error Rate

**Trigger**: Error rate > 5% for 5 minutes

**Steps**:

1. Check application logs:
   ```bash
   fly logs -a prismatic-prod --since 10m | grep -i error
   ```

2. Check health status:
   ```bash
   ./scripts/production/health-monitor.sh
   ```

3. Check recent deployments:
   ```bash
   fly releases list -a prismatic-prod
   ```

4. If deployment-related, rollback:
   ```bash
   fly releases rollback -a prismatic-prod
   ```

5. Investigate root cause in logs

### Runbook: Database Connection Issues

**Trigger**: Database health check failing

**Steps**:

1. Check database status:
   ```bash
   fly status -a prismatic-db-prod
   ```

2. Check connection pool:
   ```bash
   fly ssh console -a prismatic-prod -C "/app/bin/prismatic rpc 'DBConnection.get_connection_metrics(Prismatic.Repo)'"
   ```

3. Check database logs:
   ```bash
   fly logs -a prismatic-db-prod
   ```

4. Restart database if necessary:
   ```bash
   fly restart -a prismatic-db-prod
   ```

### Runbook: Out of Memory

**Trigger**: Memory usage > 90%

**Steps**:

1. Check memory metrics:
   ```bash
   fly ssh console -a prismatic-prod -C "/app/bin/prismatic rpc ':erlang.memory()'"
   ```

2. Check for memory leaks:
   ```bash
   fly ssh console -a prismatic-prod -C "/app/bin/prismatic rpc ':recon_alloc.memory(:allocated)'"
   ```

3. Force garbage collection:
   ```bash
   fly ssh console -a prismatic-prod -C "/app/bin/prismatic rpc ':erlang.garbage_collect()'"
   ```

4. Scale up if necessary:
   ```bash
   fly scale memory 4096 -a prismatic-prod
   ```

### Runbook: Full Disaster Recovery

**Trigger**: Complete region failure

**Steps**:

1. Verify primary region is down:
   ```bash
   ./scripts/production/health-monitor.sh
   ```

2. Check DR readiness:
   ```bash
   ./scripts/production/disaster-recovery.sh check
   ```

3. Initiate failover:
   ```bash
   ./scripts/production/disaster-recovery.sh failover --region iad
   ```

4. Verify health in new region:
   ```bash
   PRODUCTION_URL=https://prismatic-prod.fly.dev ./scripts/production/health-monitor.sh
   ```

5. Update monitoring and documentation

6. Plan return to primary region when available

---

## Quick Reference

### Common Commands

```bash
# Health check
./scripts/production/health-monitor.sh

# Deploy
./scripts/production/zero-downtime-deploy.sh

# Backup
./scripts/production/disaster-recovery.sh backup

# View logs
fly logs -a prismatic-prod

# SSH to production
fly ssh console -a prismatic-prod

# Scale instances
fly scale count 3 -a prismatic-prod

# View metrics
fly scale show -a prismatic-prod
```

### Emergency Contacts

| Role | Contact |
|------|---------|
| On-Call | PagerDuty |
| Platform Team | #prismatic-platform (Slack) |
| Database | #database-team (Slack) |

---

## Changelog

### Version 1.0.0 (2025-12-05)

- Initial production infrastructure documentation
- Health monitoring with Slack/PagerDuty integration
- Zero-downtime deployment strategies
- Disaster recovery automation
- Metrics and alerting modules
- GitLab CI/CD monitoring stage

---

*Document maintained by: Universe Echo - Production Infrastructure Excellence*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
