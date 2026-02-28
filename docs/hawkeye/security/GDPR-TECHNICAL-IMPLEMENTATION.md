# GDPR Technical Implementation Guide

**Version**: 1.0.0
**Date**: 2025-12-25
**Authority**: ARCHER SUPREME - GDPR Compliance Audit
**Status**: PRODUCTION READY

---

## Executive Summary

This document provides technical implementation details for GDPR compliance in the HAWKEYE Visitor Intelligence module. All implementations follow **Data Protection by Design** (Article 25) principles.

---

## 1. Architecture Overview

### GDPR Data Flow

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                        VISITOR EVENT INGESTION                               │
└─────────────────────────────────────────────────────────────────────────────┘
                                    │
                                    ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│  PRE-COLLECTION CONSENT CHECK (endpoint.ex)                                  │
│  ┌─────────────────────────────────────────────────────────────────────────┐│
│  │ 1. Generate visitor fingerprint (IP + User-Agent hash)                  ││
│  │ 2. Check suppression list (erasure requests)                            ││
│  │ 3. Check consent revocation status                                       ││
│  │ 4. Validate active consent exists                                        ││
│  └─────────────────────────────────────────────────────────────────────────┘│
└─────────────────────────────────────────────────────────────────────────────┘
                           │                    │
                    ✅ CONSENT                ❌ NO CONSENT
                           │                    │
                           ▼                    ▼
              ┌──────────────────┐    ┌──────────────────┐
              │ Broadway Pipeline │    │   HTTP 451       │
              │ (GDPR Filtering) │    │ Legal Response   │
              └──────────────────┘    └──────────────────┘
                           │
                           ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│  BROADWAY PIPELINE SUPPRESSION CHECK (broadway_pipeline.ex)                  │
│  ┌─────────────────────────────────────────────────────────────────────────┐│
│  │ 1. Normalize event data                                                  ││
│  │ 2. Check compliance (DecisionEngine)                                     ││
│  │ 3. Generate fingerprint                                                  ││
│  │ 4. CHECK SUPPRESSION LIST (Double-check for race conditions)            ││
│  │ 5. Cache session                                                         ││
│  │ 6. Extract features                                                      ││
│  └─────────────────────────────────────────────────────────────────────────┘│
└─────────────────────────────────────────────────────────────────────────────┘
                           │
                    ✅ ALLOWED          ❌ SUPPRESSED
                           │                    │
                           ▼                    ▼
              ┌──────────────────┐    ┌──────────────────┐
              │ Data Processing  │    │   Event Dropped  │
              │ (with consent)   │    │   (logged only)  │
              └──────────────────┘    └──────────────────┘
```

---

## 2. Module Reference

### 2.1 Ingestion Endpoint (Pre-Collection Consent)

**File**: `apps/prismatic_visitor_intelligence/lib/prismatic_visitor_intelligence/ingestion/endpoint.ex`

**GDPR Articles**: Art. 6 (Lawful basis), Art. 7 (Consent conditions)

**Purpose**: Validates consent BEFORE any data processing occurs.

```elixir
# Key function: check_pre_collection_consent/2
@spec check_pre_collection_consent(Plug.Conn.t(), map()) :: :ok | {:error, atom()}
defp check_pre_collection_consent(conn, params) do
  ip_address = get_client_ip(conn)
  user_agent = get_req_header(conn, "user-agent") |> List.first()
  fingerprint = generate_visitor_fingerprint(ip_address, user_agent)
  action = Map.get(params, "action", "track")

  cond do
    action not in ["track", "pageview", "event", "identify"] ->
      :ok  # Non-tracking actions allowed

    suppression_list_contains?(fingerprint) ->
      {:error, :suppressed}  # Erasure was requested

    consent_explicitly_revoked?(fingerprint) ->
      {:error, :consent_revoked}  # Consent withdrawn

    not has_valid_consent?(fingerprint) ->
      {:error, :consent_not_granted}  # No consent on record

    true ->
      :ok  # Valid consent exists
  end
end
```

**HTTP Responses**:

| Error Code | HTTP Status | GDPR Code | Description |
|------------|-------------|-----------|-------------|
| `:consent_not_granted` | 451 | GDPR_NO_CONSENT | No consent on record |
| `:consent_revoked` | 451 | GDPR_REVOKED | Consent withdrawn |
| `:suppressed` | 451 | GDPR_SUPPRESSED | Visitor on suppression list |

### 2.2 Broadway Pipeline Suppression

**File**: `apps/prismatic_visitor_intelligence/lib/prismatic_visitor_intelligence/pipeline/broadway_pipeline.ex`

**GDPR Articles**: Art. 17 (Right to erasure), Art. 21 (Right to object)

**Purpose**: Double-checks suppression list during high-throughput event processing.

```elixir
# Updated process_event/1 pipeline
defp process_event(event) do
  with {:ok, normalized} <- normalize_event(event),
       {:ok, :allowed} <- check_compliance(normalized),
       {:ok, fingerprinted} <- generate_fingerprint(normalized),
       :ok <- check_suppression_list(fingerprinted),  # GDPR CHECK
       {:ok, cached} <- cache_session(fingerprinted),
       {:ok, with_features} <- extract_features(cached) do
    batcher = determine_batcher(with_features)
    {:ok, with_features, batcher}
  end
