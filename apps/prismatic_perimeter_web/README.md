# Prismatic Perimeter Web — Webové rozhraní pro External Attack Surface Management

## Manažerské shrnutí

`prismatic_perimeter_web` je Phoenix LiveView frontend pro EASM (External Attack Surface Management) schopnosti platformy Prismatic. Umožňuje kontinuální objevování (discovery), monitorování a hodnocení rizik externě dostupných aktiv organizace — stejnou kategorii produktu jako BitSight, Black Kite či SecurityScorecard, s nativní integrací evropské a české regulace.

### Klíčové schopnosti

- **Asset discovery** — domény, IP adresy, TLS certifikáty, cloudové zdroje (implemented)
- **Threat surface analysis** — exponované služby, zranitelnosti, misconfiguration (implemented)
- **Threat intelligence** — IOCs, malware signatures, dark web monitoring přes 84+ OSINT adaptérů (implemented)
- **Risk scoring** — evidence-based skórování s vysvětlitelnými řetězci důkazů (implemented)
- **Compliance** — NIS2 Directive (EU 2022/2555), český ZKB 264/2025 Sb. (implemented)
- **Security ratings** — známky A-F s benchmarkingem proti odvětví (implemented)

### Architektura

Hierarchická supervize s doménovou izolací: Core (`:rest_for_one`), Intelligence (`:one_for_one`), Risk (`:one_for_one`), Operations (`:one_for_one`). Hlavní supervisor toleruje 5 restartů za 60s, DynamicSupervisor pro monitory tolerantní 10 restartů za 60s. Každý monitorovaný cíl běží jako vlastní GenServer.

### Konkurenční výhoda

Jediný nástroj v segmentu s nativní integrací NIS2 + českého ZKB 264/2025 Sb., 120+ OSINT zdrojů (vs. uzavřené feedy konkurence), evidence-based explainable scoring (auditní obhajitelnost) a možnost on-premise nasazení. Milestone M46 (Competitive Baseline).

---

# Prismatic Perimeter Web - External Attack Surface Management
## Abstract

Web interface for External Attack Surface Management (EASM), enabling continuous discovery and risk assessment of external assets.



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

**Prismatic Perimeter Web** provides the web interface for External Attack Surface Management (EASM) capabilities for the Prismatic Platform. It enables continuous discovery, monitoring, and risk assessment of external-facing assets.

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
lib/prismatic_perimeter_web/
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
{:ok, surface} = PrismaticPerimeterWeb.discover("example.com")

# Deep discovery
{:ok, surface} = PrismaticPerimeterWeb.discover("example.com", depth: :deep)
```text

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
```text

### Security Rating

```elixir
# Get security rating
{:ok, rating} = PrismaticPerimeterWeb.security_rating("example.com")
# => %{grade: :B, score: 780, industry_percentile: 72}
```text

### Risk Assessment

```elixir
# Unified risk assessment
{:ok, risk} = PrismaticPerimeterWeb.assess_risk("example.com")
# => %{score: 0.35, level: :medium, trend: :improving}
```text

### Compliance Assessment

