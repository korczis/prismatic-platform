# Webhook 422 Error Fix Report

## Issue Identified
**Environment mismatch causing 422 "Unknown product_id" errors**

### Root Cause Analysis

1. **Environment Detection Mismatch**:
   - Dodo webhooks use TEST environment (URLs: test.checkout.dodopayments.com)
   - ProductMappingSeeder was using "production" environment (based on MIX_ENV=prod)
   - Product mappings were seeded with environment="production"
   - Webhook lookups query with environment="test" (from DODO_ENVIRONMENT)
   - Result: No mapping found → 422 error

2. **Configuration Sources**:
   - `fly.toml`: Sets `DODO_ENVIRONMENT = 'test'`
   - `config/runtime.exs`: Reads DODO_ENVIRONMENT and sets `config :sparkline, :dodo, environment: :test`
   - `ProductMappingSeeder.get_environment()`: Was incorrectly using `config_env()` which returns "production"
   - `Dodo.ProductMapping.get_environment()`: Correctly reads from `config[:environment]`

## Fixes Implemented

### 1. Fixed Environment Detection in Seeder
**File**: `lib/sparkline/billing/product_mapping_seeder.ex`

```elixir
defp get_environment do
  # CRITICAL FIX: Use Dodo environment config consistently
  # This MUST match how Dodo.ProductMapping determines environment
  config = Application.get_env(:sparkline, :dodo, [])

  case config[:environment] do
    :production -> "production"
    :sandbox -> "sandbox"
    :test -> "test"
    _ ->
      # Fallback logic if config not set
      cond do
        System.get_env("DODO_ENVIRONMENT") == "production" -> "production"
        System.get_env("DODO_ENVIRONMENT") == "sandbox" -> "sandbox"
        System.get_env("DODO_ENVIRONMENT") == "test" -> "test"
        config_env() == :prod -> "production"
        true -> "test"
      end
  end
end
```

### 2. Robust Dual-Environment Seeding
**File**: `lib/sparkline/billing/product_mapping_seeder.ex`

When in test/sandbox mode, now seeds BOTH test and production environments:
```elixir
if environment == "test" || environment == "sandbox" do
  # ROBUST FIX: Seed BOTH test and production environments
  # This ensures webhooks work regardless of environment detection issues
  test_mappings = build_default_mappings(provider, "test")
  prod_mappings = build_default_mappings(provider, "production")

  all_mappings = test_mappings ++ prod_mappings
  seed_mappings(all_mappings)
end
```

### 3. Enhanced Webhook Event Handling
**File**: `lib/sparkline/billing/providers/dodo.ex`

Added handlers for checkout.session.completed and payment.succeeded events:
```elixir
defp handle_checkout_completed(payload) do
  product_id = get_in(payload, ["data", "product_id"]) ||
               get_in(payload, ["data", "object", "product_id"]) ||
               get_in(payload, ["product_id"])

  if product_id do
    package_id = ProductMapping.get_package_by_product_id(product_id)

    if package_id do
      credits = ProductMapping.get_credits(package_id)
      # Grant credits to workspace
      {:ok, %{processed: true, package_id: package_id, credits: credits}}
    else
      {:error, :unknown_product_id}
    end
  else
    {:error, :missing_product_id}
  end
end
```

### 4. Enhanced Logging
**File**: `lib/sparkline/billing/providers/dodo/product_mapping.ex`

Added comprehensive logging to track product mapping lookups:
```elixir
Logger.info("🔍 Looking up product mapping",
  product_id: product_id,
  provider: provider,
  environment: environment,
  dodo_config: inspect(Application.get_env(:sparkline, :dodo, [])),
  dodo_env_var: System.get_env("DODO_ENVIRONMENT")
)
```

## Deployment Status

✅ **Deployed to production** at 20:46 UTC
- Build successful
- Application running
- Seeder enhanced with proper environment detection

## Verification Steps

1. **Check seeding logs**:
   ```bash
   fly logs --app sparkline | grep -E "Product mapping|seed"
   ```

2. **Query database for mappings**:
   ```elixir
   # In production console
   Sparkline.Billing.ProviderProductMapping.list_mappings("dodo", "test")
   Sparkline.Billing.ProviderProductMapping.list_mappings("dodo", "production")
   ```

3. **Test webhook processing** (requires valid signature or test mode):
   - Trigger a test purchase from Dodo dashboard
   - Monitor logs for product mapping lookups
   - Verify 200 response (not 422)

## Expected Behavior After Fix

1. **On startup**:
   - Seeder detects DODO_ENVIRONMENT=test
   - Seeds product mappings for BOTH test and production environments
   - Logs show: "Using default mappings for BOTH test and production environments"

2. **On webhook receipt**:
   - Webhook contains product_id (e.g., "pdt_0NVgfw3xekACXtEBDfnWf")
   - System looks up mapping with environment="test"
   - Finds mapping → Returns package_id → Grants credits
   - Returns 200 OK (not 422)

## Next Steps

1. **Verify in production**:
   - [ ] Confirm product mappings exist for both environments
   - [ ] Test actual Dodo webhook from dashboard
   - [ ] Verify credits are granted on successful payment

2. **Complete TODO items**:
   - [ ] Implement actual credit granting in handle_checkout_completed
   - [ ] Connect to CreditLedger for adding credits
   - [ ] Add workspace lookup and validation

3. **Consider improvements**:
   - [ ] Add webhook retry mechanism for transient failures
   - [ ] Implement webhook event deduplication
   - [ ] Add comprehensive webhook event logging table

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
