# Sparkline Verification Playbook

## Overview

This playbook provides step-by-step commands to verify the Sparkline system is functioning correctly after deployment or changes.

## Prerequisites

```bash
# Set environment variables
export SPARKLINE_API_URL=http://localhost:4002  # or https://api-staging.sparkline.com
export TEST_EMAIL=test@example.com
export TEST_PASSWORD=TestPass123!

# Install dependencies
brew install jq curl httpie  # macOS
apt-get install jq curl httpie  # Ubuntu
```

## 1. System Health Checks

### Basic Health

```bash
# Check API is responding
curl -s $SPARKLINE_API_URL/health | jq .

# Expected output:
{
  "status": "ok",
  "version": "1.0.0",
  "environment": "development"
}
```

### Readiness Check

```bash
# Check all dependencies
curl -s $SPARKLINE_API_URL/health/ready | jq .

# Expected output:
{
  "status": "ready",
  "checks": {
    "database": "ok",
    "redis": "ok",
    "storage": "ok"
  }
}
```

### Version Information

```bash
# Get API version details
curl -s $SPARKLINE_API_URL/api/sparkline/versions | jq .

# Expected output:
{
  "current": "v1",
  "supported": ["v1"],
  "deprecated": []
}
```

## 2. Authentication Flow

### Register New User

```bash
# Create test user
REGISTER_RESPONSE=$(curl -s -X POST $SPARKLINE_API_URL/api/v1/auth/register \
  -H "Content-Type: application/json" \
  -d "{
    \"email\": \"$TEST_EMAIL\",
    \"password\": \"$TEST_PASSWORD\",
    \"first_name\": \"Test\",
    \"last_name\": \"User\"
  }")

echo $REGISTER_RESPONSE | jq .

# Extract tokens
ACCESS_TOKEN=$(echo $REGISTER_RESPONSE | jq -r .access_token)
REFRESH_TOKEN=$(echo $REGISTER_RESPONSE | jq -r .refresh_token)
USER_ID=$(echo $REGISTER_RESPONSE | jq -r .user.id)

echo "Access Token: $ACCESS_TOKEN"
echo "User ID: $USER_ID"
```

### Login Existing User

```bash
# Login
LOGIN_RESPONSE=$(curl -s -X POST $SPARKLINE_API_URL/api/v1/auth/login \
  -H "Content-Type: application/json" \
  -d "{
    \"email\": \"$TEST_EMAIL\",
    \"password\": \"$TEST_PASSWORD\"
  }")

echo $LOGIN_RESPONSE | jq .

# Extract token
ACCESS_TOKEN=$(echo $LOGIN_RESPONSE | jq -r .access_token)
```

### Verify Token

```bash
# Get user profile
curl -s $SPARKLINE_API_URL/api/v1/me \
  -H "Authorization: Bearer $ACCESS_TOKEN" | jq .

# Expected: User details returned
```

### Refresh Token

```bash
# Refresh access token
REFRESH_RESPONSE=$(curl -s -X POST $SPARKLINE_API_URL/api/v1/auth/refresh \
  -H "Content-Type: application/json" \
  -d "{\"refresh_token\": \"$REFRESH_TOKEN\"}")

NEW_ACCESS_TOKEN=$(echo $REFRESH_RESPONSE | jq -r .access_token)
echo "New Access Token: $NEW_ACCESS_TOKEN"
```

## 3. Credit System

### Check Balance

```bash
# Get credit balance
curl -s $SPARKLINE_API_URL/api/v1/credits/balance \
  -H "Authorization: Bearer $ACCESS_TOKEN" | jq .

# Expected output:
{
  "balance": 10,  # Welcome credits
  "pending": 0,
  "expires_at": null
}
```

### View Packages

```bash
# Get available credit packages
curl -s $SPARKLINE_API_URL/api/v1/credits/packages \
  -H "Authorization: Bearer $ACCESS_TOKEN" | jq .

# Expected: List of packages with prices
```

### Grant Test Credits (Staging Only)

```bash
# Grant 100 test credits
curl -s -X POST $SPARKLINE_API_URL/api/v1/dev/credits/grant \
  -H "Authorization: Bearer $ACCESS_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{
    "amount": 100,
    "reason": "Testing"
  }' | jq .
```

## 4. Analysis Testing

### Prepare Test Image

```bash
# Create base64 encoded test image
echo "Test content for OCR" > test.txt
convert -size 300x100 xc:white -font Arial -pointsize 20 \
  -draw "text 10,50 'Test content for OCR'" test.png

# Or use existing image
TEST_IMAGE=$(base64 -i test.png)
```

### Simple Analysis

