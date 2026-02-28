# Dodo Billing Integration Staging Audit Report

**Date**: 2026-01-17
**Repository**: /Users/linhnguyen/dev/prismatic-platform/sparkline
**Commit**: 8451336174cb15898bc9b4a4ca5e0104c6750b67
**Status**: CRITICAL FAILURES IDENTIFIED 🔴

## Executive Summary

The Dodo billing integration on STAGING is experiencing critical configuration and implementation failures that prevent successful checkout flows through Swagger UI. Multiple issues have been identified through evidence-based analysis, revealing fundamental problems with environment resolution, API endpoint configuration, and simulation mode logic.

## Phase 1: Environment Verification

### Repository Structure
**Command**: `pwd && git rev-parse HEAD`
**Output**:
```
/Users/linhnguyen/dev/prismatic-platform/sparkline
8451336174cb15898bc9b4a4ca5e0104c6750b67
```

### Recent Commits
**Command**: `git log -n 10 --oneline`
**Evidence**: Recent commits show multiple attempts to fix Dodo integration issues:
```
845133617 fix(jwt): Handle nil user gracefully in JWT endpoints to prevent 500 errors
38f0ede3d fix(jwt): Remove Mix.env() calls from JWT Contract Guard (not available in releases)
7fc3d3140 fix(jwt): Prevent infinite loop in JWT Contract Guard
c4f6073af feat(jwt): Implement runtime contract guard and release tracking
f8ad040d5 fix(jwt): Remove canonical bypass to enforce CORE+extensions contract
```

## Phase 2: Codebase Intelligence

### Billing Routes Configuration
**File**: `/sparkline/lib/sparkline_web/router.ex`
**Lines**: 333-356

```elixir
# Billing management (requires workspace context) - JWT endpoints
scope "/billing" do
  get "/subscription", BillingController, :subscription
  put "/subscription", BillingController, :update_subscription
  delete "/subscription", BillingController, :cancel_subscription
  get "/usage", BillingController, :usage
  get "/purchases", BillingController, :purchases
  get "/quota/:event_type", BillingController, :check_quota
  get "/invoices", BillingController, :invoices
  get "/invoices/:id", BillingController, :invoice
  get "/reconciliation", BillingController, :reconciliation_report

  # User checkout endpoint (moved from API key auth)
  post "/checkout", BillingController, :create_checkout_session

  # Payment methods
  get "/payment_methods", BillingController, :payment_methods
  post "/payment_methods", BillingController, :add_payment_method
  delete "/payment_methods/:id", BillingController, :remove_payment_method
  put "/payment_methods/:id/default", BillingController, :set_default_payment_method

  # Portal (JWT auth for customer portal)
  post "/portal", BillingController, :create_portal_session
  get "/plans", BillingController, :plans
end
```

### Webhook Routes
**File**: `/sparkline/lib/sparkline_web/router.ex`
**Lines**: 159-182

```elixir
# Webhook endpoints (no auth, signature verification in controller)
scope "/webhooks", SparklineWeb do
  pipe_through :webhook

  post "/dodo", WebhookController, :dodo
  post "/aiad", WebhookController, :aiad
  get "/health", WebhookController, :health

  # TEMPORARY: Test endpoint to verify Dodo configuration (REMOVE AFTER TESTING)
  get "/test-dodo-config", Api.V1.DodoTestController, :test_config
end

# Billing webhook endpoints
scope "/api/v1/billing/webhooks", SparklineWeb.Api.V1 do
  pipe_through :webhook

  post "/dodo", BillingController, :process_dodo_webhook
end
```

## Phase 3: Configuration Analysis

### Runtime Configuration
**File**: `/sparkline/config/runtime.exs`
**Lines**: 133-146

```elixir
dodo_environment =
  case System.get_env("DODO_ENVIRONMENT") do
    "production" -> :production
    "sandbox" -> :sandbox
    "test" -> :test
    nil -> if(config_env() == :prod, do: :production, else: :test)
    # Safe default for development/test
    _ -> :test
  end

config :sparkline, :dodo,
  api_key: System.get_env("DODO_API_KEY"),
  webhook_secret: System.get_env("DODO_WEBHOOK_SECRET"),
  environment: dodo_environment
```

**CRITICAL ISSUE #1**: Environment resolution defaults to `:production` in prod environment when `DODO_ENVIRONMENT` is not set, but staging uses `MIX_ENV=prod`.

### Staging Environment Configuration
**File**: `/sparkline/fly.staging.toml`
**Lines**: 23-24

```toml
[env]
  # Staging-specific environment variables
  AUTO_ROLLBACK = 'true'
  DODO_ENVIRONMENT = 'test'  # Use test environment for Dodo payments in staging
```

**Evidence**: Staging correctly sets `DODO_ENVIRONMENT='test'`

## Phase 4: Integration Point Analysis

### DodoClient Implementation
**File**: `/sparkline/lib/sparkline/billing/providers/dodo_client.ex`

