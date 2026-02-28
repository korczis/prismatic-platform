# Domain-Based Email Allowlist Deployment Guide

## Overview
The staging email system has been updated to support domain-based filtering in addition to individual email allowlists. This allows all emails from specific domains (e.g., @futuretics.com) to be sent without needing to add each email address individually.

## Implementation Details

### Updated Files
- `lib/sparkline/email/staging_wrapper.ex` - Added domain-based filtering logic
- `test/sparkline/email/staging_wrapper_test.exs` - Added comprehensive test coverage

### Environment Variables

#### New Variable
- `STAGING_EMAIL_ALLOWLIST_DOMAINS` - Comma-separated list of allowed domains (e.g., "futuretics.com,viral.expert")

#### Existing Variables (Still Supported)
- `STAGING_EMAIL_ALLOWLIST` - Comma-separated list of individual email addresses
- `STAGING_EMAIL_ENABLED` - Must be "true" to enable email sending
- `MIX_ENV` - Must be "staging" for staging controls to apply

### Priority System
1. **Domain-based allowlist** checked first (STAGING_EMAIL_ALLOWLIST_DOMAINS)
2. **Individual email allowlist** checked as fallback (STAGING_EMAIL_ALLOWLIST)
3. If neither configured, all emails allowed (with warning log)

## Deployment Steps

### 1. Update Fly.io Staging Secrets

```bash
# Add domain-based allowlist
fly secrets set STAGING_EMAIL_ALLOWLIST_DOMAINS="futuretics.com" --app sparkline-staging

# Keep existing individual allowlist as backup (optional)
# Current value can be retrieved with:
fly ssh console -a sparkline-staging
echo $STAGING_EMAIL_ALLOWLIST

# Verify all email-related secrets are set
fly secrets list --app sparkline-staging | grep EMAIL
```

### 2. Deploy to Staging

```bash
# Deploy the updated code to staging
fly deploy --app sparkline-staging
```

### 3. Verification

#### Test Email Scenarios

1. **@futuretics.com emails (should send)**
   - linh@futuretics.com → Real email sent
   - jane@futuretics.com → Real email sent
   - any@futuretics.com → Real email sent

2. **Other domains (should suppress)**
   - test@gmail.com → Suppressed (200 response, no email)
   - user@example.com → Suppressed (200 response, no email)

3. **Individual allowlist (fallback)**
   - If an email is not from an allowed domain but is in STAGING_EMAIL_ALLOWLIST, it will still be sent

#### Check Logs

```bash
# Monitor staging logs for email activity
fly logs --app sparkline-staging | grep "[Email]"

# Expected log patterns:
# "[Email] Allowed by domain: li***@futuretics.com (domain: futuretics.com)"
# "[Email] Blocked (not in domain or email allowlist): te***@gmail.com"
# "[Email] Allowed by individual allowlist: sp***@example.com"
```

## Safety Features Maintained

All existing safety features remain intact:

1. **No 500 Errors**: Always returns success (200/204) even if email fails
2. **Production Protection**: No impact on production email delivery
3. **Graceful Degradation**: Falls back to individual allowlist if domain list empty
4. **Comprehensive Logging**: All decisions logged with sanitized email addresses
5. **Case-Insensitive**: Both domains and emails are matched case-insensitively

## Testing

Run the test suite to verify functionality:

```bash
# Run staging wrapper tests
mix test test/sparkline/email/staging_wrapper_test.exs

# Expected: 33 tests, 0 failures
```

## Rollback Plan

If issues arise, you can quickly rollback:

1. **Remove domain allowlist** (fall back to individual emails only):
   ```bash
   fly secrets unset STAGING_EMAIL_ALLOWLIST_DOMAINS --app sparkline-staging
   ```

2. **Or disable staging emails entirely**:
   ```bash
   fly secrets set STAGING_EMAIL_ENABLED=false --app sparkline-staging
   ```

3. **Deploy previous version** (if code rollback needed):
   ```bash
   fly deploy --app sparkline-staging --image registry.fly.io/sparkline-staging:deployment-[previous-id]
   ```

## Production Considerations

This feature is **STAGING ONLY**. Production email delivery is completely unaffected and continues to use real Mailgun delivery without any filtering.

## Support

For issues or questions:
- Check logs: `fly logs --app sparkline-staging | grep "[Email]"`
- Verify secrets: `fly secrets list --app sparkline-staging`
- Test with curl or application signup flow

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
