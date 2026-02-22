# Prismatic CER - Technical Specification Sheet

## Platform Overview

**Version**: 2.0.0 (Production Ready)
**Architecture**: Elixir/OTP Umbrella Application
**Deployment**: Cloud-native, EU data residency

---

## Core Capabilities

### 1. Employee Screening

**API Endpoint**: `PrismaticCer.screen_employee/1`

**Input Parameters**:
```elixir
%{
  name: String.t(),           # Required - Full name
  birth_date: Date.t(),       # Optional - Date of birth
  email: String.t(),          # Optional - For OSINT digital profile
  position: String.t(),       # Optional - Job position for risk weighting
  ico: String.t(),            # Optional - Employer ICO for context
  access_level: atom()        # Optional - :standard | :elevated | :critical
}
```

**Output**:
```elixir
%{
  id: "SCR-20251208-123456",
  name: "Jan Novak",
  screened_at: ~U[2025-12-08 10:30:00Z],
  risk_score: 0.35,
  risk_level: :medium,        # :minimal | :low | :medium | :high | :critical
  compliant: true,
  findings: [...],
  sources_checked: [:isir, :court_cases, :executors, :ares, ...],
  epistemic_score: 35,        # 0-100 scale (10x more granular)
  confidence_level: 0.87,
  priority_triggers: %{...}   # Audit trail for priority conditions
}
```

**Data Sources Checked**:
- ISIR (Insolvency Register)
- InfoSoud (Court Cases - Civil & Criminal)
- Centralni evidence exekuci (Execution Register)
- ARES (Business connections)
- OSINT Digital Profile (breach exposure, dark web, email risk)
- OSINT Technical Security (password intelligence, account correlation)
- OSINT Legal/Economic Risk (entity connections, media exposure)
- OSINT Supplier Risk (company affiliations, outsourcing patterns)

**Performance**:
- Latency: <5 seconds typical
- Batch processing: 10 concurrent screenings default
- Cache TTL: 1 hour

---

### 2. Supplier Vetting

**API Endpoint**: `PrismaticCer.vet_supplier/2`

**Input Parameters**:
```elixir
ico = "12345678"
opts = [
  include_subsidiaries: true,  # Include subsidiary analysis
  force_refresh: false         # Bypass cache
]
```

**Output**:
```elixir
%{
  id: "VET-20251208-654321",
  ico: "12345678",
  company_name: "Acme s.r.o.",
  vetted_at: ~U[2025-12-08 10:35:00Z],
  risk_score: 0.42,
  risk_level: :medium,
  compliant: true,
  company_info: %{
    legal_form: "s.r.o.",
    address: %{full_address: "..."},
    registration_date: ~D[2010-05-15],
    status: "AKTIVNI"
  },
  beneficial_owners: [
    %{name: "Jan Novak", ownership_percentage: 75.0, verified: true, pep: false}
  ],
  nominee_risk_assessment: %{...},
  financial_health: %{share_capital: 200000, capital_adequate: true},
  legal_issues: [...],
  sources_checked: [:ares, :isir, :commercial_register, :court_cases,
                    :executors, :eu_sanctions, :ofac_sanctions, :un_sanctions,
                    :tax_authority_unreliable_payer]
}
```

**Data Sources Checked**:
- ARES (Company information)
- ISIR (Insolvency Register)
- Obchodni rejstrik (Commercial Register - beneficial owners)
- InfoSoud (Court cases)
- Centralni evidence exekuci (Executions)
- Financial statements (when available)
- EU Sanctions List
- OFAC SDN List
- UN Sanctions List
- Czech Tax Authority (Unreliable VAT payer)

**Performance**:
- Latency: <30 seconds typical
- Cache TTL: 6 hours
- Timeout protection: 30 seconds with partial result fallback

---

### 3. Risk Assessment Engine

**Risk Score Calculation**:
- Base Score: Weighted average of risk factors
- Priority Floors: Critical/High conditions override base scores

**Priority System**:

| Priority | Risk Level | Conditions | Score Floor |
|----------|------------|------------|-------------|
| P1 Critical | >= 0.85 | Liquidation, Active insolvency, Sanctions hit | 0.85-0.95 |
| P2 High | >= 0.70 | Inactive status, Unreliable VAT payer, Multiple court cases | 0.70-0.78 |
| Base | Variable | Weighted factor calculation | 0.0-1.0 |

**Risk Levels**:
| Level | Score Range | Compliance |
|-------|-------------|------------|
| `:minimal` | 0.0-0.1 | Compliant |
| `:low` | 0.1-0.3 | Compliant |
| `:medium` | 0.3-0.5 | Compliant |
| `:high` | 0.5-0.7 | Non-Compliant |
| `:critical` | 0.7-1.0 | Non-Compliant |

---

### 4. Continuous Monitoring

**API Endpoint**: `PrismaticCer.start_monitoring/2`

**Capabilities**:
- ISIR change detection
- Commercial register updates
- Court case filings
- Execution proceedings
- Configurable alert thresholds
- Webhook notifications