```bash
# Perform basic analysis
ANALYSIS_RESPONSE=$(curl -s -X POST $SPARKLINE_API_URL/api/v1/analyze_jwt \
  -H "Authorization: Bearer $ACCESS_TOKEN" \
  -H "Content-Type: application/json" \
  -d "{
    \"image\": \"$TEST_IMAGE\",
    \"parameters\": {
      \"extraction_type\": \"text\"
    }
  }")

echo $ANALYSIS_RESPONSE | jq .

# Extract analysis ID
ANALYSIS_ID=$(echo $ANALYSIS_RESPONSE | jq -r .id)
echo "Analysis ID: $ANALYSIS_ID"
```

### Retrieve Analysis

```bash
# Get analysis result
curl -s $SPARKLINE_API_URL/api/v1/analyses/$ANALYSIS_ID \
  -H "Authorization: Bearer $ACCESS_TOKEN" | jq .
```

### Check Credit Deduction

```bash
# Verify credits were deducted
curl -s $SPARKLINE_API_URL/api/v1/credits/balance \
  -H "Authorization: Bearer $ACCESS_TOKEN" | jq .

# Balance should be reduced
```

## 5. API Key Testing

### Create API Key

```bash
# Provision API key
API_KEY_RESPONSE=$(curl -s -X POST $SPARKLINE_API_URL/api/v1/sparkline_api_key \
  -H "Authorization: Bearer $ACCESS_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{
    "name": "Test API Key",
    "permissions": ["analyze", "read"]
  }')

API_KEY=$(echo $API_KEY_RESPONSE | jq -r .api_key)
echo "API Key: $API_KEY"
```

### Test API Key Authentication

```bash
# Use API key for analysis
curl -s -X POST $SPARKLINE_API_URL/api/v1/analyze \
  -H "Authorization: Bearer $API_KEY" \
  -H "Content-Type: application/json" \
  -d "{
    \"image\": \"$TEST_IMAGE\",
    \"extraction_type\": \"text\"
  }" | jq .
```

### Alternative Header Formats

```bash
# Test X-API-Key header
curl -s -X POST $SPARKLINE_API_URL/api/v1/analyze \
  -H "X-API-Key: $API_KEY" \
  -H "Content-Type: application/json" \
  -d "{\"image\": \"$TEST_IMAGE\"}" | jq .

# Test ApiKey scheme
curl -s -X POST $SPARKLINE_API_URL/api/v1/analyze \
  -H "Authorization: ApiKey $API_KEY" \
  -H "Content-Type: application/json" \
  -d "{\"image\": \"$TEST_IMAGE\"}" | jq .
```

## 6. Error Handling

### Test Missing Authentication

```bash
# Should return 401
curl -s -X POST $SPARKLINE_API_URL/api/v1/analyze_jwt \
  -H "Content-Type: application/json" \
  -d '{"image": "test"}' | jq .

# Expected: {"error": {"code": "unauthorized", ...}}
```

### Test Invalid Token

```bash
# Should return 401
curl -s $SPARKLINE_API_URL/api/v1/me \
  -H "Authorization: Bearer invalid_token" | jq .
```

### Test Rate Limiting

```bash
# Send multiple requests rapidly
for i in {1..25}; do
  curl -s $SPARKLINE_API_URL/health &
done
wait

# Check for rate limit headers
curl -I $SPARKLINE_API_URL/health 2>/dev/null | grep -i rate
```

### Test Validation Errors

```bash
# Send invalid data
curl -s -X POST $SPARKLINE_API_URL/api/v1/analyze_jwt \
  -H "Authorization: Bearer $ACCESS_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"invalid": "data"}' | jq .

# Expected: Validation error response
```

## 7. Webhook Testing

### Test Webhook Health

```bash
# Check webhook endpoint
curl -s $SPARKLINE_API_URL/webhooks/health | jq .
```

### Simulate Webhook (Development)

```bash
# Create webhook payload
WEBHOOK_PAYLOAD='{
  "event": "payment.succeeded",
  "data": {
    "amount": 1000,
    "credits": 100,
    "workspace_id": "test"
  }
}'

# Send webhook
curl -X POST $SPARKLINE_API_URL/webhooks/dodo \
  -H "Content-Type: application/json" \
  -H "X-Webhook-Signature: test_signature" \
  -d "$WEBHOOK_PAYLOAD"
```

## 8. Billing Flow

### Get Available Plans

```bash
# List billing plans
curl -s $SPARKLINE_API_URL/api/v1/billing/plans \
  -H "Authorization: Bearer $ACCESS_TOKEN" | jq .
```

### Check Subscription Status

```bash
# Get current subscription
curl -s $SPARKLINE_API_URL/api/v1/billing/subscription \
  -H "Authorization: Bearer $ACCESS_TOKEN" | jq .
```

### View Usage

```bash
# Get usage statistics
curl -s $SPARKLINE_API_URL/api/v1/billing/usage \
  -H "Authorization: Bearer $ACCESS_TOKEN" | jq .
```

