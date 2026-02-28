# DODO CHECKOUT INTEGRATION BUG - STRATEGIC ANALYSIS

## Executive Summary
**Critical Bug Identified**: Dodo checkout integration returns incorrect URLs due to hardcoded production domain for all environments.

## Evidence
- **Working URL**: `https://test.checkout.dodopayments.com/buy/pdt_0NW0UkePdYk623AZeRwpZ?session=sess_Mn4CvZJXTI`
- **Current Bug**: Returns `https://checkout.dodopayments.com/...` (missing `test.` subdomain)
- **Root Cause**: Lines 571-573 in `lib/sparkline/billing/providers/dodo.ex`

## Root Cause Analysis

### Current Implementation (BROKEN)
```elixir
# lib/sparkline/billing/providers/dodo.ex lines 571-573
base_url = case environment do
  :production -> "https://checkout.dodopayments.com"
  _ -> "https://checkout.dodopayments.com"  # BUG: Same URL for all environments!
end
```

### Expected Implementation (FIXED)
```elixir
base_url = case environment do
  :production -> "https://checkout.dodopayments.com"
  _ -> "https://test.checkout.dodopayments.com"  # Test subdomain for non-production
end
```

## Architecture Assessment

### Current Flow
1. **Endpoint**: `/api/v1/billing/checkout` or `/api/v1/credits/purchase`
2. **Controller**: `BillingController.create_checkout_session/2` or `CreditsController.purchase/2`
3. **Provider Call**: `Dodo.create_checkout_session/4`
4. **URL Generation**: `build_checkout_url/4` (lines 567-586)
5. **Bug Location**: Line 573 - hardcoded production URL

### Configuration Chain
1. `config/billing_providers.exs`: Sets environment based on `config_env()`
2. `config/runtime.exs`: No Dodo-specific overrides
3. `Dodo.build_checkout_url/4`: Reads environment config but ignores it for base URL

## Solution Design

### Immediate Fix
```elixir
# lib/sparkline/billing/providers/dodo.ex
defp build_checkout_url(product_id, _workspace_id, _success_url, _cancel_url) do
  config = Application.get_env(:sparkline, :dodo, [])
  environment = config[:environment] || :test

  base_url = case environment do
    :production -> "https://checkout.dodopayments.com"
    :test -> "https://test.checkout.dodopayments.com"
    :sandbox -> "https://test.checkout.dodopayments.com"
    _ -> "https://test.checkout.dodopayments.com"  # Safe default to test
  end

  # Rest of the implementation remains the same
  session_token = "cs_test_#{Base.url_encode64(:crypto.strong_rand_bytes(16), padding: false)}"
  query_params = URI.encode_query(%{"product_id" => product_id})
  "#{base_url}/session/#{session_token}?#{query_params}"
end
```

### URL Format Correction
The actual Dodo checkout URL format appears to be:
- **Pattern**: `https://{environment}.checkout.dodopayments.com/buy/{product_id}?session={session_id}`
- **Example**: `https://test.checkout.dodopayments.com/buy/pdt_0NW0UkePdYk623AZeRwpZ?session=sess_Mn4CvZJXTI`

This differs from our current implementation which uses `/session/{token}?product_id={id}`.

### Complete Fix
```elixir
defp build_checkout_url(product_id, workspace_id, _success_url, _cancel_url) do
  config = Application.get_env(:sparkline, :dodo, [])
  environment = config[:environment] || :test

  # Correct subdomain based on environment
  base_url = case environment do
    :production -> "https://checkout.dodopayments.com"
    _ -> "https://test.checkout.dodopayments.com"
  end

  # Generate session identifier
  session_id = "sess_#{Base.url_encode64(:crypto.strong_rand_bytes(8), padding: false)}"

  # Store session metadata (would need actual Dodo API call in production)
  # For now, we're simulating the correct URL structure

  # Build URL with correct Dodo format
  "#{base_url}/buy/#{product_id}?session=#{session_id}"
end
```

## Test Updates Required

Update all tests to expect the correct URL format:
1. `test/sparkline/billing/providers/dodo_test.exs`
2. `test/sparkline_web/controllers/api/v1/billing_controller_checkout_test.exs`
3. `test/sparkline_web/controllers/api/v1/credits_controller_checkout_test.exs`
4. `test/sparkline_web/controllers/api/v1/dodo_integration_test.exs`

## Risk Analysis

### Current Impact
- **Severity**: HIGH - All non-production checkouts fail
- **Scope**: All Dodo payment flows
- **User Impact**: Cannot complete purchases in test/staging

### Implementation Risks
- **Low Risk**: URL format change is isolated to one function
- **Test Coverage**: Good - multiple test files verify URL format
- **Rollback**: Simple - revert single function if issues arise

## Implementation Steps

1. **Fix `build_checkout_url` function** in `lib/sparkline/billing/providers/dodo.ex`
2. **Update test expectations** to match new URL format
3. **Add environment-specific tests** to verify correct subdomain selection
4. **Test manually** with actual Dodo test credentials
5. **Deploy to staging** for integration testing
6. **Monitor webhook callbacks** to ensure session tracking works

## Validation Requirements

### Pre-deployment
- [ ] Unit tests pass with new URL format
- [ ] Integration tests verify environment switching
- [ ] Manual test with Dodo test environment
- [ ] Verify webhook signature validation still works

### Post-deployment
- [ ] Monitor checkout completion rates
- [ ] Verify webhooks are received correctly
- [ ] Check for any new error patterns in logs
- [ ] Confirm credits are properly added after purchase

## Additional Recommendations

1. **Add Dodo SDK**: Replace placeholder implementation with actual Dodo API calls
2. **Environment validation**: Add startup check to verify Dodo credentials are present
3. **URL validation**: Add regex validation for generated checkout URLs
4. **Monitoring**: Add metrics for checkout creation success/failure rates
5. **Documentation**: Update API documentation with correct Dodo URL examples

## Conclusion

The bug is a simple but critical configuration error where the test environment subdomain is not being used. The fix is straightforward and low-risk, requiring only updating the URL generation logic to correctly handle different environments.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
