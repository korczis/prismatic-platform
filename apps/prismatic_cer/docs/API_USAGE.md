# CER REST API Usage Guide

**Version**: 2.0.0
**Base URL**: `/api/cer`
**Authentication**: X-API-Key header required

## Overview

The CER (Critical Entity Resilience) API provides compliance operations for Czech critical infrastructure operators under Law 266/2025 Sb. and Law 264/2025 Sb. (NIS2 transposition).

## Authentication

All endpoints require API key authentication via the `X-API-Key` header:

```bash
curl -X POST https://api.example.com/api/cer/screen \
  -H "Content-Type: application/json" \
  -H "X-API-Key: ***REMOVED***" \
  -d '{"name": "Jan Novak"}'
```

### Obtaining API Keys

Contact your administrator to obtain API keys. Keys are scoped to specific operations:

| Scope | Description |
|-------|-------------|
| `screen` | Employee screening operations |
| `vet` | Supplier vetting operations |
| `report` | Report generation |
| `admin` | Administrative operations |
| `read` | Read-only access |
| `write` | Write access |

## Rate Limits

Endpoints have per-minute rate limits:

| Endpoint | Rate Limit |
|----------|------------|
| `POST /api/cer/screen` | 100/min |
| `POST /api/cer/screen/batch` | 10/min |
| `POST /api/cer/vet` | 50/min |
| `POST /api/cer/reports` | 20/min |
| `GET /api/cer/health` | 1000/min |

Rate limit headers are included in all responses:
- `X-RateLimit-Limit`: Maximum requests allowed
- `X-RateLimit-Remaining`: Requests remaining in window
- `X-RateLimit-Reset`: Unix timestamp when window resets

## Endpoints

### Employee Screening

#### Screen Employee

Screen an employee for CER compliance.

```http
POST /api/cer/screen
Content-Type: application/json
X-API-Key: ***REMOVED***

{
  "name": "Jan Novak",
  "birth_date": "1985-03-15",
  "position": "IT Administrator",
  "access_level": "critical",
  "email": "jan.novak@company.cz",
  "ico": "12345678"
}
```

**Response:**

```json
{
  "id": "SCR-20251208-123456",
  "name": "Jan Novak",
  "risk_score": 25.0,
  "epistemic_score": 25,
  "risk_level": "low",
  "compliant": true,
  "confidence_level": 0.87,
  "findings": [],
  "sources_checked": ["ares", "isir", "court_cases", "executors"],
  "metadata": {},
  "screened_at": "2025-12-08T10:30:00Z"
}
```

#### Batch Screen Employees

Screen multiple employees in a single operation.

```http
POST /api/cer/screen/batch
Content-Type: application/json
X-API-Key: ***REMOVED***

{
  "employees": [
    {"name": "Jan Novak", "position": "IT Administrator"},
    {"name": "Marie Svobodova", "position": "HR Manager"}
  ],
  "options": {
    "max_concurrency": 5
  }
}
```

**Response:**

```json
{
  "results": [
    {"id": "SCR-...", "name": "Jan Novak", "risk_level": "low", ...},
    {"id": "SCR-...", "name": "Marie Svobodova", "risk_level": "minimal", ...}
  ],
  "summary": {
    "total": 2,
    "compliant": 2,
    "non_compliant": 0,
    "errors": 0
  }
}
```

#### Get Screening Result

Retrieve a previously completed screening result.

```http
GET /api/cer/screenings/{id}
X-API-Key: ***REMOVED***
```

### Supplier Vetting

#### Vet Supplier

Vet a supplier for CER compliance by ICO.

```http
POST /api/cer/vet
Content-Type: application/json
X-API-Key: ***REMOVED***

{
  "ico": "12345678",
  "include_subsidiaries": true
}
```

**Response:**

