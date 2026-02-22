# CER Production Guide

**Version**: 1.0.0
**Last Updated**: 2025-12-08
**Status**: PRODUCTION READY
**Classification**: ARCHER SUPREME VERIFIED

---

## Overview

The CER (Critical Entity Resilience) compliance platform is a production-ready solution enabling Czech companies to comply with:

- **Law 266/2025 Sb.** - Critical infrastructure protection (CER)
- **Law 264/2025 Sb.** - Cybersecurity requirements (NIS2 transposition)

### Target Market

- **Primary**: 500-6,000 Czech critical infrastructure operators
- **Sectors**: Energy, transport, banking, healthcare, digital infrastructure
- **Compliance Deadline**: November 2025 (mandatory)
- **Penalty**: Up to 50M CZK or 1.5% annual revenue

---

## Quick Start

### 1. Start the Server

```bash
cd /Users/korczis/dev/prismatic-platform

# Set API key
export CER_API_KEY="***REMOVED***"

# Start server
mix phx.server
```

### 2. Verify Health

```bash
curl http://localhost:4000/api/cer/health \
  -H "X-API-Key: $CER_API_KEY"
```

### 3. Screen an Employee

```bash
curl -X POST http://localhost:4000/api/cer/screen \
  -H "X-API-Key: $CER_API_KEY" \
  -H "Content-Type: application/json" \
  -d '{
    "name": "Jan Novak",
    "position": "IT Administrator",
    "access_level": "critical"
  }'
```

### 4. Vet a Supplier

```bash
curl -X POST http://localhost:4000/api/cer/vet \
  -H "X-API-Key: $CER_API_KEY" \
  -H "Content-Type: application/json" \
  -d '{
    "ico": "28433203"
  }'
```

---

## API Reference

### Authentication

All endpoints require authentication via one of:

| Method | Header | Example |
|--------|--------|---------|
| API Key | `X-API-Key` | `X-API-Key: cer_prod_xxx` |
| Bearer | `Authorization` | `Authorization: Bearer xxx` |
| Basic | `Authorization` | `Authorization: Basic base64(user:pass)` |

### Endpoints

#### Health Check

```http
GET /api/cer/health
```

**Response**:
```json
{
  "status": "healthy",
  "services": {
    "ares": "ok",
    "isir": "ok",
    "database": "ok"
  },
  "checked_at": "2025-12-08T10:00:00Z"
}
```

#### Employee Screening

```http
POST /api/cer/screen
```

**Request**:
```json
{
  "name": "Jan Novak",
  "birth_date": "1985-03-15",
  "email": "jan.novak@company.cz",
  "position": "IT Administrator",
  "access_level": "critical",
  "ico": "12345678"
}
```

**Response**:
```json
{
  "id": "SCR-20251208-123456",
  "name": "Jan Novak",
  "screened_at": "2025-12-08T10:00:00Z",
  "risk_score": 0.17,
  "risk_level": "low",
  "compliant": true,
  "epistemic_score": 17,
  "confidence_level": 0.92,
  "findings": [],
  "sources_checked": [
    "isir", "court_cases", "executors", "ares",
    "osint_legal", "osint_economic", "osint_breach"
  ]
}
```

#### Batch Screening

```http
POST /api/cer/screen/batch
```

**Request**:
```json
{
  "employees": [
    {"name": "Jan Novak", "position": "CTO"},
    {"name": "Marie Svobodova", "position": "CFO"}
  ]
}
```

#### Get Screening by ID

```http
GET /api/cer/screenings/:id
```

#### Supplier Vetting

```http
POST /api/cer/vet
```

**Request**:
```json
{
  "ico": "28433203"
}
```

**Response**:
```json
{
  "id": "VET-20251208-123456",
  "ico": "28433203",
  "company_name": "CS Com Sys s.r.o.",
  "vetted_at": "2025-12-08T10:00:00Z",
  "risk_score": 0.024,
  "risk_level": "minimal",
  "compliant": true,
  "company_info": {
    "legal_form": "s.r.o.",
    "status": "AKTIVNI"
  },
  "beneficial_owners": [],
  "legal_issues": [],
  "sources_checked": [
    "ares", "isir", "commercial_register",
    "eu_sanctions", "ofac_sanctions", "un_sanctions",
    "tax_authority_unreliable_payer"
  ]
}
```

#### Get Vetting by ICO

```http
GET /api/cer/vettings/:ico
```

#### Risk Assessment

```http
POST /api/cer/risk
```

**Request**:
```json
{
  "entity_id": "28433203",
  "entity_type": "supplier"
}
```

#### Generate Report

```http
POST /api/cer/reports
```

**Request**:
```json
{
  "ico": "28433203",
  "type": "due_diligence",
  "format": "pdf",
  "period": {
    "start": "2025-01-01",
    "end": "2025-12-31"
  }
}
```

#### List Reports

```http
GET /api/cer/reports
```

#### Get Report

