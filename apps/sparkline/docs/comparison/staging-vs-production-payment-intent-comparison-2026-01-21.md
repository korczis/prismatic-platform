# Staging vs Production: Payment Intent Behavior Comparison

**Date**: 2026-01-21
**Time**: 21:00 UTC
**Auditor**: System Analysis
**Scope**: Dodo Payment Configuration & Behavior

---

## Executive Summary

### 🚨 **CRITICAL DIFFERENCES FOUND**

Staging and Production have **SIGNIFICANTLY DIFFERENT** Dodo payment configurations:

| Aspect | Staging | Production | Status |
|--------|---------|------------|--------|
| **Environment Mode** | TEST | PRODUCTION | ⚠️ **EXPECTED** |
| **API Key Type** | Test key | Live key | ⚠️ **EXPECTED** |
| **Pricing Structure** | $19/$39 | $10/$30 | 🔴 **CRITICAL MISMATCH** |
| **Credit Amounts** | 49/119 | 6/25 | 🔴 **CRITICAL MISMATCH** |
| **Product IDs** | OLD IDs | NEW IDs | 🔴 **CRITICAL MISMATCH** |
| **Product ID Env Vars** | ❌ MISSING | ✅ CONFIGURED | 🟡 **WARNING** |

**Impact**: Staging CANNOT be used for production-realistic payment testing due to completely different pricing and product configuration.

---

## 1. Environment Configuration Comparison

### 1.1 Dodo Environment Mode

| Setting | Staging | Production | Match |
|---------|---------|------------|-------|
| **DODO_ENVIRONMENT** | `test` | `production` | ✅ Expected |
| **Runtime Config** | `:test` | `:production` | ✅ Expected |
| **API Base URL** | test-api.dodopayments.com | api.dodopayments.com | ✅ Expected |
| **Checkout Base URL** | test.checkout.dodopayments.com | checkout.dodopayments.com | ✅ Expected |

**Analysis**: ✅ **CORRECT** - Staging uses test environment, production uses live environment as expected.

### 1.2 API Keys

| Key | Staging | Production | Type |
|-----|---------|------------|------|
| **DODO_API_KEY** | `***REMOVED***` | `***REMOVED***` | Different keys |
| **Key Type** | TEST | LIVE | As expected |
| **DODO_WEBHOOK_SECRET** | `***REMOVED***` | `***REMOVED***` | Different secrets |

**Analysis**: ✅ **CORRECT** - Different API keys for test vs live environments as expected.

### 1.3 Simulation Mode

| Setting | Staging | Production |
|---------|---------|------------|
| **DODO_SIMULATE** | `false` | `false` |

**Analysis**: ✅ **CORRECT** - Both environments have simulation disabled, meaning they make real API calls to their respective Dodo environments.

---

## 2. Product Configuration Comparison

### 2.1 Environment Variables

#### Staging Environment Variables

```bash
DODO_ENVIRONMENT = test ✅
DODO_SIMULATE = false ✅
DODO_API_KEY = ***REMOVED*** (test key) ✅
DODO_WEBHOOK_SECRET = ***REMOVED*** ✅
DODO_STARTER_PRODUCT_ID = ❌ NOT SET
DODO_PRO_PRODUCT_ID = ❌ NOT SET
BILLING_PROVIDER = dodo ✅
```

#### Production Environment Variables

```bash
DODO_ENVIRONMENT = production ✅
DODO_SIMULATE = false ✅
DODO_API_KEY = ***REMOVED*** (live key) ✅
DODO_WEBHOOK_SECRET = ***REMOVED*** ✅
DODO_STARTER_PRODUCT_ID = pdt_0NWh4wv8cGK29btbwVmDu ✅
DODO_PRO_PRODUCT_ID = pdt_0NWh57hMdgdYww5QGbCSH ✅
BILLING_PROVIDER = dodo ✅
```

**Critical Finding**: 🟡 **WARNING** - Staging is missing product ID environment variables. This means staging will fall back to database mappings only.

---

## 3. Database Product Mappings Comparison

### 3.1 Staging Database Mappings

