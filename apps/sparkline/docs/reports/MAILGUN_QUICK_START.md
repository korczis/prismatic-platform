# MAILGUN QUICK START GUIDE
## Fastest Path to Working Email Confirmation (5 Minutes)

---

## 🚀 IMMEDIATE FIX (Sandbox Domain)

### Step 1: Create Mailgun Account (2 minutes)
1. Go to: https://signup.mailgun.com/
2. Sign up with email
3. Verify your email address
4. You'll get a **sandbox domain** automatically (e.g., `sandbox123abc.mailgun.org`)

### Step 2: Get Your Credentials (1 minute)
1. Login to Mailgun: https://app.mailgun.com
2. Go to **Sending → Domain settings**
3. Select your sandbox domain
4. Click **API Keys** tab
5. Copy the **Private API key** (starts with `key-`)

### Step 3: Configure Fly.io (2 minutes)

```bash
# Option A: Use the setup script
cd sparkline
./scripts/setup-mailgun.sh setup

# Option B: Manual setup
fly secrets set \
  MAILGUN_API_KEY="key-YOUR-API-KEY-HERE" \
  MAILGUN_DOMAIN="sandboxYOUR-SANDBOX-ID.mailgun.org" \
  --app sparkline

# Deploy to apply changes
fly deploy --app sparkline
```

### Step 4: Authorize Test Recipients (Important!)
**Sandbox domains only send to authorized recipients:**

1. Go to Mailgun dashboard
2. Navigate to your sandbox domain
3. Click **Authorized Recipients**
4. Add your test email address
5. Check email and click verification link

---

## ✅ VERIFICATION STEPS

### Test Email Delivery
```bash
# SSH into your app
fly ssh console --app sparkline

# Open Elixir console
./bin/sparkline remote

# Test email sending
iex> Sparkline.Mailer.deliver_confirmation_instructions(
  %{email: "your-authorized-email@example.com"},
  "https://sparkline.app/confirm/test"
)

# Should return {:ok, ...}
```

### Test Registration Flow
1. Go to: https://sparkline.fly.dev/sign-up
2. Register with authorized email
3. Check inbox for confirmation email
4. Click confirmation link
5. Login should now work

---

## 🏭 PRODUCTION SETUP (Custom Domain)

### Why Custom Domain?
- No recipient authorization needed
- Professional appearance
- Better deliverability
- Production ready

### Setup Custom Domain (15 minutes)
```bash
# 1. Add domain in Mailgun
Dashboard → Sending → Domains → Add New Domain
Enter: mg.sparkline.app (or mail.sparkline.app)

# 2. Add DNS Records (in your DNS provider)
SPF:  TXT  @  "v=spf1 include:mailgun.org ~all"
DKIM: TXT  s1._domainkey  "k=rsa; p=MIG..."
MX:   MX   mg  10 mxa.mailgun.org
MX:   MX   mg  10 mxb.mailgun.org
CNAME: CNAME  email.mg  mailgun.org

# 3. Verify domain in Mailgun
Click "Verify DNS Settings"

# 4. Update Fly.io secrets
fly secrets set \
  MAILGUN_DOMAIN="mg.sparkline.app" \
  --app sparkline

# 5. Deploy
fly deploy --app sparkline
```

---

## 🐛 TROUBLESHOOTING

### Issue: No Email Received

**Check 1: Secrets Set?**
```bash
fly secrets list --app sparkline | grep MAILGUN
# Should show MAILGUN_API_KEY and MAILGUN_DOMAIN
```

**Check 2: Deployment Applied?**
```bash
fly status --app sparkline
# Should show recent deployment
```

**Check 3: Mailgun Activity?**
- Go to: https://app.mailgun.com/app/logs
- Check for sent emails
- Look for errors/bounces

**Check 4: Authorized Recipient? (Sandbox only)**
- Sandbox domains require recipient authorization
- Add email in Mailgun dashboard → Authorized Recipients

### Issue: "email_not_confirmed" Error

This is EXPECTED behavior until email is confirmed:
1. Check spam folder
2. Resend confirmation email
3. For testing, manually confirm in database:

```elixir
# SSH into app
fly ssh console --app sparkline
./bin/sparkline remote

# Manually confirm user (testing only!)
iex> user = Sparkline.Auth.get_user_by_email("test@example.com")
iex> Sparkline.Repo.update(Ecto.Changeset.change(user, confirmed_at: DateTime.utc_now()))
```

### Issue: API Key Invalid
```
Error: 401 Unauthorized
```

**Fix:**
1. Copy API key from Mailgun (including `key-` prefix)
2. Reset secret: `fly secrets set MAILGUN_API_KEY="key-xxx" --app sparkline`
3. Redeploy: `fly deploy --app sparkline`

---

## 📊 MONITORING

### Mailgun Dashboard
- **Logs**: https://app.mailgun.com/app/logs
- **Analytics**: https://app.mailgun.com/app/analytics
- **Suppressions**: https://app.mailgun.com/app/suppressions

### Application Logs
```bash
# Real-time logs
fly logs --app sparkline | grep -i mail

# Check for errors
fly logs --app sparkline | grep -i error
```

---

## 💰 COSTS

### Free Tier
- **1,000 emails/month free**
- Perfect for MVP/testing
- No credit card required

### Paid Plans
- **Flex**: $1 per 1,000 emails (pay as you go)
- **Foundation**: $35/month (50,000 emails included)
- **Growth**: $89/month (100,000 emails included)

---

## 🎯 NEXT STEPS

After basic email works:

1. **Upgrade to Custom Domain** (better deliverability)
2. **Add Email Templates** (professional appearance)
3. **Setup Bounce Handling** (maintain list health)
4. **Configure SPF/DKIM** (prevent spam marking)
5. **Add Email Analytics** (track engagement)
6. **Implement Queue System** (Oban for reliability)

---

## 📞 SUPPORT

### Mailgun Support
- Documentation: https://documentation.mailgun.com
- Status: https://status.mailgun.com
- Support: support@mailgun.com

### Sparkline Issues
- Logs: `fly logs --app sparkline`
- Console: `fly ssh console --app sparkline`
- Status: `fly status --app sparkline`

---

**Time to Resolution**: 5 minutes with sandbox domain
**Production Ready**: 20 minutes with custom domain

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
