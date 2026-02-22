# Lovable + Sparkline Auth Integration

**Status**: ✅ Ready to Implement
**Email System**: ✅ Production EU Mailgun (viral.expert)
**Auth API**: ✅ Implemented
**Date**: 2026-01-06

---

## 📋 Complete Authentication Flow

```
┌─────────────────────────────────────────────────────────────────┐
│                     LOVABLE FRONTEND                             │
│  (React/TypeScript @ https://*.lovableproject.com)              │
└────────────────────┬────────────────────────────────────────────┘
                     │
                     │ HTTPS + CORS
                     │
┌────────────────────▼────────────────────────────────────────────┐
│                  SPARKLINE BACKEND                               │
│         (Phoenix/Elixir @ https://sparkline.fly.dev)            │
│                                                                  │
│  ┌──────────────────────────────────────────────────────────┐  │
│  │  /api/v1/auth/*  (Public - No Auth Required)            │  │
│  ├──────────────────────────────────────────────────────────┤  │
│  │  POST /register      → Registrace + Confirmation Email   │  │
│  │  GET  /confirm       → Email Link Verification           │  │
│  │  POST /login         → JWT Token (access + refresh)      │  │
│  │  POST /refresh       → Token Refresh                     │  │
│  │  POST /forgot_password → Reset Email                     │  │
│  │  POST /reset_password  → New Password                    │  │
│  │  POST /logout        → Logout (auth required)            │  │
│  └──────────────────────────────────────────────────────────┘  │
│                                                                  │
│  ┌──────────────────────────────────────────────────────────┐  │
│  │  Mailgun EU (viral.expert)                              │  │
│  │  → Confirmation emails                                   │  │
│  │  → Password reset emails                                 │  │
│  └──────────────────────────────────────────────────────────┘  │
└──────────────────────────────────────────────────────────────────┘
```

---

## 🔐 Authentication Flow Scenarios

### 1️⃣ Sign Up Flow

```
User (Lovable)                  Sparkline API              Mailgun           Email
     │                               │                       │                │
     │ POST /api/v1/auth/register   │                       │                │
     ├──────────────────────────────►│                       │                │
     │ {email, password}             │                       │                │
     │                               │ Create user           │                │
     │                               │ Generate token        │                │
     │                               │                       │                │
     │                               │ POST /messages        │                │
     │                               ├──────────────────────►│                │
     │                               │                       │ Send email     │
     │                               │                       ├───────────────►│
     │                               │                       │                │
     │◄──────────────────────────────┤                       │                │
     │ 201: {user, message}          │                       │                │
     │ "Check your email"            │                       │                │
     │                               │                       │                │
     │                               │                       │  User clicks   │
     │                               │                       │  confirm link  │
     │                               │◄──────────────────────┴────────────────┤
     │ GET /api/v1/auth/confirm?token=xxx                    │                │
     ├──────────────────────────────►│                       │                │
     │                               │ Verify token          │                │
     │                               │ Activate account      │                │
     │◄──────────────────────────────┤                       │                │
     │ 200: Redirect to /login       │                       │                │
     │ "Email confirmed!"            │                       │                │
```

**Lovable Implementation**:

```typescript
// Sign Up Component
async function handleSignUp(email: string, password: string) {
  try {
    const response = await fetch('https://sparkline.fly.dev/api/v1/auth/register', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email, password })
    });

    if (response.ok) {
      const data = await response.json();
      // Show success message
      toast.success('Registration successful! Check your email to confirm.');
    } else {
      const error = await response.json();
      toast.error(error.error.message);
    }
  } catch (err) {
    toast.error('Network error. Please try again.');
  }
}
```

**Email Template** (automatic):
```
Subject: Confirm your Sparkline account

Hi there!

Click the link below to confirm your email address:
https://sparkline.fly.dev/api/v1/auth/confirm?token=ABC123XYZ

This link expires in 24 hours.

--
Sparkline Platform
```

---

### 2️⃣ Login Flow

