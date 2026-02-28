# CLAUDE.md - Prismatic Visitor Intelligence

**Version**: 0.1.0
**Status**: Production
**Domain**: Intelligence
**App Type**: Application

---

## Quick Navigation

| Level | Document | Description |
|-------|----------|-------------|
| **Platform** | [CLAUDE.md](../../CLAUDE.md) | Main platform documentation |
| **Agents** | [AGENTS.md](../../AGENTS.md) | Platform agent ecosystem |
| **Knowledge** | [KNOWLEDGE_INDEX.md](../../.claude/KNOWLEDGE_INDEX.md) | Documentation cross-reference |

### App Documentation

| Document | Purpose |
|----------|---------|
| [README.md](./README.md) | User-facing overview |
| [CLAUDE.md](./CLAUDE.md) | Development guide (this file) |
| [AGENTS.md](./AGENTS.md) | Agent deployment patterns |

---

## Overview

`prismatic_visitor_intelligence` is the HAWKEYE B2B Visitor Intelligence System, providing high-throughput visitor data processing with epistemic guardrails.

### Purpose

- Real-time visitor tracking and session management
- Company identification from IP intelligence
- Engagement and intent scoring
- Role hypothesis inference with epistemic guardrails
- GDPR-compliant data handling with abstention protocols

### Architecture Philosophy

The system uses a Broadway pipeline for high-throughput event ingestion, with GenStage coordinators for multi-source enrichment and Flow transformations for parallel analytics.

### Epistemic Honesty (Nabla Infinity)

- All inferences are marked as hypotheses, not verified facts
- Abstention is preferred over false confidence manufacturing
- Full provenance tracking for all data sources
- GDPR-compliant PII handling based on confidence thresholds

---

## Architecture

### Directory Structure

```
apps/prismatic_visitor_intelligence/
├── lib/
│   ├── prismatic_visitor_intelligence.ex  # Main API
│   └── prismatic_visitor_intelligence/
│       ├── application.ex                  # OTP Application
│       ├── context.ex                      # Context module
│       ├── broadway/
│       │   └── ingestion.ex                # Broadway pipeline
│       ├── enrichment/
│       │   ├── ip_intelligence.ex          # IP lookup
│       │   └── company_resolver.ex         # Company identification
│       ├── scoring/
│       │   ├── engagement.ex               # Engagement scoring
│       │   └── intent.ex                   # Intent scoring
│       └── privacy/
│           └── gdpr.ex                     # GDPR compliance
├── test/
└── mix.exs
```

### Key Modules

| Module | Purpose |
|--------|---------|
| `PrismaticVisitorIntelligence` | Main API |
| `PrismaticVisitorIntelligence.Context` | Session and visitor context |
| `PrismaticVisitorIntelligence.Enrichment.IpIntelligence` | IP lookup |
| `PrismaticVisitorIntelligence.Scoring.Engagement` | Engagement scores |
| `PrismaticVisitorIntelligence.Scoring.Intent` | Intent detection |

---

## API Reference

### Main Module: `PrismaticVisitorIntelligence`

```elixir
# Start a new visitor session
{:ok, session} = PrismaticVisitorIntelligence.start_session(%{
  ip_address: "203.0.113.42",
  user_agent: "Mozilla/5.0...",
  referrer: "https://google.com"
})

# Record a page view
{:ok, session} = PrismaticVisitorIntelligence.record_pageview(session.session_id, %{
  page_url: "/pricing",
  time_on_page_ms: 45000
})

# Get visitor intelligence
{:ok, intel} = PrismaticVisitorIntelligence.get_intelligence(session.session_id)

# List active sessions
sessions = PrismaticVisitorIntelligence.list_active_sessions(limit: 100)

# Get dashboard stats
{:ok, stats} = PrismaticVisitorIntelligence.get_dashboard_stats()

# Search visitors
{:ok, results} = PrismaticVisitorIntelligence.search_visitors("acme")

# List high-intent visitors
visitors = PrismaticVisitorIntelligence.list_high_intent_visitors(min_score: 80)

# Real-time analytics
analytics = PrismaticVisitorIntelligence.get_realtime_analytics()
```

---

## Dependencies

### Internal Dependencies

```elixir
{:prismatic, in_umbrella: true}
{:prismatic_core, in_umbrella: true}
{:prismatic_storage, in_umbrella: true}
```

### External Dependencies

```elixir
{:broadway, "~> 1.1"}
{:gen_stage, "~> 1.2"}
{:flow, "~> 1.2"}
{:req, "~> 0.5"}
{:telemetry, "~> 1.2"}
```

---

## Configuration

```elixir
config :prismatic_visitor_intelligence,
  # Broadway settings
  broadway_concurrency: 10,
  broadway_batch_size: 100,

  # Enrichment
  ip_intelligence_provider: :maxmind,
  company_resolver_timeout: 5_000,

  # Scoring thresholds
  high_intent_threshold: 80,
  engagement_decay_hours: 24,

  # GDPR
  pii_confidence_threshold: 0.95,
  data_retention_days: 30
```

---

## Performance Targets

| Metric | Target |
|--------|--------|
| Events/second | 10,000+ |
| Latency P99 | <100ms |
| Session enrichment | <500ms |
| Intent calculation | <50ms |

---

## Testing

```bash
# Run all tests
cd apps/prismatic_visitor_intelligence && mix test

# Run with coverage
mix test --cover

# Run integration tests
mix test --include integration
```

---

## Quality Requirements

```bash
mix compile --warnings-as-errors --force
mix credo --strict
mix quality.gates
mix test
```

---

## Related Documentation

- **[App README](./README.md)** - User-facing documentation
- **[Hawkeye](../prismatic_hawkeye/CLAUDE.md)** - Domain application
- **[Hawkeye Web](../prismatic_hawkeye_web/CLAUDE.md)** - Web interface
- **[Platform CLAUDE.md](../../CLAUDE.md)** - Platform documentation

---

**Template Version**: 2.0.0
**Doctrine**: [No Mercy No Doubts](../../.aiad/doctrine/no-mercy-no-doubts.doctrine.md)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
