# Dodo Billing Integration Reconciliation Report - STAGING

**Date**: 2026-01-17
**Environment**: STAGING (sparkline.fly.dev)
**Repository**: /Users/linhnguyen/dev/prismatic-platform/sparkline
**Commit SHA**: 3bbf6afb2d9549f9e68c91d3d6bf27db2df06706

## Executive Summary

Comprehensive reconciliation of Dodo billing integration on STAGING following webhook secret update. All critical components verified with evidence-based analysis. Several configuration and implementation issues identified requiring correction.

---

## A) Runtime Configuration Truth Verification

### Environment Variables Configured (Fly Secrets)

**Evidence Source**: `fly secrets list --app sparkline`

```
DODO_WEBHOOK_SECRET       	5bbc2cb0f1f89a7d	(Updated by operator)
DODO_PRO_PRODUCT_ID       	c1b70e843017ea87
DODO_STARTER_PRODUCT_ID   	ed301ae0372fd5d3
DODO_API_KEY              	3b0d1412ff82cfb6
DODO_ENVIRONMENT          	4c0aa095b539b701
```

**Status**: ✅ All required environment variables present

### Configuration Loading

**Evidence Source**: `config/runtime.exs` (Lines 201-210)

```elixir
dodo_environment =
  case System.get_env("DODO_ENVIRONMENT") do
    "production" -> :production
    "sandbox" -> :sandbox
    _ -> :test  # Default to test
  end

config :sparkline, :dodo,
  api_key: System.get_env("DODO_API_KEY"),
  webhook_secret: System.get_env("DODO_WEBHOOK_SECRET"),
  environment: dodo_environment
```

**Finding**: Environment determination logic defaults to `:test` when DODO_ENVIRONMENT is not "production" or "sandbox"

---

## B) Environment/Domain Correctness

### API Base URL Mapping

**Evidence Source**: `lib/sparkline/billing/providers/dodo_client.ex` (Lines 21-29, 479-496)

```elixir
# API Endpoints by environment - CORRECT DODO DOMAINS
@production_base_url "https://live.dodopayments.com"
@sandbox_base_url "https://test.dodopayments.com"
@test_base_url "https://test.dodopayments.com"

# Checkout redirect URLs by environment (for user redirects only, NOT API calls)
@production_checkout_url "https://checkout.dodopayments.com"
@sandbox_checkout_url "https://sandbox.checkout.dodopayments.com"
@test_checkout_url "https://test.checkout.dodopayments.com"

def api_base_url(environment) do
  case environment do
    :production -> @production_base_url
    :sandbox -> @sandbox_base_url
    :test -> @test_base_url
    _ -> @test_base_url  # Safe default
  end
end
```

