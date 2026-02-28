# CLAUDE.md - Prismatic Perimeter Web

## Overview

`prismatic_perimeter_web` provides the web interface for External Attack Surface Management (EASM) capabilities for the Prismatic Platform. It enables continuous discovery, monitoring, and risk assessment of external-facing assets.

**Status**: MVP Implementation (M46 Milestone)
**Created**: 2025-12-27
**Milestone**: M46 - MVP Prismatic Perimeter (Competitive Baseline)
**Due**: 2026-01-31

## Purpose

External Attack Surface Management for competitive parity with BitSight, Black Kite, and SecurityScorecard:

- **Asset Discovery** - Domains, IPs, certificates, cloud resources
- **Threat Surface Analysis** - Exposed services, vulnerabilities, misconfigurations
- **Threat Intelligence Integration** - IOCs, malware, dark web monitoring
- **Risk Scoring Engine** - Evidence-based scoring with explainable chains
- **Compliance Framework** - NIS2 Directive, Czech ZKB 264/2025 Sb.
- **Security Ratings** - A-F grades with industry benchmarking

## Architecture

### Supervision Tree

The application implements a hierarchical fault-tolerant supervision tree with domain isolation:

```
PrismaticPerimeterWeb.Application
└── PrismaticPerimeterWeb.Supervisor (:rest_for_one)
    ├── PrismaticPerimeterWeb.Telemetry
    ├── Registry (TenantRegistry)
    │
    ├── PrismaticPerimeterWeb.Core.Supervisor (:rest_for_one)
    │   ├── AttackSurface.MonitorSupervisor (DynamicSupervisor)
    │   ├── Exposure.Analyzer
    │   └── CVE.Inference
    │
    ├── PrismaticPerimeterWeb.Intelligence.Supervisor (:one_for_one)
    │   ├── ThreatIntelligence.Aggregator
    │   └── Breach.Detector
    │
    ├── PrismaticPerimeterWeb.Risk.Supervisor (:one_for_one)
    │   ├── Risk.UnifiedScorer
    │   └── Compliance.Assessor
    │
    └── PrismaticPerimeterWeb.Operations.Supervisor (:one_for_one)
        ├── Remediation.Recommender
        └── Audit.Exporter
```

### Fault Isolation Domains

| Domain | Strategy | Services | Rationale |
|--------|----------|----------|-----------|
| Core | `:rest_for_one` | Monitors, Exposure, CVE | Data flows downstream |
| Intelligence | `:one_for_one` | Threat Intel, Breach | Independent sources |
| Risk | `:one_for_one` | Risk Scorer, Compliance | Independent calculators |
| Operations | `:one_for_one` | Remediation, Audit | Independent outputs |

### Restart Configuration

- **Main Supervisor**: 5 restarts per 60 seconds
- **Domain Supervisors**: 5 restarts per 60 seconds each
- **DynamicSupervisor (Monitors)**: 10 restarts per 60 seconds

### Directory Structure

```
lib/prismatic_perimeter_web/
├── application.ex           # OTP Application entry point
├── supervisor.ex            # Main hierarchical supervisor
├── telemetry.ex             # Event emission
├── core/
│   └── supervisor.ex        # Core domain supervisor
├── intelligence/
│   └── supervisor.ex        # Intelligence domain supervisor
├── risk/
│   └── supervisor.ex        # Risk domain supervisor
├── operations/
│   └── supervisor.ex        # Operations domain supervisor
├── attack_surface/
│   ├── monitor.ex           # Continuous monitoring GenServer
│   └── change_detector.ex   # Asset change detection
├── threat_intelligence/
│   └── aggregator.ex        # Multi-source TI aggregation
├── risk/
│   └── unified_scorer.ex    # Evidence-based risk scoring
├── compliance/
│   └── assessor.ex          # NIS2/ZKB compliance assessment
├── exposure/
│   └── analyzer.ex          # SSL/TLS and header analysis
├── cve/
│   └── inference.ex         # Passive CVE detection
├── breach/
│   └── detector.ex          # GDPR-compliant breach detection
├── remediation/
│   └── recommender.ex       # Deterministic remediation guidance
├── audit/
│   └── exporter.ex          # Audit trail and export
├── reporting/
│   └── security_rating.ex   # A-F security ratings
└── tenant/
    └── context.ex           # Multi-tenant isolation
```

## Health Monitoring API

The supervision tree provides comprehensive health monitoring:

```elixir
# Comprehensive health check
{:ok, health} = PrismaticPerimeterWeb.Application.health_check()
# => %{
#   status: :healthy,
#   supervisors: %{
#     core: %{status: :healthy, children: [...]},
#     intelligence: %{status: :healthy, children: [...]},
#     risk: %{status: :healthy, children: [...]},
#     operations: %{status: :healthy, children: [...]}
#   },
#   metrics: %{
#     total_processes: 12,
#     memory_usage_bytes: 1048576,
#     uptime_seconds: 3600
#   },
#   timestamp: ~U[2025-01-28 17:26:00Z]
# }

# Quick health check (legacy format)
{:ok, health} = PrismaticPerimeterWeb.Application.quick_health_check()

# Domain-specific health
{:ok, core_status} = PrismaticPerimeterWeb.Application.domain_status(:core)

# Restart a domain (use with caution)
:ok = PrismaticPerimeterWeb.Application.restart_domain(:operations)

# List active monitors
monitors = PrismaticPerimeterWeb.Application.list_monitors()

# Process counts
%{monitors: 5, total_registry: 12} = PrismaticPerimeterWeb.Application.process_counts()
```

## Quick Start

### Asset Discovery

