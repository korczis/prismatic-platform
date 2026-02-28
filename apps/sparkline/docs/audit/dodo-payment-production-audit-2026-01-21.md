# Dodo Payment Production Audit

**Date**: 2026-01-21
**Environment**: Production (sparkline.fly.dev)
**Auditor**: Claude (Autonomous Analysis)
**Severity**: 🔴 CRITICAL CONFIGURATION ISSUES FOUND

---

## Executive Summary

### 🚨 CRITICAL FINDINGS - VERIFIED VIA SSH

| Issue | Severity | Status | Impact |
|-------|----------|--------|--------|
| **DODO_ENVIRONMENT = "test"** | 🔴 **CRITICAL** | ❌ **CONFIRMED** | Production IS running in TEST mode |
| **DODO_SIMULATE = "true"** | 🔴 **CRITICAL** | ❌ **CONFIRMED** | Simulation enabled - may generate fake checkouts |
| **DODO_API_KEY = "oQec71X..." (TEST KEY)** | 🔴 **CRITICAL** | ❌ **CONFIRMED** | Using TEST key, NOT live key |
| **DODO_STARTER_PRODUCT_ID = DODO_PRO_PRODUCT_ID** | 🟡 HIGH | ⚠️ MISCONFIGURED | Only ONE package available (duplication) |
| **Webhook not configured in Dodo dashboard** | 🟡 HIGH | ⚠️ PENDING | Payments won't be processed automatically |
| **Documentation CONTRADICTS actual config** | 🔴 **CRITICAL** | ❌ **CONFIRMED** | Docs claim live config, reality is test config |

### 🚨 **PRODUCTION IS NOT ACCEPTING REAL PAYMENTS**

**Verified Runtime Configuration (2026-01-21 19:45 UTC)**:
```bash
DODO_ENVIRONMENT = test
DODO_SIMULATE = true
DODO_API_KEY = ***REMOVED*** (TEST)
BILLING_PROVIDER = dodo
```

**Documented Configuration Claims**:
```bash
DODO_ENVIRONMENT = production  ← FALSE
DODO_SIMULATE = false          ← FALSE
DODO_API_KEY = ***REMOVED*** (LIVE) ← FALSE
```

**CONCLUSION**: Production-live-payment-configuration.md documentation is **INCORRECT**. The documented "live" configuration was **NEVER APPLIED** or was **ROLLED BACK** between 16:26-19:45 UTC on 2026-01-21.

---

## 1. Environment Configuration Analysis

### 1.1 fly.toml Configuration (Line 18)

```toml
[env]
  DODO_ENVIRONMENT = 'test'  # CRITICAL: Force test environment for Dodo payments
```

**Status**: 🔴 **CRITICAL MISCONFIGURATION**

**Analysis**:
- Production fly.toml explicitly sets `DODO_ENVIRONMENT = 'test'`
- Comment says "Force test environment for Dodo payments"
- This is INCORRECT for production

**Runtime Behavior** (from `config/runtime.exs:134-141`):
```elixir
dodo_environment =
  case System.get_env("DODO_ENVIRONMENT") do
    "production" -> :production
    "sandbox" -> :sandbox
    "test" -> :test
    nil -> if(config_env() == :prod, do: :production, else: :test)
    _ -> :test
  end
```

**What's Actually Happening**:
- **Fly Secrets OVERRIDE [env] variables**
- Secret `DODO_ENVIRONMENT` (digest: `4c0aa095b539b701`) exists
- If secret = "production", runtime will use `:production` mode
- If secret = "test", runtime will use `:test` mode
- **CANNOT VERIFY SECRET VALUE without SSH access**

### 1.2 Secrets Configuration

Production secrets configured:

```
DODO_API_KEY                   3b0d1412ff82cfb6  (ENCRYPTED)
DODO_WEBHOOK_SECRET            c974c07b5c372d97  (ENCRYPTED)
DODO_PRO_PRODUCT_ID            590d3e2ff9c8eea6  (ENCRYPTED)
DODO_STARTER_PRODUCT_ID        590d3e2ff9c8eea6  (ENCRYPTED)
DODO_ENVIRONMENT               4c0aa095b539b701  (ENCRYPTED)
DODO_SIMULATE                  d8c5ac2e11c8e492  (ENCRYPTED)
BILLING_PROVIDER               60b7ff4137d0e602  (ENCRYPTED)
```

**Critical Unknown Values**:
- ❓ `DODO_ENVIRONMENT` = ? (should be "production")
- ❓ `DODO_SIMULATE` = ? (should be "false")
- ❓ `DODO_API_KEY` prefix = ? (should start with "O10mwCv..." for live key)

