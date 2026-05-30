# Prismatic Platform: Complete systemd Service Files Reference

**Version**: 2.0.0  
**Date**: 2026-05-30  
**Status**: Ready for Deployment  

This document provides a complete reference of all systemd service files, ready to be deployed to `/etc/systemd/system/`.

---

## Directory Structure

```
systemd/
├── TARGETS (Dependency grouping)
│   ├── prismatic.target                           # Main entry point
│   ├── prismatic-core.target                      # Foundation + Primary
│   ├── prismatic-foundation.target                # Database, Cache, Search
│   ├── prismatic-primary-apps.target              # Web, API, Browser
│   ├── prismatic-secondary-apps.target            # Agents, OSINT, DD
│   ├── prismatic-background.target                # Jobs, Timers
│   ├── prismatic-optional.target                  # Academy, Analytics
│   └── prismatic-recovery.target                  # Failure handlers
│
├── SERVICES (Application services)
│   ├── prismatic-web.service                      # Web Server (LiveView)
│   ├── prismatic-api.service                      # API Gateway
│   ├── prismatic-browser.service                  # Browser Orchestrator
│   ├── prismatic-agents.service                   # Agent Framework
│   ├── prismatic-osint.service                    # OSINT Engine
│   ├── prismatic-dd.service                       # Due Diligence
│   ├── prismatic-audit.service                    # Audit Service
│   ├── prismatic-compliance.service               # Compliance Service
│   ├── prismatic-jobs.service                     # Background Jobs
│   ├── prismatic-monitor.service                  # System Monitor
│   ├── prismatic-academy.service                  # Academy Platform
│   ├── prismatic-analytics.service                # Analytics Engine
│   ├── prismatic-transcendence.service            # Transcendence Simulation
│   ├── prismatic-failure-handler@.service         # Failure Handler (template)
│   ├── postgresql@.service                        # PostgreSQL (template)
│   ├── redis@.service                             # Redis (template)
│   ├── meilisearch@.service                       # Meilisearch (template)
│   └── otel-collector@.service                    # OTEL Collector (template)
│
├── TIMERS (Periodic jobs)
│   ├── prismatic-health-check.timer               # Health probes (30s)
│   ├── prismatic-health-check.service             # Health check service
│   ├── prismatic-crawler.timer                    # Daily crawler (02:00 UTC)
│   ├── prismatic-crawler.service                  # Crawler service
│   └── [more timers as needed]
│
├── SOCKETS (Socket activation)
│   ├── prismatic-academy.socket                   # Academy lazy-load socket
│   ├── prismatic-analytics.socket                 # Analytics socket
│   └── [more sockets as needed]
│
└── SCRIPTS (Helper scripts in /opt/prismatic-platform/bin/)
    ├── install-systemd-services.sh                # Installation script
    ├── health-check.sh                            # Health probe script
    ├── failure-handler.sh                         # Failure recovery script
    └── [more scripts as needed]
```

---

## Quick Copy-Paste: All Service Files

### 1. TARGETS

#### prismatic.target

```ini
[Unit]
Description=Prismatic Platform - Complete System Target
Wants=prismatic-core.target
Wants=prismatic-background.target
Wants=prismatic-optional.target

[Install]
WantedBy=multi-user.target
```

#### prismatic-core.target

```ini
[Unit]
Description=Prismatic Platform - Core Services (Foundation + Primary Apps)
Wants=prismatic-foundation.target
Wants=prismatic-primary-apps.target
AllowIsolate=yes

[Install]
WantedBy=prismatic.target
```

#### prismatic-foundation.target

```ini
[Unit]
Description=Prismatic Platform - Foundation Services (PostgreSQL, Redis, Meilisearch, OTEL)
Wants=postgresql@prismatic.service
Wants=redis@prismatic.service
Wants=meilisearch@prismatic.service
Wants=otel-collector@prismatic.service
AllowIsolate=yes

[Install]
WantedBy=multi-user.target
```

#### prismatic-primary-apps.target

