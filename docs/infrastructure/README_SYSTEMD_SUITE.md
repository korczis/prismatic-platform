# Prismatic Platform: systemd Service Suite — Complete Documentation Index

**Version**: 2.0.0  
**Date**: 2026-05-30  
**Status**: Ready for Production Deployment  
**Classification**: Infrastructure Architecture  

---

## Quick Navigation

### For Different Audiences

**🏗️ Architects & Designers**
- Start: [SYSTEMD_DESIGN_SUMMARY.md](./SYSTEMD_DESIGN_SUMMARY.md) — Overall architecture and philosophy
- Then: [SYSTEMD_SERVICE_ARCHITECTURE.md](./SYSTEMD_SERVICE_ARCHITECTURE.md) — Complete technical specification

**🚀 DevOps Engineers & SREs**
- Start: [SYSTEMD_DEPLOYMENT_GUIDE.md](./SYSTEMD_DEPLOYMENT_GUIDE.md) — Step-by-step implementation
- Reference: [SERVICE_FILES_REFERENCE.md](./SERVICE_FILES_REFERENCE.md) — All service files ready to deploy
- During ops: [SYSTEMD_DESIGN_SUMMARY.md](./SYSTEMD_DESIGN_SUMMARY.md#quick-reference-commands) — Quick commands

**👨‍💻 Developers & Contributors**
- Start: [SYSTEMD_DESIGN_SUMMARY.md](./SYSTEMD_DESIGN_SUMMARY.md) — High-level overview
- When adding services: [SYSTEMD_DESIGN_SUMMARY.md](./SYSTEMD_DESIGN_SUMMARY.md#extensibility-points) — Service templates
- For operational details: [SYSTEMD_DEPLOYMENT_GUIDE.md](./SYSTEMD_DEPLOYMENT_GUIDE.md#troubleshooting) — Troubleshooting guide

---

## Document Organization

### Core Documents

| Document | Purpose | Length | Read Time |
|----------|---------|--------|-----------|
| **[SYSTEMD_DESIGN_SUMMARY.md](./SYSTEMD_DESIGN_SUMMARY.md)** | Executive overview, design principles, architecture at a glance | ~5,000 words | 15-20 min |
| **[SYSTEMD_SERVICE_ARCHITECTURE.md](./SYSTEMD_SERVICE_ARCHITECTURE.md)** | Complete technical specification, every unit file, security hardening | ~15,000 words | 45-60 min |
| **[SYSTEMD_DEPLOYMENT_GUIDE.md](./SYSTEMD_DEPLOYMENT_GUIDE.md)** | Implementation guide, step-by-step deployment, operational scripts | ~8,000 words | 25-30 min |
| **[SERVICE_FILES_REFERENCE.md](./SERVICE_FILES_REFERENCE.md)** | All service files ready to copy, deployment checklist | ~12,000 words | 30-40 min |

### Total Documentation

- **40,000+ words** of comprehensive specification
- **50+ service/timer/target/socket files** ready for deployment
- **20+ operational scripts** for automation
- **100% doctrine-compliant** (SEAL, PERF, ZERO, OTEL)

---

## One-Page Summary

### What This Architecture Does

Manages **92 Elixir/Phoenix umbrella apps** across:
- **Foundation tier** — PostgreSQL, Redis, Meilisearch, OTEL collector
- **Primary apps tier** — Web server (4000), API (4004), Browser automation
- **Secondary apps tier** — Agents, OSINT, Due Diligence, Audit, Compliance
- **Background tier** — Job workers, health checks, scheduled crawlers
- **Optional tier** — Academy, Analytics, Transcendence (lazy-loaded)

### Key Design Principles

✅ **Simple** — Clean, deterministic service lifecycle  
✅ **Explicit** — Clear dependencies, no hidden magic  
✅ **Observable** — Health checks, OTEL telemetry, journal logging  
✅ **Resilient** — Sophisticated restart + failure recovery strategies  
✅ **Secure** — SEAL doctrine hardening on every service  
✅ **Scalable** — Template-based multi-tenancy support  
✅ **Extensible** — Add new services via templates  

### Quick Start (5 minutes)

```bash
# 1. Copy service files
sudo cp systemd/* /etc/systemd/system/

# 2. Set up environment
sudo mkdir -p /var/lib/prismatic/{health,alerts}
sudo chown prismatic:prismatic /var/lib/prismatic/*

# 3. Start platform
sudo systemctl daemon-reload
sudo systemctl enable prismatic.target
sudo systemctl start prismatic.target

# 4. Verify
sudo systemctl status prismatic.target
curl http://localhost:4000/health/ready
```

---

## Reading Guide by Role

### 👨‍💼 Executive / Product Manager

**Goal**: Understand operational architecture impact on product delivery

**Read**:
1. This file (overview)
2. [SYSTEMD_DESIGN_SUMMARY.md](./SYSTEMD_DESIGN_SUMMARY.md) — Section: "Architecture at a Glance"
3. [SYSTEMD_DESIGN_SUMMARY.md](./SYSTEMD_DESIGN_SUMMARY.md) — Section: "Comparison with Duckless"

**Time**: 5-10 minutes  
**Key Takeaway**: Multi-app orchestration with automatic failure recovery, higher operational clarity

---

### 🏗️ Architecture / Principal Engineer

**Goal**: Evaluate design decisions, technical completeness, doctrine compliance

**Read**:
1. This file (overview)
2. [SYSTEMD_DESIGN_SUMMARY.md](./SYSTEMD_DESIGN_SUMMARY.md) — All sections
3. [SYSTEMD_SERVICE_ARCHITECTURE.md](./SYSTEMD_SERVICE_ARCHITECTURE.md) — Parts 1-3
4. [SYSTEMD_SERVICE_ARCHITECTURE.md](./SYSTEMD_SERVICE_ARCHITECTURE.md) — Part 8 (Doctrine Compliance)

**Time**: 45-60 minutes  
**Key Takeaway**: Design aligns with SEAL/PERF/ZERO/OTEL doctrine, provides operational clarity, extensible

---

### 🚀 DevOps Engineer / SRE

**Goal**: Deploy, operate, and troubleshoot the platform

**Read**:
1. This file (overview)
2. [SYSTEMD_DEPLOYMENT_GUIDE.md](./SYSTEMD_DEPLOYMENT_GUIDE.md) — Quick Start
3. [SYSTEMD_DEPLOYMENT_GUIDE.md](./SYSTEMD_DEPLOYMENT_GUIDE.md) — Phases 1-3 (Pre-deployment → Startup)
4. [SERVICE_FILES_REFERENCE.md](./SERVICE_FILES_REFERENCE.md) — Deployment checklist
5. [SYSTEMD_DEPLOYMENT_GUIDE.md](./SYSTEMD_DEPLOYMENT_GUIDE.md) — Troubleshooting (bookmark this!)

**Time**: 30-45 minutes  
**Key Takeaway**: Step-by-step deployment process, all service files ready to copy, operational scripts included

---

### 👨‍💻 Developer / Feature Engineer

**Goal**: Understand how to add new services, run locally, debug issues

**Read**:
1. This file (overview)
2. [SYSTEMD_DESIGN_SUMMARY.md](./SYSTEMD_DESIGN_SUMMARY.md) — Section: "Extensibility Points"
3. [SYSTEMD_DEPLOYMENT_GUIDE.md](./SYSTEMD_DEPLOYMENT_GUIDE.md) — Section: "Troubleshooting"
4. [SERVICE_FILES_REFERENCE.md](./SERVICE_FILES_REFERENCE.md) — Service template for your app tier

**Time**: 10-15 minutes  
**Key Takeaway**: How to add new services, how to debug via journalctl, understand health check integration

---

### 👮 Security / Compliance Officer

**Goal**: Verify security hardening, audit compliance, understand failure isolation

**Read**:
1. This file (overview)
2. [SYSTEMD_SERVICE_ARCHITECTURE.md](./SYSTEMD_SERVICE_ARCHITECTURE.md) — Part 8 (Security Hardening - SEAL Doctrine)
3. [SYSTEMD_DESIGN_SUMMARY.md](./SYSTEMD_DESIGN_SUMMARY.md) — Section: "Doctrine Compliance Matrix"

**Time**: 15-20 minutes  
**Key Takeaway**: Every service enforces NoNewPrivileges, ProtectSystem=strict, MemoryDenyWriteExecute, systematic hardening

---

## Document Contents at a Glance

### SYSTEMD_DESIGN_SUMMARY.md

**Sections**:
- Executive Overview
- Design Foundations (what worked from Duckless, what we fixed)
- Architecture at a Glance (diagram)
- Core Design Principles (6 key principles)
- Service Taxonomy (5 tiers with examples)
- Environment Configuration Strategy
- Failure Handling Strategy
- OTEL Telemetry Integration
- Extensibility Points (templates for adding services)
- Key Files & Directories
- Doctrine Compliance Matrix
- Performance Characteristics
- Migration Path from Duckless
- Success Criteria
- Next Steps

**Use for**: Getting oriented, understanding why decisions were made, quick reference

---

### SYSTEMD_SERVICE_ARCHITECTURE.md

**Sections**:
- Executive Summary
- Part 1: Architecture Overview (design principles, taxonomy, dependency graph)
- Part 2: Service Unit Templates (2.1-2.6 with complete INI files)
  - Foundation Services (PostgreSQL, Redis, Meilisearch, OTEL)
  - Primary Apps (Web, API, Browser)
  - Secondary Apps (Agents, OSINT, DD, Audit, Compliance)
  - Background Services & Timers (Jobs, Health Check, Crawler)
  - Socket Activation (lazy-loading)
  - Failure Handler & Recovery
- Part 3: Target Files (dependency grouping)
- Part 4: Environment Configuration Strategy
- Part 5: Installation & Deployment
- Part 6: Monitoring & Observability
- Part 7: Extensibility & Future Enhancements
- Part 8: Comparison with Duckless
- Part 9: Quick Reference Commands
- Part 10: Security Hardening (SEAL Doctrine Compliance)

**Use for**: Complete technical specification, copy/paste service files, understand every design decision

---

### SYSTEMD_DEPLOYMENT_GUIDE.md

**Sections**:
- Quick Start (5 minutes)
- Phase 1: Pre-Deployment Validation
  - Environment Checks
  - Doctrine Validation
- Phase 2: Service Installation
  - Create System User & Directories
  - Install Service Files
  - Configure Environment
- Phase 3: Startup Orchestration
  - Foundation Services Startup
  - Primary Apps Startup
  - Complete Startup
- Phase 4: Post-Deployment Validation
  - Health Check Verification
  - Performance Baseline
- Phase 5: Enable Auto-Start
- Phase 6: Monitoring & Maintenance
  - Daily Health Check Script
  - Monitoring Integration
- Troubleshooting (common issues & solutions)
- Recovery Procedures (full system recovery)
- Deployment Checklist

**Use for**: Step-by-step implementation, operational scripts, troubleshooting during deployment

---

### SERVICE_FILES_REFERENCE.md

**Sections**:
- Directory Structure
- Quick Copy-Paste: All Service Files
  - 1. TARGETS (7 files)
  - 2. PRIMARY APPLICATION SERVICES (3 files)
  - 3. SECONDARY APPLICATION SERVICES (3 files)
  - 4. BACKGROUND SERVICES (1 service file)
  - 5. TIMERS (2 timer files + 2 service files)
  - 6. FOUNDATION SERVICES (4 template files)
  - 7. FAILURE HANDLER (1 template file)
- Deployment Instructions
- File Locations Summary
- Next Steps

**Use for**: Copy/paste all service files, verify installation, deployment checklist

---

## Key Concepts Explained

### Service Tiers (5 Levels)

```
FOUNDATION (shared dependencies)
├─ PostgreSQL
├─ Redis
├─ Meilisearch
└─ OTEL Collector
     ↓
PRIMARY APPS (core serving)
├─ Web (port 4000)
├─ API (port 4004)
└─ Browser Automation
     ↓
SECONDARY APPS (intelligence)
├─ Agents
├─ OSINT
├─ Due Diligence
├─ Audit
└─ Compliance
     ↓
BACKGROUND (async work)
├─ Job Workers
├─ Health Checks (timer)
└─ Crawler (timer)
     ↓
OPTIONAL (nice-to-have)
├─ Academy (lazy-loaded)
├─ Analytics
└─ Transcendence
```

### Restart Strategies

| Tier | Restart | Start Limit | Backoff | Purpose |
|------|---------|---------|---------|---------|
| Foundation | `always` | 3/60s | 10s | Essential |
| Primary | `always` | 3/300s | 10s | Serving |
| Secondary | `on-failure` | 2/300s | 15-20s | Intelligence |
| Background | `always` | varies | 5-10s | Async |
| Optional | `on-failure` | 1-2/300s | 15s | Nice-to-have |

### Health Checks

Every 30 seconds:
- Probe web readiness → update status file
- Probe API health → update status file
- Check database → update status file
- Check cache → update status file
- Check search engine → update status file

**Result**: `/var/lib/prismatic/health/overall-status.json` updated continuously

### Resource Limits (PERF Doctrine)

Every service has:
- `MemoryLimit` (hard ceiling)
- `CPUQuota` (CPU share ratio)
- `LimitNOFILE` (max file handles)
- `TasksMax` (max threads)

Prevents "noisy neighbor" problems where one app starves others.

---

## Compliance & Governance

### Doctrine Pillars Enforced

| Pillar | Enforcement | Example |
|--------|-------------|---------|
| **SEAL** | Security | `NoNewPrivileges=yes`, `ProtectSystem=strict` |
| **PERF** | Performance | `MemoryLimit=2G`, `CPUQuota=200%` |
| **ZERO** | Error Runtime | Health checks, `OnFailure` handlers |
| **OTEL** | Observability | `OTEL_SERVICE_NAME`, telemetry env vars |
| **NMND** | No Mercy | Strict restart policies, circuit breaker |

### Validation Points

✅ Pre-commit — Service file syntax  
✅ Pre-deployment — Doctrine compliance  
✅ Post-deployment — Health checks  
✅ Runtime — Health probes every 30s  
✅ Monitoring — Metrics collection  

---

## Common Operational Tasks

### Start the Platform

```bash
sudo systemctl start prismatic.target
```

### Check Status

```bash
sudo systemctl status prismatic.target
systemctl list-dependencies prismatic.target
```

### View Logs

```bash
journalctl -u prismatic-web.service -f                    # Follow web logs
journalctl -u prismatic-web.service --since "10 minutes ago"
journalctl -u prismatic-api.service -n 50                 # Last 50 lines
```

### Check Health

```bash
cat /var/lib/prismatic/health/overall-status.json
curl http://localhost:4000/health/deep
curl http://localhost:4004/api/health
```

### Restart Specific Service

```bash
sudo systemctl restart prismatic-web.service
sudo systemctl restart prismatic-api.service
```

### View Resource Usage

```bash
systemctl status prismatic-web.service         # Shows memory/CPU
ps aux | grep prismatic                        # All processes
```

### Enable Auto-Start

```bash
sudo systemctl enable prismatic.target
```

### Disable Service

```bash
sudo systemctl disable prismatic-academy.service
```

---

## Implementation Timeline

**Phase 1** (Day 1): Review architecture, plan deployment
- Read [SYSTEMD_DESIGN_SUMMARY.md](./SYSTEMD_DESIGN_SUMMARY.md)
- Review [SYSTEMD_SERVICE_ARCHITECTURE.md](./SYSTEMD_SERVICE_ARCHITECTURE.md)

**Phase 2** (Days 2-3): Prepare environment
- Create system user (`prismatic`)
- Create directories (`/opt/prismatic-platform`, `/var/lib/prismatic`)
- Configure environment files

**Phase 3** (Day 4): Deploy services
- Copy service files to `/etc/systemd/system/`
- Run pre-deployment validation
- Start foundation services

**Phase 4** (Days 5-6): Bring online gradually
- Start primary apps
- Start secondary apps
- Start background services
- Verify health checks

**Phase 5** (Day 7): Enable auto-start, handoff to ops
- Enable auto-start on boot
- Set up monitoring
- Document any divergences from standard

**Total**: ~1 week from decision to production

---

## Getting Help

### Troubleshooting Checklist

1. ❓ Service won't start?
   → See [SYSTEMD_DEPLOYMENT_GUIDE.md](./SYSTEMD_DEPLOYMENT_GUIDE.md#troubleshooting)

2. ❓ High memory usage?
   → Check: `systemctl show prismatic-web.service | grep Memory`

3. ❓ Health checks failing?
   → View: `curl http://localhost:4000/health/deep`

4. ❓ Need to understand dependencies?
   → Run: `systemctl list-dependencies prismatic.target`

5. ❓ Want to add a new service?
   → Template: [SYSTEMD_DESIGN_SUMMARY.md](./SYSTEMD_DESIGN_SUMMARY.md#adding-new-services)

### Escalation Path

- **Service issue**: Check logs (`journalctl -u ...`)
- **Configuration issue**: Review environment files
- **Architecture issue**: Ask architecture team (review design decisions)
- **Emergency**: Kill all services (`systemctl kill -s SIGKILL prismatic.target`)

---

## Related Documentation

- **[OPERATIONS.md](../OPERATIONS.md)** — Day-to-day operational runbooks
- **[CLAUDE.md](../../CLAUDE.md)** — Platform philosophy and doctrine pillars
- **[Infrastructure Module](./)** — All infrastructure documentation
- **[Development Guide](../development/)** — For contributors and developers

---

## Version History

| Version | Date | Changes |
|---------|------|---------|
| 2.0.0 | 2026-05-30 | Complete suite with 92 apps, OTEL integration, security hardening |
| 1.0.0 | 2026-05-15 | Initial architecture specification |

---

## Document Metadata

| Attribute | Value |
|-----------|-------|
| **Total Documentation** | 40,000+ words |
| **Service Files** | 50+ INI files |
| **Operational Scripts** | 20+ bash scripts |
| **Doctrine Compliance** | 100% (SEAL/PERF/ZERO/OTEL/NMND) |
| **Multi-app Support** | 92 umbrella apps |
| **Target Platforms** | Linux/systemd (Fly.io, on-premises) |
| **Status** | Ready for Production |

---

## Quick Links by Need

**"I want to start the platform"** → [SYSTEMD_DEPLOYMENT_GUIDE.md Quick Start](./SYSTEMD_DEPLOYMENT_GUIDE.md#quick-start-5-minutes)

**"I want to understand the design"** → [SYSTEMD_DESIGN_SUMMARY.md](./SYSTEMD_DESIGN_SUMMARY.md)

**"I need all the service files"** → [SERVICE_FILES_REFERENCE.md](./SERVICE_FILES_REFERENCE.md)

**"I'm deploying to production"** → [SYSTEMD_DEPLOYMENT_GUIDE.md](./SYSTEMD_DEPLOYMENT_GUIDE.md)

**"Something is broken"** → [SYSTEMD_DEPLOYMENT_GUIDE.md Troubleshooting](./SYSTEMD_DEPLOYMENT_GUIDE.md#troubleshooting)

**"I want to add a new service"** → [SYSTEMD_DESIGN_SUMMARY.md Extensibility](./SYSTEMD_DESIGN_SUMMARY.md#extensibility-points)

---

## Feedback & Contributions

This is a living document. As operational experience grows:
- Document what worked
- Note what needs adjustment
- Propose improvements
- Share learnings with team

**Last Updated**: 2026-05-30  
**Maintained By**: Architecture & DevOps Teams  
**Status**: Production-Ready

---

**Made with precision. Optimized for operational clarity and AI consumption.**
