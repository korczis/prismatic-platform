# Prismatic Visitor Intelligence — HAWKEYE B2B systém

## 🇨🇿 Manažerské shrnutí

Tato aplikace je HAWKEYE B2B Visitor Intelligence System — vysoký-throughput zpracování visitor dat s epistemic guardrails. Doplňuje prismatic_hawkeye (doménová vrstva) jako low-level processing engine. Performance targets: 10 000+ events/second, P99 latency <100ms, session enrichment <500ms, intent calculation <50ms.

V praxi: aplikace používá Broadway pipeline pro high-throughput event ingestion, GenStage coordinators pro multi-source enrichment, a Flow transformations pro paralelní analytics. Hlavní operace: real-time visitor tracking + session management, company identification z IP intelligence (MaxMind, Clearbit), engagement + intent scoring, role hypothesis inference s epistemic guardrails (Nabla Infinity princip — všechny inferences jako hypotheses, ne verified facts), GDPR-compliant data handling.

Klíčové features: Nabla Infinity epistemic honesty (abstention preferred over false confidence manufacturing, full provenance tracking), confidence-threshold based PII handling, real-time analytics dashboards. Cross-pillar s prismatic_hawkeye (B2B domain), prismatic_hawkeye_web (LiveView frontend), prismatic_tracking (fingerprinting), prismatic_storage (persistence), prismatic_nabla (epistemic engine).

## Original English content

## Abstract

Visitor analytics and behavioral intelligence platform tracking user interactions, engagement patterns, and conversion analysis.