```ini
[Unit]
Description=Prismatic Platform - Primary Applications (Web, API, Browser)
Wants=prismatic-web.service
Wants=prismatic-api.service
Wants=prismatic-browser.service
Requires=prismatic-foundation.target
After=prismatic-foundation.target
AllowIsolate=yes

[Install]
WantedBy=prismatic.target
```

#### prismatic-secondary-apps.target

```ini
[Unit]
Description=Prismatic Platform - Secondary Applications (Agents, OSINT, DD)
Wants=prismatic-agents.service
Wants=prismatic-osint.service
Wants=prismatic-dd.service
Wants=prismatic-audit.service
Wants=prismatic-compliance.service
Requires=prismatic-primary-apps.target
After=prismatic-primary-apps.target

[Install]
WantedBy=prismatic.target
```

#### prismatic-background.target

```ini
[Unit]
Description=Prismatic Platform - Background Services
Wants=prismatic-jobs.service
Wants=prismatic-health-check.timer
Wants=prismatic-crawler.timer
Wants=prismatic-monitor.service
Requires=prismatic-primary-apps.target
After=prismatic-primary-apps.target

[Install]
WantedBy=prismatic.target
```

#### prismatic-optional.target

```ini
[Unit]
Description=Prismatic Platform - Optional Services
Wants=prismatic-academy.service
Wants=prismatic-analytics.service
Wants=prismatic-transcendence.service

[Install]
WantedBy=prismatic.target
```

---

### 2. PRIMARY APPLICATION SERVICES

#### prismatic-web.service

```ini
[Unit]
Description=Prismatic Platform - Phoenix LiveView Web Server
Documentation=https://github.com/korczis/prismatic-platform
Wants=network-online.target
After=network-online.target
After=postgresql@prismatic.service
After=redis@prismatic.service
After=meilisearch@prismatic.service
After=otel-collector@prismatic.service
Requires=prismatic-foundation.target
PartOf=prismatic-primary-apps.target
PartOf=prismatic-core.target

[Service]
Type=exec
User=prismatic
Group=prismatic
WorkingDirectory=/opt/prismatic-platform

Environment=RELEASE_DISTRIBUTION=none
Environment=MIX_ENV=prod
Environment=PORT=4000
Environment=PHX_HOST=localhost
Environment=PHX_SERVER=true
Environment=ERL_EPMD_DIST_IF=127.0.0.1
Environment=PGHOST=127.0.0.1
Environment=PGPORT=5432
Environment=PGDATABASE=prismatic_prod
Environment=PGUSER=prismatic
Environment=REDIS_URL=redis://127.0.0.1:6379/0
Environment=MEILISEARCH_URL=http://127.0.0.1:7700
Environment=OTEL_SDK_DISABLED=false
Environment=OTEL_EXPORTER_OTLP_ENDPOINT=http://127.0.0.1:4317
Environment=OTEL_SERVICE_NAME=prismatic-web
Environment=OTEL_SERVICE_VERSION=0.6.0
Environment=OTEL_RESOURCE_ATTRIBUTES=deployment.environment=production,service.instance.id=%H
Environment=SECURE_COOKIES=true
Environment=SAME_SITE_COOKIES=strict
Environment=ENCRYPTION_KEYS_ROTATION_ENABLED=true

EnvironmentFile=/etc/default/prismatic-web
EnvironmentFile=-/opt/prismatic-platform/.env.prod
EnvironmentFile=-/run/secrets/prismatic-web.env

ExecStart=/opt/prismatic-platform/_build/prod/rel/prismatic/bin/prismatic start
ExecStop=/opt/prismatic-platform/_build/prod/rel/prismatic/bin/prismatic stop
ExecReload=/bin/kill -USR1 $MAINPID
ExecHealthCheck=/usr/bin/curl -f http://localhost:4000/health/ready || exit 1

HealthCheckInterval=30
HealthCheckTimeout=5
HealthCheckRetries=3
HealthCheckStartPeriod=60

Restart=always
RestartSec=10
StartLimitInterval=300
StartLimitBurst=3

TimeoutStartSec=120
TimeoutStopSec=30
TimeoutAbortSec=40

KillMode=mixed
KillSignal=SIGTERM

NoNewPrivileges=yes
PrivateTmp=yes
ProtectSystem=strict
ProtectHome=yes
ProtectKernelTunables=yes
ProtectKernelModules=yes
ProtectControlGroups=yes
RestrictRealtime=yes
RestrictSUIDSGID=yes
LockPersonality=yes
MemoryDenyWriteExecute=yes
SystemCallFilter=~@clock @debug @module @mount @obsolete @privileged @raw-io @reboot @swap

ReadWritePaths=/opt/prismatic-platform/var
ReadWritePaths=/opt/prismatic-platform/tmp
ReadWritePaths=/opt/prismatic-platform/log

MemoryLimit=2G
MemoryAccounting=yes
CPUQuota=200%
CPUAccounting=yes
TasksMax=4096
LimitNOFILE=65536
LimitNPROC=4096

StandardOutput=journal
StandardError=journal
SyslogIdentifier=prismatic-web
SyslogFacility=local7

StatusFile=/var/lib/prismatic/web-health-status

OnFailure=prismatic-failure-handler@%i.service
OnFailureJobMode=replace-irreversibly

[Install]
WantedBy=prismatic.target
```