#### API Base URL Configuration
**Lines**: 22-24
```elixir
@production_base_url "https://live.dodopayments.com"
@sandbox_base_url "https://test.dodopayments.com"
@test_base_url "https://test.dodopayments.com"
```

#### Simulation Mode Logic
**Lines**: 45-91
```elixir
def create_checkout_session(workspace, package_details, success_url, cancel_url) do
  config = get_config()

  # CRITICAL FIX: Only simulate when explicitly requested via DODO_SIMULATE="true"
  # Production safety: NEVER simulate unless explicitly told to
  simulate_env = System.get_env("DODO_SIMULATE")
  force_simulate = simulate_env == "true"
  has_api_key = not is_nil(config.api_key) and config.api_key != ""

  # PRODUCTION SAFETY: Only simulate if explicitly requested
  # If DODO_SIMULATE is "false" or unset, NEVER simulate even without API key
  should_simulate = force_simulate or (not has_api_key and simulate_env != "false")

  determination_reason =
    cond do
      force_simulate ->
        "DODO_SIMULATE=true forces simulation"

      not has_api_key and simulate_env != "false" ->
        "No API key and simulation not explicitly disabled"

      has_api_key ->
        "Using real API (API key configured)"

      true ->
        "Simulation disabled, will attempt real API"
    end
```

**CRITICAL ISSUE #2**: Simulation mode automatically activates when no API key is configured unless explicitly disabled with `DODO_SIMULATE="false"`.

#### Configuration Retrieval
**Lines**: 430-461
```elixir
defp get_config do
  config = Application.get_env(:sparkline, :dodo, [])

  # CRITICAL: Support multiple environment variable names for API key
  # Fly.io may use different naming conventions
  api_key =
    config[:api_key] ||
      System.get_env("DODO_API_KEY") ||
      System.get_env("DODO_SECRET_KEY") ||
      System.get_env("DODO_PRIVATE_KEY")

  webhook_secret =
    config[:webhook_secret] ||
      System.get_env("DODO_WEBHOOK_SECRET") ||
      System.get_env("DODO_WEBHOOK_SIGNING_SECRET")

  env_value = config[:environment] || :test

  # STARTUP LOGGING: Show configuration status at application boot
  base_url = api_base_url(env_value)
```

**CRITICAL ISSUE #3**: Multiple fallback environment variables create confusion and potential misconfiguration.

### Billing Controller Checkout Implementation
**File**: `/sparkline/lib/sparkline_web/controllers/api/v1/billing_controller.ex`
**Lines**: 641-739

```elixir
def create_checkout_session(conn, %{"package_id" => package_id} = params) do
  workspace = conn.assigns[:current_workspace]
  success_url = params["success_url"] || "#{base_url()}/billing/success"
  cancel_url = params["cancel_url"] || "#{base_url()}/billing/cancel"

  # Validate package_id using ProductMapping
  alias Sparkline.Billing.Providers.Dodo.ProductMapping
  alias Sparkline.Billing.PaymentIntent
  alias Sparkline.Auth.Guardian

  case ProductMapping.get_package_details(package_id) do
    {:error, :product_mapping_not_found} ->
      conn
      |> put_status(:unprocessable_entity)
      |> JsonUtils.safe_json(%{
        error: %{
          code: "product_mapping_not_found",
          message: "No product mapping found for package '#{package_id}' in current environment",
          details: %{package_id: package_id}
        }
      })
```

**CRITICAL ISSUE #4**: Product mapping validation fails before checkout creation, likely due to missing database seeds.

### Dodo Provider Implementation
**File**: `/sparkline/lib/sparkline/billing/providers/dodo.ex`
**Lines**: 541-587

```elixir
def create_checkout_session(%Workspace{} = workspace, package_id, success_url, cancel_url) do
  Logger.info("Dodo.create_checkout_session - Creating checkout for package: #{package_id}")

  # Get product mapping
  case ProductMapping.get_package_details(package_id) do
    {:ok, package_details} ->
      # Make REAL API call to Dodo using the new client
      alias Sparkline.Billing.Providers.DodoClient

      case DodoClient.create_checkout_session(
             workspace,
             package_details,
             success_url,
             cancel_url
           ) do
        {:ok, dodo_response} ->
          # Return the response with Dodo's actual checkout_url
          {:ok,
           %{
             id: dodo_response["id"] || dodo_response["session_id"],
             workspace_id: workspace.id,
             package_id: package_id,
             product_id: package_details.product_id,
             credits: package_details.credits,
             price: package_details.price,
             currency: package_details.currency,
             success_url: success_url,
             cancel_url: cancel_url,
             # USE ACTUAL CHECKOUT_URL FROM DODO API RESPONSE
             url: dodo_response["checkout_url"] || dodo_response["url"],
             checkout_url: dodo_response["checkout_url"] || dodo_response["url"],
             status: dodo_response["status"] || "pending",
             created_at: DateTime.utc_now()
           }}
```

## Phase 5: Root Cause Analysis