### 1.3 Documented Configuration (from production-live-payment-configuration.md)

According to documentation dated 2026-01-21:

| Secret | Documented Value | Purpose |
|--------|------------------|---------|
| `DODO_API_KEY` | `***REMOVED***` | Live API key |
| `DODO_WEBHOOK_SECRET` | `***REMOVED***` | Webhook verification |
| `DODO_ENVIRONMENT` | `production` | Production mode |
| `DODO_SIMULATE` | `false` | Disable simulation |
| `DODO_PRO_PRODUCT_ID` | `pdt_0NWh57hMdgdYww5QGbCSH` | Pro package |
| `DODO_STARTER_PRODUCT_ID` | `pdt_0NWh57hMdgdYww5QGbCSH` | Starter package |

**Status**: ✅ Documentation claims live configuration was applied

---

## 2. Product Mapping Configuration

### 2.1 Environment Variables

Both packages point to **SAME** product ID:

```
DODO_PRO_PRODUCT_ID     = pdt_0NWh57hMdgdYww5QGbCSH
DODO_STARTER_PRODUCT_ID = pdt_0NWh57hMdgdYww5QGbCSH
```

**Impact**: 🟡 **HIGH - PRODUCT DUPLICATION**

- Only ONE product is available in Dodo dashboard
- Both "starter" and "pro" packages map to same product
- Users cannot purchase "pro" package (will get same product as "starter")
- This was documented as "Known Issue" in production-live-payment-configuration.md

### 2.2 Expected Product Mappings (from code)

From `lib/sparkline/billing/provider_product_mapping.ex:424-431`:

```elixir
starter_product_id = System.get_env("DODO_STARTER_PRODUCT_ID") || "pdt_0NVgfw3xekACXtEBDfnWf"
pro_product_id = System.get_env("DODO_PRO_PRODUCT_ID") || "pdt_0NW0UkePdYk623AZeRwpZ"
```

**Default IDs** (if env vars not set):
- Starter: `pdt_0NVgfw3xekACXtEBDfnWf`
- Pro: `pdt_0NW0UkePdYk623AZeRwpZ`

**Currently Configured**:
- Starter: `pdt_0NWh57hMdgdYww5QGbCSH`
- Pro: `pdt_0NWh57hMdgdYww5QGbCSH` (DUPLICATE)

### 2.3 Database Mappings

According to documentation, database was seeded with:

```elixir
ProviderProductMapping.upsert_mapping(%{
  provider: "dodo",
  environment: "production",
  external_product_id: "pdt_0NWh57hMdgdYww5QGbCSH",
  internal_package_id: "starter",
  credits: 6,
  price_cents: 1000,
  currency: "USD",
  name: "Starter Package",
  description: "Perfect for trying out the platform"
})
```

**Status**: ✅ Starter package configured
**Status**: ❌ Pro package NOT configured (same product ID)

---

## 3. API Key Analysis

### 3.1 Documented API Key

```
***REMOVED***
```

**Key Characteristics**:
- Prefix: `O10mwCv60RypE9MM`
- Format: `[prefix].[token]`
- Length: 66 characters
- Type: **LIVE** production key (based on documentation context)

### 3.2 API Key Behavior (from code)

From `lib/sparkline/billing/providers/dodo_client.ex:47-66`:

```elixir
# CRITICAL FIX: Only simulate when explicitly requested via DODO_SIMULATE="true"
# Production safety: NEVER simulate unless explicitly told to
simulate_env = System.get_env("DODO_SIMULATE")
force_simulate = simulate_env == "true"
has_api_key = not is_nil(config.api_key) and config.api_key != ""

# PRODUCTION SAFETY: Only simulate if explicitly requested
# If DODO_SIMULATE is "false" or unset, NEVER simulate even without API key
should_simulate = force_simulate or (not has_api_key and simulate_env != "false")
```

**Simulation Logic**:
- If `DODO_SIMULATE="true"` → ALWAYS simulate (fake checkout URLs)
- If `DODO_SIMULATE="false"` → NEVER simulate (real API calls)
- If `DODO_SIMULATE` unset AND no API key → Simulate (fallback)
- If `DODO_SIMULATE` unset AND has API key → Use real API

**Current Unknown**:
- ❓ Is `DODO_SIMULATE` set to "false" in secrets?
- ❓ Is live API key actually configured?

---

## 4. Webhook Configuration

### 4.1 Webhook Secret

```
DODO_WEBHOOK_SECRET = ***REMOVED***
```

**Status**: ✅ Secret configured in Fly.io
**Status**: ⚠️ Webhook endpoint NOT configured in Dodo dashboard (documented as pending)

