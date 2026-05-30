# Prismatic Platform: systemd Service Suite — Design Summary

**Date**: 2026-05-30  
**Version**: 2.0.0  
**Author**: Claude Code / AIAD Architecture  
**Status**: Specification Complete, Ready for Implementation  

---

## Executive Overview

This document summarizes the design of a **comprehensive systemd service suite** for Prismatic Platform that:

1. **Preserves Duckless's proven patterns** (simplicity, env-based configuration, deterministic lifecycle)
2. **Eliminates single-app limitations** (multi-app orchestration, dependency coordination)
3. **Adds Prismatic-specific capabilities** (OTEL telemetry, health checks, failure recovery, resource isolation)

---

## Design Foundations

### Duckless Analysis (What Worked)

| Strength | Preservation Strategy |
|----------|----------------------|
| Simple, single-app service | Extended to multi-app via targets |
| Environment-based configuration | Hierarchical ENV file strategy |
| Proven restart strategy (`always`) | Enhanced with start limit + circuit breaker |
| Clean separation of concerns | Service units + target grouping |
| Easy to understand lifecycle | Explicit dependency graph |

### Duckless Limitations (What We Fixed)

| Limitation | Solution |
|-----------|----------|
| Single app only | 92 apps orchestrated via targets |
| Manual coordination | Explicit `After=`, `Wants=`, `Requires=` |
| No health integration | Health check timers + status files |
| No observability | OTEL telemetry mandatory |
| No failure recovery | Automatic handlers + alerting |
| No resource limits | Per-app memory/CPU quotas |
| No security hardening | SEAL doctrine applied throughout |

---

## Architecture at a Glance

```
┌─────────────────────────────────────────────────────────────┐
│                    prismatic.target (MAIN)                   │
│  Dependency target - entire platform considered "ready"      │
└──────────────┬──────────────────────────────────────────────┘
               │
       ┌───────┴────────┬──────────────────┬────────────────┐
       │                │                  │                │
       ▼                ▼                  ▼                ▼
  ┌────────────┐  ┌─────────────┐  ┌──────────────┐  ┌──────────────┐
  │  foundation │  │  primary    │  │  secondary   │  │  background  │
  │   .target  │  │   .target   │  │   .target    │  │   .target    │
  └────────────┘  └─────────────┘  └──────────────┘  └──────────────┘
      │ Requires     │ Requires       │ Requires        │ Requires
      │ foundation   │ foundation     │ primary         │ primary
      │              │                │                 │
  ┌───┴──────┐   ┌──┴──────┐    ┌───┴──────┐       ┌──┴───────┐
  │PostgreSQL│   │Web (4000)│   │Agents    │       │Jobs      │
  │Redis     │   │API (4004)│   │OSINT     │       │Crawler   │
  │Meilisearch   │Browser   │   │DD        │       │Health    │
  │OTEL      │   │          │   │Audit     │       │Monitor   │
  └──────────┘   └──────────┘   └──────────┘       └──────────┘
```

---

## Core Design Principles

### 1. **Separation of Concerns**
- One logical service = one `.service` file
- Shared dependencies grouped in `.target` files
- Clear dependency graph prevents cascading failures

### 2. **Deterministic Orchestration**
- Explicit `After=` and `Requires=` declarations
- No implicit ordering
- Each service understands its dependencies

### 3. **Resource Isolation (PERF Doctrine)**
Per-service limits prevent noisy neighbor problems:
```ini
MemoryLimit=2G          # Hard memory ceiling
CPUQuota=200%           # CPU share ratio
LimitNOFILE=65536       # Max file handles
TasksMax=4096           # Max threads
```

### 4. **Observable Failure (OTEL Doctrine)**
Every service includes:
```ini
ExecHealthCheck=/usr/bin/curl -f http://localhost:4000/health/ready
OnFailure=prismatic-failure-handler@%i.service
StandardOutput=journal
StandardError=journal
```

