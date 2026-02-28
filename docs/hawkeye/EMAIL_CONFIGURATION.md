# Hawkeye Email Configuration Documentation

## Overview

This document describes the email configuration for Hawkeye visitor intelligence platform, covering both development and production environments.

## Email Infrastructure

### 1. Email Adapter (Swoosh)

Hawkeye uses Swoosh for email delivery with different adapters per environment:

- **Development**: `Swoosh.Adapters.Local` - Emails viewable at http://localhost:4000/dev/mailbox
- **Production**: `Swoosh.Adapters.Mailgun` - Sends real emails via Mailgun API

### 2. Configuration Files

#### Development (config/dev.exs)
```elixir
config :prismatic, Prismatic.Mailer,
  adapter: Swoosh.Adapters.Local
```

#### Production (config/runtime.exs)
```elixir
if mailgun_api_key do
  config :prismatic, Prismatic.Mailer,
    adapter: Swoosh.Adapters.Mailgun,
    api_key: mailgun_api_key,
    domain: mailgun_domain
else
  # Fallback to local adapter if Mailgun not configured
  config :prismatic, Prismatic.Mailer,
    adapter: Swoosh.Adapters.Local
end
```

### 3. Required Environment Variables

For production email delivery via Mailgun:

- `MAILGUN_API_KEY` - Your Mailgun API key (starts with "key-")
- `MAILGUN_DOMAIN` - Your verified Mailgun domain (e.g., "mg.example.com")
- `HAWKEYE_NOTIFICATION_EMAIL` - Default recipient for enrichment notifications (optional)
- `HAWKEYE_SENDER_EMAIL` - Override sender email (optional, defaults to hawkeye@{MAILGUN_DOMAIN})

## Email Notifications

### 1. Enrichment Complete Notification

Sent when visitor IP enrichment is completed successfully.

**Module**: `PrismaticVisitorIntelligence.Notifications.EmailNotifier`

**Function**: `send_enrichment_complete/3`

**Email Content**:
- Plain text format
- Includes IP address, location, company information
- Links to dashboard and export functionality
- Timestamp of enrichment

**Usage**:
```elixir
EmailNotifier.send_enrichment_complete(
  "user@example.com",
  enriched_visitor_data,
  workspace_id: "workspace-123"
)
```

### 2. High-Value Visitor Alert

Immediate notification when a high-value visitor is detected.

**Function**: `send_high_value_alert/3`

**Email Content**:
- Alert format with visitor score
- Company and location details
- Call-to-action for engagement

### 3. Integration with IPInfo Enrichment

The enrichment flow automatically sends email notifications:

```elixir
# Enrich visitor with email notification
IPInfoClient.enrich_visitor(
  "1.2.3.4",
  notify_email: "alerts@company.com",
  workspace_id: "workspace-123"
)
```

To disable notifications:
```elixir
IPInfoClient.enrich_visitor(
  "1.2.3.4",
  skip_notification: true
)
```

## Testing Email Configuration

### 1. Configuration Test Script

Run the email configuration test:
```bash
elixir test_email_config.exs
```

This validates:
- Environment variable presence
- API key format
- Domain configuration

### 2. Enrichment Email Test

Test the full enrichment email flow:
```bash
mix run test/manual/test_enrichment_email.exs
```

Or with a real email:
```bash
TEST_EMAIL=your@email.com mix run test/manual/test_enrichment_email.exs
```

### 3. Development Testing

In development, emails are captured locally:

1. Start the Phoenix server:
```bash
mix phx.server
```

2. Trigger an email (via test script or application)

3. View emails at: http://localhost:4000/dev/mailbox

## Mailgun Setup

### 1. DNS Configuration

Add the following DNS records to your domain:

**SPF Record**:
```
TXT: v=spf1 include:mailgun.org ~all
```

**DKIM Records**:
```
TXT pic._domainkey: k=rsa; p=[public_key_from_mailgun]
TXT s1._domainkey: k=rsa; p=[public_key_from_mailgun]
```