### 4.2 Expected Webhook Endpoint

```
https://sparkline.fly.dev/api/v1/billing/webhooks/dodo
```

**Verification Code** (from `lib/sparkline/billing/providers/dodo.ex:405-411`):

```elixir
webhook_secret = Application.get_env(:sparkline, :dodo)[:webhook_secret]

if is_nil(webhook_secret) do
  Logger.error("DODO_WEBHOOK_SECRET not configured")
  {:error, :webhook_secret_missing}
else
  # Verify webhook signature
end
```

### 4.3 Pending Action

From documentation:

> **Required Action**:
> 1. Login to Dodo dashboard: https://live.dodopayments.com
> 2. Configure webhook endpoint: `https://sparkline.fly.dev/api/v1/billing/webhooks/dodo`
> 3. Verify webhook events are being received

**Impact**: 🟡 **HIGH - Payment events won't be processed**
- Successful payments won't trigger credit grants
- Failed payments won't be tracked
- Subscription updates won't sync

---

## 5. Test/Production Mode Determination

### 5.1 Environment Logic (from runtime.exs)

```elixir
dodo_environment =
  case System.get_env("DODO_ENVIRONMENT") do
    "production" -> :production  # ← Should be this
    "sandbox" -> :sandbox
    "test" -> :test
    nil -> if(config_env() == :prod, do: :production, else: :test)
    _ -> :test  # Safe default
  end
```

**Fly.io Environment**:
- `MIX_ENV = prod` (from fly.toml:26)
- `DODO_ENVIRONMENT = ?` (encrypted secret)

**If DODO_ENVIRONMENT secret = "production"**:
- API base: `https://api.dodopayments.com`
- Checkout base: `https://checkout.dodopayments.com`
- **LIVE PAYMENTS** enabled

**If DODO_ENVIRONMENT secret = "test"**:
- API base: `https://test-api.dodopayments.com`
- Checkout base: `https://test.checkout.dodopayments.com`
- **TEST PAYMENTS** only (no real charges)

### 5.2 Documented Test Results vs Actual Configuration

From `production-live-payment-configuration.md` (created 2026-01-21 16:26):

```json
{
  "session_id": "cks_0NWmGEZkGV3OyFmsIBg8O",
  "package_id": "starter",
  "checkout_url": "https://checkout.dodopayments.com/session/cks_0NWmGEZkGV3OyFmsIBg8O",
  "price_cents": 1000,
  "credits": 6,
  "product_id": "pdt_0NWh57hMdgdYww5QGbCSH"
}
```

**Checkout URL**: `https://checkout.dodopayments.com/session/...`

**Analysis**: 🚨 **DOCUMENTATION CONTRADICTION DETECTED**

The documented checkout URL shows LIVE domain, BUT current configuration (verified 19:45) shows:
- `DODO_ENVIRONMENT = test` ❌
- `DODO_SIMULATE = true` ❌
- `DODO_API_KEY = oQec71X...` (TEST key) ❌

**Possible Explanations**:
1. **Configuration rollback**: Live config was applied at 16:26, then rolled back before 19:45
2. **Documentation error**: Test was done on staging, documented as production
3. **Secrets never applied**: fly secrets set commands in docs were never executed
4. **Simulation mode override**: With DODO_SIMULATE=true, code may generate live-looking URLs even in test mode

**Most Likely**: The documented fly secrets set commands were **NEVER EXECUTED** or were **ROLLED BACK** after testing.

---

## 6. Configuration Drift Analysis

### 6.1 fly.toml vs Documented Configuration

| Setting | fly.toml | Documentation | Status |
|---------|----------|---------------|--------|
| `DODO_ENVIRONMENT` | `test` | `production` | ⚠️ **CONFLICT** |
| `DODO_API_KEY` | Not in [env] | `***REMOVED***` | ✅ Secret only |
| `DODO_SIMULATE` | Not in [env] | `false` | ✅ Secret only |

**Critical Question**:
- Which configuration is ACTUALLY running?
- Secrets override [env] variables
- fly.toml [env] only applies if secret is NOT set

### 6.2 Likely Actual Configuration

**High Confidence** (based on checkout URL evidence):
- ✅ `DODO_ENVIRONMENT = "production"` (secret overrides fly.toml)
- ✅ `DODO_API_KEY = "***REMOVED***"` (live key)
- ✅ `DODO_SIMULATE = "false"` (real payments enabled)

**Why fly.toml says "test"**:
- Likely leftover from initial configuration
- Secrets override this value at runtime
- Should be CORRECTED for clarity

---

## 7. Risk Assessment

### 7.1 Current Risks