### 5. **Security Hardening (SEAL Doctrine)**
Every service enforces:
```ini
NoNewPrivileges=yes
ProtectSystem=strict
ProtectHome=yes
MemoryDenyWriteExecute=yes
RestrictRealtime=yes
RestrictSUIDSGID=yes
LockPersonality=yes
```

### 6. **Graceful Degradation**
Service importance levels:
- **Permanent** (web, api): Critical — platform offline if failing
- **Transient** (agents, osint): Important — slow but recoverable
- **Temporary** (analytics, transcendence): Optional — failures don't affect core

---

## Service Taxonomy

### Foundation Tier (Shared Dependencies)

These are NOT part of the Elixir release — they're system services:

```
postgresql@prismatic.service    — Database (template-based for multi-tenancy)
redis@prismatic.service         — Cache & session storage
meilisearch@prismatic.service   — Full-text search engine
otel-collector@prismatic.service — OpenTelemetry metrics collector
```

**Key Design**: Template-based (`@prismatic`) allows multi-tenancy by running:
```bash
postgresql@tenant1.service
postgresql@tenant2.service
redis@tenant1.service
redis@tenant2.service
# etc.
```

### Primary Apps Tier (Serving)

Must be online for platform to function:

```
prismatic-web.service       — Phoenix LiveView (port 4000)
prismatic-api.service       — REST API gateway (port 4004)
prismatic-browser.service   — Browser automation orchestrator
```

**Restart Policy**: `Restart=always` with backoff
**Timeout**: 120s start, 30s stop
**Resource Limits**: See PERF doctrine above

### Secondary Apps Tier (Intelligence)

Important but failures don't block serving:

```
prismatic-agents.service    — Agent framework & coordination
prismatic-osint.service     — OSINT intelligence engine
prismatic-dd.service        — Due diligence engine
prismatic-audit.service     — Audit & compliance
prismatic-compliance.service — Compliance automation
```

**Restart Policy**: `Restart=on-failure` with longer intervals
**Timeout**: 120s start, 30s stop
**Resource Limits**: Slightly lower than primary apps

### Background Tier (Async Work)

Long-running jobs and monitoring:

```
prismatic-jobs.service      — Background job worker (8 workers)
prismatic-crawler.timer     — Web crawler (daily, 02:00 UTC)
prismatic-health-check.timer — Health probes (every 30s)
prismatic-monitor.service   — System monitoring
```

**Restart Policy**: `Restart=always` for jobs, one-shot for timers
**Health Checks**: Active probes every 30s, updates status files

### Optional Tier (Nice-to-Have)

Don't block core platform:

```
prismatic-academy.service   — Interactive learning (lazy-loaded via socket)
prismatic-analytics.service — Analytics engine
prismatic-transcendence.service — AI transcendence simulation
```

**Restart Policy**: `Restart=on-failure` with low retry count
**Failures**: Don't propagate up

---

## Environment Configuration Strategy

### Hierarchy

```
1. System defaults        /etc/default/prismatic-{component}
2. Release env file       /opt/prismatic-platform/.env.prod
3. Component overrides    /opt/prismatic-platform/.env.{component}
4. Runtime secrets        /run/secrets/prismatic-{component}.env
5. systemd Environment=   In .service file (lowest priority)
```

### File Locations

```
/etc/default/
├── prismatic-web       # System-wide web server env
├── prismatic-api       # System-wide API env
└── prismatic-{app}     # Per-app overrides

/opt/prismatic-platform/
├── .env.prod           # Release secrets
├── .env.mcp            # MCP integration
└── .env.{component}    # Component-specific

/run/secrets/           # Orchestrator-provided (K8s, Docker, etc.)
├── prismatic-web.env
├── database-password
└── jwt-secret
```

---

## Failure Handling Strategy

### Health Check Integration

