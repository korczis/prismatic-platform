# DODO PRODUCT_ID INVENTORY - COMPLETE SOURCE AUDIT

**Generated**: 2026-01-16
**Repository**: sparkline
**Task**: Inventory ALL product_id sources with exact locations

## EXECUTIVE SUMMARY

This audit identifies EVERY location where Dodo product_ids can originate from in the Sparkline repository. Product IDs flow through multiple layers: configuration, database schemas, seeders, hardcoded maps, and test fixtures.

## 1. CONFIGURATION FILES

### 1.1 `/config/runtime.exs`
**Lines**: 150-155
```elixir
config :sparkline, :product_mappings,
  dodo_starter_product_id: System.get_env("DODO_STARTER_PRODUCT_ID"),
  dodo_pro_product_id: System.get_env("DODO_PRO_PRODUCT_ID"),
  dodo_enterprise_product_id: System.get_env("DODO_ENTERPRISE_PRODUCT_ID"),
  auto_seed: System.get_env("AUTO_SEED_PRODUCT_MAPPINGS", "true") == "true"
```
**Type**: Environment variable configuration
**Note**: Primary source for production product IDs

### 1.2 `/config/billing_providers.exs`
**Lines**: 34-43
```elixir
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
**Type**: Fallback configuration with hardcoded test defaults
**Note**: Contains the original test product IDs as defaults

## 2. DATABASE SCHEMAS & MIGRATIONS

### 2.1 `/lib/sparkline/billing/provider_product_mapping.ex`
**Lines**: 65-83 (Schema definition)
```elixir
schema "provider_product_mappings" do
  field :provider, :string
  field :environment, :string
  field :external_product_id, :string  # <- Stores product_id
  field :internal_package_id, :string
  field :credits, :integer
  field :price_cents, :integer
  # ... more fields
end
```
**Type**: Database schema
**Note**: Primary storage for product_id mappings

### 2.2 `/priv/repo/migrations/20260111000001_create_payment_intents.exs`
**Line**: 12
```elixir
add :product_id, :string, null: false
```
**Type**: Migration - payment intents table
**Note**: Stores product_id for payment tracking

### 2.3 `/priv/repo/migrations/20260113050000_create_provider_product_mappings.exs.skip`
**Line**: 13
```elixir
add :external_product_id, :string, null: false
```
**Type**: Migration (skipped) - product mappings table
**Note**: Database structure for product mappings

## 3. SEEDERS AND DATA FIXTURES

### 3.1 `/lib/sparkline/billing/product_mapping_seeder.ex`

#### Environment Variable Sources
**Lines**: 185-196
```elixir
starter_id =
  System.get_env("#{provider_upper}_STARTER_PRODUCT_ID") ||
  System.get_env("DODO_STARTER_PRODUCT_ID")

pro_id =
  System.get_env("#{provider_upper}_PRO_PRODUCT_ID") ||
  System.get_env("DODO_PRO_PRODUCT_ID")

enterprise_id =
  System.get_env("#{provider_upper}_ENTERPRISE_PRODUCT_ID") ||
  System.get_env("DODO_ENTERPRISE_PRODUCT_ID")
```
**Type**: Environment variable lookup with fallback chain
**Note**: Checks provider-specific then DODO-specific env vars

#### Hardcoded Test/Sandbox/Production Defaults
**Lines**: 224-246
```elixir
case environment do
  "production" ->
    [
      build_starter_mapping(provider, environment, "pdt_prod_starter"),
      build_pro_mapping(provider, environment, "pdt_prod_pro")
    ]
  "sandbox" ->
    [
      build_starter_mapping(provider, environment, "pdt_sandbox_starter"),
      build_pro_mapping(provider, environment, "pdt_sandbox_pro")
    ]
  "test" ->
    [
      build_starter_mapping(provider, environment, "pdt_test_starter"),
      build_pro_mapping(provider, environment, "pdt_test_pro")
    ]
end
```
**Type**: Hardcoded environment-specific defaults
**Note**: Used when env vars not configured

### 3.2 `/lib/mix/tasks/billing/seed_product_mappings.ex`
**Lines**: 152-153
```elixir
defp get_default_product_id("dodo", "starter", "test"), do: "pdt_0NVgfw3xekACXtEBDfnWf"
defp get_default_product_id("dodo", "pro", "test"), do: "pdt_0NW0UkePdYk623AZeRwpZ"
```
**Type**: Mix task hardcoded test defaults
**Note**: Original test product IDs as fallback

## 4. HARDCODED CONSTANTS AND MAPS

### 4.1 `/lib/sparkline/billing/providers/dodo/product_mapping.ex`
**Lines**: 40, 81-92, 328-348

**REMOVED CODE** (Line 40):
```elixir
# REMOVED: @default_products - no more hardcoded fallbacks
# All product mappings must be explicitly configured in the database
```

**Current Implementation** (Lines 81-92):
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
**Type**: Database-only lookups (no hardcoded fallbacks)
**Note**: Strict database requirement, no silent fallbacks

## 5. DEFAULT/FALLBACK VALUES IN SEEDERS

### 5.1 `/lib/sparkline/billing/provider_product_mapping.ex`
**Lines**: 380-392 (seed_from_config function)
```elixir
starter_product_id =
  System.get_env("DODO_STARTER_PRODUCT_ID") ||
  System.get_env("#{String.upcase(provider)}_STARTER_PRODUCT_ID") ||
  "pdt_0NVgfw3xekACXtEBDfnWf"  # <- Hardcoded fallback

