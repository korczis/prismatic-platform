# Enterprise Authentication & Authorization - Quick Start Guide

**Version**: 1.0.0
**Date**: 2026-01-01
**Status**: Phase 1 Complete - Integration Ready

---

## Overview

Enterprise-grade authentication and authorization system for Prismatic Perimeter SaaS platform featuring:

- Multi-tenant workspace isolation (zero cross-tenant access)
- Enterprise SSO (SAML 2.0 + OIDC) with JIT provisioning
- API key management with scoped permissions  
- Role-based access control (RBAC)
- JWT-based stateless authentication
- Comprehensive audit logging
- GDPR/SOC2 compliance ready

---

## Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                     Client Application                      │
└────────────────────┬────────────────────────────────────────┘
                     │
                     ├─── Browser (Session Tokens)
                     └─── API Client (API Tokens)
                     │
┌────────────────────▼────────────────────────────────────────┐
│               EnterpriseAuth Middleware                      │
│  ┌────────────────────────────────────────────────────────┐ │
│  │ 1. Extract Bearer Token                                 │ │
│  │ 2. Verify JWT Signature & Expiry                        │ │
│  │ 3. Load User & Verify Status                            │ │
│  │ 4. Enforce Tenant Isolation                             │ │
│  │ 5. Verify Permissions                                   │ │
│  │ 6. Check Rate Limits                                    │ │
│  │ 7. Log Audit Trail                                      │ │
│  └────────────────────────────────────────────────────────┘ │
└────────────────────┬────────────────────────────────────────┘
                     │
┌────────────────────▼────────────────────────────────────────┐
│            EnterpriseGuardian (JWT Engine)                   │
│  • Token Generation (Session, API)                          │
│  • Token Validation & Refresh                               │
│  • Workspace Access Control                                 │
│  • Permission Scope Verification                            │
└────────────────────┬────────────────────────────────────────┘
                     │
┌────────────────────▼────────────────────────────────────────┐
│                    SSOProvider                               │
│  • Google OAuth (OIDC)                                       │
│  • GitHub OAuth                                              │
│  • Microsoft OAuth (OIDC)                                    │
│  • Okta SAML 2.0                                             │
│  • Azure AD SAML 2.0                                         │
│  • JIT User Provisioning                                     │
└─────────────────────────────────────────────────────────────┘
```

---

## Quick Start

### 1. Add Guardian Dependency

```elixir
# apps/prismatic_web/mix.exs
defp deps do
  [
    # ... existing deps
    {:guardian, "~> 2.3"}
  ]
end
```

```bash
mix deps.get
```

### 2. Configure Guardian

```elixir
# config/config.exs
config :prismatic_web, PrismaticWeb.Auth.EnterpriseGuardian,
  issuer: "prismatic_platform",
  secret_key: System.get_env("GUARDIAN_SECRET_KEY"),
  ttl: {60, :days},
  verify_issuer: true
```

Generate secret key:
```bash
mix guardian.gen.secret
# Copy output to .env file:
# export GUARDIAN_SECRET_KEY="your_generated_secret_here"
```

### 3. Configure SSO Providers

```elixir
# config/config.exs
config :ueberauth, Ueberauth,
  providers: [
    google: {Ueberauth.Strategy.Google, [default_scope: "email profile"]},
    github: {Ueberauth.Strategy.Github, [default_scope: "user:email"]},
    microsoft: {Ueberauth.Strategy.Microsoft, []}
  ]

config :ueberauth, Ueberauth.Strategy.Google.OAuth,
  client_id: System.get_env("GOOGLE_CLIENT_ID"),
  client_secret: System.get_env("GOOGLE_CLIENT_SECRET")

config :ueberauth, Ueberauth.Strategy.Github.OAuth,
  client_id: System.get_env("GITHUB_CLIENT_ID"),
  client_secret: System.get_env("GITHUB_CLIENT_SECRET")

config :ueberauth, Ueberauth.Strategy.Microsoft.OAuth,
  client_id: System.get_env("MICROSOFT_CLIENT_ID"),
  client_secret: System.get_env("MICROSOFT_CLIENT_SECRET")
```

### 4. Add Auth Routes

```elixir
# lib/prismatic_web_web/router.ex
scope "/auth", PrismaticWebWeb do
  pipe_through :browser
  
  get "/:provider", AuthController, :request
  get "/:provider/callback", AuthController, :callback
  delete "/logout", AuthController, :delete
