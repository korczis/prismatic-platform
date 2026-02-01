+++
title = "Prismatic Auth"
weight = 16
[extra]
icon = "lock"
color = "red"
description = "Authentication, authorization, and role-based access control (RBAC)"
category = "Security"
files = "340"
status = "Production"
port = "N/A"
+++

## Overview

Prismatic Auth provides the platform's authentication and authorization infrastructure, implementing role-based access control (RBAC), API key management, session handling, and fine-grained permission enforcement. It secures access to the [Prismatic Web](/apps/prismatic-web/) dashboards, [Prismatic API](/apps/prismatic-api/) endpoints, and internal service-to-service communication.

Security is not bolted on -- it is foundational. Every request to every endpoint passes through the Auth pipeline, and the NO MERCY doctrine demands zero tolerance for authorization bypasses or privilege escalation.

## Key Features

### Role-Based Access Control (RBAC)

```elixir
# Define roles with permissions
defmodule PrismaticAuth.Roles do
  def roles do
    %{
      admin: %{
        permissions: [:all],
        description: "Full platform access"
      },
      analyst: %{
        permissions: [
          :osint_query, :osint_read,
          :perimeter_read, :perimeter_scan,
          :report_create, :report_read,
          :dashboard_access
        ],
        description: "Intelligence analyst with query and reporting access"
      },
      viewer: %{
        permissions: [:dashboard_access, :report_read, :osint_read],
        description: "Read-only access to dashboards and reports"
      },
      api_consumer: %{
        permissions: [:api_access, :osint_query],
        description: "Programmatic API access only"
      }
    }
  end
end
```

### Permission Checking

```elixir
# Check permission in a controller
defmodule PrismaticWeb.PerimeterController do
  use PrismaticWeb, :controller

  plug PrismaticAuth.Plugs.RequirePermission, :perimeter_scan when action in [:scan]
  plug PrismaticAuth.Plugs.RequirePermission, :perimeter_read when action in [:index, :show]

  def scan(conn, %{"domain" => domain}) do
    # Only reachable if user has :perimeter_scan permission
    {:ok, result} = PrismaticPerimeter.discover(domain)
    render(conn, :scan, result: result)
  end
end

# Programmatic permission check
case PrismaticAuth.authorize(user, :perimeter_scan) do
  :ok -> proceed_with_scan()
  {:error, :forbidden} -> deny_access()
end
```

### API Key Management

```elixir
# Create API key for programmatic access
{:ok, api_key} = PrismaticAuth.create_api_key(user,
  name: "CI Pipeline Key",
  permissions: [:api_access, :osint_query],
  expires_at: ~U[2025-12-31 23:59:59Z],
  rate_limit: 1000  # requests per hour
)
# => %{key: "***REMOVED***", name: "CI Pipeline Key", ...}

# Validate API key from request
case PrismaticAuth.validate_api_key(api_key_string) do
  {:ok, %{user: user, permissions: permissions}} ->
    assign(conn, :current_user, user)
  {:error, :expired} ->
    send_resp(conn, 401, "API key expired")
  {:error, :invalid} ->
    send_resp(conn, 401, "Invalid API key")
end

# Revoke API key
:ok = PrismaticAuth.revoke_api_key(api_key_id)

# List active API keys
{:ok, keys} = PrismaticAuth.list_api_keys(user)
```

### Session Management

```elixir
# Authentication flow
{:ok, session} = PrismaticAuth.authenticate(email, password)
# => %{token: "...", user: %{...}, expires_at: ~U[...]}

# Session validation (Plug pipeline)
defmodule PrismaticAuth.Plugs.RequireAuth do
  def call(conn, _opts) do
    case PrismaticAuth.validate_session(conn) do
      {:ok, user} -> assign(conn, :current_user, user)
      {:error, _} -> halt_unauthorized(conn)
    end
  end
end

# Token refresh
{:ok, new_session} = PrismaticAuth.refresh_session(refresh_token)
```

### Audit Logging

Every authentication and authorization event is logged for compliance:

```elixir
# Automatic audit trail
# => %{
#   event: :login_success,
#   user_id: "user_123",
#   ip: "1.2.3.4",
#   timestamp: ~U[2024-03-20 10:15:00Z],
#   details: %{method: :password, mfa: true}
# }
```

## Architecture

```
Request → API Auth Plug → Session Validation → Permission Check → Controller
              ↓                                       ↓
         API Key Check                          RBAC Enforcement
              ↓                                       ↓
         Rate Limiting                          Audit Logging
```

### Auth Pipeline

```
PrismaticAuth
├── Plugs
│   ├── RequireAuth          # Session/token validation
│   ├── RequirePermission    # RBAC permission enforcement
│   ├── APIAuth              # API key validation
│   └── RateLimiter          # Per-key rate limiting
├── RBAC
│   ├── Roles                # Role definitions
│   ├── Permissions          # Permission catalog
│   └── PolicyEngine         # Attribute-based access control
├── Sessions
│   ├── TokenManager         # JWT token lifecycle
│   ├── SessionStore         # Session persistence
│   └── RefreshManager       # Token refresh handling
├── APIKeys
│   ├── KeyManager           # Key CRUD operations
│   └── KeyValidator         # Key validation and rate limiting
└── Audit
    ├── EventLogger          # Structured audit logging
    └── ComplianceReporter   # GDPR/NIS2 compliance reports
```

## Dependencies

| Application | Relationship |
|-------------|-------------|
| [Prismatic Web](/apps/prismatic-web/) | Dashboard authentication |
| [Prismatic API](/apps/prismatic-api/) | API endpoint authorization |
| [Prismatic Storage](/apps/prismatic-storage/) | Session and key persistence |
| [Prismatic Telemetry](/apps/prismatic-telemetry/) | Auth event metrics |
| [Prismatic Compliance](/apps/prismatic-compliance/) | Audit log compliance reporting |

## Security Measures

| Measure | Implementation |
|---------|---------------|
| **Password Hashing** | bcrypt with cost factor 12 |
| **Token Signing** | HMAC-SHA256 with rotating keys |
| **Rate Limiting** | Per-user and per-API-key limits |
| **Brute Force Protection** | Account lockout after 5 failed attempts |
| **Session Timeout** | Configurable idle timeout (default 30 min) |
| **MFA Support** | TOTP-based two-factor authentication |
| **Audit Trail** | Immutable log of all auth events |

## Related Agents

- **blue-auth-sentinel** - Authentication boundary monitoring ([Blue Team](/teams/blue/))
- **security-auditor** - Periodic access review and permission audit

## Production Status

**Status**: Production Core - Security Critical
**Authentication**: Password + API Key + MFA
**Authorization**: RBAC with 4 default roles
**API Keys**: Full lifecycle management with rate limiting
**Audit Coverage**: 100% of auth events logged
