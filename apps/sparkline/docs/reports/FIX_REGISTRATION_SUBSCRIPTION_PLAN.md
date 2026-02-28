# Registration Subscription Plan Validation Fix

## Problem
The registration endpoint at https://sparkline.fly.dev/api/v1/auth/register was returning:
```json
{
  "error": {
    "code": "validation_error",
    "message": "Validation failed",
    "details": {
      "subscription_plan": ["is invalid"]
    }
  }
}
```

## Root Cause
1. **Workspace Validation Issue**: The `Workspace.changeset/2` was validating `subscription_plan` with only ["basic", "standard"] as allowed values
2. **Auth Controller Mismatch**: The auth controller was creating workspaces with `subscription_plan: "free"`
3. **Schema Inconsistency**: OpenAPI schemas showed "free", "pro", "team", "enterprise" but workspace validation didn't include these

## Changes Made

### 1. Fixed Workspace Validation (`lib/sparkline/workspace/workspace.ex`)
```elixir
# Before:
|> validate_inclusion(:subscription_plan, ["basic", "standard"])

# After:
|> validate_inclusion(:subscription_plan, ["free", "basic", "standard", "pro", "team", "enterprise"])
```

### 2. Updated Default Plan
```elixir
# Before:
field :subscription_plan, :string, default: "basic"

# After:
field :subscription_plan, :string, default: "free"
```

### 3. Added Flat Format Support (`lib/sparkline_web/controllers/api/v1/auth_controller.ex`)
Added a second clause to handle flat format params for better frontend compatibility:
```elixir
# Now supports both:
# Nested: {"user": {"email": "...", "password": "..."}}
# Flat: {"email": "...", "password": "..."}
```

## Testing Results

### Local Testing ✅
- Nested format: **WORKING** - Returns 201 with user + workspace + tokens
- Flat format: **WORKING** - Returns 201 (after server restart with new code)
- Invalid registration: **WORKING** - Returns proper validation errors

### Production Testing ❌
- Still showing old validation error
- Needs deployment to apply fixes

## Deployment Steps

1. **Commit changes**:
```bash
git add -A
git commit -m "fix(auth): Fix subscription_plan validation error in registration

- Expand allowed subscription_plan values to include 'free', 'pro', 'team', 'enterprise'
- Change default subscription_plan from 'basic' to 'free'
- Add support for flat params format (Lovable compatibility)

Fixes registration endpoint validation error that blocked Lovable frontend integration."
```

2. **Deploy to production**:
```bash
fly deploy --app sparkline
```

3. **Verify fix**:
```bash
./test_registration_production.sh
```

## Expected Outcome
After deployment, registration should work with:
```json
{
  "user": {
    "email": "test@example.com",
    "password": "SecurePass123!"
  }
}
```

And return:
```json
{
  "data": {
    "user": { ... },
    "workspace": {
      "subscription_plan": "free",
      ...
    },
    "tokens": { ... }
  }
}
```

## Files Modified
1. `/lib/sparkline/workspace/workspace.ex` - Fixed validation and default
2. `/lib/sparkline_web/controllers/api/v1/auth_controller.ex` - Added flat format support

## Impact
- **High Priority**: This was blocking Lovable frontend integration
- **Breaking Change**: No - Backward compatible
- **Security**: No security implications

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
