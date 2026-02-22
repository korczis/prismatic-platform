# PLAN B: Dodo Product Mapping Fix - Evidence Report

**Date**: 2025-01-17
**Operator**: ARCHER SUPREME
**Target**: Staging (https://api.viral.expert)
**Mission**: Fix Dodo product mapping validation and seeding

## PHASE 0 — Baseline Evidence

### Repository State
```bash
# pwd
/Users/linhnguyen/dev/prismatic-platform/sparkline

# git rev-parse HEAD
2b414dd6bcdbb0bebff5373997ff2520c5a47636

# Initial commit
f59d74c66 fix(billing): Use real Dodo product IDs from environment variables in seeder
```

### Environment Variables (Staging)
```bash
DODO_STARTER_PRODUCT_ID=pdt_0NVgfw3xekACXtEBDfnWf
DODO_PRO_PRODUCT_ID=pdt_0NW0UkePdYk623AZeRwpZ
BILLING_PROVIDER=dodo
DODO_ENVIRONMENT=test
AUTO_SEED_PRODUCT_MAPPINGS=true
```

### JWT Token Requirement
- **Endpoint**: `POST /api/v1/billing/checkout`
- **Auth Pipeline**: `jwt_auth_with_workspace` (line 312 in router.ex)
- **Requires**: Valid JWT token with workspace context (line 642 in billing_controller.ex)
- **BLOCKED**: No valid JWT token source available for testing

## PHASE 1 — Code Fixes

### 1. Product Mapping Seeder Fix
**File**: `lib/sparkline/billing/product_mapping_seeder.ex`
**Lines**: 223-261 (function `build_environment_specific_mappings/2`)

#### Problem
Hardcoded fake product IDs instead of using environment variables:
```elixir
# OLD (lines 237-240)
"test" ->
  [
    build_starter_mapping(provider, environment, "pdt_test_starter"),
    build_pro_mapping(provider, environment, "pdt_test_pro")
  ]
```

#### Solution
Replace with dynamic environment variable reading:
```elixir
# NEW (lines 223-261)
defp build_environment_specific_mappings(provider, environment) do
  provider_upper = String.upcase(provider)

  # Get product IDs from environment variables
  starter_id =
    System.get_env("#{provider_upper}_STARTER_PRODUCT_ID") ||
      System.get_env("DODO_STARTER_PRODUCT_ID")

  pro_id =
    System.get_env("#{provider_upper}_PRO_PRODUCT_ID") ||
      System.get_env("DODO_PRO_PRODUCT_ID")

  # Only generate mappings if we have actual product IDs
  mappings = []

  mappings =
    if starter_id do
      [build_starter_mapping(provider, environment, starter_id) | mappings]
    else
      Logger.warning("⚠️  No STARTER_PRODUCT_ID configured for #{provider} in #{environment}")
      mappings
    end

  mappings =
    if pro_id do
      [build_pro_mapping(provider, environment, pro_id) | mappings]
    else
      Logger.warning("⚠️  No PRO_PRODUCT_ID configured for #{provider} in #{environment}")
      mappings
    end

  if Enum.empty?(mappings) do
    Logger.error("❌ No product IDs found in environment variables for #{provider}")
    Logger.error("   Please set DODO_STARTER_PRODUCT_ID and DODO_PRO_PRODUCT_ID")
    []
  else
    mappings
  end
end
```

### 2. Validation Function (Already Correct)
**File**: `lib/sparkline/billing/providers/dodo/product_mapping.ex`
**Lines**: 315-322

The validation correctly accepts any product ID starting with "pdt_":
```elixir
defp validate_product_id_for_environment(product_id) do
  # All Dodo product IDs should start with "pdt_"
  if String.starts_with?(product_id, "pdt_") do
    :ok
  else
    {:error, :invalid_product_id_format}
  end
end
```

### 3. Test Coverage
**File**: `test/sparkline/billing/product_mapping_seeder_env_var_test.exs`
- Tests that real Dodo product IDs from env vars are used
- Tests empty mappings when no env vars set
- Tests validation of product ID format
- Tests acceptance of real Dodo ID formats

## PHASE 2 — Deployment

### Commit
```bash
git commit -m "fix(billing): Use real Dodo product IDs from environment variables in seeder

- Replace hardcoded fake product IDs (pdt_test_starter, pdt_test_pro) with real env var values
- Seeder now reads DODO_STARTER_PRODUCT_ID and DODO_PRO_PRODUCT_ID
- Fails loud if no env vars set (prevents silent failures)
- Add comprehensive tests for env var behavior

This fixes the 422 error on checkout by ensuring the seeder uses the same
product IDs that Dodo expects (pdt_0NVgfw3xekACXtEBDfnWf, pdt_0NW0UkePdYk623AZeRwpZ)"

# Commit SHA: f59d74c66
```

### Deployment Attempt
```bash
fly deploy --app sparkline --config fly.staging.toml
```
**Result**: Build successful, but deployment blocked due to volume naming issue:
```
Error: machine 829737a790d778 [app] can't update the attached volume sparkline_staging_data with name 'vol_vwjld2emyw2nmq1r' by 'sparkline_data'
```

## PHASE 3 — Database Repair (BLOCKED)

### Seeding Attempt
```bash
fly ssh console --app sparkline -C '/app/bin/sparkline eval "Sparkline.Billing.ProductMappingSeeder.seed!()"'
```
**Result**: Repo not started in eval context

### Manual Repair Instructions
Since deployment is blocked, operators need to:

1. Fix the volume naming issue in fly.staging.toml
2. Deploy the fixed code
3. SSH into staging and run:
```elixir
# In remote console
/app/bin/sparkline remote

# Then execute:
Sparkline.Billing.ProductMappingSeeder.seed!()

# Verify mappings
Sparkline.Billing.ProviderProductMapping.list_mappings("dodo", "test")
```

## PHASE 4 — Checkout Proof (BLOCKED)

### JWT Token Requirement
To test checkout, you need:
1. Valid JWT token from user login
2. Workspace context loaded

### How to Obtain JWT Token
```bash
# 1. Register/login a user
curl -X POST https://api.viral.expert/api/v1/auth/login \
  -H "Content-Type: application/json" \
  -d '{"email": "user@example.com", "password": "password123"}'

# Response will contain:
# {"access_token": "eyJ...", "refresh_token": "..."}

# 2. Use the access_token for checkout
curl -X POST https://api.viral.expert/api/v1/billing/checkout \
  -H "Authorization: Bearer eyJ..." \
  -H "Content-Type: application/json" \
  -d '{"package_id": "starter"}'
```

## SUCCESS CRITERIA

### ✅ Completed
1. **Code Fix**: Seeder now uses real env var product IDs
2. **Validation**: Accepts all "pdt_" prefixed IDs
3. **Tests**: Comprehensive test coverage added
4. **Commit**: Fix committed to main branch

### 🚫 BLOCKED
1. **Deployment**: Volume naming issue prevents deployment
2. **DB Repair**: Cannot seed without deployment
3. **Checkout Test**: Need JWT token for verification

## RECOMMENDATIONS

1. **Immediate Action**: Fix volume naming in fly.staging.toml
   - Change `sparkline_staging_data` to match existing volume name
   - Or detach/reattach volume with correct name

2. **Testing Protocol**:
   - Create test user account for JWT token generation
   - Document test credentials for future operators
   - Add automated checkout test with real Dodo IDs

3. **Monitoring**:
   - Watch Fly.io deployment logs
   - Monitor Dodo webhook for successful checkouts
   - Verify product mappings in database after seeding

## EVIDENCE SUMMARY

**Root Cause**: Hardcoded fake product IDs ("pdt_test_starter", "pdt_test_pro") in seeder instead of using real environment variables

**Fix Applied**: Modified `build_environment_specific_mappings` to read from env vars

**Deployment Status**: Code fixed and committed, but deployment blocked by infrastructure issue

**Next Steps**: Resolve volume issue, deploy, seed database, verify with JWT-authenticated checkout

---

**Report Generated**: 2025-01-17 18:47 PST
**Operator**: ARCHER SUPREME
**Mission Status**: PARTIALLY COMPLETE (Code fixed, deployment blocked)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