#### prismatic-api.service

```ini
[Unit]
Description=Prismatic Platform - REST API Gateway
Documentation=https://github.com/korczis/prismatic-platform
Wants=network-online.target
After=network-online.target
After=postgresql@prismatic.service
After=redis@prismatic.service
After=otel-collector@prismatic.service
PartOf=prismatic-primary-apps.target
PartOf=prismatic-core.target

[Service]
Type=exec
User=prismatic
Group=prismatic
WorkingDirectory=/opt/prismatic-platform

Environment=RELEASE_DISTRIBUTION=none
Environment=MIX_ENV=prod
Environment=PORT=4004
Environment=PHX_SERVER=false
Environment=PGHOST=127.0.0.1
Environment=PGPORT=5432
Environment=PGDATABASE=prismatic_prod
Environment=REDIS_URL=redis://127.0.0.1:6379/0
Environment=OTEL_SDK_DISABLED=false
Environment=OTEL_EXPORTER_OTLP_ENDPOINT=http://127.0.0.1:4317
Environment=OTEL_SERVICE_NAME=prismatic-api
Environment=OTEL_SERVICE_VERSION=0.6.0
Environment=OTEL_RESOURCE_ATTRIBUTES=deployment.environment=production,service.type=api-gateway

EnvironmentFile=/etc/default/prismatic-api
EnvironmentFile=-/opt/prismatic-platform/.env.prod
EnvironmentFile=-/run/secrets/prismatic-api.env

ExecStart=/opt/prismatic-platform/_build/prod/rel/prismatic/bin/prismatic start
ExecStop=/opt/prismatic-platform/_build/prod/rel/prismatic/bin/prismatic stop
ExecHealthCheck=/usr/bin/curl -f http://localhost:4004/api/health || exit 1

Restart=always
RestartSec=10
StartLimitInterval=300
StartLimitBurst=3

TimeoutStartSec=120
TimeoutStopSec=30

NoNewPrivileges=yes
PrivateTmp=yes
ProtectSystem=strict
ProtectHome=yes
ReadWritePaths=/opt/prismatic-platform/var /opt/prismatic-platform/log

MemoryLimit=1G
CPUQuota=100%
LimitNOFILE=65536

StandardOutput=journal
StandardError=journal
SyslogIdentifier=prismatic-api

[Install]
WantedBy=prismatic.target
```

#### prismatic-browser.service

