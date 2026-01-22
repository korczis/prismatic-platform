# Sparkline Staging Environment

## Overview

The staging environment provides a production-like testing environment with additional debugging capabilities and test utilities.

**URL**: https://api-staging.sparkline.com
**Web App**: https://app-staging.sparkline.com

## Environment Detection

**Location**: `config/runtime.exs`

```elixir
# Environment is determined by MIX_ENV or SPARKLINE_ENV
config :sparkline, :environment,
  System.get_env("SPARKLINE_ENV", System.get_env("MIX_ENV", "dev"))
```

## Staging-Specific Features

### Test Token Minting

**Location**: `lib/sparkline_web/controllers/api/v1/staging_mint_controller.ex`
**Route**: Line 313 in router.ex

Generate test JWT tokens without authentication:

```bash
# Generate test JWT for a user
curl "https://api-staging.sparkline.com/api/v1/staging/mint_token?user_id=test_user"

# Response
{
  "access_token": "eyJ...",
  "refresh_token": "refresh_...",
  "expires_in": 86400,
  "user": {
    "id": "test_user",
    "email": "test@example.com"
  }
}
```

### Test Authentication

**Location**: `lib/sparkline_web/plugs/staging_test_auth.ex`
**Pipeline**: Line 118 in router.ex

Special headers for test authentication in staging:

```bash
# Use test API key
curl https://api-staging.sparkline.com/api/v1/analyze \
  -H "X-Test-API-Key: ***REMOVED***" \
  -H "X-Test-Workspace: workspace_456"
```

### Development Endpoints

**Location**: Lines 443-452 in router.ex

Additional endpoints available in staging:

```bash
# Get confirmation token for testing
GET /api/v1/dev/confirmation_token?email=user@example.com

# Get password reset token
GET /api/v1/dev/reset_token?email=user@example.com

# Generate test JWT
GET /api/v1/dev/jwt_token?user_id=test_123
```

### Billing Sandbox

**Location**: Lines 455-463 in router.ex

Test payment flows without real transactions:

```bash
# Get test card numbers
curl https://api-staging.sparkline.com/api/v1/dev/billing/test_cards

# Simulate successful payment
curl -X POST https://api-staging.sparkline.com/api/v1/dev/billing/simulate_payment \
  -H "Content-Type: application/json" \
  -d '{
    "amount": 1000,
    "card": "4242424242424242"
  }'

# Generate test invoice
curl -X POST https://api-staging.sparkline.com/api/v1/dev/billing/generate_invoice \
  -H "Content-Type: application/json" \
  -d '{
    "workspace_id": "test_workspace",
    "amount": 5000,
    "items": [
      {"description": "Growth Package", "credits": 500}
    ]
  }'

# Reset subscription state
curl -X POST https://api-staging.sparkline.com/api/v1/dev/billing/reset_subscription \
  -H "Content-Type: application/json" \
  -d '{"workspace_id": "test_workspace"}'
```

### Credit Granting

**Location**: Lines 469-473 in router.ex

Grant test credits (staging only):

```bash
curl -X POST https://api-staging.sparkline.com/api/v1/dev/credits/grant \
  -H "Authorization: Bearer YOUR_JWT_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{
    "amount": 1000,
    "reason": "Testing large analysis batch"
  }'
```

### Dodo Test Configuration

**Location**: Line 179 in router.ex

Test Dodo webhook configuration:

```bash
curl https://api-staging.sparkline.com/webhooks/test-dodo-config
```

## Deployment Configuration

### Environment Variables

```bash
# Staging-specific
SPARKLINE_ENV=staging
PHX_HOST=api-staging.sparkline.com
PHX_SERVER=true
PORT=4000

# Database (staging)
DATABASE_URL=postgresql://sparkline_staging:password@db-staging.sparkline.com/sparkline_staging
POOL_SIZE=10

# Feature flags (more permissive in staging)
FF_VISION_ENABLED=true
FF_VISION_ROLLOUT=100
FF_PREFLIGHT_ENABLED=true
FF_ANTHROPIC_ENABLED=true

# Test mode flags
ENABLE_TEST_ENDPOINTS=true
ENABLE_DEV_CONSOLE=true
STAGING_TEST_AUTH_ENABLED=true

# Logging (verbose in staging)
LOG_LEVEL=debug
ENABLE_REQUEST_LOGGING=true
ENABLE_SQL_LOGGING=true

# External services (test mode)
DODO_API_URL=https://api-sandbox.dodo.ac
DODO_API_KEY=dodo_test_xxx
ANTHROPIC_API_KEY=test_anthropic_key
OPENAI_API_KEY=test_openai_key

# CORS (allow localhost for testing)
CORS_ALLOWED_ORIGINS=https://app-staging.sparkline.com,http://localhost:3000,http://localhost:3001

# Rate limiting (relaxed for testing)
RATE_LIMIT_API_KEY_HOURLY=10000
RATE_LIMIT_JWT_PER_MINUTE=1000
```

### Database Setup

Staging uses a separate database with test data:

```bash
# Create staging database
createdb sparkline_staging

# Run migrations
MIX_ENV=staging mix ecto.migrate

# Seed with test data
MIX_ENV=staging mix run priv/repo/seeds_staging.exs
```

### Test Data Seeds

**Location**: `priv/repo/seeds_staging.exs`

