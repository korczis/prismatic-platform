# Prismatic Platform - Complete API Reference

**Version**: 2.0.0 | **Last Updated**: 2025-12-26 | **OpenAPI**: Available at `/api/openapi`

---

## Table of Contents

1. [Overview](#overview)
2. [Authentication](#authentication)
3. [Rate Limiting](#rate-limiting)
4. [Error Handling](#error-handling)
5. [API Domains](#api-domains)
   - [Authentication API](#authentication-api)
   - [Investigations API](#investigations-api)
   - [CER Compliance API](#cer-compliance-api)
   - [OSINT Intelligence API](#osint-intelligence-api)
   - [Visitor Intelligence API](#visitor-intelligence-api)
   - [MCP Protocol API](#mcp-protocol-api)
   - [Agents API](#agents-api)
   - [Societies API](#societies-api)
   - [AutoEvolve API](#autoevolve-api)
   - [AutoHeal API](#autoheal-api)
   - [Knowledge Base API](#knowledge-base-api)
   - [System Health API](#system-health-api)

---

## Overview

The Prismatic Platform API provides programmatic access to all platform capabilities:

| Domain | Base Path | Description |
|--------|-----------|-------------|
| **Authentication** | `/api/auth` | JWT-based authentication for mobile/API clients |
| **Investigations** | `/api/investigations` | Due diligence and M&A investigations |
| **CER Compliance** | `/api/cer` | Critical Entity Resilience (Law 266/2025) |
| **OSINT** | `/api/osint` | Open-source intelligence operations |
| **Visitor Intelligence** | `/api/v1/visitors` | B2B visitor identification |
| **MCP** | `/mcp` | Model Context Protocol for AI integration |
| **Agents** | `/api/agents` | Multi-agent system management |
| **Societies** | `/api/societies` | Agent society coordination |
| **AutoEvolve** | `/api/autoevolve` | Autonomous self-evolution |
| **AutoHeal** | `/api/autoheal` | Self-healing capabilities |
| **Knowledge** | `/api/knowledge` | Knowledge base queries |
| **System** | `/api/health` | Health and metrics |

### Base URLs

```
Production:  https://prismatic-prod.fly.dev
Staging:     https://prismatic-staging.fly.dev
Development: http://localhost:4000
```

### Content Types

All endpoints accept and return JSON:

```
Content-Type: application/json
Accept: application/json
```

---

## Authentication

The platform supports multiple authentication methods:

### 1. JWT Bearer Token (Recommended for API clients)

```http
POST /api/auth/login
Content-Type: application/json

{
  "email": "user@example.com",
  "password": "your-password"
}
```

**Response:**
```json
{
  "token": "***REMOVED***",
  "refresh_token": "***REMOVED***",
  "user": {
    "id": "uuid",
    "email": "user@example.com",
    "name": "User Name",
    "role": "admin"
  }
}
```

**Using the token:**
```http
GET /api/investigations
Authorization: Bearer ***REMOVED***
```

### 2. API Key Authentication (For CER and service-to-service)

```http
GET /api/cer/health
X-API-Key: cer_live_xxxxxxxxxxxx
```

### 3. Session Cookie (For web browser clients)

The platform sets a session cookie `_prismatic_key` for authenticated web sessions.

### Token Refresh

```http
POST /api/auth/refresh
Content-Type: application/json

{
  "refresh_token": "***REMOVED***"
}
```

**Response:**
```json
{
  "token": "new_access_token..."
}
```

---

## Rate Limiting

Rate limits are applied per-endpoint and per-client:

| Endpoint Category | Limit | Window |
|-------------------|-------|--------|
| Public endpoints | 200 req | 60 sec |
| Authenticated API | 100 req | 60 sec |
| CER Screening | 100 req | 60 sec |
| CER Vetting | 50 req | 60 sec |
| CER Reports | 20 req | 60 sec |
| Visitor Intelligence | 1000 req | 60 sec |

**Rate Limit Headers:**
```http
X-RateLimit-Limit: 100
X-RateLimit-Remaining: 95
X-RateLimit-Reset: 1640995200
```

**Rate Limit Exceeded Response:**
```json
{
  "error": "Rate limit exceeded",
  "code": "RATE_LIMITED",
  "retry_after": 45
}
```

---

## Error Handling

All errors follow a consistent format:

```json
{
  "error": "Human-readable error message",
  "code": "MACHINE_READABLE_CODE",
  "details": {
    "field": "specific_field",
    "reason": "validation_error"
  }
}
```

### Standard HTTP Status Codes

| Code | Meaning | Description |
|------|---------|-------------|
| 200 | OK | Request successful |
| 201 | Created | Resource created |
| 400 | Bad Request | Invalid parameters |
| 401 | Unauthorized | Authentication required |
| 403 | Forbidden | Insufficient permissions |
| 404 | Not Found | Resource not found |
| 422 | Unprocessable Entity | Validation failed |
| 429 | Too Many Requests | Rate limit exceeded |
| 500 | Internal Server Error | Server error |

---

## API Domains

---

## Authentication API

**Base Path**: `/api/auth`

### POST /api/auth/login

Authenticate user and receive JWT tokens.

**Request:**
```json
{
  "email": "investigator@prismatic.com",
  "password": "password"
}
```

**Response (200 OK):**
```json
{
  "token": "***REMOVED***",
  "refresh_token": "***REMOVED***",
  "user": {
    "id": "550e8400-e29b-41d4-a716-446655440000",
    "email": "investigator@prismatic.com",
    "name": "Investigator",
    "role": "admin"
  }
}
```

**Response (401 Unauthorized):**
```json
{
  "error": "Invalid credentials"
}
```

### POST /api/auth/refresh

Refresh an expired access token.

**Request:**
```json
{
  "refresh_token": "***REMOVED***"
}
```

**Response (200 OK):**
```json
{
  "token": "new_access_token..."
}
```

### POST /api/auth/logout

Revoke current tokens and logout.

**Headers:**
```
Authorization: Bearer <token>
```

**Response (200 OK):**
```json
{
  "message": "Logged out successfully",
  "token_revoked": true
}
```

---

## Investigations API

**Base Path**: `/api/investigations`

### POST /api/investigations

Start a new due diligence investigation.

**Request:**
```json
{
  "subject": "REDACTED s.r.o."
}
```

Or structured:
```json
{
  "subject": {
    "name": "REDACTED s.r.o.",
    "ico": "24138819",
    "country": "CZ"
  }
}
```

**Response (201 Created):**
```json
{
  "investigation_id": "550e8400-e29b-41d4-a716-446655440000",
  "status": "running",
  "created_at": "2025-12-26T12:00:00Z"
}
```

### GET /api/investigations/:id

Get investigation status and findings.

**Response (200 OK - Completed):**
```json
{
  "investigation_id": "550e8400-e29b-41d4-a716-446655440000",
  "status": "completed",
  "subject": "REDACTED s.r.o.",
  "summary": {
    "recommendation": "conditional_go",
    "overall_risk": "medium",
    "confidence": 0.87,
    "findings_count": 5,
    "critical_flags_count": 1,
    "started_at": "2025-12-26T12:00:00Z",
    "completed_at": "2025-12-26T12:05:00Z",
    "duration_seconds": 300
  },
  "critical_flags": [
    {
      "id": "flag-123",
      "title": "Outstanding Tax Liability",
      "category": "financial",
      "risk_level": "high",
      "confidence": 0.95
    }
  ],
  "providers_used": ["ares", "justice_portal", "isir"]
}
```

**Response (200 OK - Running):**
```json
{
  "investigation_id": "550e8400-e29b-41d4-a716-446655440000",
  "status": "running",
  "message": "Investigation in progress. Findings will be available upon completion."
}
```

---

## CER Compliance API

**Base Path**: `/api/cer`
**Authentication**: `X-API-Key` header required

### POST /api/cer/screen

Screen an employee for CER compliance (Law 266/2025 Sb.).

**Request:**
```json
{
  "name": "Jan Novak",
  "birth_date": "1985-03-15",
  "position": "IT Administrator",
  "access_level": "critical",
  "email": "jan.novak@company.cz",
  "ico": "12345678"
}
```

**Response (200 OK):**
```json
{
  "id": "SCR-20251226-123456",
  "name": "Jan Novak",
  "risk_score": 25,
  "epistemic_score": 25,
  "risk_level": "low",
  "compliant": true,
  "confidence_level": 0.87,
  "findings": [
    {
      "source": "criminal_records",
      "type": "clear",
      "severity": "info",
      "description": "No criminal records found"
    }
  ],
  "sources_checked": ["criminal_records", "pep_lists", "sanctions"],
  "metadata": {},
  "screened_at": "2025-12-26T10:30:00Z"
}
```

### POST /api/cer/screen/batch

Batch screen multiple employees.

**Request:**
```json
{
  "employees": [
    {"name": "Jan Novak", "position": "IT Admin"},
    {"name": "Marie Svobodova", "position": "CFO"}
  ],
  "options": {
    "max_concurrency": 5
  }
}
```

**Response (200 OK):**
```json
{
  "results": [
    {"id": "SCR-001", "name": "Jan Novak", "compliant": true, "risk_level": "low"},
    {"id": "SCR-002", "name": "Marie Svobodova", "compliant": true, "risk_level": "minimal"}
  ],
  "summary": {
    "total": 2,
    "compliant": 2,
    "non_compliant": 0,
    "errors": 0
  }
}
```

### POST /api/cer/vet

Vet a supplier for CER compliance.

**Request:**
```json
{
  "ico": "12345678",
  "include_subsidiaries": true
}
```

**Response (200 OK):**
```json
{
  "ico": "12345678",
  "company_name": "Example s.r.o.",
  "risk_score": 0.25,
  "risk_level": "low",
  "compliant": true,
  "legal_form": "s.r.o.",
  "status": "active",
  "founded": "2015-01-15",
  "address": "Prague 1, Czech Republic",
  "beneficial_owners": [
    {
      "name": "John Doe",
      "stake_percentage": 75.0,
      "is_pep": false
    }
  ],
  "legal_issues": [],
  "financial_health": {
    "score": 0.85,
    "status": "healthy"
  },
  "sources_checked": ["ares", "isir", "justice_portal"],
  "recommendations": [],
  "vetted_at": "2025-12-26T10:30:00Z"
}
```

### POST /api/cer/risk

Assess risk for an entity.

**Request:**
```json
{
  "identifier": "12345678",
  "entity_type": "supplier"
}
```

**Response (200 OK):**
```json
{
  "score": 0.35,
  "level": "medium",
  "compliant": true,
  "factors": [
    {"name": "financial_stability", "impact": 0.1, "status": "positive"},
    {"name": "legal_history", "impact": 0.05, "status": "neutral"}
  ],
  "recommendations": [
    "Consider enhanced due diligence for critical contracts"
  ],
  "assessed_at": "2025-12-26T10:30:00Z"
}
```

### POST /api/cer/reports

Generate a compliance report.

**Request:**
```json
{
  "ico": "12345678",
  "type": "cer_annual",
  "format": "json",
  "period": {
    "start": "2025-01-01",
    "end": "2025-12-31"
  }
}
```

**Supported Report Types:**
- `cer_annual` - CER annual compliance report (Law 266/2025 s.22)
- `nis2_incident` - NIS2 incident report (Law 264/2025 s.16)
- `due_diligence` - Due diligence documentation
- `employee_screening` - Employee screening summary
- `risk_assessment` - Risk assessment report
- `monitoring_summary` - Monitoring summary

**Response (200 OK):**
```json
{
  "id": "RPT-20251226-123456",
  "entity_id": "12345678",
  "type": "cer_annual",
  "format": "json",
  "status": "completed",
  "generated_at": "2025-12-26T10:30:00Z",
  "period_from": "2025-01-01",
  "period_to": "2025-12-31",
  "content": {...},
  "metadata": {}
}
```

### GET /api/cer/reports

List all reports for an entity.

**Query Parameters:**
- `ico` (optional) - Filter by entity ICO
- `type` (optional) - Filter by report type
- `limit` (optional, default: 20, max: 100)
- `page` (optional, default: 1)

**Response (200 OK):**
```json
{
  "reports": [...],
  "total": 15,
  "page": 1
}
```

### GET /api/cer/reports/:id

Get a specific report.

### DELETE /api/cer/reports/:id

Delete a report.

### GET /api/cer/reports/:id/download/:format

Download report in specified format (pdf, html, json, xml, csv).

### GET /api/cer/health

Get CER system health status.

**Response (200 OK):**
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
  "timestamp": "2025-12-26T10:30:00Z"
}
```

---

## OSINT Intelligence API

**Base Path**: `/api/osint`

### GET /api/osint/reports

List OSINT reports.

### GET /api/osint/reports/:id

Get a specific OSINT report.

### POST /api/osint/analyze/:type

Start an OSINT analysis.

**Supported Types:**
- `email` - Email address investigation
- `domain` - Domain analysis
- `ip` - IP address lookup
- `phone` - Phone number analysis
- `social` - Social media profiling
- `bulk` - Bulk analysis

**Request:**
```json
{
  "target": "example@company.com",
  "options": {
    "depth": "comprehensive",
    "include_social": true
  }
}
```

### GET /api/osint/eu/providers

List EU OSINT providers.

### GET /api/osint/eu/providers/:id

Get provider details.

### POST /api/osint/eu/providers/:id/test

Test provider connectivity.

---

## Visitor Intelligence API

**Base Path**: `/api/v1/visitors`

### GET /api/v1/visitors

List recent visitors for authenticated customer.

**Query Parameters:**
- `limit` (optional, default: 50, max: 100)
- `offset` (optional, default: 0)

**Response (200 OK):**
```json
{
  "visitors": [
    {
      "session_id": "sess_abc123",
      "company": {
        "name": "Acme Corp",
        "domain": "acme.com",
        "industry": "Technology"
      },
      "location": {
        "city": "Prague",
        "country_code": "CZ"
      },
      "first_seen_at": "2025-12-26T09:00:00Z",
      "last_activity_at": "2025-12-26T10:30:00Z",
      "page_views": 12,
      "engagement_score": 0.85,
      "intent_classification": "high_intent",
      "role": "Decision Maker",
      "_confidence": 0.87
    }
  ],
  "pagination": {
    "limit": 50,
    "offset": 0,
    "total": 150
  },
  "_epistemic": {
    "status": "list_view",
    "disclaimer": "Summary data only. Individual visitor profiles may contain probabilistic inferences.",
    "timestamp": "2025-12-26T10:30:00Z"
  }
}
```

### GET /api/v1/visitors/:session_id

Get detailed visitor profile with epistemic metadata.

**Response (200 OK):**
```json
{
  "session_id": "sess_abc123",
  "fingerprint": "fp_xyz789",
  "company": {
    "name": "Acme Corp",
    "domain": "acme.com",
    "industry": "Technology",
    "employee_range": "100-500",
    "technologies": ["React", "Node.js"]
  },
  "location": {
    "city": "Prague",
    "region": "Prague",
    "country_code": "CZ",
    "timezone": "Europe/Prague"
  },
  "candidate": {
    "email": "j***@acme.com",
    "name": "J*** D***",
    "title": "VP of Engineering",
    "confidence": 0.72,
    "redacted": true,
    "redaction_reason": "Confidence below threshold"
  },
  "role_inference": {
    "status": "inferred",
    "primary_role": "Technical Decision Maker",
    "decision_authority": "high",
    "technical_depth": "expert",
    "buying_stage": "evaluation",
    "confidence": 0.85
  },
  "metrics": {
    "page_views": 12,
    "total_duration_ms": 450000,
    "engagement_score": 0.85,
    "intent_score": 0.78,
    "intent_classification": "high_intent"
  },
  "_epistemic": {
    "status": "inferred",
    "confidence": 0.85,
    "signal_strength": 0.8,
    "reasoning": ["Role signals: page patterns, time on pricing"],
    "pii_protection": {
      "applied": true,
      "threshold": 0.70,
      "method": "SafeCandidate"
    },
    "disclaimer": "PROBABILISTIC INFERENCE - Not verified identity. Data subject to GDPR Article 22.",
    "timestamp": "2025-12-26T10:30:00Z"
  }
}
```

### Beacon Endpoints (Public - No Auth)

#### GET /api/v1/visitor-intelligence/tracker.js

Serve the JavaScript tracker script.

#### POST /api/v1/visitor-intelligence/beacon

Receive tracking beacon data.

#### POST /api/v1/visitor-intelligence/fingerprint

Store fingerprint data.

---

## MCP Protocol API

**Base Path**: `/mcp`
**Authentication**: MCP API Key or development bypass

### GET /mcp/describe (or /mcp/manifest.json)

Get MCP manifest with capabilities.

**Response (200 OK):**
```json
{
  "name": "prismatic-mcp",
  "version": "1.0.0",
  "description": "Prismatic Platform MCP Server",
  "capabilities": {
    "tools": true,
    "resources": true,
    "prompts": true
  },
  "tools": [...]
}
```

### GET /mcp/state

Get current platform state.

**Query Parameters:**
- `scope` (optional) - State scope to retrieve

### GET /mcp/tools

List available MCP tools.

### POST /mcp/exec

Execute an MCP tool.

**Request:**
```json
{
  "tool": "code_search",
  "arguments": {
    "pattern": "defmodule.*Controller",
    "path": "apps/prismatic_web"
  }
}
```

### GET /mcp/events

Subscribe to MCP events (SSE).

### POST /mcp/jsonrpc

JSON-RPC 2.0 endpoint for MCP protocol.

**Request:**
```json
{
  "jsonrpc": "2.0",
  "id": 1,
  "method": "tools/list",
  "params": {}
}
```

### Blackboard Endpoints

#### POST /mcp/blackboard/put

Store data in blackboard.

#### GET /mcp/blackboard/get

Retrieve data from blackboard.

#### POST /mcp/blackboard/query

Query blackboard data.

### Agent Endpoints

#### POST /mcp/agent/invoke

Invoke a specific agent.

**Request:**
```json
{
  "agent": "code-reviewer",
  "task": "Review the authentication module",
  "context": {...}
}
```

#### GET /mcp/agent/list

List available agents.

---

## Agents API

**Base Path**: `/api/agents`

### GET /api/agents

List all registered agents.

**Query Parameters:**
- `classification` (optional) - Filter by classification
- `domain` (optional) - Filter by domain
- `search` (optional) - Search query

**Response (200 OK):**
```json
{
  "agents": [
    {
      "id": "archer-supreme",
      "name": "ARCHER SUPREME",
      "classification": "coordinator",
      "domain": "operations",
      "status": "active",
      "capabilities": ["investigation", "coordination", "supreme-authority"]
    }
  ],
  "total": 333
}
```

### GET /api/agents/:id

Get agent details.

### GET /api/agents/stats

Get agent statistics.

### GET /api/agents/classifications

Get agent classification taxonomy.

### GET /api/agents/health

Check agents system health.

---

## Societies API

**Base Path**: `/api/societies`

### GET /api/societies

List all societies.

### POST /api/societies

Create a new society.

**Request:**
```json
{
  "name": "Investigation Team Alpha",
  "description": "Due diligence investigation team",
  "agents": ["lead-investigator", "financial-analyst", "legal-expert"]
}
```

### GET /api/societies/:id

Get society details.

### PUT /api/societies/:id

Update society configuration.

### DELETE /api/societies/:id

Delete a society.

### GET /api/societies/:id/members

List society members.

### POST /api/societies/:id/members

Add member to society.

### DELETE /api/societies/:id/members/:agent_id

Remove member from society.

### POST /api/societies/:id/investigations

Start an investigation with the society.

### POST /api/societies/:id/runtime/start

Start society runtime.

### POST /api/societies/:id/runtime/stop

Stop society runtime.

### GET /api/societies/:id/runtime/status

Get society runtime status.

---

## AutoEvolve API

**Base Path**: `/api/autoevolve`

### GET /api/autoevolve/status

Get AutoEvolve system status.

**Response (200 OK):**
```json
{
  "status": "active",
  "generation": 4,
  "last_evolution": "2025-12-26T10:00:00Z",
  "improvements": 15,
  "quality_score": 100
}
```

### POST /api/autoevolve/evolve

Trigger evolution cycle.

**Request:**
```json
{
  "target": "quality_gates",
  "strategy": "genetic"
}
```

### POST /api/autoevolve/analyze

Analyze evolution opportunities.

### POST /api/autoevolve/mendelize

Apply Mendelian genetics patterns.

### POST /api/autoevolve/mycelialize

Propagate via mycelial network.

### POST /api/autoevolve/mega

Trigger mega-evolution cycle.

### GET /api/autoevolve/agents

List evolved agents.

### GET /api/autoevolve/trinity

Get Trinity Bridge validation status.

---

## AutoHeal API

**Base Path**: `/api/autoheal`

### GET /api/autoheal/health

Get AutoHeal system health.

### POST /api/autoheal/scan

Scan for issues.

**Request:**
```json
{
  "scope": "codebase",
  "depth": "comprehensive"
}
```

### POST /api/autoheal/fix

Apply fixes.

**Request:**
```json
{
  "issue_id": "ISS-123",
  "strategy": "automatic"
}
```

### POST /api/autoheal/continuous

Enable continuous healing.

### GET /api/autoheal/report

Get healing report.

### GET /api/autoheal/levels

Get healing level configuration.

### GET /api/autoheal/seadf

Get SEADF framework status.

### GET /api/autoheal/history

Get healing history.

### GET /api/autoheal/trinity

Get Trinity validation status.

---

## Knowledge Base API

**Base Path**: `/api/knowledge`

### GET /api/knowledge/search

Global search across all knowledge types.

**Query Parameters:**
- `q` - Search query
- `type` (optional) - Filter by type (agents, commands, docs)
- `limit` (optional, default: 20)

**Response (200 OK):**
```json
{
  "results": [
    {
      "type": "agent",
      "id": "code-reviewer",
      "title": "Code Reviewer Agent",
      "snippet": "Specialized agent for code review...",
      "score": 0.95
    }
  ],
  "total": 42
}
```

### GET /api/knowledge/agents/search

Search agents.

### GET /api/knowledge/agents/:name

Get agent details.

### GET /api/knowledge/commands/search

Search commands.

### GET /api/knowledge/commands/:name

Get command details.

### GET /api/knowledge/docs/search

Search documentation.

### GET /api/knowledge/analytics

Get knowledge base analytics.

---

## System Health API

**Base Path**: `/api`

### GET /api/health

Get overall system health.

**Response (200 OK):**
```json
{
  "status": "healthy",
  "timestamp": "2025-12-26T10:30:00Z",
  "version": "0.1.0",
  "uptime_seconds": 86400,
  "checks": {
    "database": {"status": "ok", "latency_ms": 5},
    "meilisearch": {"status": "ok", "latency_ms": 12},
    "redis": {"status": "ok", "latency_ms": 2}
  }
}
```

### GET /api/metrics

Get system metrics.

### GET /api/adapters

List storage adapters.

### GET /api/adapters/:id/health

Get adapter health.

---

## Webhook Integration

The platform can send webhooks for various events.

### Webhook Payload Format

```json
{
  "event": "investigation.completed",
  "timestamp": "2025-12-26T10:30:00Z",
  "data": {
    "investigation_id": "inv-123",
    "status": "completed",
    "result": {...}
  },
  "signature": "sha256=..."
}
```

### Verifying Webhook Signatures

```python
import hmac
import hashlib

def verify_signature(payload, signature, secret):
    expected = 'sha256=' + hmac.new(
        secret.encode(),
        payload.encode(),
        hashlib.sha256
    ).hexdigest()
    return hmac.compare_digest(expected, signature)
```

---

## SDK Examples

### Python

```python
import requests

class PrismaticClient:
    def __init__(self, base_url, api_key):
        self.base_url = base_url
        self.api_key = api_key
        self.session = requests.Session()
        self.session.headers.update({
            'X-API-Key': api_key,
            'Content-Type': 'application/json'
        })

    def screen_employee(self, name, **kwargs):
        response = self.session.post(
            f'{self.base_url}/api/cer/screen',
            json={'name': name, **kwargs}
        )
        return response.json()

    def vet_supplier(self, ico, **kwargs):
        response = self.session.post(
            f'{self.base_url}/api/cer/vet',
            json={'ico': ico, **kwargs}
        )
        return response.json()

# Usage
client = PrismaticClient('https://prismatic-prod.fly.dev', 'cer_live_xxx')
result = client.screen_employee('Jan Novak', position='IT Admin')
```

### JavaScript/TypeScript

```typescript
class PrismaticClient {
  constructor(
    private baseUrl: string,
    private apiKey: string
  ) {}

  private async request<T>(path: string, options?: RequestInit): Promise<T> {
    const response = await fetch(`${this.baseUrl}${path}`, {
      ...options,
      headers: {
        'X-API-Key': this.apiKey,
        'Content-Type': 'application/json',
        ...options?.headers,
      },
    });
    return response.json();
  }

  async screenEmployee(data: { name: string; [key: string]: any }) {
    return this.request('/api/cer/screen', {
      method: 'POST',
      body: JSON.stringify(data),
    });
  }

  async vetSupplier(ico: string, options?: { include_subsidiaries?: boolean }) {
    return this.request('/api/cer/vet', {
      method: 'POST',
      body: JSON.stringify({ ico, ...options }),
    });
  }
}

// Usage
const client = new PrismaticClient('https://prismatic-prod.fly.dev', 'cer_live_xxx');
const result = await client.screenEmployee({ name: 'Jan Novak', position: 'IT Admin' });
```

### cURL Examples

```bash
# Health check
curl https://prismatic-prod.fly.dev/api/health

# CER Employee Screening
curl -X POST https://prismatic-prod.fly.dev/api/cer/screen \
  -H "X-API-Key: cer_live_xxx" \
  -H "Content-Type: application/json" \
  -d '{"name": "Jan Novak", "position": "IT Admin"}'

# Start Investigation
curl -X POST https://prismatic-prod.fly.dev/api/investigations \
  -H "Authorization: Bearer eyJ..." \
  -H "Content-Type: application/json" \
  -d '{"subject": "REDACTED s.r.o."}'
```

---

## Interactive Documentation

Access the interactive Swagger UI at:
- **Development**: http://localhost:4000/swaggerui
- **Production**: https://prismatic-prod.fly.dev/swaggerui

OpenAPI specification available at:
- **JSON**: `/api/openapi`

---

## Changelog

### v2.0.0 (2025-12-26)
- Complete API documentation overhaul
- Added CER Compliance API documentation
- Added Visitor Intelligence API
- Added MCP Protocol documentation
- Added AutoEvolve and AutoHeal APIs
- Added SDK examples

### v1.0.0 (2025-12-01)
- Initial API documentation
- Core investigation endpoints
- Basic authentication

---

**Generated by ARCHER SUPREME - NO MERCY, NO DOUBTS**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