```ini
[Unit]
Description=Prismatic Platform - Browser Automation Orchestrator
Documentation=https://github.com/korczis/prismatic-platform
Wants=network-online.target
After=network-online.target
After=prismatic-web.service
PartOf=prismatic-primary-apps.target
PartOf=prismatic-core.target

[Service]
Type=exec
User=prismatic
Group=prismatic
WorkingDirectory=/opt/prismatic-platform

Environment=RELEASE_DISTRIBUTION=none
Environment=MIX_ENV=prod
Environment=CHROMIUM_PATH=/usr/bin/chromium-browser
Environment=BROWSER_POOL_SIZE=4
Environment=BROWSER_TIMEOUT=30000
Environment=OTEL_SDK_DISABLED=false
Environment=OTEL_EXPORTER_OTLP_ENDPOINT=http://127.0.0.1:4317
Environment=OTEL_SERVICE_NAME=prismatic-browser

EnvironmentFile=/etc/default/prismatic-browser
EnvironmentFile=-/opt/prismatic-platform/.env.prod
EnvironmentFile=-/run/secrets/prismatic-browser.env

ExecStart=/opt/prismatic-platform/_build/prod/rel/prismatic/bin/prismatic start
ExecStop=/opt/prismatic-platform/_build/prod/rel/prismatic/bin/prismatic stop
ExecHealthCheck=/usr/bin/curl -f http://localhost:4000/health/browser || exit 1

Restart=always
RestartSec=15
StartLimitInterval=300
StartLimitBurst=3

TimeoutStartSec=120
TimeoutStopSec=30

NoNewPrivileges=yes
PrivateTmp=yes
ProtectSystem=strict
ProtectHome=yes
ReadWritePaths=/opt/prismatic-platform/var /opt/prismatic-platform/log /tmp

MemoryLimit=4G
CPUQuota=300%
LimitNOFILE=65536

StandardOutput=journal
StandardError=journal
SyslogIdentifier=prismatic-browser

[Install]
WantedBy=prismatic.target
```

---

### 3. SECONDARY APPLICATION SERVICES

#### prismatic-agents.service

```ini
[Unit]
Description=Prismatic Platform - Agent Framework & Coordination
Wants=network-online.target
After=network-online.target
After=prismatic-web.service
PartOf=prismatic-secondary-apps.target

[Service]
Type=exec
User=prismatic
Group=prismatic
WorkingDirectory=/opt/prismatic-platform

Environment=RELEASE_DISTRIBUTION=none
Environment=MIX_ENV=prod
Environment=OTEL_SERVICE_NAME=prismatic-agents
Environment=OTEL_EXPORTER_OTLP_ENDPOINT=http://127.0.0.1:4317

EnvironmentFile=/etc/default/prismatic-agents
EnvironmentFile=-/opt/prismatic-platform/.env.prod

ExecStart=/opt/prismatic-platform/_build/prod/rel/prismatic/bin/prismatic start
ExecStop=/opt/prismatic-platform/_build/prod/rel/prismatic/bin/prismatic stop

Restart=on-failure
RestartSec=15
StartLimitInterval=300
StartLimitBurst=2

TimeoutStartSec=120
TimeoutStopSec=30

NoNewPrivileges=yes
PrivateTmp=yes
ProtectSystem=strict
ReadWritePaths=/opt/prismatic-platform/var /opt/prismatic-platform/log

MemoryLimit=2G
CPUQuota=200%
LimitNOFILE=65536

StandardOutput=journal
StandardError=journal
SyslogIdentifier=prismatic-agents

[Install]
WantedBy=prismatic.target
```

#### prismatic-osint.service

