# Email URL Branding Fix - Deployment Guide

## Problem Fixed
Email confirmation links were showing internal infrastructure domain (`sparkline-staging.fly.dev`) instead of the branded domain (`api.viral.expert`), exposing implementation details to users.

## Changes Made

### 1. Updated Email URL Generation
- **File**: `lib/sparkline_web/controllers/api/v1/auth_controller.ex`
- **Function**: Added `get_public_api_url/0` to centralize URL generation
- **Behavior**:
  - Staging: Returns `https://api.viral.expert`
  - Production: Returns `https://api.viral.expert`
  - Development: Returns `http://localhost:4002`
  - Can be overridden with `PUBLIC_API_URL` environment variable

### 2. Updated Email Functions
- `request_confirmation/2` - Now uses `get_public_api_url()`
- `send_confirmation_email_safe/2` - Now uses `get_public_api_url()`

## Environment Variables

### Optional Override
```bash
# Override the default URL if needed
export PUBLIC_API_URL="https://custom.domain.com"
```

### Required for Staging
```bash
# Ensure staging environment is properly detected
export ENVIRONMENT="staging"
```

## Deployment Steps

### 1. Deploy to Staging
```bash
# Deploy the updated code
fly deploy --app sparkline-staging

# Verify environment variables
fly ssh console -a sparkline-staging
> System.get_env("ENVIRONMENT")
# Should return "staging"
```

### 2. Test Confirmation Email
```bash
# Register a test user
curl -X POST https://api.viral.expert/api/v1/auth/register \
  -H "Content-Type: application/json" \
  -d '{"email":"test@futuretics.com","password":"Test123!@#"}'

# Check email for confirmation link
# Should show: https://api.viral.expert/api/v1/auth/confirm?token=...
```

### 3. Test Password Reset Email
```bash
# Request password reset
curl -X POST https://api.viral.expert/api/v1/auth/forgot_password \
  -H "Content-Type: application/json" \
  -d '{"email":"test@futuretics.com"}'

# Check email for reset link (frontend URL)
# Should show: https://sparkline-five.lovable.app/auth/reset-password?token=...
```

### 4. Deploy to Production
```bash
# After staging verification
fly deploy --app sparkline

# Production will also use api.viral.expert
```

## Verification

### Check Email URLs Programmatically
```elixir
# SSH into the app
fly ssh console -a sparkline-staging

# In IEx console
SparklineWeb.Api.V1.AuthController.get_public_api_url()
# Should return: "https://api.viral.expert"

# Test email generation
user = Sparkline.Auth.get_user_by_email("test@example.com")
base_url = SparklineWeb.Api.V1.AuthController.get_public_api_url()
confirmation_url = "#{base_url}/api/v1/auth/confirm?token=test123"
IO.puts(confirmation_url)
# Should print: https://api.viral.expert/api/v1/auth/confirm?token=test123
```

## Benefits
1. **Brand Consistency**: Users see `api.viral.expert` in all emails
2. **Security**: Internal infrastructure details hidden
3. **Professional Appearance**: Consistent with marketing materials
4. **Flexible Configuration**: Can be overridden via environment variable

## Rollback Plan
If issues occur, revert the changes in `auth_controller.ex`:
```bash
git revert HEAD
fly deploy --app sparkline-staging
```

## Notes
- Password reset emails correctly use the frontend URL (`FRONTEND_URL`)
- Confirmation emails now use the API URL (`get_public_api_url()`)
- Both staging and production use `api.viral.expert` for consistency
- Local development continues to use `localhost:4002`

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