**MX Records** (if receiving email):
```
MX 10 mxa.mailgun.org
MX 10 mxb.mailgun.org
```

**Tracking CNAME** (optional):
```
CNAME email: mailgun.org
```

### 2. Verify Domain

1. Log into Mailgun dashboard
2. Navigate to Sending > Domains
3. Click on your domain
4. Check DNS verification status
5. Use "Check DNS Records" button to verify

### 3. API Key Management

1. Navigate to Settings > API Keys in Mailgun
2. Use the Private API Key (starts with "key-")
3. Store securely in environment variables
4. Never commit API keys to version control

## Production Deployment

### 1. Environment Setup

Set required environment variables on your production server:

```bash
export MAILGUN_API_KEY="key-your-actual-api-key"
export MAILGUN_DOMAIN="mg.yourdomain.com"
export HAWKEYE_NOTIFICATION_EMAIL="alerts@yourdomain.com"
```

### 2. Fly.io Deployment

For Fly.io deployments, set secrets:

```bash
fly secrets set MAILGUN_API_KEY="key-your-actual-api-key"
fly secrets set MAILGUN_DOMAIN="mg.yourdomain.com"
fly secrets set HAWKEYE_NOTIFICATION_EMAIL="alerts@yourdomain.com"
```

### 3. Verification

After deployment, verify email functionality:

1. Check application logs for email sending confirmations
2. Monitor Mailgun dashboard for sent emails
3. Test with real enrichment events

## Error Handling

### Email Failures Don't Break Enrichment

The email system is designed to be fault-tolerant:

- Email sending is asynchronous (Task.start)
- Failures are logged but don't interrupt enrichment
- Returns `{:error, reason}` for debugging

### Common Issues

**Issue**: Emails not sending in production
- Check: MAILGUN_API_KEY is set
- Check: MAILGUN_DOMAIN is verified
- Check: DNS records are properly configured

**Issue**: "401 Unauthorized" from Mailgun
- Verify API key is correct
- Ensure using Private API key, not Public key
- Check API key hasn't been revoked

**Issue**: Emails going to spam
- Verify SPF and DKIM records
- Use a verified sender domain
- Avoid spam trigger words in content

## Monitoring

### Application Logs

Monitor logs for email events:
```elixir
# Success
[info] Enrichment complete email sent to user@example.com for visitor 1.2.3.4

# Warning (non-breaking)
[warning] Failed to send enrichment email to user@example.com: {:error, :rate_limited}

# Error (caught, non-breaking)
[error] Exception sending enrichment email: %RuntimeError{...}
```

### Mailgun Dashboard

Monitor in Mailgun dashboard:
- Sending > Logs - View all sent emails
- Analytics - Track delivery rates
- Suppressions - Check bounces/unsubscribes

## Email Templates

Current templates are plain text for maximum deliverability:

### Enrichment Complete Template
```
Visitor Enrichment Complete
============================

Enrichment Details:
-------------------
IP Address: {ip_address}
Location: {city}, {country}
Company: {company_name}
Domain: {company_domain}

Metadata:
---------
Workspace: {workspace_id}
Timestamp: {timestamp}

Actions:
--------
View in Dashboard: {dashboard_url}
Export Data: {export_url}
```

Future enhancements may include:
- HTML templates with branding
- Customizable templates per workspace
- Email preferences management

## Security Considerations

1. **API Key Security**:
   - Store in environment variables only
   - Use different keys for dev/staging/production
   - Rotate keys periodically
   - Monitor for unauthorized usage

2. **Email Content**:
   - Sanitize all user input in emails
   - Avoid including sensitive data
   - Use secure links (HTTPS only)

3. **Rate Limiting**:
   - Implement application-level rate limiting
   - Monitor Mailgun rate limits
   - Use queuing for bulk emails

## Support

For issues or questions:
- Check this documentation first
- Review application logs
- Check Mailgun status page
- Contact support with error details

---

Last Updated: 2024-12-29
Issue References: #1195, #1196

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
