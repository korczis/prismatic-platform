# Lovable ↔ Sparkline Authentication Guide (v1 – Frozen)

**Production API**: https://sparkline.fly.dev
**Swagger UI**: https://sparkline.fly.dev/api/swaggerui
**Version**: 1.0.0 (Contract Frozen)
**Last Updated**: 2026-01-06

---

## 1️⃣ OVERVIEW

The Sparkline backend provides a complete authentication system with JWT tokens. The authentication flow enforces email confirmation before allowing login.

### Authentication Flows
1. **Sign Up**: Creates user account, returns JWT tokens (but login blocked until confirmation)
2. **Email Confirmation**: User must click link in email to confirm account
3. **Login**: Only works after email confirmation
4. **Logout**: Invalidates current JWT tokens
5. **Forgot Password**: Sends reset link via email
6. **Reset Password**: Updates password using token from email

### Responsibilities

**Lovable Frontend**:
- Collect user credentials
- Store JWT tokens in localStorage
- Include tokens in API requests
- Handle authentication errors
- Redirect based on auth state

**Sparkline Backend**:
- Validate credentials
- Generate/validate JWT tokens
- Send confirmation/reset emails
- Enforce email confirmation
- Manage user sessions

### Key Security Behaviors
- **Email confirmation is MANDATORY** before login
- Unconfirmed users receive HTTP 403 with error code `email_not_confirmed`
- Forgot password always returns HTTP 200 (anti-enumeration)
- Reset tokens are single-use and expire
- JWT access tokens expire after 15 minutes
- Refresh tokens can be used to get new access tokens

---

## 2️⃣ SIGN UP FLOW

### Endpoint
```
POST /api/v1/auth/register
Content-Type: application/json
```

### Request Format

The API accepts **BOTH** nested and flat formats for better compatibility:

**Option 1: Nested Format** (Original)
```json
{
  "user": {
    "email": "user@example.com",
    "password": "SecurePass123!"
  }
}
```

**Option 2: Flat Format** (Lovable-friendly)
```json
{
  "email": "user@example.com",
  "password": "SecurePass123!"
}
```

### Success Response (201 Created)
```json
{
  "data": {
    "user": {
      "id": "user_123",
      "email": "user@example.com",
      "confirmed_at": null,  // ⚠️ Note: null until email confirmed
      "created_at": "2025-01-06T12:00:00Z"
    },
    "workspace": {
      "id": "ws_456",
      "name": "user@example.com's Workspace",
      "slug": "user-workspace",
      "subscription_plan": "free",
      "trial_ends_at": "2025-01-20T12:00:00Z"
    },
    "tokens": {
      "access_token": "***REMOVED***",
      "refresh_token": "***REMOVED***",
      "token_type": "Bearer",
      "expires_in": 900
    }
  }
}
```

### Error Response (422 Unprocessable Entity)
```json
{
  "error": {
    "code": "validation_error",
    "message": "Email has already been taken",
    "details": {
      "email": ["has already been taken"]
    }
  }
}
```

### Frontend Implementation

**⚠️ IMPORTANT**: After signup, the user is NOT automatically logged in. They must confirm their email first.

```typescript
async function signUp(email: string, password: string) {
  const response = await fetch('https://sparkline.fly.dev/api/v1/auth/register', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ email, password }) // Flat format
  });

  if (response.ok) {
    const data = await response.json();

    // ⚠️ DO NOT store tokens or redirect to app yet!
    // User must confirm email first

    // Show success message
    showMessage('Please check your email to confirm your account');

    // Redirect to confirmation pending page
    window.location.href = '/auth/confirm-pending';
  } else {
    const error = await response.json();
    showError(error.error.message);
  }
}
```

---

## 3️⃣ EMAIL CONFIRMATION FLOW

### Email Contents

After registration, the user receives an email with a confirmation link:

```
Subject: Confirm your Sparkline account

Please confirm your account by clicking the link below:

https://sparkline.fly.dev/api/v1/auth/confirm?token=CONFIRMATION_TOKEN

If you didn't create an account, please ignore this email.
```

### Confirmation Endpoint
```
GET /api/v1/auth/confirm?token=CONFIRMATION_TOKEN
```

### Success Response (200 OK)
```json
{
  "message": "Email confirmed successfully"
}
```