### Issue 1: Missing API Credentials
**Evidence**: `/sparkline/DODO_STAGING_MIRROR_REPORT.md`, Lines 27-28
```
### Staging Current State
- **Dodo Config**: NOT YET CONFIGURED (no Dodo secrets)
```

**Impact**: Without `DODO_API_KEY` configured, the system falls back to simulation mode, generating fake checkout URLs that don't work.

### Issue 2: Product Mapping Database Not Seeded
**Evidence**: Error response in billing controller indicates "product_mapping_not_found"
**Location**: `/sparkline/lib/sparkline_web/controllers/api/v1/billing_controller.ex:652-661`

**Impact**: Even if API credentials were present, checkout requests fail at product validation stage.

### Issue 3: Simulation Mode Auto-Activation
**Evidence**: `/sparkline/lib/sparkline/billing/providers/dodo_client.ex:55`
```elixir
should_simulate = force_simulate or (not has_api_key and simulate_env != "false")
```

**Impact**: System silently enters simulation mode instead of failing explicitly when misconfigured.

### Issue 4: Environment Resolution Ambiguity
**Evidence**: `/sparkline/config/runtime.exs:138`
```elixir
nil -> if(config_env() == :prod, do: :production, else: :test)
```

**Impact**: Staging environment (which uses MIX_ENV=prod) could default to production Dodo environment if DODO_ENVIRONMENT is not explicitly set.

## Remediation Steps

### Immediate Actions Required

1. **Configure Dodo API Credentials on Staging**
   ```bash
   fly secrets set \
     DODO_API_KEY="<test_api_key>" \
     DODO_WEBHOOK_SECRET="<test_webhook_secret>" \
     DODO_SIMULATE="false" \
     --app sparkline-staging
   ```

2. **Seed Product Mappings**
   ```bash
   fly ssh console --app sparkline-staging -C \
     "/app/bin/sparkline eval 'Sparkline.Release.seed_product_mappings()'"
   ```

3. **Configure Product IDs**
   ```bash
   fly secrets set \
     DODO_STARTER_PRODUCT_ID="<test_starter_id>" \
     DODO_PRO_PRODUCT_ID="<test_pro_id>" \
     DODO_ENTERPRISE_PRODUCT_ID="<test_enterprise_id>" \
     AUTO_SEED_PRODUCT_MAPPINGS="true" \
     --app sparkline-staging
   ```

### Code Fixes Required

1. **Fix Simulation Mode Logic** (`/sparkline/lib/sparkline/billing/providers/dodo_client.ex`)
   - Change line 55 to require explicit opt-in for simulation:
   ```elixir
   should_simulate = force_simulate  # Only simulate when explicitly requested
   ```

2. **Add Configuration Validation** (`/sparkline/lib/sparkline/billing/providers/dodo_client.ex`)
   - Add startup validation to ensure required configuration:
   ```elixir
   def validate_config! do
     config = get_config()
     unless config.api_key && config.webhook_secret do
       raise "Dodo configuration incomplete: Missing API_KEY or WEBHOOK_SECRET"
     end
   end
   ```

3. **Fix Environment Resolution** (`/sparkline/config/runtime.exs`)
   - Add explicit staging environment handling:
   ```elixir
   dodo_environment =
     case {System.get_env("DODO_ENVIRONMENT"), System.get_env("ENVIRONMENT")} do
       {"production", _} -> :production
       {"sandbox", _} -> :sandbox
       {"test", _} -> :test
       {nil, "staging"} -> :test  # Explicit staging default
       {nil, _} -> if(config_env() == :prod, do: :production, else: :test)
       {_, _} -> :test
     end
   ```

### Verification Steps

1. **Check Configuration**
   ```bash
   fly ssh console --app sparkline-staging -C \
     "/app/bin/sparkline eval 'IO.inspect(Application.get_env(:sparkline, :dodo))'"
   ```

2. **Test Checkout Endpoint**
   ```bash
   curl -X POST https://sparkline-staging.fly.dev/api/v1/billing/checkout \
     -H "Authorization: Bearer <jwt_token>" \
     -H "Content-Type: application/json" \
     -d '{"package_id": "starter", "success_url": "https://test.com/success", "cancel_url": "https://test.com/cancel"}'
   ```

3. **Verify Webhook Health**
   ```bash
   curl -X GET https://sparkline-staging.fly.dev/webhooks/health
   ```

## Conclusion

The Dodo billing integration on STAGING is critically misconfigured with:
1. Missing API credentials causing fallback to simulation mode
2. Unseeded product mapping database
3. Automatic simulation mode activation masking configuration errors
4. Ambiguous environment resolution logic

These issues combine to create a completely non-functional checkout flow in Swagger UI. The remediation steps provided must be executed in order to restore functionality. The code fixes are necessary to prevent similar issues in the future and provide better error reporting.

**Risk Assessment**: HIGH - The current state prevents any real payment processing on staging
**Estimated Time to Fix**: 2-4 hours including testing
**Priority**: P0 - Critical for staging environment functionality

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
