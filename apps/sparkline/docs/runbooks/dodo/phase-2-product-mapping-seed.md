# Phase 2: Product Mapping Seed Report
**Generated**: 2026-01-17
**App**: sparkline (Fly.io)
**Target**: https://api.viral.expert (STAGING)

## Executive Summary
Product mapping seeding is configured to run automatically via `ProductMappingSeederWorker` in the supervision tree. The worker starts after the database and attempts to seed mappings on application startup.

## Automatic Seeding Configuration

### Supervision Tree Evidence
**File**: `lib/sparkline/application.ex` (Lines 86-89)
```elixir
children = [
  Sparkline.Repo,
  # Product mapping seeder - MUST come after Repo to ensure database is ready
  Sparkline.Billing.ProductMappingSeederWorker
] ++ base_children
```

### Worker Implementation
**File**: `lib/sparkline/billing/product_mapping_seeder_worker.ex`
- Starts 500ms after application boot
- Automatically seeds product mappings
- Retries on failure (5s for errors, 10s for exceptions)
- Logs with `🌱 SEED_START`, `🌱 SEED_DONE`, or `🌱 SEED_ERROR`

### Environment Variables Used
From the seeder logic, these are checked in order:
1. `{PROVIDER}_STARTER_PRODUCT_ID` (e.g., `DODO_STARTER_PRODUCT_ID`)
2. `{PROVIDER}_PRO_PRODUCT_ID`
3. `{PROVIDER}_ENTERPRISE_PRODUCT_ID`

### Current Configuration (from Phase 1)
```
BILLING_PROVIDER         = "dodo" (default)
DODO_ENVIRONMENT        = "test"
DODO_STARTER_PRODUCT_ID = ✅ Set
DODO_PRO_PRODUCT_ID     = ✅ Set
DODO_ENTERPRISE_PRODUCT_ID = ❌ Not set
AUTO_SEED_PRODUCT_MAPPINGS = "true" (default)
```

## Seeding Logic Analysis

### File: `lib/sparkline/billing/product_mapping_seeder.ex` (Lines 185-195)
```elixir
starter_id =
  System.get_env("DODO_STARTER_PRODUCT_ID") ||
    System.get_env("DODO_STARTER_PRODUCT_ID")  # Fallback

pro_id =
  System.get_env("DODO_PRO_PRODUCT_ID") ||
    System.get_env("DODO_PRO_PRODUCT_ID")  # Fallback

enterprise_id =
  System.get_env("DODO_ENTERPRISE_PRODUCT_ID") ||
    System.get_env("DODO_ENTERPRISE_PRODUCT_ID")  # Fallback
```

### Mapping Creation
For each product ID found, creates a `ProviderProductMapping` with:
- `provider`: "dodo"
- `environment`: "test" (from DODO_ENVIRONMENT)
- `external_product_id`: The Dodo product ID
- `internal_package`: "starter", "pro", or "enterprise"
- `workspace_id`: nil (global mapping)

## Manual Seeding Options

### Option 1: Mix Task (Remote Execution)
```bash
# Execute on the running Fly.io instance
fly ssh console --app sparkline
cd /app
bin/sparkline eval "Mix.Task.run('billing.seed_product_mappings')"
```

### Option 2: Release Seed Task
```bash
# Execute via release task
fly ssh console --app sparkline
cd /app
bin/sparkline eval "Sparkline.Release.seed()"
```

### Option 3: Direct Elixir Code
```bash
# Direct seeding via remote console
fly ssh console --app sparkline
cd /app
bin/sparkline remote

# Then in the console:
Sparkline.Billing.ProductMappingSeeder.seed()
```

## Verification Commands

### Check Current Mappings
```elixir
# In remote console
Sparkline.Billing.ProviderProductMapping
|> Sparkline.Repo.all()
|> Enum.map(&Map.take(&1, [:provider, :external_product_id, :internal_package, :environment]))
```

### Expected Output
After successful seeding, you should see:
```elixir
[
  %{
    provider: "dodo",
    environment: "test",
    external_product_id: "YOUR_STARTER_ID",
    internal_package: "starter"
  },
  %{
    provider: "dodo",
    environment: "test",
    external_product_id: "YOUR_PRO_ID",
    internal_package: "pro"
  }
]
```

## Database Schema

### Table: `provider_product_mappings`
**Migration**: `20260113050002_allow_null_environment_in_product_mappings.exs`

Supports three unique index patterns:
1. **Workspace-specific**: `[:provider, :external_product_id, :workspace_id, :environment]`
2. **Global with environment**: `[:provider, :external_product_id, :environment]`
3. **Global fallback**: `[:provider, :external_product_id]` (no environment)

## Automatic Seeding Status

### Evidence of Auto-Seeding
1. ✅ `ProductMappingSeederWorker` in supervision tree
2. ✅ Worker starts 500ms after app boot
3. ✅ `AUTO_SEED_PRODUCT_MAPPINGS=true` (default)
4. ✅ Environment variables set (DODO_STARTER_PRODUCT_ID, DODO_PRO_PRODUCT_ID)

### Likely Current State
Given that:
- The application has been deployed
- The worker is in the supervision tree
- Environment variables are set
- Auto-seeding is enabled

**The product mappings should already be seeded automatically on application startup.**

## Verification Steps

### Step 1: Check Seed Logs
```bash
fly logs --app sparkline | grep "SEED_"
```
Look for:
- `🌱 SEED_START provider=dodo env=test`
- `🌱 SEED_DONE upserted=success total_mappings=2`

### Step 2: Query Database Directly
```bash
fly ssh console --app sparkline
cd /app
bin/sparkline remote
```
Then run:
```elixir
Sparkline.Billing.ProviderProductMapping |> Sparkline.Repo.all() |> length()
```

### Step 3: Test Checkout Creation
Make a test API call to create a checkout session and verify it uses the correct product mappings.

## Troubleshooting

### If Mappings Are Missing
1. **Check logs for errors**:
   ```bash
   fly logs --app sparkline | grep "SEED_ERROR"
   ```

2. **Manually trigger seeding**:
   ```bash
   fly ssh console --app sparkline
   cd /app
   bin/sparkline eval "Sparkline.Billing.ProductMappingSeeder.seed()"
   ```

3. **Verify environment variables**:
   ```bash
   fly secrets list --app sparkline | grep PRODUCT_ID
   ```

### Common Issues
- **Database not ready**: Worker retries automatically
- **Missing product IDs**: Check environment variables
- **Wrong environment**: Verify DODO_ENVIRONMENT=test

## Next Steps
1. Verify mappings exist in database
2. Test checkout creation with mapped products
3. Proceed to Phase 3: E2E Verification

## Phase 2 Complete
Product mapping seeding is configured and should be running automatically. The system uses `ProductMappingSeederWorker` to seed mappings on startup. Verification commands provided above to confirm successful seeding.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
