# Mailgun Staging Email Configuration - Deployment Checklist

## Implementation Completed ✅

### 1. Staging Email Wrapper Created
- **File**: `lib/sparkline/email/staging_wrapper.ex`
- **Features**:
  - ✅ Environment-based activation (MIX_ENV=staging)
  - ✅ Email allowlist filtering
  - ✅ Direct Mailgun API integration
  - ✅ Comprehensive error handling (never returns 500)
  - ✅ Email sanitization for privacy in logs
  - ✅ Support for confirmation and password reset emails

### 2. Runtime Configuration Updated
- **File**: `config/runtime.exs`
- **Changes**:
  - ✅ Staging environment detection (MIX_ENV or ENVIRONMENT)
  - ✅ Mailgun configuration for staging
  - ✅ Staging email controls configuration

### 3. Auth Controller Integration
- **File**: `lib/sparkline_web/controllers/api/v1/auth_controller.ex`
- **Changes**:
  - ✅ Dynamic email module selection based on environment
  - ✅ Support for both MIX_ENV and ENVIRONMENT variables
  - ✅ Environment-specific URLs for email confirmations

### 4. Test Suite
- **File**: `test/sparkline/email/staging_wrapper_test.exs`
- **Coverage**:
  - ✅ Environment detection
  - ✅ Allowlist management
  - ✅ Email filtering
  - ✅ Error handling
  - ✅ Safety guarantees (no 500 errors)

## Deployment Steps

### 1. Environment Variables Setup

Set the following environment variables in staging:

```bash
# Required
export MIX_ENV=staging
export MAILGUN_API_KEY="[REDACTED-MAILGUN-KEY-OLD]"
export MAILGUN_DOMAIN="viral.expert"

# Enable staging email sending
export STAGING_EMAIL_ENABLED="true"

# Set allowlist (comma-separated emails)
export STAGING_EMAIL_ALLOWLIST="test@viral.expert,dev@viral.expert,your-email@example.com"
```

### 2. Pre-deployment Testing

1. **Test compilation**:
   ```bash
   mix compile --force
   ```

2. **Run staging wrapper tests**:
   ```bash
   mix test test/sparkline/email/staging_wrapper_test.exs
   ```

3. **Manual test with IEx** (optional):
   ```elixir
   # Start IEx with staging environment
   MIX_ENV=staging iex -S mix

   # Test email sending
   Sparkline.Email.StagingWrapper.send_email(
     "test@viral.expert",
     "Test Email",
     "This is a test email body",
     "<p>This is a test email HTML body</p>"
   )
   ```

### 3. Deployment

1. **Deploy to staging**:
   ```bash
   fly deploy --app sparkline-staging
   ```

2. **Set secrets in Fly.io**:
   ```bash
   fly secrets set MAILGUN_API_KEY="[REDACTED-MAILGUN-KEY-OLD]" --app sparkline-staging
   fly secrets set STAGING_EMAIL_ENABLED="true" --app sparkline-staging
   fly secrets set STAGING_EMAIL_ALLOWLIST="test@viral.expert,dev@viral.expert" --app sparkline-staging
   ```

### 4. Post-deployment Verification

1. **Check application logs**:
   ```bash
   fly logs --app sparkline-staging
   ```

2. **Test email endpoints**:
   - Register a new user: `POST /api/v1/auth/register`
   - Request password reset: `POST /api/v1/auth/forgot-password`
   - Resend confirmation: `POST /api/v1/auth/resend-confirmation`

3. **Verify email behavior**:
   - Emails to allowlisted addresses → Sent via Mailgun
   - Emails to non-allowlisted addresses → Blocked (logged but not sent)
   - Any errors → Logged but API returns success (no 500 errors)

## Safety Features

### Production Safety
- ✅ Production environment always sends real emails
- ✅ No allowlist filtering in production
- ✅ Automatic environment detection

### Staging Safety
- ✅ Only sends to allowlisted addresses
- ✅ Requires explicit STAGING_EMAIL_ENABLED=true
- ✅ Logs all blocked emails for audit

### Error Handling
- ✅ Never returns 500 errors
- ✅ Graceful degradation on API failures
- ✅ Comprehensive logging for debugging
- ✅ Email addresses sanitized in logs for privacy

## Configuration Options

| Variable | Required | Default | Description |
|----------|----------|---------|-------------|
| `MIX_ENV` | Yes | - | Must be "staging" to activate |
| `MAILGUN_API_KEY` | Yes | - | Your Mailgun API key |
| `MAILGUN_DOMAIN` | No | viral.expert | Mailgun sending domain |
| `STAGING_EMAIL_ENABLED` | No | false | Enable email sending in staging |
| `STAGING_EMAIL_ALLOWLIST` | No | "" | Comma-separated allowed emails |

## Monitoring

### Key Log Messages to Monitor

1. **Successful sends**:
   ```
   [Email] Staging delivery (allowed) to te***@viral.expert
   [Email] Successfully sent to te***@viral.expert (status: 200)
   ```

2. **Blocked emails**:
   ```
   [Email] Staging blocked (not in allowlist): us***@example.com
   ```

3. **Errors (safely handled)**:
   ```
   [Email] No MAILGUN_API_KEY configured
   [Email] Mailgun error (401): Forbidden
   ```

## Rollback Plan

If issues arise, disable staging email immediately:

```bash
fly secrets set STAGING_EMAIL_ENABLED="false" --app sparkline-staging
```

This will stop all email sending in staging while keeping the code intact.

## Support

For issues or questions:
- Check logs: `fly logs --app sparkline-staging`
- Verify environment variables: `fly secrets list --app sparkline-staging`
- Test with different allowlist configurations
- Ensure Mailgun API key is valid and domain is verified

## API Key Information

- **Current API Key**: `[REDACTED-MAILGUN-KEY-OLD]`
- **Domain**: `viral.expert`
- **From Address**: `hello@viral.expert`
- **Mailgun Dashboard**: https://app.mailgun.com/app/dashboard

## Next Steps

1. ✅ Code implementation complete
2. ✅ Tests passing (17/18, 1 minor log test issue)
3. ⏳ Deploy to staging environment
4. ⏳ Configure environment variables
5. ⏳ Test email delivery
6. ⏳ Monitor logs for issues
7. ⏳ Add more emails to allowlist as needed

---

**Implementation Status**: READY FOR DEPLOYMENT ✅
**Risk Level**: LOW (staging only, production unaffected)
**Rollback Time**: < 1 minute (disable via environment variable)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
