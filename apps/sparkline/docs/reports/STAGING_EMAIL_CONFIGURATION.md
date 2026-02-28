# Staging Email Configuration with Mailgun

## Overview

This document describes the staging email configuration for Sparkline using Mailgun with the `viral.expert` domain. The implementation includes comprehensive safety controls to prevent accidental email delivery in staging while maintaining production reliability.

## Architecture

### Components

1. **Mailgun Adapter** - Swoosh.Adapters.Mailgun for API-based email delivery
2. **Staging Wrapper** - `Sparkline.Email.StagingWrapper` for safety controls
3. **Environment Gating** - Staging-specific configuration isolation
4. **Allowlist Filtering** - Email recipient validation
5. **Error Handling** - Graceful failure without 500 errors

### Safety Controls

- **Environment Check**: Only active when `ENVIRONMENT=staging`
- **Email Allowlist**: Only sends to approved addresses via `STAGING_EMAIL_ALLOWLIST`
- **Suppression Logging**: Logs blocked emails for audit
- **Graceful Errors**: Never returns 500 on email failures
- **Production Protection**: Different config path for production

## Configuration

### Environment Variables

```bash
# Required
ENVIRONMENT=staging
MAILGUN_API_KEY=[REDACTED-MAILGUN-KEY-OLD]
MAILGUN_DOMAIN=viral.expert

# Optional (but recommended)
STAGING_EMAIL_ALLOWLIST=user@example.com,admin@viral.expert,test@viral.expert
```

### Mailgun Settings

- **Domain**: viral.expert
- **From Address**: hello@viral.expert
- **From Name**: Viral Expert
- **API Endpoint**: https://api.mailgun.net/v3

## Implementation Details

### 1. Staging Wrapper Module

Location: `lib/sparkline/email/staging_wrapper.ex`

Features:
- Environment detection
- Allowlist management
- Safe email delivery
- Comprehensive logging
- Error recovery

### 2. Runtime Configuration

Location: `config/runtime.exs`

```elixir
# Staging-specific configuration
if System.get_env("ENVIRONMENT") == "staging" do
  config :sparkline, Sparkline.Mailer,
    adapter: Swoosh.Adapters.Mailgun,
    api_key: System.get_env("MAILGUN_API_KEY"),
    domain: "viral.expert",
    base_url: "https://api.mailgun.net/v3"
end
```

### 3. Controller Integration

The auth controller automatically uses the staging wrapper when in staging:

```elixir
defp email_delivery_module do
  if System.get_env("ENVIRONMENT") == "staging" do
    Sparkline.Email.StagingWrapper
  else
    Sparkline.Mailer
  end
end
```

## Email Types Covered

1. **Registration Confirmation**
   - Subject: "Confirm your Viral Expert account"
   - Trigger: User registration
   - URL: https://sparkline-staging.fly.dev/api/v1/auth/confirm?token=TOKEN

2. **Password Reset**
   - Subject: "Reset your Viral Expert password"
   - Trigger: Forgot password request
   - URL: https://sparkline-five.lovable.app/auth/reset-password?token=TOKEN

3. **Email Confirmation Request**
   - Subject: "Confirm your Viral Expert account"
   - Trigger: Manual confirmation request
   - URL: https://sparkline-staging.fly.dev/api/v1/auth/confirm?token=TOKEN

## Deployment

### Quick Deploy

```bash
# Set environment variables
export MAILGUN_API_KEY='[REDACTED-MAILGUN-KEY-OLD]'
export STAGING_EMAIL_ALLOWLIST='user@example.com,admin@viral.expert'

# Run deployment script
./scripts/deploy-staging-email.sh
```

### Manual Deploy

```bash
# Set Fly.io secrets
fly secrets set \
  ENVIRONMENT=staging \
  MAILGUN_API_KEY="[REDACTED-MAILGUN-KEY-OLD]" \
  MAILGUN_DOMAIN="viral.expert" \
  STAGING_EMAIL_ALLOWLIST="user@example.com,admin@viral.expert" \
  --app sparkline-staging
```

## Testing

### 1. Test Registration Email

```bash
curl -X POST https://sparkline-staging.fly.dev/api/v1/auth/register \
  -H "Content-Type: application/json" \
  -d '{
    "email": "test@viral.expert",
    "password": "TestPass123!",
    "full_name": "Test User"
  }'
```

### 2. Test Password Reset

