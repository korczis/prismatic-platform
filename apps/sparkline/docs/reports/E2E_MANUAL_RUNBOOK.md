# E2E MANUAL TESTING RUNBOOK

## Complete Billing Flow Manual Test Procedure

### Prerequisites

1. **Local Environment Setup**:
```bash
# Set required environment variables
export DODO_WEBHOOK_SECRET="test_secret"
export DODO_API_KEY="test_api_key"

# Start the application
mix phx.server
```

2. **Test Data**:
- Use Swagger UI at http://localhost:4000/api/swaggerui
- Or use the provided cURL commands below

### STEP 1: Create Test User and Get API Key

#### A. Register New User
```bash
curl -X POST http://localhost:4000/api/v1/auth/register \
  -H "Content-Type: application/json" \
  -d '{
    "user": {
      "email": "test@example.com",
      "password": "TestPassword123!"
    }
  }'
```

**Expected Response**:
```json
{
  "data": {
    "user": {
      "id": "user_uuid",
      "email": "test@example.com"
    },
    "access_token": "jwt_token_here",
    "refresh_token": "refresh_token_here"
  }
}
```

**Save**: `access_token` as `JWT_TOKEN`

#### B. Get API Key for Testing
```bash
curl -X POST http://localhost:4000/api/v1/sparkline_api_key \
  -H "Authorization: Bearer $JWT_TOKEN" \
  -H "Content-Type: application/json"
```

**Expected Response**:
```json
{
  "api_key": "sk_test_xxxxxxxxxxxxx",
  "api_key_id": "key_uuid",
  "workspace_id": "workspace_uuid"
}
```

**Save**:
- `api_key` as `API_KEY`
- `workspace_id` as `WORKSPACE_ID`

### STEP 2: Create Checkout Session

```bash
curl -X POST http://localhost:4000/api/v1/billing/checkout \
  -H "X-API-Key: $API_KEY" \
  -H "Content-Type: application/json" \
  -d '{
    "package_id": "starter",
    "success_url": "https://myapp.com/billing/success",
    "cancel_url": "https://myapp.com/billing/cancel"
  }'
```

**Expected Response**:
```json
{
  "checkout_url": "https://checkout.dodopayments.com/session/cs_test_xxx",
  "session_id": "cs_dodo_xxx",
  "product_id": "pdt_0NVgfw3xekACXtEBDfnWf",
  "package_id": "starter",
  "credits": 6,
  "price_cents": 1000
}
```

**Verification Points**:
- ✅ Returns valid checkout URL
- ✅ Product ID matches starter package
- ✅ Credits = 6 for starter package
- ✅ Price = 1000 cents ($10.00)

### STEP 3: Simulate Webhook from Dodo

```bash
# Prepare webhook payload
WEBHOOK_PAYLOAD='{
  "event_type": "payment.succeeded",
  "payment_id": "pay_'$(date +%s)'",
  "product_id": "pdt_0NVgfw3xekACXtEBDfnWf",
  "customer_id": "'$WORKSPACE_ID'",
  "amount_cents": 1000,
  "metadata": {
    "workspace_id": "'$WORKSPACE_ID'",
    "package_id": "starter"
  }
}'

# Calculate signature
SIGNATURE=$(echo -n "$WEBHOOK_PAYLOAD" | openssl dgst -sha256 -hmac "test_secret" | cut -d' ' -f2)

# Send webhook
curl -X POST http://localhost:4000/api/v1/billing/webhooks/dodo \
  -H "Content-Type: application/json" \
  -H "X-Dodo-Signature: $SIGNATURE" \
  -d "$WEBHOOK_PAYLOAD"
```

**Expected Response**:
```json
{
  "status": "success",
  "credits_added": 6,
  "new_balance": 6,
  "message": "Credits successfully added to account"
}
```

**Verification Points**:
- ✅ Status = "success"
- ✅ Credits added = 6
- ✅ New balance = 6 (if first purchase)

### STEP 4: Verify Credit Balance

#### Option A: Using JWT (Recommended)
```bash
curl -X GET http://localhost:4000/api/v1/credits/balance \
  -H "Authorization: Bearer $JWT_TOKEN"
```

