# Sparkline + Lovable Integration Contract Analysis
**Production-Grade Credit-Based Billing Integration Specification**

## Executive Summary

Sparkline uses a **dual authentication model**:
- **JWT tokens** for user sessions and workspace management (via Guardian)
- **API keys** for the analyze endpoint with credit consumption (via ApiAuth plug)

The system enforces credit-based billing through a ledger system that atomically consumes credits on each analysis request. A 402 Payment Required response triggers when credits are exhausted.

## 1. Authentication & Identity Model

### 1.1 Dual Authentication Pattern

| Method | Used For | Implementation | Pipeline |
|--------|----------|----------------|----------|
| **JWT (Bearer)** | User sessions, profile, workspaces, billing UI | `Guardian.Plug` | `:jwt_auth`, `:jwt_auth_with_workspace` |
| **API Key (Bearer)** | Analysis endpoint (`/api/sparkline/v1/analyze`) | `ApiAuth` plug | `:api_auth` |

### 1.2 Authentication Flow

```mermaid
sequenceDiagram
    participant L as Lovable Frontend
    participant S as Sparkline API
    participant DB as Database

    Note over L,S: Initial Login
    L->>S: POST /api/v1/auth/login
    S->>DB: Validate credentials
    S-->>L: JWT tokens + workspace info

    Note over L,S: Get API Key
    L->>S: GET /api/v1/workspaces/{id}/api_keys
    Note right of L: JWT Bearer auth
    S-->>L: API key list (or empty)

    L->>S: POST /api/v1/workspaces/{id}/api_keys
    Note right of L: JWT Bearer auth
    S-->>L: New API key (raw_key only shown once)

    Note over L,S: Analysis Calls
    L->>S: POST /api/sparkline/v1/analyze
    Note right of L: API Key Bearer auth
    S->>DB: Check credits & consume
    S-->>L: Analysis result or 402
```

### 1.3 Workspace Selection Mechanism

**Via LoadWorkspace Plug** (`lib/sparkline_web/plugs/load_workspace.ex:34-53`)

Priority order:
1. **Explicit**: `workspace_id` in request params
2. **Default**: User's first active workspace

The workspace ID is:
- Assigned to `conn.assigns.current_workspace`
- Returned in header: `x-workspace-id`

## 2. Complete Endpoint Inventory

### 2.1 Authentication Endpoints (Public)

| Endpoint | Method | Router Line | Purpose | Auth | Response |
|----------|--------|-------------|---------|------|----------|
| `/api/v1/auth/register` | POST | 270 | Create new account | None | JWT tokens + workspace |
| `/api/v1/auth/login` | POST | 271 | Authenticate user | None | JWT tokens + workspace |
| `/api/v1/auth/refresh` | POST | 272 | Refresh JWT token | None | New JWT tokens |
| `/api/v1/auth/logout` | POST | 285 | Invalidate session | JWT | Success message |

### 2.2 User & Workspace Management (JWT Auth)

| Endpoint | Method | Router Line | Purpose | Response |
|----------|--------|-------------|---------|----------|
| `/api/v1/me` | GET | 288 | Get user profile | User + workspaces array |
| `/api/v1/workspaces` | GET | 299 | List workspaces | Workspace array with roles |
| `/api/v1/workspaces/{id}` | GET | 299 | Get workspace details | Workspace + members + usage |

### 2.3 API Key Management (JWT Auth + Workspace)

| Endpoint | Method | Router Line | Purpose | Response |
|----------|--------|-------------|---------|----------|
| `/api/v1/workspaces/{id}/api_keys` | GET | 301 | List API keys | Array of keys (hashed) |
| `/api/v1/workspaces/{id}/api_keys` | POST | 301 | Create API key | `{api_key, raw_key}` |
| `/api/v1/workspaces/{id}/api_keys/{id}` | DELETE | 301 | Revoke API key | 204 No Content |

### 2.4 Billing Endpoints (JWT Auth + Workspace)

