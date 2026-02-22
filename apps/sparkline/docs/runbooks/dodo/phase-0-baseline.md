# Phase 0: Baseline Snapshot Report
**Generated**: 2026-01-17
**Repository**: /Users/linhnguyen/dev/prismatic-platform/sparkline
**Target**: https://api.viral.expert (STAGING)

## Executive Summary
Captured complete baseline state of Dodo billing integration on STAGING before any modifications.

## Repository State

### Git Information
- **Current Directory**: `/Users/linhnguyen/dev/prismatic-platform/sparkline`
- **Current Commit**: `3bbf6afb2d9549f9e68c91d3d6bf27db2df06706`
- **Modified Files**: 7 files modified, multiple untracked test/report files
- **App Name**: `sparkline` (confirmed from fly.toml)

## Route Inventory

### Dodo-Specific Routes (Evidence: mix phx.routes)
```
POST    /webhooks/dodo                       SparklineWeb.WebhookController :dodo
GET     /webhooks/test-dodo-config          SparklineWeb.Api.V1.DodoTestController :test_config
POST    /api/v1/billing/webhooks/dodo      SparklineWeb.Api.V1.BillingController :process_dodo_webhook
```

### General Billing Routes
```
POST    /api/v1/billing/checkout            Create checkout session
GET     /api/v1/billing/subscription        Get subscription
PUT     /api/v1/billing/subscription        Update subscription
DELETE  /api/v1/billing/subscription        Cancel subscription
GET     /api/v1/billing/usage              Get usage
GET     /api/v1/billing/purchases           List purchases
GET     /api/v1/billing/quota/:event_type   Check quota
GET     /api/v1/billing/invoices            List invoices
GET     /api/v1/billing/invoices/:id        Get invoice
GET     /api/v1/billing/reconciliation      Reconciliation report
GET     /api/v1/billing/payment_methods     List payment methods
POST    /api/v1/billing/payment_methods     Add payment method
DELETE  /api/v1/billing/payment_methods/:id Remove payment method
PUT     /api/v1/billing/payment_methods/:id/default Set default payment method
POST    /api/v1/billing/portal              Create portal session
GET     /api/v1/billing/plans               List plans
```

### Dev/Sandbox Routes
```
GET     /api/v1/dev/billing/test_cards      Test cards
POST    /api/v1/dev/billing/simulate_payment Simulate payment
POST    /api/v1/dev/billing/generate_invoice Generate invoice
```

## Configuration Evidence

### File: config/billing_providers.exs (Lines 30-43)
```elixir
config :sparkline, :dodo,
  api_key: System.get_env("DODO_API_KEY"),
  webhook_secret: System.get_env("DODO_WEBHOOK_SECRET"),
  environment: if(config_env() == :prod, do: :production, else: :sandbox),
  products: %{
    test: %{
      "starter" => System.get_env("DODO_PRODUCT_TEST_STARTER", "pdt_0NVgfw3xekACXtEBDfnWf"),
      "pro" => System.get_env("DODO_PRODUCT_TEST_PRO", "pdt_0NW0UkePdYk623AZeRwpZ")
    },
    production: %{
      "starter" => System.get_env("DODO_PRODUCT_PROD_STARTER"),
      "pro" => System.get_env("DODO_PRODUCT_PROD_PRO")
    }
  }
```

### File: config/runtime.exs (Lines 133-158)
```elixir
dodo_environment =
  case System.get_env("DODO_ENVIRONMENT") do
    "production" -> :production
    "sandbox" -> :sandbox
    "test" -> :test
    nil -> if(config_env() == :prod, do: :production, else: :test)
    _ -> :test
  end

config :sparkline, :dodo,
  api_key: System.get_env("DODO_API_KEY"),
  webhook_secret: System.get_env("DODO_WEBHOOK_SECRET"),
  environment: dodo_environment

config :sparkline, :product_mappings,
  dodo_starter_product_id: System.get_env("DODO_STARTER_PRODUCT_ID"),
  dodo_pro_product_id: System.get_env("DODO_PRO_PRODUCT_ID"),
  dodo_enterprise_product_id: System.get_env("DODO_ENTERPRISE_PRODUCT_ID"),
  auto_seed: System.get_env("AUTO_SEED_PRODUCT_MAPPINGS", "true") == "true"

config :sparkline, :billing_provider_name, System.get_env("BILLING_PROVIDER", "dodo")
```

### File: fly.toml (Line 18)
```toml
DODO_ENVIRONMENT = 'test'  # CRITICAL: Force test environment for Dodo payments
```

## Dodo Client Configuration