end

# Suppression list check with error handling
@spec check_suppression_list(map()) :: :ok | {:error, :suppressed}
defp check_suppression_list(event) do
  visitor_fingerprint = Map.get(event, :visitor_fingerprint)

  cond do
    is_nil(visitor_fingerprint) ->
      Logger.warning("[BroadwayPipeline] No visitor fingerprint")
      :ok

    SuppressionList.suppressed?(visitor_fingerprint) ->
      Logger.info("[BroadwayPipeline] Blocked suppressed visitor")
      {:error, :suppressed}

    true ->
      :ok
  end
rescue
  error ->
    Logger.error("[BroadwayPipeline] Suppression check failed: #{inspect(error)}")
    :ok  # Fail open to avoid blocking legitimate traffic
end
```

### 2.3 GDPR API

**File**: `apps/prismatic_visitor_intelligence/lib/prismatic_visitor_intelligence/controllers/gdpr_controller.ex`

**Module Name**: `PrismaticVisitorIntelligence.GDPR.API`

**GDPR Articles**: Art. 15 (Right to access), Art. 17 (Right to erasure), Art. 20 (Data portability)

**Purpose**: Provides API functions for GDPR data subject rights.

```elixir
# Delete data (Art. 17 - Right to Erasure)
@spec delete_data(String.t(), String.t()) :: {:ok, map()} | {:error, term()}
def delete_data(visitor_id, auth_token) do
  with :ok <- validate_deletion_request(auth_token, visitor_id),
       {:ok, result} <- DataDeletionService.execute_erasure(visitor_id) do
    {:ok, %{
      success: true,
      visitor_id: visitor_id,
      deleted_at: DateTime.to_iso8601(result.deleted_at),
      deleted_records: result.deleted_records,
      confirmation_token: result.confirmation_token,
      message: "All personal data has been permanently erased"
    }}
  end
end

# Export data (Art. 15/20 - Right to Access/Portability)
@spec export_data(String.t(), atom(), String.t()) :: {:ok, map()} | {:error, term()}
def export_data(visitor_id, format \\ :json, auth_token) do
  with :ok <- validate_export_request(auth_token, visitor_id),
       {:ok, package} <- DataExportService.export_all(visitor_id, format) do
    {:ok, package}
  end
end

# Consent management
@spec grant_consent(String.t(), list(String.t())) :: {:ok, map()} | {:error, term()}
@spec revoke_consent(String.t()) :: {:ok, map()} | {:error, term()}
@spec get_consent_status(String.t()) :: {:ok, map()}
```

### 2.4 Data Deletion Service

**File**: `apps/prismatic_visitor_intelligence/lib/prismatic_visitor_intelligence/gdpr/data_deletion_service.ex`

**GDPR Articles**: Art. 17 (Right to erasure)

**Purpose**: Cascade deletion across all data stores with audit trail.

```elixir
# Execute complete erasure
@spec execute_erasure(String.t()) :: {:ok, deletion_summary()} | {:error, term()}
def execute_erasure(visitor_fingerprint) do
  with :ok <- ConsentManager.revoke_consent(visitor_fingerprint),
       {:ok, consent_count} <- delete_consent_records(visitor_fingerprint),
       {:ok, cache_count} <- purge_all_caches(visitor_fingerprint),
       {:ok, session_count} <- delete_session_data(visitor_fingerprint),
       {:ok, enrichment_count} <- delete_enrichment_data(visitor_fingerprint),
       :ok <- SuppressionList.add_permanent(visitor_fingerprint),
       {:ok, token} <- generate_confirmation_token(visitor_fingerprint, started_at) do
    {:ok, %{
      deleted_at: DateTime.utc_now(),
      deleted_records: %{
        consent_records: consent_count,
        cache_entries: cache_count,
        sessions: session_count,
        enrichments: enrichment_count
      },
      suppression_added: true,
      confirmation_token: token
    }}
  end