| Endpoint | Method | Router Line | Purpose | Response |
|----------|--------|-------------|---------|----------|
| `/api/v1/billing/usage` | GET | 309 | Get credit usage | Balance + transactions |
| `/api/v1/billing/quota/analysis` | GET | 310 | Check credit quota | `{status, details}` |
| `/api/v1/billing/plans` | GET | 324 | Available plans | Plan array with pricing |
| `/api/v1/billing/checkout` | POST | 322 | Create checkout | Checkout URL |

### 2.5 Analysis Endpoint (API Key Auth)

| Endpoint | Method | Router Line | Purpose | Response |
|----------|--------|-------------|---------|----------|
| `/api/sparkline/v1/analyze` | POST | 243 | Perform analysis | Analysis or 402 |

## 3. Credit Flow & Ledger Integration

### 3.1 Credit Consumption Flow

**Implementation**: `SparklineAnalyzeController:163-200`

```elixir
# 1. Check quota (non-blocking)
case LedgerIntegration.check_quota(workspace_id, "analysis", 1) do
  {:ok, :within_quota, _} ->
    # 2. Atomically consume credit
    LedgerIntegration.consume_credits!(workspace_id, request_id)
    # 3. Perform analysis
    perform_analysis(conn, params, request_id)

  {:error, :quota_exceeded, _} ->
    # Return 402 Payment Required
```

### 3.2 402 Payment Required Response Format

```json
{
  "error": {
    "code": "insufficient_credits",
    "message": "No credits available. Please purchase credits.",
    "upgrade_url": "/billing"
  }
}
```

### 3.3 Credit Plans

**From LedgerIntegration** (`lib/sparkline/billing/ledger_integration.ex:30-45`)

| Plan | Price | Credits | Per Credit |
|------|-------|---------|------------|
| `basic` | $10 | 6 credits | $1.67 |
| `standard` | $30 | 25 credits | $1.20 |

## 4. Lovable Integration Contract

### 4.1 Complete Request Flow After Login

```typescript
// 1. Login and get JWT
const loginResponse = await fetch('/api/v1/auth/login', {
  method: 'POST',
  headers: { 'Content-Type': 'application/json' },
  body: JSON.stringify({ email, password })
});

const {
  access_token,
  refresh_token,
  user: { id: userId },
  workspace: { id: workspaceId }  // Default workspace
} = await loginResponse.json();

// 2. Check for existing API keys
const apiKeysResponse = await fetch(`/api/v1/workspaces/${workspaceId}/api_keys`, {
  headers: { 'Authorization': `Bearer ${access_token}` }
});

const apiKeys = await apiKeysResponse.json();

// 3. Create API key if needed (one-time)
let apiKey;
if (apiKeys.data.length === 0) {
  const createKeyResponse = await fetch(`/api/v1/workspaces/${workspaceId}/api_keys`, {
    method: 'POST',
    headers: {
      'Authorization': `Bearer ${access_token}`,
      'Content-Type': 'application/json'
    },
    body: JSON.stringify({
      api_key: {
        name: 'Lovable Production',
        permissions: ['analysis']
      }
    })
  });

  const { raw_key } = await createKeyResponse.json();
  apiKey = raw_key; // SAVE THIS - only shown once!
} else {
  // Use existing key (must be stored from previous creation)
  apiKey = getStoredApiKey();
}

// 4. Check credit balance
const quotaResponse = await fetch('/api/v1/billing/quota/analysis', {
  headers: { 'Authorization': `Bearer ${access_token}` }
});

const { status, details } = await quotaResponse.json();
if (status === 'quota_exceeded') {
  // Trigger purchase flow
  triggerPaywall();
}

// 5. Perform analysis
const analyzeResponse = await fetch('/api/sparkline/v1/analyze', {
  method: 'POST',
  headers: {
    'Authorization': `Bearer ${apiKey}`,  // API key, not JWT!
    'Content-Type': 'application/json'
  },
  body: JSON.stringify({
    content: 'Analyze this text',
    platform: 'linkedin'
  })
});

if (analyzeResponse.status === 402) {
  // Handle insufficient credits
  const error = await analyzeResponse.json();
  triggerPaywall(error.upgrade_url);
}
```