### File: lib/sparkline/billing/providers/dodo_client.ex (Lines 21-29)
```elixir
# API Endpoints by environment - CORRECT DODO DOMAINS
@production_base_url "https://live.dodopayments.com"
@sandbox_base_url "https://test.dodopayments.com"
@test_base_url "https://test.dodopayments.com"

# Checkout redirect URLs by environment (for user redirects only, NOT API calls)
@production_checkout_url "https://checkout.dodopayments.com"
@sandbox_checkout_url "https://sandbox.checkout.dodopayments.com"
@test_checkout_url "https://test.checkout.dodopayments.com"
```

### Simulation Control (Lines 48-50)
```elixir
# CRITICAL FIX: Only simulate when explicitly requested via DODO_SIMULATE="true"
simulate_env = System.get_env("DODO_SIMULATE")
force_simulate = simulate_env == "true"
```

## Live Endpoint Tests

### Test 1: Billing Plans (Protected)
**Request**: `GET https://api.viral.expert/api/v1/billing/plans`
**Response**: `{"error":{"code":"unauthorized","message":"Authentication required"}}`
**Status**: ✅ Endpoint active, authentication working

### Test 2: Dodo Config Endpoint
**Request**: `GET https://api.viral.expert/webhooks/test-dodo-config`
**Response**:
```json
{
  "config": {
    "api_key_present": true,
    "webhook_secret_present": true
  },
  "environment": "test",
  "mix_env": "prod",
  "dodo_env_var": "test",
  "checkout_base": "https://test.checkout.dodopayments.com",
  "sample_checkout_url": "https://test.checkout.dodopayments.com/buy/pdt_0NVgfw3xekACXtEBDfnWf?session=sess_test_206314"
}
```
**Status**: ✅ Dodo configured with TEST environment

## OpenAPI Specification

### Dodo/Billing Endpoints in OpenAPI
```
/api/v1/billing/checkout
/api/v1/billing/invoices
/api/v1/billing/invoices/{id}
/api/v1/billing/payment_methods
/api/v1/billing/payment_methods/{id}
/api/v1/billing/payment_methods/{id}/default
/api/v1/billing/portal
/api/v1/billing/purchases
/api/v1/billing/quota/{event_type}
/api/v1/billing/reconciliation
/api/v1/billing/usage
/api/v1/billing/webhooks/dodo
/api/v1/dev/billing/generate_invoice
/api/v1/dev/billing/simulate_payment
/api/v1/dev/billing/simulate_usage
/api/v1/dev/billing/test_cards
```

## Database Schema

### Product Mapping Migration
**File**: priv/repo/migrations/20260113050002_allow_null_environment_in_product_mappings.exs

Supports three levels of product mapping:
1. Workspace-specific mappings (highest priority)
2. Global mappings with environment
3. Global mappings without environment (fallback)

### Product Mapping Module
**File**: lib/sparkline/billing/provider_product_mapping.ex

## Product Mapping Seeding

### Environment Variables Required
- `DODO_STARTER_PRODUCT_ID` - Maps to starter package
- `DODO_PRO_PRODUCT_ID` - Maps to pro package
- `DODO_ENTERPRISE_PRODUCT_ID` - Maps to enterprise package (optional)

### Seeding Mechanisms
1. **Auto-seed on boot**: `AUTO_SEED_PRODUCT_MAPPINGS=true` (default)
2. **Mix task**: `mix billing.seed_product_mappings`
3. **Runtime worker**: `ProductMappingSeederWorker`

## Key Findings

### ✅ Positive Indicators
1. Dodo API credentials present (`api_key_present: true, webhook_secret_present: true`)
2. Environment correctly set to `test`
3. Routes properly configured for Dodo webhooks
4. OpenAPI spec includes Dodo webhook endpoint
5. Client configured with correct Dodo API URLs

### ⚠️ Configuration Issues
1. **DODO_SIMULATE not explicitly set** - May default to simulation mode
2. **Product IDs not visible** - Need to verify DODO_STARTER_PRODUCT_ID, DODO_PRO_PRODUCT_ID are set
3. **ProductMappings not verified** - Database may lack seeded mappings

### 🔴 Critical Requirements for Next Phase
1. Set `DODO_SIMULATE=false` to disable simulation
2. Verify/set product ID environment variables
3. Seed ProductMapping database records
4. Test complete checkout → payment → webhook flow

## File Inventory

### Core Dodo Implementation Files
- `lib/sparkline/billing/providers/dodo.ex` - Main provider module
- `lib/sparkline/billing/providers/dodo_client.ex` - HTTP client
- `lib/sparkline_web/controllers/api/v1/dodo_test_controller.ex` - Test controller
- `lib/sparkline/billing/product_mapping_seeder.ex` - Product mapping seeder
- `lib/sparkline/billing/provider_product_mapping.ex` - Product mapping schema

### Configuration Files
- `config/billing_providers.exs` - Provider configuration
- `config/runtime.exs` - Runtime configuration
- `fly.toml` - Fly.io deployment configuration

## Baseline Established
Phase 0 complete. System state captured. Ready for Phase 1 configuration changes.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
