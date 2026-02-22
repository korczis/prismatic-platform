# HOTFIX: Dodo Webhook Secret Configuration on Staging

## Issue Summary
**Date**: 2026-01-17
**Git SHA**: 3bbf6afb2
**Severity**: HIGH
**Environment**: STAGING (api.viral.expert / sparkline-staging.fly.dev)

The Dodo webhook secret is incorrectly configured on the staging environment, causing webhook signature validation failures.

## Evidence

### 1. Webhook Secret Configuration Location
**File**: `/sparkline/lib/sparkline/billing/providers/dodo_client.ex`
**Lines**: 441-444
```elixir
webhook_secret =
  config[:webhook_secret] ||
    System.get_env("DODO_WEBHOOK_SECRET") ||
    System.get_env("DODO_WEBHOOK_SIGNING_SECRET")
```

### 2. Webhook Verification Logic
**File**: `/sparkline/lib/sparkline/billing/providers/dodo/webhook_verification.ex`
**Lines**: 269-283
- Processes webhook secret by removing `whsec_` prefix
- Base64 decodes the remaining part
- Uses processed secret for HMAC-SHA256 signature verification

### 3. Environment Variable Used
**Variable Name**: `DODO_WEBHOOK_SECRET`
**Expected Format**: `whsec_[base64_encoded_secret]`
**Length**: 43 characters

### 4. Fly.io Application
**App Name**: `sparkline-staging`
**Fly.toml Confirmation**: Line 6 confirms app name
**Staging URL**: https://sparkline-staging.fly.dev

## Fix Commands

### Step 1: Set Correct Webhook Secret

**Operator Instructions:**
1. Copy the webhook secret provided (starting with `whsec_`, 43 characters)
2. Execute the following command with the actual secret:

```bash
fly secrets set DODO_WEBHOOK_SECRET="[PASTE_WEBHOOK_SECRET_HERE]" --app sparkline-staging
```

**IMPORTANT**: Replace `[PASTE_WEBHOOK_SECRET_HERE]` with the actual webhook secret value.

### Step 2: Verify Deployment
```bash
# Check that the secret was set (will show as REDACTED)
fly secrets list --app sparkline-staging | grep DODO_WEBHOOK_SECRET

# Monitor deployment status
fly status --app sparkline-staging
```

### Step 3: Verify in Logs
```bash
# Watch logs for webhook processing
fly logs --app sparkline-staging | grep -i "dodo.*webhook"
```

## Verification Plan

### A. Test Webhook Signature Validation

Create a test webhook request using the Dodo test environment:

```bash
# Test webhook endpoint health
curl -X GET https://sparkline-staging.fly.dev/webhooks/health

# Send test webhook (Dodo will sign with correct secret)
# This should be done from Dodo's webhook testing interface
# Expected result: 200 OK with successful signature validation
```

### B. Monitor Application Logs

```bash
# Real-time log monitoring
fly logs --app sparkline-staging --region sjc

# Look for these success indicators:
# - "Dodo webhook signature verified successfully"
# - "Processing Dodo webhook event"
# - "Credits added successfully"

# Look for these error indicators (should NOT appear):
# - "DODO_WEBHOOK_SECRET not configured"
# - "Webhook signature verification failed"
# - "invalid_signature"
```

### C. Database Verification

```bash
# Connect to staging database
fly postgres connect --app sparkline-staging-db

# Check recent webhook processing
SELECT * FROM webhook_events
WHERE provider = 'dodo'
ORDER BY inserted_at DESC
LIMIT 5;

# Check credit transactions
SELECT * FROM workspace_credits
WHERE source = 'dodo_webhook'
ORDER BY created_at DESC
LIMIT 5;
```

## Expected vs Actual Behavior

### Before Fix (Current State)
- **HTTP Response**: 401 Unauthorized
- **Error Log**: "Webhook signature verification failed: invalid_signature"
- **Secret Status**: Incorrectly configured or missing
- **Webhook Processing**: Failed

### After Fix (Expected State)
- **HTTP Response**: 200 OK
- **Success Log**: "Dodo webhook signature verified successfully"
- **Secret Status**: Correctly configured (whsec_*** format, 43 chars)
- **Webhook Processing**: Successful, credits added

## Rollback Plan

If issues persist after the fix:

```bash
# Revert to previous secret (if known)
fly secrets set DODO_WEBHOOK_SECRET="[PREVIOUS_VALUE]" --app sparkline-staging

# Or unset if it wasn't configured before
fly secrets unset DODO_WEBHOOK_SECRET --app sparkline-staging
```

## Root Cause Analysis

The webhook secret was either:
1. Never configured during initial staging setup
2. Configured with incorrect value
3. Configured with wrong format (missing whsec_ prefix or not base64 encoded)

## Prevention Measures

1. **Documentation**: Update staging deployment runbook with webhook secret configuration
2. **Health Check**: Add webhook secret validation to health check endpoint
3. **Deployment Checklist**: Include webhook secret verification in deployment checklist
4. **Secret Rotation**: Implement regular webhook secret rotation schedule

## Contact

- **Platform Team**: For Fly.io deployment issues
- **Dodo Support**: For webhook secret regeneration if needed
- **Security Team**: If secret compromise is suspected

## Audit Trail

- **Issue Detected**: 2026-01-17
- **Fix Applied**: [TO BE FILLED BY OPERATOR]
- **Verified By**: [TO BE FILLED BY OPERATOR]
- **Sign-off**: [TO BE FILLED BY OPERATOR]

---

**REDACTION NOTE**: All webhook secret values in this document have been properly redacted. The actual secret should only be handled via secure channels and never committed to version control.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
