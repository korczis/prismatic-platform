# Prismatic CER

> Critical Entity Resilience (CER) Compliance Platform for Czech critical infrastructure operators.

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)]()
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)]()
[![Status](https://img.shields.io/badge/Status-production-green.svg)]()
[![Domain](https://img.shields.io/badge/Domain-compliance-blue.svg)]()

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
| [prismatic_osint_core](../prismatic_osint_core/) | Dependency | OSINT behaviours |
| [prismatic_osint_sources](../prismatic_osint_sources/) | Dependency | Czech registry adapters |
| [prismatic_compliance](../prismatic_compliance/) | Sibling | Compliance framework |
| [prismatic_perimeter](../prismatic_perimeter/) | Sibling | Attack surface management |

---

## Overview

`prismatic_cer` enables compliance with Czech critical infrastructure legislation:

- **Law 266/2025 Sb.** - Critical infrastructure protection (CER)
- **Law 264/2025 Sb.** - Cybersecurity requirements (NIS2 transposition)

### Key Features

- **Employee Screening** - Identity verification, criminal checks, OSINT profiling
- **Supplier Vetting** - Beneficial owner analysis, financial health, legal status
- **Risk Assessment** - Real-time compliance tracking with configurable thresholds
- **Continuous Monitoring** - Registry change detection with alerts
- **Compliance Reporting** - CER/NIS2 compliant reports with PDF export
- **API Access** - REST API for HR system integration

### Market Opportunity

- **Target Market**: 500-6,000 Czech companies (mandatory compliance)
- **Revenue Potential**: 123M Kc (~5M EUR) ARR conservative estimate

---

## Quick Start

### Employee Screening

```elixir
{:ok, result} = PrismaticCer.screen_employee(%{
  name: "Jan Novak",
  birth_date: ~D[1985-03-15],
  position: "IT Administrator",
  access_level: :critical
})

result.risk_level    # => :low
result.compliant     # => true
result.findings      # => [%{source: :isir, type: :insolvency, ...}]
```

### Supplier Vetting

```elixir
{:ok, result} = PrismaticCer.vet_supplier("12345678",
  depth: :comprehensive,
  include_subsidiaries: true
)

result.risk_level        # => :medium
result.compliant         # => true
result.beneficial_owners # => [%{name: "...", share: 75.0}]
```

### Risk Assessment

```elixir
{:ok, assessment} = PrismaticCer.assess_risk("12345678", :supplier)

assessment.score         # => 0.35
assessment.level         # => :medium
assessment.compliant     # => true
```

### Continuous Monitoring

```elixir
{:ok, monitor_id} = PrismaticCer.start_monitoring("12345678",
  alert_threshold: :medium,
  check_interval: 60,
  webhook_url: "https://example.com/webhooks/cer"
)
```

### Compliance Reports

```elixir
{:ok, report} = PrismaticCer.generate_report("12345678", :cer_annual,
  format: :pdf,
  period: {~D[2025-01-01], ~D[2025-12-31]}
)
```

---

## Risk Levels

| Level | Score Range | Compliant |
|-------|-------------|-----------|
| `:minimal` | 0.0-0.1 | Yes |
| `:low` | 0.1-0.3 | Yes |
| `:medium` | 0.3-0.5 | Yes |
| `:high` | 0.5-0.7 | No |
| `:critical` | 0.7-1.0 | No |

---

## Data Sources

| Source | Purpose |
|--------|---------|
| **ARES** | Business registry, company info |
| **ISIR** | Insolvency register |
| **OR** | Commercial register |
| **InfoSoud** | Court cases |
| **Exekuce** | Enforcement proceedings |

---

## Testing

```bash
cd apps/prismatic_cer
mix test
mix test --cover
```

---

## Configuration

```elixir
config :prismatic_cer,
  cache_ttl: :timer.hours(1),
  screening_timeout: 30_000,
  default_check_interval: 60
```

---

## Dependencies

### Internal

- `prismatic_osint_core` - OSINT behaviours
- `prismatic_osint_sources` - Czech registry adapters
- `prismatic_osint_czech_legal` - Legal domain
- `prismatic_storage` - Storage abstraction

### External

- `req` - HTTP client
- `floki` - HTML parsing
- `oban` - Background jobs
- `chromic_pdf` - PDF generation

---

## Links

- **[Development Guide](./CLAUDE.md)** - Architecture and development details
- **[Agent Deployment](./AGENTS.md)** - Agent coordination patterns
- **[Platform Documentation](../../CLAUDE.md)** - Main platform docs

---

**Part of the [Prismatic Platform](../../README.md)** - Enterprise-grade unified intelligence operations platform.
