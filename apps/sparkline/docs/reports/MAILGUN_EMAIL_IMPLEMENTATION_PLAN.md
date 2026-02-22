# MAILGUN EMAIL IMPLEMENTATION PLAN FOR SPARKLINE
## Complete Strategy for Production Email Confirmation System

**Date**: 2026-01-05
**Platform**: Sparkline on Fly.io
**Stack**: Elixir/Phoenix + Swoosh + Mailgun
**Issue**: Email confirmation not working in production ("email_not_confirmed" error)

---

## EXECUTIVE SUMMARY

### Current State
- ✅ Email system infrastructure exists (Swoosh + Mailer module)
- ✅ Runtime configuration supports multiple providers (Mailgun priority)
- ✅ User authentication enforces email confirmation
- ✅ Email templates already implemented
- ❌ No email provider credentials configured in production
- ❌ Using Local adapter (emails not being sent)

### Root Cause
Production environment lacks configured email provider credentials, defaulting to Local adapter which doesn't send actual emails.

### Solution
Configure Mailgun (recommended) as production email provider with proper Fly.io secrets.

---

## 1. CURRENT STATE ANALYSIS

### Email System Architecture

```
┌──────────────────────┐
│  User Registration   │
└──────────┬───────────┘
           │
           ▼
┌──────────────────────┐
│  Sparkline.Auth      │
│  - register_user()   │
│  - deliver_confirmation()
└──────────┬───────────┘
           │
           ▼
┌──────────────────────┐
│  Sparkline.Mailer    │
│  - deliver_confirmation_instructions()
│  - deliver_reset_password_instructions()
└──────────┬───────────┘
           │
           ▼
┌──────────────────────┐
│  Swoosh Adapter      │
│  Priority:           │
│  1. Mailgun ✓        │
│  2. SendGrid         │
│  3. Gmail SMTP       │
│  4. Generic SMTP     │
│  5. Local (fallback) │
└──────────────────────┘
```

### Configuration Analysis

**runtime.exs (lines 223-269)**:
- ✅ Mailgun adapter configured as priority 1
- ✅ Auto-detection based on environment variables
- ✅ Falls back to Local adapter if no provider configured
- ✅ Swoosh API client configured for HTTP providers

**Required Environment Variables**:
```elixir
MAILGUN_API_KEY     # Mailgun API key
MAILGUN_DOMAIN      # Your Mailgun domain
MAILGUN_BASE_URL    # Optional (defaults to https://api.mailgun.net/v3)
```

### Authentication Flow

**User Registration → Email Confirmation Required**:
1. User signs up via `Sparkline.Auth.register_user/1`
2. Confirmation token generated via `UserToken.build_email_token/2`
3. Email sent via `Sparkline.Mailer.deliver_confirmation_instructions/2`
4. Login blocked until `confirmed_at` is set (line 179, auth.ex)
5. User clicks confirmation link → `confirm_user/1` updates `confirmed_at`

---

## 2. MAILGUN ACCOUNT SETUP REQUIREMENTS

### Account Creation
1. **Sign up**: https://signup.mailgun.com/
2. **Free Tier**: 1,000 emails/month (sufficient for MVP)
3. **Flex Plan**: Pay-as-you-go after free tier

### Required Setup Steps

#### A. Domain Configuration
```
Option 1: Sandbox Domain (Quick Start)
- Use: sandbox[hash].mailgun.org
- Limitation: Only authorized recipients
- Good for: Testing/development

Option 2: Custom Domain (Production Ready)
- Add your domain (e.g., mg.sparkline.app)
- Verify DNS records:
  - SPF: TXT record
  - DKIM: TXT record
  - MX records (optional for receiving)
  - CNAME for tracking (optional)
```

#### B. API Credentials
```
Region: US (api.mailgun.net) or EU (api.eu.mailgun.net)
API Key: Starts with "key-"
Domain: Your verified domain
```

#### C. Sender Configuration
```
Default From: noreply@sparkline.app
Reply-To: support@sparkline.app (optional)
```

---

