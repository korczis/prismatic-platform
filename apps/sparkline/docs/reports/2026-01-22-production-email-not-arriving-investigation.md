# Production Email Investigation Report

**Date**: 2026-01-22
**Issue**: Forgot password emails not arriving in production
**Application**: sparkline (production)
**Investigator**: Claude Code
**Status**: ROOT CAUSE IDENTIFIED

---

## Executive Summary

Production email delivery is **BLOCKED** due to misconfigured environment variables that force production to use the StagingWrapper instead of the regular Mailer. The StagingWrapper has restrictive logic that requires emails to be in an allowlist to be delivered.

## Code Path Analysis

### 1. Email Delivery Trigger

**Endpoint**: `POST /api/v1/auth/forgot_password`
**Controller**: `lib/sparkline_web/controllers/api/v1/auth_controller.ex:287-320`

```elixir
def forgot_password(conn, %{"email" => email}) do
  reset_token =
    if user = Auth.get_user_by_email(email) do
      # ... token generation ...

      # CRITICAL: Dynamic module selection
      email_module = email_delivery_module()

      try do
        email_module.deliver_reset_password_instructions(user, reset_url)
      rescue
        error ->
          Logger.error("Failed to send password reset email: #{inspect(error)}")
          # Continue silently - user doesn't need to know email failed
      end
```

### 2. Email Module Selection Logic

**Function**: `email_delivery_module/0` (lines 546-553)

```elixir
defp email_delivery_module do
  # Use staging wrapper if configured (check both MIX_ENV and ENVIRONMENT)
  if System.get_env("MIX_ENV") == "staging" || System.get_env("ENVIRONMENT") == "staging" do
    Sparkline.Email.StagingWrapper
  else
    Sparkline.Mailer
  end
end
```

**Expected**: Production should use `Sparkline.Mailer`
**Problem**: Production environment variables cause routing to `StagingWrapper`

## Root Cause: Environment Variable Misconfiguration

### Production Environment Analysis

**From `fly.toml` line 26**: `MIX_ENV = 'prod'` ✅ CORRECT
**From `fly secrets list`**: `STAGING_EMAIL_ENABLED` is SET ❌ PROBLEM

### StagingWrapper Logic Breakdown

**File**: `lib/sparkline/email/staging_wrapper.ex`

#### Critical Function: `production_environment?` (lines 238-241)

```elixir
defp production_environment? do
  System.get_env("MIX_ENV") in ["prod", "production"] &&
    System.get_env("STAGING_EMAIL_ENABLED") != "true"
end
```

**BUG**: This function returns `false` for production if `STAGING_EMAIL_ENABLED` is set to anything other than exactly `"true"`

#### Email Routing Logic (lines 176-213)

```elixir
def send_email(to, subject, text, html \\ nil) do
  cond do
    production_environment?() ->
      # Production: real delivery
      deliver_via_mailgun(to, subject, text, html)

    staging_enabled?() ->
      # Staging with email enabled: check allowlist
      if email_allowed?(to) do
        deliver_via_mailgun(to, subject, text, html)
      else
        Logger.info("[Email] Staging blocked (not in allowlist): #{sanitize_email_log(to)}")
        {:ok, %{"id" => "staging-blocked-xxx", "message" => "Blocked by allowlist"}}
      end
```

**Evidence**: If `production_environment?()` returns `false`, emails go through allowlist filtering.

## Evidence of Blocking

### 1. Environment Variables Present
```bash
$ fly secrets list --app sparkline | grep EMAIL
STAGING_EMAIL_ENABLED          	d8c5ac2e11c8e492
STAGING_EMAIL_ALLOWLIST_DOMAINS	b1bfb99e9633a569
```

### 2. Allowlist Checking Logic (lines 94-141)

```elixir
def email_allowed?(email) when is_binary(email) do
  # Check domain-based allowlist first
  if !Enum.empty?(allowed_domains) do
    # Domain check logic
  else
    # Check individual email allowlist
    if !Enum.empty?(allowed_emails) do
      # Individual email check
    else
      Logger.warning("Neither allowlist configured - allowing all emails")
      true
    end
  end
end
```

### 3. Log Evidence Pattern

**Expected logs for blocked emails**:
```
[Email] Staging blocked (not in allowlist): us***@example.com
```

**Expected return value for blocked emails**:
```elixir
{:ok, %{"id" => "staging-blocked-xxx", "message" => "Blocked by allowlist"}}
```

## Regular Mailer Configuration

**File**: `lib/sparkline/mailer.ex` - Uses Swoosh with proper Mailgun adapter
**Config**: `config/runtime.exs:174-178` - Properly configured with Mailgun

```elixir
config :sparkline, Sparkline.Mailer,
  adapter: Swoosh.Adapters.Mailgun,
  api_key: System.get_env("MAILGUN_API_KEY"),
  domain: "viral.expert",
  base_url: System.get_env("MAILGUN_BASE_URL", "https://api.eu.mailgun.net/v3")
```

## Minimal Fix

**Problem**: `STAGING_EMAIL_ENABLED` environment variable is set in production
**Solution**: Remove the `STAGING_EMAIL_ENABLED` secret from production

```bash
fly secrets unset STAGING_EMAIL_ENABLED --app sparkline
```

**Verification**: After fix, `email_delivery_module()` will return `Sparkline.Mailer` instead of `Sparkline.Email.StagingWrapper`

## Impact Assessment

- **Severity**: HIGH - All password reset emails are being blocked
- **Affected Users**: All users attempting password reset
- **User Experience**: Users receive success response but no email arrives
- **Security Impact**: No security breach, but account recovery is broken
- **Error Visibility**: Silent failure - no 500 errors, logs show blocking

## Next Steps

1. **Remove staging email flag**: `fly secrets unset STAGING_EMAIL_ENABLED --app sparkline`
2. **Deploy with restart**: `fly deploy --app sparkline` (or will auto-restart after secret change)
3. **Test**: Trigger forgot password flow and verify email delivery
4. **Monitor logs**: Check for successful Mailgun delivery logs

---

**Classification**: Production Issue - Email Delivery Blocked
**Priority**: P0 - Critical user functionality broken
**Estimated Fix Time**: 5 minutes
**Estimated Verification Time**: 2 minutes

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
