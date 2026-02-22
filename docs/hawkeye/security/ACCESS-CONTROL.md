# Hawkeye Access Control Documentation

**Date**: 2025-12-25
**Version**: 1.0.0
**Classification**: Security Architecture

---

## 1. Authentication Architecture

### 1.1 API Authentication Methods

| Method | Use Case | Implementation |
|--------|----------|----------------|
| HMAC-SHA256 | Client SDK | Signature-based |
| Bearer Token | REST API | JWT/API Key |
| Session Cookie | Web Dashboard | Phoenix Sessions |

### 1.2 HMAC Signature Flow

```elixir
# Client-side signature generation
payload = Jason.encode!(body)
timestamp = System.os_time(:second) |> to_string()
signature_data = "#{timestamp}.#{payload}"
signature = :crypto.mac(:hmac, :sha256, secret, signature_data)
            |> Base.encode16(case: :lower)

# Server-side verification (ingestion/endpoint.ex)
defp valid_signature?(body, timestamp, signature, secret) do
  payload = Jason.encode!(body)
  expected = :crypto.mac(:hmac, :sha256, secret, "#{timestamp}.#{payload}")
             |> Base.encode16(case: :lower)
  Plug.Crypto.secure_compare(expected, signature)
end
```

### 1.3 Timestamp Validation

```elixir
# 5-minute window for request validity
@max_age_seconds 300

defp timestamp_valid?(timestamp) do
  current = System.os_time(:second)
  request_time = String.to_integer(timestamp)
  abs(current - request_time) <= @max_age_seconds
end
```

---

## 2. Authorization Model

### 2.1 Role-Based Access Control (RBAC)

| Role | Permissions | Scope |
|------|-------------|-------|
| System | Full access | All resources |
| Admin | Configuration + Read | Site-specific |
| Operator | Read + Export | Site-specific |
| API Client | Write events | Site-specific |
| Anonymous | None | N/A |

### 2.2 Permission Matrix

| Resource | System | Admin | Operator | API Client |
|----------|--------|-------|----------|------------|
| Visitor Sessions | CRUD | RUD | R | C |
| Configuration | CRUD | RU | R | - |
| Reports | CRUD | RU | R | - |
| Audit Logs | R | R | R | - |
| API Keys | CRUD | CRU | - | - |
| Compliance Settings | CRUD | RU | R | - |

Legend: C=Create, R=Read, U=Update, D=Delete

### 2.3 Scope Isolation

```
[Site A]               [Site B]
    │                      │
    ├── API Key A         ├── API Key B
    ├── Sessions A        ├── Sessions B
    ├── Config A          ├── Config B
    └── Data A            └── Data B
         │                      │
         └───── ISOLATED ───────┘
```

---

## 3. API Security

### 3.1 Request Authentication

```elixir
defmodule PrismaticWeb.Plugs.APIAuth do
  def call(conn, _opts) do
    with {:ok, site_id} <- get_site_id(conn),
         {:ok, signature} <- get_signature(conn),
         {:ok, timestamp} <- get_timestamp(conn),
         :ok <- verify_timestamp(timestamp),
         {:ok, secret} <- get_site_secret(site_id),
         :ok <- verify_signature(conn, timestamp, signature, secret) do
      assign(conn, :authenticated_site, site_id)
    else
      {:error, reason} ->
        conn
        |> put_status(:unauthorized)
        |> json(%{error: reason})
        |> halt()
    end
  end
end
```

### 3.2 Rate Limiting

| Limit Type | Threshold | Window | Action |
|------------|-----------|--------|--------|
| Per-IP | 100 req | 1 min | 429 + backoff |
| Per-Site | 1000 req | 1 min | 429 + alert |
| Per-Endpoint | 50 req | 1 min | 429 |
| Burst | 20 req | 1 sec | Delay |

### 3.3 Request Validation

```elixir
defmodule Ingestion.Validator do
  @max_body_size 1_000_000  # 1MB
  @required_fields [:event_type, :timestamp, :visitor_fingerprint]

  def validate(body) do
    with :ok <- check_size(body),
         :ok <- check_required_fields(body),
         :ok <- check_field_types(body),
         :ok <- check_field_lengths(body) do
      {:ok, sanitize(body)}
    end
  end
end
```

---

## 4. Session Security

### 4.1 Session Configuration

```elixir
# Phoenix session config
config :prismatic_web, PrismaticWeb.Endpoint,
  secret_key_base: System.get_env("SECRET_KEY_BASE"),
  session: [
    store: :cookie,
    key: "_hawkeye_session",
    signing_salt: System.get_env("SESSION_SIGNING_SALT"),
    same_site: "Strict",
    secure: true,  # HTTPS only
    http_only: true,
    max_age: 86400  # 24 hours
  ]
```