## 3. SWOOSH CONFIGURATION STRATEGY

### Development Environment
```elixir
# config/dev.exs
config :sparkline, Sparkline.Mailer,
  adapter: Swoosh.Adapters.Local

# View emails at: http://localhost:4002/dev/mailbox
```

### Test Environment
```elixir
# config/test.exs
config :sparkline, Sparkline.Mailer,
  adapter: Swoosh.Adapters.Test
```

### Production Environment
```elixir
# config/runtime.exs (already configured)
config :sparkline, Sparkline.Mailer,
  adapter: Swoosh.Adapters.Mailgun,
  api_key: System.get_env("MAILGUN_API_KEY"),
  domain: System.get_env("MAILGUN_DOMAIN"),
  base_url: System.get_env("MAILGUN_BASE_URL", "https://api.mailgun.net/v3")
```

---

## 4. FLY.IO ENVIRONMENT VARIABLE PLAN

### Setting Secrets via Fly CLI

```bash
# Step 1: Set Mailgun credentials
fly secrets set MAILGUN_API_KEY="key-your-mailgun-api-key" \
                MAILGUN_DOMAIN="mg.sparkline.app" \
                --app sparkline

# Optional: EU region
fly secrets set MAILGUN_BASE_URL="https://api.eu.mailgun.net/v3" \
                --app sparkline

# Step 2: Verify secrets
fly secrets list --app sparkline

# Step 3: Deploy to apply changes
fly deploy --app sparkline
```

### Security Best Practices
- ✅ Never commit API keys to git
- ✅ Use Fly secrets for production
- ✅ Rotate API keys periodically
- ✅ Use different keys for staging/production

---

## 5. EMAIL TEMPLATE DESIGN APPROACH

### Current Templates (Already Implemented)

**Confirmation Email** (mailer.ex, lines 9-34):
```html
Subject: "Confirm your Sparkline account"
Body:
- Welcome message
- Confirmation link (clickable + plain text)
- Security notice
```

**Password Reset** (mailer.ex, lines 39-67):
```html
Subject: "Reset your Sparkline password"
Body:
- Reset request notification
- Reset link (clickable + plain text)
- 24-hour expiration notice
- Security warning
```

### Enhancement Recommendations

#### A. Professional Template Structure
```elixir
defmodule Sparkline.Mailer.Templates do
  @logo_url "https://sparkline.app/images/logo.png"
  @support_email "support@sparkline.app"

  def base_layout(content) do
    """
    <!DOCTYPE html>
    <html>
      <head>
        <meta charset="UTF-8">
        <style>
          body { font-family: -apple-system, sans-serif; }
          .container { max-width: 600px; margin: 0 auto; }
          .header { background: #6366f1; padding: 20px; }
          .content { padding: 30px; }
          .button {
            background: #6366f1;
            color: white;
            padding: 12px 24px;
            text-decoration: none;
            border-radius: 6px;
            display: inline-block;
          }
        </style>
      </head>
      <body>
        <div class="container">
          <div class="header">
            <img src="#{@logo_url}" alt="Sparkline">
          </div>
          <div class="content">
            #{content}
          </div>
          <div class="footer">
            <p>Questions? Contact #{@support_email}</p>
          </div>
        </div>
      </body>
    </html>
    """
  end
end
```

#### B. Improved From Address
```elixir
def from_address do
  {"Sparkline", "noreply@#{mailgun_domain()}"}
end

defp mailgun_domain do
  System.get_env("MAILGUN_DOMAIN", "sparkline.app")
end
```

---

## 6. TESTING METHODOLOGY

### A. Local Development Testing
```elixir
# Test email delivery locally
iex> user = Sparkline.Auth.get_user!(user_id)
iex> url_fun = fn token -> "http://localhost:4002/confirm/#{token}" end
iex> Sparkline.Auth.deliver_user_confirmation_instructions(user, url_fun)

# Check mailbox at http://localhost:4002/dev/mailbox
```