### Error Response (404 Not Found)
```json
{
  "error": {
    "code": "not_found",
    "message": "Resource not found"
  }
}
```

### Recommended Frontend Implementation

Create a `/confirm` route in Lovable that handles the confirmation:

```typescript
// Route: /confirm?token=CONFIRMATION_TOKEN

async function confirmEmail() {
  const params = new URLSearchParams(window.location.search);
  const token = params.get('token');

  if (!token) {
    showError('Invalid confirmation link');
    return;
  }

  // Show loading state
  setLoading(true);

  try {
    const response = await fetch(`https://sparkline.fly.dev/api/v1/auth/confirm?token=${token}`);

    if (response.ok) {
      showSuccess('Email confirmed! You can now log in.');
      setTimeout(() => {
        window.location.href = '/auth/login';
      }, 2000);
    } else {
      showError('Invalid or expired confirmation link');
    }
  } finally {
    setLoading(false);
  }
}
```

### UX States

1. **Loading**: Show spinner while confirming
2. **Success**: Show success message, redirect to login
3. **Error**: Show error, provide link to request new confirmation

---

## 4️⃣ LOGIN FLOW

### Endpoint
```
POST /api/v1/auth/login
Content-Type: application/json
```

### Request
```json
{
  "email": "user@example.com",
  "password": "SecurePass123!"
}
```

### Success Response (200 OK)
```json
{
  "data": {
    "user": {
      "id": "user_123",
      "email": "user@example.com",
      "confirmed_at": "2025-01-06T12:00:00Z",
      "created_at": "2025-01-06T11:00:00Z"
    },
    "tokens": {
      "access_token": "***REMOVED***",
      "refresh_token": "***REMOVED***",
      "token_type": "Bearer",
      "expires_in": 900
    }
  }
}
```

### Error Responses

**Email Not Confirmed (403 Forbidden)**
```json
{
  "error": {
    "code": "email_not_confirmed",
    "message": "Please confirm your email address before logging in"
  }
}
```

**Invalid Credentials (401 Unauthorized)**
```json
{
  "error": {
    "code": "invalid_credentials",
    "message": "Invalid email or password"
  }
}
```

**Account Locked (423 Locked)**
```json
{
  "error": {
    "code": "account_locked",
    "message": "Account is locked due to too many failed attempts"
  }
}
```

### Frontend Implementation

```typescript
async function login(email: string, password: string) {
  const response = await fetch('https://sparkline.fly.dev/api/v1/auth/login', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ email, password })
  });

  if (response.ok) {
    const data = await response.json();

    // Store tokens
    localStorage.setItem('access_token', data.data.tokens.access_token);
    localStorage.setItem('refresh_token', data.data.tokens.refresh_token);
    localStorage.setItem('user', JSON.stringify(data.data.user));

    // Redirect to app
    window.location.href = '/app';
  } else if (response.status === 403) {
    const error = await response.json();
    if (error.error.code === 'email_not_confirmed') {
      // Special handling for unconfirmed email
      showError('Please confirm your email before logging in');
      showResendConfirmationButton(email);
    }
  } else {
    const error = await response.json();
    showError(error.error.message);
  }
}
```

---

## 5️⃣ LOGOUT FLOW

### Endpoint
```
POST /api/v1/auth/logout
Authorization: Bearer ACCESS_TOKEN
```

### Success Response (200 OK)
```json
{
  "message": "Successfully logged out"
}
```

### Frontend Implementation

```typescript
async function logout() {
  const accessToken = localStorage.getItem('access_token');

  // Call logout endpoint (optional, but recommended)
  try {
    await fetch('https://sparkline.fly.dev/api/v1/auth/logout', {
      method: 'POST',
      headers: {
        'Authorization': `Bearer ${accessToken}`
      }
    });
  } catch (error) {
    // Even if API call fails, clear local state
    console.error('Logout API failed:', error);
  }

  // Clear all stored data
  localStorage.removeItem('access_token');
  localStorage.removeItem('refresh_token');
  localStorage.removeItem('user');

  // Clear any app state
  clearAppState();

  // Redirect to login
  window.location.href = '/auth/login';
}
```

---

## 6️⃣ FORGOT PASSWORD FLOW

### Endpoint
```
POST /api/v1/auth/forgot_password
Content-Type: application/json
```

### Request
```json
{
  "email": "user@example.com"
}
```

### Response (ALWAYS 200 OK)
```json
{
  "message": "If your email is in our system, you will receive password reset instructions shortly"
}
```

**⚠️ Security Note**: This endpoint ALWAYS returns 200 OK to prevent email enumeration attacks.

### Email Contents

If the email exists, user receives:

```
Subject: Reset your Sparkline password