```bash
curl -X POST https://sparkline-staging.fly.dev/api/v1/auth/forgot_password \
  -H "Content-Type: application/json" \
  -d '{
    "email": "test@viral.expert"
  }'
```

### 3. Monitor Logs

```bash
# Watch email-related logs
fly logs --app sparkline-staging | grep -E 'Email|STAGING|Mailgun'

# Check for suppressed emails
fly logs --app sparkline-staging | grep "suppressed"

# Check for errors
fly logs --app sparkline-staging | grep -E "error|failed" -i
```

## Behavior by Environment

### Staging (ENVIRONMENT=staging)

1. Checks recipient against allowlist
2. If allowed: sends via Mailgun
3. If blocked: logs and suppresses
4. Never returns 500 errors
5. Comprehensive logging

### Production (config_env() == :prod)

1. Uses standard Mailgun configuration
2. No allowlist filtering
3. Full email delivery
4. Standard error handling

### Development/Test

1. Uses Swoosh.Adapters.Local
2. Emails viewable at /dev/mailbox
3. No external delivery

## Safety Features

### 1. Anti-500 Error Protection

All email operations are wrapped in try/rescue blocks:
- Errors are logged but not exposed
- Returns fake success to prevent API failures
- User experience remains smooth

### 2. Allowlist Filtering

```elixir
# Configure allowlist
STAGING_EMAIL_ALLOWLIST=user1@example.com,user2@example.com

# Behavior:
# - user1@example.com → sent
# - user2@example.com → sent
# - other@domain.com → suppressed and logged
```

### 3. Environment Isolation

- Staging config only loads when `ENVIRONMENT=staging`
- Production ignores staging configuration
- No cross-environment leakage

### 4. Comprehensive Logging

```elixir
# Successful delivery
[info] [STAGING] Delivering email to allowed recipients: ["user@example.com"]

# Suppressed email
[warning] [STAGING] Email suppressed - no allowed recipients
Blocked recipients: ["blocked@example.com"]

# Partial delivery
[info] [STAGING] Partial email delivery
Allowed: ["user@example.com"]
Blocked: ["blocked@example.com"]
```

## Troubleshooting

### Email Not Sending

1. Check environment variable:
   ```bash
   fly ssh console --app sparkline-staging
   echo $ENVIRONMENT  # Should be "staging"
   ```

2. Check Mailgun API key:
   ```bash
   fly secrets list --app sparkline-staging | grep MAILGUN
   ```

3. Check allowlist:
   ```bash
   fly ssh console --app sparkline-staging
   echo $STAGING_EMAIL_ALLOWLIST
   ```

### 500 Errors

This should never happen with the staging wrapper, but if it does:

1. Check logs for unhandled exceptions
2. Verify staging wrapper is loaded
3. Check Mailgun API status

### Emails Going to Wrong Recipients

1. Verify allowlist configuration
2. Check for typos in email addresses
3. Monitor suppression logs

## Monitoring

### Key Metrics

- Email delivery rate
- Suppression rate
- Error rate
- Response times

### Log Patterns to Watch

```bash
# Successful patterns
"[STAGING] Delivering email"
"Email delivered successfully"

# Warning patterns
"[STAGING] Email suppressed"
"Blocked recipients"

# Error patterns
"Failed to send"
"Email delivery error"
```

## Security Considerations

1. **API Key Security**: Store in environment variables only
2. **Allowlist Management**: Regularly review and update
3. **Log Sanitization**: Don't log full email content
4. **Token Security**: Ensure reset tokens are properly secured
5. **Rate Limiting**: Monitor for abuse

## Future Improvements

1. **Email Templates**: Move to template-based system
2. **Delivery Tracking**: Add webhook for delivery status
3. **A/B Testing**: Support for email variants
4. **Analytics**: Track open/click rates
5. **Backup Provider**: Add SendGrid as fallback

## Related Documentation

- [Mailgun API Documentation](https://documentation.mailgun.com/en/latest/)
- [Swoosh Documentation](https://hexdocs.pm/swoosh/)
- [Phoenix Email Guide](https://hexdocs.pm/phoenix/email.html)
- [Fly.io Secrets Management](https://fly.io/docs/reference/secrets/)

## Support

For issues or questions:
1. Check staging logs: `fly logs --app sparkline-staging`
2. Verify Mailgun dashboard: https://app.mailgun.com/app/sending/domains/viral.expert
3. Review this documentation
4. Contact platform team

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