```json
{
  "ico": "12345678",
  "company_name": "Example s.r.o.",
  "risk_score": 0.25,
  "risk_level": "low",
  "compliant": true,
  "legal_form": "s.r.o.",
  "status": "active",
  "founded": "2010-05-15",
  "address": "Karlova 123, Praha 1, 110 00",
  "beneficial_owners": [
    {
      "name": "Jan Novak",
      "nationality": "CZ",
      "ownership_percentage": 75.0,
      "control_type": "direct",
      "pep_status": false,
      "sanctions_status": false
    }
  ],
  "legal_issues": [],
  "financial_health": {
    "credit_score": 75,
    "debt_ratio": 0.35,
    "revenue_trend": "stable"
  },
  "sources_checked": ["ares", "justice", "isir", "court_cases"],
  "recommendations": ["Continue regular monitoring"],
  "vetted_at": "2025-12-08T10:30:00Z"
}
```

#### Get Vetting Result

Retrieve a previously completed vetting result by ICO or vetting ID.

```http
GET /api/cer/vettings/{ico_or_id}
X-API-Key: ***REMOVED***
```

Supports both:
- ICO format: 8 digits (e.g., `12345678`)
- Vetting ID format: `VET-YYYYMMDD-NNNNNN` (e.g., `VET-20251208-845410`)

### Risk Assessment

#### Assess Risk

Perform risk assessment for an entity.

```http
POST /api/cer/risk
Content-Type: application/json
X-API-Key: ***REMOVED***

{
  "identifier": "12345678",
  "entity_type": "supplier"
}
```

**Response:**

```json
{
  "score": 0.35,
  "level": "medium",
  "compliant": true,
  "factors": [
    {
      "name": "financial_stability",
      "weight": 0.3,
      "value": 0.8,
      "impact": "positive"
    }
  ],
  "recommendations": [
    "Continue regular monitoring",
    "Review subsidiary relationships"
  ],
  "assessed_at": "2025-12-08T10:30:00Z"
}
```

### Compliance Reports

#### Generate Report

Generate a CER compliance report.

```http
POST /api/cer/reports
Content-Type: application/json
X-API-Key: ***REMOVED***

{
  "ico": "12345678",
  "type": "cer_annual",
  "format": "pdf",
  "period": {
    "start": "2025-01-01",
    "end": "2025-12-31"
  }
}
```

**Report Types:**
- `cer_annual` - Annual CER compliance report (Law 266/2025 s.22)
- `nis2_incident` - NIS2 incident report (Law 264/2025 s.16)
- `due_diligence` - Due diligence documentation
- `employee_screening` - Employee screening summary
- `risk_assessment` - Risk assessment report
- `monitoring_summary` - Monitoring summary

**Formats:**
- `json` - JSON data
- `pdf` - PDF document
- `html` - HTML document
- `xml` - XML data
- `csv` - CSV data

**Response:**

```json
{
  "id": "RPT-20251208-123456",
  "entity_id": "12345678",
  "type": "cer_annual",
  "format": "pdf",
  "status": "completed",
  "generated_at": "2025-12-08T10:30:00Z",
  "period_from": "2025-01-01",
  "period_to": "2025-12-31",
  "path": "/reports/12345678/RPT-20251208-123456.pdf",
  "metadata": {}
}
```

#### List Reports

List all reports for an entity.

```http
GET /api/cer/reports?ico=12345678&type=cer_annual&limit=20&page=1
X-API-Key: ***REMOVED***
```

**Response:**

```json
{
  "reports": [...],
  "total": 15,
  "page": 1
}
```

#### Get Report

Get a specific report by ID.

```http
GET /api/cer/reports/{id}
X-API-Key: ***REMOVED***
```

#### Get Report Status

Check the status of a report generation.

```http
GET /api/cer/reports/{id}/status
X-API-Key: ***REMOVED***
```

**Response:**

```json
{
  "id": "RPT-20251208-123456",
  "status": "generating",
  "progress": 65,
  "estimated_completion": "2025-12-08T10:35:00Z",
  "error": null
}
```