Click the link below to reset your password:

https://your-lovable-app.com/auth/reset-password?token=RESET_TOKEN

This link will expire in 1 hour.

If you didn't request this, please ignore this email.
```

### Frontend Implementation

```typescript
async function forgotPassword(email: string) {
  const response = await fetch('https://sparkline.fly.dev/api/v1/auth/forgot_password', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ email })
  });

  // Always succeeds
  const data = await response.json();

  // Always show the same message
  showSuccess('If your email is registered, you will receive reset instructions');

  // Optionally redirect
  setTimeout(() => {
    window.location.href = '/auth/login';
  }, 3000);
}
```

---

## 7️⃣ RESET PASSWORD FLOW

### Endpoint
```
POST /api/v1/auth/reset_password
Content-Type: application/json
```

### Request
```json
{
  "token": "RESET_TOKEN_FROM_EMAIL",
  "password": "NewSecurePass456!"
}
```

### Success Response (200 OK)
```json
{
  "message": "Password reset successfully"
}
```

### Error Responses

**Invalid Token (404 Not Found)**
```json
{
  "error": {
    "code": "not_found",
    "message": "Resource not found"
  }
}
```

**Validation Error (422 Unprocessable Entity)**
```json
{
  "error": {
    "code": "validation_error",
    "message": "Validation failed",
    "details": {
      "password": ["should be at least 8 character(s)"]
    }
  }
}
```

### Frontend Implementation

Create a `/auth/reset-password` route:

```typescript
// Route: /auth/reset-password?token=RESET_TOKEN

