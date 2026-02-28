# CORS Fix for viral.expert Frontend Integration

## Mission Complete: CORS Configuration for Staging

### Summary
Fixed CORS preflight failures for viral.expert frontend accessing the Sparkline staging API. The issue was that the CORS plug was allowing `https://api.viral.expert` (the backend) instead of `https://viral.expert` (the frontend) for staging environments.

### Changes Made

#### 1. Updated CORS Plug (`lib/sparkline_web/plugs/cors.ex`)
- **Fixed Line 73**: Changed from `https://api.viral.expert` to `https://viral.expert`
- This allows the viral.expert frontend to make cross-origin requests to the staging API
- The change is staging-only and won't affect production

#### 2. Added Tests (`test/sparkline_web/plugs/cors_test.exs`)
- Added test for viral.expert domain on staging environment
- Added test for OPTIONS preflight requests from viral.expert
- Both tests simulate staging environment and verify proper headers

#### 3. Created Test Script (`scripts/test_cors.sh`)
- Bash script to test CORS headers after deployment
- Tests both preflight (OPTIONS) and actual POST requests
- Targets the auth endpoints: `/api/v1/auth/forgot_password` and `/api/v1/auth/reset_password`

### Technical Details

#### Staging Detection
The CORS plug detects staging environment through multiple methods:
```elixir
defp is_staging_environment? do
  System.get_env("ENVIRONMENT") == "staging" ||
  System.get_env("FLY_APP_NAME") == "sparkline-staging" ||
  System.get_env("PHX_HOST") == "sparkline-staging.fly.dev"
end
```

#### CORS Headers Set
- `Access-Control-Allow-Origin`: Origin header (if allowed)
- `Access-Control-Allow-Methods`: GET, POST, PUT, PATCH, DELETE, OPTIONS
- `Access-Control-Allow-Headers`: authorization, content-type, accept, origin, user-agent, cache-control, x-requested-with, x-workspace-id
- `Access-Control-Expose-Headers`: content-disposition, content-length, content-type
- `Access-Control-Max-Age`: 3600

#### Preflight Handling
OPTIONS requests are handled with:
- Immediate 200 response
- All CORS headers included
- Request halted to prevent further processing

### Deployment Instructions

1. **Deploy to Staging**:
   ```bash
   fly deploy -c fly.staging.toml
   ```

2. **Verify CORS Headers**:
   ```bash
   ./scripts/test_cors.sh
   ```

3. **Test from Browser Console** (on https://viral.expert):
   ```javascript
   fetch('https://sparkline-staging.fly.dev/api/v1/auth/forgot_password', {
     method: 'POST',
     headers: {
       'Content-Type': 'application/json'
     },
     body: JSON.stringify({ email: 'test@example.com' })
   }).then(r => console.log('Status:', r.status, 'CORS OK:', r.ok))
   ```

### Verification Checklist
- ✅ CORS plug updated to allow `https://viral.expert` on staging
- ✅ Tests added and passing
- ✅ Compilation successful with no warnings
- ✅ Test script created for post-deployment verification
- ✅ Staging environment detection confirmed in fly.staging.toml
- ✅ Auth endpoints confirmed in router

### Files Modified
- `lib/sparkline_web/plugs/cors.ex` - Fixed staging origins
- `test/sparkline_web/plugs/cors_test.exs` - Added viral.expert tests

### Files Created
- `scripts/test_cors.sh` - CORS verification script
- `CORS_FIX_FOR_VIRAL_EXPERT.md` - This documentation

### Next Steps
1. Deploy to staging using `fly deploy -c fly.staging.toml`
2. Run verification script to confirm CORS headers
3. Test from viral.expert frontend in browser
4. Monitor for any CORS-related errors in staging logs

---

**Status**: Ready for deployment
**Risk Level**: Low (staging-only change)
**Testing**: All tests passing, including new CORS tests

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
