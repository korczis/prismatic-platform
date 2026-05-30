# Prismatic Platform - systemd Service Configuration Strategy Index

**Version**: 2.0.0  
**Date**: 2026-05-30  
**Scope**: PostgreSQL, TimescaleDB-as-PG, Meilisearch, Redis + Prismatic Application

---

## Quick Navigation

### For Deployment Teams

1. **Start**: Read [SYSTEMD_COMPREHENSIVE_STRATEGY.md](SYSTEMD_COMPREHENSIVE_STRATEGY.md) (28 KB)
   - Executive summary of the entire strategy
   - Architecture overview and 4-phase startup sequence
   - Installation checklist with 7 steps

2. **Reference**: Check [SYSTEMD_SERVICE_CONFIGURATION_STRATEGY.json](SYSTEMD_SERVICE_CONFIGURATION_STRATEGY.json) (30 KB)
   - Complete JSON configuration reference
   - Machine-readable service templates
   - Structured dependency and health check definitions

3. **Operational**: Use [NATIVE_DATASTORE_STACK.md](NATIVE_DATASTORE_STACK.md) (Czech/English)
   - Current environment-specific runbook
   - PostgreSQL 16.14, Redis 8.8.0, Meilisearch 1.27.0
   - Typical management commands

---

## Document Overview

### Main Documents (New - This Session)

| Document | Size | Purpose | Audience |
|----------|------|---------|----------|
| **SYSTEMD_COMPREHENSIVE_STRATEGY.md** | 28 KB | Complete strategy guide with all sections | Deployment, Ops, Security |
| **SYSTEMD_SERVICE_CONFIGURATION_STRATEGY.json** | 30 KB | Machine-readable configuration reference | Automation, Parsing, CI/CD |
| **SYSTEMD_STRATEGY_INDEX.md** | This file | Navigation and cross-reference | Everyone |

### Related Documents (Existing)

| Document | Size | Purpose |
|----------|------|---------|
| NATIVE_DATASTORE_STACK.md | 13 KB | Operational runbook for current environment |
| SYSTEMD_SERVICE_ARCHITECTURE.md | 46 KB | Deep-dive on service design patterns |
| SYSTEMD_DEPLOYMENT_GUIDE.md | 19 KB | Step-by-step deployment instructions |
| SYSTEMD_DESIGN_SUMMARY.md | 20 KB | Design decisions and rationale |
| SERVICE_FILES_REFERENCE.md | 26 KB | Complete systemd unit file reference |
| README_SYSTEMD_SUITE.md | 17 KB | High-level overview of systemd suite |

---

## Content Breakdown

### SYSTEMD_COMPREHENSIVE_STRATEGY.md

**Sections**:
1. Executive Summary (deliverables overview)
2. Architecture Overview (service stack visualization)
3. Service Templates (3 complete service files)
4. Service Dependencies (dependency matrix + orchestration)
5. Startup Sequence (4-phase boot strategy)
6. Health Checks (monitoring integration)
7. Logging & Journal Integration
8. Restart Policies (failure recovery)
9. Resource Limits (cgroup enforcement)
10. Security Hardening (defense-in-depth)
11. Installation Checklist (7 steps)
12. Troubleshooting Guide (common issues)
13. Additional Resources (documentation links)

**Best For**:
- Getting comprehensive overview of entire strategy
- Understanding service interactions and dependencies
- Following installation/deployment procedures
- Troubleshooting specific issues
- Security hardening decisions

### SYSTEMD_SERVICE_CONFIGURATION_STRATEGY.json

**Top-Level Keys**:
- `metadata`: Version, date, platform, target systems
- `service_templates`: postgresql.service, redis.service, meilisearch.service
  - unit_section
  - service_section
  - resource_limits
  - security_hardening
  - install_section
- `service_dependencies`: Dependency matrix, targets, orchestration rules
- `startup_sequence`: 4-phase startup with detailed tasks
- `health_checks`: Service-specific health check commands
- `logging_configuration`: Journal integration, log aggregation
- `restart_policies`: Service-specific restart strategies
- `resource_limits`: Memory, CPU, file descriptor configuration
- `security_hardening`: Process isolation, filesystem protection, audit logging
- `installation_targets`: Installation paths, checklists, post-installation config
- `troubleshooting`: Common issues and diagnostic commands