### B. Staging Environment Testing
```bash
# 1. Create staging app
fly apps create sparkline-staging

# 2. Set staging secrets
fly secrets set MAILGUN_API_KEY="key-staging-key" \
                MAILGUN_DOMAIN="sandbox-domain.mailgun.org" \
                --app sparkline-staging

# 3. Deploy to staging
fly deploy --app sparkline-staging

# 4. Test registration flow
curl -X POST https://sparkline-staging.fly.dev/api/auth/register \
  -H "Content-Type: application/json" \
  -d '{"email":"test@example.com","password":"Test123!"}'
```

### C. Production Validation
```elixir
# Production console
fly ssh console --app sparkline

# Inside console
./bin/sparkline remote

# Test email sending
iex> Sparkline.Mailer.deliver_confirmation_instructions(
  %{email: "authorized@example.com"},
  "https://sparkline.app/confirm/test-token"
)
```

### D. Automated Testing
```elixir
# test/sparkline/mailer_test.exs
defmodule Sparkline.MailerTest do
  use Sparkline.DataCase
  import Swoosh.TestAssertions

  test "delivers confirmation email" do
    user = insert(:user, confirmed_at: nil)
    url = "https://example.com/confirm/token"

    Sparkline.Mailer.deliver_confirmation_instructions(user, url)

    assert_email_sent(
      to: {user.email, user.email},
      subject: "Confirm your Sparkline account",
      text_body: ~r/#{url}/
    )
  end
end
```

---

## 7. DEPLOYMENT SEQUENCE

### Phase 1: Mailgun Setup (15 minutes)
```
1. Create Mailgun account
2. Choose domain strategy (sandbox or custom)
3. Get API credentials
4. Verify domain (if custom)
```

### Phase 2: Configuration (10 minutes)
```bash
# Set secrets
fly secrets set MAILGUN_API_KEY="key-xxx" \
                MAILGUN_DOMAIN="mg.sparkline.app" \
                --app sparkline

# Verify configuration
fly secrets list --app sparkline
```

### Phase 3: Deployment (5 minutes)
```bash
# Deploy changes
fly deploy --app sparkline

# Monitor logs
fly logs --app sparkline
```

### Phase 4: Validation (10 minutes)
```
1. Register new test account
2. Check Mailgun dashboard for sent email
3. Verify email delivery
4. Confirm account via link
5. Verify login works
```

---

## 8. MONITORING AND TROUBLESHOOTING GUIDE

### A. Mailgun Dashboard Monitoring
```
Dashboard URL: https://app.mailgun.com/app/dashboard

Metrics to Track:
- Delivery rate
- Bounce rate
- Complaint rate
- Open/Click rates (if tracking enabled)
```

### B. Application Logs
```bash
# Real-time logs
fly logs --app sparkline | grep -i mail

# SSH into container
fly ssh console --app sparkline
cat /app/log/error.log | grep -i mail
```

### C. Common Issues and Solutions

#### Issue 1: Emails Not Sending
```elixir
# Check adapter configuration
iex> Application.get_env(:sparkline, Sparkline.Mailer)
# Should show Swoosh.Adapters.Mailgun, not Local

# Solution: Ensure environment variables are set
fly secrets list --app sparkline
```

#### Issue 2: Invalid API Key
```
Error: {:error, %Swoosh.ApiClient.Response{status: 401}}

Solution:
1. Verify API key in Mailgun dashboard
2. Re-set secret: fly secrets set MAILGUN_API_KEY="key-xxx"
3. Redeploy: fly deploy
```

#### Issue 3: Domain Not Verified
```
Error: {:error, %{message: "Domain not found"}}

Solution:
1. Check domain verification in Mailgun
2. Complete DNS verification
3. Use sandbox domain for testing
```

#### Issue 4: Rate Limiting
```
Error: {:error, %{status: 429, message: "Too many requests"}}

Solution:
1. Implement exponential backoff
2. Upgrade Mailgun plan
3. Add rate limiting in app
```