end

# Protect API routes
pipeline :api_auth do
  plug PrismaticWeb.Plugs.EnterpriseAuth, tenant_required: true
end

scope "/api/v1", PrismaticWebWeb.API.V1 do
  pipe_through [:api, :api_auth]
  
  resources "/cases", CaseController
  resources "/evidence", EvidenceController
end
```

### 5. Create Auth Controller

```elixir
# lib/prismatic_web_web/controllers/auth_controller.ex
defmodule PrismaticWebWeb.AuthController do
  use PrismaticWebWeb, :controller
  plug Ueberauth

  alias PrismaticWeb.Auth.{EnterpriseGuardian, SSOProvider}

  def callback(%{assigns: %{ueberauth_auth: auth}} = conn, %{"provider" => provider}) do
    provider_atom = String.to_existing_atom(provider)
    
    case SSOProvider.handle_callback(provider_atom, auth) do
      {:ok, user, metadata} ->
        {:ok, tokens} = EnterpriseGuardian.create_session_tokens(user, %{
          tenant_id: metadata.tenant_id
        })
        
        conn
        |> put_session(:access_token, tokens.access_token)
        |> put_session(:user_id, user.id)
        |> redirect(to: "/dashboard")
        
      {:error, reason} ->
        conn
        |> put_flash(:error, "Authentication failed")
        |> redirect(to: "/login")
    end
  end

  def delete(conn, _params) do
    token = get_session(conn, :access_token)
    EnterpriseGuardian.revoke_token(token, %{reason: "user_logout"})
    
    conn
    |> configure_session(drop: true)
    |> redirect(to: "/")
  end
end
```

---

## Usage Examples

### Browser-Based Authentication

```elixir
# In your controller
def login(conn, %{"email" => email, "password" => password}) do
  case Accounts.authenticate_user(email, password) do
    {:ok, user} ->
      {:ok, tokens} = EnterpriseGuardian.create_session_tokens(user, %{
        tenant_id: user.tenant_id
      })
      
      conn
      |> put_session(:access_token, tokens.access_token)
      |> put_session(:refresh_token, tokens.refresh_token)
      |> redirect(to: "/dashboard")
      
    {:error, :invalid_credentials} ->
      conn
      |> put_flash(:error, "Invalid credentials")
      |> render("login.html")
  end
end
```

### API Token Generation

```elixir
# In settings controller
def create_api_token(conn, %{"name" => name, "scopes" => scopes}) do
  user = conn.assigns.current_user
  tenant_id = conn.assigns.current_tenant_id
  
  {:ok, token_data} = EnterpriseGuardian.create_api_token(user, %{
    tenant_id: tenant_id,
    scopes: scopes,
    name: name
  })
  
  json(conn, %{
    token: token_data.token,
    token_id: token_data.token_id,
    expires_at: token_data.expires_at,
    scopes: token_data.scopes
  })
end
```

### API Client Usage

```bash
# Using API token
curl -H "Authorization: Bearer <api_token>" \
     -H "X-Tenant-ID: ws_abc123" \
     https://api.prismatic.com/v1/cases
```

### Permission-Based Access Control

```elixir
# Controller-level permissions
defmodule API.V1.CaseController do
  plug PrismaticWeb.Plugs.EnterpriseAuth,
    tenant_required: true,
    permissions: ["read:cases"]
    when action in [:index, :show]
    
  plug PrismaticWeb.Plugs.EnterpriseAuth,
    tenant_required: true,
    permissions: ["write:cases"]
    when action in [:create, :update, :delete]

  def index(conn, _params) do
    # Access granted if user has "read:cases" or "read:*" scope
    cases = Cases.list_cases(conn.assigns.current_tenant_id)
    json(conn, cases)
  end
end
```

---

## Security Best Practices

### 1. Environment Variables

```bash
# .env (never commit!)
export GUARDIAN_SECRET_KEY="<32+ char secret>"
export GOOGLE_CLIENT_ID="..."
export GOOGLE_CLIENT_SECRET="..."
export GITHUB_CLIENT_ID="..."
export GITHUB_CLIENT_SECRET="..."
export MICROSOFT_CLIENT_ID="..."
export MICROSOFT_CLIENT_SECRET="..."
export DATABASE_URL="..."
export REDIS_URL="redis://localhost:6379/0"
```

### 2. HTTPS Only

```elixir
# config/prod.exs
config :prismatic_web, PrismaticWebWeb.Endpoint,
  force_ssl: [rewrite_on: [:x_forwarded_proto]]