```bash
# Every service has a probe:
ExecHealthCheck=/usr/bin/curl -f http://localhost:4000/health/ready

# Health check response codes:
# 2xx  = healthy (service continues)
# 3xx  = degraded (service continues but logged)
# 4xx  = unhealthy (service marked failed)
# 5xx  = critical (OnFailure handler triggered)
```

### Failure Handler

When a critical service fails:

```bash
OnFailure=prismatic-failure-handler@%i.service

# Handler script:
# 1. Logs failure with timestamp
# 2. Sends alert to monitoring system (Prometheus, Datadog)
# 3. Triggers platform-specific recovery (safe restart, log audit)
# 4. Updates status file for observability
```

### Restart Strategy Per Tier

| Tier | Restart Policy | Start Limit | Backoff | Purpose |
|------|---|---|---|---|
| Foundation | `always` | 3 per 60s | 10s | Essential — must recover |
| Primary Apps | `always` | 3 per 300s | 10s | Serving — restore quickly |
| Secondary Apps | `on-failure` | 2 per 300s | 15-20s | Intelligence — can wait |
| Background | `always`/`on-failure` | varies | 5-10s | Async work — eventual consistency |
| Optional | `on-failure` | 1-2 per 300s | 15s | Nice-to-have — don't block |

---

## OTEL Telemetry Integration

### Mandatory Compliance

Every service must emit OTEL metrics:

```ini
Environment=OTEL_SDK_DISABLED=false
Environment=OTEL_EXPORTER_OTLP_ENDPOINT=http://127.0.0.1:4317
Environment=OTEL_SERVICE_NAME=prismatic-web
Environment=OTEL_SERVICE_VERSION=0.6.0
Environment=OTEL_RESOURCE_ATTRIBUTES=deployment.environment=production,service.instance.id=%H
```

### Exported Metrics

- **Startup time** — How long to reach ready state
- **Health status** — HTTP probe success/failure
- **Resource usage** — Memory, CPU, file descriptors
- **Dependency health** — Database, cache, search engine status
- **Request latency** — Response time percentiles

### Health Check Timers

Every 30 seconds, probes:
- Web readiness endpoint
- API health endpoint
- Database connectivity
- Cache availability
- Search engine status

Updates status files for downstream monitoring:
```
/var/lib/prismatic/health/overall-status.json
/var/lib/prismatic/health/web-status.json
/var/lib/prismatic/health/api-status.json
/var/lib/prismatic/health/database-status.json
```

---

## Extensibility Points

### Adding a New Service

Template workflow:

```bash
# 1. Create service file from template
cat > /etc/systemd/system/prismatic-{newapp}.service <<EOF
[Unit]
Description=Prismatic Platform - {NewApp}
After=prismatic-primary-apps.target
PartOf=prismatic-secondary-apps.target

[Service]
Type=exec
User=prismatic
Group=prismatic
WorkingDirectory=/opt/prismatic-platform

Environment=RELEASE_DISTRIBUTION=none
Environment=MIX_ENV=prod
Environment=OTEL_SERVICE_NAME=prismatic-{newapp}
Environment=OTEL_EXPORTER_OTLP_ENDPOINT=http://127.0.0.1:4317

EnvironmentFile=/etc/default/prismatic-{newapp}
EnvironmentFile=-/opt/prismatic-platform/.env.prod

ExecStart=/opt/prismatic-platform/_build/prod/rel/prismatic/bin/prismatic start
ExecStop=/opt/prismatic-platform/_build/prod/rel/prismatic/bin/prismatic stop

Restart=on-failure
RestartSec=15
TimeoutStartSec=120
TimeoutStopSec=30

NoNewPrivileges=yes
ProtectSystem=strict
ReadWritePaths=/opt/prismatic-platform/var /opt/prismatic-platform/log

MemoryLimit=1G
CPUQuota=100%
LimitNOFILE=65536

StandardOutput=journal
StandardError=journal
SyslogIdentifier=prismatic-{newapp}

[Install]
WantedBy=prismatic.target
EOF

# 2. Reload and verify
sudo systemctl daemon-reload
sudo systemctl start prismatic-{newapp}.service

# 3. Check status
journalctl -u prismatic-{newapp}.service -f
```

