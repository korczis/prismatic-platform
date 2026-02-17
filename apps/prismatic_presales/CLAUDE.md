# CLAUDE.md - Prismatic Presales

## Overview

`prismatic_presales` provides presales intelligence capabilities including competitive analysis, opportunity scoring, and deal qualification for sales teams.

## Purpose

- **Competitive Analysis** - Track and analyze competitors
- **Opportunity Scoring** - Qualify and rank deals
- **Company Intelligence** - Gather prospect information
- **Deal Management** - Track presales activities
- **Proposal Generation** - Automated proposal support

## Key Modules

| Module | Purpose |
|--------|---------|
| `PrismaticPresales` | Main API |
| `PrismaticPresales.Competitor` | Competitive intelligence |
| `PrismaticPresales.Scoring` | Opportunity scoring |
| `PrismaticPresales.Company` | Company research |
| `PrismaticPresales.Deal` | Deal tracking |

## Usage

```elixir
# Research a company
{:ok, company} = PrismaticPresales.research_company("Acme Corp")

# Score an opportunity
{:ok, score} = PrismaticPresales.score_opportunity(%{
  company: "Acme Corp",
  deal_size: 100_000,
  timeline: "Q1 2025"
})

# Competitive analysis
{:ok, analysis} = PrismaticPresales.analyze_competitors("Acme Corp")

# Generate proposal
{:ok, proposal} = PrismaticPresales.generate_proposal(deal_id)
```

## Scoring Factors

- Company size and revenue
- Technology fit
- Budget indicators
- Decision timeline
- Competition presence
- Past interactions

## Dependencies

- `prismatic_core` - Core utilities
- `prismatic_osint_*` - OSINT modules

## Configuration

```elixir
config :prismatic_presales,
  scoring_weights: %{
    company_size: 0.2,
    technology_fit: 0.3,
    budget: 0.25,
    timeline: 0.25
  }
```

## Testing

```bash
cd apps/prismatic_presales
mix test
```

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../docs/ghl/README.md)
