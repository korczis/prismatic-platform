# Phase 1: Secrets & Environment Configuration Report
**Generated**: 2026-01-17
**App**: sparkline (Fly.io)
**Target**: https://api.viral.expert (STAGING)

## Executive Summary
Configuration analysis complete. Dodo integration is properly configured with TEST environment credentials. DODO_SIMULATE is NOT set (good - simulation disabled by default).

## Current Configuration Status

### Fly.io App Verification
- **App Name**: `sparkline`
- **Hostname**: `sparkline.fly.dev`
- **Region**: `sjc`
- **Status**: Running (Machine ID: 829737a790d778)

### Existing Dodo Secrets (CONFIRMED SET)
```
DODO_API_KEY              ✅ Set (digest: 3b0d1412ff82cfb6)
DODO_WEBHOOK_SECRET       ✅ Set (digest: 5bbc2cb0f1f89a7d)
DODO_ENVIRONMENT          ✅ Set (digest: 4c0aa095b539b701)
DODO_STARTER_PRODUCT_ID   ✅ Set (digest: ed301ae0372fd5d3)
DODO_PRO_PRODUCT_ID       ✅ Set (digest: c1b70e843017ea87)
DODO_SIMULATE             ❌ Not set (GOOD - defaults to false)
```

### Live Configuration Test
**Endpoint**: `GET https://api.viral.expert/webhooks/test-dodo-config`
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
  "sample_checkout_url": "https://test.checkout.dodopayments.com/buy/pdt_0NVgfw3xekACXtEBDfnWf?session=sess_test_553384"
}
```

## Environment Configuration Analysis

### Current State
1. **DODO_ENVIRONMENT**: Set to `"test"` ✅
2. **API Credentials**: Both API key and webhook secret present ✅
3. **Product IDs**: Both STARTER and PRO product IDs configured ✅
4. **Simulation Mode**: DODO_SIMULATE not set (defaults to false) ✅
5. **Checkout URL**: Correctly using test.checkout.dodopayments.com ✅

### Configuration Resolution Path
From `config/runtime.exs`:
```elixir
dodo_environment =
  case System.get_env("DODO_ENVIRONMENT") do
    "test" -> :test  # ← Current setting
    ...
  end
```

From `lib/sparkline/billing/providers/dodo_client.ex`:
```elixir
@test_base_url "https://test.dodopayments.com"
@test_checkout_url "https://test.checkout.dodopayments.com"
```

## Recommended Actions (IF NEEDED)

### To Update Dodo Credentials (Replace with actual values)
```bash
# Update API key (get from Dodo dashboard)
fly secrets set DODO_API_KEY="YOUR_TEST_API_KEY" --app sparkline

# Update webhook secret (get from Dodo dashboard)
fly secrets set DODO_WEBHOOK_SECRET="YOUR_TEST_WEBHOOK_SECRET" --app sparkline
```

### To Explicitly Disable Simulation (OPTIONAL - already disabled)
```bash
# Only needed if you want to be explicit
fly secrets set DODO_SIMULATE="false" --app sparkline
```

### To Update Product IDs (If different from current)
```bash
# Update starter product ID
fly secrets set DODO_STARTER_PRODUCT_ID="YOUR_STARTER_PRODUCT_ID" --app sparkline

# Update pro product ID
fly secrets set DODO_PRO_PRODUCT_ID="YOUR_PRO_PRODUCT_ID" --app sparkline

# Optional: Add enterprise product ID
fly secrets set DODO_ENTERPRISE_PRODUCT_ID="YOUR_ENTERPRISE_PRODUCT_ID" --app sparkline
```

### To Deploy Changes (After setting secrets)
```bash
# Deploy the application to apply new secrets
fly deploy --app sparkline
```

## Critical Validation Points

### ✅ Confirmed Working
1. Dodo API credentials are present and active
2. Environment is correctly set to TEST
3. Product IDs are configured for STARTER and PRO packages
4. Simulation is disabled (DODO_SIMULATE not set)
5. Webhook secret is configured for signature validation

### ⚠️ Operator Coordination Required
Before proceeding to Phase 2:
1. **Verify API credentials** are correct for TEST environment
2. **Confirm Product IDs** match your Dodo dashboard:
   - STARTER: Currently set (hidden)
   - PRO: Currently set (hidden)
3. **Webhook URL** configured in Dodo dashboard:
   - Should point to: `https://api.viral.expert/api/v1/billing/webhooks/dodo`

## Environment Variable Summary

| Variable | Status | Purpose | Action Needed |
|----------|--------|---------|---------------|
| DODO_API_KEY | ✅ Set | API authentication | Verify correctness |
| DODO_WEBHOOK_SECRET | ✅ Set | Webhook signature validation | Verify correctness |
| DODO_ENVIRONMENT | ✅ "test" | Environment selection | No change needed |
| DODO_STARTER_PRODUCT_ID | ✅ Set | Starter package mapping | Verify correctness |
| DODO_PRO_PRODUCT_ID | ✅ Set | Pro package mapping | Verify correctness |
| DODO_ENTERPRISE_PRODUCT_ID | ❌ Not set | Enterprise package mapping | Optional |
| DODO_SIMULATE | ❌ Not set | Force simulation mode | Good - keep unset |

## Next Steps
1. **Operator confirms** all TEST credentials are correct
2. **No deployment needed** unless credentials need updating
3. **Proceed to Phase 2**: Product Mapping Seed

## Phase 1 Complete
Configuration verified. All required environment variables are set. Simulation is disabled. Ready for Phase 2.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