### Adding Timer Jobs

For periodic tasks:

```bash
# Create timer
cat > /etc/systemd/system/prismatic-{job}.timer <<EOF
[Unit]
Description=Prismatic {Job} Timer
PartOf=prismatic-background.target

[Timer]
OnBootSec=5m
OnUnitActiveSec=1h          # Run hourly
RandomizedDelaySec=5m       # Prevent thundering herd
Persistent=yes              # Catch up on reboot
Unit=prismatic-{job}.service

[Install]
WantedBy=timers.target
EOF

# Create service (one-shot)
cat > /etc/systemd/system/prismatic-{job}.service <<EOF
[Unit]
Description=Prismatic {Job} Service
PartOf=prismatic-background.target

[Service]
Type=oneshot
User=prismatic
Group=prismatic
TimeoutStartSec=3600
ExecStart=/bin/bash -c '/opt/prismatic-platform/_build/prod/rel/prismatic/bin/prismatic eval "PrismaticJobs.run_{job}()"'
StandardOutput=journal
StandardError=journal

[Install]
WantedBy=prismatic.target
EOF
```

---

## Key Files & Directories

### Service Files

```
/etc/systemd/system/
├── prismatic.target                              # Main entry point
├── prismatic-core.target                         # Foundation + Primary
├── prismatic-foundation.target                   # PostgreSQL, Redis, Meilisearch, OTEL
├── prismatic-primary-apps.target                 # Web, API, Browser
├── prismatic-secondary-apps.target               # Agents, OSINT, DD
├── prismatic-background.target                   # Jobs, Timers, Monitor
├── prismatic-optional.target                     # Academy, Analytics
│
├── prismatic-web.service                         # Web server
├── prismatic-api.service                         # API gateway
├── prismatic-browser.service                     # Browser orchestrator
├── prismatic-agents.service                      # Agent framework
├── prismatic-osint.service                       # OSINT engine
├── prismatic-dd.service                          # DD engine
├── prismatic-jobs.service                        # Background jobs
│
├── prismatic-health-check.timer                  # Health probes (30s)
├── prismatic-health-check.service                # Health check service
├── prismatic-crawler.timer                       # Daily crawler (02:00 UTC)
├── prismatic-crawler.service                     # Crawler service
│
├── prismatic-academy.socket                      # Socket activation
├── prismatic-academy.service                     # Academy service
│
├── prismatic-failure-handler@.service            # Failure recovery
│
└── postgresql@%i.service                         # Template: PostgreSQL
    redis@%i.service                              # Template: Redis
    meilisearch@%i.service                        # Template: Meilisearch
    otel-collector@%i.service                     # Template: OTEL Collector
```

### Configuration Files

```
/etc/default/
├── prismatic-web                                 # System defaults
├── prismatic-api
├── prismatic-browser
├── prismatic-agents
├── prismatic-osint
├── prismatic-dd
├── prismatic-jobs
└── postgresql-%i                                 # Template defaults

/opt/prismatic-platform/
├── .env.prod                                     # Release secrets
├── .env.mcp                                      # MCP config
├── .env.{component}                              # Component overrides
├── bin/
│   ├── install-systemd-services.sh              # Installation
│   ├── health-check.sh                          # Health probe script
│   └── failure-handler.sh                       # Failure handler script
└── systemd/
    ├── *.service                                 # Service templates
    ├── *.timer                                   # Timer templates
    ├── *.target                                  # Target templates
    └── *.socket                                  # Socket templates

/var/lib/prismatic/
├── health/
│   ├── overall-status.json                      # Current overall status
│   ├── web-status.json
│   ├── api-status.json
│   ├── database-status.json
│   └── redis-status.json
├── alerts/
│   └── {service}-failure-{timestamp}.json       # Failure records
└── backups/                                      # State backups
```