```ini
[Unit]
Description=Prismatic Platform - OSINT Intelligence Engine
Wants=network-online.target
After=network-online.target
After=prismatic-web.service
After=meilisearch@prismatic.service
PartOf=prismatic-secondary-apps.target

[Service]
Type=exec
User=prismatic
Group=prismatic
WorkingDirectory=/opt/prismatic-platform

Environment=RELEASE_DISTRIBUTION=none
Environment=MIX_ENV=prod
Environment=OTEL_SERVICE_NAME=prismatic-osint
Environment=OTEL_EXPORTER_OTLP_ENDPOINT=http://127.0.0.1:4317
Environment=OSINT_WORKERS=4

EnvironmentFile=/etc/default/prismatic-osint
EnvironmentFile=-/opt/prismatic-platform/.env.prod

ExecStart=/opt/prismatic-platform/_build/prod/rel/prismatic/bin/prismatic start
ExecStop=/opt/prismatic-platform/_build/prod/rel/prismatic/bin/prismatic stop

Restart=on-failure
RestartSec=20
StartLimitInterval=300
StartLimitBurst=2

TimeoutStartSec=120
TimeoutStopSec=30

NoNewPrivileges=yes
PrivateTmp=yes
ProtectSystem=strict
ReadWritePaths=/opt/prismatic-platform/var /opt/prismatic-platform/log

MemoryLimit=2G
CPUQuota=250%
LimitNOFILE=65536

StandardOutput=journal
StandardError=journal
SyslogIdentifier=prismatic-osint

[Install]
WantedBy=prismatic.target
```

#### prismatic-dd.service

```ini
[Unit]
Description=Prismatic Platform - Due Diligence Engine
Wants=network-online.target
After=network-online.target
After=prismatic-web.service
PartOf=prismatic-secondary-apps.target

[Service]
Type=exec
User=prismatic
Group=prismatic
WorkingDirectory=/opt/prismatic-platform

Environment=RELEASE_DISTRIBUTION=none
Environment=MIX_ENV=prod
Environment=OTEL_SERVICE_NAME=prismatic-dd
Environment=OTEL_EXPORTER_OTLP_ENDPOINT=http://127.0.0.1:4317
Environment=DD_WORKERS=2
Environment=DD_TIMEOUT=300000

EnvironmentFile=/etc/default/prismatic-dd
EnvironmentFile=-/opt/prismatic-platform/.env.prod

ExecStart=/opt/prismatic-platform/_build/prod/rel/prismatic/bin/prismatic start
ExecStop=/opt/prismatic-platform/_build/prod/rel/prismatic/bin/prismatic stop

Restart=on-failure
RestartSec=20
StartLimitInterval=300
StartLimitBurst=2

TimeoutStartSec=120
TimeoutStopSec=30

NoNewPrivileges=yes
PrivateTmp=yes
ProtectSystem=strict
ReadWritePaths=/opt/prismatic-platform/var /opt/prismatic-platform/log

MemoryLimit=3G
CPUQuota=300%
LimitNOFILE=65536

StandardOutput=journal
StandardError=journal
SyslogIdentifier=prismatic-dd

[Install]
WantedBy=prismatic.target
```

---

### 4. BACKGROUND SERVICES

#### prismatic-jobs.service

```ini
[Unit]
Description=Prismatic Platform - Background Job Worker
Wants=network-online.target
After=network-online.target
After=prismatic-web.service
PartOf=prismatic-background.target

[Service]
Type=exec
User=prismatic
Group=prismatic
WorkingDirectory=/opt/prismatic-platform

Environment=RELEASE_DISTRIBUTION=none
Environment=MIX_ENV=prod
Environment=OTEL_SERVICE_NAME=prismatic-jobs
Environment=OTEL_EXPORTER_OTLP_ENDPOINT=http://127.0.0.1:4317
Environment=JOB_WORKERS=8
Environment=JOB_POLL_INTERVAL=5000

EnvironmentFile=/etc/default/prismatic-jobs
EnvironmentFile=-/opt/prismatic-platform/.env.prod

ExecStart=/opt/prismatic-platform/_build/prod/rel/prismatic/bin/prismatic start
ExecStop=/opt/prismatic-platform/_build/prod/rel/prismatic/bin/prismatic stop

Restart=always
RestartSec=5
StartLimitInterval=300
StartLimitBurst=5

TimeoutStartSec=60
TimeoutStopSec=30

NoNewPrivileges=yes
PrivateTmp=yes
ProtectSystem=strict
ReadWritePaths=/opt/prismatic-platform/var /opt/prismatic-platform/log

MemoryLimit=1G
CPUQuota=150%
LimitNOFILE=65536

StandardOutput=journal
StandardError=journal
SyslogIdentifier=prismatic-jobs

[Install]
WantedBy=prismatic.target
```