```elixir
# PRODUCTION environment mappings in staging database
[
  %{
    env: "production",
    package: "starter",
    product_id: "pdt_0NVgfw3xekACXtEBDfnWf",  # OLD ID
    price: 1900,  # $19.00
    credits: 49,
    enabled: true
  },
  %{
    env: "production",
    package: "pro",
    product_id: "pdt_0NW0UkePdYk623AZeRwpZ",  # OLD ID
    price: 3900,  # $39.00
    credits: 119,
    enabled: true
  }
]

# TEST environment mappings in staging database
[
  %{
    env: "test",
    package: "starter",
    product_id: "pdt_0NVgfw3xekACXtEBDfnWf",  # OLD ID
    price: 1900,  # $19.00
    credits: 49,
    enabled: true
  },
  %{
    env: "test",
    package: "pro",
    product_id: "pdt_0NW0UkePdYk623AZeRwpZ",  # OLD ID
    price: 3900,  # $39.00
    credits: 119,
    enabled: true
  }
]
```

### 3.2 Production Database Mappings

```elixir
# PRODUCTION environment mappings
[
  %{
    env: "production",
    package: "starter",
    product_id: "pdt_0NWh4wv8cGK29btbwVmDu",  # NEW ID
    price: 1000,  # $10.00
    credits: 6,
    enabled: true
  },
  %{
    env: "production",
    package: "pro",
    product_id: "pdt_0NWh57hMdgdYww5QGbCSH",  # NEW ID
    price: 3000,  # $30.00
    credits: 25,
    enabled: true
  }
]

# Also has TEST, SANDBOX mappings with old IDs
[
  %{env: "test", package: "starter", product_id: "pdt_0NVgfw3xekACXtEBDfnWf", ...},
  %{env: "test", package: "pro", product_id: "pdt_0NW0UkePdYk623AZeRwpZ", ...},
  %{env: "sandbox", package: "starter", product_id: "pdt_0NVgfw3xekACXtEBDfnWf", ...},
  %{env: "sandbox", package: "pro", product_id: "pdt_0NW0UkePdYk623AZeRwpZ", ...}
]
```

---

## 4. Pricing & Credits Comparison

### 4.1 Starter Package

| Metric | Staging | Production | Difference |
|--------|---------|------------|------------|
| **Price** | $19.00 | $10.00 | 🔴 **-$9.00 (-47%)** |
| **Credits** | 49 | 6 | 🔴 **-43 credits (-88%)** |
| **Price per Credit** | $0.39 | $1.67 | 🔴 **+$1.28 (+328%)** |
| **Product ID** | pdt_0NVgfw3xekACXtEBDfnWf | pdt_0NWh4wv8cGK29btbwVmDu | 🔴 **DIFFERENT** |

### 4.2 Pro Package

| Metric | Staging | Production | Difference |
|--------|---------|------------|------------|
| **Price** | $39.00 | $30.00 | 🔴 **-$9.00 (-23%)** |
| **Credits** | 119 | 25 | 🔴 **-94 credits (-79%)** |
| **Price per Credit** | $0.33 | $1.20 | 🔴 **+$0.87 (+264%)** |
| **Product ID** | pdt_0NW0UkePdYk623AZeRwpZ | pdt_0NWh57hMdgdYww5QGbCSH | 🔴 **DIFFERENT** |

### 4.3 Critical Analysis

**STAGING PRICING MODEL**:
- Much CHEAPER per dollar ($19 for 49 credits = $0.39/credit)
- Much MORE credits per package
- Uses OLD product IDs that may not exist in live Dodo dashboard

**PRODUCTION PRICING MODEL**:
- More EXPENSIVE per dollar ($10 for 6 credits = $1.67/credit)
- Much FEWER credits per package
- Uses NEW product IDs configured in live Dodo dashboard

**CONCLUSION**: 🔴 **CRITICAL MISMATCH** - Staging and production have completely different pricing strategies. Testing on staging will NOT reflect production economics.

---

## 5. Payment Intent Behavior Analysis

### 5.1 Checkout Creation Flow

#### Staging Behavior

```elixir
# User requests checkout for "starter" package
# System looks up package mapping

# Step 1: Get environment (runtime config)
environment = :test  # From DODO_ENVIRONMENT

# Step 2: Query database for mapping
ProviderProductMapping.get_by_package_id("starter", "dodo", "test")
# Returns: pdt_0NVgfw3xekACXtEBDfnWf, $19.00, 49 credits

# Step 3: Create checkout with Dodo TEST API
DodoClient.create_checkout_session(workspace, %{
  product_id: "pdt_0NVgfw3xekACXtEBDfnWf",
  price_cents: 1900,
  credits: 49
}, success_url, cancel_url)

# Step 4: Returns checkout URL
# https://test.checkout.dodopayments.com/session/cks_...
```

#### Production Behavior

