# Auth API Schema Alignment Report
**Date**: 2026-01-03
**Status**: ALIGNMENT REQUIRED

## Executive Summary

Reviewed OpenAPI schemas in `lib/sparkline_web/schemas/auth_api.ex` against the frozen contract specification. Found several mismatches that need correction to align with verified Swagger UI behavior.

## Schema Alignment Issues

### 1. ✅ ALIGNED: RefreshResponse
- **Current**: Lines 319-368 correctly define `data` wrapper with all required fields
- **Status**: NO CHANGE NEEDED

### 2. ✅ ALIGNED: RegisterResponse
- **Current**: Lines 897-943 correctly define nested structure with `data.user`, `data.workspace`, `data.tokens`
- **Status**: NO CHANGE NEEDED

### 3. ✅ ALIGNED: LoginResponse
- **Current**: Lines 278-317 correctly define nested structure with `data.user`, `data.tokens`
- **Status**: NO CHANGE NEEDED

### 4. ✅ ALIGNED: LogoutResponse
- **Current**: Lines 945-966 correctly define simple `{message: "..."}` structure
- **Status**: NO CHANGE NEEDED

### 5. ⚠️ ISSUE: ErrorResponse Schema
- **Problem**: Lines 716-782 define `details` field as required (line 753) but contract specifies OPTIONAL
- **Required Change**: Make `details` field nullable/optional in ErrorResponse schema

### 6. ⚠️ ISSUE: Error Code Enum
- **Problem**: Lines 734-744 include codes not in frozen enum (e.g., "not_found", "email_taken", "weak_password", "expired_token")
- **Required Change**: Update enum to match frozen list exactly:
  - invalid_credentials
  - invalid_token
  - unauthorized
  - forbidden
  - account_locked
  - email_not_confirmed
  - validation_error
  - not_implemented

### 7. ⚠️ ISSUE: ResetPasswordRequest Duplicate
- **Problem**: Schema defined twice (lines 166-197 and lines 859-894) with different field requirements
- **First definition**: Requires `token` and `password` only ✅ CORRECT
- **Second definition**: Also requires `password_confirmation` ❌ INCORRECT
- **Required Change**: Remove duplicate definition at lines 859-894

### 8. ⚠️ ISSUE: ForgotPasswordRequest Duplicate
- **Problem**: Schema defined twice (lines 140-164 and lines 835-857)
- **Required Change**: Remove duplicate definition at lines 835-857

### 9. ⚠️ ISSUE: RegisterResponse Duplicate
- **Problem**: Schema defined twice (lines 229-276 and lines 897-943)
- **Required Change**: Remove duplicate definition at lines 897-943

### 10. ⚠️ ISSUE: LogoutResponse Duplicate
- **Problem**: Schema defined twice (lines 370-393 and lines 945-966)
- **Required Change**: Remove duplicate definition at lines 945-966

### 11. ⚠️ ISSUE: AccountLockedResponse Duplicate
- **Problem**: Schema defined twice (lines 784-833 and lines 967-1002) with different structures
- **Required Change**: Keep first definition (follows error response pattern), remove lines 967-1002

### 12. ⚠️ ISSUE: Missing Forgot/Reset Password Response Schemas
- **Problem**: No dedicated response schemas for forgot_password and reset_password endpoints
- **Required Change**: Add ForgotPasswordResponse and ResetPasswordResponse schemas using MessageResponse pattern

## Required Schema Updates

### Priority 1: Remove Duplicates
1. Remove lines 835-857 (duplicate ForgotPasswordRequest)
2. Remove lines 859-894 (duplicate ResetPasswordRequest with wrong fields)
3. Remove lines 897-943 (duplicate RegisterResponse)
4. Remove lines 945-966 (duplicate LogoutResponse)
5. Remove lines 967-1002 (duplicate AccountLockedResponse)

### Priority 2: Fix Error Schema
1. Make `details` field optional in ErrorResponse (line 753)
2. Update error code enum to match frozen list (lines 734-744)

### Priority 3: Add Missing Schemas
1. Add ForgotPasswordResponse schema
2. Add ResetPasswordResponse schema

## Verification Commands

After updates:
```bash
# Compile and check for warnings
mix compile --warnings-as-errors

# Regenerate OpenAPI spec
mix openapi.spec.json --spec SparklineWeb.ApiSpec

# Run contract tests
mix test test/sparkline_web/contract/auth_contract_test.exs

# Validate in Swagger UI
open http://localhost:4000/swaggerui
```

## Implementation Approach

Given the constraints:
1. **Schema First**: Update OpenAPI schemas to match frozen contract
2. **No Runtime Changes**: Do not modify controller implementations
3. **Backward Compatible**: Ensure all existing API consumers continue to work

## Next Steps

1. ✅ Contract documentation created (`docs/api_contract_freeze_v1.md`)
2. ⚠️ Schema alignment required (this report)
3. 🔧 Apply schema fixes listed above
4. ✅ Verify with contract tests
5. ✅ Update OpenAPI JSON spec

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
