# Aplikace Prismatic Perimeter — Správa externího útočného povrchu (Prismatic Perimeter - External Attack Surface Management)

## 🇨🇿 Manažerské shrnutí

Prismatic Perimeter zajišťuje správu externího útočného povrchu (External Attack Surface Management, EASM) pro celou platformu. Umožňuje kontinuální objevování, monitoring a hodnocení rizik externě dostupných aktiv — domén, IP adres, certifikátů, cloudových zdrojů, exponovaných služeb a chybných konfigurací. Cílem je dosáhnout konkurenční parity s nástroji jako BitSight, Black Kite či SecurityScorecard, a navíc přidat to, co tito hráči nenabízejí: nativně zabudovanou českou a evropskou regulatorní vrstvu.

Architektura stojí na hierarchickém OTP supervision stromu se čtyřmi izolovanými doménami (Core, Intelligence, Risk, Operations) — každá s vlastní strategií restartu pro maximální fault tolerance. Funkční bloky pokrývají: pasivní CVE inferenci, korelační engine threat intelligence (napříč 84+ adaptéry přes `prismatic_osint_sources`), evidence-based scoring s vysvětlitelnými řetězci důkazů, A–F bezpečnostní hodnocení s benchmarky vůči odvětví, kryptografické podepisování auditních reportů a generování PDF výstupů.

Klíčový rozdíl: aplikace nativně rozumí směrnici NIS2 (EU 2022/2555) i českému zákonu **ZKB 264/2025 Sb.** (sekce 7–11, 16–17 včetně NÚKIB compliance) a poskytuje compliance assessment ihned po nasazení, bez nutnosti externí konzultantské vrstvy. Multi-tenant izolace, kontinuální monitoring s konfigurovatelnými webhooky a integrace s 120+ OSINT zdroji dělají z Perimeteru produkčně připravený nástroj pro defenzivní bezpečnostní operace v evropském regulatorním kontextu.

## Original English content

# Prismatic Perimeter - External Attack Surface Management
## Abstract

External Attack Surface Management (EASM) capabilities for continuous discovery, monitoring, and risk assessment of external-facing assets.



