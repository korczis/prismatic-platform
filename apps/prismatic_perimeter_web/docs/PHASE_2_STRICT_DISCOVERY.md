# Phase 2: STRICT Atomic Discovery Implementation

## Overview

This document describes the STRICT atomic discovery implementation for Phase 2 of the Prismatic Perimeter EASM platform. The implementation follows the canonical MVP specification requirement for all-or-nothing persistence.

## Architecture

```
┌─────────────┐     ┌──────────────┐     ┌─────────────────┐
│   Client    │────▶│  Controller  │────▶│  Orchestrator   │
└─────────────┘     └──────────────┘     └─────────────────┘
                            │                      │
                            ▼                      ▼
                    ┌──────────────┐     ┌─────────────────┐
                    │   OpenAPI    │     │ NetworkAnalyzer │
                    │    Schema    │     │  (In-Memory)    │
                    └──────────────┘     └─────────────────┘
                                                   │
                                          ┌────────┴────────┐
                                          ▼        ▼        ▼
                                        DNS      TLS      HTTP
                                                   │
                                          All Success?
                                                   │
                                          ┌────────┴────────┐
                                          │                 │
                                          ▼                 ▼
                                    ┌──────────┐      ┌─────────┐
                                    │Repository│      │  424    │
                                    │ (Atomic) │      │Response │
                                    └──────────┘      └─────────┘
                                          │
                                          ▼
                                    ┌──────────┐
                                    │   201    │
                                    │ Response │
                                    └──────────┘
```

## STRICT Requirements

1. **ALL network analysis happens in memory first**
   - DNS resolution
   - TLS handshake and certificate inspection
   - HTTP request and header analysis

2. **NO partial persistence allowed**
   - Either ALL data is saved or NOTHING is saved
   - Single atomic transaction for discovery + assets

3. **Return 424 for ANY dependency failure**
   - DNS failure → 424 Failed Dependency
   - TLS failure → 424 Failed Dependency
   - HTTP failure → 424 Failed Dependency

4. **Return 503 ONLY for database/infrastructure failures**
   - Database connection failure → 503 Service Unavailable
   - Transaction rollback failure → 503 Service Unavailable

5. **Single atomic transaction for complete success**
   - Discovery record + 3 asset records (minimum)
   - All committed together or all rolled back

## Implementation Files

### Core Modules

1. **Discovery.Orchestrator** (`lib/perimeter_web/discovery/orchestrator.ex`)
   - Main orchestration logic
   - Enforces STRICT mode
   - Coordinates network analysis and persistence

2. **Discovery.Repository** (`lib/perimeter_web/discovery/repository.ex`)
   - Atomic persistence layer
   - Transaction management
   - Only returns completed discoveries

3. **Discovery.NetworkAnalyzer** (`lib/perimeter_web/discovery/network_analyzer.ex`)
   - In-memory network analysis
   - DNS, TLS, HTTP analysis
   - No persistence, read-only operations

4. **DiscoveryController** (`lib/perimeter_web/controllers/discovery_controller.ex`)
   - HTTP endpoint handling
   - Response code management (201/424/503)
   - Request validation

5. **DiscoveryApi Schema** (`lib/perimeter_web/schemas/discovery_api.ex`)
   - OpenAPI specifications
   - Request/response schemas
   - Error response schemas

## API Endpoints

### POST /api/v1/discovery

Creates a new discovery with STRICT atomic persistence.

**Request:**
```json
{
  "domain": "example.com",
  "depth": "standard"
}
```

**Success Response (201 Created):**
```json
{
  "discovery_id": "disc_a1b2c3d4e5f67890",
  "domain": "example.com",
  "status": "completed",
  "assets_discovered": 3,
  "assets": [
    {"type": "dns", "confidence": 1.0, "data": {...}},
    {"type": "tls", "confidence": 0.95, "data": {...}},
    {"type": "http", "confidence": 0.9, "data": {...}}
  ],
  "dns_analysis": {...},
  "tls_analysis": {...},
  "http_analysis": {...},
  "started_at": "2026-02-02T10:30:00Z",
  "completed_at": "2026-02-02T10:30:45Z"
}
```

**Failure Response (424 Failed Dependency):**
```json
{
  "error": "failed_dependency",
  "message": "Network analysis failed. No data was persisted.",
  "domain": "unreachable.com"
}
```

**Database Failure Response (503 Service Unavailable):**
```json
{
  "error": "service_unavailable",
  "message": "Database service is unavailable. No data was persisted.",
  "domain": "example.com"
}
```

### GET /api/v1/discovery/:discovery_id

Retrieves a completed discovery.

**Success Response (200 OK):** Same structure as POST success response

**Not Found Response (404):**
```json
{
  "error": "not_found",
  "message": "Discovery not found or not completed",
  "discovery_id": "disc_nonexistent"
}
```

### GET /api/v1/discoveries

Lists completed discoveries for a domain.

**Query Parameters:**
- `domain` (required): Domain to filter by
- `limit` (optional): Maximum results (default: 10)

**Success Response (200 OK):**
```json
{
  "domain": "example.com",
  "discoveries": [
    {
      "discovery_id": "disc_001",
      "status": "completed",
      "assets_discovered": 3,
      "started_at": "2026-02-02T10:00:00Z",
      "completed_at": "2026-02-02T10:00:45Z"
    }
  ],
  "count": 1
}
```

## Proof Pack

The implementation includes comprehensive tests proving STRICT behavior:

1. **PROOF 1: Success persists everything**
   - Test with github.com
   - Verifies discovery + 3 assets persisted atomically

2. **PROOF 2: Failure persists NOTHING**
   - Test with nonexistent domain
   - Verifies 424 response and no persistence

3. **PROOF 3: DB failure yields 503**
   - Test with database unavailability
   - Verifies 503 response and rollback

4. **PROOF 4: OpenAPI alignment**
   - Validates response structures
   - Ensures schema compliance

5. **PROOF 5: Regression test guard**
   - Guards against partial persistence
   - Ensures no incomplete discoveries returned

## Testing

Run the STRICT proof pack:

```bash
cd apps/prismatic_perimeter_web
mix test test/discovery/strict_atomic_test.exs
```

## Key Differences from Phase 1

| Aspect | Phase 1 (Mock) | Phase 2 (STRICT) |
|--------|----------------|------------------|
| Network Analysis | Mock data | Real DNS/TLS/HTTP |
| Persistence | Always succeeds | Atomic transaction |
| Failure Handling | N/A | 424 for network, 503 for DB |
| Partial Success | N/A | Not allowed - all or nothing |
| Asset Count | Variable | Minimum 3 (DNS, TLS, HTTP) |

## Monitoring

Key metrics to monitor:

- **Discovery Success Rate**: Percentage of 201 responses
- **Dependency Failures**: Count of 424 responses by failure type
- **Database Failures**: Count of 503 responses
- **Transaction Rollbacks**: Failed atomic transactions
- **Discovery Duration**: Time from start to completion

## Future Enhancements (Phase 3+)

- Async discovery with job queue
- Incremental updates for large surfaces
- Caching layer for repeated discoveries
- Webhook notifications on completion
- Batch discovery API

## Compliance with Canonical Specification

This implementation strictly adheres to the canonical MVP specification:

✅ ALL network analysis in memory first
✅ NO partial persistence
✅ 424 for dependency failures
✅ 503 for infrastructure failures
✅ Atomic transaction for success
✅ Only completed discoveries retrievable

---

*Implementation Date: 2026-02-02*
*Specification Version: Canonical MVP v1.0*
*STRICT Mode: Enabled*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
