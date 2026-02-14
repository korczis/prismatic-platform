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

Prismatic Presales provides tooling for customer demonstrations, proof-of-concept deployments, and presales intelligence gathering. It generates tailored demo environments showcasing platform capabilities against prospect-relevant scenarios, and supports the sales process with automated competitive intelligence. Unlike static demo scripts, Presales dynamically provisions isolated [Phoenix LiveView](@/glossary/phoenix-liveview.md) instances populated with prospect-specific data, allowing sales engineers to demonstrate real platform functionality rather than slide decks.

The module draws on the platform's [OSINT](@/glossary/osint.md) capabilities to enrich the presales process itself. Before a customer engagement, Presales automatically collects publicly available information about the prospect's domain, technology stack, and security posture using [Prismatic Perimeter](@/apps/prismatic-perimeter.md) scanning. This means the first demo already shows real findings for the prospect's own [attack surface](@/glossary/attack-surface.md), making the value proposition immediately tangible.

Presales also maintains a competitive intelligence knowledge base that tracks feature releases, pricing changes, and public evaluations of competitors including BitSight, Black Kite, and SecurityScorecard. This intelligence feeds directly into proposal generation, ensuring comparison matrices are always current.

## Architecture

Presales follows a three-layer architecture. The **Demo Engine** manages isolated [Fly.io](@/glossary/fly-io.md) instances with time-limited lifespans, each running a stripped-down platform deployment with prospect-specific configuration. The **Intelligence Layer** aggregates competitive data from OSINT sources, analyst reports, and public API documentation into a structured knowledge base stored in [Prismatic Storage](@/apps/prismatic-storage.md). The **Proposal Generator** combines templates, prospect intelligence, and competitive positioning into formatted deliverables.

Demo instances are supervised by a `DynamicSupervisor` with automatic teardown after the configured expiry period, preventing resource leaks.

## Key Features

### Demo Environment
- On-demand demo instance provisioning with isolated databases and configuration
- Scenario-based demonstration scripts covering [EASM](@/glossary/easm.md), compliance, and risk rating workflows
- Pre-loaded sample data with realistic entity graphs and security findings
- Customizable LiveView dashboards configured per prospect's industry and needs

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

Presales relies on [Prismatic Perimeter](@/apps/prismatic-perimeter.md) for live attack surface scanning during demos. It uses [Prismatic CER](@/apps/prismatic-cer.md) to demonstrate compliance reporting capabilities. Demo data seeding leverages [Prismatic Storage](@/apps/prismatic-storage.md) adapters for consistent data loading across [PostgreSQL](@/glossary/postgresql.md) and [ETS](@/glossary/ets.md) backends.

## Related Components

- [Prismatic Perimeter](@/apps/prismatic-perimeter.md) -- Live EASM scanning for demo environments
- [Prismatic CER](@/apps/prismatic-cer.md) -- Compliance demonstration capabilities
- [Prismatic Narrative](@/apps/prismatic-narrative.md) -- Report generation for proposal documents
- [Prismatic Override](@/apps/prismatic-override.md) -- Demo instance lifecycle management