**Best For**:
- Machine parsing (CI/CD automation)
- Programmatic service configuration
- Validation and testing
- Structured data lookups
- Integration with deployment tools

---

## Key Sections Overview

### 1. Service Templates

**Three production-ready systemd service files**:

**postgresql.service**
- Type=notify (proper startup detection)
- User=postgres (non-root)
- 300s startup timeout (data recovery)
- 4G memory limit, 400% CPU
- TimescaleDB preloaded in shared_preload_libraries
- ExecStartPre for initialization
- ExecReload for configuration changes

**redis.service**
- Type=simple (BEAM-style management)
- User=redis (non-root)
- 30s startup timeout (fast)
- 2G memory limit, 200% CPU
- localhost-only binding (security)
- ExecReload for persistence

**meilisearch.service**
- Type=simple (stateless)
- User=meilisearch (non-root)
- 30s startup timeout (fast)
- 2G memory limit, 200% CPU
- Environment-based configuration
- Automatic snapshot creation

### 2. Service Dependencies

**Dependency Matrix**:
- postgresql.service: No dependencies (priority 1)
- redis.service: No dependencies (priority 2)
- meilisearch.service: No dependencies (priority 2)
- prismatic.service: Requires postgresql + redis (priority 10)

**Targets**:
- prismatic-foundation.target: Groups postgresql, redis, meilisearch
- prismatic-core.target: Groups foundation + prismatic

**Orchestration**:
- Stage 1: network-online.target (30s)
- Stage 2: postgresql.service (300s, blocks others)
- Stage 3: redis.service + meilisearch.service (parallel, 30s each)
- Stage 4: prismatic.service (30s, waits for all)

### 3. Startup Sequence (4 Phases)

**Phase 1**: Prerequisites (network connectivity)  
**Phase 2**: Foundation Services (database, cache, search)  
**Phase 3**: Application Layer (Prismatic platform)  
**Phase 4**: Optional Services (timers, monitoring)

Each phase includes:
- Timeout configuration
- Startup tasks
- Failure modes (critical vs degraded)
- Recovery procedures

### 4. Health Checks

**Four service-specific health checks**:
1. PostgreSQL: `psql -c 'SELECT 1'` (30s interval, 5s timeout)
2. Redis: `redis-cli ping` (30s interval, 5s timeout)
3. Meilisearch: `curl /health` (30s interval, 5s timeout)
4. Prismatic: `curl /api/v1/health` (30s interval, 5s timeout)

Each includes:
- Check command
- Expected response
- Restart threshold
- Metrics to collect

### 5. Logging & Journal Integration

**Systemd journal configuration**:
- StandardOutput=journal, StandardError=journal
- SyslogIdentifier per service
- Persistent storage in /var/log/journal/
- Journal retention: 500M or 30 days

**Log aggregation examples**:
- Filebeat for ELK Stack
- rsyslog for legacy systems
- Datadog/New Relic integration

### 6. Restart Policies

**Four service-specific restart strategies**:

| Service | Policy | RestartSec | StartLimitBurst | Rationale |
|---------|--------|-----------|-----------------|-----------|
| PostgreSQL | on-failure | 5s | 3 in 60s | Critical; manual intervention after 3 failures |
| Redis | on-failure | 5s | 3 in 60s | Transient; auto-restart usually sufficient |
| Meilisearch | on-failure | 5s | 3 in 60s | Recoverable; can rebuild index |
| Prismatic | on-failure | 5s | 3 in 60s | Independent; restarts while deps available |

Each includes recovery steps for common failures.

### 7. Resource Limits

**Memory Management**:
- PostgreSQL: 4G (500M baseline + 3.5G working set)
- Redis: 2G (100M baseline + 1.9G cache)
- Meilisearch: 2G (200M baseline + 1.8G index cache)
- Prismatic: 2G (300M baseline + 1.7G workload)

**CPU Quotas**:
- PostgreSQL: 400% (4 cores) for parallel queries
- Redis: 200% (2 cores, single-threaded)
- Meilisearch: 200% (2 cores) for parallel indexing
- Prismatic: 200% (2 cores, adjustable up)