### 4.2 Workspace Selection Process

```typescript
// Option 1: Use default workspace (automatic)
// The LoadWorkspace plug automatically selects first workspace

// Option 2: Explicit workspace selection
const response = await fetch(`/api/v1/billing/usage?workspace_id=${selectedWorkspaceId}`, {
  headers: { 'Authorization': `Bearer ${access_token}` }
});
```

### 4.3 API Key Acquisition Process

**CRITICAL**: API keys are shown in raw form only once during creation!

```typescript
interface ApiKeyCreation {
  api_key: {
    id: string;
    name: string;
    workspace_id: string;
    last_used_at: string | null;
    created_at: string;
  };
  raw_key: string;  // SAVE THIS - never shown again!
}
```

### 4.4 Balance Checking and Refresh

```typescript
// Get detailed usage with transactions
const usageResponse = await fetch('/api/v1/billing/usage', {
  headers: { 'Authorization': `Bearer ${access_token}` }
});

const usage = await usageResponse.json();
// {
//   current_balance: 5,
//   recent_consumption: 3,
//   recent_purchases: 25,
//   recent_transactions: [...],
//   transaction_count: 10
// }

// Quick quota check
const quotaResponse = await fetch('/api/v1/billing/quota/analysis', {
  headers: { 'Authorization': `Bearer ${access_token}` }
});

const quota = await quotaResponse.json();
// {
//   status: "within_quota",
//   details: { limit: 1000, used: 20, remaining: 5 }
// }
```

### 4.5 Purchase Flow Integration

```typescript
// 1. Get available plans
const plansResponse = await fetch('/api/v1/billing/plans', {
  headers: { 'Authorization': `Bearer ${access_token}` }
});

const { plans } = await plansResponse.json();
// [
//   { id: "basic", amount: 1000, credits: 6, ... },
//   { id: "standard", amount: 3000, credits: 25, ... }
// ]

// 2. Create checkout session
const checkoutResponse = await fetch('/api/v1/billing/checkout', {
  method: 'POST',
  headers: {
    'Authorization': `Bearer ${access_token}`,
    'Content-Type': 'application/json'
  },
  body: JSON.stringify({
    plan_id: 'standard',
    success_url: 'https://app.lovable.dev/billing/success',
    cancel_url: 'https://app.lovable.dev/billing/cancel'
  })
});

const { session_id, url } = await checkoutResponse.json();
// Redirect user to checkout URL
window.location.href = url;

// 3. After successful payment (webhook handles credit addition)
// Credits are automatically added via Dodo webhook:
// POST /api/v1/billing/webhooks/dodo
```

## 5. E2E Test Plan