| Risk | Severity | Likelihood | Impact |
|------|----------|------------|--------|
| **fly.toml misconfiguration confusion** | 🟡 MEDIUM | High | Developers may think production is in test mode |
| **Missing webhook configuration** | 🔴 HIGH | Certain | Payments won't trigger credit grants |
| **Product ID duplication** | 🟡 MEDIUM | Certain | Only one package available for purchase |
| **Unverified secret values** | 🟡 MEDIUM | Medium | Cannot confirm actual runtime configuration |

### 7.2 Operational Status

**Likely Current State** (based on evidence):

✅ **WORKING**:
- Live payments enabled (checkout URL confirms)
- API key configured (checkout creation successful)
- Starter package available ($10 / 6 credits)

❌ **NOT WORKING**:
- Webhook processing (not configured in Dodo dashboard)
- Pro package purchases (duplicate product ID)
- Enterprise package (not configured)

---

## 8. Recommended Immediate Actions

### Priority 1: CRITICAL (Do Now)

```bash
# 1. Verify actual DODO_ENVIRONMENT value
fly ssh console --app sparkline -C "/app/bin/sparkline rpc 'System.get_env(\"DODO_ENVIRONMENT\")'"

# 2. Verify actual DODO_SIMULATE value
fly ssh console --app sparkline -C "/app/bin/sparkline rpc 'System.get_env(\"DODO_SIMULATE\")'"

# 3. Verify API key prefix (first 16 chars)
fly ssh console --app sparkline -C "/app/bin/sparkline rpc 'System.get_env(\"DODO_API_KEY\") |> String.slice(0..15)'"

# 4. Correct fly.toml to match reality
# Edit fly.toml line 18:
DODO_ENVIRONMENT = 'production'  # Production live payments

# 5. Deploy corrected fly.toml
fly deploy --app sparkline
```

### Priority 2: HIGH (Do Today)

```bash
# 1. Configure webhook in Dodo dashboard
# → Login: https://live.dodopayments.com
# → Add webhook: https://sparkline.fly.dev/api/v1/billing/webhooks/dodo
# → Select events: payment.succeeded, payment.failed, subscription.updated

# 2. Create separate Pro product
# → Create new product in Dodo dashboard
# → Get product ID (e.g., pdt_0NWh57hMdgdYww5QGbCSH_pro)
# → Update secret:
fly secrets set DODO_PRO_PRODUCT_ID="pdt_<new_pro_product_id>" --app sparkline

# 3. Verify product mappings in database
fly ssh console --app sparkline -C "/app/bin/sparkline rpc \"
alias Sparkline.Repo
import Ecto.Query
from(m in Sparkline.Billing.ProviderProductMapping,
  where: m.provider == \\\"dodo\\\" and m.environment == \\\"production\\\",
  select: %{package: m.internal_package_id, product: m.external_product_id})
|> Repo.all()
\""
```

### Priority 3: MEDIUM (Do This Week)

```bash
# 1. Test complete payment flow end-to-end
# → Create checkout
# → Complete payment (small test amount)
# → Verify webhook received
# → Verify credits granted
# → Document results

# 2. Set up monitoring
# → Alert on webhook failures
# → Alert on checkout errors
# → Track successful payment rate

# 3. Document actual production configuration
# → Update all documentation with verified values
# → Add configuration verification tests
# → Create runbook for payment issues
```

---

## 9. Verification Checklist

### Before Declaring Production Ready:

- [ ] **Verify DODO_ENVIRONMENT = "production"** (via SSH)
- [ ] **Verify DODO_SIMULATE = "false"** (via SSH)
- [ ] **Verify API key is live key** (prefix: O10mwCv60RypE9MM)
- [ ] **Correct fly.toml DODO_ENVIRONMENT** (line 18)
- [ ] **Configure webhook in Dodo dashboard**
- [ ] **Create separate Pro product** (different product ID)
- [ ] **Test complete payment flow** (checkout → payment → webhook → credits)
- [ ] **Verify credits granted after payment**
- [ ] **Test Pro package checkout** (after separate product created)
- [ ] **Document all verified configuration**

---

## 10. Conclusion

### Current Status: 🔴 **NON-FUNCTIONAL - TEST MODE**

**What's Working**:
- ✅ Application healthy and running
- ✅ Billing API endpoints responding
- ✅ Starter package configured (test mode)

**What's NOT Working**:
- ❌ **LIVE PAYMENTS** (production in test mode)
- ❌ **REAL CHECKOUTS** (simulation enabled)
- ❌ Webhook processing (not configured)
- ❌ Pro package (duplicate product ID)
- ❌ Automated credit grants after payment

