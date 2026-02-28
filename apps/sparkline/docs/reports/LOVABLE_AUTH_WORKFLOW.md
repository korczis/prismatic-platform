# 🔐 Lovable + Sparkline Auth Workflow

**ANO, i s loginy to bude fungovat PŘÍMO z browseru bez edge function!**

---

## ✅ ANSWER: Edge Function POŘÁD NENÍ POTŘEBA

### Proč?

1. **Access token JDE v Authorization header** (browser to zvládne)
2. **CORS má credentials enabled** (cookies + tokens fungují)
3. **User tokens MUSÍ být v browseru** (jak jinak by se user autentizoval?)
4. **Edge function by jen předávala token** (žádná added value)

---

## 🔄 COMPLETE AUTH WORKFLOW

### 1️⃣ User Registration (První použití)

```javascript
// Lovable Frontend - Direct call z browseru
const registerUser = async (email, password) => {
  const response = await fetch(
    'https://sparkline.fly.dev/api/v1/auth/register',
    {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json'
      },
      credentials: 'include', // Allow cookies (CORS podporuje)
      body: JSON.stringify({
        user: {
          email: email,
          password: password
        }
      })
    }
  );

  const data = await response.json();

  // Response obsahuje:
  return {
    user: data.data.user,
    tokens: {
      access_token: data.data.tokens.access_token,   // ← ULOŽIT!
      refresh_token: data.data.tokens.refresh_token  // ← ULOŽIT!
    }
  };
};

// Použití
const { user, tokens } = await registerUser(
  'user@lovable.dev',
  'SecurePassword123!'
);

// ULOŽIT TOKENY (memory nebo sessionStorage)
sessionStorage.setItem('access_token', tokens.access_token);
sessionStorage.setItem('refresh_token', tokens.refresh_token);
```

### 2️⃣ User Login (Následující návštěvy)

```javascript
const loginUser = async (email, password) => {
  const response = await fetch(
    'https://sparkline.fly.dev/api/v1/auth/login',
    {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json'
      },
      credentials: 'include',
      body: JSON.stringify({
        email: email,
        password: password
      })
    }
  );

  const data = await response.json();

  return {
    user: data.data.user,
    tokens: data.data.tokens
  };
};

// Použití
const { user, tokens } = await loginUser(
  'user@lovable.dev',
  'SecurePassword123!'
);

// ULOŽIT TOKENY
sessionStorage.setItem('access_token', tokens.access_token);
sessionStorage.setItem('refresh_token', tokens.refresh_token);
```

### 3️⃣ Authenticated Analysis Request

```javascript
const analyzeContentAuthenticated = async (content, imageUrl) => {
  // ZÍSKAT TOKEN z storage
  const accessToken = sessionStorage.getItem('access_token');

  const response = await fetch(
    'https://sparkline.fly.dev/api/sparkline/v1/analyze',
    {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'Authorization': `Bearer ${accessToken}`  // ← BEARER TOKEN!
      },
      credentials: 'include',
      body: JSON.stringify({
        content: content,
        image_url: imageUrl,
        platform: 'instagram',
        interpret: true
      })
    }
  );

  if (response.status === 401) {
    // Token expired - refresh it!
    await refreshAccessToken();
    // Retry request...
  }

  return await response.json();
};
```

### 4️⃣ Token Refresh (když access token vyprší)

```javascript
const refreshAccessToken = async () => {
  const refreshToken = sessionStorage.getItem('refresh_token');

  const response = await fetch(
    'https://sparkline.fly.dev/api/v1/auth/refresh',
    {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json'
      },
      credentials: 'include',
      body: JSON.stringify({
        refresh_token: refreshToken
      })
    }
  );

  const data = await response.json();

  // UPDATE TOKENS
  sessionStorage.setItem('access_token', data.data.tokens.access_token);
  sessionStorage.setItem('refresh_token', data.data.tokens.refresh_token);

  return data.data.tokens.access_token;
};
```

### 5️⃣ Logout

```javascript
const logoutUser = async () => {
  await fetch('https://sparkline.fly.dev/api/v1/auth/logout', {
    method: 'POST',
    headers: {
      'Authorization': `Bearer ${sessionStorage.getItem('access_token')}`
    },
    credentials: 'include'
  });

  // CLEAR TOKENS
  sessionStorage.removeItem('access_token');
  sessionStorage.removeItem('refresh_token');
};
```

---

## 🔒 SECURITY - Browser Token Storage

### ✅ DOPORUČENÉ: sessionStorage nebo React State

```javascript
// OPTION 1: React State (best for SPA)
const [authTokens, setAuthTokens] = useState({
  accessToken: null,
  refreshToken: null
});

// OPTION 2: sessionStorage (persists přes reload)
sessionStorage.setItem('access_token', token);

// OPTION 3: httpOnly Cookie (nejbezpečnější)
// Server může poslat token v Set-Cookie header
// Browser automaticky posílá s každým requestem
// Frontend NEVIDÍ token (XSS protection)
```

### ❌ NEDOPORUČENÉ: localStorage

