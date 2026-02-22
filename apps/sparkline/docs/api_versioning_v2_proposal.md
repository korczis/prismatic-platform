# SPARKLINE API v2.0 Versioning Proposal

**Status**: DRAFT
**Author**: Strategic Command
**Date**: 2026-01-28
**Related**: MS-52 SPARKLINE NEXT: Contract Lock + Accounts/Billing

---

## Executive Summary

This document proposes the infrastructure and process for introducing SPARKLINE API v2.0. The proposal ensures backward compatibility with v1.0 while enabling future evolution of the API contract.

## Current State (v1.0.0)

### Frozen Contracts (2026-01-28)

| Contract | Version | Endpoints | Invariants | Status |
|----------|---------|-----------|------------|--------|
| Auth | 1.0.0 | 6 | 8 | FROZEN |
| Billing | 1.0.0 | 10 | 7 | FROZEN |
| Credits | 1.0.0 | 6 | 8 | FROZEN |
| Webhooks | 1.0.0 | 2 | 8 | FROZEN |
| Analysis | 1.0.0 | 3 | 27 | FROZEN |

### v1.0 Guarantees

- Minimum 24 months support (until 2028-01-28)
- No breaking changes to existing endpoints
- Bug fixes and security patches only
- New optional fields may be added

---

## V2.0 Versioning Infrastructure

### Router Structure

```elixir
# lib/sparkline_web/router.ex

# V1 Routes (FROZEN - NO CHANGES)
scope "/api/v1", SparklineWeb.Api.V1 do
  pipe_through [:api, :api_v1_spec]

  # Auth endpoints
  scope "/auth" do
    post "/register", AuthController, :register
    post "/login", AuthController, :login
    post "/refresh", AuthController, :refresh
    post "/logout", AuthController, :logout
    post "/forgot_password", AuthController, :forgot_password
    post "/reset_password", AuthController, :reset_password
  end

  # Billing endpoints
  scope "/billing" do
    get "/subscription", BillingController, :show_subscription
    post "/subscription", BillingController, :create_subscription
    put "/subscription", BillingController, :update_subscription
    delete "/subscription", BillingController, :cancel_subscription
    get "/usage", BillingController, :show_usage
    get "/quota/:event_type", BillingController, :check_quota
    get "/invoices", BillingController, :list_invoices
    get "/invoices/:id", BillingController, :show_invoice
    post "/checkout", BillingController, :create_checkout
    get "/plans", BillingController, :list_plans
    get "/payment-methods", BillingController, :list_payment_methods
    post "/payment-method", BillingController, :add_payment_method
    delete "/payment-methods/:id", BillingController, :remove_payment_method
  end

  # Credits endpoints
  scope "/credits" do
    get "/balance", CreditsController, :balance
    get "/packages", CreditsController, :packages
    post "/purchase", CreditsController, :purchase
    get "/history", CreditsController, :history
    get "/purchases", CreditsController, :purchases
  end

  # Analysis endpoints
  post "/analyze", AnalysisController, :analyze
end

# V2 Routes (FUTURE)
scope "/api/v2", SparklineWeb.Api.V2 do
  pipe_through [:api, :api_v2_spec]

  # V2-specific endpoints will be defined here
  # V2 will include:
  # - Enhanced error responses
  # - Improved pagination
  # - Additional filtering options
  # - Breaking changes from v1
end
```

### Version Negotiation Middleware

```elixir
# lib/sparkline_web/plugs/api_version.ex
defmodule SparklineWeb.Plugs.ApiVersion do
  @moduledoc """
  API version negotiation plug.

  Determines the API version from:
  1. URL path (/api/v1/, /api/v2/)
  2. Accept header (application/vnd.sparkline.v2+json)
  3. X-API-Version header

  Priority: URL > Header > Default (v1)
  """

  import Plug.Conn

  @supported_versions ["1", "2"]
  @default_version "1"

  def init(opts), do: opts

  def call(conn, _opts) do
    version = determine_version(conn)

    conn
    |> assign(:api_version, version)
    |> put_resp_header("x-api-version", version)
  end

  defp determine_version(conn) do
    cond do
      version_from_path(conn) -> version_from_path(conn)
      version_from_header(conn, "accept") -> version_from_header(conn, "accept")
      version_from_header(conn, "x-api-version") -> version_from_header(conn, "x-api-version")
      true -> @default_version
    end
  end

  defp version_from_path(conn) do
    case conn.path_info do
      ["api", "v1" | _] -> "1"
      ["api", "v2" | _] -> "2"
      _ -> nil
    end
  end

  defp version_from_header(conn, "accept") do
    accept = get_req_header(conn, "accept") |> List.first()

    case Regex.run(~r/application\/vnd\.sparkline\.v(\d+)\+json/, accept || "") do
      [_, version] when version in @supported_versions -> version
      _ -> nil
    end
  end

  defp version_from_header(conn, "x-api-version") do
    case get_req_header(conn, "x-api-version") |> List.first() do
      version when version in @supported_versions -> version
      _ -> nil
    end
  end
end
```

### Deprecation Headers

