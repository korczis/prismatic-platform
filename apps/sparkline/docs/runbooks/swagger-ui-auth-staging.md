# Swagger UI Authentication on Staging - Runbook

## Problem Statement
Users accessing Swagger UI on staging (api.viral.expert) receive "missing_api_key" errors when trying to test API endpoints because:
1. API endpoints require authentication via API keys
2. No simple way to obtain API keys through Swagger UI
3. Staging doesn't have dev bypass enabled (runs with MIX_ENV=prod)

## Root Cause
The authentication chain requires:
1. User registration → 2. JWT token → 3. API key provisioning → 4. API usage

This multi-step process is not intuitive or documented in Swagger UI.

## Solution Implementation

### 1. Staging Test Mode
Created two new plugs that provide test authentication in staging:
- `SparklineWeb.Plugs.StagingTestAuth` - Accepts a test API key for staging
- `SparklineWeb.Plugs.SwaggerAuthInjector` - Displays test key instructions in Swagger UI

### 2. Environment Configuration
Updated `fly.staging.toml` with test mode environment variables:
```toml
STAGING_TEST_AUTH = 'true'
STAGING_TEST_API_KEY = '***REMOVED***'
SWAGGER_TEST_MODE = 'true'
SWAGGER_TEST_API_KEY = 'sk_test_staging_swagger'
```

### 3. Quick Setup Script
Created `/scripts/setup_staging_api_key.sh` that automates:
- User registration
- JWT token acquisition
- API key provisioning
- Testing the API key

## Deployment Instructions

### Step 1: Deploy to Staging
```bash
# Deploy with updated configuration
fly deploy -c fly.staging.toml -a sparkline-staging

# Set the test mode secrets (if not in fly.staging.toml)
fly secrets set STAGING_TEST_AUTH=true -a sparkline-staging
fly secrets set STAGING_TEST_API_KEY=***REMOVED*** -a sparkline-staging
```

### Step 2: Verify Test Mode
```bash
# Check if test mode is active
curl -I https://api.viral.expert/api/swaggerui | grep x-swagger-test

# Should see headers like:
# x-swagger-test-mode: true
# x-swagger-test-api-key: ***REMOVED***
```

### Step 3: Test in Swagger UI
1. Navigate to https://api.viral.expert/api/swaggerui
2. Click "Authorize" button
3. In "ApiKeyBearerAuth" field, enter: `***REMOVED***`
4. Click "Authorize"
5. Test the /analyze endpoint

## Alternative: Manual API Key Setup

If test mode is not enabled, use the setup script:
```bash
./scripts/setup_staging_api_key.sh
```

Or manually:
```bash
# 1. Register user
curl -X POST https://api.viral.expert/api/v1/auth/register \
  -H "Content-Type: application/json" \
  -d '{"email": "test@example.com", "password": "password123"}'

# 2. Login to get JWT
curl -X POST https://api.viral.expert/api/v1/auth/login \
  -H "Content-Type: application/json" \
  -d '{"email": "test@example.com", "password": "password123"}'

# 3. Use JWT to provision API key
curl -X POST https://api.viral.expert/api/v1/sparkline_api_key \
  -H "Authorization: Bearer <JWT_TOKEN>" \
  -H "Content-Type: application/json" \
  -d '{}'

# 4. Use API key in Swagger or curl
curl -X POST https://api.viral.expert/api/v1/analyze \
  -H "Authorization: Bearer <API_KEY>" \
  -H "Content-Type: application/json" \
  -d '{"content": "Test content"}'
```

## Security Considerations

### Test Mode Security
- **ONLY** active in staging environment
- Requires explicit `STAGING_TEST_AUTH=true` environment variable
- Test API key is rate-limited and monitored
- All test auth usage is logged for audit
- Automatically disabled in production (config/runtime.exs ensures this)

### Production Safety
- Test mode plugs check for staging environment
- Production config explicitly sets `dev_api_bypass: false`
- Test keys won't work in production even if accidentally deployed

## Monitoring

### Check Test Mode Usage
```bash
# View logs for test auth usage
fly logs -a sparkline-staging | grep "Staging Test Auth"

# Check for test mode headers
curl -I https://api.viral.expert/api/v1/analyze \
  -H "Authorization: Bearer ***REMOVED***" | grep x-staging-test-auth
```

## Rollback Instructions

To disable test mode:
```bash
# Remove test mode environment variables
fly secrets unset STAGING_TEST_AUTH STAGING_TEST_API_KEY -a sparkline-staging

# Or set to false
fly secrets set STAGING_TEST_AUTH=false -a sparkline-staging
```

## Verification Tests

### Test 1: Swagger UI Access
```bash
# Should work with test key
curl -X POST https://api.viral.expert/api/v1/analyze \
  -H "Authorization: Bearer ***REMOVED***" \
  -H "Content-Type: application/json" \
  -d '{"content": "Test content"}' \
  | jq .
```

### Test 2: Real API Key
```bash
# Should still work with real API keys
curl -X POST https://api.viral.expert/api/v1/analyze \
  -H "Authorization: Bearer ***REMOVED***" \
  -H "Content-Type: application/json" \
  -d '{"content": "Test content"}' \
  | jq .
```

### Test 3: Invalid Key
```bash
# Should fail with invalid key
curl -X POST https://api.viral.expert/api/v1/analyze \
  -H "Authorization: Bearer ***REMOVED***" \
  -H "Content-Type: application/json" \
  -d '{"content": "Test content"}' \
  | jq .

# Expected: {"error": {"code": "invalid_api_key", "message": "Invalid API key"}}
```

## Troubleshooting

### Issue: Test key not working
1. Check environment variables are set: `fly ssh console -a sparkline-staging` then `echo $STAGING_TEST_AUTH`
2. Check logs: `fly logs -a sparkline-staging | grep -E "StagingTestAuth|ApiAuth"`
3. Verify staging detection: Check if `ENVIRONMENT=staging` or `FLY_APP_NAME=sparkline-staging`

### Issue: Swagger UI not showing test instructions
1. Check `SWAGGER_TEST_MODE` is set to `true`
2. Verify SwaggerAuthInjector plug is loaded
3. Check response headers: `curl -I https://api.viral.expert/api/swaggerui`

### Issue: Real API keys stopped working
1. Test mode should NOT interfere with real keys
2. Check ApiAuth plug is still in pipeline after StagingTestAuth
3. Review logs for authentication errors

## Contact

For issues with staging authentication:
- Check deployment logs: `fly logs -a sparkline-staging`
- Review this runbook
- Check environment configuration: `fly secrets list -a sparkline-staging`

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
