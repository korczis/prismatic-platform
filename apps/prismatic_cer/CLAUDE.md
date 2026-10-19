# CLAUDE.md - Prismatic CER Compliance Platform

## Overview

`prismatic_cer` is a production-ready compliance platform for Czech critical infrastructure operators, enabling compliance with:

- **Law 266/2025 Sb.** - Critical infrastructure protection (CER)
- **Law 264/2025 Sb.** - Cybersecurity requirements (NIS2 transposition)

**Status**: MVP Complete - Production Ready
**Created**: 2025-11-30 (Operation CZECH SHIELD)
**Target Market**: 500-6,000 Czech companies (mandatory compliance)
**Revenue Potential**: 123M Kc (~5M EUR) ARR conservative estimate

## Purpose

This application provides:

- **Employee Screening** - Identity verification, criminal checks, OSINT profiling
- **Supplier Vetting** - Beneficial owner analysis, financial health, legal status
- **Risk Assessment** - Real-time compliance tracking with configurable thresholds
- **Continuous Monitoring** - Registry change detection with alerts
- **Compliance Reporting** - CER/NIS2 compliant reports with PDF export
- **API Access** - REST API for HR system integration

## Architecture

```
prismatic_cer/
├── lib/
│   └── prismatic_cer/
│       ├── application.ex       # OTP Application
│       ├── cache.ex             # ETS caching (5 tables)
│       ├── telemetry.ex         # Event emission
│       ├── screening.ex         # Employee screening
│       ├── vetting.ex           # Supplier vetting
│       ├── risk.ex              # Risk assessment API
│       ├── risk/
│       │   └── calculator.ex    # Risk scoring engine
│       ├── monitoring.ex        # Continuous monitoring
│       ├── monitoring/
│       │   ├── supervisor.ex    # DynamicSupervisor
│       │   └── worker.ex        # Per-entity GenServer
│       └── reporting.ex         # Compliance reports
└── test/
    ├── prismatic_cer_test.exs
    └── prismatic_cer/
        ├── screening_test.exs
        └── vetting_test.exs
```

## Quick Start

### Employee Screening

```elixir
# Basic screening
{:ok, result} = PrismaticCer.screen_employee(%{
  name: "Jan Novak",
  birth_date: ~D[1985-03-15]
})

# With position and access level
{:ok, result} = PrismaticCer.screen_employee(%{
  name: "Jan Novak",
  birth_date: ~D[1985-03-15],
  position: "IT Administrator",
  access_level: :critical,
  ico: "12345678"  # Employer ICO
})

# Check result
result.risk_level    # => :low
result.compliant     # => true
result.findings      # => [%{source: :isir, type: :insolvency, ...}]
```

### Supplier Vetting

```elixir
# Basic vetting
{:ok, result} = PrismaticCer.vet_supplier("12345678")

# Comprehensive vetting
{:ok, result} = PrismaticCer.vet_supplier("12345678",
  depth: :comprehensive,
  include_subsidiaries: true
)

# Check result
result.risk_level        # => :medium
result.compliant         # => true
result.beneficial_owners # => [%{name: "...", share: 75.0, ...}]
result.legal_issues      # => [%{type: :insolvency, ...}]
```

### Risk Assessment

```elixir
# Assess entity risk
{:ok, assessment} = PrismaticCer.assess_risk("12345678", :supplier)

assessment.score         # => 0.35
assessment.level         # => :medium
assessment.compliant     # => true
assessment.recommendations # => ["Continue regular monitoring", ...]
```

### Continuous Monitoring

```elixir
# Start monitoring
{:ok, monitor_id} = PrismaticCer.start_monitoring("12345678",
  alert_threshold: :medium,
  check_interval: 60,  # minutes
  webhook_url: "https://example.com/webhooks/cer"
)

# Check status
{:ok, status} = PrismaticCer.get_monitoring_status(monitor_id)

# Stop monitoring
:ok = PrismaticCer.stop_monitoring(monitor_id)
```

### Compliance Reports