```bash
# 1. Register new user
curl -X POST http://localhost:4000/api/v1/auth/register \
  -H "Content-Type: application/json" \
  -d '{"email":"test@lovable.dev","password":"Test123!"}'
# Save: access_token, workspace.id

# 2. List API keys (expect empty)
curl http://localhost:4000/api/v1/workspaces/{workspace_id}/api_keys \
  -H "Authorization: Bearer {access_token}"

# 3. Create API key
curl -X POST http://localhost:4000/api/v1/workspaces/{workspace_id}/api_keys \
  -H "Authorization: Bearer {access_token}" \
  -H "Content-Type: application/json" \
  -d '{"api_key":{"name":"Test Key"}}'
# Save: raw_key (CRITICAL - only shown once!)

# 4. Check initial balance (should be 0 for new account)
curl http://localhost:4000/api/v1/billing/quota/analysis \
  -H "Authorization: Bearer {access_token}"
# Expect: {"status":"quota_exceeded","details":{"remaining":0}}

# 5. Try analysis without credits (expect 402)
curl -X POST http://localhost:4000/api/sparkline/v1/analyze \
  -H "Authorization: Bearer {api_key}" \
  -H "Content-Type: application/json" \
  -d '{"content":"Test","platform":"linkedin"}'
# Expect: 402 with insufficient_credits error

# 6. Simulate credit purchase (dev only)
# In production, this happens via Dodo webhook after payment
curl -X POST http://localhost:4000/api/v1/billing/webhooks/dodo \
  -H "Content-Type: application/json" \
  -d '{
    "event_type":"payment.succeeded",
    "workspace_id":"{workspace_id}",
    "payment_id":"pay_test_123",
    "plan_id":"basic"
  }'

# 7. Verify credits added
curl http://localhost:4000/api/v1/billing/usage \
  -H "Authorization: Bearer {access_token}"
# Expect: current_balance: 6

# 8. Perform successful analysis
curl -X POST http://localhost:4000/api/sparkline/v1/analyze \
  -H "Authorization: Bearer {api_key}" \
  -H "Content-Type: application/json" \
  -d '{"content":"Amazing content!","platform":"linkedin"}'
# Expect: 200 with analysis results

# 9. Check balance decreased
curl http://localhost:4000/api/v1/billing/usage \
  -H "Authorization: Bearer {access_token}"
# Expect: current_balance: 5
```

## 6. Gap Analysis

### 6.1 ✅ Complete Features
- JWT authentication for user sessions
- API key management endpoints
- Credit-based billing with atomic consumption
- 402 Payment Required on insufficient credits
- Workspace context loading
- Billing webhook integration
- Plan management

### 6.2 🔍 Observations

1. **API Key Storage**: Raw API keys are only shown once during creation. Lovable must securely store them.

2. **Workspace Context**: The `LoadWorkspace` plug automatically selects the first workspace. For multi-workspace support, pass `workspace_id` param.

3. **Credit Atomicity**: Credits are consumed atomically via `consume_credits!` with idempotency keys preventing double-charging.

4. **No Direct API Key Retrieval**: There's no endpoint to retrieve raw API keys after creation (security feature). Keys must be stored client-side.

### 6.3 Implementation Recommendations

1. **Secure API Key Storage**: Store API keys in Lovable's secure storage (e.g., encrypted localStorage or backend).

2. **Workspace Switching**: Implement workspace selector UI that passes `workspace_id` param to billing endpoints.

3. **Credit Caching**: Cache credit balance client-side with TTL, refresh on 402 responses.

4. **Graceful 402 Handling**: Intercept 402 responses globally to trigger paywall UI.

5. **Webhook Security**: Ensure Dodo webhooks are verified via signature (currently accepts any in dev).

## 7. Production Checklist

- [ ] Store API keys securely after creation
- [ ] Implement 402 error interceptor
- [ ] Add credit balance display
- [ ] Create purchase flow UI
- [ ] Handle workspace switching
- [ ] Add usage tracking dashboard
- [ ] Implement credit low warnings
- [ ] Set up webhook endpoint monitoring
- [ ] Add retry logic for network failures
- [ ] Create billing support contact flow

## 8. Security Considerations

1. **API Key Rotation**: Implement regular key rotation (keys can be deleted and recreated).
2. **Workspace Isolation**: Each API key is workspace-scoped, preventing cross-workspace access.
3. **Credit Idempotency**: Request IDs prevent duplicate credit consumption.
4. **JWT Expiry**: Access tokens expire, use refresh token to maintain session.
5. **Rate Limiting**: API keys are rate-limited per `check_rate_limit` (line 149 in ApiAuth).

## Appendix: Error Codes

| Code | HTTP Status | Meaning | Action |
|------|------------|---------|--------|
| `missing_api_key` | 401 | No API key provided | Include Authorization header |
| `invalid_api_key` | 401 | API key not found | Check key or recreate |
| `insufficient_credits` | 402 | No credits available | Purchase credits |
| `workspace_not_found` | 401 | Workspace doesn't exist | Check workspace ID |
| `rate_limit_exceeded` | 429 | Too many requests | Wait and retry |

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