async function resetPassword(newPassword: string) {
  const params = new URLSearchParams(window.location.search);
  const token = params.get('token');

  if (!token) {
    showError('Invalid reset link');
    return;
  }

  const response = await fetch('https://sparkline.fly.dev/api/v1/auth/reset_password', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      token: token,
      password: newPassword
    })
  });

  if (response.ok) {
    showSuccess('Password reset successfully! You can now log in.');
    setTimeout(() => {
      window.location.href = '/auth/login';
    }, 2000);
  } else {
    const error = await response.json();
    if (response.status === 404) {
      showError('Reset link is invalid or expired');
    } else {
      showError(error.error.message);
    }
  }
}
```

---

## 8️⃣ PROTECTED ROUTES & TOKEN MANAGEMENT

### Using JWT Tokens

Include the access token in the Authorization header for all protected endpoints:

```typescript
async function makeAuthenticatedRequest(url: string, options: RequestInit = {}) {
  const accessToken = localStorage.getItem('access_token');

  if (!accessToken) {
    // Redirect to login if no token
    window.location.href = '/auth/login';
    return;
  }

  const response = await fetch(url, {
    ...options,
    headers: {
      ...options.headers,
      'Authorization': `Bearer ${accessToken}`,
      'Content-Type': 'application/json'
    }
  });

  if (response.status === 401) {
    // Token expired or invalid
    await refreshTokenOrLogout();
    // Retry request with new token
    return makeAuthenticatedRequest(url, options);
  }

  return response;
}
```

### Get Current User
```
GET /api/v1/me
Authorization: Bearer ACCESS_TOKEN
```

**Response:**
```json
{
  "data": {
    "user": {
      "id": "user_123",
      "email": "user@example.com",
      "confirmed_at": "2025-01-06T12:00:00Z",
      "created_at": "2025-01-06T11:00:00Z"
    }
  }
}
```

### Token Refresh
```
POST /api/v1/auth/refresh
Content-Type: application/json
```

**Request:**
```json
{
  "refresh_token": "REFRESH_TOKEN"
}
```

**Response:**
```json
{
  "data": {
    "tokens": {
      "access_token": "NEW_ACCESS_TOKEN",
      "refresh_token": "NEW_REFRESH_TOKEN",
      "token_type": "Bearer",
      "expires_in": 900
    }
  }
}
```

### Auto-Refresh Implementation

```typescript
async function refreshTokenOrLogout() {
  const refreshToken = localStorage.getItem('refresh_token');

  if (!refreshToken) {
    logout();
    return;
  }

  try {
    const response = await fetch('https://sparkline.fly.dev/api/v1/auth/refresh', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ refresh_token: refreshToken })
    });

    if (response.ok) {
      const data = await response.json();
      localStorage.setItem('access_token', data.data.tokens.access_token);
      localStorage.setItem('refresh_token', data.data.tokens.refresh_token);
    } else {
      logout();
    }
  } catch (error) {
    logout();
  }
}
```

---

## 9️⃣ ERROR HANDLING

### Standard Error Response Format

All API errors follow this format:

```json
{
  "error": {
    "code": "error_code",
    "message": "Human readable message",
    "details": {  // Optional
      "field": ["error details"]
    }
  }
}
```

### Common Error Codes

| Code | HTTP Status | Description |
|------|-------------|-------------|
| `validation_error` | 422 | Request validation failed |
| `invalid_credentials` | 401 | Wrong email or password |
| `email_not_confirmed` | 403 | Email not confirmed yet |
| `invalid_token` | 401 | JWT token invalid/expired |
| `account_locked` | 423 | Too many failed attempts |
| `not_found` | 404 | Resource not found |
| `unauthorized` | 401 | Authentication required |
| `forbidden` | 403 | Access denied |

### Error Handler

```typescript
function handleApiError(response: Response, error: any) {
  switch (response.status) {
    case 401:
      if (error.error.code === 'invalid_token') {
        // Try to refresh token
        refreshTokenOrLogout();
      } else {
        showError('Invalid credentials');
      }
      break;

    case 403:
      if (error.error.code === 'email_not_confirmed') {
        showError('Please confirm your email first');
        showResendConfirmationOption();
      } else {
        showError('Access denied');
      }
      break;

    case 422:
      // Show validation errors
      if (error.error.details) {
        Object.entries(error.error.details).forEach(([field, errors]) => {
          showFieldError(field, errors[0]);
        });
      } else {
        showError(error.error.message);
      }
      break;

    case 423:
      showError('Account locked. Please try again later.');
      break;

    default:
      showError(error.error.message || 'An error occurred');
  }
}
```

---

## 🔟 TYPESCRIPT REFERENCE

### Types

```typescript
// API Types
interface AuthTokens {
  access_token: string;
  refresh_token: string;
  token_type: 'Bearer';
  expires_in: number;
}

interface User {
  id: string;
  email: string;
  confirmed_at: string | null;
  created_at: string;
}

interface Workspace {
  id: string;
  name: string;
  slug: string;
  subscription_plan: string;
  trial_ends_at: string;
}

interface ApiError {
  error: {
    code: string;
    message: string;
    details?: Record<string, string[]>;
  };
}

// Request Types
interface RegisterRequest {
  email: string;
  password: string;
}

interface LoginRequest {
  email: string;
  password: string;
}

interface ForgotPasswordRequest {
  email: string;
}

interface ResetPasswordRequest {
  token: string;
  password: string;
}

interface RefreshTokenRequest {
  refresh_token: string;
}

// Response Types
interface RegisterResponse {
  data: {
    user: User;
    workspace: Workspace;
    tokens: AuthTokens;
  };
}

interface LoginResponse {
  data: {
    user: User;
    tokens: AuthTokens;
  };
}

interface RefreshResponse {
  data: {
    tokens: AuthTokens;
  };
}

interface MessageResponse {
  message: string;
}
```

### API Client Class

```typescript
class SparklineAuthClient {
  private baseUrl = 'https://sparkline.fly.dev/api/v1';