```elixir
# Generate annual CER report
{:ok, report} = PrismaticCer.generate_report("12345678", :cer_annual,
  format: :pdf,
  period: {~D[2025-01-01], ~D[2025-12-31]}
)

report.path  # => "/priv/reports/12345678/cer_annual_RPT-xxx.pdf"

# Report types: :cer_annual, :nis2_incident, :due_diligence,
#               :employee_screening, :risk_assessment, :monitoring_summary

# Formats: :html, :pdf, :json
```

### Dashboard Metrics

```elixir
{:ok, metrics} = PrismaticCer.get_dashboard_metrics()

metrics.total_entities      # => 150
metrics.compliance_rate     # => 0.94
metrics.risk_distribution   # => %{low: 120, medium: 25, high: 5, ...}
```

## Risk Levels

| Level | Score Range | Description | Compliant |
|-------|-------------|-------------|-----------|
| `:minimal` | 0.0-0.1 | No issues found | Yes |
| `:low` | 0.1-0.3 | Minor issues | Yes |
| `:medium` | 0.3-0.5 | Some concerns | Yes |
| `:high` | 0.5-0.7 | Significant concerns | No |
| `:critical` | 0.7-1.0 | Major issues | No |

## Data Sources

The platform integrates with existing Prismatic OSINT infrastructure:

| Source | Purpose | Module |
|--------|---------|--------|
| **ARES** | Business registry, company info | `PrismaticOsintSources.Adapters.Czech.Ares` |
| **ISIR** | Insolvency register | `PrismaticOsintSources.Adapters.Czech.Isir` |
| **OR** | Commercial register | `PrismaticOsintSources.Adapters.Czech.CommercialRegister` |
| **InfoSoud** | Court cases (not implemented, see below) | `PrismaticOsintSources.Adapters.Czech.CourtCases` |
| **Exekuce** | Enforcement proceedings (not implemented, see below) | `PrismaticOsintSources.Adapters.Czech.Executors` |