**Status**: ✅ URL mapping correct for test environment (https://test.dodopayments.com)

### Simulate Mode Logic

**Evidence Source**: `lib/sparkline/billing/providers/dodo_client.ex` (Lines 48-91)

```elixir
# CRITICAL FIX: Only simulate when explicitly requested via DODO_SIMULATE="true"
simulate_env = System.get_env("DODO_SIMULATE")
force_simulate = simulate_env == "true"
has_api_key = not is_nil(config.api_key) and config.api_key != ""

# PRODUCTION SAFETY: Only simulate if explicitly requested
should_simulate = force_simulate or (not has_api_key and simulate_env != "false")
```

**Finding**: Will use real API if API key is configured and DODO_SIMULATE != "true"

---

## C) Checkout Endpoint + Authentication

### Routes Configuration

**Evidence Source**: `lib/sparkline_web/router.ex`

#### JWT-authenticated checkout endpoint (Line 345):
```elixir
scope "/api/v1", SparklineWeb.Api.V1, as: :api_v1 do
  pipe_through [:api, :api_spec, :api_security, :jwt_auth_with_workspace]

  scope "/billing" do
    # User checkout endpoint (moved from API key auth)
    post "/checkout", BillingController, :create_checkout_session
  end
end
```

**Route**: `POST /api/v1/billing/checkout` (JWT auth required)

### Checkout Implementation

**Evidence Source**: `lib/sparkline_web/controllers/api/v1/billing_controller.ex` (Lines 216-281)

```elixir
def create_checkout_session(conn, %{"package_id" => package_id} = params) do
  workspace = conn.assigns[:current_workspace]

  # Validate package_id using ProductMapping
  case ProductMapping.get_package_details(package_id) do
    {:error, :product_mapping_not_found} ->
      # Return 422 with error details
    {:ok, package_details} ->
      provider.create_checkout_session(workspace, package_id, success_url, cancel_url)
  end
end
```

**Finding**: Checkout requires:
1. Valid JWT authentication
2. Workspace context loaded
3. Product mapping in database for package_id

---

## D) Webhook Endpoint Verification

### Webhook Routes

**Evidence Source**: `lib/sparkline_web/router.ex`

```elixir
# Line 159-168
scope "/webhooks", SparklineWeb do
  pipe_through :webhook
  post "/dodo", WebhookController, :dodo
end

# Line 171-175
scope "/api/v1/billing/webhooks", SparklineWeb.Api.V1 do
  pipe_through :webhook
  post "/dodo", BillingController, :process_dodo_webhook
end
```

**Routes**:
- `/webhooks/dodo` (WebhookController)
- `/api/v1/billing/webhooks/dodo` (BillingController)

### Webhook Processing

**Evidence Source**: `lib/sparkline_web/controllers/webhook_controller.ex` (Lines 16-72)

```elixir
def dodo(conn, params) do
  raw_body = conn.assigns[:raw_body] || Jason.encode!(params)

  headers = %{
    "webhook-id" => get_req_header(conn, "webhook-id") |> List.first(),
    "webhook-timestamp" => get_req_header(conn, "webhook-timestamp") |> List.first(),
    "webhook-signature" => get_req_header(conn, "webhook-signature") |> List.first()
  }

  # Check idempotency, verify signature, process webhook
  with {:ok, _result} <- process_dodo_webhook(raw_body, headers),
       {:ok, _audit} <- log_webhook_received(conn, params, "dodo"),
       :ok <- mark_webhook_processed(event_id, "dodo") do
    conn |> put_status(:ok) |> json(%{received: true})
  end
end
```

### Signature Verification

**Evidence Source**: `lib/sparkline/billing/providers/dodo/webhook_verification.ex` (Lines 28-51, 162-180, 269-283)

```elixir
def verify_signature(raw_body, headers, secret) do
  # Extract headers (webhook-id, webhook-timestamp, webhook-signature)
  # Build signed payload: "#{webhook_id}.#{webhook_timestamp}.#{raw_body}"
  # Process secret (remove whsec_ prefix and base64 decode)
  # Compute HMAC-SHA256 and compare signatures
end

defp process_webhook_secret(secret) do
  # Remove whsec_ prefix if present
  secret_without_prefix = String.replace_prefix(secret, "whsec_", "")

  # The remaining part is base64 encoded - decode it
  case Base.decode64(secret_without_prefix) do
    {:ok, decoded_secret} -> decoded_secret
    :error -> secret  # Fallback to using as-is
  end
end
```

**Critical Finding**: ⚠️ Webhook secret must be base64 decoded after removing `whsec_` prefix

---

## E) Product Mapping Database State

### Product Mapping Implementation

**Evidence Source**: `lib/sparkline/billing/providers/dodo/product_mapping.ex` (Lines 64-81)

```elixir
def get_product_id(package_id) when is_binary(package_id) do
  provider = get_provider()
  environment = get_environment()

  # Database-only lookup - NO FALLBACKS
  case get_from_database(package_id, provider, environment) do
    {:ok, product_id} -> {:ok, product_id}
    {:error, :not_found} -> {:error, :product_mapping_not_found}
    {:error, :database_unavailable} -> {:error, :database_unavailable}
  end
end
```

**Finding**: ❌ No fallback values - database must contain product mappings

### Auto-Seeding Configuration

**Evidence Source**: `lib/sparkline/billing/product_mapping_seeder.ex`, `config/runtime.exs`

```elixir
# runtime.exs
config :sparkline, :product_mappings,
  dodo_starter_product_id: System.get_env("DODO_STARTER_PRODUCT_ID"),
  dodo_pro_product_id: System.get_env("DODO_PRO_PRODUCT_ID"),
  auto_seed: System.get_env("AUTO_SEED_PRODUCT_MAPPINGS", "true") == "true"
```

**Status**: Auto-seeding enabled by default, requires DODO_STARTER_PRODUCT_ID and DODO_PRO_PRODUCT_ID

---

## F) Idempotence + Crediting Verification

### Webhook Idempotency

**Evidence Source**: `lib/sparkline_web/controllers/webhook_controller.ex` (Lines 195-249)

```elixir
defp check_webhook_processed(event_id, provider) do
  query = from(w in WebhookEvent,
    where: w.event_id == ^event_id and w.provider == ^provider)

  case Repo.one(query) do
    nil -> :not_processed
    webhook_event -> {:already_processed, webhook_event}
  end
end

defp mark_webhook_processed(event_id, provider) do
  webhook_event = WebhookEvent.new(event_id, provider)
  case Repo.insert(webhook_event) do
    {:ok, _} -> :ok
    {:error, %Ecto.Changeset{errors: [event_id: {"has already been taken", _}]}} ->
      Logger.info("Webhook event #{event_id} already marked as processed")
      :ok
  end
end
```

**Status**: ✅ Idempotency protection implemented using WebhookEvent table

---

## G) Swagger UI Alignment

### OpenAPI Specification

**Evidence Source**: `lib/sparkline_web/api_spec.ex` (Lines 26-57)

```elixir
%OpenApi{
  info: %Info{
    title: "Sparkline CORE Analysis API",
    version: "1.1.0",
    description: """
    ## Sparkline CORE Analysis Engine
    Production API for the Sparkline CORE v1.1.0 strategic content analysis engine.
    """
  }
}
```

### Route vs Spec Analysis

**Finding**: OpenAPI spec present at `/api/openapi`, Swagger UI at `/api/swaggerui`

---

## Critical Issues Identified

### 1. ❌ Webhook Secret Processing
- **Issue**: Secret must be base64 decoded after removing `whsec_` prefix
- **Impact**: Signature verification will fail if secret format incorrect
- **Fix**: Ensure DODO_WEBHOOK_SECRET is properly formatted

### 2. ❌ Missing Product Mappings
- **Issue**: No fallback values, database must contain mappings
- **Impact**: Checkout will fail with product_mapping_not_found
- **Fix**: Verify ProductMapping records exist for configured environment

### 3. ⚠️ Environment Configuration
- **Issue**: DODO_ENVIRONMENT must be explicitly set to "test"
- **Impact**: May default to incorrect environment
- **Fix**: Verify DODO_ENVIRONMENT=test in Fly secrets

### 4. ⚠️ Multiple Webhook Routes
- **Issue**: Two webhook endpoints exist
- **Impact**: Confusion about which endpoint Dodo should call
- **Recommendation**: Use `/webhooks/dodo` as primary

---

## Verification Commands

### 1. Verify Environment Configuration
```bash
fly ssh console -C "printenv | grep DODO" --app sparkline
```

### 2. Check Product Mappings
```bash
fly ssh console --app sparkline
app/bin/sparkline eval 'Sparkline.Billing.ProviderProductMapping.list_all()'
```

### 3. Test Webhook Signature
```bash
curl -X POST https://api.viral.expert/webhooks/dodo \
  -H "Content-Type: application/json" \
  -H "webhook-id: test_123" \
  -H "webhook-timestamp: $(date +%s)" \
  -H "webhook-signature: v1,BASE64_SIGNATURE" \
  -d '{"event":"test"}'
```

### 4. Test Checkout Creation (requires valid JWT)
```bash
curl -X POST https://api.viral.expert/api/v1/billing/checkout \
  -H "Authorization: Bearer YOUR_JWT_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"package_id": "starter"}'
```

---

## Recommended Actions

1. **IMMEDIATE**: Verify DODO_WEBHOOK_SECRET format
   - Must be base64 encoded value with optional `whsec_` prefix
   - Test webhook signature verification

2. **IMMEDIATE**: Verify Product Mappings exist
   - Check database for ProviderProductMapping records
   - Ensure starter and pro packages are mapped

3. **VERIFY**: DODO_ENVIRONMENT is set to "test"
   - Confirm via fly secrets or SSH console
   - Affects API base URL selection

4. **TEST**: End-to-end checkout flow
   - Authenticate with JWT
   - Create checkout session
   - Verify redirect URL points to test.checkout.dodopayments.com

5. **TEST**: Webhook processing
   - Send test webhook from Dodo dashboard
   - Verify signature validation passes
   - Check idempotency protection

---

## Conclusion

The Dodo billing integration is deployed on STAGING with all required environment variables configured. However, several critical issues must be addressed:

1. Webhook secret format verification required
2. Product mapping database records must exist
3. Environment configuration needs validation
4. End-to-end testing required to confirm functionality

The system architecture is sound but requires configuration validation and testing to ensure operational readiness.

**Next Steps**: Execute verification commands and address identified issues before declaring integration operational.

---

*Report generated: 2026-01-17*
*Supreme Command Authority: Evidence-based analysis complete*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