  async register(email: string, password: string): Promise<RegisterResponse> {
    const response = await fetch(`${this.baseUrl}/auth/register`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email, password })
    });

    if (!response.ok) {
      throw await response.json();
    }

    return response.json();
  }

  async login(email: string, password: string): Promise<LoginResponse> {
    const response = await fetch(`${this.baseUrl}/auth/login`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email, password })
    });

    if (!response.ok) {
      throw await response.json();
    }

    return response.json();
  }

  async logout(): Promise<void> {
    const token = this.getAccessToken();
    if (!token) return;

    await fetch(`${this.baseUrl}/auth/logout`, {
      method: 'POST',
      headers: {
        'Authorization': `Bearer ${token}`
      }
    });

    this.clearTokens();
  }

  async forgotPassword(email: string): Promise<MessageResponse> {
    const response = await fetch(`${this.baseUrl}/auth/forgot_password`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email })
    });

    return response.json();
  }

  async resetPassword(token: string, password: string): Promise<MessageResponse> {
    const response = await fetch(`${this.baseUrl}/auth/reset_password`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ token, password })
    });

    if (!response.ok) {
      throw await response.json();
    }

    return response.json();
  }

  async refreshToken(): Promise<AuthTokens> {
    const refreshToken = this.getRefreshToken();
    if (!refreshToken) {
      throw new Error('No refresh token');
    }

    const response = await fetch(`${this.baseUrl}/auth/refresh`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ refresh_token: refreshToken })
    });

    if (!response.ok) {
      throw await response.json();
    }

    const data = await response.json();
    this.storeTokens(data.data.tokens);
    return data.data.tokens;
  }

  async getCurrentUser(): Promise<User> {
    const response = await this.authenticatedRequest(`${this.baseUrl}/me`);
    const data = await response.json();
    return data.data.user;
  }

  private async authenticatedRequest(url: string, options: RequestInit = {}): Promise<Response> {
    const token = this.getAccessToken();
    if (!token) {
      throw new Error('Not authenticated');
    }

    const response = await fetch(url, {
      ...options,
      headers: {
        ...options.headers,
        'Authorization': `Bearer ${token}`,
        'Content-Type': 'application/json'
      }
    });

    if (response.status === 401) {
      // Try to refresh
      await this.refreshToken();
      // Retry with new token
      return this.authenticatedRequest(url, options);
    }

    return response;
  }

  private storeTokens(tokens: AuthTokens): void {
    localStorage.setItem('access_token', tokens.access_token);
    localStorage.setItem('refresh_token', tokens.refresh_token);
  }

  private clearTokens(): void {
    localStorage.removeItem('access_token');
    localStorage.removeItem('refresh_token');
    localStorage.removeItem('user');
  }

  private getAccessToken(): string | null {
    return localStorage.getItem('access_token');
  }

  private getRefreshToken(): string | null {
    return localStorage.getItem('refresh_token');
  }
}

// Export singleton instance
export const authClient = new SparklineAuthClient();
```

### React Hooks (Optional)

```typescript
import { createContext, useContext, useState, useEffect, ReactNode } from 'react';
import { authClient } from './SparklineAuthClient';

interface AuthContextType {
  user: User | null;
  isLoading: boolean;
  login: (email: string, password: string) => Promise<void>;
  register: (email: string, password: string) => Promise<void>;
  logout: () => Promise<void>;
  refreshUser: () => Promise<void>;
}

const AuthContext = createContext<AuthContextType | undefined>(undefined);

export function AuthProvider({ children }: { children: ReactNode }) {
  const [user, setUser] = useState<User | null>(null);
  const [isLoading, setIsLoading] = useState(true);

  useEffect(() => {
    // Check if user is logged in on mount
    const token = localStorage.getItem('access_token');
    if (token) {
      authClient.getCurrentUser()
        .then(setUser)
        .catch(() => setUser(null))
        .finally(() => setIsLoading(false));
    } else {
      setIsLoading(false);
    }
  }, []);

  const login = async (email: string, password: string) => {
    const response = await authClient.login(email, password);
    localStorage.setItem('user', JSON.stringify(response.data.user));
    setUser(response.data.user);
  };

  const register = async (email: string, password: string) => {
    await authClient.register(email, password);
    // Don't set user - they need to confirm email first
  };

  const logout = async () => {
    await authClient.logout();
    setUser(null);
  };

  const refreshUser = async () => {
    const user = await authClient.getCurrentUser();
    setUser(user);
  };

  return (
    <AuthContext.Provider value={{
      user,
      isLoading,
      login,
      register,
      logout,
      refreshUser
    }}>
      {children}
    </AuthContext.Provider>
  );
}

