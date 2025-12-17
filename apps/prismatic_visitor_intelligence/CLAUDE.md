# CLAUDE.md - Prismatic Visitor Intelligence (HAWKEYE)

## Overview

`prismatic_visitor_intelligence` (Project HAWKEYE) provides advanced visitor intelligence using probabilistic decision-maker inference to identify and profile website visitors for B2B sales intelligence.

## Purpose

- **Visitor Identification** - Identify companies visiting your site
- **Decision-Maker Inference** - Predict likely contacts
- **Company Enrichment** - Enrich with firmographic data
- **Intent Scoring** - Score purchase intent
- **Lead Generation** - Generate qualified leads

## Key Modules

| Module | Purpose |
|--------|---------|
| `PrismaticVisitorIntelligence` | Main API |
| `PrismaticVisitorIntelligence.Identifier` | Visitor identification |
| `PrismaticVisitorIntelligence.Enrichment` | Data enrichment |
| `PrismaticVisitorIntelligence.Intent` | Intent scoring |
| `PrismaticVisitorIntelligence.DecisionMaker` | Contact inference |

## Usage

```elixir
# Identify visitor
{:ok, visitor} = PrismaticVisitorIntelligence.identify(conn)
# => %{company: "Acme Corp", industry: "Technology", size: "500-1000"}

# Enrich company data
{:ok, enriched} = PrismaticVisitorIntelligence.enrich(visitor)

# Infer decision makers
{:ok, contacts} = PrismaticVisitorIntelligence.infer_decision_makers(enriched, %{
  department: "Engineering",
  seniority: :director
})

# Score intent
{:ok, score} = PrismaticVisitorIntelligence.score_intent(visitor, session)
```

## Identification Methods

- IP-to-company mapping
- Browser fingerprinting
- Form data correlation
- Cookie matching
- Email domain matching

## Dependencies

- `prismatic_core` - Core utilities
- `prismatic_tracking` - Tracking data

## Configuration

```elixir
config :prismatic_visitor_intelligence,
  ip_database: "GeoIP2-ISP.mmdb",
  enrichment_providers: [:clearbit, :apollo],
  min_confidence: 0.7
```

## Testing

```bash
cd apps/prismatic_visitor_intelligence
mix test
```