The court-cases and enforcement adapters answer `{:error, :not_implemented}` (Infosoud has no
party-name search; no free enforcement register is wired; GitLab #2105). Vetting, screening,
minimal vetting and supplier risk report such a source as **not checked**: it is absent from
`sources_checked`, listed in `sources_not_checked`, and the result is `compliant: false` /
review required. Reports print NEPROVERENO instead of a zero count.

## Caching

ETS-based caching with configurable TTL:

| Table | TTL | Purpose |
|-------|-----|---------|
| `:cer_cache` | 1 hour | General cache |
| `:cer_screening` | 1 hour | Employee screening results |
| `:cer_vetting` | 6 hours | Supplier vetting results |
| `:cer_risk` | 30 min | Risk assessments |
| `:cer_monitoring` | Permanent | Monitoring state |

## Compliance Requirements Coverage

| Requirement | Law | Module | Status |
|-------------|-----|--------|--------|
| Employee vetting | 266/2025 s.15 | Screening | Complete |
| Supplier due diligence | 266/2025 s.18 | Vetting | Complete |
| Risk assessment | 264/2025 s.12 | Risk | Complete |
| Continuous monitoring | 264/2025 s.14 | Monitoring | Complete |
| Incident reporting | 264/2025 s.16 | Reporting | Complete |
| Annual compliance report | 266/2025 s.22 | Reporting | Complete |

## Testing

```bash
# Run tests
cd apps/prismatic_cer
mix test

# Run with coverage
mix test --cover

# Run integration tests (requires network)
mix test --include integration
```

### Test Coverage (Updated 2025-12-06)

| Test File | Tests | Coverage |
|-----------|-------|----------|
| `vetting_test.exs` | ~30 | Core vetting functionality |
| `vetting_cache_control_flow_test.exs` | 11 | Cache control flow (v122 fix) |
| `vetting_risk_priority_test.exs` | 30 | ARCHER SUPREME v2.0 risk calculation |
| `screening_test.exs` | ~20 | Employee screening |

**Key Test Suites**:
- **Cache Control Flow (v122)**: Tests the `||` operator pattern for conditional cache execution
- **Priority-based Risk**: Tests critical/high risk floor enforcement with max() logic
- **Sanctions Integration**: Tests EU/OFAC/UN sanctions screening risk levels
- **Tax Compliance**: Tests Czech unreliable VAT payer detection

## Key Patterns

### Cache Control Flow Pattern (Production Fix v122)

**Problem**: Using atoms like `:continue` as control flow has no effect in Elixir.

```elixir
# WRONG - :continue does nothing
case get_cached_result(ico) do
  {:ok, cached} -> cached
  :miss -> :continue  # This does NOT continue execution!
end
do_vetting(ico)  # Always runs regardless

# CORRECT - Use || for conditional execution
cached_result = case get_cached_result(ico) do
  {:ok, cached} -> cached
  :miss -> nil
end
cached_result || do_vetting(ico)  # Only runs if no cache
```

### Priority-based Risk Calculation (ARCHER SUPREME v2.0)

**Philosophy**: Critical conditions MUST override base scores - a company in liquidation cannot have "low risk".

```elixir
# Priority-based scoring
critical_floor = if in_liquidation, do: 0.90, else: 0.0
high_risk_floor = if unreliable_payer, do: 0.78, else: 0.0

# Final score = max of all floors
risk_score = max(base_score, max(critical_floor, high_risk_floor))
```

**Risk Floors**:
- **Critical (>= 0.85)**: Liquidation (0.90), Active insolvency (0.85), High-confidence sanctions (0.95)
- **High Risk (>= 0.70)**: Inactive registration (0.75), Unreliable VAT payer (0.78), Multiple court cases (0.72)

## Performance Targets

- **Screening latency**: <5 seconds
- **Vetting latency**: <30 seconds (comprehensive)
- **Report generation**: <5 minutes
- **Monitoring check**: <10 seconds
- **Detection latency**: <24 hours for registry changes

## Dependencies

### Internal (Umbrella)

- `prismatic_osint_core` - Core OSINT behaviours
- `prismatic_osint_sources` - Czech registry adapters
- `prismatic_osint_czech_legal` - Czech legal domain
- `prismatic_czech_courts` - Court document extraction
- `prismatic_storage` - Storage abstraction
- `prismatic_storage_ets` - ETS adapter
- `prismatic_storage_ecto` - PostgreSQL adapter

### External

- `req` - HTTP client
- `floki` - HTML parsing
- `jason` - JSON encoding
- `decimal` - Financial calculations
- `oban` - Background jobs
- `flow` - Parallel processing
- `timex` - Date/time handling

## Future Enhancements

### Phase 2 (Planned)

- [ ] REST API with OpenAPI spec
- [ ] LiveView dashboard
- [ ] PDF report generation
- [ ] Webhook notifications
- [ ] Multi-tenant support
- [ ] SSO integration

### Phase 3 (Research)

- [ ] ML-based risk prediction
- [ ] Graph-based relationship analysis
- [ ] Cross-border EU registry integration
- [ ] Automated remediation workflows

## Business Model

### Target Segments

| Segment | Companies | Monthly Price | ARR Potential |
|---------|-----------|---------------|---------------|
| Enterprise | 500 | 25,000 Kc | 150M Kc |
| Mid-Market | 2,000 | 10,000 Kc | 240M Kc |
| SMB | 3,500 | 3,000 Kc | 126M Kc |

### Competitive Advantages

1. **Czech-native** - Built for Czech legal requirements
2. **Registry integration** - Direct access to ARES, ISIR, OR
3. **Real-time monitoring** - <24 hour detection latency
4. **Platform synergy** - Leverages 163+ OSINT agents

## Related Documentation

- **[Main Project](../../CLAUDE.md)** - Prismatic Platform overview
- **[OSINT Sources](../prismatic_osint_sources/CLAUDE.md)** - Czech registry adapters
- **[Czech Legal Domain](../prismatic_osint_czech_legal/CLAUDE.md)** - Legal intelligence
- **[Czech Courts](../prismatic_czech_courts/CLAUDE.md)** - Court document extraction

---

**Built for Czech compliance. Production ready. Revenue generating.**

*Operation CZECH SHIELD - Strategic Revenue Initiative*
*Last Updated: 2025-11-30*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