```
User (Lovable)                  Sparkline API
     │                               │
     │ POST /api/v1/auth/login      │
     ├──────────────────────────────►│
     │ {email, password}             │
     │                               │ Verify credentials
     │                               │ Check email confirmed
     │                               │ Generate JWT tokens
     │                               │
     │◄──────────────────────────────┤
     │ 200: {                        │
     │   access_token,               │
     │   refresh_token,              │
     │   user: {id, email}           │
     │ }                             │
     │                               │
     │ Store tokens in localStorage  │
     │ Redirect to /dashboard        │
```

**Lovable Implementation**:

```typescript
// Login Component
async function handleLogin(email: string, password: string) {
  try {
    const response = await fetch('https://sparkline.fly.dev/api/v1/auth/login', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email, password })
    });

    if (response.ok) {
      const data = await response.json();

      // Store tokens
      localStorage.setItem('access_token', data.access_token);
      localStorage.setItem('refresh_token', data.refresh_token);
      localStorage.setItem('user', JSON.stringify(data.user));

      // Redirect to dashboard
      navigate('/dashboard');
    } else {
      const error = await response.json();

      if (error.error.code === 'email_not_confirmed') {
        toast.error('Please confirm your email first. Check your inbox.');
      } else {
        toast.error(error.error.message);
      }
    }
  } catch (err) {
    toast.error('Network error. Please try again.');
  }
}
```

---

### 3️⃣ Authenticated Requests

```
User (Lovable)                  Sparkline API
     │                               │
     │ GET /api/v1/analyze           │
     ├──────────────────────────────►│
     │ Authorization: Bearer <token> │
     │                               │ Verify JWT
     │                               │ Check expiration
     │                               │
     │◄──────────────────────────────┤
     │ 200: {analysis_result}        │
```

**Lovable Implementation**:

```typescript
// API Helper with Auto Token Refresh
async function authenticatedFetch(url: string, options: RequestInit = {}) {
  const token = localStorage.getItem('access_token');

  const response = await fetch(url, {
    ...options,
    headers: {
      ...options.headers,
      'Authorization': `Bearer ${token}`,
      'Content-Type': 'application/json'
    }
  });

  // Handle token expiration
  if (response.status === 401) {
    const refreshed = await refreshAccessToken();
    if (refreshed) {
      // Retry request with new token
      return authenticatedFetch(url, options);
    } else {
      // Redirect to login
      navigate('/login');
      throw new Error('Session expired. Please login again.');
    }
  }

  return response;
}

// Token Refresh
async function refreshAccessToken(): Promise<boolean> {
  const refreshToken = localStorage.getItem('refresh_token');

  try {
    const response = await fetch('https://sparkline.fly.dev/api/v1/auth/refresh', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ refresh_token: refreshToken })
    });

    if (response.ok) {
      const data = await response.json();
      localStorage.setItem('access_token', data.access_token);
      return true;
    }
  } catch (err) {
    console.error('Token refresh failed', err);
  }

  return false;
}
```

---

### 4️⃣ Password Reset Flow

```
User (Lovable)                  Sparkline API              Mailgun           Email
     │                               │                       │                │
     │ POST /api/v1/auth/            │                       │                │
     │      forgot_password          │                       │                │
     ├──────────────────────────────►│                       │                │
     │ {email}                       │                       │                │
     │                               │ Generate reset token  │                │
     │                               │                       │                │
     │                               │ POST /messages        │                │
     │                               ├──────────────────────►│                │
     │                               │                       │ Send email     │
     │                               │                       ├───────────────►│
     │                               │                       │                │
     │◄──────────────────────────────┤                       │                │
     │ 200: "Check your email"       │                       │                │
     │                               │                       │                │
     │                               │                       │  User clicks   │
     │                               │                       │  reset link    │
     │ Navigate to /reset-password?  │                       │                │
     │ token=XYZ                     │                       │                │
     │                               │                       │                │
     │ POST /api/v1/auth/            │                       │                │
     │      reset_password           │                       │                │
     ├──────────────────────────────►│                       │                │
     │ {token, new_password}         │                       │                │
     │                               │ Verify token          │                │
     │                               │ Update password       │                │
     │◄──────────────────────────────┤                       │                │
     │ 200: "Password updated"       │                       │                │
     │ Redirect to /login            │                       │                │
```

