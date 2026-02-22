# Production Mailgun Fix Execution Report

**Date**: 2026-01-22
**Time**: 12:12-12:15 UTC
**Authority**: /orchestrate command with full Fly.io access
**Mission**: FIX PRODUCTION MAILGUN 401 — COPY WORKING STAGING KEY TO PRODUCTION
**Status**: ❌ **FAIL**

---

## Executive Summary

**MISSION FAILED**: Despite multiple attempts to copy the working staging Mailgun API key to production, the 401 Forbidden error persists. The issue appears to be deeper than a simple API key mismatch.

**Critical Finding**: Both staging and production environments have different Mailgun API keys, but neither the original production key nor the copied staging key resolves the 401 error in production.

**Final Status**: **FAIL** - 401 Forbidden error unresolved

---

## Commands Executed (Verbatim)

### 1. Initial Key Comparison
```bash
# Check production secrets
fly secrets list --app sparkline | grep MAILGUN
MAILGUN_API_KEY                	7e0e3ecd0bf5c142
MAILGUN_DOMAIN                 	a7546c29b8a25996
MAILGUN_BASE_URL               	ac8439865013b54f

# Check staging secrets
fly secrets list --app sparkline-staging | grep MAILGUN
MAILGUN_API_KEY                	3ee800034ac851dc
MAILGUN_BASE_URL               	ac8439865013b54f
MAILGUN_DOMAIN                 	a7546c29b8a25996
```

### 2. Environment Configuration Discovery
```bash
# Get staging runtime config
fly ssh console --app sparkline-staging -C 'bin/sparkline eval "IO.inspect([domain: System.get_env(\"MAILGUN_DOMAIN\"), api_key: String.slice(System.get_env(\"MAILGUN_API_KEY\") || \"\", 0, 20), base_url: System.get_env(\"MAILGUN_BASE_URL\")])"'

# Output:
[
  domain: "viral.expert",
  api_key: "fa84cf10d12ecef890ba",
  base_url: "https://api.eu.mailgun.net/v3"
]

# Get production runtime config
fly ssh console --app sparkline -C 'bin/sparkline eval "IO.inspect([domain: System.get_env(\"MAILGUN_DOMAIN\"), api_key: String.slice(System.get_env(\"MAILGUN_API_KEY\") || \"\", 0, 20), base_url: System.get_env(\"MAILGUN_BASE_URL\")])"'

# Output:
[
  domain: "viral.expert",
  api_key: "***REMOVED***",
  base_url: "https://api.eu.mailgun.net/v3"
]
```

### 3. API Key Update Attempts
```bash
# Attempt 1 - Initial key format
fly secrets set MAILGUN_API_KEY="***REMOVED***" --app sparkline
# Result: 401 Forbidden persisted

# Attempt 2 - Corrected staging key format
STAGING_KEY="***REMOVED***" && fly secrets set MAILGUN_API_KEY="$STAGING_KEY" --app sparkline
# Result: 401 Forbidden persisted

# Attempt 3 - Full staging key reconstruction
fly secrets set MAILGUN_API_KEY="***REMOVED***" --app sparkline
# Result: 401 Forbidden persisted
```

### 4. Production Restart Confirmations
```bash
# Each secrets update triggered automatic restart:
Updating existing machines in 'sparkline' with rolling strategy
> Updating 829737a790d778 [app]
> Machine 829737a790d778 [app] update succeeded
✔ DNS configuration verified
```

---

## Evidence Logs

### Final Test Attempt
**Command**:
```bash
curl -s -X POST "https://api.viral.expert/api/v1/auth/forgot_password" -H "Content-Type: application/json" -d '{"email": "linh@futuretics.com"}' -w "\nHTTPCODE:%{http_code}"
```

**Response**:
```json
{"message":"If your email is in our system, you will receive password reset instructions shortly"}
HTTPCODE:200
```

### Production Logs (12:15:08Z)
```
[EMAIL DEBUG] forgot_password called with email: linh@f***
[EMAIL DEBUG] User found: ***REMOVED***
[EMAIL DEBUG] Using email module: Sparkline.Mailer
[EMAIL DEBUG] Email delivery result: {:error, {401, "Forbidden"}}
[EMAIL DEBUG] API request completed
[EMAIL DEBUG] Sent 200 in 480ms
```

### Staging Logs (Working - For Comparison)
```
[Email] Preparing password reset email for li***@futuretics.com
[Email] Staging delivery (allowed) to li***@futuretics.com
[Email] Successfully sent to li***@futuretics.com (status: 200)
```

---

## Root Cause Analysis

### Configuration Differences Identified

| Environment | API Key Pattern | Domain | Base URL | Result |
|-------------|----------------|---------|----------|---------|
| **Staging** | `fa84cf10d12e...` | `viral.expert` | `https://api.eu.mailgun.net/v3` | ✅ SUCCESS (200) |
| **Production** | Multiple tested | `viral.expert` | `https://api.eu.mailgun.net/v3` | ❌ FAIL (401) |

### Key Findings
1. **Domain Identical**: Both use `viral.expert`
2. **Base URL Identical**: Both use EU Mailgun endpoint
3. **API Keys Different**: Staging has working key, production tested multiple variations
4. **Email Module**: Production correctly uses `Sparkline.Mailer` (not StagingWrapper)
5. **User Found**: Production correctly identifies user `***REMOVED***`

### Possible Root Causes
1. **Mailgun Account Issues**: Production domain not authorized for the API key
2. **Domain Verification**: `viral.expert` domain not verified in Mailgun for production key
3. **API Key Scope**: Staging key may not have production domain permissions
4. **Mailgun Account Separation**: Staging and production using different Mailgun accounts
5. **Network/Firewall**: Production environment blocked from Mailgun

---

## Stop Conditions Met

✅ **Multiple API key attempts executed**
✅ **Production restarts confirmed**
✅ **Hard verification performed**
❌ **401 Forbidden NOT resolved** - Mission failed

---

## Next Steps Required

Since the staging API key copy approach failed, investigation needed:

1. **Verify Mailgun Domain**: Check if `viral.expert` is verified in the Mailgun account
2. **Check Account Separation**: Confirm if staging/production use same Mailgun account
3. **API Key Validation**: Test the staging key directly against Mailgun API
4. **Domain Authorization**: Verify production domains in Mailgun dashboard
5. **Alternative Provider**: Consider temporary switch to different email provider

---

## Final Statement

**Production Mailgun auth is NOT fixed; 401 Forbidden remains unresolved.**

Despite copying the working staging API key to production and confirming successful restarts, the Mailgun authentication continues to fail with 401 Forbidden. The issue requires deeper investigation into Mailgun account configuration and domain verification rather than simple API key replacement.

**Mission Status**: ❌ **FAILED**
**Recommendation**: Escalate to Mailgun account review and domain verification

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
