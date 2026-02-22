# LOVABLE BILLING API CONTRACT - STAGING ENVIRONMENT

**Environment**: STAGING (https://api.viral.expert)
**Generated**: 2026-01-13
**Purpose**: Complete backend contract extraction for Lovable frontend integration

---

## A) BACKEND BILLING FLOW: ENDPOINT INVENTORY

### Authentication Endpoints (Required First)
1. **POST** `/api/v1/auth/login` - Get JWT access token
2. **POST** `/api/v1/auth/refresh` - Refresh JWT token

### Core Billing Endpoints (JWT Required)
3. **GET** `/api/v1/credits/packages` - List available credit packages
4. **GET** `/api/v1/credits/balance` - Get current credit balance
5. **POST** `/api/v1/billing/checkout` - Create checkout session for payment

### Supporting Endpoints (JWT Required)
6. **GET** `/api/v1/billing/purchases` - Get purchase history
7. **GET** `/api/v1/billing/usage` - Get usage statistics
8. **GET** `/api/v1/billing/quota/analysis` - Check quota availability

---

## B) FRONTEND CONTRACT BLOCKS

### 1. Authentication - Login (Get JWT Token)

**Endpoint**: `POST https://api.viral.expert/api/v1/auth/login`

**Headers**:
```http
Content-Type: application/json
```

**Request Body**:
```json
{
  "user": {
    "email": "user@example.com",
    "password": "password123"
  }
}
```

**Success Response (201)**:
```json
{
  "access_token": "***REMOVED***",
  "refresh_token": "***REMOVED***",
  "user": {
    "id": "123e4567-e89b-12d3-a456-426614174000",
    "email": "user@example.com",
    "name": "John Doe"
  }
}
```

**Error Response (401)**:
```json
{
  "error": {
    "message": "Invalid email or password",
    "code": "invalid_credentials"
  }
}
```

### 2. Get Available Credit Packages

**Endpoint**: `GET https://api.viral.expert/api/v1/credits/packages`

**Headers**:
```http
Authorization: Bearer {JWT_TOKEN}
Content-Type: application/json
```

**Success Response (200)**:
```json
{
  "data": {
    "packages": [
      {
        "id": "starter",
        "name": "Starter Package",
        "credits": 49,
        "price_cents": 1900,
        "description": "Perfect for getting started with content analysis. Includes 49 analysis credits."
      },
      {
        "id": "pro",
        "name": "Pro Package",
        "credits": 119,
        "price_cents": 3900,
        "description": "Best value for regular users. Includes 119 analysis credits with priority support."
      }
    ]
  }
}
```

**Notes**:
- STAGING environment returns 49 credits for starter ($19), 119 credits for pro ($39)
- PRODUCTION would return different values (6 credits for starter, 25 for pro)

### 3. Check Credit Balance

**Endpoint**: `GET https://api.viral.expert/api/v1/credits/balance`

**Headers**:
```http
Authorization: Bearer {JWT_TOKEN}
Content-Type: application/json
```

**Success Response (200)**:
```json
{
  "data": {
    "balance": 49,
    "workspace_id": "123e4567-e89b-12d3-a456-426614174000",
    "last_transaction": {
      "type": "credit",
      "amount": 49,
      "timestamp": "2026-01-13T10:30:00Z"
    }
  }
}
```

### 4. Create Checkout Session (Core Purchase Flow)

**Endpoint**: `POST https://api.viral.expert/api/v1/billing/checkout`

**Headers**:
```http
Authorization: Bearer {JWT_TOKEN}
Content-Type: application/json
```

**Request Body**:
```json
{
  "package_id": "starter",
  "success_url": "https://app.lovable.com/billing/success",
  "cancel_url": "https://app.lovable.com/billing/cancel"
}
```

**Success Response (200)**:
```json
{
  "checkout_url": "https://test.checkout.dodopayments.com/buy/pdt_0NVgfw3xekACXtEBDfnWf?session=sess_Mn4CvZJXTI",
  "session_id": "sess_Mn4CvZJXTI",
  "product_id": "pdt_0NVgfw3xekACXtEBDfnWf",
  "package_id": "starter",
  "credits": 49,
  "price_cents": 1900
}
```

**Error Response (422) - Invalid Package**:
```json
{
  "error": {
    "code": "invalid_package",
    "message": "Invalid package identifier",
    "details": {
      "available_packages": ["starter", "pro"],
      "requested_package": "invalid_package_id"
    }
  }
}
```

### 5. Get Purchase History

**Endpoint**: `GET https://api.viral.expert/api/v1/billing/purchases`

**Headers**:
```http
Authorization: Bearer {JWT_TOKEN}
Content-Type: application/json
```

**Query Parameters** (optional):
- `limit`: Number of purchases to return (1-100, default: 10)
- `cursor`: Pagination cursor for next page

**Success Response (200)**:
```json
{
  "workspace_id": "123e4567-e89b-12d3-a456-426614174000",
  "purchases": [
    {
      "id": "pmt_abc123",
      "status": "credited",
      "created_at": "2026-01-13T10:30:00Z",
      "package": {
        "name": "Starter Package",
        "credits": 49,
        "price": 19.00,
        "currency": "USD"
      },
      "provider": "dodo"
    }
  ],
  "pagination": {
    "has_more": false,
    "next_cursor": null
  }
}
```

### 6. Check Quota Availability

**Endpoint**: `GET https://api.viral.expert/api/v1/billing/quota/analysis`

**Headers**:
```http
Authorization: Bearer {JWT_TOKEN}
Content-Type: application/json
```

**Success Response (200) - Within Quota**:
```json
{
  "status": "within_quota",
  "details": {
    "limit": 1000,
    "used": 10,
    "remaining": 49
  }
}
```

**Error Response (402) - Quota Exceeded**:
```json
{
  "status": "quota_exceeded",
  "details": {
    "limit": 1000,
    "used": 1000,
    "remaining": 0
  },
  "upgrade_url": "/billing/upgrade"
}
```

---

## C) SUPPORTED PACKAGE_ID VALUES (STAGING)

| Package ID | Credits | Price (USD) | Dodo Product ID |
|------------|---------|-------------|-----------------|
| `starter`  | 49      | $19.00      | pdt_0NVgfw3xekACXtEBDfnWf |
| `pro`      | 119     | $39.00      | pdt_0NW0UkePdYk623AZeRwpZ |

**IMPORTANT**: These are STAGING values. Production has different credit amounts.

---

## D) CSRF/AUTH RULES

### JWT Authentication
- **Required for**: All `/api/v1/billing/*` and `/api/v1/credits/*` endpoints
- **Header Format**: `Authorization: Bearer {JWT_TOKEN}`
- **Token Expiry**: 1 hour (use refresh endpoint before expiry)
- **CORS**: Preflight OPTIONS requests are automatically handled

### CSRF Protection
- **NOT REQUIRED** for API endpoints (JWT auth is sufficient)
- **Only used** for browser-based form submissions (HTML views)
- **API Pipeline**: Uses `:api` pipeline which does NOT include CSRF protection

### URL Requirements
- **success_url/cancel_url**: Can be absolute or relative URLs
- **No domain restrictions**: Any valid URL accepted
- **HTTPS preferred** but HTTP allowed in staging
- **Defaults provided**: If omitted, defaults to Sparkline's own URLs

---

## E) LOVABLE IMPLEMENTATION CHECKLIST

### 1. Initial Setup
- [ ] Store JWT token securely after login
- [ ] Set up axios/fetch interceptor for `Authorization: Bearer` header
- [ ] Handle token refresh before expiry (1 hour)
- [ ] Configure CORS-compatible requests

### 2. Checkout Flow Implementation
```javascript
// Step 1: Fetch available packages
const packagesResponse = await fetch('https://api.viral.expert/api/v1/credits/packages', {
  headers: {
    'Authorization': `Bearer ${jwtToken}`,
    'Content-Type': 'application/json'
  }
});
const { data } = await packagesResponse.json();

// Step 2: Create checkout session
const checkoutResponse = await fetch('https://api.viral.expert/api/v1/billing/checkout', {
  method: 'POST',
  headers: {
    'Authorization': `Bearer ${jwtToken}`,
    'Content-Type': 'application/json'
  },
  body: JSON.stringify({
    package_id: 'starter', // or 'pro'
    success_url: 'https://app.lovable.com/billing/success',
    cancel_url: 'https://app.lovable.com/billing/cancel'
  })
});
const checkoutData = await checkoutResponse.json();

// Step 3: Redirect to payment provider
window.location.href = checkoutData.checkout_url;
```

### 3. Post-Payment Verification
```javascript
// On success_url page load
// Step 1: Check credit balance
const balanceResponse = await fetch('https://api.viral.expert/api/v1/credits/balance', {
  headers: {
    'Authorization': `Bearer ${jwtToken}`,
    'Content-Type': 'application/json'
  }
});
const { data } = await balanceResponse.json();
console.log(`New balance: ${data.balance} credits`);

// Step 2: Optionally check purchase history
const purchasesResponse = await fetch('https://api.viral.expert/api/v1/billing/purchases?limit=1', {
  headers: {
    'Authorization': `Bearer ${jwtToken}`,
    'Content-Type': 'application/json'
  }
});
const purchaseData = await purchasesResponse.json();
```

### 4. Error Handling
```javascript
try {
  const response = await fetch(url, options);

  if (!response.ok) {
    const error = await response.json();

    switch(response.status) {
      case 401:
        // Token expired or invalid - trigger refresh or re-login
        await refreshToken();
        break;
      case 402:
        // Payment required - show upgrade prompt
        showUpgradePrompt();
        break;
      case 422:
        // Validation error - show error message
        showError(error.error.message);
        break;
      default:
        // Generic error handling
        console.error('API Error:', error);
    }
  }
} catch (err) {
  // Network or parsing error
  console.error('Request failed:', err);
}
```

### 5. Testing Credentials (Staging)
- Use Dodo test cards for payment testing
- Successful payments will add credits immediately
- Webhook processing happens asynchronously (usually within seconds)

### 6. Common Issues & Solutions

| Issue | Solution |
|-------|----------|
| 401 Unauthorized | Token expired - use refresh endpoint |
| CORS errors | OPTIONS preflight is handled automatically |
| Missing credits after payment | Check `/purchases` endpoint for status |
| Invalid package_id | Only 'starter' and 'pro' are valid |

---

## F) DEBUGGING & LOGGING

### Request Logging Template
```javascript
console.log('API Request:', {
  method: 'POST',
  url: 'https://api.viral.expert/api/v1/billing/checkout',
  headers: {
    'Authorization': 'Bearer [TOKEN_PREVIEW]...',
    'Content-Type': 'application/json'
  },
  body: {
    package_id: 'starter',
    success_url: 'https://app.lovable.com/billing/success',
    cancel_url: 'https://app.lovable.com/billing/cancel'
  }
});
```

### Response Logging Template
```javascript
console.log('API Response:', {
  status: 200,
  data: {
    checkout_url: 'https://test.checkout.dodopayments.com/...',
    session_id: 'sess_...',
    credits: 49,
    price_cents: 1900
  }
});
```

---

## CRITICAL NOTES

1. **JWT Required**: All billing endpoints require JWT authentication
2. **No CSRF Token**: API endpoints do NOT require CSRF tokens
3. **Package IDs**: Only 'starter' and 'pro' are valid in staging
4. **Credit Values**: Staging uses 49/119 credits (not production values)
5. **URL Flexibility**: success_url and cancel_url accept any valid URL
6. **Webhook Processing**: Credits are added via async webhook (usually < 5 seconds)
7. **Idempotency**: Payment webhooks are idempotent - safe to retry

---

**END OF CONTRACT EXTRACTION**

This document provides the complete, extracted backend contract for Lovable frontend integration.
All endpoints, request/response formats, and implementation details are based on actual code analysis.
No assumptions or redesigns - this is what exists NOW on staging.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