### 4.2 Session Lifecycle

| Event | Action | Logging |
|-------|--------|---------|
| Login | Create session, set cookie | YES |
| Activity | Touch timestamp | NO |
| Idle (30 min) | Warning prompt | YES |
| Idle (60 min) | Auto-logout | YES |
| Logout | Destroy session | YES |
| Suspicious | Force logout all | YES + Alert |

---

## 5. Secret Management

### 5.1 Environment Variables

| Secret | Source | Rotation |
|--------|--------|----------|
| DATABASE_URL | Fly.io secrets | Manual |
| SECRET_KEY_BASE | Fly.io secrets | Deployment |
| SESSION_SIGNING_SALT | Fly.io secrets | Manual |
| SITE_SECRETS | Fly.io secrets | On-demand |
| MEILISEARCH_KEY | Fly.io secrets | Manual |

### 5.2 Secret Access Pattern

```
[Application Start]
       ↓
[Load from Environment]
       ↓
[Validate Presence]
       ↓
[Store in Application Config]
       ↓
[Access via Application.get_env]
       ↓
[Never log or expose]
```

### 5.3 Secrets in Code

**PROHIBITED**:
```elixir
# NEVER do this
@secret "hardcoded_secret"
config :app, secret: "inline_secret"
```

**REQUIRED**:
```elixir
# Always use environment
config :app, secret: System.get_env("APP_SECRET")

# Or compile-time fetch
config :app, secret: {:system, "APP_SECRET"}
```

---

## 6. Network Access Control

### 6.1 Fly.io Private Networking

```
┌─────────────────────────────────────────────┐
│              Fly.io Private Network          │
│                                              │
│  ┌──────────┐    Private    ┌──────────┐   │
│  │ hawkeye  │───────────────│ hawkeye  │   │
│  │   app    │     DNS       │    db    │   │
│  └────┬─────┘               └──────────┘   │
│       │                                     │
└───────┼─────────────────────────────────────┘
        │ Public (443 only)
        ↓
   [Internet]
```

### 6.2 Firewall Rules

| Direction | Port | Source | Destination | Action |
|-----------|------|--------|-------------|--------|
| Inbound | 443 | Any | App | ALLOW |
| Inbound | * | Any | App | DENY |
| Internal | 5432 | App | DB | ALLOW |
| Internal | 6379 | App | Redis | ALLOW |
| Outbound | 443 | App | External APIs | ALLOW |

---

## 7. Audit & Monitoring

### 7.1 Access Logging

| Event | Fields Logged | Retention |
|-------|---------------|-----------|
| Authentication | user_id, timestamp, result, IP | 90 days |
| Authorization | user_id, resource, action, result | 90 days |
| Configuration Change | user_id, setting, old, new | 1 year |
| Data Access | user_id, visitor_id, fields | 90 days |

### 7.2 Alerting Rules

| Condition | Severity | Action |
|-----------|----------|--------|
| 5+ failed logins (1 min) | Medium | Alert + temporary block |
| Privilege escalation attempt | High | Alert + block + review |
| Unusual data access pattern | Medium | Alert + log |
| Configuration change | Info | Log + notification |

---

## 8. Implementation Checklist

### Authentication
- [x] HMAC signature verification
- [x] Timestamp validation (replay prevention)
- [x] Secure comparison (timing-safe)
- [x] TLS for all connections
- [ ] API key rotation mechanism
- [ ] Multi-factor authentication (future)

### Authorization
- [x] Role-based access control
- [x] Site-scoped isolation
- [x] Resource-level permissions
- [x] Rate limiting
- [ ] Attribute-based access control (future)

### Session Security
- [x] Secure cookie flags
- [x] Session timeout
- [x] CSRF protection
- [x] Same-site cookies
- [ ] Session binding to IP (optional)

### Secrets
- [x] Environment-based secrets
- [x] No hardcoded credentials
- [x] Fly.io secret management
- [ ] Automated rotation
- [ ] Vault integration (future)

---

## 9. Security Contacts

| Role | Responsibility |
|------|----------------|
| Security Lead | Overall security posture |
| DevOps | Infrastructure security |
| Development | Application security |
| Compliance | Regulatory requirements |

---

**Document Owner**: ARCHER SUPREME Protocol
**Last Review**: 2025-12-25
**Next Review**: 2026-03-25

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
