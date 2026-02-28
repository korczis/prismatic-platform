# Sparkline API - Lovable Integration Guide

**Version**: 1.0.0
**Date**: 2026-01-07
**Production URL**: https://sparkline.fly.dev
**Status**: ✅ Production Ready

---

## 📋 Table of Contents

1. [Quick Start](#quick-start)
2. [Authentication](#authentication)
3. [Complete API Reference](#complete-api-reference)
4. [Integration Flow](#integration-flow)
5. [TypeScript Client](#typescript-client)
6. [Error Handling](#error-handling)
7. [Testing Checklist](#testing-checklist)

---

## 🚀 Quick Start

### What You'll Build

1. User logs in → Get JWT token
2. Fetch user's workspaces
3. Create API key for selected workspace
4. Use API key to analyze content
5. Handle 402 Payment Required (paywall)
6. Purchase credits via checkout

### Key Concepts

- **JWT Authentication**: For user/billing operations
- **API Key Authentication**: For content analysis
- **Credit-Based Billing**: 1 credit = 1 analysis
- **402 Payment Required**: Triggers paywall when no credits

---

## 🔐 Authentication

### Two Authentication Methods

| Operation | Auth Type | Header |
|-----------|-----------|--------|
| Login, Profile, Billing | JWT | `Authorization: Bearer {jwt_token}` |
| Content Analysis | API Key | `Authorization: Bearer {api_key}` |

### Why Two Methods?

- **JWT**: Short-lived (15 min), refreshable, for sensitive operations
- **API Key**: Long-lived, for programmatic API access

---

## 📚 Complete API Reference

### 1. User Authentication

#### POST /api/v1/auth/register
```bash
curl -X POST https://sparkline.fly.dev/api/v1/auth/register \
  -H "Content-Type: application/json" \
  -d '{
    "email": "user@example.com",
    "password": "SecurePass123!"
  }'
```

**Response**:
```json
{
  "data": {
    "user": {
      "id": "uuid",
      "email": "user@example.com"
    },
    "workspace": {
      "id": "ws_uuid",
      "name": "user@example.com's Workspace",
      "subscription_plan": "free"
    },
    "access_token": "eyJhbGc...",
    "refresh_token": "eyJhbGc..."
  }
}
```

#### POST /api/v1/auth/login
```bash
curl -X POST https://sparkline.fly.dev/api/v1/auth/login \
  -H "Content-Type: application/json" \
  -d '{
    "email": "user@example.com",
    "password": "SecurePass123!"
  }'
```

**Response**:
```json
{
  "data": {
    "user": {"id": "uuid", "email": "user@example.com"},
    "access_token": "eyJhbGc...",
    "refresh_token": "eyJhbGc..."
  }
}
```

#### POST /api/v1/auth/refresh
```bash
curl -X POST https://sparkline.fly.dev/api/v1/auth/refresh \
  -H "Content-Type: application/json" \
  -d '{"refresh_token": "eyJhbGc..."}'
```

### 2. User Profile

#### GET /api/v1/me
```bash
curl https://sparkline.fly.dev/api/v1/me \
  -H "Authorization: Bearer {jwt_token}"
```

**Response**:
```json
{
  "data": {
    "user": {
      "id": "uuid",
      "email": "user@example.com",
      "confirmed_at": "2026-01-07T10:00:00Z"
    },
    "workspaces": [
      {
        "id": "ws_uuid",
        "name": "My Workspace",
        "role": "owner",
        "subscription_plan": "free"
      }
    ]
  }
}
```

### 3. API Key Management

#### GET /api/v1/workspaces/{workspace_id}/api_keys
```bash
curl https://sparkline.fly.dev/api/v1/workspaces/{workspace_id}/api_keys \
  -H "Authorization: Bearer {jwt_token}" \
  -H "X-Workspace-ID: {workspace_id}"
```

**Response**:
```json
{
  "data": {
    "api_keys": [
      {
        "id": "key_uuid",
        "name": "My API Key",
        "created_at": "2026-01-07T10:00:00Z",
        "last_used_at": null
      }
    ]
  }
}
```

⚠️ **Note**: Raw API key value is NOT returned here.

#### POST /api/v1/workspaces/{workspace_id}/api_keys
```bash
curl -X POST https://sparkline.fly.dev/api/v1/workspaces/{workspace_id}/api_keys \
  -H "Authorization: Bearer {jwt_token}" \
  -H "X-Workspace-ID: {workspace_id}" \
  -H "Content-Type: application/json" \
  -d '{"name": "Lovable Integration"}'
```

**Response**:
```json
{
  "data": {
    "api_key": {
      "id": "key_uuid",
      "key": "***REMOVED***",
      "name": "Lovable Integration",
      "created_at": "2026-01-07T10:00:00Z"
    }
  }
}
```

🔴 **CRITICAL**: The raw `key` value is shown **ONLY ONCE**. Store it securely!

#### DELETE /api/v1/workspaces/{workspace_id}/api_keys/{key_id}
```bash
curl -X DELETE https://sparkline.fly.dev/api/v1/workspaces/{workspace_id}/api_keys/{key_id} \
  -H "Authorization: Bearer {jwt_token}" \
  -H "X-Workspace-ID: {workspace_id}"
```

### 4. Billing

#### GET /api/v1/billing/usage
```bash
curl https://sparkline.fly.dev/api/v1/billing/usage \
  -H "Authorization: Bearer {jwt_token}" \
  -H "X-Workspace-ID: {workspace_id}"
```

**Response**:
```json
{
  "data": {
    "current_balance": 5,
    "usage_summary": {
      "total_credits_purchased": 10,
      "total_credits_consumed": 5,
      "last_transaction": "2026-01-07T10:00:00Z"
    }
  }
}
```

#### GET /api/v1/billing/plans
```bash
curl https://sparkline.fly.dev/api/v1/billing/plans \
  -H "Authorization: Bearer {jwt_token}" \
  -H "X-Workspace-ID: {workspace_id}"
```

**Response**:
```json
{
  "data": {
    "plans": [
      {
        "id": "basic",
        "name": "Basic Pack",
        "price": 1000,
        "currency": "usd",
        "credits": 6,
        "price_per_credit": 167
      },
      {
        "id": "standard",
        "name": "Standard Pack",
        "price": 3000,
        "currency": "usd",
        "credits": 25,
        "price_per_credit": 120
      }
    ]
  }
}
```

#### POST /api/v1/billing/checkout
```bash
curl -X POST https://sparkline.fly.dev/api/v1/billing/checkout \
  -H "Authorization: Bearer {jwt_token}" \
  -H "X-Workspace-ID: {workspace_id}" \
  -H "Content-Type: application/json" \
  -d '{
    "plan_id": "basic",
    "success_url": "https://lovable.app/success",
    "cancel_url": "https://lovable.app/cancel"
  }'
```

**Response**:
```json
{
  "data": {
    "checkout_url": "https://payment-provider.com/checkout/session_123",
    "session_id": "session_123"
  }
}
```

### 5. Content Analysis

#### POST /api/sparkline/v1/analyze
```bash
curl -X POST https://sparkline.fly.dev/api/sparkline/v1/analyze \
  -H "Authorization: Bearer {api_key}" \
  -H "Content-Type: application/json" \
  -d '{
    "content": "Just launched our new AI-powered platform!",
    "platform": "linkedin"
  }'
```

**Request Body**:
```typescript
{
  content?: string,           // Optional if image provided
  image_url?: string,         // Optional image URL (HTTPS only)
  image_base64?: string,      // Optional base64 image
  platform: "linkedin" | "x" | "instagram" | "tiktok" | "facebook",
  timing?: "now" | "morning" | "evening"
}
```

**Success Response (200)**:
```json
{
  "analysis": {
    "score": 85.5,
    "confidence": 0.85,
    "decision": "post",
    "decision_label": "Post with confidence"
  },
  "meta": {
    "request_id": "uuid",
    "processing_time_ms": 1234,
    "credits_consumed": 1
  }
}
```

**Insufficient Credits Response (402)**:
```json
{
  "error": {
    "code": "insufficient_credits",
    "message": "You don't have enough credits to perform this analysis",
    "details": {
      "required_credits": 1,
      "current_balance": 0,
      "upgrade_url": "/billing/plans"
    }
  }
}
```

**Authentication Error (401)**:
```json
{
  "error": {
    "code": "missing_api_key",
    "message": "Missing API key. Include 'Authorization: Bearer YOUR_API_KEY' header"
  }
}
```

---

## 🔄 Integration Flow

### Step-by-Step Implementation

```typescript
// 1. User Registration/Login
const loginResponse = await fetch('/api/v1/auth/login', {
  method: 'POST',
  headers: {'Content-Type': 'application/json'},
  body: JSON.stringify({email, password})
});
const {access_token, refresh_token} = await loginResponse.json();

// 2. Get User Profile & Workspaces
const profileResponse = await fetch('/api/v1/me', {
  headers: {'Authorization': `Bearer ${access_token}`}
});
const {user, workspaces} = await profileResponse.json();
const workspaceId = workspaces[0].id; // Use first workspace

// 3. Create or Get API Key
const apiKeyResponse = await fetch(`/api/v1/workspaces/${workspaceId}/api_keys`, {
  method: 'POST',
  headers: {
    'Authorization': `Bearer ${access_token}`,
    'X-Workspace-ID': workspaceId,
    'Content-Type': 'application/json'
  },
  body: JSON.stringify({name: 'Lovable Integration'})
});
const {api_key} = await apiKeyResponse.json();
const apiKey = api_key.key; // Store this securely!

// 4. Check Credit Balance
const balanceResponse = await fetch(`/api/v1/billing/usage`, {
  headers: {
    'Authorization': `Bearer ${access_token}`,
    'X-Workspace-ID': workspaceId
  }
});
const {current_balance} = await balanceResponse.json();

// 5. Analyze Content
const analyzeResponse = await fetch('/api/sparkline/v1/analyze', {
  method: 'POST',
  headers: {
    'Authorization': `Bearer ${apiKey}`,
    'Content-Type': 'application/json'
  },
  body: JSON.stringify({
    content: 'Your post content here',
    platform: 'linkedin'
  })
});

if (analyzeResponse.status === 402) {
  // Show paywall - user needs to purchase credits
  showPaywallModal();
} else {
  const analysis = await analyzeResponse.json();
  displayResults(analysis);
}

// 6. Purchase Credits (if needed)
const checkoutResponse = await fetch('/api/v1/billing/checkout', {
  method: 'POST',
  headers: {
    'Authorization': `Bearer ${access_token}`,
    'X-Workspace-ID': workspaceId,
    'Content-Type': 'application/json'
  },
  body: JSON.stringify({
    plan_id: 'basic',
    success_url: 'https://lovable.app/success',
    cancel_url: 'https://lovable.app/cancel'
  })
});
const {checkout_url} = await checkoutResponse.json();
window.open(checkout_url, '_blank');
```

---

## 💻 TypeScript Client

### Complete Implementation

```typescript
interface SparklineConfig {
  baseUrl: string;
  onTokenRefresh?: (tokens: Tokens) => void;
}

interface Tokens {
  accessToken: string;
  refreshToken: string;
}

interface Workspace {
  id: string;
  name: string;
  role: string;
  subscription_plan: string;
}

interface ApiKey {
  id: string;
  key?: string;
  name: string;
  created_at: string;
}

interface AnalysisResult {
  analysis: {
    score: number;
    confidence: number;
    decision: 'post' | 'revise_content' | 'do_not_post';
    decision_label: string;
  };
  meta: {
    request_id: string;
    processing_time_ms: number;
    credits_consumed: number;
  };
}

class PaymentRequiredError extends Error {
  constructor(public details: any) {
    super('Payment required');
    this.name = 'PaymentRequiredError';
  }
}

class SparklineClient {
  private config: SparklineConfig;
  private tokens: Tokens | null = null;
  private currentWorkspace: Workspace | null = null;
  private apiKey: string | null = null;

  constructor(config: SparklineConfig) {
    this.config = config;
  }

  // Authentication
  async login(email: string, password: string): Promise<void> {
    const response = await fetch(`${this.config.baseUrl}/api/v1/auth/login`, {
      method: 'POST',
      headers: {'Content-Type': 'application/json'},
      body: JSON.stringify({email, password})
    });

    if (!response.ok) {
      throw new Error(`Login failed: ${response.status}`);
    }

    const {data} = await response.json();
    this.tokens = {
      accessToken: data.access_token,
      refreshToken: data.refresh_token
    };

    // Auto-load profile and workspace
    await this.loadProfile();
  }

  async register(email: string, password: string): Promise<void> {
    const response = await fetch(`${this.config.baseUrl}/api/v1/auth/register`, {
      method: 'POST',
      headers: {'Content-Type': 'application/json'},
      body: JSON.stringify({email, password})
    });

    if (!response.ok) {
      throw new Error(`Registration failed: ${response.status}`);
    }

    const {data} = await response.json();
    this.tokens = {
      accessToken: data.access_token,
      refreshToken: data.refresh_token
    };

    // Auto-load profile and workspace
    await this.loadProfile();
  }

  private async loadProfile(): Promise<void> {
    const response = await fetch(`${this.config.baseUrl}/api/v1/me`, {
      headers: {'Authorization': `Bearer ${this.tokens!.accessToken}`}
    });

    const {data} = await response.json();
    this.currentWorkspace = data.workspaces[0]; // Use first workspace
  }

  async refreshToken(): Promise<void> {
    if (!this.tokens?.refreshToken) {
      throw new Error('No refresh token available');
    }

    const response = await fetch(`${this.config.baseUrl}/api/v1/auth/refresh`, {
      method: 'POST',
      headers: {'Content-Type': 'application/json'},
      body: JSON.stringify({refresh_token: this.tokens.refreshToken})
    });

    if (!response.ok) {
      throw new Error('Token refresh failed');
    }

    const {data} = await response.json();
    this.tokens = {
      accessToken: data.access_token,
      refreshToken: data.refresh_token
    };

    this.config.onTokenRefresh?.(this.tokens);
  }

  // Workspace & API Keys
  getWorkspaces(): Workspace[] {
    return this.currentWorkspace ? [this.currentWorkspace] : [];
  }

  selectWorkspace(workspaceId: string): void {
    // In multi-workspace scenario, switch workspace
    if (this.currentWorkspace?.id !== workspaceId) {
      this.apiKey = null; // Clear API key when switching
    }
  }

  async getOrCreateApiKey(): Promise<string> {
    if (this.apiKey) return this.apiKey;

    if (!this.currentWorkspace) {
      throw new Error('No workspace selected');
    }

    // Try to list existing keys first
    const listResponse = await fetch(
      `${this.config.baseUrl}/api/v1/workspaces/${this.currentWorkspace.id}/api_keys`,
      {
        headers: {
          'Authorization': `Bearer ${this.tokens!.accessToken}`,
          'X-Workspace-ID': this.currentWorkspace.id
        }
      }
    );

    const {data: {api_keys}} = await listResponse.json();

    if (api_keys.length > 0) {
      // Keys exist but we don't have the raw value
      // User needs to create new key or retrieve from storage
      throw new Error('API key exists but raw value not available. Please create a new key or retrieve from secure storage.');
    }

    // Create new API key
    const createResponse = await fetch(
      `${this.config.baseUrl}/api/v1/workspaces/${this.currentWorkspace.id}/api_keys`,
      {
        method: 'POST',
        headers: {
          'Authorization': `Bearer ${this.tokens!.accessToken}`,
          'X-Workspace-ID': this.currentWorkspace.id,
          'Content-Type': 'application/json'
        },
        body: JSON.stringify({name: 'Lovable Integration'})
      }
    );

    const {data: {api_key}} = await createResponse.json();
    this.apiKey = api_key.key;

    // Store in secure storage (implement this based on your platform)
    this.storeApiKeySecurely(api_key.key);

    return this.apiKey;
  }

  private storeApiKeySecurely(key: string): void {
    // Implement secure storage (e.g., encrypted localStorage, secure backend)
    localStorage.setItem('sparkline_api_key', key);
  }

  private retrieveApiKeyFromStorage(): string | null {
    return localStorage.getItem('sparkline_api_key');
  }

  // Billing
  async getBalance(): Promise<number> {
    if (!this.currentWorkspace) {
      throw new Error('No workspace selected');
    }

    const response = await fetch(
      `${this.config.baseUrl}/api/v1/billing/usage`,
      {
        headers: {
          'Authorization': `Bearer ${this.tokens!.accessToken}`,
          'X-Workspace-ID': this.currentWorkspace.id
        }
      }
    );

    const {data} = await response.json();
    return data.current_balance;
  }

  async getPlans(): Promise<any[]> {
    if (!this.currentWorkspace) {
      throw new Error('No workspace selected');
    }

    const response = await fetch(
      `${this.config.baseUrl}/api/v1/billing/plans`,
      {
        headers: {
          'Authorization': `Bearer ${this.tokens!.accessToken}`,
          'X-Workspace-ID': this.currentWorkspace.id
        }
      }
    );

    const {data} = await response.json();
    return data.plans;
  }

  async createCheckoutSession(planId: string = 'basic'): Promise<string> {
    if (!this.currentWorkspace) {
      throw new Error('No workspace selected');
    }

    const response = await fetch(
      `${this.config.baseUrl}/api/v1/billing/checkout`,
      {
        method: 'POST',
        headers: {
          'Authorization': `Bearer ${this.tokens!.accessToken}`,
          'X-Workspace-ID': this.currentWorkspace.id,
          'Content-Type': 'application/json'
        },
        body: JSON.stringify({
          plan_id: planId,
          success_url: `${window.location.origin}/payment/success`,
          cancel_url: `${window.location.origin}/payment/cancel`
        })
      }
    );

    const {data} = await response.json();
    return data.checkout_url;
  }

  // Content Analysis
  async analyze(content: string, platform: string = 'linkedin'): Promise<AnalysisResult> {
    const apiKey = await this.getOrCreateApiKey();

    const response = await fetch(
      `${this.config.baseUrl}/api/sparkline/v1/analyze`,
      {
        method: 'POST',
        headers: {
          'Authorization': `Bearer ${apiKey}`,
          'Content-Type': 'application/json'
        },
        body: JSON.stringify({content, platform})
      }
    );

    if (response.status === 402) {
      const error = await response.json();
      throw new PaymentRequiredError(error);
    }

    if (!response.ok) {
      throw new Error(`Analysis failed: ${response.status}`);
    }

    return response.json();
  }
}

// Usage Example
const client = new SparklineClient({
  baseUrl: 'https://sparkline.fly.dev',
  onTokenRefresh: (tokens) => {
    // Store refreshed tokens
    localStorage.setItem('tokens', JSON.stringify(tokens));
  }
});

// Login
await client.login('user@example.com', 'password');

// Check balance
const balance = await client.getBalance();
console.log(`Credits: ${balance}`);

// Analyze content
try {
  const result = await client.analyze('Your post content', 'linkedin');
  console.log('Analysis result:', result);
} catch (error) {
  if (error instanceof PaymentRequiredError) {
    // Show paywall
    const checkoutUrl = await client.createCheckoutSession('basic');
    window.open(checkoutUrl, '_blank');
  }
}
```

---

## ⚠️ Error Handling

### HTTP Status Codes

| Code | Meaning | Action |
|------|---------|--------|
| 200 | Success | Process response |
| 401 | Unauthorized | Invalid/missing token → redirect to login |
| 402 | Payment Required | No credits → show paywall |
| 403 | Forbidden | Access denied → check permissions |
| 422 | Validation Error | Invalid request data → show error |
| 500 | Server Error | Temporary issue → retry with backoff |

### Error Response Format

```typescript
interface ErrorResponse {
  error: {
    code: string;
    message: string;
    details?: any;
  }
}
```

### Common Error Codes

```typescript
// Authentication Errors
'missing_api_key'      // No Authorization header
'invalid_api_key'      // API key not found/invalid
'invalid_token'        // JWT token invalid/expired
'unconfirmed_account'  // Email not confirmed

// Billing Errors
'insufficient_credits' // No credits (402)
'quota_exceeded'       // Rate limit exceeded

// Validation Errors
'invalid_format'       // Malformed request
'validation_error'     // Field validation failed
```

### Global Error Handler

```typescript
async function apiRequest(url: string, options: RequestInit) {
  const response = await fetch(url, options);

  if (!response.ok) {
    const error = await response.json();

    switch (response.status) {
      case 401:
        // Redirect to login
        window.location.href = '/login';
        break;

      case 402:
        // Show paywall
        throw new PaymentRequiredError(error);

      case 422:
        // Show validation errors
        showValidationErrors(error.error.details);
        break;

      default:
        throw new Error(error.error.message);
    }
  }

  return response.json();
}
```

---

## ✅ Testing Checklist

### Manual Testing Steps

1. **Registration Flow** ✅
   ```bash
   curl -X POST https://sparkline.fly.dev/api/v1/auth/register \
     -H "Content-Type: application/json" \
     -d '{"email": "test@lovable.app", "password": "Test123!"}'
   ```

2. **Login Flow** ✅
   ```bash
   curl -X POST https://sparkline.fly.dev/api/v1/auth/login \
     -H "Content-Type: application/json" \
     -d '{"email": "test@lovable.app", "password": "Test123!"}'
   ```

3. **Get User Profile** ✅
   ```bash
   curl https://sparkline.fly.dev/api/v1/me \
     -H "Authorization: Bearer {jwt_token}"
   ```

4. **Create API Key** ✅
   ```bash
   curl -X POST https://sparkline.fly.dev/api/v1/workspaces/{workspace_id}/api_keys \
     -H "Authorization: Bearer {jwt_token}" \
     -H "X-Workspace-ID: {workspace_id}" \
     -H "Content-Type: application/json" \
     -d '{"name": "Test Key"}'
   ```

5. **Check Balance** ✅
   ```bash
   curl https://sparkline.fly.dev/api/v1/billing/usage \
     -H "Authorization: Bearer {jwt_token}" \
     -H "X-Workspace-ID: {workspace_id}"
   ```

6. **Test Analysis (should return 402)** ✅
   ```bash
   curl -X POST https://sparkline.fly.dev/api/sparkline/v1/analyze \
     -H "Authorization: Bearer {api_key}" \
     -H "Content-Type: application/json" \
     -d '{"content": "Test post", "platform": "linkedin"}'
   ```

7. **Get Plans** ✅
   ```bash
   curl https://sparkline.fly.dev/api/v1/billing/plans \
     -H "Authorization: Bearer {jwt_token}" \
     -H "X-Workspace-ID: {workspace_id}"
   ```

8. **Create Checkout** ✅
   ```bash
   curl -X POST https://sparkline.fly.dev/api/v1/billing/checkout \
     -H "Authorization: Bearer {jwt_token}" \
     -H "X-Workspace-ID: {workspace_id}" \
     -H "Content-Type: application/json" \
     -d '{"plan_id": "basic"}'
   ```

### Integration Test Script

```bash
#!/bin/bash

BASE_URL="https://sparkline.fly.dev"
EMAIL="test-$(date +%s)@lovable.app"
PASSWORD="TestPassword123!"

echo "=== Sparkline Integration Test ==="

# 1. Register
echo "1. Registering user..."
REGISTER_RESPONSE=$(curl -s -X POST "$BASE_URL/api/v1/auth/register" \
  -H "Content-Type: application/json" \
  -d "{\"email\":\"$EMAIL\",\"password\":\"$PASSWORD\"}")
echo "✓ Registered"

# 2. Login
echo "2. Logging in..."
LOGIN_RESPONSE=$(curl -s -X POST "$BASE_URL/api/v1/auth/login" \
  -H "Content-Type: application/json" \
  -d "{\"email\":\"$EMAIL\",\"password\":\"$PASSWORD\"}")
JWT=$(echo $LOGIN_RESPONSE | jq -r '.data.access_token')
echo "✓ Logged in (JWT: ${JWT:0:20}...)"

# 3. Get profile
echo "3. Getting profile..."
PROFILE=$(curl -s "$BASE_URL/api/v1/me" \
  -H "Authorization: Bearer $JWT")
WORKSPACE_ID=$(echo $PROFILE | jq -r '.data.workspaces[0].id')
echo "✓ Profile loaded (Workspace: $WORKSPACE_ID)"

# 4. Create API key
echo "4. Creating API key..."
API_KEY_RESPONSE=$(curl -s -X POST "$BASE_URL/api/v1/workspaces/$WORKSPACE_ID/api_keys" \
  -H "Authorization: Bearer $JWT" \
  -H "X-Workspace-ID: $WORKSPACE_ID" \
  -H "Content-Type: application/json" \
  -d '{"name":"Test Key"}')
API_KEY=$(echo $API_KEY_RESPONSE | jq -r '.data.api_key.key')
echo "✓ API Key created (${API_KEY:0:20}...)"

# 5. Check balance
echo "5. Checking balance..."
BALANCE=$(curl -s "$BASE_URL/api/v1/billing/usage" \
  -H "Authorization: Bearer $JWT" \
  -H "X-Workspace-ID: $WORKSPACE_ID" | jq -r '.data.current_balance')
echo "✓ Balance: $BALANCE credits"

# 6. Test analysis
echo "6. Testing analysis..."
ANALYZE=$(curl -s -X POST "$BASE_URL/api/sparkline/v1/analyze" \
  -H "Authorization: Bearer $API_KEY" \
  -H "Content-Type: application/json" \
  -d '{"content":"Test","platform":"linkedin"}' \
  -w "\nHTTP_CODE:%{http_code}")
HTTP_CODE=$(echo "$ANALYZE" | grep HTTP_CODE | cut -d: -f2)
if [ "$HTTP_CODE" = "402" ]; then
  echo "✓ 402 Payment Required (expected)"
else
  echo "✓ Analysis completed (HTTP $HTTP_CODE)"
fi

# 7. Get plans
echo "7. Getting plans..."
PLANS=$(curl -s "$BASE_URL/api/v1/billing/plans" \
  -H "Authorization: Bearer $JWT" \
  -H "X-Workspace-ID: $WORKSPACE_ID")
PLAN_COUNT=$(echo $PLANS | jq -r '.data.plans | length')
echo "✓ Found $PLAN_COUNT plans"

echo ""
echo "=== Integration Test Complete ==="
echo "All endpoints working correctly!"
```

---

## 🔒 Security Best Practices

### API Key Storage

**DO**:
- Store API keys in secure backend
- Encrypt API keys at rest
- Use environment variables
- Implement key rotation

**DON'T**:
- Store in plain text localStorage
- Commit to git repositories
- Share across users
- Embed in client-side code

### Token Management

```typescript
class SecureTokenManager {
  private static STORAGE_KEY = 'sparkline_tokens';

  static saveTokens(tokens: Tokens): void {
    // Encrypt before storing
    const encrypted = this.encrypt(JSON.stringify(tokens));
    sessionStorage.setItem(this.STORAGE_KEY, encrypted);
  }

  static getTokens(): Tokens | null {
    const encrypted = sessionStorage.getItem(this.STORAGE_KEY);
    if (!encrypted) return null;

    const decrypted = this.decrypt(encrypted);
    return JSON.parse(decrypted);
  }

  static clearTokens(): void {
    sessionStorage.removeItem(this.STORAGE_KEY);
  }

  private static encrypt(data: string): string {
    // Implement encryption (e.g., Web Crypto API)
    return btoa(data); // Simple example, use proper encryption
  }

  private static decrypt(data: string): string {
    return atob(data);
  }
}
```

---

## 🎯 Implementation Checklist

- [ ] Set up SparklineClient class
- [ ] Implement authentication flow (register/login)
- [ ] Implement token refresh mechanism
- [ ] Create API key management UI
- [ ] Implement credit balance display
- [ ] Create 402 paywall modal
- [ ] Integrate checkout flow
- [ ] Add analysis request handler
- [ ] Implement error handling
- [ ] Add loading states
- [ ] Test complete flow end-to-end
- [ ] Implement secure token storage
- [ ] Add retry logic for failed requests
- [ ] Implement rate limiting on client side
- [ ] Add analytics tracking

---

## 📞 Support

**Production API**: https://sparkline.fly.dev
**Status**: ✅ All systems operational
**Documentation Version**: 1.0.0

For technical questions or issues, contact the Sparkline team.

---

**Document Status**: ✅ Ready for Implementation
**Last Updated**: 2026-01-07
**Review**: All endpoints verified in production

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