**File Descriptors**: 65535 per service  
**Process Limits**: 8192-32768 depending on service

### 8. Security Hardening

**Defense-in-depth approach** with 10 layers:

1. **Process Isolation**: Non-root users per service
2. **Filesystem Protection**: ProtectSystem=strict, ProtectHome=yes
3. **Capability Restrictions**: NoNewPrivileges=yes
4. **Syscall Filtering**: RestrictAddressFamilies
5. **Resource Limits**: Memory, CPU, file descriptors
6. **Audit Logging**: Monitor config changes
7. **Secret Management**: /etc/*/ENV files with chmod 600
8. **Network Hardening**: Localhost-only binding
9. **AppArmor/SELinux**: Integration instructions provided
10. **Compliance Checklists**: OWASP Top 10, CIS Benchmark

### 9. Installation Checklist

**7-Step Installation Process**:

1. Create system users (postgres, redis, meilisearch, prismatic)
2. Create directories (/var/lib/*, /var/run/*, /etc/*)
3. Deploy binaries (/usr/local/bin/*, /usr/local/pgsql/*)
4. Configure services (postgresql.conf, redis.conf, meilisearch.env)
5. Install systemd units (/etc/systemd/system/*)
6. Enable and start services (systemctl enable/start)
7. Verify health (psql, redis-cli, curl /health)

**Post-Installation**:
- Firewall rules (UFW, iptables)
- Backup strategy (pgbackrest, Redis snapshots)
- Monitoring integration (Prometheus, Datadog)

### 10. Troubleshooting Guide

**Organized by service**:
- PostgreSQL (won't start, connection refused)
- Redis (won't start, memory exceeded)
- Meilisearch (won't start, search unavailable)
- Prismatic (startup timeout, dependencies not ready)

Each issue includes:
- Symptoms and diagnosis commands
- Root causes
- Step-by-step solutions

---

## Usage Scenarios

### Scenario 1: Fresh Deployment

**Path**: Read SYSTEMD_COMPREHENSIVE_STRATEGY.md → Follow Installation Checklist (Step 1-7)

**Output**: Running PostgreSQL + Redis + Meilisearch + Prismatic

**Time**: ~30 minutes

### Scenario 2: Understanding Dependencies

**Path**: Jump to "Service Dependencies" section in either markdown or JSON

**Output**: Clear understanding of startup sequence and failure modes

**Time**: ~5 minutes

### Scenario 3: Troubleshooting Production Issue

**Path**: Find service in Troubleshooting Guide → Follow diagnostic commands

**Output**: Root cause identified and resolution steps provided

**Time**: ~10-15 minutes

### Scenario 4: CI/CD Automation

**Path**: Parse SYSTEMD_SERVICE_CONFIGURATION_STRATEGY.json

**Output**: Programmatic access to configuration for validation, testing

**Time**: Integration-dependent

### Scenario 5: Security Audit

**Path**: Read "Security Hardening" section in SYSTEMD_COMPREHENSIVE_STRATEGY.md

**Output**: Complete understanding of defense-in-depth approach

**Time**: ~15 minutes

### Scenario 6: Operational Management

**Path**: Reference NATIVE_DATASTORE_STACK.md for current environment

**Output**: Quick commands for start/stop/status/logs

**Time**: ~2 minutes lookup time

---

## Key Metrics

### Resource Allocation

**Total System Requirements**:
- Memory: 10GB (4G PostgreSQL + 2G Redis + 2G Meilisearch + 2G Prismatic)
- CPU: 1000% = 10 cores (400% PostgreSQL + 200% Redis + 200% Meilisearch + 200% Prismatic)
- Disk: 16GB+ (PGDATA + Redis snapshots + Meilisearch index)
- Network: 127.0.0.1 loopback (all services internal)

### Performance Targets

**Startup Times**:
- PostgreSQL: 10-30s (normal), up to 300s (recovery)
- Redis: 5-10s
- Meilisearch: 5-15s
- Prismatic: 20-40s
- **Total**: ~1-2 minutes (first boot with recovery)

**Health Check Intervals**:
- All services: 30s interval, 5s timeout
- Restart threshold: 3 failures within 60s

**Failover Behavior**:
- PostgreSQL failure: Critical, 60s to manual intervention
- Redis failure: Degraded, auto-restart in 5s
- Meilisearch failure: Degraded, auto-restart in 5s

---

## File Locations

### Systemd Units (Install Here)

```
/etc/systemd/system/
├── postgresql.service
├── redis.service
├── meilisearch.service
├── prismatic.service (existing)
├── prismatic-foundation.target
└── prismatic-core.target
```

### Configuration Files

```
/etc/postgresql/        # PostgreSQL config directory
/etc/redis/.env         # Redis secrets (chmod 600)
/etc/meilisearch/.env   # Meilisearch secrets (chmod 600)
/etc/prismatic/         # Prismatic config (existing)
```

### Data Directories

```
/var/lib/pgsql/16/data/         # PostgreSQL data
/var/lib/redis/                 # Redis snapshots
/var/lib/meilisearch/           # Meilisearch index
/var/lib/prismatic/             # Prismatic state (if any)
```

### Log Directories

```
/var/log/journal/               # Systemd journal (persistent)
/var/log/postgresql/            # PostgreSQL logs (if configured)
/var/log/redis/                 # Redis logs (if configured)
/var/log/meilisearch/           # Meilisearch logs (if configured)
/var/log/prismatic/             # Prismatic logs (existing)
```

---

## Integration Points

### With Existing Prismatic Infrastructure

This strategy **extends** the existing Prismatic systemd suite:
- Existing: `prismatic.service`, `prismatic.socket`, `prismatic-health-check.timer`
- New: `postgresql.service`, `redis.service`, `meilisearch.service`
- New: `prismatic-foundation.target`, `prismatic-core.target`

### With Monitoring Tools

- **Prometheus**: Scrape health endpoints (HTTP :4000, :7700, :6379)
- **Datadog**: Ship journalctl logs via agent
- **ELK Stack**: Filebeat ingests journal via systemd integration
- **New Relic**: APM integration with Erlang/OTP

### With Orchestration

- **systemd native**: Use `systemctl` commands directly
- **Ansible**: Parse JSON, generate systemd units
- **Docker Compose**: Map services to containers (optional)
- **Kubernetes**: Use StatefulSets for datastore persistence

---

## Version Information

| Component | Version | Source |
|-----------|---------|--------|
| Strategy | 2.0.0 | This document (2026-05-30) |
| PostgreSQL | 16.14 | Current deployment (NATIVE_DATASTORE_STACK.md) |
| Redis | 8.8.0 | Current deployment |
| Meilisearch | 1.27.0 | Current deployment |
| Prismatic | 0.6.0+ | Existing suite |
| systemd | 230+ | Ubuntu 20.04+ minimum |
| Erlang/OTP | 24.0+ | Included in Prismatic release |

---

## Support & References

### Official Documentation

- **systemd**: https://www.freedesktop.org/software/systemd/man/
- **PostgreSQL**: https://www.postgresql.org/docs/16/
- **Redis**: https://redis.io/documentation/
- **Meilisearch**: https://docs.meilisearch.com/
- **Prismatic**: https://github.com/korczis/prismatic-platform

### Internal Documentation

- [Prismatic Core Platform Module](./../.claude/modules/core/core-platform.md)
- [Infrastructure Module](./../.claude/modules/domains/infrastructure/infrastructure.md)
- [CLAUDE.md](../../CLAUDE.md) - Platform governance and doctrine

---

## Next Steps

1. **Review**: Read [SYSTEMD_COMPREHENSIVE_STRATEGY.md](SYSTEMD_COMPREHENSIVE_STRATEGY.md)
2. **Validate**: Check [SYSTEMD_SERVICE_CONFIGURATION_STRATEGY.json](SYSTEMD_SERVICE_CONFIGURATION_STRATEGY.json)
3. **Deploy**: Follow Installation Checklist (7 steps)
4. **Monitor**: Set up health checks (30s interval)
5. **Harden**: Apply security settings from Security Hardening section
6. **Troubleshoot**: Use Troubleshooting Guide if issues arise

---

**Created by**: Tomáš Korcak (korczis@gmail.com)  
**License**: Same as Prismatic Platform (GHL)  
**Last Updated**: 2026-05-30
