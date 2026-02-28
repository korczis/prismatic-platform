# Production Email Setup for Sparkline on Fly.io

## Overview

This guide provides step-by-step instructions for setting up production email verification for Sparkline deployed on Fly.io. We offer multiple email provider options with Mailgun as the recommended choice due to its generous free tier.

## Table of Contents
1. [Provider Comparison](#provider-comparison)
2. [Option 1: Mailgun (RECOMMENDED)](#option-1-mailgun-recommended)
3. [Option 2: SendGrid](#option-2-sendgrid)
4. [Option 3: Gmail SMTP](#option-3-gmail-smtp)
5. [Option 4: Generic SMTP](#option-4-generic-smtp)
6. [Fly.io Deployment](#flyio-deployment)
7. [Testing Checklist](#testing-checklist)
8. [Troubleshooting](#troubleshooting)

## Provider Comparison

| Provider | Free Tier | Setup Difficulty | Reliability | Notes |
|----------|-----------|------------------|-------------|--------|
| **Mailgun** | 1,000 emails/month | Easy | Excellent | Best for production, great API |
| **SendGrid** | 100 emails/day | Easy | Excellent | Good alternative, smaller free tier |
| **Gmail SMTP** | 500 emails/day | Medium | Good | Requires app password, personal use |
| **Generic SMTP** | Varies | Varies | Varies | Works with any SMTP provider |

## Option 1: Mailgun (RECOMMENDED)

### Step 1: Create Mailgun Account

1. Go to [Mailgun.com](https://www.mailgun.com)
2. Sign up for a free account
3. Verify your email address
4. Note: Free tier requires credit card for verification (won't be charged)

### Step 2: Configure Domain (Optional but Recommended)

For custom domain emails:
1. Go to Dashboard → Sending → Domains
2. Click "Add New Domain"
3. Enter your domain (e.g., `mail.yourdomain.com`)
4. Add the DNS records shown to your domain provider
5. Verify domain ownership

For testing, you can use Mailgun's sandbox domain:
- Domain: `sandbox[random].mailgun.org`
- Note: Sandbox only sends to verified email addresses

### Step 3: Get API Credentials

1. Go to Dashboard → API Keys
2. Copy your Private API Key
3. Note your domain (custom or sandbox)

### Step 4: Configure Fly.io Secrets

```bash
# Set Mailgun credentials
fly secrets set MAILGUN_API_KEY="your-private-api-key" \
                MAILGUN_DOMAIN="your-domain.com" \
                --app sparkline

# For EU region (optional)
fly secrets set MAILGUN_BASE_URL="https://api.eu.mailgun.net/v3" \
                --app sparkline
```

### Step 5: Deploy

```bash
fly deploy --app sparkline
```

## Option 2: SendGrid

### Step 1: Create SendGrid Account

1. Go to [SendGrid.com](https://sendgrid.com)
2. Sign up for a free account
3. Complete identity verification

### Step 2: Create API Key

1. Go to Settings → API Keys
2. Click "Create API Key"
3. Name: "Sparkline Production"
4. API Key Permissions: "Full Access"
5. Copy the API key (shown only once!)

### Step 3: Configure Fly.io Secrets

```bash
fly secrets set SENDGRID_API_KEY="***REMOVED***" \
                --app sparkline
```

### Step 4: Deploy

```bash
fly deploy --app sparkline
```

## Option 3: Gmail SMTP

### Step 1: Enable 2-Factor Authentication

1. Go to [Google Account Security](https://myaccount.google.com/security)
2. Enable 2-Step Verification if not already enabled

### Step 2: Generate App Password

1. Go to [App Passwords](https://myaccount.google.com/apppasswords)
2. Select app: "Mail"
3. Select device: "Other" → Enter "Sparkline"
4. Copy the generated 16-character password

### Step 3: Configure Fly.io Secrets

```bash
fly secrets set GMAIL_USERNAME="your-email@gmail.com" \
                GMAIL_PASSWORD="your-app-password" \
                --app sparkline
```

### Step 4: Deploy

```bash
fly deploy --app sparkline
```

## Option 4: Generic SMTP

For any other SMTP provider (Amazon SES, Postmark, etc.):

### Configure Fly.io Secrets

```bash
fly secrets set SMTP_SERVER="smtp.provider.com" \
                SMTP_USERNAME="your-username" \
                SMTP_PASSWORD="your-password" \
                SMTP_PORT="465" \
                SMTP_SSL="true" \
                SMTP_TLS="always" \
                --app sparkline
```

### Deploy

```bash
fly deploy --app sparkline
```

## Fly.io Deployment

### Complete Deployment Checklist

1. **Check current secrets:**
   ```bash
   fly secrets list --app sparkline
   ```

2. **Set email provider secrets (choose one):**

   **Mailgun (Recommended):**
   ```bash
   fly secrets set MAILGUN_API_KEY="key-xxxxxxxxxxxxxxxxx" \
                   MAILGUN_DOMAIN="mg.yourdomain.com" \
                   --app sparkline
   ```

   **SendGrid:**
   ```bash
   fly secrets set SENDGRID_API_KEY="SG.xxxxxxxxxxxxxxxxx" \
                   --app sparkline
   ```

   **Gmail:**
   ```bash
   fly secrets set GMAIL_USERNAME="your-email@gmail.com" \
                   GMAIL_PASSWORD="xxxx-xxxx-xxxx-xxxx" \
                   --app sparkline
   ```

3. **Verify configuration:**
   ```bash
   fly ssh console --app sparkline
   # In the console:
   ./bin/sparkline remote
   # In IEx:
   Application.get_env(:sparkline, Sparkline.Mailer)
   ```

4. **Deploy the application:**
   ```bash
   fly deploy --app sparkline
   ```

5. **Monitor logs:**
   ```bash
   fly logs --app sparkline
   ```

## Testing Checklist

### 1. Test Email Sending from IEx Console

```bash
fly ssh console --app sparkline
./bin/sparkline remote
```

```elixir
# In IEx console
import Swoosh.Email

email = new()
|> to("test@example.com")
|> from({"Sparkline", "noreply@sparkline.app"})
|> subject("Test Email")
|> text_body("This is a test email from production.")

Sparkline.Mailer.deliver(email)
```

### 2. Test User Registration Flow

1. Visit `https://your-app.fly.dev/users/sign_up`
2. Register with a valid email
3. Check email for confirmation link
4. Click confirmation link
5. Verify account is activated

### 3. Test Password Reset Flow

1. Visit `https://your-app.fly.dev/users/log_in`
2. Click "Forgot password?"
3. Enter email address
4. Check email for reset link
5. Click reset link and set new password

### 4. Verify Email Delivery

Check that emails:
- [ ] Arrive within 1-2 minutes
- [ ] Have correct sender name and address
- [ ] Display HTML content properly
- [ ] Include working links
- [ ] Don't go to spam folder

## Troubleshooting

### Common Issues and Solutions

#### 1. Emails Not Sending

**Check logs:**
```bash
fly logs --app sparkline | grep -i mailer
```

**Verify configuration:**
```bash
fly ssh console --app sparkline
./bin/sparkline remote
Application.get_env(:sparkline, Sparkline.Mailer)
```

#### 2. Mailgun: "Forbidden" Error

- Verify API key is correct
- Check domain is verified (for custom domains)
- Ensure you're using the correct region (US vs EU)

#### 3. SendGrid: "Unauthorized" Error

- Regenerate API key with full access
- Verify key is set correctly in secrets

#### 4. Gmail: "Authentication Failed"

- Ensure using App Password, not regular password
- Verify 2FA is enabled on Google account
- Check "Less secure app access" if using older setup

#### 5. Emails Going to Spam

**Improve deliverability:**
1. Use a custom domain (not sandbox)
2. Set up SPF, DKIM, and DMARC records
3. Use consistent "from" address
4. Include unsubscribe links
5. Avoid spam trigger words

### DNS Records for Custom Domain (Mailgun)

Add these records to your DNS provider:

```
Type: TXT
Host: @
Value: v=spf1 include:mailgun.org ~all

Type: TXT
Host: krs._domainkey
Value: [provided by Mailgun]

Type: MX
Host: mg
Priority: 10
Value: mxa.mailgun.org

Type: MX
Host: mg
Priority: 10
Value: mxb.mailgun.org
```

### Environment Variables Reference

| Variable | Description | Required | Example |
|----------|-------------|----------|---------|
| **Mailgun** | | | |
| `MAILGUN_API_KEY` | Private API key | Yes (for Mailgun) | `key-abc123...` |
| `MAILGUN_DOMAIN` | Sending domain | Yes (for Mailgun) | `mg.example.com` |
| `MAILGUN_BASE_URL` | API endpoint | No | `https://api.eu.mailgun.net/v3` |
| **SendGrid** | | | |
| `SENDGRID_API_KEY` | API key | Yes (for SendGrid) | `SG.abc123...` |
| **Gmail SMTP** | | | |
| `GMAIL_USERNAME` | Gmail address | Yes (for Gmail) | `user@gmail.com` |
| `GMAIL_PASSWORD` | App password | Yes (for Gmail) | `xxxx-xxxx-xxxx-xxxx` |
| **Generic SMTP** | | | |
| `SMTP_SERVER` | SMTP server | Yes (for SMTP) | `smtp.provider.com` |
| `SMTP_USERNAME` | Username | Yes (for SMTP) | `user@example.com` |
| `SMTP_PASSWORD` | Password | Yes (for SMTP) | `password123` |
| `SMTP_PORT` | Port number | No | `465` or `587` |
| `SMTP_SSL` | Use SSL | No | `true` or `false` |
| `SMTP_TLS` | TLS setting | No | `always` or `if_available` |

## Production Best Practices

1. **Always use environment variables** - Never hardcode credentials
2. **Set up domain authentication** - SPF, DKIM, DMARC for better deliverability
3. **Monitor email metrics** - Track bounces, complaints, and delivery rates
4. **Implement rate limiting** - Prevent abuse of email features
5. **Add unsubscribe options** - Required by law in many jurisdictions
6. **Test regularly** - Set up monitoring for email delivery
7. **Keep logs** - Track sent emails for debugging and compliance

## Quick Start Commands

```bash
# 1. Choose and set up your email provider (see sections above)

# 2. Set secrets on Fly.io (example with Mailgun)
fly secrets set MAILGUN_API_KEY="your-key" \
                MAILGUN_DOMAIN="your-domain" \
                --app sparkline

# 3. Deploy
fly deploy --app sparkline

# 4. Test
fly ssh console --app sparkline
./bin/sparkline remote
# Run test code from Testing section

# 5. Monitor
fly logs --app sparkline
```

## Support

For issues specific to:
- **Mailgun**: [Mailgun Support](https://help.mailgun.com)
- **SendGrid**: [SendGrid Support](https://support.sendgrid.com)
- **Fly.io**: [Fly.io Community](https://community.fly.io)
- **Sparkline**: Check application logs and this documentation

---

Last updated: January 2026

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
