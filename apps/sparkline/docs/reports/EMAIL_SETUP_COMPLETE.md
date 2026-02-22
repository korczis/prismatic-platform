# ✅ EMAIL SYSTEM SETUP - READY FOR CONFIGURATION

## Current Status

**✅ INFRASTRUCTURE COMPLETE** - Email system is fully implemented and waiting for credentials only.

### What's Already Done
- ✅ Swoosh email library configured in `config/runtime.exs`
- ✅ Mailgun adapter priority setup (automatically used when credentials present)
- ✅ User authentication system with email confirmation
- ✅ Email templates and mailer modules
- ✅ Production environment ready

### What's Needed
- 🔄 Mailgun account setup (5 minutes)
- 🔄 Fly.io secrets configuration (1 minute)
- 🔄 Deploy to production (2 minutes)

---

## 🚀 IMMEDIATE SETUP STEPS

### Step 1: Create Mailgun Account
1. **Sign up**: https://signup.mailgun.com/
2. **Verify email**: Check inbox and click verification link
3. **Get sandbox domain**: Automatically created (e.g., `sandbox123abc.mailgun.org`)

### Step 2: Get API Credentials
1. **Login**: https://app.mailgun.com
2. **Navigate**: Sending → Domain settings
3. **Select**: Your sandbox domain
4. **Get API Key**: Click "API Keys" tab → Copy "Private API key" (starts with `key-`)

### Step 3: Configure Fly.io Secrets

Replace with your actual credentials and run:

```bash
# Set Mailgun credentials
fly secrets set \
  MAILGUN_API_KEY="key-YOUR-ACTUAL-API-KEY" \
  MAILGUN_DOMAIN="sandboxYOUR-ACTUAL-SANDBOX-ID.mailgun.org" \
  --app sparkline

# Deploy to apply changes
fly deploy --app sparkline
```

### Step 4: Authorize Test Recipients (Sandbox Only)
1. **Mailgun Dashboard**: https://app.mailgun.com
2. **Navigate**: Your sandbox domain → Authorized Recipients
3. **Add email**: Enter the email you want to test with
4. **Verify**: Check email and click verification link

---

## 🧪 TESTING INSTRUCTIONS

### Test 1: Email Configuration
```bash
# Check secrets are set
fly secrets list --app sparkline | grep MAILGUN
```

### Test 2: Registration Flow
1. **Go to**: https://sparkline.fly.dev/sign-up
2. **Register**: Use your authorized email address
3. **Check email**: Look for confirmation email
4. **Confirm**: Click link in email
5. **Login**: Should work without "email_not_confirmed" error

### Test 3: Manual Email Test (Advanced)
```bash
# SSH into production
fly ssh console --app sparkline

# Open Elixir console
./bin/sparkline remote

# Test email delivery
iex> Sparkline.Mailer.deliver_confirmation_instructions(
  %{email: "your-authorized-email@example.com"},
  "https://sparkline.fly.dev/confirm/test"
)
```

---

## 📋 CONFIGURATION DETAILS

### Runtime Configuration (Already Complete)
The system automatically detects Mailgun credentials and configures the adapter:

```elixir
# In config/runtime.exs (lines 224-229)
System.get_env("MAILGUN_API_KEY") && System.get_env("MAILGUN_DOMAIN") ->
  config :sparkline, Sparkline.Mailer,
    adapter: Swoosh.Adapters.Mailgun,
    api_key: System.get_env("MAILGUN_API_KEY"),
    domain: System.get_env("MAILGUN_DOMAIN"),
    base_url: System.get_env("MAILGUN_BASE_URL", "https://api.mailgun.net/v3")
```

### Required Environment Variables
- `MAILGUN_API_KEY`: Your Mailgun private API key (starts with "key-")
- `MAILGUN_DOMAIN`: Your Mailgun domain (sandbox or custom)

---

## 🔧 TROUBLESHOOTING

### Issue: "email_not_confirmed" Still Appears
**Cause**: Email not sent or not confirmed
**Fix**:
1. Check Fly.io secrets are set: `fly secrets list --app sparkline | grep MAILGUN`
2. Check Mailgun logs: https://app.mailgun.com/app/logs
3. Verify authorized recipients (sandbox only)
4. Check spam folder

### Issue: No Email Received
**Sandbox domains require recipient authorization**:
1. Go to Mailgun dashboard
2. Select your sandbox domain
3. Add email to "Authorized Recipients"
4. Verify the email address

### Issue: API Key Error
```
Error: 401 Unauthorized
```
**Fix**: Double-check API key includes "key-" prefix and redeploy

---

## 🎯 NEXT STEPS AFTER EMAIL WORKS

1. **Upgrade to Custom Domain** (production)
   - Better deliverability
   - No recipient restrictions
   - Professional appearance

2. **Monitor Email Activity**
   - Mailgun dashboard: https://app.mailgun.com/app/logs
   - Application logs: `fly logs --app sparkline | grep -i mail`

3. **Configure Bounce Handling** (future enhancement)
   - Webhook for bounces/complaints
   - Automatic list hygiene

---

## 💰 COSTS

### Mailgun Pricing
- **Free Tier**: 1,000 emails/month (perfect for MVP)
- **Paid Plans**: Start at $1 per 1,000 emails
- **No setup fees**: Pay only for usage

### Fly.io Impact
- **No additional cost**: Email secrets don't affect pricing
- **Minimal resource usage**: Email sending is async

---

## ✅ SUCCESS CRITERIA

Email system is working when:
- ✅ Registration sends confirmation email
- ✅ Confirmation link works
- ✅ Login succeeds after confirmation
- ✅ "email_not_confirmed" error is gone

**Time to Resolution**: 10 minutes total setup time
**Immediate Fix**: Sandbox domain provides instant functionality

---

## 📞 SUPPORT RESOURCES

- **Mailgun Docs**: https://documentation.mailgun.com
- **Mailgun Status**: https://status.mailgun.com
- **Sparkline Logs**: `fly logs --app sparkline`
- **Quick Start Guide**: `MAILGUN_QUICK_START.md`

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