**Lovable Implementation**:

```typescript
// Forgot Password Component
async function handleForgotPassword(email: string) {
  try {
    const response = await fetch('https://sparkline.fly.dev/api/v1/auth/forgot_password', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email })
    });

    if (response.ok) {
      toast.success('Password reset email sent! Check your inbox.');
    }
  } catch (err) {
    toast.error('Network error. Please try again.');
  }
}

// Reset Password Component
async function handleResetPassword(token: string, newPassword: string) {
  try {
    const response = await fetch('https://sparkline.fly.dev/api/v1/auth/reset_password', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        token,
        password: newPassword
      })
    });

    if (response.ok) {
      toast.success('Password updated successfully!');
      navigate('/login');
    } else {
      const error = await response.json();
      toast.error(error.error.message);
    }
  } catch (err) {
    toast.error('Network error. Please try again.');
  }
}
```

---

## 📡 API Endpoints Reference

### Public Endpoints (No Auth Required)

| Method | Endpoint | Request Body | Response |
|--------|----------|--------------|----------|
| **POST** | `/api/v1/auth/register` | `{email, password}` | `201: {user, message}` |
| **GET** | `/api/v1/auth/confirm?token=xxx` | - | `200: Redirect to login` |
| **POST** | `/api/v1/auth/login` | `{email, password}` | `200: {access_token, refresh_token, user}` |
| **POST** | `/api/v1/auth/refresh` | `{refresh_token}` | `200: {access_token}` |
| **POST** | `/api/v1/auth/forgot_password` | `{email}` | `200: {message}` |
| **POST** | `/api/v1/auth/reset_password` | `{token, password}` | `200: {message}` |

### Authenticated Endpoints (JWT Required)

| Method | Endpoint | Headers | Response |
|--------|----------|---------|----------|
| **POST** | `/api/v1/auth/logout` | `Authorization: Bearer <token>` | `200: {message}` |
| **GET** | `/api/v1/me` | `Authorization: Bearer <token>` | `200: {user}` |

---

## 🔧 Implementation Checklist

### ✅ Backend (Sparkline) - DONE

- [x] Auth API endpoints implemented
- [x] Email system configured (Mailgun EU + viral.expert)
- [x] CORS configured for Lovable domains (`*.lovableproject.com`)
- [x] JWT authentication working
- [x] Email templates implemented

### 🚀 Frontend (Lovable) - TO DO

- [ ] **Sign Up Page**
  - [ ] Email + Password form
  - [ ] Call `/api/v1/auth/register`
  - [ ] Show "Check your email" message

- [ ] **Email Confirmation Handler**
  - [ ] Create `/confirm` route
  - [ ] Extract token from URL query
  - [ ] Call `/api/v1/auth/confirm?token=xxx`
  - [ ] Redirect to login on success

- [ ] **Login Page**
  - [ ] Email + Password form
  - [ ] Call `/api/v1/auth/login`
  - [ ] Store JWT tokens in localStorage
  - [ ] Redirect to dashboard

- [ ] **Forgot Password Page**
  - [ ] Email input form
  - [ ] Call `/api/v1/auth/forgot_password`
  - [ ] Show "Check your email" message

- [ ] **Reset Password Page**
  - [ ] Create `/reset-password` route
  - [ ] Extract token from URL query
  - [ ] New password form
  - [ ] Call `/api/v1/auth/reset_password`
  - [ ] Redirect to login on success

- [ ] **Auth Context/Store**
  - [ ] Token storage (localStorage)
  - [ ] Auto token refresh logic
  - [ ] Authenticated fetch wrapper
  - [ ] Logout function