```elixir
# NIS2 and ZKB compliance
{:ok, assessment} = PrismaticPerimeterWeb.assess_compliance("example.com", [:nis2, :zkb_264_2025])

# Single framework
{:ok, nis2} = PrismaticPerimeterWeb.nis2_compliance("example.com")
{:ok, zkb} = PrismaticPerimeterWeb.zkb_compliance("example.com")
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

- [`prismatic`](../prismatic/README.md)
- [`prismatic_compliance`](../prismatic_compliance/README.md)
- [`prismatic_osint_network`](../prismatic_osint_network/README.md)
- [`prismatic_osint_sources`](../prismatic_osint_sources/README.md)
- [`prismatic_perimeter_core`](../prismatic_perimeter_core/README.md)
- [`prismatic_storage_core`](../prismatic_storage_core/README.md)

### Used By

Apps that depend on this one:

- [`prismatic_web`](../prismatic_web/README.md)

### Sibling Apps — Perimeter / EASM

- [`prismatic_perimeter_core`](../prismatic_perimeter_core/README.md)
- [`prismatic_perimeter`](../prismatic_perimeter/README.md)
- `prismatic_perimeter_web` _(this app)_


## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `Asset`
- `AssetDetails`
- `AssetDiscoveryRequest`
- `AssetDiscoveryResponse`
- `AssetList`
- `ComplianceAssessmentRequest`
- `ComplianceAssessmentResponse`
- `ComplianceGap`
- `ComplianceStatus`
- `DiscoveryAsset`
- `DiscoveryErrorResponse`
- `DiscoveryList`
- `DiscoveryRequest`
- `DiscoveryResponse`
- `ErrorResponse`
- `IsolationStatus`
- `PaginationMeta`
- `PrismaticPerimeterWeb`
- `PrismaticPerimeterWeb.ApiSpec`
- `PrismaticPerimeterWeb.Application`
- `PrismaticPerimeterWeb.ApplicationStandalone`
- `PrismaticPerimeterWeb.AttackSurface.CTLogClient`
- `PrismaticPerimeterWeb.AttackSurface.CertificateAnalyzer`
- `PrismaticPerimeterWeb.AttackSurface.CertificateDiscovery`
- `PrismaticPerimeterWeb.AttackSurface.ChangeDetector`
- `PrismaticPerimeterWeb.AttackSurface.MockScanner`
- `PrismaticPerimeterWeb.AttackSurface.Monitor`
- `PrismaticPerimeterWeb.AttackSurface.MonitorBehaviour`
- `PrismaticPerimeterWeb.AttackSurface.RealScanner`
- `PrismaticPerimeterWeb.Audit.Exporter`
- `PrismaticPerimeterWeb.Breach.Detector`
- `PrismaticPerimeterWeb.CVE.Inference`
- `PrismaticPerimeterWeb.Compliance.Assessor`
- `PrismaticPerimeterWeb.Compliance.AutomatedReporter`
- `PrismaticPerimeterWeb.Compliance.Framework`
- `PrismaticPerimeterWeb.ComplianceController`
- `PrismaticPerimeterWeb.Core.PrivilegeEscalationDetector`
- `PrismaticPerimeterWeb.Core.Supervisor`
- `PrismaticPerimeterWeb.Core.TrustBoundaries`
- `PrismaticPerimeterWeb.Dashboard.ExecutiveDashboard`
- `PrismaticPerimeterWeb.Dashboard.MVPDashboard`
- `PrismaticPerimeterWeb.DashboardAPI`
- `PrismaticPerimeterWeb.Discovery.AssetDiscovery`
- `PrismaticPerimeterWeb.Discovery.DNSDiscovery`
- `PrismaticPerimeterWeb.Discovery.NetworkAnalyzer`
- `PrismaticPerimeterWeb.Discovery.NetworkPipeline`
- `PrismaticPerimeterWeb.Discovery.Orchestrator`
- `PrismaticPerimeterWeb.Discovery.ServiceFingerprinter`
- `PrismaticPerimeterWeb.DiscoveryController`
- `PrismaticPerimeterWeb.DocsController`
- `PrismaticPerimeterWeb.Endpoint`
- `PrismaticPerimeterWeb.ErrorJSON`
- `PrismaticPerimeterWeb.Evidence.ChainOfCustody`
- `PrismaticPerimeterWeb.Evidence.Manager`
- `PrismaticPerimeterWeb.Evidence.Types`
- `PrismaticPerimeterWeb.Exposure.Analyzer`
- `PrismaticPerimeterWeb.HealthController`
- `PrismaticPerimeterWeb.Integrations.ThreatIntelligenceHub`
- `PrismaticPerimeterWeb.Intelligence.Supervisor`
- `PrismaticPerimeterWeb.MVP.ReadinessValidator`
- `PrismaticPerimeterWeb.MemoryStore`
- `PrismaticPerimeterWeb.Monitoring.ContinuousMonitor`
- `PrismaticPerimeterWeb.Monitoring.HealthCheck`
- `PrismaticPerimeterWeb.Monitoring.MetricsCollector`
- `PrismaticPerimeterWeb.OpenAPIController`
- `PrismaticPerimeterWeb.OpenAPIJsonEncoder`
- `PrismaticPerimeterWeb.Operations.Supervisor`
- `PrismaticPerimeterWeb.Performance.Optimizer`
- `PrismaticPerimeterWeb.PhaseGuard`
- `PrismaticPerimeterWeb.Plugs.ApiAuth`
- `PrismaticPerimeterWeb.Plugs.ApiAuth.Config`
- `PrismaticPerimeterWeb.Plugs.RenderOpenAPISpec`
- `PrismaticPerimeterWeb.Remediation.Recommender`
- `PrismaticPerimeterWeb.Reporting.AuditSigner`
- `PrismaticPerimeterWeb.Reporting.ComplianceMatrix`
- `PrismaticPerimeterWeb.Reporting.EvidencePackager`
- `PrismaticPerimeterWeb.Reporting.PDFGenerator`
- `PrismaticPerimeterWeb.Reporting.ReportGenerator`
- `PrismaticPerimeterWeb.Reporting.SecurityRating`
- `PrismaticPerimeterWeb.Risk.EvidenceChain`
- `PrismaticPerimeterWeb.Risk.EvidenceGraph`
- `PrismaticPerimeterWeb.Risk.ScoringEngine`
- `PrismaticPerimeterWeb.Risk.Supervisor`
- `PrismaticPerimeterWeb.Risk.UnifiedScorer`
- `PrismaticPerimeterWeb.RiskScoringController`
- `PrismaticPerimeterWeb.Router`
- `PrismaticPerimeterWeb.Sandbox`
- `PrismaticPerimeterWeb.Sandbox.AuditLogger`
- `PrismaticPerimeterWeb.Sandbox.MonitorIntegration`
- `PrismaticPerimeterWeb.Sandbox.NetworkIsolation`
- `PrismaticPerimeterWeb.Sandbox.ResourceMonitor`
- `PrismaticPerimeterWeb.Sandbox.Supervisor`
- `PrismaticPerimeterWeb.Schemas.AssetDiscoveryApi`
- `PrismaticPerimeterWeb.Schemas.Common`
- `PrismaticPerimeterWeb.Schemas.ComplianceApi`
- `PrismaticPerimeterWeb.Schemas.DiscoveryApi`
- `PrismaticPerimeterWeb.Schemas.RiskScoringApi`
- `PrismaticPerimeterWeb.Schemas.SecurityRatingApi`
- `PrismaticPerimeterWeb.Schemas.VulnerabilityApi`
- `PrismaticPerimeterWeb.Security.Authentication`
- `PrismaticPerimeterWeb.Security.InputValidator`
- `PrismaticPerimeterWeb.Security.RateLimiter`
- `PrismaticPerimeterWeb.Security.Token`
- `PrismaticPerimeterWeb.SecurityRating.Calculator`
- `PrismaticPerimeterWeb.SecurityRatingController`
- `PrismaticPerimeterWeb.Supervisor`
- `PrismaticPerimeterWeb.Telemetry`
- `PrismaticPerimeterWeb.ThreatIntelligence.Aggregator`
- `PrismaticPerimeterWeb.ThreatIntelligence.AggregatorBehaviour`
- `PrismaticPerimeterWeb.ThreatIntelligence.CorrelationEngine`
- `PrismaticPerimeterWeb.VulnerabilityController`
- `RatingTrend`
- `RiskFactor`
- `RiskScore`
- `RiskScoreRequest`
- `RiskScoreResponse`
- `SandboxViolationError`
- `SecurityRating`
- `SecurityRatingRequest`
- `SecurityRatingResponse`
- `Vulnerability`
- `VulnerabilityDetails`
- `VulnerabilityListResponse`
<!-- /RDME:MODULE-INDEX -->