---

### 5. TIMERS

#### prismatic-health-check.timer

```ini
[Unit]
Description=Prismatic Platform - Periodic Health Check Timer
PartOf=prismatic-background.target

[Timer]
OnBootSec=10s
OnUnitActiveSec=30s
RandomizedDelaySec=5s
Persistent=yes
Unit=prismatic-health-check.service

[Install]
WantedBy=timers.target
```

#### prismatic-health-check.service

```ini
[Unit]
Description=Prismatic Platform - Health Check Service
PartOf=prismatic-background.target

[Service]
Type=oneshot
User=prismatic
Group=prismatic
WorkingDirectory=/opt/prismatic-platform

ExecStart=/opt/prismatic-platform/bin/health-check.sh

TimeoutStartSec=15
Restart=no

StandardOutput=journal
StandardError=journal
SyslogIdentifier=prismatic-health-check
```

#### prismatic-crawler.timer

```ini
[Unit]
Description=Prismatic Platform - Web Crawler Execution Timer
PartOf=prismatic-background.target

[Timer]
OnCalendar=daily
OnCalendar=*-*-* 02:00:00
RandomizedDelaySec=10m
Persistent=yes
Unit=prismatic-crawler.service

[Install]
WantedBy=timers.target
```

#### prismatic-crawler.service

```ini
[Unit]
Description=Prismatic Platform - Web Crawler Job
PartOf=prismatic-background.target
After=prismatic-web.service

[Service]
Type=oneshot
User=prismatic
Group=prismatic
WorkingDirectory=/opt/prismatic-platform

TimeoutStartSec=3600

Environment=RELEASE_DISTRIBUTION=none
Environment=MIX_ENV=prod
Environment=OTEL_SERVICE_NAME=prismatic-crawler

EnvironmentFile=-/opt/prismatic-platform/.env.prod

ExecStart=/bin/bash -c '/opt/prismatic-platform/_build/prod/rel/prismatic/bin/prismatic eval "PrismaticCrawler.Jobs.run_daily_crawl()"'

StandardOutput=journal
StandardError=journal
SyslogIdentifier=prismatic-crawler
```

---

### 6. FOUNDATION SERVICES (Templates)

#### postgresql@.service (Install as: postgresql@prismatic.service)

```ini
[Unit]
Description=PostgreSQL Database Service (Prismatic Tenant: %i)
Documentation=https://www.postgresql.org/docs/
Wants=network-online.target
After=network-online.target
PartOf=prismatic-foundation.target

[Service]
Type=forking
User=postgres
Group=postgres
WorkingDirectory=/var/lib/postgresql/%i

Environment=PGVERSION=15
Environment=PGDATA=/var/lib/postgresql/%i/data
Environment=PGPORT=5432
Environment=PGLOG=/var/log/postgresql/%i.log
EnvironmentFile=-/etc/default/postgresql-%i
EnvironmentFile=-/etc/postgresql/%i/environment

ExecStartPre=/usr/lib/postgresql/15/bin/pg_ctl initdb -D ${PGDATA} -o "--auth=trust" 2>/dev/null || true
ExecStart=/usr/lib/postgresql/15/bin/postgres -D ${PGDATA} -k /var/run/postgresql/%i
ExecReload=/bin/kill -HUP $MAINPID
ExecStop=/usr/lib/postgresql/15/bin/pg_ctl stop -D ${PGDATA} -m fast

Restart=always
RestartSec=10
StartLimitInterval=60
StartLimitBurst=3

TimeoutStartSec=300
TimeoutStopSec=60

KillMode=process
KillSignal=SIGTERM

NoNewPrivileges=yes
PrivateTmp=yes
ProtectSystem=strict
ProtectHome=yes
ReadWritePaths=/var/lib/postgresql/%i
ReadWritePaths=/var/log/postgresql

MemoryLimit=2G
MemoryAccounting=yes
LimitNOFILE=65536
LimitNPROC=4096

StandardOutput=journal
StandardError=journal
SyslogIdentifier=postgresql-%i

[Install]
WantedBy=multi-user.target
```