> High-throughput visitor data ingestion and intelligence platform for behavioral analysis and profiling.

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)
[![Status](https://img.shields.io/badge/Status-production-green.svg)]()
[![Domain](https://img.shields.io/badge/Domain-intelligence-blue.svg)]()

---

## Navigation

| Level | Document | Description |
|-------|----------|-------------|
| **Platform** | [CLAUDE.md](../../CLAUDE.md) | Complete platform documentation |
| **Repository** | [README.md](../../README.md) | Development setup and quick start |
| **Agents** | [AGENTS.md](../../AGENTS.md) | Platform agent ecosystem |

### App Documentation

| Document | Purpose |
|----------|---------|
| [README.md](./README.md) | User-facing overview (this file) |
| [CLAUDE.md](./CLAUDE.md) | Development and architecture guide |
| [AGENTS.md](./AGENTS.md) | Agent deployment patterns |

### Related Applications

| App | Relationship | Description |
|-----|--------------|-------------|
| [prismatic](../prismatic/) | Dependency | Main application |
| [prismatic_core](../prismatic_core/) | Dependency | Core utilities |
| [prismatic_storage](../prismatic_storage/) | Dependency | Storage abstraction |
| [prismatic_hawkeye](../prismatic_hawkeye/) | Sibling | Visitor intelligence UI |

---

## Overview

`prismatic_visitor_intelligence` provides high-throughput visitor data processing using Broadway for ingestion and Flow for parallel analysis.

### Key Features

- **High-Throughput Ingestion** - Broadway-based event processing
- **Behavioral Analysis** - Pattern detection and profiling
- **Real-Time Processing** - GenStage streaming architecture
- **Visitor Profiling** - Identity resolution and enrichment
- **Intelligence Generation** - Actionable visitor insights

---

## Quick Start

### Ingest Visitor Event

```elixir
{:ok, event_id} = PrismaticVisitorIntelligence.ingest(%{
  visitor_id: "v_123",
  event_type: :page_view,
  url: "https://example.com/products",
  timestamp: DateTime.utc_now()
})
```elixir

### Get Visitor Profile

```elixir
{:ok, profile} = PrismaticVisitorIntelligence.get_profile("v_123")
# => %{sessions: 15, pages_viewed: 45, interests: [:tech, :finance], ...}
```text

### Analyze Behavior

```elixir
{:ok, analysis} = PrismaticVisitorIntelligence.analyze("v_123")
# => %{engagement: :high, intent: :purchase, score: 85}
```text

### Stream Processing

```elixir
PrismaticVisitorIntelligence.stream_events(fn event ->
  process_event(event)
end)
```text

---

## Architecture

```elixir
lib/prismatic_visitor_intelligence/
├── application.ex      # OTP Application
├── broadway/
│   └── ingestion.ex    # Broadway pipeline
├── profile/
│   └── builder.ex      # Profile construction
├── analysis/
│   └── behavioral.ex   # Behavior analysis
└── intelligence/
    └── generator.ex    # Intelligence output
```text

---

## Performance

| Metric | Target |
|--------|--------|
| Events/second | 10,000+ |
| Latency P99 | <100ms |
| Profile Build | <500ms |

---


---

## 5. Platform Integration

This application is deeply integrated into the Prismatic Platform ecosystem:

- **[Glossary (docs/PLATFORM_GLOSSARY.md)]**: Technical terminology used in this application is defined in the centralized platform glossary.
- **[Prismatic Academy (/academy)]**: Interactive learning paths and tutorials for this component are available in the Academy.
- **[Prismatic Labs (/labs)]**: Experimental configurations and stress-testing scenarios for this application can be launched in the Labs.
- **[Prismatic IDE (/ide)]**: Open this application's source code in the integrated development environment for live modification.

## Testing

```bash
cd apps/prismatic_visitor_intelligence
mix test
mix test --cover
```

---

## Dependencies

- `prismatic` - Main application
- `prismatic_core` - Core utilities
- `prismatic_storage` - Storage abstraction
- `broadway` - High-throughput ingestion
- `gen_stage` / `flow` - Streaming

---

## Links

- **[Development Guide](./CLAUDE.md)** - Architecture and development details
- **[Agent Deployment](./AGENTS.md)** - Agent coordination patterns
- **[Platform Documentation](../../CLAUDE.md)** - Main platform docs

---

**Part of the [Prismatic Platform](../../README.md)** - Enterprise-grade unified intelligence operations platform.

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

## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `Mix.Tasks.Gdpr.Validate`
- `PrismaticVisitorIntelligence`
- `PrismaticVisitorIntelligence.Analytics.BehaviorAggregator`
- `PrismaticVisitorIntelligence.Application`
- `PrismaticVisitorIntelligence.BroadwayIngest`
- `PrismaticVisitorIntelligence.BroadwayIngest.CircuitBreaker`
- `PrismaticVisitorIntelligence.BroadwayIngest.EnrichmentProcessor`
- `PrismaticVisitorIntelligence.BroadwayIngest.EventProcessor`
- `PrismaticVisitorIntelligence.BroadwayIngest.RealtimeBatcher`
- `PrismaticVisitorIntelligence.BroadwayIngest.StorageBatcher`
- `PrismaticVisitorIntelligence.BroadwayIngest.TelemetryReporter`
- `PrismaticVisitorIntelligence.BroadwayIngest.WebSocketHandler`
- `PrismaticVisitorIntelligence.BroadwayIngest.WebSocketProducer`
- `PrismaticVisitorIntelligence.Cache`
- `PrismaticVisitorIntelligence.Cache.MultiLayer`
- `PrismaticVisitorIntelligence.Cache.SimpleAPI`
- `PrismaticVisitorIntelligence.CandidateScorer`
- `PrismaticVisitorIntelligence.Compliance.ConsentManager`
- `PrismaticVisitorIntelligence.Compliance.DecisionEngine`
- `PrismaticVisitorIntelligence.Context`
- `PrismaticVisitorIntelligence.Enrichment.CompanyEnricher`
- `PrismaticVisitorIntelligence.Enrichment.CompanyLookup`
- `PrismaticVisitorIntelligence.Enrichment.GeoIntelligence`
- `PrismaticVisitorIntelligence.Enrichment.IPInfoClient`
- `PrismaticVisitorIntelligence.Enrichment.IPIntelligence`
- `PrismaticVisitorIntelligence.Enrichment.PeopleDataFetcher`
- `PrismaticVisitorIntelligence.FeatureExtractor`
- `PrismaticVisitorIntelligence.Features.IntentExtractor`
- `PrismaticVisitorIntelligence.Features.TimingExtractor`
- `PrismaticVisitorIntelligence.Fingerprinting.Bridge`
- `PrismaticVisitorIntelligence.Fingerprinting.CompanyResolver`
- `PrismaticVisitorIntelligence.Fingerprinting.ConfidenceScorer`
- `PrismaticVisitorIntelligence.Fingerprinting.EmailExtractor`
- `PrismaticVisitorIntelligence.GDPR.API`
- `PrismaticVisitorIntelligence.GDPR.AuditLogger`
- `PrismaticVisitorIntelligence.GDPR.DataDeletionService`
- `PrismaticVisitorIntelligence.GDPR.DataExportService`
- `PrismaticVisitorIntelligence.GDPR.SuppressionList`
- `PrismaticVisitorIntelligence.Guards.EpistemicGuard`
- `PrismaticVisitorIntelligence.Heuristics.AbstentionEngine`
- `PrismaticVisitorIntelligence.Heuristics.RoleHypothesisEngine`
- `PrismaticVisitorIntelligence.Ingestion.Endpoint`
- `PrismaticVisitorIntelligence.Mycelial.Bridge`
- `PrismaticVisitorIntelligence.Mycelial.VisitorCoordinator`
- `PrismaticVisitorIntelligence.Nmnd.DecisionEngine`
- `PrismaticVisitorIntelligence.Notifications.EmailNotifier`
- `PrismaticVisitorIntelligence.Notifications.SlackClient`
- `PrismaticVisitorIntelligence.Osint.SourceCoordinator`
- `PrismaticVisitorIntelligence.Pipeline.BroadwayPipeline`
- `PrismaticVisitorIntelligence.Pipeline.DatabaseStorage`
- `PrismaticVisitorIntelligence.Pipeline.Producers.EventProducer`
- `PrismaticVisitorIntelligence.Replay.SessionReplay`
- `PrismaticVisitorIntelligence.SafeCandidate`
- `PrismaticVisitorIntelligence.Schemas.CandidateScore`
- `PrismaticVisitorIntelligence.Schemas.CompanyProfile`
- `PrismaticVisitorIntelligence.Schemas.ComplianceConsent`
- `PrismaticVisitorIntelligence.Schemas.VisitorEnrichment`
- `PrismaticVisitorIntelligence.Schemas.VisitorFeature`
- `PrismaticVisitorIntelligence.Schemas.VisitorSession`
- `PrismaticVisitorIntelligence.Scoring.CandidateScorer`
- `PrismaticVisitorIntelligence.Scoring.EngagementScorer`
- `PrismaticVisitorIntelligence.Scoring.IntentAnalyzer`
- `PrismaticVisitorIntelligence.Telemetry`
- `PrismaticVisitorIntelligence.TelemetrySupervisor`
<!-- /RDME:MODULE-INDEX -->