pro_product_id =
  System.get_env("DODO_PRO_PRODUCT_ID") ||
  System.get_env("#{String.upcase(provider)}_PRO_PRODUCT_ID") ||
  "pdt_0NW0UkePdYk623AZeRwpZ"  # <- Hardcoded fallback
```
**Type**: Seeder fallback values
**Note**: DANGEROUS - Still contains original test IDs as fallbacks

## 6. TEST FIXTURES

### 6.1 `/test/sparkline/billing/provider_product_mapping_test.exs`
**Lines**: 9, 45, 163, 171, 193, 239, 253, 261
```elixir
# Line 9
external_product_id: "pdt_test_123",

# Line 163
external_product_id: "pdt_priority_test",

# Line 193
external_product_id: "pdt_test_456",

# Line 253
external_product_id: "pdt_bulk_1",

# Line 261
external_product_id: "pdt_bulk_2",
```
**Type**: Test fixtures
**Note**: Test-specific product IDs (not production)

## 7. WEBHOOK PROCESSING

### 7.1 `/lib/sparkline_web/controllers/api/v1/billing_controller.ex`
**Lines**: 1176-1180
```elixir
webhook_product_id =
  case product_cart do
    [%{"product_id" => pid} | _] when not is_nil(pid) -> pid
    _ -> data["product_id"]
  end
```
**Type**: Webhook data extraction
**Note**: Extracts product_id from incoming webhook payload

## 8. STAGING-SPECIFIC OVERRIDES

### 8.1 `/lib/mix/tasks/billing/update_staging_packages.ex`
**Lines**: 56-77
```elixir
# Update starter package
update_package(provider, environment, "starter", 49, 1900, dry_run)

# Update pro package
update_package(provider, environment, "pro", 119, 3900, dry_run)
```
**Type**: Staging environment update task
**Note**: Updates existing mappings with staging-specific pricing

### 8.2 `/lib/sparkline/billing/product_mapping_seeder.ex`
**Lines**: 254-261, 289-296 (Staging detection and pricing)
```elixir
# Staging detection
is_staging = is_staging_environment?()

# Staging pricing for starter
{credits, price_cents} =
  if is_staging do
    {49, 1900}  # Staging: $19 USD → 49 Credits
  else
    {6, 1000}   # Production: $10 USD → 6 Credits
  end
```
**Type**: Environment-aware pricing logic
**Note**: Different credits/pricing for staging vs production

## CRITICAL FINDINGS

### 🚨 HIGH RISK: Hardcoded Fallbacks Still Present
1. **`/lib/sparkline/billing/provider_product_mapping.ex:383,388`** - Original test IDs as fallbacks
2. **`/lib/mix/tasks/billing/seed_product_mappings.ex:152-153`** - Hardcoded test defaults

### ⚠️ MEDIUM RISK: Environment-Specific Logic
1. Multiple environment detection methods (staging vs production)
2. Complex fallback chains for product ID resolution
3. Different pricing/credits based on environment

### ✅ GOOD: Database-First Approach
1. Primary module (`/lib/sparkline/billing/providers/dodo/product_mapping.ex`) now requires database
2. No silent fallbacks in main lookup functions

## PRODUCT_ID FLOW DIAGRAM

```
1. ENTRY POINTS
   ├── Environment Variables (DODO_STARTER_PRODUCT_ID, etc.)
   ├── Webhook Payload (product_cart[].product_id)
   └── Database Seeds (auto_seed on startup)

2. STORAGE
   └── provider_product_mappings table
       └── external_product_id column

3. LOOKUP/RETRIEVAL
   ├── ProviderProductMapping.get_by_product_id()
   ├── ProductMapping.get_product_id() [DB-only]
   └── ProductMapping.get_package_by_product_id() [DB-only]

4. FALLBACK CHAIN (in seeders only)
   1. Provider-specific env var (e.g., STRIPE_STARTER_PRODUCT_ID)
   2. DODO-specific env var (DODO_STARTER_PRODUCT_ID)
   3. Hardcoded defaults (pdt_0NVgfw3xekACXtEBDfnWf) <- RISK!
   4. Environment-specific defaults (pdt_test_starter, etc.)
```

## RECOMMENDATIONS

1. **REMOVE** hardcoded fallbacks in `/lib/sparkline/billing/provider_product_mapping.ex:383,388`
2. **REMOVE** default product IDs in `/lib/mix/tasks/billing/seed_product_mappings.ex:152-153`
3. **REQUIRE** explicit configuration for all environments
4. **VALIDATE** product_id format matches environment (test/sandbox/production prefixes)
5. **CENTRALIZE** environment detection logic
6. **AUDIT** all test fixtures to ensure they use appropriate test product IDs

## FILES REQUIRING IMMEDIATE ATTENTION

1. `/lib/sparkline/billing/provider_product_mapping.ex` - Remove lines 383, 388
2. `/lib/mix/tasks/billing/seed_product_mappings.ex` - Remove lines 152-153
3. `/config/billing_providers.exs` - Remove hardcoded defaults in lines 36-37

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