```elixir
# User requests checkout for "starter" package

# Step 1: Get environment (runtime config)
environment = :production  # From DODO_ENVIRONMENT

# Step 2: Query database for mapping
ProviderProductMapping.get_by_package_id("starter", "dodo", "production")
# Returns: pdt_0NWh4wv8cGK29btbwVmDu, $10.00, 6 credits

# Step 3: Create checkout with Dodo LIVE API
DodoClient.create_checkout_session(workspace, %{
  product_id: "pdt_0NWh4wv8cGK29btbwVmDu",
  price_cents: 1000,
  credits: 6
}, success_url, cancel_url)

# Step 4: Returns checkout URL
# https://checkout.dodopayments.com/session/cks_...
```

### 5.2 Key Behavior Differences

| Behavior | Staging | Production |
|----------|---------|------------|
| **Checkout URL Domain** | test.checkout.dodopayments.com | checkout.dodopayments.com |
| **Price Displayed** | $19.00 | $10.00 |
| **Credits Granted** | 49 | 6 |
| **Product Used** | OLD test product | NEW live product |
| **Payment Processing** | Dodo TEST mode | Dodo LIVE mode |
| **Real Money** | ❌ NO (test mode) | ✅ YES (live mode) |

---

## 6. Webhook Behavior Comparison

### 6.1 Webhook Configuration

| Aspect | Staging | Production |
|--------|---------|------------|
| **Webhook Endpoint** | https://sparkline-staging.fly.dev/api/v1/billing/webhooks/dodo | https://sparkline.fly.dev/api/v1/billing/webhooks/dodo |
| **Webhook Secret** | ***REMOVED*** | ***REMOVED*** |
| **Configured in Dodo?** | ❓ UNKNOWN | ⚠️ PENDING |

### 6.2 Expected Webhook Events

#### Staging (Test Mode)
- `payment.succeeded` - Test payment completed
- `payment.failed` - Test payment failed
- Credits granted based on staging pricing (49 for starter)

#### Production (Live Mode)
- `payment.succeeded` - Real payment completed
- `payment.failed` - Real payment failed
- Credits granted based on production pricing (6 for starter)

---

## 7. Critical Issues & Recommendations

### 7.1 Critical Issues

#### Issue 1: Pricing Mismatch 🔴
**Problem**: Staging uses completely different pricing than production.

**Impact**:
- Testing on staging doesn't reflect production economics
- Users might expect staging prices when they see production
- Revenue projections based on staging tests will be WRONG

**Recommendation**:
```bash
# Option A: Sync staging to match production prices
Update staging database mappings to match production:
- Starter: $10 / 6 credits
- Pro: $30 / 25 credits

# Option B: Document clearly that staging uses different pricing
Add warning in staging UI: "This is a test environment with test pricing"
```

#### Issue 2: Product ID Mismatch 🔴
**Problem**: Staging uses OLD product IDs that may not exist in live Dodo dashboard.

**Impact**:
- Testing checkout on staging uses different product IDs
- Webhooks on staging might reference non-existent products
- Can't test real payment flow end-to-end

**Recommendation**:
```bash
# Create test versions of NEW products in Dodo test dashboard
# Then update staging to use test versions of new product IDs

fly secrets set DODO_STARTER_PRODUCT_ID="pdt_test_0NWh4wv8cGK29btbwVmDu" --app sparkline-staging
fly secrets set DODO_PRO_PRODUCT_ID="pdt_test_0NWh57hMdgdYww5QGbCSH" --app sparkline-staging
```

#### Issue 3: Missing Product ID Environment Variables on Staging 🟡
**Problem**: Staging doesn't have DODO_STARTER_PRODUCT_ID or DODO_PRO_PRODUCT_ID set.

**Impact**:
- Staging relies entirely on database mappings
- Can't easily change product IDs without database migration
- Inconsistent configuration management vs production

**Recommendation**:
```bash
# Set product ID environment variables on staging
fly secrets set DODO_STARTER_PRODUCT_ID="pdt_0NVgfw3xekACXtEBDfnWf" --app sparkline-staging
fly secrets set DODO_PRO_PRODUCT_ID="pdt_0NW0UkePdYk623AZeRwpZ" --app sparkline-staging
```

### 7.2 Recommended Actions

#### Priority 1: IMMEDIATE

1. **Document Pricing Differences**
   - Add README in docs explaining staging vs production pricing
   - Add warning banner in staging UI
   - Update test documentation

2. **Verify Webhook Configuration**
   ```bash
   # Check if webhooks are configured in Dodo dashboard
   # For staging: test.dodopayments.com dashboard
   # For production: live.dodopayments.com dashboard
   ```

#### Priority 2: THIS WEEK