```elixir
# lib/sparkline_web/plugs/deprecation.ex
defmodule SparklineWeb.Plugs.Deprecation do
  @moduledoc """
  Adds deprecation headers for deprecated API versions/endpoints.
  """

  import Plug.Conn

  @deprecations %{
    # Example: endpoint -> deprecation date
    # "POST /api/v1/auth/login" => ~D[2027-01-28]
  }

  def init(opts), do: opts

  def call(conn, _opts) do
    endpoint = "#{conn.method} #{conn.request_path}"

    case Map.get(@deprecations, endpoint) do
      nil ->
        conn

      sunset_date ->
        conn
        |> put_resp_header("deprecation", "true")
        |> put_resp_header("sunset", format_sunset_date(sunset_date))
        |> put_resp_header("link", "<https://docs.sparkline.app/migration/v2>; rel=\"successor-version\"")
    end
  end

  defp format_sunset_date(date) do
    date
    |> Date.to_iso8601()
    |> then(&"#{&1}T00:00:00Z")
  end
end
```

---

## V2.0 Proposed Changes

### Breaking Changes (Require v2)

1. **Error Response Format Enhancement**
   - Add `trace_id` to all error responses
   - Add `documentation_url` field
   - Structured `details` with field-level errors

   ```json
   // v1 (current)
   {
     "error": {
       "code": "validation_error",
       "message": "Validation failed"
     }
   }

   // v2 (proposed)
   {
     "error": {
       "code": "validation_error",
       "message": "Validation failed",
       "trace_id": "abc123-def456",
       "documentation_url": "https://docs.sparkline.app/errors/validation_error",
       "details": {
         "fields": {
           "email": ["is invalid", "is required"],
           "password": ["is too short"]
         }
       }
     }
   }
   ```

2. **Pagination Standardization**
   - All list endpoints use cursor-based pagination
   - Consistent `pagination` wrapper in response

   ```json
   // v2 pagination response
   {
     "data": [...],
     "pagination": {
       "cursor": "eyJpZCI6MTIzfQ==",
       "has_more": true,
       "total_count": 150
     }
   }
   ```

3. **Webhook Envelope v2**
   - Enhanced metadata structure
   - Delivery tracking information
   - See webhooks.schema.json `webhook_envelope.v2`

### Non-Breaking Additions (Can go in v1)

1. **New Optional Response Fields**
   - `rate_limit_remaining` header
   - `request_id` in all responses

2. **New Endpoints**
   - `GET /api/v1/billing/reconciliation`
   - `GET /api/v1/credits/forecast`

3. **New Query Parameters**
   - Filtering options for list endpoints
   - Sorting options

---

## Migration Path

### Timeline

| Phase | Date | Duration | Actions |
|-------|------|----------|---------|
| Proposal | 2026-01-28 | - | This document |
| Review | 2026-02-15 | 2 weeks | Stakeholder review |
| Implementation | 2026-03-01 | 4 weeks | v2 infrastructure |
| Beta | 2026-04-01 | 2 months | Beta testing |
| GA | 2026-06-01 | - | v2 general availability |
| Deprecation Notice | 2026-06-01 | - | v1 deprecation announced |
| v1 EOL | 2028-01-28 | - | v1 retired |

### Migration Checklist

- [ ] RFC document approved
- [ ] Impact analysis completed
- [ ] New version infrastructure implemented
- [ ] Migration guide written
- [ ] SDK updates prepared
- [ ] Test coverage > 95%
- [ ] Performance benchmarks verified
- [ ] Security review passed
- [ ] Documentation updated
- [ ] Customer communications sent

---

## Implementation Tasks

### Phase 1: Infrastructure (Days 1-14)

1. Create `SparklineWeb.Api.V2` module namespace
2. Implement version negotiation plug
3. Implement deprecation headers plug
4. Create v2 router scope
5. Set up v2 schema directory (`priv/schemas/v2/`)

### Phase 2: Contract Definition (Days 15-28)

1. Draft v2 billing schema
2. Draft v2 credits schema
3. Draft v2 webhooks schema
4. Define breaking changes formally
5. Create migration mapping document

### Phase 3: Implementation (Days 29-56)

1. Implement v2 controllers
2. Implement v2 views/JSON encoders
3. Implement v2 validators
4. Create comprehensive test suite
5. Performance testing

### Phase 4: Documentation (Days 57-70)

1. API reference documentation
2. Migration guide
3. SDK update documentation
4. Changelog
5. FAQ

---

## Risk Assessment

| Risk | Impact | Probability | Mitigation |
|------|--------|-------------|------------|
| Breaking existing integrations | High | Low | Comprehensive testing, long deprecation period |
| Performance regression | Medium | Low | Benchmark testing, monitoring |
| Incomplete migration | Medium | Medium | Detailed migration guide, support |
| SDK incompatibility | Medium | Low | SDK updates before v2 GA |

---

## Success Criteria

1. Zero breaking changes to v1 during transition
2. All existing clients continue working
3. v2 adoption > 50% within 6 months of GA
4. No production incidents from version migration
5. Customer satisfaction maintained

---

## Appendix: Schema Directory Structure

```
priv/schemas/
├── v1/
│   ├── billing.schema.json    (FROZEN 2026-01-28)
│   ├── credits.schema.json    (FROZEN 2026-01-28)
│   └── webhooks.schema.json   (FROZEN 2026-01-28)
└── v2/
    ├── billing.schema.json    (DRAFT)
    ├── credits.schema.json    (DRAFT)
    └── webhooks.schema.json   (DRAFT)
```

---

**Document Version**: 1.0.0
**Last Updated**: 2026-01-28
**Next Review**: 2026-02-15
**Owner**: Strategic Command / SPARKLINE Team

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