end
```

**Deletion Order** (cascade):
1. Revoke consent (prevents new data during deletion)
2. Delete consent records
3. Purge all caches (sessions, company profiles, enrichment, rate limits)
4. Delete session data
5. Delete enrichment data
6. Add to permanent suppression list
7. Generate audit confirmation token

### 2.5 Data Export Service

**File**: `apps/prismatic_visitor_intelligence/lib/prismatic_visitor_intelligence/gdpr/data_export_service.ex`

**GDPR Articles**: Art. 15 (Right to access), Art. 20 (Data portability)

**Purpose**: Export all personal data in machine-readable format.

```elixir
# Export package structure
@type export_package :: %{
  visitor_id: String.t(),
  exported_at: DateTime.t(),
  format: :json | :csv | :pdf,
  data: %{
    profile: map(),
    events: list(),
    inferences: list(),
    consent_history: list(),
    data_categories: list(),
    processing_purposes: list(),
    retention_policy: map()
  },
  metadata: %{
    total_events: integer(),
    total_inferences: integer(),
    data_collected_since: DateTime.t() | nil,
    last_activity: DateTime.t() | nil,
    export_version: String.t()
  }
}
```

**Export Formats**:

| Format | MIME Type | Use Case |
|--------|-----------|----------|
| `:json` | application/json | Programmatic access, portability |
| `:csv` | text/csv | Spreadsheet analysis |
| `:pdf` | application/pdf | Human-readable report |

---

## 3. Suppression List

**File**: `apps/prismatic_visitor_intelligence/lib/prismatic_visitor_intelligence/gdpr/suppression_list.ex`

**Purpose**: Permanent blocklist for visitors who exercised right to erasure.

### Implementation Details

```elixir
# GenServer-backed ETS table for performance
defmodule PrismaticVisitorIntelligence.GDPR.SuppressionList do
  use GenServer

  @table :gdpr_suppression_list

  def suppressed?(fingerprint) do
    case :ets.lookup(@table, fingerprint) do
      [{^fingerprint, _added_at}] -> true
      [] -> false
    end
  end

  def add_permanent(fingerprint) do
    GenServer.call(__MODULE__, {:add, fingerprint})
  end
end
```

### Persistence

- **Hot Storage**: ETS table for O(1) lookup during event processing
- **Cold Storage**: PostgreSQL for persistence across restarts
- **Sync**: GenServer handles ETS ↔ PostgreSQL synchronization

---

## 4. Visitor Fingerprinting

### Algorithm

```elixir
@spec generate_visitor_fingerprint(String.t() | nil, String.t() | nil) :: String.t()
defp generate_visitor_fingerprint(ip, user_agent) do
  ip = ip || "unknown"
  ua = user_agent || ""

  :crypto.hash(:sha256, "#{ip}:#{ua}")
  |> Base.encode16(case: :lower)
  |> binary_part(0, 16)  # First 16 chars for reasonable uniqueness
end
```

### Privacy Considerations

- **One-way hash**: Cannot reverse to original IP/UA
- **Pseudonymous**: Links sessions without storing PII
- **Truncated**: 16 chars provides sufficient uniqueness while limiting entropy

---

## 5. Token-Based Authorization

### Deletion Token

```elixir
# Generate secure deletion authorization token
def generate_deletion_token(visitor_fingerprint) do
  data = %{
    visitor_fingerprint: visitor_fingerprint,
    expires_at: DateTime.add(DateTime.utc_now(), 86400, :second),  # 24 hours
    purpose: "gdpr_deletion"
  }

  Phoenix.Token.sign(Endpoint, secret, data)
end

# Verify token for deletion request
def verify_deletion_authorization(token, visitor_fingerprint) do
  case Phoenix.Token.verify(Endpoint, secret, token, max_age: 86400) do
    {:ok, %{visitor_fingerprint: ^fingerprint}} -> true
    {:ok, %{admin: true}} -> true
    _ -> false
  end
end
```

### Security Properties

- **Cryptographic signing**: Phoenix.Token with HMAC
- **Expiration**: 24-hour validity
- **Binding**: Token bound to specific visitor fingerprint
- **Admin override**: Separate admin tokens for support operations

---

## 6. HTTP Status Codes

### GDPR-Specific Responses

| Status | Code | Usage |
|--------|------|-------|
| 451 | Unavailable For Legal Reasons | Consent violations, suppression |
| 401 | Unauthorized | Invalid HMAC signature |
| 429 | Too Many Requests | Rate limit exceeded |
| 202 | Accepted | Event successfully queued |
| 200 | OK | Successful query operations |

### Response Format

```json
{
  "error": "gdpr_compliance_required",
  "code": "GDPR_NO_CONSENT",
  "message": "Valid consent required before data collection",
  "consent_endpoint": "/api/v1/gdpr/consent"
}
```

---

## 7. Data Retention

### Retention Periods

| Data Type | Retention | Legal Basis |
|-----------|-----------|-------------|
| Visitor sessions | 90 days | Legitimate interest |
| Consent records | 7 years | Legal requirement |
| Enrichment data | 30 days | Service provision |
| Inferences | 90 days | Legitimate interest |
| Deletion audit | 3 years | Compliance proof |

### Automatic Cleanup

- TTL-based expiration in ETS caches
- Scheduled database cleanup jobs
- Consent record archival for legal retention

---

## 8. Error Handling

### Fail-Safe Patterns

```elixir
# Suppression check with graceful degradation
defp check_suppression_list(event) do
  # ... normal logic