```javascript
// DON'T DO THIS! (XSS vulnerable)
localStorage.setItem('access_token', token);
```

**Proč?**
- localStorage persists navždy
- Accessible from any tab/window
- XSS attack může ukrást token
- sessionStorage je safer (per-tab, cleared on close)

---

## 🎯 COMPLETE REACT INTEGRATION

### Auth Context Provider

```typescript
import { createContext, useContext, useState, useEffect } from 'react';

interface AuthContextType {
  user: User | null;
  accessToken: string | null;
  login: (email: string, password: string) => Promise<void>;
  logout: () => Promise<void>;
  isAuthenticated: boolean;
}

const AuthContext = createContext<AuthContextType>(null);

export function AuthProvider({ children }) {
  const [user, setUser] = useState(null);
  const [accessToken, setAccessToken] = useState(null);

  // Load token on mount (from sessionStorage)
  useEffect(() => {
    const token = sessionStorage.getItem('access_token');
    if (token) {
      setAccessToken(token);
      // Optionally: verify token is still valid
    }
  }, []);

  const login = async (email: string, password: string) => {
    const response = await fetch(
      'https://sparkline.fly.dev/api/v1/auth/login',
      {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        credentials: 'include',
        body: JSON.stringify({ email, password })
      }
    );

    const data = await response.json();

    setUser(data.data.user);
    setAccessToken(data.data.tokens.access_token);

    // Persist to sessionStorage
    sessionStorage.setItem('access_token', data.data.tokens.access_token);
    sessionStorage.setItem('refresh_token', data.data.tokens.refresh_token);
  };

  const logout = async () => {
    if (accessToken) {
      await fetch('https://sparkline.fly.dev/api/v1/auth/logout', {
        method: 'POST',
        headers: { 'Authorization': `Bearer ${accessToken}` },
        credentials: 'include'
      });
    }

    setUser(null);
    setAccessToken(null);
    sessionStorage.clear();
  };

  return (
    <AuthContext.Provider value={{
      user,
      accessToken,
      login,
      logout,
      isAuthenticated: !!accessToken
    }}>
      {children}
    </AuthContext.Provider>
  );
}

export const useAuth = () => useContext(AuthContext);
```

### Using Auth in Components

```typescript
import { useAuth } from './AuthContext';

export function ContentAnalyzer() {
  const { accessToken, isAuthenticated } = useAuth();
  const [result, setResult] = useState(null);

  const analyzeContent = async (content: string, imageUrl?: string) => {
    // Automatically include auth token
    const response = await fetch(
      'https://sparkline.fly.dev/api/sparkline/v1/analyze',
      {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          ...(accessToken && { 'Authorization': `Bearer ${accessToken}` })
        },
        credentials: 'include',
        body: JSON.stringify({
          content,
          image_url: imageUrl,
          platform: 'instagram',
          interpret: true
        })
      }
    );

    const data = await response.json();
    setResult(data);
  };

  return (
    <div>
      {!isAuthenticated ? (
        <LoginForm />
      ) : (
        <AnalyzerForm onAnalyze={analyzeContent} />
      )}
    </div>
  );
}
```

---

## 🔐 CORS + CREDENTIALS

### Sparkline už má to nastavené!

```elixir
# lib/sparkline_web/plugs/cors.ex
defp put_cors_headers(conn, origin) do
  conn
  |> put_resp_header("access-control-allow-origin", origin)
  |> put_resp_header("access-control-allow-credentials", "true")  # ✅
  |> put_resp_header("access-control-allow-headers", "authorization, content-type, ...")
end
```

**Co to znamená:**
- ✅ Browser může posílat Authorization header
- ✅ Browser může posílat cookies
- ✅ Credentials fungují cross-origin
- ✅ Edge function NEPOTŘEBNÁ

---

## 📊 AUTH FLOW DIAGRAM

```
┌─────────────────────────────────────────────────────┐
│  Lovable Frontend (Browser)                         │
│  *.lovableproject.com                               │
├─────────────────────────────────────────────────────┤
│                                                      │
│  REGISTRATION/LOGIN:                                │
│  ────────────────────                               │
│  1. POST /api/v1/auth/login                         │
│     { email, password }                             │
│     ↓                                               │
│  2. Sparkline validates & returns tokens            │
│     { access_token, refresh_token }                 │
│     ↓                                               │
│  3. Store tokens in sessionStorage/React state      │
│                                                      │
│  ─────────────────────────────────────              │
│                                                      │
│  AUTHENTICATED REQUEST:                             │
│  ──────────────────────                             │
│  4. POST /api/sparkline/v1/analyze                  │
│     Headers: Authorization: Bearer <access_token>   │
│     Body: { content, image_url, platform }          │
│     ↓                                               │
│  5. Sparkline validates JWT token                   │
│     ↓                                               │
│  6. Returns analysis results                        │
│                                                      │
│  ─────────────────────────────────────              │
│                                                      │
│  TOKEN EXPIRED (401):                               │
│  ────────────────────                               │
│  7. POST /api/v1/auth/refresh                       │
│     { refresh_token }                               │
│     ↓                                               │
│  8. Get new access_token                            │
│     ↓                                               │
│  9. Retry original request                          │
│                                                      │
└─────────────────────────────────────────────────────┘

ALL FROM BROWSER! NO EDGE FUNCTION! ✅
```