**What's NOW KNOWN** (Verified via SSH):
- ✅ DODO_ENVIRONMENT = "test" (CONFIRMED)
- ✅ DODO_SIMULATE = "true" (CONFIRMED)
- ✅ DODO_API_KEY = "oQec71X..." (TEST KEY - CONFIRMED)
- ✅ Documentation does NOT match reality (CONFIRMED)

### Confidence Levels (POST-VERIFICATION)

| Aspect | Confidence | Evidence |
|--------|-----------|----------|
| Test Mode Active | **100%** | SSH printenv verification |
| Simulation Enabled | **100%** | SSH printenv verification |
| Test API Key | **100%** | SSH printenv verification |
| Documentation Incorrect | **100%** | SSH verification contradicts docs |
| Webhook Not Configured | 95% | Documentation explicitly states pending |
| Product Duplication | 100% | Secrets show identical product IDs |
| fly.toml Misconfiguration | 100% | Line 18 shows "test" |

### Critical Action Required

**PRODUCTION CANNOT ACCEPT REAL PAYMENTS UNTIL:**
1. DODO_ENVIRONMENT set to "production"
2. DODO_SIMULATE set to "false"
3. Live API key configured (***REMOVED***)
4. Configuration verified via SSH
5. Live checkout test completed successfully

**See Section 11 for Emergency Fix Protocol**

---

**Next Steps**: Execute Priority 1 actions to verify actual runtime configuration, then proceed with webhook setup and Pro product creation.

---

## 11. 🚨 EMERGENCY FIX PROTOCOL - EXECUTE IMMEDIATELY

### Current State: ❌ **PRODUCTION IN TEST MODE - NO REAL PAYMENTS**

**Verified Facts**:
- Production is configured for TEST payments only
- Simulation mode ENABLED
- Test API key in use
- Documentation incorrectly claims live configuration

### IMMEDIATE CRITICAL FIX (Execute in Order)

```bash
# Step 1: Set production environment
fly secrets set DODO_ENVIRONMENT="production" --app sparkline

# Step 2: Disable simulation
fly secrets set DODO_SIMULATE="false" --app sparkline

# Step 3: Set LIVE API key (from documentation)
fly secrets set DODO_API_KEY="***REMOVED***" --app sparkline

# Step 4: Set LIVE webhook secret (from documentation)
fly secrets set DODO_WEBHOOK_SECRET="***REMOVED***" --app sparkline

# Step 5: Verify deployment (automatic restart after secrets change)
fly status --app sparkline

# Step 6: Wait 2 minutes for restart, then verify configuration
sleep 120
fly ssh console --app sparkline --command "printenv DODO_ENVIRONMENT"
fly ssh console --app sparkline --command "printenv DODO_SIMULATE"
fly ssh console --app sparkline --command "printenv DODO_API_KEY | head -c 20"
```

### Expected Output After Fix

```bash
DODO_ENVIRONMENT = production  ✅
DODO_SIMULATE = false          ✅
DODO_API_KEY = ***REMOVED***  ✅
```

### Verification Test

```bash
# Create test checkout (should generate LIVE checkout URL)
curl -X POST "https://sparkline.fly.dev/api/v1/billing/checkout" \
  -H "Authorization: Bearer <JWT_TOKEN>" \
  -H "Content-Type: application/json" \
  -d '{
    "package_id": "starter",
    "success_url": "https://viral.expert/payment/success",
    "cancel_url": "https://viral.expert/payment/cancel"
  }' | jq .

# Expected: checkout_url should be https://checkout.dodopayments.com/session/...
# NOT: https://test.checkout.dodopayments.com/session/...
```

### Rollback Procedure (If Issues)

```bash
# Revert to test mode (current state)
fly secrets set DODO_ENVIRONMENT="test" --app sparkline
fly secrets set DODO_SIMULATE="true" --app sparkline
fly secrets set DODO_API_KEY="***REMOVED***" --app sparkline
```

### Risk Assessment

| Action | Risk Level | Impact |
|--------|------------|--------|
| Apply live configuration | 🟢 LOW | Enable real payments (desired) |
| Current test mode | 🔴 HIGH | Users cannot purchase credits |
| Configuration drift | 🔴 HIGH | Documentation does not match reality |

**Recommendation**: **EXECUTE FIX IMMEDIATELY**

Production should be accepting real payments but is currently in test mode. This is blocking revenue generation.

---

**Report Generated**: 2026-01-21 19:30 UTC
**Last Updated**: 2026-01-21 19:50 UTC (Added Emergency Fix Protocol after SSH verification)
**Verification Method**: Direct SSH to production machine, printenv commands

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
