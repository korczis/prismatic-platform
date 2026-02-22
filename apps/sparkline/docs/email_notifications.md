# Email Notifications Documentation

## Overview

Sparkline sends automated email notifications for important events, including purchase confirmations, account verification, and password resets. All email sending is handled through Mailgun with appropriate staging/production controls.

## Purchase Confirmation Emails

### When They're Sent

Purchase confirmation emails are automatically sent when:
1. A webhook from Dodo confirms successful payment (`payment.succeeded` event)
2. Credits are successfully applied to the user's workspace
3. The workspace has a valid email address configured

### Email Content

The purchase confirmation email includes:
- Thank you message
- Package details (name, price)
- Number of credits added
- New credit balance
- Payment reference ID
- Link to dashboard
- Support contact information

### Implementation Details

**Module**: `Sparkline.Email.PurchaseConfirmation`

The email is sent asynchronously after credit application to ensure webhook processing isn't blocked by email delivery issues.

```elixir
# Called automatically in billing_controller.ex after credits are applied
PurchaseConfirmation.send_purchase_confirmation_quick(
  user_email,
  workspace.name,
  package_id,
  credits_added,
  new_balance,
  payment_id
)
```

## Email Infrastructure

### Mailgun Integration

All emails are sent through Mailgun's API with the following configuration:

```bash
MAILGUN_API_KEY=key-xxx
MAILGUN_DOMAIN=viral.expert
MAILGUN_BASE_URL=https://api.eu.mailgun.net/v3  # EU region
```

### Staging Controls

The staging environment includes safety controls to prevent accidental email sends:

**Module**: `Sparkline.Email.StagingWrapper`

#### Configuration

```bash
# Enable/disable staging email
STAGING_EMAIL_ENABLED=true

# Domain-based allowlist (recommended)
STAGING_EMAIL_ALLOWLIST_DOMAINS=futuretics.com,viral.expert

# Individual email allowlist (fallback)
STAGING_EMAIL_ALLOWLIST=user@example.com,admin@viral.expert
```

#### Behavior by Environment

| Environment | Behavior |
|------------|----------|
| Production | All emails sent normally |
| Staging (enabled) | Only sends to allowlisted emails/domains |
| Staging (disabled) | No emails sent, logged only |
| Development | No emails sent, logged only |
| Test | No emails sent |

### Email Templates

All email templates support both HTML and plain text versions for maximum compatibility.

#### Purchase Confirmation Template

- **Subject**: "Thank you for your Sparkline purchase!"
- **HTML Version**: Styled with gradient header, purchase details box, and call-to-action button
- **Text Version**: Plain text with clear formatting and sections

## Testing Email Functionality

### Test Script

A test script is provided to verify email functionality:

```bash
# Test with default email
mix run scripts/test_purchase_email.exs

# Test with specific email
TEST_EMAIL="user@example.com" mix run scripts/test_purchase_email.exs

# Test with workspace
TEST_WORKSPACE_ID="ws_123" TEST_EMAIL="user@example.com" mix run scripts/test_purchase_email.exs
```

### Manual Testing in Staging

1. Ensure staging email is enabled:
   ```bash
   STAGING_EMAIL_ENABLED=true
   STAGING_EMAIL_ALLOWLIST_DOMAINS=your-domain.com
   ```

2. Make a test purchase through the Lovable integration

3. Check logs for email send confirmation:
   ```
   [PurchaseConfirmation] Sending purchase confirmation
   [Email] Staging delivery (allowed) to user@your-domain.com
   ```

## Troubleshooting

### Email Not Sending

1. **Check Environment**:
   - Development/Test: Emails are never sent, only logged
   - Staging: Check if email is allowlisted
   - Production: Check Mailgun configuration

2. **Check Workspace Email**:
   The system looks for email in this order:
   - `workspace.metadata["contact_email"]`
   - `workspace.metadata["email"]`
   - `workspace.metadata["user_email"]`

3. **Check Mailgun Configuration**:
   ```bash
   # Verify API key is set
   echo $MAILGUN_API_KEY

   # Test Mailgun directly
   curl -s --user "api:$MAILGUN_API_KEY" \
     "https://api.eu.mailgun.net/v3/viral.expert/messages" \
     -F from="test@viral.expert" \
     -F to="your@email.com" \
     -F subject="Test" \
     -F text="Test message"
   ```

4. **Check Logs**:
   ```bash
   # Look for email-related logs
   grep -i email logs/sparkline.log
   grep -i purchase logs/sparkline.log
   ```

### Staging Allowlist Issues

If emails aren't being sent in staging:

1. Verify allowlist configuration:
   ```elixir
   # In IEx console
   alias Sparkline.Email.StagingWrapper
   StagingWrapper.allowed_domains()
   StagingWrapper.allowed_emails()
   StagingWrapper.email_allowed?("test@example.com")
   ```

2. Add domain to allowlist:
   ```bash
   export STAGING_EMAIL_ALLOWLIST_DOMAINS="futuretics.com,viral.expert,newdomain.com"
   ```

## Email Types

### Currently Implemented

1. **Purchase Confirmation** (`PurchaseConfirmation`)
   - Sent after successful credit purchase
   - Contains purchase details and new balance

2. **Account Confirmation** (`Mailer.deliver_confirmation_instructions/2`)
   - Sent when new account is created
   - Contains verification link

3. **Password Reset** (`Mailer.deliver_reset_password_instructions/2`)
   - Sent when password reset is requested
   - Contains reset link with 24-hour expiration

### Future Enhancements

- Low credit balance warnings
- Monthly usage summaries
- Failed payment notifications
- Subscription renewal reminders

## Security Considerations

1. **Email Validation**: All email addresses are validated before sending
2. **Staging Protection**: Production emails cannot be sent from staging
3. **Async Processing**: Email failures don't affect webhook processing
4. **Sanitized Logging**: Email addresses are partially masked in logs
5. **HTTPS Only**: All Mailgun API calls use HTTPS

## Monitoring

Monitor email delivery through:

1. **Application Logs**: All email attempts are logged
2. **Mailgun Dashboard**: Track delivery rates and bounces
3. **Webhook Events**: Dodo webhooks log email trigger events

## API Reference

### Send Purchase Confirmation

```elixir
# With workspace lookup
PurchaseConfirmation.send_purchase_confirmation(
  workspace_id,
  package_id,
  credits_added,
  new_balance,
  payment_id
)

# Direct send (no workspace lookup)
PurchaseConfirmation.send_purchase_confirmation_quick(
  user_email,
  user_name,
  package_id,
  credits_added,
  new_balance,
  payment_id
)
```

### Check Staging Controls

```elixir
alias Sparkline.Email.StagingWrapper

# Check if email would be sent
StagingWrapper.email_allowed?("user@example.com")

# Check environment
StagingWrapper.staging_environment?()
StagingWrapper.staging_enabled?()
```

## Support

For email delivery issues, contact the development team with:
- Environment (staging/production)
- Workspace ID
- Approximate time of purchase
- Email address expecting notification

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