export function useAuth() {
  const context = useContext(AuthContext);
  if (context === undefined) {
    throw new Error('useAuth must be used within AuthProvider');
  }
  return context;
}
```

---

## 1️⃣1️⃣ TESTING CHECKLIST

### Manual Test Scenarios

#### ✅ Sign Up Flow
1. Sign up with new email
2. Verify tokens are returned but user can't access app
3. Check email received
4. Try to sign up with same email (should fail)
5. Try weak password (should fail)

#### ✅ Email Confirmation
1. Click confirmation link from email
2. Verify success message
3. Try invalid token (should show error)
4. Try expired token (should show error)
5. Try to use token twice (should fail)

#### ✅ Login Flow
1. Login with confirmed account (should succeed)
2. Login with unconfirmed account (should show "confirm email" error)
3. Login with wrong password (should show "invalid credentials")
4. Login with non-existent email (should show "invalid credentials")
5. Try 5+ failed attempts (account should lock)

#### ✅ Token Management
1. Access protected route with valid token
2. Access protected route with expired token (should refresh)
3. Access protected route with invalid token (should redirect to login)
4. Refresh token flow
5. Logout invalidates tokens

#### ✅ Password Reset
1. Request reset for valid email
2. Request reset for invalid email (should still show success)
3. Click reset link from email
4. Try with invalid token
5. Try with expired token
6. Successfully reset password
7. Login with new password

### Common Pitfalls to Avoid

❌ **DON'T** automatically log users in after registration
✅ **DO** require email confirmation first

❌ **DON'T** show different messages for valid/invalid emails in forgot password
✅ **DO** always show the same success message

❌ **DON'T** store tokens if login fails due to unconfirmed email
✅ **DO** show clear message about email confirmation requirement

❌ **DON'T** forget to handle 401 responses in authenticated requests
✅ **DO** implement automatic token refresh

❌ **DON'T** keep tokens after logout
✅ **DO** clear all stored auth data

### Security Considerations

1. **Always use HTTPS** in production
2. **Store tokens in localStorage** (or sessionStorage for higher security)
3. **Never log tokens** to console in production
4. **Implement token refresh** to maintain sessions
5. **Clear tokens on logout** from both client and server
6. **Handle all error codes** appropriately
7. **Prevent timing attacks** by showing generic messages
8. **Validate email format** on frontend before API call
9. **Enforce strong passwords** (min 8 chars)
10. **Rate limit auth endpoints** (backend handles this)

---

## 📋 Quick Reference

### Endpoints Summary

| Flow | Method | Endpoint | Auth Required |
|------|--------|----------|---------------|
| Register | POST | `/api/v1/auth/register` | No |
| Login | POST | `/api/v1/auth/login` | No |
| Logout | POST | `/api/v1/auth/logout` | Yes |
| Refresh Token | POST | `/api/v1/auth/refresh` | No |
| Forgot Password | POST | `/api/v1/auth/forgot_password` | No |
| Reset Password | POST | `/api/v1/auth/reset_password` | No |
| Confirm Email | GET | `/api/v1/auth/confirm` | No |
| Get Current User | GET | `/api/v1/me` | Yes |

### Token Lifetimes

- **Access Token**: 15 minutes
- **Refresh Token**: 30 days
- **Password Reset Token**: 1 hour
- **Email Confirmation Token**: 7 days

### Required Headers

**For authenticated requests:**
```
Authorization: Bearer ACCESS_TOKEN
Content-Type: application/json
```

**For public endpoints:**
```
Content-Type: application/json
```

---

## 🚀 Implementation Priority

1. **Phase 1: Core Auth** (Day 1)
   - Sign up page
   - Login page
   - Token storage
   - Basic auth context

2. **Phase 2: Email Flows** (Day 2)
   - Email confirmation handler
   - Forgot password page
   - Reset password page
   - Confirmation pending UI

3. **Phase 3: Token Management** (Day 3)
   - Auto refresh implementation
   - 401 handling
   - Protected route wrapper
   - Logout cleanup

4. **Phase 4: Polish** (Day 4)
   - Error handling
   - Loading states
   - Success messages
   - Retry mechanisms

---

## 📞 Support

- **Swagger UI**: https://sparkline.fly.dev/api/swaggerui
- **API Status**: https://sparkline.fly.dev/health
- **Test Endpoints**: Available in Swagger UI for development

---

**Document Version**: 1.0.0
**Contract Status**: FROZEN
**Last Updated**: 2026-01-06
**Backend Version**: Sparkline v1.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