```elixir
# Discover attack surface
{:ok, surface} = PrismaticPerimeterWeb.discover("example.com")

# Deep discovery
{:ok, surface} = PrismaticPerimeterWeb.discover("example.com", depth: :deep)
```

### Continuous Monitoring

```elixir
# Start monitoring
{:ok, monitor_id} = PrismaticPerimeterWeb.start_monitoring("example.com",
  check_interval: 60,
  alert_threshold: :medium,
  webhook_url: "https://example.com/webhooks"
)

# Get current surface
{:ok, surface} = PrismaticPerimeterWeb.get_attack_surface("example.com")

# Stop monitoring
:ok = PrismaticPerimeterWeb.stop_monitoring(monitor_id)
```

### Security Rating

```elixir
# Get security rating
{:ok, rating} = PrismaticPerimeterWeb.security_rating("example.com")
# => %{grade: :B, score: 780, industry_percentile: 72}
```

### Risk Assessment

```elixir
# Unified risk assessment
{:ok, risk} = PrismaticPerimeterWeb.assess_risk("example.com")
# => %{score: 0.35, level: :medium, trend: :improving}
```

### Compliance Assessment

```elixir
# NIS2 and ZKB compliance
{:ok, assessment} = PrismaticPerimeterWeb.assess_compliance("example.com", [:nis2, :zkb_264_2025])

# Single framework
{:ok, nis2} = PrismaticPerimeterWeb.nis2_compliance("example.com")
{:ok, zkb} = PrismaticPerimeterWeb.zkb_compliance("example.com")
```

### Threat Intelligence

```elixir
# Query threat intelligence
{:ok, intel} = PrismaticPerimeterWeb.threat_intelligence("example.com")
# => %{iocs: [...], threat_actors: [...], vulnerabilities: [...]}
```

## Security Rating Scale

| Grade | Score | Risk Level | Description |
|-------|-------|------------|-------------|
| A | 850-900 | Minimal | Excellent security posture |
| B | 750-849 | Low | Good security with minor gaps |
| C | 600-749 | Medium | Adequate, improvements needed |
| D | 450-599 | High | Significant concerns |
| F | 300-449 | Critical | Serious security failures |

## Rating Categories

| Category | Weight | Sources |
|----------|--------|---------|
| Network Security | 20% | Exposed services, ports |
| Application Security | 20% | Web vulnerabilities |
| Patching Cadence | 15% | CVE remediation |
| DNS/Email Security | 10% | SPF, DKIM, DMARC |
| IP Reputation | 15% | Blocklists, TI feeds |
| SSL/TLS | 10% | Certificate health |
| Endpoint Security | 10% | Client-side indicators |

## Compliance Frameworks

### NIS2 Directive (EU 2022/2555)

- Risk Management (Article 21)
- Incident Handling (Article 21)
- Business Continuity (Article 21)
- Supply Chain Security (Article 21)
- Incident Reporting (Article 23)

### ZKB 264/2025 Sb. (Czech Cybersecurity Act)

Czech transposition of NIS2:
- Asset Management (Section 7)
- Risk Management (Section 8)
- Supply Chain Security (Section 9)
- Business Continuity (Section 10)
- Incident Reporting (Section 11)
- Vulnerability Management (Section 16)
- NUKIB Compliance (Section 17)

## Threat Intelligence Sources

Via `prismatic_osint_sources` (84 adapters):
- VirusTotal, Shodan, AlienVault OTX
- ThreatFox, URLhaus, Pulsedive
- GreyNoise, AbuseIPDB
- And 76 more...

## Integration Points

| Dependency | Purpose |
|------------|---------|
| `prismatic_perimeter_core` | Workspace, Evidence, Audit |
| `prismatic_compliance` | NIS2/ZKB frameworks |
| `prismatic_osint_sources` | 120 OSINT adapters |
| `prismatic_osint_network` | Network discovery |
| `prismatic_cer` | Risk calculation patterns |

## Testing

```bash
cd apps/prismatic_perimeter_web
mix test
mix test --cover
```

### Test Categories

- `test/unit/` - Unit tests
- `test/integration/` - Integration tests
- `test/e2e/` - End-to-end tests
- `test/property/` - Property-based tests

## Configuration

```elixir
config :prismatic_perimeter_web,
  # Monitoring defaults
  default_check_interval: 60,
  default_alert_threshold: :medium,

  # Discovery settings
  discovery_timeout: 60_000,
  max_concurrent_discoveries: 10,

  # Threat intelligence
  ti_feed_refresh_interval: 3600,
  ti_ioc_cache_ttl: 1800,

  # Compliance
  default_frameworks: [:nis2, :zkb_264_2025]
```

## Competitive Advantages

| Feature | BitSight | Black Kite | SecurityScorecard | Prismatic |
|---------|----------|------------|-------------------|-----------|
| Security Ratings | Yes | Yes | Yes | Yes |
| Attack Surface | Yes | Yes | Yes | Yes |
| NIS2 Native | No | No | No | **YES** |
| Czech ZKB | No | No | No | **YES** |
| 120+ OSINT Sources | No | No | No | **YES** |
| On-premise | No | No | No | **POSSIBLE** |

## Related Documentation

- [Main Project](../../CLAUDE.md)
- [Perimeter Core](../prismatic_perimeter_core/CLAUDE.md)
- [Compliance](../prismatic_compliance/CLAUDE.md)
- [OSINT Sources](../prismatic_osint_sources/CLAUDE.md)
- [OSINT Network](../prismatic_osint_network/CLAUDE.md)

---

**Built for external attack surface management. Production ready.**

*M46 MVP - Prismatic Perimeter*
*Last Updated: 2025-01-28*
*Supervision Tree: TIER 1B Architecture (Issue #1300)*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