#### Download Report

Download a report in a specific format.

```http
GET /api/cer/reports/{id}/download/{format}
X-API-Key: ***REMOVED***
```

Formats: `pdf`, `html`, `json`, `xml`, `csv`

#### Delete Report

Delete a specific report.

```http
DELETE /api/cer/reports/{id}
X-API-Key: ***REMOVED***
```

### System Health

#### Health Check

Check CER system health.

```http
GET /api/cer/health
X-API-Key: ***REMOVED***
```

**Response:**

```json
{
  "status": "healthy",
  "version": "2.0.0",
  "services": {
    "screening": "operational",
    "vetting": "operational",
    "monitoring": "operational",
    "reporting": "operational"
  },
  "uptime_seconds": 86400,
  "timestamp": "2025-12-08T10:30:00Z"
}
```

## Error Handling

### Error Response Format

All errors return a JSON response with the following structure:

```json
{
  "error": "Error Type",
  "message": "Human-readable error message",
  "code": "CER_ERR_001"
}
```

### Error Codes

| Code | HTTP Status | Description |
|------|-------------|-------------|
| `CER_AUTH_001` | 401 | Missing or invalid API key |
| `CER_AUTH_002` | 403 | Insufficient permissions |
| `CER_RATE_001` | 429 | Rate limit exceeded |
| `CER_VAL_001` | 400 | Invalid request parameters |
| `CER_VAL_002` | 400 | Invalid ICO format |
| `CER_NOT_001` | 404 | Resource not found |
| `CER_INT_001` | 500 | Internal server error |

### Rate Limit Error

When rate limit is exceeded:

```json
{
  "error": "Too Many Requests",
  "message": "Rate limit exceeded. Please retry after 45 seconds.",
  "code": "CER_RATE_001",
  "retry_after": 45
}
```

The `Retry-After` header is also included.

## Risk Levels

| Level | Score Range | Compliant | Description |
|-------|-------------|-----------|-------------|
| `minimal` | 0.0 - 0.1 | Yes | No issues found |
| `low` | 0.1 - 0.3 | Yes | Minor issues |
| `medium` | 0.3 - 0.5 | Yes | Some concerns |
| `high` | 0.5 - 0.7 | No | Significant concerns |
| `critical` | 0.7 - 1.0 | No | Major issues |

## Data Sources

The API integrates with Czech registries:

| Source | Description |
|--------|-------------|
| ARES | Business registry |
| ISIR | Insolvency register |
| OR (Justice) | Commercial register |
| InfoSoud | Court cases |
| Exekuce | Enforcement proceedings |

## cURL Examples

### Screen an Employee

```bash
curl -X POST https://api.example.com/api/cer/screen \
  -H "Content-Type: application/json" \
  -H "X-API-Key: ***REMOVED***" \
  -d '{
    "name": "Jan Novak",
    "birth_date": "1985-03-15",
    "position": "IT Administrator",
    "access_level": "critical"
  }'
```

### Vet a Supplier

```bash
curl -X POST https://api.example.com/api/cer/vet \
  -H "Content-Type: application/json" \
  -H "X-API-Key: ***REMOVED***" \
  -d '{
    "ico": "12345678",
    "include_subsidiaries": true
  }'
```

### Generate Annual Report

```bash
curl -X POST https://api.example.com/api/cer/reports \
  -H "Content-Type: application/json" \
  -H "X-API-Key: ***REMOVED***" \
  -d '{
    "ico": "12345678",
    "type": "cer_annual",
    "format": "pdf",
    "period": {
      "start": "2025-01-01",
      "end": "2025-12-31"
    }
  }'
```

## OpenAPI Specification

The complete OpenAPI 3.0 specification is available at:

- JSON: `GET /api/openapi`
- Swagger UI: `GET /swaggerui`

---

**Built for Czech compliance. Production ready.**

*CER API v2.0.0 - Critical Entity Resilience*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
