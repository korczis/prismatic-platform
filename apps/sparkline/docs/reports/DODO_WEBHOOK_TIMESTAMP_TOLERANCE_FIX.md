# Dodo Webhook Timestamp Tolerance Fix

## Issue
- **Problem**: Webhook replays in test environment failing with `timestamp_too_old` error (401 invalid_signature)
- **Root Cause**: Timestamp tolerance was hardcoded to 5 minutes for all environments
- **Impact**: Unable to replay webhooks for debugging in test/staging environments

## Solution Implemented

### 1. Environment-Specific Timestamp Tolerance
Modified `lib/sparkline/billing/providers/dodo/webhook_verification.ex` to implement environment-aware tolerances:

```elixir
# Environment-specific tolerances:
- Test environment: 30 minutes (1800 seconds)
- Dev environment: 30 minutes (1800 seconds)
- Staging environment: 30 minutes (1800 seconds)
- Production environment: 5 minutes (300 seconds) - SECURE
```

### 2. Enhanced Logging
Added comprehensive timestamp verification logging:
```elixir
Logger.info("Dodo webhook timestamp verification",
  now_ts: current_time,
  received_ts: timestamp,
  delta_seconds: age,
  tolerance_seconds: tolerance,
  environment: Application.get_env(:sparkline, :environment, :prod)
)
```

### 3. Test Updates
- Updated test to reflect environment-specific tolerances
- Added new test case to verify webhooks within 30-minute window are accepted in test environment
- Changed test to reject timestamps older than 30 minutes (instead of 5 minutes)

## Files Modified

1. **`lib/sparkline/billing/providers/dodo/webhook_verification.ex`**
   - Added `get_timestamp_tolerance/0` function for environment detection
   - Modified `verify_timestamp/1` to use environment-specific tolerance
   - Added comprehensive logging for debugging

2. **`test/sparkline/billing/providers/dodo/webhook_verification_test.exs`**
   - Updated test to use 31-minute old timestamp for rejection
   - Added test for accepting timestamps within 30-minute window
   - Updated test description to reflect environment-specific behavior

3. **`lib/sparkline/billing/product_mapping_seeder.ex`**
   - Removed unused `config_env/0` function (unrelated cleanup)

## Security Considerations

- **Production remains secure**: 5-minute tolerance maintained for production
- **Test/Staging flexibility**: 30-minute tolerance allows webhook replay for debugging
- **No bypass flags**: Tolerance is environment-based, not configurable via runtime flags
- **Audit trail**: All timestamp verifications are logged with environment context

## Testing

All webhook verification tests pass:
```bash
mix test test/sparkline/billing/providers/dodo/webhook_verification_test.exs
# 16 tests, 0 failures
```

## Deployment Instructions

1. Deploy this code to production
2. Restart the application
3. Verify logs show correct tolerance for environment:
   - Production should show `tolerance_seconds: 300`
   - Test/Staging should show `tolerance_seconds: 1800`

## Monitoring

Monitor logs for:
```
grep "Dodo webhook timestamp verification" /var/log/sparkline.log
```

This will show:
- Current timestamp (`now_ts`)
- Received webhook timestamp (`received_ts`)
- Age of webhook in seconds (`delta_seconds`)
- Applied tolerance (`tolerance_seconds`)
- Current environment (`environment`)

## Rollback Plan

If issues occur, revert the changes in `webhook_verification.ex` to the original hardcoded 300-second tolerance.

## Success Metrics

- ✅ Webhook replays work in test/staging environments (up to 30 minutes old)
- ✅ Production security maintained (5-minute window)
- ✅ Clear audit trail in logs for all webhook verifications
- ✅ All existing tests pass

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