```http
GET /api/cer/reports/:id
```

#### Download Report

```http
GET /api/cer/reports/:id/download/:format
```

#### Dashboard Metrics

```http
GET /api/cer/metrics
```

**Response**:
```json
{
  "total_entities": 150,
  "compliance_rate": 0.94,
  "risk_distribution": {
    "minimal": 80,
    "low": 40,
    "medium": 20,
    "high": 8,
    "critical": 2
  },
  "recent_screenings": 45,
  "recent_vettings": 30
}
```

---

## Elixir API

### Employee Screening

```elixir
# Basic screening
{:ok, result} = PrismaticCer.screen_employee(%{
  name: "Jan Novak",
  birth_date: ~D[1985-03-15]
})

# Full screening with all options
{:ok, result} = PrismaticCer.screen_employee(%{
  name: "Jan Novak",
  birth_date: ~D[1985-03-15],
  email: "jan.novak@company.cz",
  position: "IT Administrator",
  access_level: :critical,
  ico: "12345678"
})

# Access results
result.risk_level      # => :low
result.epistemic_score # => 17
result.compliant       # => true
result.findings        # => [...]
```

### Supplier Vetting

```elixir
# Basic vetting
{:ok, result} = PrismaticCer.vet_supplier("28433203")

# Access results
result.risk_level        # => :minimal
result.risk_score        # => 0.024
result.compliant         # => true
result.beneficial_owners # => [...]
result.legal_issues      # => []
```

### Risk Assessment

```elixir
{:ok, assessment} = PrismaticCer.assess_risk("28433203", :supplier)

assessment.score         # => 0.024
assessment.level         # => :minimal
assessment.compliant     # => true
assessment.recommendations # => [...]
```

### Continuous Monitoring

```elixir
# Start monitoring
{:ok, monitor_id} = PrismaticCer.start_monitoring("28433203",
  alert_threshold: :medium,
  check_interval: 60,
  webhook_url: "https://example.com/webhooks/cer"
)

# Check status
{:ok, status} = PrismaticCer.get_monitoring_status(monitor_id)

# Stop monitoring
:ok = PrismaticCer.stop_monitoring(monitor_id)
```

### Compliance Reports

```elixir
# Generate CER annual report
{:ok, report} = PrismaticCer.generate_report("28433203", :cer_annual,
  format: :pdf,
  period: {~D[2025-01-01], ~D[2025-12-31]}
)

report.path  # => "/priv/reports/..."

# Report types:
# :cer_annual, :nis2_incident, :due_diligence,
# :employee_screening, :risk_assessment, :monitoring_summary
```

### Dashboard Metrics

```elixir
{:ok, metrics} = PrismaticCer.get_dashboard_metrics()

metrics.total_entities      # => 150
metrics.compliance_rate     # => 0.94
metrics.risk_distribution   # => %{low: 120, medium: 25, ...}
```

---

## OSINT Sources

### Czech Registry Sources

| Source | Module | Purpose |
|--------|--------|---------|
| ARES | `PrismaticOsintSources.Adapters.Czech.Ares` | Business registry |
| ISIR | `PrismaticOsintSources.Adapters.Czech.ISIR` | Insolvency register |
| Commercial Register | `PrismaticOsintSources.Adapters.Czech.CommercialRegister` | Company details |
| Court Cases | `PrismaticOsintSources.Adapters.Czech.CourtCases` | Court proceedings |
| Executors | `PrismaticOsintSources.Adapters.Czech.Executors` | Enforcement |

### Sanctions Lists

| Source | Endpoint | Cache TTL |
|--------|----------|-----------|
| EU Consolidated | webgate.ec.europa.eu | 24 hours |
| OFAC SDN | treasury.gov | 24 hours |
| UN Sanctions | scsanctions.un.org | 24 hours |

### OSINT Intelligence

| Category | Sources |
|----------|---------|
| Digital Profile | Breach exposure, Dark web signals, Email intelligence |
| Legal/Economic | Court cases, Insolvency, Executions, Entity connections |
| Technical Security | Password intelligence, Account correlation |
| Supply Chain | Supplier risk, Company affiliations |

---

## Risk Scoring

### Epistemic Scale (0-100)

| Score | Level | Description | Compliant |
|-------|-------|-------------|-----------|
| 0-10 | MINIMAL | No issues found | YES |
| 11-30 | LOW | Minor issues | YES |
| 31-50 | MEDIUM | Some concerns | YES |
| 51-70 | HIGH | Significant concerns | NO |
| 71-100 | CRITICAL | Major issues | NO |

### Priority-Based Risk Calculation

The system uses ARCHER SUPREME priority-based risk calculation:

**Priority 1 (Critical - Score >= 0.85)**:
- Company in liquidation (0.90)
- Active insolvency proceedings (0.85)
- Sanctions match with high confidence (0.95)
- Multiple critical legal issues (0.88)

