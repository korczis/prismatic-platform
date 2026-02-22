# CORS Configuration Fix for Lovable Integration

## Date: 2026-01-08

## Problem Statement
Browser calls to `/api/v1/workspaces/:id/api_keys` from Lovable frontend were failing with "Failed to fetch" error due to blocked OPTIONS preflight requests. The JWT authentication pipeline was trying to authenticate OPTIONS requests, which don't carry authentication headers.

## Root Cause Analysis
1. **CORS plug was correctly configured** in the endpoint and handling OPTIONS requests
2. **JWT authentication pipeline was NOT CORS-aware** - attempting to authenticate OPTIONS preflight requests
3. **Missing header support** - `x-workspace-id` header wasn't included in allowed headers
4. **Unnecessary credentials flag** - `Access-Control-Allow-Credentials` was being sent when not needed

## Solution Implemented

### 1. Created CORS-Aware Authentication Wrappers

#### `JwtAuthWithCORS` plug
- Location: `lib/sparkline_web/plugs/jwt_auth_with_cors.ex`
- Purpose: Skip JWT authentication for OPTIONS requests
- Allows preflight requests to pass through without authentication

#### `LoadWorkspaceWithCORS` plug
- Location: `lib/sparkline_web/plugs/load_workspace_with_cors.ex`
- Purpose: Skip workspace loading for OPTIONS requests
- Prevents unnecessary database queries for preflight

### 2. Updated Router Pipelines
```elixir
# Before
pipeline :jwt_auth do
  plug SparklineWeb.Plugs.JwtAuth
end

# After
pipeline :jwt_auth do
  plug SparklineWeb.Plugs.JwtAuthWithCORS
end
```

### 3. Enhanced CORS Headers
- Added `x-workspace-id` to allowed headers
- Removed `Access-Control-Allow-Credentials` header (not needed for JWT-only auth)
- Maintains support for all Lovable domains:
  - `*.lovable.dev`
  - `*.lovable.app`
  - `*.lovableproject.com`

### 4. Comprehensive Test Coverage
- Created `test/sparkline_web/plugs/cors_lovable_integration_test.exs`
- Tests verify:
  - OPTIONS requests succeed without authentication
  - All Lovable domains are supported
  - CORS headers present even on error responses
  - No credentials flag for security

## Files Modified
1. `lib/sparkline_web/plugs/jwt_auth_with_cors.ex` (NEW)
2. `lib/sparkline_web/plugs/load_workspace_with_cors.ex` (NEW)
3. `lib/sparkline_web/router.ex` (UPDATED pipelines)
4. `lib/sparkline_web/plugs/cors.ex` (UPDATED headers)
5. `test/sparkline_web/plugs/cors_test.exs` (UPDATED tests)
6. `test/sparkline_web/plugs/cors_lovable_integration_test.exs` (NEW)

## Testing
### Unit Tests
```bash
mix test test/sparkline_web/plugs/cors_test.exs
mix test test/sparkline_web/plugs/cors_lovable_integration_test.exs
# Result: 16 tests, 0 failures
```

### Manual Testing
```bash
./test_cors_lovable.sh
```

## Security Considerations
1. **No credentials flag** - Removed `Access-Control-Allow-Credentials` as we use JWT-only auth
2. **Domain validation** - Only allows specific Lovable domains
3. **Method restrictions** - Only allows specific HTTP methods
4. **Header restrictions** - Only allows necessary headers

## Deployment Notes
1. No configuration changes required
2. No database migrations needed
3. Backward compatible with existing API clients
4. Ready for immediate deployment

## Verification Steps for Production
1. Deploy the code changes
2. Test from Lovable frontend:
   ```javascript
   // Should succeed without CORS errors
   fetch('https://sparkline.fly.dev/api/v1/workspaces/123/api_keys', {
     method: 'POST',
     headers: {
       'Authorization': 'Bearer <token>',
       'Content-Type': 'application/json',
       'X-Workspace-Id': 'workspace-id'
     },
     body: JSON.stringify({ name: 'Test Key' })
   })
   ```
3. Monitor error logs for any CORS-related issues

## Key Takeaways
- OPTIONS preflight requests must bypass authentication
- CORS configuration must be consistent across all layers (endpoint, router, pipelines)
- Security-sensitive headers like credentials should only be included when necessary
- Comprehensive test coverage prevents regression

## Status: READY FOR DEPLOYMENT ✅

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
