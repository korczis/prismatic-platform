# Email Deployment Checklist for Sparkline

## Pre-Deployment

### 1. Choose Email Provider
- [ ] **Option A: Mailgun (Recommended)**
  - [ ] Create account at [mailgun.com](https://mailgun.com)
  - [ ] Verify email address
  - [ ] Get API key from dashboard
  - [ ] Note domain (sandbox for testing, custom for production)
  - [ ] (Optional) Configure custom domain with DNS records

- [ ] **Option B: SendGrid**
  - [ ] Create account at [sendgrid.com](https://sendgrid.com)
  - [ ] Complete identity verification
  - [ ] Generate API key with full access
  - [ ] Save API key (shown only once!)

- [ ] **Option C: Gmail SMTP**
  - [ ] Enable 2-Factor Authentication on Google account
  - [ ] Generate App Password
  - [ ] Save credentials securely

- [ ] **Option D: Generic SMTP**
  - [ ] Get SMTP server details from provider
  - [ ] Note server, port, username, password
  - [ ] Confirm SSL/TLS settings

### 2. Local Testing
- [ ] Update `config/runtime.exs` with email configuration
- [ ] Set environment variables locally for testing
- [ ] Test with `iex -S mix`:
  ```elixir
  import Swoosh.Email
  email = new() |> to("test@example.com") |> from({"Test", "test@example.com"}) |> subject("Test") |> text_body("Test")
  Sparkline.Mailer.deliver(email)
  ```
- [ ] Verify email arrives in test account

## Deployment

### 3. Configure Fly.io Secrets

Run the setup script:
```bash
./scripts/setup-production-email.sh
```

OR manually set secrets:

**For Mailgun:**
```bash
fly secrets set MAILGUN_API_KEY="key-xxxxxxxxxx" \
                MAILGUN_DOMAIN="mg.yourdomain.com" \
                --app sparkline
```

**For SendGrid:**
```bash
fly secrets set SENDGRID_API_KEY="SG.xxxxxxxxxx" \
                --app sparkline
```

**For Gmail:**
```bash
fly secrets set GMAIL_USERNAME="your@gmail.com" \
                GMAIL_PASSWORD="xxxx-xxxx-xxxx-xxxx" \
                --app sparkline
```

**For Generic SMTP:**
```bash
fly secrets set SMTP_SERVER="smtp.provider.com" \
                SMTP_USERNAME="username" \
                SMTP_PASSWORD="password" \
                SMTP_PORT="465" \
                SMTP_SSL="true" \
                --app sparkline
```

### 4. Deploy Application
- [ ] Commit all changes:
  ```bash
  git add config/runtime.exs
  git commit -m "Configure production email provider"
  ```
- [ ] Deploy to Fly.io:
  ```bash
  fly deploy --app sparkline
  ```
- [ ] Monitor deployment:
  ```bash
  fly logs --app sparkline
  ```
- [ ] Check for deployment errors

## Post-Deployment Testing

### 5. Verify Email Configuration
- [ ] SSH into production:
  ```bash
  fly ssh console --app sparkline
  ./bin/sparkline remote
  ```
- [ ] Check configuration:
  ```elixir
  Application.get_env(:sparkline, Sparkline.Mailer)
  ```
- [ ] Verify correct adapter is configured

### 6. Test Email Sending

Run the test script:
```bash
./scripts/test-email-production.sh
```

OR manually test:
- [ ] Send test email from production console
- [ ] Check recipient inbox
- [ ] Check spam/junk folder if not in inbox
- [ ] Verify email content and formatting

### 7. Test Application Features

#### User Registration
- [ ] Visit `https://your-app.fly.dev/users/sign_up`
- [ ] Register with valid email
- [ ] Check for confirmation email
- [ ] Click confirmation link
- [ ] Verify account activation

#### Password Reset
- [ ] Visit `https://your-app.fly.dev/users/log_in`
- [ ] Click "Forgot password?"
- [ ] Enter email address
- [ ] Check for reset email
- [ ] Click reset link
- [ ] Set new password
- [ ] Verify login with new password

### 8. Monitor and Verify

- [ ] Check application logs for email errors:
  ```bash
  fly logs --app sparkline | grep -i mailer
  ```
- [ ] Monitor email provider dashboard for:
  - [ ] Delivery rate
  - [ ] Bounce rate
  - [ ] Spam complaints
- [ ] Set up email provider webhooks (optional)

## Troubleshooting

### Common Issues

#### No emails received
- [ ] Check logs for errors
- [ ] Verify secrets are set correctly
- [ ] Check spam/junk folder
- [ ] Verify email address is correct
- [ ] Check provider dashboard for sent emails

#### Authentication errors
- [ ] Verify API key/credentials
- [ ] Check region settings (US vs EU for Mailgun)
- [ ] Regenerate API keys if needed
- [ ] Ensure correct permissions

#### Rate limiting
- [ ] Check provider limits
- [ ] Upgrade plan if needed
- [ ] Implement rate limiting in application

#### Emails marked as spam
- [ ] Configure SPF records
- [ ] Set up DKIM signing
- [ ] Add DMARC policy
- [ ] Use custom domain (not sandbox)
- [ ] Ensure proper unsubscribe links

## Production Checklist

### Security
- [ ] API keys stored as secrets (not in code)
- [ ] HTTPS enforced for all links in emails
- [ ] Rate limiting implemented
- [ ] Email validation on user input

### Compliance
- [ ] Unsubscribe option available
- [ ] Privacy policy linked
- [ ] GDPR compliance (if applicable)
- [ ] CAN-SPAM compliance

### Monitoring
- [ ] Email delivery monitoring set up
- [ ] Bounce handling configured
- [ ] Error alerting configured
- [ ] Performance metrics tracked

### Documentation
- [ ] Email provider credentials documented securely
- [ ] DNS records documented
- [ ] Support process documented
- [ ] Troubleshooting guide available

## Quick Reference

### Commands
```bash
# Setup email
./scripts/setup-production-email.sh

# Test email
./scripts/test-email-production.sh

# Check secrets
fly secrets list --app sparkline

# View logs
fly logs --app sparkline | grep -i mailer

# SSH to production
fly ssh console --app sparkline

# Remote console
./bin/sparkline remote
```

### Environment Variables
```bash
# Mailgun
MAILGUN_API_KEY
MAILGUN_DOMAIN
MAILGUN_BASE_URL (optional, for EU)

# SendGrid
SENDGRID_API_KEY

# Gmail
GMAIL_USERNAME
GMAIL_PASSWORD

# Generic SMTP
SMTP_SERVER
SMTP_USERNAME
SMTP_PASSWORD
SMTP_PORT
SMTP_SSL
SMTP_TLS
```

## Sign-off

- [ ] Email sending tested and working
- [ ] User registration flow verified
- [ ] Password reset flow verified
- [ ] Documentation updated
- [ ] Team notified of changes
- [ ] Monitoring configured

**Deployment completed by:** _________________

**Date:** _________________

**Notes:** _________________

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
