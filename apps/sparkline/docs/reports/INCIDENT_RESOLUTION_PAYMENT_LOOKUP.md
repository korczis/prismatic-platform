# INCIDENT RESOLUTION: Payment Intent Lookup Mismatch

## Executive Summary

**ISSUE FIXED**: Webhooks were failing to find PaymentIntents when they provided a new payment_id alongside the original checkout_session_id. The lookup logic prioritized payment_id and never fell back to checkout_session_id when payment_id didn't match.

## Root Cause Analysis

### The Bug

The `PaymentIntent.find_intent/2` function had a critical design flaw:

```elixir
# BEFORE (BROKEN):
case {payment_id, checkout_session_id} do
  {pid, _} when is_binary(pid) and pid != "" ->
    # ONLY searches by payment_id, ignores checkout_session_id
    Repo.one(from i in PaymentIntent, where: i.payment_id == ^pid)

  {_, sid} when is_binary(sid) and sid != "" ->
    # Only reached if payment_id is nil/empty
    Repo.one(from i in PaymentIntent, where: i.checkout_session_id == ^sid)
end
```

### The Scenario

1. **Checkout**: Creates PaymentIntent with `checkout_session_id="cs_xxx"`, `payment_id=nil`
2. **Payment Completes**: Dodo generates `payment_id="pay_yyy"`
3. **Webhook**: Sends BOTH `payment_id="pay_yyy"` (new) and `session_id="cs_xxx"` (original)
4. **Lookup Fails**: Searches only by payment_id (doesn't exist), never tries checkout_session_id
5. **Recovery Triggered**: Unnecessary API call, potential failure

## The Solution

Enhanced `find_intent` to try BOTH identifiers sequentially:

```elixir
# AFTER (FIXED):
# Step 1: Try payment_id first
result = if payment_id, do: find_by_payment_id(payment_id)

# Step 2: If not found, try checkout_session_id
result = if is_nil(result) and checkout_session_id do
  find_by_checkout_session_id(checkout_session_id)
else
  result
end
```

## Files Modified

### `/lib/sparkline/billing/payment_intent.ex`
- Enhanced `find_intent/2` function (lines 100-177)
- Added fallback logic for checkout_session_id lookup
- Improved debug logging to track lookup methods

## Testing

Created comprehensive test demonstrating the fix:
- **SCENARIO A**: Webhook with new payment_id + matching session_id ✅ NOW WORKS
- **SCENARIO B**: Webhook with only payment_id ✅ STILL WORKS
- **SCENARIO C**: Mismatched identifiers ✅ CORRECTLY FAILS
- **SCENARIO D**: Recovery mechanism ✅ STILL FUNCTIONAL

## Impact

### Before Fix
- Webhook failures when payment_id was new but session_id matched
- Unnecessary recovery API calls
- Potential credit application failures
- 500 errors in production

### After Fix
- Webhooks find intents by falling back to checkout_session_id
- Recovery only triggered for genuine mismatches
- Credits applied reliably
- No 500 errors

## Deployment

1. **Deploy to Staging**: `fly deploy -a sparkline`
2. **Test Webhook**: Send test webhook with both identifiers
3. **Monitor Logs**: Watch for "found by checkout_session_id fallback" messages
4. **Deploy to Production**: After staging validation

## Monitoring

Look for these log patterns:

**Success Pattern**:
```
⚠️ PaymentIntent not found by payment_id, will try checkout_session_id
✅ PaymentIntent found by checkout_session_id fallback
```

**Genuine Failure Pattern**:
```
❌ PaymentIntent lookup exhausted all options
```

## Prevention

- Always test webhook handlers with multiple identifier scenarios
- Never assume single lookup path is sufficient
- Add fallback mechanisms for critical lookups
- Monitor for recovery trigger rates

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