**Configuration**:
```elixir
{:ok, monitor_id} = PrismaticCer.start_monitoring("12345678",
  alert_threshold: :medium,    # Trigger alerts at this risk level
  check_interval: 60,          # Minutes between checks
  webhook_url: "https://..."   # Alert destination
)
```

**Detection Latency**: <24 hours for registry changes

---

### 5. Compliance Reporting

**Report Types**:
- `:cer_annual` - Annual CER compliance report (Law 266/2025 s.22)
- `:nis2_incident` - NIS2 incident report (Law 264/2025 s.16)
- `:due_diligence` - Supplier due diligence report
- `:employee_screening` - Employee screening summary
- `:risk_assessment` - Comprehensive risk assessment
- `:monitoring_summary` - Monitoring activity summary

**Output Formats**: HTML, PDF, JSON

**Compliance Coverage**:
| Requirement | Law Reference | Module |
|-------------|---------------|--------|
| Employee vetting | 266/2025 s.15 | Screening |
| Supplier due diligence | 266/2025 s.18 | Vetting |
| Risk assessment | 264/2025 s.12 | Risk |
| Continuous monitoring | 264/2025 s.14 | Monitoring |
| Incident reporting | 264/2025 s.16 | Reporting |
| Annual compliance report | 266/2025 s.22 | Reporting |

---

## Integration Options

### REST API

**Authentication**: API key (header: `X-API-Key`)

**Endpoints**:
```
POST /api/v1/screening
POST /api/v1/vetting
GET  /api/v1/screening/:id
GET  /api/v1/vetting/:id
POST /api/v1/monitoring/start
POST /api/v1/monitoring/stop
GET  /api/v1/reports/:type/:entity_id
```

**Rate Limits**:
| Tier | Requests/minute | Batch size |
|------|-----------------|------------|
| Starter | 10 | 5 |
| SMB | 30 | 25 |
| Mid-Market | 100 | 100 |
| Enterprise | Unlimited | 500 |

### Webhook Notifications

**Events**:
- `screening.completed`
- `vetting.completed`
- `monitoring.alert`
- `risk.threshold_exceeded`

**Payload Example**:
```json
{
  "event": "monitoring.alert",
  "timestamp": "2025-12-08T10:45:00Z",
  "entity_id": "12345678",
  "alert_type": "insolvency_filing",
  "risk_level": "high",
  "details": {...}
}
```

### SSO Integration

**Supported Protocols**: SAML 2.0, OpenID Connect

**Identity Providers**: Azure AD, Okta, Google Workspace, custom SAML

---

## Data Architecture

### Caching (ETS)

| Table | TTL | Purpose |
|-------|-----|---------|
| `:cer_cache` | 1 hour | General cache |
| `:cer_screening` | 1 hour | Screening results |
| `:cer_vetting` | 6 hours | Vetting results |
| `:cer_risk` | 30 minutes | Risk assessments |
| `:cer_monitoring` | Permanent | Monitoring state |

### Persistence (PostgreSQL)

- Screening results with full audit trail
- Vetting results with beneficial ownership history
- Monitoring events and alerts
- Compliance reports archive

### Data Residency

- All data stored in EU (Czech Republic preferred)
- No data transfer outside EU
- Encrypted at rest (AES-256)
- Encrypted in transit (TLS 1.3)

---

## Security

### Authentication & Authorization

- API key authentication for programmatic access
- SSO for web dashboard
- Role-based access control (RBAC)
- Multi-factor authentication (MFA) optional

### Audit Trail

- Every action logged with timestamp and user
- Immutable audit log
- Exportable for regulatory inspection
- 7-year retention (configurable)

### Compliance Certifications

- GDPR compliant
- ISO 27001 (in progress)
- SOC 2 Type II (planned)

---

## Performance Targets

| Operation | Target | P95 |
|-----------|--------|-----|
| Employee Screening | <5s | <10s |
| Supplier Vetting | <30s | <60s |
| Report Generation | <5min | <10min |
| Monitoring Check | <10s | <30s |
| API Response | <500ms | <2s |

---

## Dependencies

### Internal (Umbrella)

- `prismatic_osint_core` - Core OSINT behaviors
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

---

## Deployment Requirements

### Minimum Requirements

| Resource | Specification |
|----------|---------------|
| CPU | 4 cores |
| RAM | 8 GB |
| Storage | 100 GB SSD |
| Network | 100 Mbps |
| Database | PostgreSQL 14+ |

### Recommended (Production)

| Resource | Specification |
|----------|---------------|
| CPU | 8+ cores |
| RAM | 32 GB |
| Storage | 500 GB SSD |
| Network | 1 Gbps |
| Database | PostgreSQL 15+ with replication |

### Supported Platforms

- Kubernetes (Helm charts provided)
- Docker Compose
- Fly.io
- AWS ECS
- Azure Container Apps

---

## Support & SLA

| Tier | Response Time | Availability |
|------|---------------|--------------|
| Starter | 48 hours (email) | 99% |
| SMB | 24 hours (email) | 99.5% |
| Mid-Market | 4 hours (priority) | 99.9% |
| Enterprise | 1 hour (dedicated) | 99.95% |

---

*Technical Specification v2.0.0*
*Last Updated: 2025-12-08*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