**Priority 2 (High Risk - Score >= 0.70)**:
- Inactive registration status (0.75)
- Unreliable VAT payer (0.78)
- Multiple court cases (0.72)
- Criminal court ruling (0.78)

These conditions OVERRIDE base weighted scores to ensure critical issues are never diluted.

---

## Database Schema

### cer_screening_results

| Column | Type | Description |
|--------|------|-------------|
| id | string | Primary key (SCR-YYYYMMDD-XXXXXX) |
| name | string | Employee name |
| risk_score | float | 0.0-1.0 score |
| risk_level | string | minimal/low/medium/high/critical |
| compliant | boolean | Compliance status |
| epistemic_score | integer | 0-100 scale |
| findings | jsonb | Detailed findings |
| sources_checked | jsonb | List of sources |
| screened_at | timestamp | Screening time |

### cer_vetting_results

| Column | Type | Description |
|--------|------|-------------|
| id | string | Primary key (VET-YYYYMMDD-XXXXXX) |
| ico | string | Czech company ID (8 digits) |
| company_name | string | Company name |
| risk_score | float | 0.0-1.0 score |
| risk_level | string | minimal/low/medium/high/critical |
| compliant | boolean | Compliance status |
| beneficial_owners | jsonb | Ownership data |
| legal_issues | jsonb | Legal findings |
| sources_checked | jsonb | List of sources |
| vetted_at | timestamp | Vetting time |

---

## Performance Targets

| Metric | Target | Current |
|--------|--------|---------|
| Screening latency | <5 seconds | ~4 seconds |
| Vetting latency | <30 seconds | ~15 seconds |
| Report generation | <5 minutes | ~2 minutes |
| Monitoring check | <10 seconds | ~5 seconds |
| Detection latency | <24 hours | <6 hours |
| API uptime | 99.9% | - |

---

## Caching

ETS-based caching with configurable TTL:

| Table | TTL | Purpose |
|-------|-----|---------|
| `:cer_cache` | 1 hour | General cache |
| `:cer_screening` | 1 hour | Screening results |
| `:cer_vetting` | 6 hours | Vetting results |
| `:cer_risk` | 30 min | Risk assessments |
| `:cer_monitoring` | Permanent | Monitoring state |

---

## CLI Commands

### Mix Tasks

```bash
# Screen an employee
mix cer.screen "Jan Novak" --birth-date 1985-03-15

# Screen with JSON output
mix cer.screen "Jan Novak" --output json

# Batch screening from CSV
mix cer.screen --file employees.csv

# Vet a supplier
mix cer.vet 28433203

# Vet with comprehensive depth
mix cer.vet 28433203 --depth comprehensive

# Generate report
mix cer.report 28433203 --type due_diligence --format pdf

# Run demo
mix cer.demo

# Run demo playbook
mix cer.demo.playbook
```

---

## Compliance Coverage

| Requirement | Law Section | Module | Status |
|-------------|-------------|--------|--------|
| Employee vetting | 266/2025 s.15 | Screening | COMPLETE |
| Supplier due diligence | 266/2025 s.18 | Vetting | COMPLETE |
| Risk assessment | 264/2025 s.12 | Risk | COMPLETE |
| Continuous monitoring | 264/2025 s.14 | Monitoring | COMPLETE |
| Incident reporting | 264/2025 s.16 | Reporting | COMPLETE |
| Annual compliance report | 266/2025 s.22 | Reporting | COMPLETE |

---

## Troubleshooting

### Common Issues

**1. API returns 401 Unauthorized**
```bash
# Ensure API key is set
export CER_API_KEY="your-key"
curl -H "X-API-Key: $CER_API_KEY" ...
```

**2. Database connection failed**
```bash
# Check PostgreSQL is running
pg_isready

# Check database exists
psql -c "SELECT 1" prismatic_dev
```

**3. OSINT source timeout**
```elixir
# Sources return partial results on timeout
# Check individual source health
PrismaticCer.health_check()
```

**4. DuckDB lock conflict**
```bash
# Kill stray beam processes
pkill beam.smp
# Remove lock files
rm -f priv/*.duckdb.wal
```

---

## Security Considerations

1. **API Keys**: Always use strong, unique API keys in production
2. **Rate Limiting**: Configured per-endpoint to prevent abuse
3. **Data Encryption**: Sensitive data encrypted at rest
4. **Audit Logging**: All operations logged with timestamps
5. **Access Control**: Role-based access for dashboard
6. **GDPR Compliance**: Personal data handling compliant

---

## Support

- **Documentation**: `apps/prismatic_cer/CLAUDE.md`
- **API Reference**: This file
- **Demo Guide**: `apps/prismatic_cer/DEMO_GUIDE.md`
- **Playbook**: `apps/prismatic_cer/DEMO_PLAYBOOK.md`

---

**Built for Czech compliance. Production ready. Revenue generating.**

*Last Updated: 2025-12-08*
*Version: 1.0.0*
*Status: PRODUCTION READY*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