#### Option B: Query Database Directly
```sql
-- Connect to database
psql $DATABASE_URL

-- Check credit balance
SELECT
  workspace_id,
  SUM(CASE
    WHEN transaction_type = 'credit' THEN amount
    WHEN transaction_type = 'debit' THEN -amount
  END) as balance
FROM credit_transactions
WHERE workspace_id = 'your_workspace_id'
GROUP BY workspace_id;
```

**Expected Result**:
- Balance should show 6 credits

### STEP 5: Use Credits with Analysis

```bash
curl -X POST http://localhost:4000/api/v1/analyze \
  -H "X-API-Key: $API_KEY" \
  -H "Content-Type: application/json" \
  -d '{
    "content": "This is a test post that should go viral! Amazing content here!",
    "platform": "twitter"
  }'
```

**Expected Response**:
```json
{
  "data": {
    "id": "analysis_uuid",
    "status": "completed",
    "content": "This is a test post...",
    "platform": "twitter",
    "results": {
      "virality_score": 0.75,
      "reach_score": 0.82
      // ... more analysis results
    }
  }
}
```

**Verification Points**:
- ✅ Analysis completes successfully
- ✅ Returns virality scores
- ✅ Credit balance reduced by 1

### STEP 6: Verify Credit Deduction

```bash
# Check balance again (should be 5 credits now)
curl -X GET http://localhost:4000/api/v1/credits/balance \
  -H "Authorization: Bearer $JWT_TOKEN"
```

**Expected Response**:
```json
{
  "balance": 5,
  "currency": "credits"
}
```

## Test Validation Checklist

### Positive Flow Tests ✅
- [ ] User registration successful
- [ ] API key generation successful
- [ ] Checkout session creation returns valid URL
- [ ] Webhook with valid signature accepted
- [ ] Credits added correctly (6 for starter)
- [ ] Credit balance queries work
- [ ] Analysis consumes 1 credit
- [ ] Balance decreases after analysis

### Negative Flow Tests ❌
- [ ] Webhook with invalid signature rejected (401)
- [ ] Webhook with missing fields rejected (422)
- [ ] Invalid package_id rejected (422)
- [ ] Analysis without credits fails (402)
- [ ] Duplicate payment_id ignored (idempotency)

### Edge Cases 🔄
- [ ] Multiple webhooks with same payment_id (should be idempotent)
- [ ] Concurrent analysis requests (should handle correctly)
- [ ] Refund webhook processes correctly

## Troubleshooting

### Common Issues

1. **"Invalid API key" Error**
   - Ensure API key is in `X-API-Key` header (not `X-Api-Key`)
   - Check API key format: `sk_test_` or `sk_live_`
   - Verify workspace exists in database

2. **Webhook Signature Verification Failed**
   - Check `DODO_WEBHOOK_SECRET` environment variable
   - Ensure signature calculation uses exact raw body
   - Verify header name is `X-Dodo-Signature`

3. **Credits Not Added After Webhook**
   - Check `payment_id` uniqueness
   - Verify `workspace_id` or `customer_id` matches
   - Look for database transaction errors in logs

4. **Balance Not Updating**
   - Check credit_transactions table for records
   - Verify workspace_id consistency
   - Look for rollback errors in logs

## Database Verification Queries

```sql
-- Check all transactions for a workspace
SELECT * FROM credit_transactions
WHERE workspace_id = 'your_workspace_id'
ORDER BY inserted_at DESC;

-- Find duplicate payment attempts
SELECT reference_id, COUNT(*) as count
FROM credit_transactions
WHERE transaction_type = 'credit'
GROUP BY reference_id
HAVING COUNT(*) > 1;

-- Check current balance
SELECT
  workspace_id,
  SUM(CASE
    WHEN transaction_type = 'credit' THEN amount
    WHEN transaction_type = 'debit' THEN -amount
  END) as balance,
  COUNT(*) as transaction_count
FROM credit_transactions
WHERE workspace_id = 'your_workspace_id'
GROUP BY workspace_id;
```

## Production Deployment Validation

After deploying to production, run this abbreviated test:

1. **Create test account** with `+test` email
2. **Generate API key** for test account
3. **Create checkout session** for starter package
4. **Simulate test webhook** from Dodo dashboard
5. **Verify credits** were added
6. **Run test analysis** to consume credit
7. **Verify balance** decreased
8. **Clean up** test data if needed

---

**Time Estimate**: 10-15 minutes for complete manual test
**Automation Priority**: HIGH - Convert to automated E2E test suite
**Last Updated**: 2025-01-10

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