[![Status](https://img.shields.io/badge/status-MVP-yellow.svg)]()
[![Version](https://img.shields.io/badge/version-1.0.0-blue.svg)]()
[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)

## Navigation

| Link | Description |
|------|-------------|
| [Apps Overview](../README.md) | All applications |
| [Platform Root](../../README.md) | Main documentation |
| [CLAUDE.md](./CLAUDE.md) | Architecture & development guide |
| [AGENTS.md](./AGENTS.md) | Agent deployment patterns |
| [AIAD Standard](../../.aiad/README.md) | AI-Assisted Development |

---

## Overview

**Prismatic Perimeter** provides External Attack Surface Management (EASM) capabilities for the Prismatic Platform. It enables continuous discovery, monitoring, and risk assessment of external-facing assets.

**Milestone**: M46 - MVP Prismatic Perimeter (Competitive Baseline)

## Key Features

| Feature | Description | Status |
|---------|-------------|--------|
| Asset Discovery | Domains, IPs, certificates, cloud resources | ✅ Implemented |
| Threat Surface Analysis | Exposed services, vulnerabilities, misconfigurations | ✅ Implemented |
| Threat Intelligence | IOCs, malware, dark web monitoring | ✅ Implemented |
| Risk Scoring | Evidence-based scoring with explainable chains | ✅ Implemented |
| Compliance Framework | NIS2 Directive, Czech ZKB 264/2025 Sb. | ✅ Implemented |
| Security Ratings | A-F grades with industry benchmarking | ✅ Implemented |

## Architecture

```elixir
lib/prismatic_perimeter/
├── application.ex           # OTP Application
├── telemetry.ex            # Event emission
├── attack_surface/
│   ├── monitor.ex          # Continuous monitoring GenServer
│   ├── monitor_behaviour.ex # Behaviour specification
│   └── change_detector.ex  # Asset change detection
├── breach/
│   └── detector.ex         # Breach detection
├── compliance/
│   └── assessor.ex         # NIS2/ZKB compliance assessment
├── core/
│   └── trust_boundaries.ex # Trust boundary management
├── cve/
│   └── inference.ex        # CVE inference engine
├── exposure/
│   └── analyzer.ex         # Exposure analysis
├── monitoring/
│   └── continuous_monitor.ex # Continuous monitoring
├── remediation/
│   └── recommender.ex      # Remediation recommendations
├── reporting/
│   ├── audit_signer.ex     # Cryptographic audit signing
│   ├── compliance_matrix.ex # Compliance matrix generation
│   ├── pdf_generator.ex    # PDF report generation
│   ├── report_generator.ex # Report generation
│   └── security_rating.ex  # A-F security ratings
├── risk/
│   ├── evidence_graph.ex   # Evidence graph analysis
│   └── unified_scorer.ex   # Evidence-based risk scoring
└── threat_intelligence/
    ├── aggregator.ex       # Multi-source TI aggregation
    ├── aggregator_behaviour.ex # Behaviour specification
    └── correlation_engine.ex # Threat correlation
```text

## Quick Start

### Asset Discovery

```elixir
# Discover attack surface
{:ok, surface} = PrismaticPerimeter.discover("example.com")

# Deep discovery
{:ok, surface} = PrismaticPerimeter.discover("example.com", depth: :deep)
```text

### Continuous Monitoring

```elixir
# Start monitoring
{:ok, monitor_id} = PrismaticPerimeter.start_monitoring("example.com",
  check_interval: 60,
  alert_threshold: :medium,
  webhook_url: "https://example.com/webhooks"
)

# Get current surface
{:ok, surface} = PrismaticPerimeter.get_attack_surface("example.com")

# Stop monitoring
:ok = PrismaticPerimeter.stop_monitoring(monitor_id)
```text

### Security Rating

```elixir
# Get security rating
{:ok, rating} = PrismaticPerimeter.security_rating("example.com")
# => %{grade: :B, score: 780, industry_percentile: 72}
```text

### Risk Assessment

```elixir
# Unified risk assessment
{:ok, risk} = PrismaticPerimeter.assess_risk("example.com")
# => %{score: 0.35, level: :medium, trend: :improving}
```text

### Compliance Assessment

```elixir
# NIS2 and ZKB compliance
{:ok, assessment} = PrismaticPerimeter.assess_compliance("example.com", [:nis2, :zkb_264_2025])

# Single framework
{:ok, nis2} = PrismaticPerimeter.nis2_compliance("example.com")
{:ok, zkb} = PrismaticPerimeter.zkb_compliance("example.com")
```text

## Competitive Positioning

| Competitor | Our Advantage |
|------------|---------------|
| BitSight | Native Czech legal integration |
| Black Kite | NIS2/ZKB 264/2025 built-in compliance |
| SecurityScorecard | Evidence-based explainable scoring |

## Dependencies

| Dependency | Purpose |
|------------|---------|
| prismatic_storage_core | Core trait system |
| prismatic_osint_core | OSINT data sources |
| ex_crypto | Cryptographic operations |
| pdf_generator | PDF report generation |


---

## 5. Platform Integration

This application is deeply integrated into the Prismatic Platform ecosystem:

- **[Glossary (docs/PLATFORM_GLOSSARY.md)]**: Technical terminology used in this application is defined in the centralized platform glossary.
- **[Prismatic Academy (/academy)]**: Interactive learning paths and tutorials for this component are available in the Academy.
- **[Prismatic Labs (/labs)]**: Experimental configurations and stress-testing scenarios for this application can be launched in the Labs.
- **[Prismatic IDE (/ide)]**: Open this application's source code in the integrated development environment for live modification.

## Testing

```bash
# Run all tests
mix test

# Run with coverage
mix test --cover

# Run specific test file
mix test test/unit/mvp_modules_test.exs

# Run property tests
mix test test/property/
```

## AIAD Integration

### Related Agents

| Agent | Domain | Purpose |
|-------|--------|---------|
| [perimeter-security-commander](../../.aiad/agents/perimeter-security-commander.agent.md) | Security | Attack surface management |
| [risk-intelligence-commander](../../.aiad/agents/risk-intelligence-commander.agent.md) | Analysis | Risk assessment |
| [compliance-assessor](../../.aiad/agents/compliance-assessor.agent.md) | Compliance | Regulatory compliance |

### Related Commands

| Command | Purpose |
|---------|---------|
| `/cer-screen` | CER employee screening |
| `/cer-vet` | CER supplier vetting |
| `/cer-report` | CER compliance report |

### Doctrine Compliance

- **NO MERCY, NO DOUBTS** - Universal execution doctrine enforced
- **Quality Gates** - 100/100 quality score maintained
- **Evidence-Based** - All findings backed by evidence chains

## Documentation

| Resource | Path |
|----------|------|
| Technical Reference | [CLAUDE.md](./CLAUDE.md) |
| Agent Guide | [AGENTS.md](./AGENTS.md) |
| API Documentation | [docs/API_DOCUMENTATION.md](./docs/API_DOCUMENTATION.md) |
| API Examples | [docs/API_EXAMPLES.md](./docs/API_EXAMPLES.md) |
| Architecture | [docs/ARCHITECTURE.md](./docs/ARCHITECTURE.md) |
| Enterprise Auth | [ENTERPRISE_AUTH_QUICKSTART.md](./ENTERPRISE_AUTH_QUICKSTART.md) |

## License

Copyright (c) 2024 Prismatic Platform

---

| Navigation | Link |
|------------|------|
| Platform Documentation | [../../CLAUDE.md](../../CLAUDE.md) |
| Agent Registry | [../../.claude/AGENT_REGISTRY.md](../../.claude/AGENT_REGISTRY.md) |
| Command Registry | [../../.claude/COMMAND_REGISTRY.md](../../.claude/COMMAND_REGISTRY.md) |
| AIAD Standard | [../../.aiad/README.md](../../.aiad/README.md) |

---

**Built with Elixir/OTP** | **Powered by Phoenix** | **Designed for Security**

---
---
---
---
---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

## Source Layout

Auto-scaffolded navigation to source folders:

- [`lib/`](./lib/README.md) — see for module/test layout
- [`test/`](./test/README.md) — see for module/test layout

## Supplementary Trees

- [`bench/`](./bench/README.md)
- [`config/`](./config/README.md)

## Related Applications

### Direct Dependencies

Apps this one builds on:

- [`prismatic_compliance`](../prismatic_compliance/README.md)
- [`prismatic_core`](../prismatic_core/README.md)
- [`prismatic_osint_network`](../prismatic_osint_network/README.md)
- [`prismatic_osint_sources`](../prismatic_osint_sources/README.md)
- [`prismatic_perimeter_core`](../prismatic_perimeter_core/README.md)
- [`prismatic_storage_core`](../prismatic_storage_core/README.md)

### Used By

Apps that depend on this one:

- [`prismatic_web`](../prismatic_web/README.md)

### Sibling Apps — Perimeter / EASM

- [`prismatic_perimeter_core`](../prismatic_perimeter_core/README.md)
- `prismatic_perimeter` _(this app)_
- [`prismatic_perimeter_web`](../prismatic_perimeter_web/README.md)


## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `IsolationStatus`
- `PerimeterWeb.ComplianceController`
- `PerimeterWeb.DiscoveryController`
- `PerimeterWeb.DocsController`
- `PerimeterWeb.Endpoint`
- `PerimeterWeb.ErrorJSON`
- `PerimeterWeb.HealthController`
- `PerimeterWeb.MonitoringController`
- `PerimeterWeb.OpenAPIController`
- `PerimeterWeb.RiskController`
- `PerimeterWeb.Router`
- `PerimeterWeb.TenantController`
- `PerimeterWeb.ThreatIntelligenceController`
- `PrismaticPerimeter`
- `PrismaticPerimeter.Application`
- `PrismaticPerimeter.AttackSurface.CTLogClient`
- `PrismaticPerimeter.AttackSurface.CertificateAnalyzer`
- `PrismaticPerimeter.AttackSurface.CertificateDiscovery`
- `PrismaticPerimeter.AttackSurface.ChangeDetector`
- `PrismaticPerimeter.AttackSurface.Monitor`
- `PrismaticPerimeter.AttackSurface.MonitorBehaviour`
- `PrismaticPerimeter.AttackSurface.RealScanner`
- `PrismaticPerimeter.Audit.Exporter`
- `PrismaticPerimeter.Breach.Detector`
- `PrismaticPerimeter.CVE.Inference`
- `PrismaticPerimeter.Compliance.Assessor`
- `PrismaticPerimeter.Compliance.AutomatedReporter`
- `PrismaticPerimeter.Compliance.Framework`
- `PrismaticPerimeter.Core.PrivilegeEscalationDetector`
- `PrismaticPerimeter.Core.Supervisor`
- `PrismaticPerimeter.Core.TrustBoundaries`
- `PrismaticPerimeter.Dashboard.ExecutiveDashboard`
- `PrismaticPerimeter.Dashboard.MVPDashboard`
- `PrismaticPerimeter.DashboardAPI`
- `PrismaticPerimeter.Discovery.AssetDiscovery`
- `PrismaticPerimeter.Discovery.DNSDiscovery`
- `PrismaticPerimeter.Discovery.NetworkPipeline`
- `PrismaticPerimeter.Discovery.ServiceFingerprinter`
- `PrismaticPerimeter.Evidence.ChainOfCustody`
- `PrismaticPerimeter.Evidence.Manager`
- `PrismaticPerimeter.Evidence.Types`
- `PrismaticPerimeter.Exposure.Analyzer`
- `PrismaticPerimeter.Integrations.ThreatIntelligenceHub`
- `PrismaticPerimeter.Intelligence.Supervisor`
- `PrismaticPerimeter.MVP.ReadinessValidator`
- `PrismaticPerimeter.Monitoring.ContinuousMonitor`
- `PrismaticPerimeter.Monitoring.HealthCheck`
- `PrismaticPerimeter.Monitoring.MetricsCollector`
- `PrismaticPerimeter.Operations.Supervisor`
- `PrismaticPerimeter.Performance.Optimizer`
- `PrismaticPerimeter.Remediation.Recommender`
- `PrismaticPerimeter.Reporting.AuditSigner`
- `PrismaticPerimeter.Reporting.ComplianceMatrix`
- `PrismaticPerimeter.Reporting.EvidencePackager`
- `PrismaticPerimeter.Reporting.PDFGenerator`
- `PrismaticPerimeter.Reporting.ReportGenerator`
- `PrismaticPerimeter.Reporting.SecurityRating`
- `PrismaticPerimeter.Risk.EvidenceChain`
- `PrismaticPerimeter.Risk.EvidenceGraph`
- `PrismaticPerimeter.Risk.ScoringEngine`
- `PrismaticPerimeter.Risk.Supervisor`
- `PrismaticPerimeter.Risk.UnifiedScorer`
- `PrismaticPerimeter.Sandbox`
- `PrismaticPerimeter.Sandbox.AuditLogger`
- `PrismaticPerimeter.Sandbox.MonitorIntegration`
- `PrismaticPerimeter.Sandbox.NetworkIsolation`
- `PrismaticPerimeter.Sandbox.ResourceMonitor`
- `PrismaticPerimeter.Sandbox.Supervisor`
- `PrismaticPerimeter.Security.AuditExportSecurity`
- `PrismaticPerimeter.Security.Authentication`
- `PrismaticPerimeter.Security.BreachSecurityHardening`
- `PrismaticPerimeter.Security.ComplianceAccessControl`
- `PrismaticPerimeter.Security.InputValidator`
- `PrismaticPerimeter.Security.RateLimiter`
- `PrismaticPerimeter.Security.Token`
- `PrismaticPerimeter.Supervisor`
- `PrismaticPerimeter.Telemetry`
- `PrismaticPerimeter.ThreatIntelligence.Aggregator`
- `PrismaticPerimeter.ThreatIntelligence.AggregatorBehaviour`
- `PrismaticPerimeter.ThreatIntelligence.CorrelationEngine`
- `SandboxViolationError`
<!-- /RDME:MODULE-INDEX -->