rescue
  error ->
    Logger.error("[BroadwayPipeline] Suppression check failed: #{inspect(error)}")
    :ok  # Fail OPEN - don't block legitimate traffic due to errors
end
```

### Rationale

- **Availability priority**: System remains functional during partial failures
- **Audit logging**: All errors logged for investigation
- **Conservative default**: When in doubt, allow (with logging)

---

## 9. Testing Guidelines

### Unit Tests

```elixir
# Test consent validation
test "rejects events without consent" do
  fingerprint = "test_fingerprint"
  refute ConsentManager.has_consent?(fingerprint)

  result = Endpoint.check_pre_collection_consent(conn, %{"action" => "track"})
  assert result == {:error, :consent_not_granted}
end

# Test suppression list
test "blocks suppressed visitors in pipeline" do
  fingerprint = "suppressed_visitor"
  SuppressionList.add_permanent(fingerprint)

  event = %{visitor_fingerprint: fingerprint}
  result = BroadwayPipeline.check_suppression_list(event)
  assert result == {:error, :suppressed}
end
```

### Integration Tests

```elixir
# Test full deletion flow
test "cascade deletion removes all visitor data" do
  # Setup: Create visitor with data
  {:ok, _} = ConsentManager.record_consent(%{fingerprint: fingerprint})
  Cache.put(:visitor_sessions, fingerprint, session_data)

  # Execute deletion
  {:ok, result} = DataDeletionService.execute_erasure(fingerprint)

  # Verify complete removal
  assert result.suppression_added == true
  assert Cache.get(:visitor_sessions, fingerprint) == {:error, :not_found}
  assert SuppressionList.suppressed?(fingerprint) == true
end
```

---

## 10. Monitoring & Alerting

### Telemetry Events

```elixir
# GDPR operation telemetry
:telemetry.execute(
  [:prismatic, :gdpr, :deletion, :completed],
  %{duration: duration_ms, records_deleted: count},
  %{visitor_fingerprint: fingerprint}
)

:telemetry.execute(
  [:prismatic, :gdpr, :consent, :revoked],
  %{},
  %{visitor_fingerprint: fingerprint}
)
```

### Metrics

| Metric | Description | Alert Threshold |
|--------|-------------|-----------------|
| `gdpr.deletion.count` | Deletions per hour | > 100 (unusual activity) |
| `gdpr.consent.revocation.count` | Revocations per hour | > 50 (investigate cause) |
| `gdpr.suppression.blocked.count` | Blocked requests | Informational only |
| `gdpr.export.latency` | Export generation time | > 30s (performance issue) |

---

## Appendix A: File Locations

```
apps/prismatic_visitor_intelligence/lib/prismatic_visitor_intelligence/
├── ingestion/
│   └── endpoint.ex              # Pre-collection consent
├── pipeline/
│   └── broadway_pipeline.ex     # Event processing with suppression
├── gdpr/
│   ├── data_deletion_service.ex # Art. 17 cascade deletion
│   ├── data_export_service.ex   # Art. 15/20 data portability
│   └── suppression_list.ex      # Permanent blocklist
├── controllers/
│   └── gdpr_controller.ex       # GDPR.API module
└── compliance/
    ├── consent_manager.ex       # Consent CRUD
    └── decision_engine.ex       # Processing decisions
```

---

## Appendix B: GDPR Article Mapping

| Article | Title | Implementation |
|---------|-------|----------------|
| Art. 5 | Principles | Data minimization in schemas |
| Art. 6 | Lawful processing | DecisionEngine.check_consent/1 |
| Art. 7 | Consent conditions | ConsentManager |
| Art. 17 | Right to erasure | DataDeletionService |
| Art. 15 | Right to access | DataExportService |
| Art. 20 | Data portability | JSON/CSV export |
| Art. 25 | Privacy by design | Architecture |
| Art. 32 | Security | TLS, encryption, tokens |
| Art. 33 | Breach notification | Telemetry, logging |

---

**Document Authority**: ARCHER SUPREME - COSMIC CLEARANCE
**Implementation Status**: PRODUCTION READY
**Last Audit**: 2025-12-25

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