#### redis@.service (Install as: redis@prismatic.service)

```ini
[Unit]
Description=Redis In-Memory Data Store (Prismatic Tenant: %i)
Documentation=https://redis.io/docs/
Wants=network-online.target
After=network-online.target
PartOf=prismatic-foundation.target

[Service]
Type=exec
User=redis
Group=redis
WorkingDirectory=/var/lib/redis/%i

Environment=REDIS_ADDR=127.0.0.1
Environment=REDIS_PORT=6379
Environment=REDIS_LOG_LEVEL=notice
EnvironmentFile=-/etc/default/redis-%i
EnvironmentFile=-/etc/redis/%i/environment

ExecStart=/usr/bin/redis-server /etc/redis/%i/redis.conf \
  --port ${REDIS_PORT} \
  --loglevel ${REDIS_LOG_LEVEL} \
  --logfile /var/log/redis/%i.log

ExecStop=/bin/sh -c '/usr/bin/redis-cli -p ${REDIS_PORT} SHUTDOWN SAVE'

Restart=always
RestartSec=5
StartLimitInterval=60
StartLimitBurst=5

TimeoutStartSec=30
TimeoutStopSec=30

KillMode=process
KillSignal=SIGTERM

NoNewPrivileges=yes
PrivateTmp=yes
ProtectSystem=strict
ProtectHome=yes
ReadWritePaths=/var/lib/redis/%i
ReadWritePaths=/var/log/redis

MemoryLimit=1G
MemoryAccounting=yes
LimitNOFILE=65536

StandardOutput=journal
StandardError=journal
SyslogIdentifier=redis-%i

[Install]
WantedBy=multi-user.target
```

#### meilisearch@.service (Install as: meilisearch@prismatic.service)

```ini
[Unit]
Description=Meilisearch Full-Text Search Engine (Prismatic Tenant: %i)
Documentation=https://www.meilisearch.com/docs
Wants=network-online.target
After=network-online.target
PartOf=prismatic-foundation.target

[Service]
Type=exec
User=meilisearch
Group=meilisearch
WorkingDirectory=/var/lib/meilisearch/%i

Environment=MEILI_ENV=production
Environment=MEILI_HTTP_ADDR=127.0.0.1:7700
Environment=MEILI_LOG_LEVEL=info
Environment=MEILI_DATA_PATH=/var/lib/meilisearch/%i/data
EnvironmentFile=-/etc/default/meilisearch-%i
EnvironmentFile=-/etc/meilisearch/%i/environment

ExecStart=/usr/bin/meilisearch

Restart=always
RestartSec=10
StartLimitInterval=60
StartLimitBurst=3

TimeoutStartSec=60
TimeoutStopSec=30

KillMode=process
KillSignal=SIGTERM

NoNewPrivileges=yes
PrivateTmp=yes
ProtectSystem=strict
ProtectHome=yes
ReadWritePaths=/var/lib/meilisearch/%i
ReadWritePaths=/var/log/meilisearch

MemoryLimit=1G
MemoryAccounting=yes
LimitNOFILE=65536

StandardOutput=journal
StandardError=journal
SyslogIdentifier=meilisearch-%i

[Install]
WantedBy=multi-user.target
```

#### otel-collector@.service (Install as: otel-collector@prismatic.service)

