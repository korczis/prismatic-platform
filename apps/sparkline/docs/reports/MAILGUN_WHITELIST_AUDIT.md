# Mailgun Whitelist Configuration Audit - Production
Date: January 22, 2026

## Executive Summary

The production Sparkline application currently has a **RESTRICTIVE EMAIL WHITELIST** configured that only allows emails to the `futuretics.com` domain. This needs to be opened up for broader email delivery.

## Current Configuration

### 1. Environment Variables (Production)
```
STAGING_EMAIL_ALLOWLIST_DOMAINS = futuretics.com
```

### 2. Whitelist Implementation

The system uses `Sparkline.Email.StagingWrapper` which implements a domain-based whitelist with the following priority:

1. **Domain Whitelist** (STAGING_EMAIL_ALLOWLIST_DOMAINS) - Currently: `futuretics.com` only
2. **Individual Email Allowlist** (STAGING_EMAIL_ALLOWLIST) - Not configured
3. **Fallback** - If neither configured, all emails allowed (with warning)

### 3. Current Behavior

- ✅ Emails to `*@futuretics.com` - **DELIVERED**
- ❌ Emails to any other domain - **BLOCKED**
- 📝 All blocked emails are logged but return success to prevent 500 errors

### 4. Technical Details

The wrapper checks emails in this order:
```elixir
1. Check if domain is in STAGING_EMAIL_ALLOWLIST_DOMAINS
2. If not, check if specific email is in STAGING_EMAIL_ALLOWLIST
3. If neither match, email is blocked
```

## Recommendation: Open the Whitelist

To allow all emails to be delivered in production, you have three options:

### Option 1: Remove Domain Restrictions (RECOMMENDED)
```bash
# Remove the domain whitelist entirely
fly secrets unset STAGING_EMAIL_ALLOWLIST_DOMAINS --app sparkline

# This will allow all emails through
```

### Option 2: Add Multiple Domains
```bash
# Add common email domains to the whitelist
fly secrets set STAGING_EMAIL_ALLOWLIST_DOMAINS="futuretics.com,gmail.com,outlook.com,yahoo.com,hotmail.com,protonmail.com,icloud.com" --app sparkline
```

### Option 3: Disable Staging Wrapper (if configured)
```bash
# Check if STAGING_EMAIL_ENABLED is set
fly secrets list --app sparkline | grep STAGING_EMAIL_ENABLED

# If it exists and is "true", disable it
fly secrets set STAGING_EMAIL_ENABLED=false --app sparkline
```

## Implementation Steps

1. **Backup Current Configuration**
   ```bash
   fly secrets list --app sparkline > secrets_backup.txt
   ```

2. **Remove Whitelist Restriction**
   ```bash
   fly secrets unset STAGING_EMAIL_ALLOWLIST_DOMAINS --app sparkline
   ```

3. **Deploy Changes**
   The change will take effect immediately after the app restarts

4. **Test Email Delivery**
   - Send test email to non-futuretics.com address
   - Verify delivery in Mailgun dashboard
   - Check application logs for confirmation

## Monitoring After Change

After removing the whitelist, monitor:

1. **Mailgun Dashboard**: https://app.mailgun.com/
   - Check sending statistics
   - Monitor bounce rates
   - Review delivered/failed emails

2. **Application Logs**:
   ```bash
   fly logs --app sparkline | grep "[Email]"
   ```

3. **Email Delivery Test**:
   - Test password reset to various domains
   - Test purchase confirmations
   - Verify all transactional emails work

## Risk Assessment

- **Low Risk**: The StagingWrapper has comprehensive error handling that prevents 500 errors
- **No Code Changes Needed**: Configuration is entirely environment-variable based
- **Reversible**: Can re-add domain restrictions at any time if needed
- **Logging**: All email attempts are logged for audit trail

## Current Mailgun Configuration

- **Domain**: viral.expert
- **Region**: EU (api.eu.mailgun.net)
- **API Key**: Configured and working
- **From Address**: hello@viral.expert / noreply@viral.expert

## Conclusion

The current configuration restricts email delivery to only `futuretics.com` domain. To enable full production email delivery, remove the `STAGING_EMAIL_ALLOWLIST_DOMAINS` environment variable. This will allow all legitimate users to receive transactional emails from the Viral Expert platform.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