### D. Email Delivery Debugging
```elixir
# Enhanced logging
defmodule Sparkline.Mailer do
  require Logger

  def deliver_with_logging(email) do
    Logger.info("Attempting to send email to: #{inspect(email.to)}")

    case deliver(email) do
      {:ok, _} = success ->
        Logger.info("Email sent successfully to: #{inspect(email.to)}")
        success

      {:error, reason} = error ->
        Logger.error("Failed to send email: #{inspect(reason)}")
        error
    end
  end
end
```

---

## 9. SECURITY CONSIDERATIONS

### API Key Security
```elixir
# Never log API keys
defmodule Sparkline.Mailer.Security do
  def sanitize_config(config) do
    config
    |> Map.put(:api_key, "[REDACTED]")
    |> inspect()
  end
end
```

### Rate Limiting
```elixir
# Implement application-level rate limiting
defmodule Sparkline.Mailer.RateLimiter do
  use GenServer

  @max_emails_per_minute 30
  @max_emails_per_hour 500

  def check_rate_limit(email_address) do
    # Implementation
  end
end
```

### Email Validation
```elixir
# Validate email addresses before sending
defmodule Sparkline.Mailer.Validator do
  @email_regex ~r/^[^\s]+@[^\s]+\.[^\s]+$/

  def valid_email?(email) do
    Regex.match?(@email_regex, email)
  end
end
```

---

## 10. COST ANALYSIS

### Mailgun Pricing
```
Free Tier: 1,000 emails/month
- Perfect for MVP/testing
- No credit card required

Flex Plan: $1/1,000 emails
- Pay as you go
- No monthly minimum

Foundation: $35/month
- 50,000 emails included
- $0.70/1,000 additional
```

### Cost Optimization
1. Use Free Tier during development
2. Monitor usage via dashboard
3. Set up billing alerts
4. Consider batching emails
5. Clean bounce list regularly

---

## IMMEDIATE ACTION ITEMS

### 🎯 Quick Fix (5 minutes)
```bash
# 1. Get Mailgun trial (sandbox domain)
# 2. Set secrets
fly secrets set MAILGUN_API_KEY="key-xxx" \
                MAILGUN_DOMAIN="sandboxXXX.mailgun.org" \
                --app sparkline

# 3. Deploy
fly deploy --app sparkline

# 4. Test registration
```

### 📋 Complete Implementation (30 minutes)
1. ✅ Create Mailgun account
2. ✅ Configure custom domain (optional)
3. ✅ Set Fly.io secrets
4. ✅ Deploy to production
5. ✅ Test email flow
6. ✅ Monitor delivery
7. ✅ Document API keys securely

### 🔄 Follow-up Tasks
- [ ] Add email templates with branding
- [ ] Implement email preview/testing tool
- [ ] Set up email analytics
- [ ] Configure bounce handling
- [ ] Add unsubscribe management
- [ ] Implement email queuing (Oban)

---

## VALIDATION CHECKLIST

### Pre-Deployment
- [ ] Mailgun account created
- [ ] API key obtained
- [ ] Domain configured
- [ ] Secrets set in Fly.io
- [ ] Local testing completed

### Post-Deployment
- [ ] Registration creates user
- [ ] Confirmation email sent
- [ ] Email received (check spam)
- [ ] Confirmation link works
- [ ] Login successful after confirmation
- [ ] Password reset works
- [ ] Logs show successful delivery

### Monitoring
- [ ] Mailgun dashboard shows activity
- [ ] No errors in Fly.io logs
- [ ] Delivery rate > 95%
- [ ] Bounce rate < 5%

---

## SUMMARY

The email confirmation system is fully implemented in code but lacks production email provider configuration. The solution is straightforward:

1. **Immediate Fix**: Add Mailgun credentials to Fly.io secrets
2. **No Code Changes Required**: System already configured for Mailgun
3. **Time to Resolution**: 5-10 minutes with sandbox domain
4. **Production Ready**: 30 minutes with custom domain setup

The architecture is solid, secure, and follows best practices. Once Mailgun credentials are configured, email confirmation will work immediately.

---

**Generated**: 2026-01-05
**Platform**: Sparkline Production (Fly.io)
**Status**: Ready for Implementation

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
