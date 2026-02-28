# Credit Billing Fix Implementation

## Summary

This implementation fixes the credit billing timing issue where credits were being charged BEFORE preflight checks, causing users to lose credits for technical failures. The new implementation follows an Alpine-style approach with small, safe, testable steps.

## Key Changes

### 1. Credit Charging Moved to After Preflight

**Before:**
- Credits charged immediately when request received
- Technical failures still consumed credits
- Users lost credits for image resize timeouts, vision provider unavailability, etc.

**After:**
- Credits charged ONLY after successful preflight validation
- Technical failures do not consume credits
- Idempotency preserved via request_id

### 2. Technical Rejection Rate Limiting

**New Component: `TechnicalRejectRateLimiter`**
- Limits each workspace to 10 technical rejections per 5-minute window
- Prevents abuse while allowing legitimate retries
- Returns HTTP 429 when rate limit exceeded

**Technical rejections include:**
- Image resize timeouts
- Image processing failures
- Vision provider unavailability
- Other preflight failures

**NOT considered technical rejections:**
- Nonsense input (returns 200 with needs_revision)
- Validation errors (returns 400)
- Insufficient credits (returns 402)

### 3. HTTP Status Codes

- **200 OK**: Successful analysis OR nonsense input (with decision: "needs_revision")
- **400 Bad Request**: Validation errors (invalid platform, content too long, etc.)
- **402 Payment Required**: Insufficient credits
- **429 Too Many Requests**: Technical rejection rate limit exceeded
- **503 Service Unavailable**: Vision provider configuration issues

## Implementation Files

### New Files Created

1. **`lib/sparkline/auth/technical_reject_rate_limiter.ex`**
   - GenServer managing per-workspace rejection counts
   - ETS-based storage with 5-minute sliding window
   - Automatic cleanup of expired entries

2. **`test/sparkline_web/controllers/sparkline_analyze_controller_credit_fix_test.exs`**
   - Comprehensive test coverage for credit timing
   - Rate limiting behavior tests
   - Edge case handling

3. **`test/sparkline_web/controllers/analyze_credit_fix_integration_test.exs`**
   - Integration tests verifying complete flow
   - Rate limiter functionality tests

### Modified Files

1. **`lib/sparkline_web/controllers/sparkline_analyze_controller.ex`**
   - Moved credit charging from line 173 to after preflight (new helper function)
   - Added technical rejection detection and handling
   - Added rate limiting check before processing
   - New helper functions:
     - `charge_credit_after_preflight/2`
     - `handle_technical_rejection/5`
     - `is_technical_rejection_error/1`
     - `check_technical_rejection_rate_limit/2`

2. **`lib/sparkline/application.ex`**
   - Added `TechnicalRejectRateLimiter` to supervision tree

## Testing Instructions

### Run Unit Tests
```bash
# Run credit fix specific tests
MIX_ENV=test mix test test/sparkline_web/controllers/sparkline_analyze_controller_credit_fix_test.exs

# Run integration tests
MIX_ENV=test mix test test/sparkline_web/controllers/analyze_credit_fix_integration_test.exs
```

### Manual Testing

1. **Test Credit Not Charged for Technical Failure:**
```bash
# Make request with oversized image (will fail preflight)
curl -X POST https://api.sparkline.ai/api/sparkline/v1/analyze \
  -H "Authorization: Bearer YOUR_API_KEY" \
  -H "Content-Type: application/json" \
  -d '{
    "content": "Test",
    "platform": "instagram",
    "image_url": "https://example.com/huge-10mb-image.jpg"
  }'
# Should return 200 with cannot_analyze, no credit charged
```

2. **Test Rate Limiting:**
```bash
# Make 11 requests that fail technically
for i in {1..11}; do
  curl -X POST https://api.sparkline.ai/api/sparkline/v1/analyze \
    -H "Authorization: Bearer YOUR_API_KEY" \
    -H "Content-Type: application/json" \
    -d '{
      "content": "Test '$i'",
      "platform": "instagram",
      "image_url": "https://example.com/timeout-'$i'.jpg"
    }'
done
# 11th request should return 429 Too Many Requests
```

3. **Test Successful Analysis Still Charges Credit:**
```bash
curl -X POST https://api.sparkline.ai/api/sparkline/v1/analyze \
  -H "Authorization: Bearer YOUR_API_KEY" \
  -H "Content-Type: application/json" \
  -d '{
    "content": "This is great content for analysis!",
    "platform": "linkedin"
  }'
# Should succeed and charge 1 credit
```

## Rollback Plan

If issues are discovered, rollback is straightforward:

1. Revert the controller changes to move credit charging back to the beginning
2. Remove or disable the `TechnicalRejectRateLimiter` from the supervision tree
3. Deploy previous version

## Monitoring

Monitor these metrics after deployment:

1. **Credit consumption rate** - Should decrease slightly due to technical failures not consuming credits
2. **429 response rate** - Should be very low, only for abusive patterns
3. **Technical rejection rate** - Monitor for unusual spikes
4. **User complaints** - Check for confusion about rate limiting

## Future Improvements

1. **Configurable rate limits** - Make the 10/5min limit configurable per workspace tier
2. **Detailed metrics** - Track technical rejection reasons for better debugging
3. **Grace period** - Consider allowing 1-2 extra requests after hitting limit before hard blocking
4. **Notification** - Alert workspace owners when consistently hitting technical rejection limits

## Commit Messages for Alpine-Style Deployment

```bash
# Step 1: Add rate limiter
git add lib/sparkline/auth/technical_reject_rate_limiter.ex
git commit -m "feat: Add technical rejection rate limiter (10 per 5 min)"

# Step 2: Add to supervision tree
git add lib/sparkline/application.ex
git commit -m "feat: Start TechnicalRejectRateLimiter in supervision tree"

# Step 3: Move credit charging
git add lib/sparkline_web/controllers/sparkline_analyze_controller.ex
git commit -m "fix: Move credit charging to after preflight validation"

# Step 4: Add tests
git add test/sparkline_web/controllers/*credit_fix*.exs
git commit -m "test: Add comprehensive tests for credit billing fix"

# Step 5: Documentation
git add CREDIT_BILLING_FIX_IMPLEMENTATION.md
git commit -m "docs: Document credit billing fix implementation"
```

## Verification Checklist

- [x] Credits NOT charged for technical rejections
- [x] Credits charged for successful analyses
- [x] Rate limiting works per workspace
- [x] HTTP 429 returned when rate limit exceeded
- [x] Nonsense input doesn't count as technical rejection
- [x] Idempotency preserved (duplicate request_id doesn't double-charge)
- [x] All existing tests still pass
- [x] New tests cover all scenarios

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
