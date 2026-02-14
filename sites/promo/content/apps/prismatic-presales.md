+++
title = "Prismatic Presales"
weight = 54
[extra]
icon = "currency-dollar"
color = "emerald"
description = "Presales intelligence and demo environment for customer engagements"
category = "Business"
files = "145"
status = "Development"
+++

## Overview

Prismatic Presales provides tooling for customer demonstrations, proof-of-concept deployments, and presales intelligence gathering. It generates tailored demo environments showcasing platform capabilities against prospect-relevant scenarios, and supports the sales process with automated competitive intelligence. Unlike static demo scripts, Presales dynamically provisions isolated [Phoenix LiveView](@/glossary/phoenix-liveview.md) instances populated with prospect-specific data, allowing sales engineers to demonstrate real platform functionality rather than slide decks. The module embodies the platform's philosophy that the best way to sell security intelligence is to demonstrate it against the prospect's own infrastructure.

The module draws on the platform's [OSINT](@/glossary/osint.md) capabilities to enrich the presales process itself. Before a customer engagement, Presales automatically collects publicly available information about the prospect's domain, technology stack, and [security rating](@/glossary/security-rating.md) using [Prismatic Perimeter](@/apps/prismatic-perimeter.md) scanning. This means the first demo already shows real findings for the prospect's own [attack surface](@/glossary/attack-surface.md), making the value proposition immediately tangible. The [NABLA](@/glossary/nabla-infinity.md) framework's [confidence scoring](@/glossary/confidence-scoring.md) ensures that every finding presented to prospects includes epistemic rigor -- no unsupported claims, no inflated severity, no false positives that would undermine credibility.

Presales also maintains a competitive intelligence [knowledge graph](@/glossary/knowledge-graph.md) that tracks feature releases, pricing changes, and public evaluations of competitors including BitSight, Black Kite, and SecurityScorecard. This intelligence feeds directly into proposal generation, ensuring comparison matrices are always current and evidence-based.

## Architecture

```
Prospect Onboard → OSINT Scan → Demo Provisioning → Live Demo → Proposal
       ↓               ↓              ↓                 ↓           ↓
  Domain Input    Perimeter API    Fly.io Instance    LiveView    PDF/HTML
  Requirements    Tech Stack       Isolated DB        Real Data   ROI Model
  Industry Tag    Security Scan    Seed Data          Scenarios   Comparison
  Contact Map     Competitor DB    Config Apply       Findings    Timeline
```

Presales follows a three-layer architecture. The **Demo Engine** manages isolated [Fly.io](@/glossary/fly-io.md) instances with time-limited lifespans, each running a stripped-down platform deployment with prospect-specific configuration. The **Intelligence Layer** aggregates competitive data from OSINT sources, analyst reports, and public API documentation into a structured knowledge base stored in [Prismatic Storage](@/apps/prismatic-storage.md). The **Proposal Generator** combines templates, prospect intelligence, and competitive positioning into formatted deliverables.

Demo instances are supervised by a `DynamicSupervisor` with automatic teardown after the configured expiry period, preventing resource leaks. Each instance runs under [OTP](@/glossary/otp.md) [supervision tree](@/glossary/supervision-tree.md) management with [Telemetry](@/glossary/telemetry.md) instrumentation for usage tracking.

## Key Features

### Demo Environment
- On-demand demo instance provisioning with isolated [PostgreSQL](@/glossary/postgresql.md) databases and configuration
- Scenario-based demonstration scripts covering [EASM](@/glossary/easm.md), [compliance framework](@/glossary/compliance-framework.md), and [risk score](@/glossary/risk-score.md) rating workflows
- Pre-loaded sample data with realistic [entity resolution](@/glossary/entity-resolution.md) graphs and security findings
- Customizable [LiveView](@/glossary/liveview.md) dashboards configured per prospect's industry and needs

### Competitive Intelligence
- Feature comparison matrices against BitSight, Black Kite, SecurityScorecard, and RiskRecon
- Win/loss analysis tracking with structured tagging for loss reasons
- Competitor monitoring from OSINT sources including job postings, patent filings, and press releases
- Pricing intelligence gathering from public RFP responses and analyst reports

### Proposal Support
- Automated proposal generation from structured requirements documents
- ROI calculation models based on prospect size, industry, and current tooling
- Technical architecture recommendations tailored to prospect's existing infrastructure
- Implementation timeline estimation with milestone-based delivery plans

### Prospect Intelligence
- Automated domain reconnaissance using [Prismatic Perimeter](@/apps/prismatic-perimeter.md) scanning capabilities
- Technology stack fingerprinting from public-facing infrastructure analysis
- [Vulnerability assessment](@/glossary/vulnerability-assessment.md) preview showing real findings for prospect domains
- Industry benchmarking using aggregate [security rating](@/glossary/security-rating.md) data

## Usage

```elixir
# Create a demo environment for a prospect
{:ok, demo} = PrismaticPresales.create_demo(
  prospect: "Example Corp",
  scenario: :easm_security_rating,
  duration: :days_14,
  seed_domain: "example.com")

# Generate competitive comparison matrix
{:ok, comparison} = PrismaticPresales.compare(
  competitors: [:bitsight, :black_kite, :securityscorecard],
  features: [:asset_discovery, :risk_scoring, :compliance, :api_access],
  format: :html)

# Generate a tailored proposal document
{:ok, proposal} = PrismaticPresales.generate_proposal(
  prospect: "Example Corp",
  requirements: requirements_map,
  format: :pdf)
```

## Integration Points

- **[Prismatic Perimeter](@/apps/prismatic-perimeter.md)** -- Live [attack surface](@/glossary/attack-surface.md) scanning during demos using real prospect domains
- **[Prismatic CER](@/apps/prismatic-cer.md)** -- Demonstrates [NIS2](@/glossary/nis2.md) and [ZKB](@/glossary/zkb.md) compliance reporting capabilities
- **[Prismatic Storage](@/apps/prismatic-storage.md)** -- Demo data seeding across PostgreSQL and [ETS](@/glossary/ets.md) backends
- **[Prismatic Narrative](@/apps/prismatic-narrative.md)** -- Report generation engine for proposal documents and executive summaries

## Related Components

- [Prismatic Perimeter](@/apps/prismatic-perimeter.md) -- Live EASM scanning for demo environments
- [Prismatic CER](@/apps/prismatic-cer.md) -- Compliance demonstration capabilities
- [Prismatic Narrative](@/apps/prismatic-narrative.md) -- Report generation for proposal documents
- [Prismatic Override](@/apps/prismatic-override.md) -- Demo instance lifecycle management

## Related Agents

- [Competitor Researcher](@/agents/competitor-researcher.md) -- Automated competitive intelligence gathering and analysis
- [CER Compliance Commander](@/agents/cer-compliance-commander.md) -- Compliance scenario preparation for demo environments
- [ChatGPT Project Manager](@/agents/chatgpt-project-manager.md) -- Proposal timeline and milestone estimation support

## Related Capabilities

- [Intelligence Synthesis](@/capabilities/intelligence-synthesis.md) -- Multi-source competitive intelligence fusion for prospect briefings
- [Real-Time Monitoring](@/capabilities/real-time-monitoring.md) -- Live demo dashboards showcasing real-time security monitoring
- [AIAD Compliance](@/capabilities/aiad-compliance.md) -- Demo agent configurations follow AIAD standards for consistency