- [ ] **Protected Routes**
  - [ ] Route guard component
  - [ ] Redirect to login if not authenticated
  - [ ] Auto-redirect to dashboard if already logged in

---

## 🎨 Lovable UI Components Example

### Sign Up Form

```typescript
import { useState } from 'react';
import { useNavigate } from 'react-router-dom';
import { toast } from 'sonner';

export function SignUpForm() {
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [loading, setLoading] = useState(false);
  const navigate = useNavigate();

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    setLoading(true);

    try {
      const response = await fetch('https://sparkline.fly.dev/api/v1/auth/register', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ email, password })
      });

      if (response.ok) {
        toast.success('Registration successful! Please check your email to confirm your account.');
        navigate('/check-email');
      } else {
        const error = await response.json();
        toast.error(error.error?.message || 'Registration failed');
      }
    } catch (err) {
      toast.error('Network error. Please try again.');
    } finally {
      setLoading(false);
    }
  };

  return (
    <div className="max-w-md mx-auto p-6">
      <h1 className="text-2xl font-bold mb-6">Sign Up</h1>

      <form onSubmit={handleSubmit} className="space-y-4">
        <div>
          <label htmlFor="email" className="block text-sm font-medium mb-2">
            Email
          </label>
          <input
            id="email"
            type="email"
            value={email}
            onChange={(e) => setEmail(e.target.value)}
            required
            className="w-full px-3 py-2 border rounded-lg"
            placeholder="you@example.com"
          />
        </div>

        <div>
          <label htmlFor="password" className="block text-sm font-medium mb-2">
            Password
          </label>
          <input
            id="password"
            type="password"
            value={password}
            onChange={(e) => setPassword(e.target.value)}
            required
            minLength={8}
            className="w-full px-3 py-2 border rounded-lg"
            placeholder="••••••••"
          />
        </div>

        <button
          type="submit"
          disabled={loading}
          className="w-full bg-blue-600 text-white py-2 rounded-lg hover:bg-blue-700 disabled:opacity-50"
        >
          {loading ? 'Signing up...' : 'Sign Up'}
        </button>
      </form>

      <p className="mt-4 text-center text-sm">
        Already have an account?{' '}
        <a href="/login" className="text-blue-600 hover:underline">
          Log in
        </a>
      </p>
    </div>
  );
}
```

---

## 🧪 Testing in Swagger UI

**Production Swagger**: https://sparkline.fly.dev/api/swaggerui

### Test Registration:
1. Open Swagger UI
2. Navigate to **Authentication** section
3. POST `/api/v1/auth/register`
4. Try it out with:
   ```json
   {
     "email": "test@example.com",
     "password": "SecurePass123!"
   }
   ```
5. Check email inbox for confirmation link

### Test Login:
1. After confirming email
2. POST `/api/v1/auth/login`
3. Use same credentials
4. Copy `access_token` from response
5. Click **Authorize** button (top right)
6. Paste token
7. Now all authenticated endpoints will work!

---

## 🔒 Security Considerations

✅ **Implemented**:
- JWT tokens (access + refresh)
- Email confirmation required
- Password reset with expiring tokens
- HTTPS only
- CORS configured for Lovable domains
- Rate limiting on auth endpoints

📝 **Recommended for Production**:
- Implement password strength requirements on frontend
- Add CAPTCHA on sign up/login (optional)
- Add account lockout after failed login attempts
- Set up monitoring for suspicious activity
- Configure CSP headers
- Add 2FA support (future enhancement)

---

## 📞 Support

**Backend Logs**: `flyctl logs -a sparkline`
**Mailgun Logs**: https://app.mailgun.com → Sending → Logs
**Swagger UI**: https://sparkline.fly.dev/api/swaggerui

**Email Configuration**:
- Domain: `viral.expert`
- Region: EU (`api.eu.mailgun.net`)
- From: `noreply@viral.expert`

---

**Ready to implement! 🚀**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