Creates test entities:
- Test users with various credit balances
- Test workspaces with different plans
- Sample analyses for testing
- Test API keys with various permissions

## Deployment Process

### Using Fly.io

**Configuration**: `fly.staging.toml`

```toml
app = "sparkline-staging"
primary_region = "iad"

[env]
  PHX_HOST = "api-staging.sparkline.com"
  SPARKLINE_ENV = "staging"

[http_service]
  internal_port = 4000
  force_https = true
  auto_stop_machines = true
  auto_start_machines = true
  min_machines_running = 1

[deploy]
  release_command = "mix ecto.migrate"
```

Deploy command:
```bash
fly deploy --config fly.staging.toml
```

### Health Checks

Staging has additional health check endpoints:

```bash
# Basic health
curl https://api-staging.sparkline.com/health

# Detailed health with dependencies
curl https://api-staging.sparkline.com/health/ready

# Metrics (Prometheus format)
curl https://api-staging.sparkline.com/health/metrics
```

## Monitoring and Debugging

### Enhanced Logging

Staging enables verbose logging:

```elixir
# config/runtime.exs for staging
if config_env() == :staging do
  config :logger, :console,
    level: :debug,
    format: "$time $metadata[$level] $message\n",
    metadata: [:request_id, :user_id, :workspace_id]
end
```

### Request Tracing

All requests include trace headers:

```
X-Request-Id: unique-request-id
X-Trace-Id: distributed-trace-id
X-Debug-Mode: true (if enabled)
```

### Error Details

Staging returns detailed error information:

```json
{
  "error": {
    "code": "validation_error",
    "message": "Validation failed",
    "details": {
      "field": "image",
      "reason": "File size exceeds limit"
    },
    "debug": {
      "stack_trace": [...],
      "request_id": "req_123",
      "timestamp": "2024-01-21T10:30:45Z"
    }
  }
}
```

### Swagger UI

Enhanced Swagger UI with test utilities:

**URL**: https://api-staging.sparkline.com/api/swaggerui

Features:
- Pre-populated test credentials
- "Try it out" enabled for all endpoints
- Test data generators
- Response mocking options

## Testing Workflows

### End-to-End Testing

1. **Create test user**:
```bash
curl -X POST https://api-staging.sparkline.com/api/v1/auth/register \
  -H "Content-Type: application/json" \
  -d '{
    "email": "test@example.com",
    "password": "TestPass123!"
  }'
```

2. **Get test token**:
```bash
curl "https://api-staging.sparkline.com/api/v1/staging/mint_token?user_id=test@example.com"
```

3. **Grant test credits**:
```bash
curl -X POST https://api-staging.sparkline.com/api/v1/dev/credits/grant \
  -H "Authorization: Bearer TOKEN" \
  -d '{"amount": 100}'
```

4. **Perform analysis**:
```bash
curl -X POST https://api-staging.sparkline.com/api/v1/analyze_jwt \
  -H "Authorization: Bearer TOKEN" \
  -d '{"image": "base64_data"}'
```

### Load Testing

Staging allows higher rate limits for load testing:

```bash
# Using Apache Bench
ab -n 1000 -c 10 \
  -H "Authorization: Bearer TOKEN" \
  https://api-staging.sparkline.com/api/v1/analyze_jwt

# Using k6
k6 run --vus 50 --duration 30s staging_load_test.js
```

## Data Management

### Database Resets

Reset staging database to clean state:

```bash
# Remote command via Fly.io
fly ssh console --app sparkline-staging
/app/bin/sparkline eval "Sparkline.Release.reset_staging_db()"
```

### Data Retention

- Analysis data: Retained for 30 days
- User data: Retained for 90 days
- Logs: Retained for 14 days
- Metrics: Retained for 7 days

## Security Considerations

### Access Control

Staging environment requires VPN access for:
- Database connections
- Admin panels
- Deployment operations

### Secrets Management

Staging uses separate secrets from production:
- Different API keys for external services
- Test webhook secrets
- Separate JWT signing keys

### Data Isolation

- No production data in staging
- Separate database instance
- Different storage buckets
- Isolated network segments

## Troubleshooting

### Common Issues

1. **Token generation fails**:
   - Check STAGING_ENV is set to "staging"
   - Verify test endpoints are enabled

2. **Webhooks not received**:
   - Check webhook URL is accessible
   - Verify webhook secret matches
   - Check webhook logs at `/webhooks/health`

3. **Credits not granted**:
   - Ensure using JWT auth for grant endpoint
   - Check workspace exists and is active
   - Verify credit limits not exceeded

### Debug Mode

Enable debug mode for detailed diagnostics:

```bash
curl https://api-staging.sparkline.com/api/v1/analyze \
  -H "X-Debug-Mode: true" \
  -H "Authorization: Bearer TOKEN"
```

Returns additional debug information:
- Query execution plans
- Cache hit/miss statistics
- External API call details
- Performance timing breakdown

## Rollback Procedures

If staging deployment fails:

1. **Immediate rollback**:
```bash
fly releases --app sparkline-staging
fly deploy --app sparkline-staging --image registry.fly.io/sparkline-staging:v[PREVIOUS]
```

2. **Database rollback**:
```bash
fly ssh console --app sparkline-staging
mix ecto.rollback --step 1
```

3. **Verify health**:
```bash
curl https://api-staging.sparkline.com/health/ready
```