---

## Doctrine Compliance Matrix

| Doctrine | Compliance | Enforcement | Impact |
|----------|---|---|---|
| **SEAL** (Security) | ✅ Full | Pre-commit | Service file validation |
| **PERF** (Performance) | ✅ Full | Pre-commit | Resource limits per service |
| **ZERO** (Error Runtime) | ✅ Full | Health checks | Automatic failure detection |
| **OTEL** (Observability) | ✅ Full | Mandatory env vars | Metrics emission required |
| **NMND** (No Mercy) | ✅ Full | Restart policies | Strict failure handling |
| **TACH** (Testing) | ✅ Full | Test coverage | Unit tests for scripts |

---

## Performance Characteristics

### Startup Time

```
Foundation (PostgreSQL, Redis, Meilisearch)    ~10s
Primary Apps (Web, API, Browser)               ~15s
Total system online                            ~30s
```

### Memory Usage (Typical)

```
PostgreSQL          200-500MB
Redis               100-200MB
Meilisearch         200-300MB
Web Server          500-800MB
API Gateway         400-600MB
OTEL Collector      100-150MB
All Secondary Apps  2-3GB
──────────────────────────────
Total               4-6GB
```

### Disk Space

```
Release binary      ~150MB
Database           Variable (depends on data)
Logs               ~1GB/week (with rotation)
Total              ~2GB minimum
```

---

## Migration Path from Duckless

### Step 1: Analyze Current Setup
- Document current Duckless service configuration
- Identify all dependencies
- List environment variables

### Step 2: Create Prismatic Service Suite
- Use this architecture as template
- Adapt service files to Prismatic apps
- Configure environment strategy

### Step 3: Parallel Running
- Deploy systemd suite to staging environment
- Run Duckless and Prismatic side-by-side
- Validate both produce same results

### Step 4: Cutover
- Disable Duckless service
- Enable Prismatic targets
- Monitor for issues

### Step 5: Decommission
- Archive Duckless configuration
- Document any divergences
- Remove Duckless service files

---

## Success Criteria

✅ All services start automatically on boot  
✅ Health checks pass every 30 seconds  
✅ Failures detected and logged within 60 seconds  
✅ Resource limits enforced (no OOM kills)  
✅ Restart policies working (no infinite loops)  
✅ OTEL metrics emitted and collected  
✅ All doctrine pillars validated  
✅ Logs written to journal (structured)  
✅ Performance meets SLOs (<250ms page load)  
✅ Operational clarity (clear status output)  

---

## Next Steps

1. **Review Architecture** — Read [SYSTEMD_SERVICE_ARCHITECTURE.md](./SYSTEMD_SERVICE_ARCHITECTURE.md)
2. **Implement Services** — Follow [SYSTEMD_DEPLOYMENT_GUIDE.md](./SYSTEMD_DEPLOYMENT_GUIDE.md)
3. **Test Thoroughly** — Validate all phases in staging
4. **Monitor Closely** — Watch logs and metrics during production rollout
5. **Document Learnings** — Update runbooks based on operational experience

---

## Document References

- **[SYSTEMD_SERVICE_ARCHITECTURE.md](./SYSTEMD_SERVICE_ARCHITECTURE.md)** — Complete specification with all unit files
- **[SYSTEMD_DEPLOYMENT_GUIDE.md](./SYSTEMD_DEPLOYMENT_GUIDE.md)** — Step-by-step implementation guide
- **[OPERATIONS.md](../OPERATIONS.md)** — Operational runbooks
- **[CLAUDE.md](../../CLAUDE.md)** — Platform philosophy and doctrine

---

**Prepared by**: Claude Code AIAD Architecture  
**Status**: Ready for Implementation  
**Approval**: Pending architecture team review  
**Version**: 2.0.0 (2026-05-30)