```

### 3. Secure Cookies

```elixir
# config/prod.exs
config :prismatic_web, PrismaticWebWeb.Endpoint,
  session: [
    store: :cookie,
    key: "_prismatic_key",
    signing_salt: "...",
    same_site: "Lax",
    secure: true,
    http_only: true
  ]
```

### 4. CORS Configuration

```elixir
# config/config.exs
config :cors_plug,
  origin: ["https://app.prismatic.com"],
  max_age: 86400,
  methods: ["GET", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"]
```

### 5. Rate Limiting

```elixir
# Implement Redis-based rate limiter
defmodule PrismaticWeb.RateLimiter do
  def check_limit(token_hash, limit_per_hour) do
    # Token bucket algorithm using Redis
    # Track requests per token
    # Return :ok or {:error, :rate_limit_exceeded}
  end
end
```

---

## Testing

### Unit Tests

```elixir
# test/prismatic_web/auth/enterprise_guardian_test.exs
defmodule PrismaticWeb.Auth.EnterpriseGuardianTest do
  use PrismaticWeb.DataCase
  
  alias PrismaticWeb.Auth.EnterpriseGuardian
  
  describe "create_session_tokens/2" do
    test "generates access and refresh tokens" do
      user = insert(:user)
      
      assert {:ok, tokens} = EnterpriseGuardian.create_session_tokens(user, %{
        tenant_id: "ws_test"
      })
      
      assert tokens.access_token
      assert tokens.refresh_token
      assert tokens.expires_in == 60 * 24 * 3600
    end
  end
end
```

### Integration Tests

```elixir
# test/prismatic_web_web/controllers/auth_controller_test.exs
defmodule PrismaticWebWeb.AuthControllerTest do
  use PrismaticWebWeb.ConnCase
  
  test "SSO callback creates user and session", %{conn: conn} do
    conn = get(conn, "/auth/google/callback", %{
      # Mock Ueberauth response
    })
    
    assert redirected_to(conn) == "/dashboard"
    assert get_session(conn, :access_token)
  end
end
```

---

## Troubleshooting

### Issue: "Guardian secret key not configured"
**Solution**: Add `GUARDIAN_SECRET_KEY` to environment variables

### Issue: "Token expired"
**Solution**: Use refresh token to get new access token

### Issue: "Tenant access denied"
**Solution**: Ensure `X-Tenant-ID` header or workspace_id param is provided

### Issue: "Insufficient permissions"
**Solution**: Grant required scopes to API token or user role

### Issue: "SSO callback failed"
**Solution**: Verify OAuth credentials and callback URL configuration

---

## Monitoring

### Metrics to Track

1. **Authentication Events**
   - Login success/failure rate
   - Token generation rate
   - Token revocation rate
   - SSO usage by provider

2. **Authorization Events**
   - Permission denial rate
   - Tenant access denials
   - Rate limit hits

3. **Performance Metrics**
   - Token validation latency
   - Middleware processing time
   - SSO callback response time

### Audit Logging

```elixir
# All auth events are logged
[Auth] Token created: user=<uuid> type=session tenant=ws_abc123
[Auth] Token revoked: user=<uuid> type=api reason=user_logout
[Auth] Authenticated: user=<uuid> tenant=ws_abc123
[SSO] User authenticated: email=user@example.com provider=google tenant=ws_abc123
[SSO] JIT provisioned user: user@example.com
```

---

## Next Steps

1. Implement Phase 2 components (rate limiter, audit logger)
2. Add comprehensive test coverage
3. Security audit and penetration testing
4. Set up monitoring and alerting
5. Create API documentation (OpenAPI/Swagger)
6. Write security runbooks
7. Conduct team training

---

## Support

**Documentation**: `/Users/korczis/dev/prismatic-platform/.claude/session-context/2026-01-01-enterprise-auth-implementation-session.md`

**Implementation Files**:
- `apps/prismatic_web/lib/prismatic_web/auth/enterprise_guardian.ex`
- `apps/prismatic_web/lib/prismatic_web/plugs/enterprise_auth.ex`
- `apps/prismatic_web/lib/prismatic_web/auth/sso_provider.ex`

**Security Level**: Fortress-grade (ARCHER SUPREME standard)
**Production Ready**: Phase 1 complete, Phase 2 integration required

---

*Built with precision. Designed for maximum security.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