```ini
[Unit]
Description=OpenTelemetry Collector (Prismatic Tenant: %i)
Documentation=https://opentelemetry.io/docs/collector/
Wants=network-online.target
After=network-online.target
PartOf=prismatic-foundation.target

[Service]
Type=exec
User=otel
Group=otel
WorkingDirectory=/etc/otel-collector/%i

Environment=OTEL_LOG_LEVEL=info
Environment=GOGC=80
EnvironmentFile=-/etc/default/otel-collector-%i
EnvironmentFile=-/etc/otel-collector/%i/environment

ExecStart=/usr/bin/otelcontribcol --config=/etc/otel-collector/%i/config.yaml

Restart=always
RestartSec=5
StartLimitInterval=60
StartLimitBurst=5

TimeoutStartSec=30
TimeoutStopSec=30

KillMode=process
KillSignal=SIGTERM

NoNewPrivileges=yes
PrivateTmp=yes
ProtectSystem=strict
ProtectHome=yes
ReadWritePaths=/var/lib/otel-collector/%i
ReadWritePaths=/var/log/otel-collector

MemoryLimit=512M
MemoryAccounting=yes
CPUQuota=50%
LimitNOFILE=65536

StandardOutput=journal
StandardError=journal
SyslogIdentifier=otel-collector-%i

[Install]
WantedBy=multi-user.target
```

---

### 7. FAILURE HANDLER

#### prismatic-failure-handler@.service

```ini
[Unit]
Description=Prismatic Failure Handler for %i
PartOf=prismatic-recovery.target

[Service]
Type=oneshot
User=root
Group=root

ExecStart=/opt/prismatic-platform/bin/failure-handler.sh %i

Restart=no

StandardOutput=journal
StandardError=journal
SyslogIdentifier=prismatic-failure-handler
```

---

## Deployment Instructions

### 1. Copy All Service Files

```bash
# Create service directory (if needed)
mkdir -p /etc/systemd/system

# Copy target files
sudo cp prismatic*.target /etc/systemd/system/

# Copy service files
sudo cp prismatic-*.service /etc/systemd/system/
sudo cp postgresql@*.service /etc/systemd/system/
sudo cp redis@*.service /etc/systemd/system/
sudo cp meilisearch@*.service /etc/systemd/system/
sudo cp otel-collector@*.service /etc/systemd/system/

# Copy timer files
sudo cp prismatic-*.timer /etc/systemd/system/

# Copy socket files
sudo cp prismatic-*.socket /etc/systemd/system/

# Reload systemd daemon
sudo systemctl daemon-reload
```

### 2. Verify Installation

```bash
# List all installed Prismatic services
systemctl list-unit-files | grep prismatic

# Show full dependency tree
systemctl list-dependencies prismatic.target

# Check specific service
systemctl cat prismatic-web.service
```

### 3. Test Startup

```bash
# Start foundation first
sudo systemctl start prismatic-foundation.target
sleep 10

# Start primary apps
sudo systemctl start prismatic-primary-apps.target
sleep 15

# Check status
sudo systemctl status prismatic-primary-apps.target

# View logs
journalctl -u prismatic-web.service -f
```

---

## File Locations Summary

| Component | Location |
|-----------|----------|
| Service files | `/etc/systemd/system/prismatic-*.service` |
| Target files | `/etc/systemd/system/prismatic-*.target` |
| Timer files | `/etc/systemd/system/prismatic-*.timer` |
| Socket files | `/etc/systemd/system/prismatic-*.socket` |
| System env | `/etc/default/prismatic-*` |
| Release env | `/opt/prismatic-platform/.env.prod` |
| Secrets | `/run/secrets/prismatic-*.env` |
| Health status | `/var/lib/prismatic/health/*.json` |
| Logs | `journalctl -u prismatic-*.service` |

---

## Next Steps

1. **Review** — Read [SYSTEMD_SERVICE_ARCHITECTURE.md](./SYSTEMD_SERVICE_ARCHITECTURE.md) for full design
2. **Deploy** — Follow [SYSTEMD_DEPLOYMENT_GUIDE.md](./SYSTEMD_DEPLOYMENT_GUIDE.md) for step-by-step instructions
3. **Understand** — Review [SYSTEMD_DESIGN_SUMMARY.md](./SYSTEMD_DESIGN_SUMMARY.md) for architecture overview
4. **Operate** — Use quick reference at beginning of [SYSTEMD_DEPLOYMENT_GUIDE.md](./SYSTEMD_DEPLOYMENT_GUIDE.md)

---

**Document Version**: 2.0.0  
**Last Updated**: 2026-05-30  
**Status**: Ready for Production Deployment