---

## 🚨 PROČ EDGE FUNCTION NEPOMŮŽE

### ❌ "Ale co schovávání tokenu?"

**User access token MUSÍ být v browseru!**

```
┌──────────────────────────────────────────────────────┐
│  Edge Function Scenario:                             │
├──────────────────────────────────────────────────────┤
│  Browser → Edge Function → Sparkline                 │
│                                                       │
│  Problem:                                            │
│  - Edge function needs token to call Sparkline      │
│  - Where does edge function GET the token?          │
│    → From browser! (user must be logged in)         │
│  - So token is STILL in browser!                    │
│                                                       │
│  Edge function just adds:                            │
│  ❌ Extra latency (+50-200ms)                        │
│  ❌ Extra complexity (maintain edge code)            │
│  ❌ Extra cost (edge function invocations)           │
│  ✅ NO security benefit!                             │
└──────────────────────────────────────────────────────┘
```

**Edge function dává smysl jen pro:**
- Service-to-service API keys (Lovable backend → 3rd party)
- Server-side secrets (DB credentials, API secrets)

**User access tokens:**
- MUSÍ být v browseru (user se autentizuje)
- Direct call je jednodušší a rychlejší

---

## 🎯 RECOMMENDATION

### ✅ CO DĚLAT (Direct Browser Call):

```typescript
// 1. Login → Get tokens
const { tokens } = await login(email, password);

// 2. Store in sessionStorage
sessionStorage.setItem('access_token', tokens.access_token);

// 3. Include in every request
fetch('https://sparkline.fly.dev/api/sparkline/v1/analyze', {
  headers: {
    'Authorization': `Bearer ${sessionStorage.getItem('access_token')}`
  }
});
```

**Benefits:**
- ✅ Simple implementation
- ✅ Fast (no extra hop)
- ✅ Easy debugging (see requests in DevTools)
- ✅ Standard OAuth2 flow

### ❌ CO NEDĚLAT (Edge Function):

```typescript
// DON'T DO THIS!
fetch('https://lovable-edge.com/proxy/sparkline', {
  // Edge function just forwards to Sparkline
  // Adds latency, complexity, cost
  // NO security benefit!
});
```

---

## 📝 TOKEN EXPIRY HANDLING

### Auto-Refresh Pattern

```typescript
const makeAuthenticatedRequest = async (url, options) => {
  let accessToken = sessionStorage.getItem('access_token');

  const response = await fetch(url, {
    ...options,
    headers: {
      ...options.headers,
      'Authorization': `Bearer ${accessToken}`
    }
  });

  // Token expired?
  if (response.status === 401) {
    // Refresh token
    const refreshToken = sessionStorage.getItem('refresh_token');
    const refreshResponse = await fetch(
      'https://sparkline.fly.dev/api/v1/auth/refresh',
      {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ refresh_token: refreshToken })
      }
    );

    const { tokens } = await refreshResponse.json();
    sessionStorage.setItem('access_token', tokens.access_token);

    // Retry original request with new token
    return fetch(url, {
      ...options,
      headers: {
        ...options.headers,
        'Authorization': `Bearer ${tokens.access_token}`
      }
    });
  }

  return response;
};

// Usage (automatic refresh!)
const result = await makeAuthenticatedRequest(
  'https://sparkline.fly.dev/api/sparkline/v1/analyze',
  {
    method: 'POST',
    body: JSON.stringify({ content: "..." })
  }
);
```

---

## ✅ FINAL ANSWER

### Pro Lovable team:

> **"I když zapojíte uživatele a loginy, edge function POŘÁD NENÍ POTŘEBA! User access tokeny MUSÍ být v browseru (jak jinak by se user autentizoval?). Použijte standardní OAuth2 flow: login → get access_token → include v Authorization header. CORS podporuje credentials, takže browser může posílat Bearer tokens přímo. Edge function by jen předávala token, což žádnou security nepřidá, ale přidá latenci a komplexitu."**

---

## 🔗 API ENDPOINTS

| Endpoint | Auth Required | Description |
|----------|---------------|-------------|
| `POST /api/v1/auth/register` | ❌ No | Register new user |
| `POST /api/v1/auth/login` | ❌ No | Login & get tokens |
| `POST /api/v1/auth/refresh` | ❌ No (needs refresh_token) | Refresh access token |
| `POST /api/v1/auth/logout` | ✅ Yes (Bearer) | Logout & invalidate tokens |
| `POST /api/sparkline/v1/analyze` | ⚠️ Optional* | Content analysis |

*Currently public for testing, může být secured později

---

**TL;DR**: User tokens ⊂ Browser. Direct call > Edge function. Simple > Complex. Fast > Slow. ✅

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