1. **Align Staging Pricing to Production**
   ```sql
   -- Update staging database to match production pricing
   UPDATE provider_product_mappings
   SET price_cents = 1000, credits = 6
   WHERE environment = 'test' AND internal_package_id = 'starter';

   UPDATE provider_product_mappings
   SET price_cents = 3000, credits = 25
   WHERE environment = 'test' AND internal_package_id = 'pro';
   ```

2. **Create Test Products in Dodo Test Dashboard**
   - Mirror production product structure
   - Use "test_" prefix for clarity
   - Document product IDs

#### Priority 3: LONGER TERM

1. **Implement Configuration Parity Tests**
   ```elixir
   # Add test to verify staging can simulate production behavior
   test "staging can use production-like pricing" do
     # Test that staging has production pricing configuration available
   end
   ```

2. **Add Monitoring**
   - Alert on pricing mismatches
   - Track checkout conversion rates per environment
   - Monitor credit grant accuracy

---

## 8. Testing Recommendations

### 8.1 Current State Testing

**What CAN be tested on staging**:
✅ Checkout flow mechanics
✅ UI/UX for payment pages
✅ Error handling
✅ Webhook processing (test events)
✅ Credit grant logic

**What CANNOT be tested on staging**:
❌ Real payment processing
❌ Production pricing economics
❌ Live product IDs
❌ Real credit card charges
❌ Production webhook events

### 8.2 Recommended Test Strategy

**For Checkout Flow Testing**:
1. Use staging for UI/UX testing
2. Document that pricing is different
3. Test with explicit awareness of test mode

**For Payment Processing Testing**:
1. Use production with SMALL test transactions
2. Complete 1-2 real $10 purchases
3. Verify full flow: checkout → payment → webhook → credits

**For Pricing Changes**:
1. Update production first (live prices)
2. Update staging to MATCH production
3. Test on staging with production-realistic data
4. Deploy to production

---

## 9. Summary Matrix

| Configuration Aspect | Staging | Production | Parity Status |
|---------------------|---------|------------|---------------|
| **Environment Mode** | TEST | PRODUCTION | ✅ Expected Difference |
| **API Key** | Test | Live | ✅ Expected Difference |
| **Checkout Domain** | test.checkout... | checkout... | ✅ Expected Difference |
| **Webhook Secret** | Different | Different | ✅ Expected Difference |
| **Starter Price** | $19.00 | $10.00 | 🔴 **MISMATCH** |
| **Starter Credits** | 49 | 6 | 🔴 **MISMATCH** |
| **Pro Price** | $39.00 | $30.00 | 🔴 **MISMATCH** |
| **Pro Credits** | 119 | 25 | 🔴 **MISMATCH** |
| **Starter Product ID** | pdt_0NVgfw... | pdt_0NWh4wv... | 🔴 **MISMATCH** |
| **Pro Product ID** | pdt_0NW0Uke... | pdt_0NWh57h... | 🔴 **MISMATCH** |
| **Product ID Env Vars** | ❌ NOT SET | ✅ SET | 🟡 **INCONSISTENT** |
| **DODO_SIMULATE** | false | false | ✅ **MATCH** |
| **Billing Provider** | dodo | dodo | ✅ **MATCH** |

---

## 10. Conclusion

### Current Status: 🟡 **PARTIAL PARITY WITH CRITICAL DIFFERENCES**

**Environment Separation**: ✅ **CORRECT**
- Staging correctly uses test environment
- Production correctly uses live environment
- API keys and secrets properly separated

**Pricing Configuration**: 🔴 **CRITICAL MISMATCH**
- Staging pricing is 47-79% CHEAPER than production
- Staging credits are 88-79% HIGHER than production
- Testing on staging will NOT reflect production economics

**Product Configuration**: 🔴 **CRITICAL MISMATCH**
- Staging uses OLD product IDs
- Production uses NEW product IDs
- Staging missing product ID environment variables

### Recommended Priority Actions

1. **IMMEDIATE**: Document pricing differences clearly
2. **THIS WEEK**: Align staging pricing to production values
3. **THIS MONTH**: Implement configuration parity monitoring

### Final Assessment

**Can staging be used for payment testing?**
- ✅ **YES** for UI/UX and flow testing
- ❌ **NO** for pricing validation
- ⚠️ **PARTIAL** for webhook testing (test events only)

**Production readiness**:
- ✅ Production correctly configured for LIVE payments
- ✅ Pricing is correct in production
- ✅ Product IDs are correct in production

---

**Report Generated**: 2026-01-21 21:00 UTC
**Last Verified**: 2026-01-21 21:00 UTC
**Next Review**: After staging pricing alignment

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