## 9. Database Verification

### Check Migrations

```bash
# Via Elixir console
mix ecto.migrations

# Expected: All migrations up
```

### Verify Tables

```bash
# Connect to database
psql $DATABASE_URL

# Check core tables
\dt

# Expected tables:
# - users
# - workspaces
# - api_keys
# - analyses
# - credit_transactions
# - billing_subscriptions
```

### Sample Queries

```sql
-- Check user count
SELECT COUNT(*) FROM users;

-- Check recent analyses
SELECT id, status, created_at
FROM analyses
ORDER BY created_at DESC
LIMIT 5;

-- Check credit transactions
SELECT type, amount, created_at
FROM credit_transactions
ORDER BY created_at DESC
LIMIT 10;
```

## 10. Performance Checks

### Response Times

```bash
# Measure API response time
time curl -s $SPARKLINE_API_URL/health > /dev/null

# Expected: < 100ms
```

### Concurrent Requests

```bash
# Test concurrent handling
seq 1 10 | xargs -P10 -I{} curl -s $SPARKLINE_API_URL/health | jq -s '.[] | .status'

# All should return "ok"
```

### Load Test

```bash
# Simple load test with Apache Bench
ab -n 100 -c 10 $SPARKLINE_API_URL/health

# Check results for:
# - Requests per second
# - Failed requests (should be 0)
# - Response times
```

## 11. OpenAPI/Swagger

### Access Swagger UI

```bash
# Open in browser
open $SPARKLINE_API_URL/api/swaggerui

# Or check it's accessible
curl -I $SPARKLINE_API_URL/api/swaggerui
```

### Validate OpenAPI Spec

```bash
# Get OpenAPI specification
curl -s $SPARKLINE_API_URL/api/openapi | jq '.info'

# Validate with external tool
curl -s $SPARKLINE_API_URL/api/openapi > openapi.json
npx @apidevtools/swagger-cli validate openapi.json
```

## 12. Cleanup

### Logout

```bash
# Logout user
curl -X POST $SPARKLINE_API_URL/api/v1/auth/logout \
  -H "Authorization: Bearer $ACCESS_TOKEN"
```

### Delete Test User (if needed)

```bash
# Delete user account
curl -X DELETE $SPARKLINE_API_URL/api/v1/me \
  -H "Authorization: Bearer $ACCESS_TOKEN"
```

## Verification Checklist

```markdown
- [ ] Health endpoint returns ok
- [ ] Database connection verified
- [ ] User registration works
- [ ] User login returns JWT
- [ ] JWT authentication works
- [ ] Welcome credits granted (10)
- [ ] Analysis consumes credits
- [ ] API key generation works
- [ ] API key authentication works
- [ ] Rate limiting enforced
- [ ] Error responses formatted correctly
- [ ] Swagger UI accessible
- [ ] Webhooks responding
- [ ] Performance acceptable (< 100ms for health)
```

## Troubleshooting Script

Save as `verify_sparkline.sh`:

```bash
#!/bin/bash

# Sparkline Verification Script
set -e

API_URL=${1:-http://localhost:4002}
EMAIL="test_$(date +%s)@example.com"
PASSWORD="TestPass123!"

echo "🔍 Verifying Sparkline at $API_URL"

# Health check
echo -n "✓ Health check... "
STATUS=$(curl -s $API_URL/health | jq -r .status)
[[ "$STATUS" == "ok" ]] && echo "OK" || (echo "FAILED" && exit 1)

# Register user
echo -n "✓ User registration... "
REGISTER=$(curl -s -X POST $API_URL/api/v1/auth/register \
  -H "Content-Type: application/json" \
  -d "{\"email\":\"$EMAIL\",\"password\":\"$PASSWORD\"}")
TOKEN=$(echo $REGISTER | jq -r .access_token)
[[ -n "$TOKEN" && "$TOKEN" != "null" ]] && echo "OK" || (echo "FAILED" && exit 1)

# Check credits
echo -n "✓ Welcome credits... "
BALANCE=$(curl -s $API_URL/api/v1/credits/balance \
  -H "Authorization: Bearer $TOKEN" | jq -r .balance)
[[ "$BALANCE" == "10" ]] && echo "OK ($BALANCE credits)" || echo "WARNING: Expected 10, got $BALANCE"

# Verify profile
echo -n "✓ Profile access... "
PROFILE=$(curl -s $API_URL/api/v1/me \
  -H "Authorization: Bearer $TOKEN" | jq -r .email)
[[ "$PROFILE" == "$EMAIL" ]] && echo "OK" || (echo "FAILED" && exit 1)

echo "✅ All checks passed!"
```

Run with:
```bash
chmod +x verify_sparkline.sh
./verify_sparkline.sh http://localhost:4002
```