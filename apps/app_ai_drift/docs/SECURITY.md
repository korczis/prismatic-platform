# AI Drift Security Documentation

## Overview

AI Drift implements comprehensive production-grade security for on-premise deployment with multiple layers of protection:

1. **API Authentication** - Token-based authentication with API keys
2. **Rate Limiting** - Token bucket algorithm to prevent DDoS
3. **Role-Based Access Control (RBAC)** - Granular permission management
4. **Audit Logging** - Complete activity tracking for compliance
5. **Secure Configuration** - Environment-based secret management

## Authentication

### API Key Authentication

AI Drift uses Bearer token authentication for all API endpoints.

#### Configuration

Set API keys via environment variable:

```bash
# Format: key:user:tenant:scopes
export AI_DRIFT_API_KEYS="key1:user1:tenant1:read|write,key2:user2:tenant2:admin"

# Or for single key
export AI_DRIFT_API_KEYS="prod-key-abc123:system:default:read|write|admin"
```

#### Usage

Include the API key in requests:

```bash
# Using Bearer token
curl -H "Authorization: Bearer ***REMOVED***" https://api.example.com/api/v1/events

# Or using X-API-Key header
curl -H "X-API-Key: ***REMOVED***" https://api.example.com/api/v1/events
```

#### Token Blacklisting

Revoked tokens are stored in an ETS table for instant rejection:

```elixir
# Blacklist a token programmatically
:ets.insert(:ai_drift_token_blacklist, {"compromised-key", true})
```

## Rate Limiting

### Token Bucket Algorithm

Each client gets a token bucket with:
- **Refill Rate**: Configurable requests per minute (default: 60)
- **Burst Size**: Maximum burst capacity (default: 10)
- **Key Types**: IP-based, User-based, or Combined

### Configuration

Configure in router pipelines:

```elixir
# Standard rate limit
plug(AiDriftWeb.Plugs.RateLimiter,
  requests_per_minute: 60,
  burst_size: 10,
  key_type: :combined
)

# High-rate endpoints
plug(AiDriftWeb.Plugs.RateLimiter,
  requests_per_minute: 300,
  burst_size: 50,
  key_type: :combined
)
```

### Rate Limit Headers

Responses include rate limit information:

```
X-RateLimit-Limit: 60
X-RateLimit-Remaining: 45
X-RateLimit-Reset: 1706547840
Retry-After: 30 (only on 429 responses)
```

### Whitelisting

Whitelist trusted IPs or users:

```elixir
plug(AiDriftWeb.Plugs.RateLimiter,
  whitelist: ["192.168.1.100", "trusted-service"]
)
```

## Role-Based Access Control (RBAC)

### Roles

| Role | Description | Key Permissions |
|------|-------------|-----------------|
| **Admin** | Full system access | All permissions |
| **Operator** | Operational management | Read/write events, manage alerts |
| **Analyst** | Data analysis | Read data, execute analysis, create baselines |
| **Auditor** | Compliance monitoring | Read audit logs, export reports |
| **Viewer** | Read-only access | View all data, no modifications |

### Permission Model

Permissions are action-based and resource-specific:

```elixir
# Check generic permission
RBAC.authorize(user_context, :read_events)

# Check resource-specific permission
RBAC.authorize_resource(user_context, "events", :write)

# Enforce with exception on failure
RBAC.enforce!(user_context, :execute_analysis)
```

### Resource Permissions

| Resource | Read | Write | Delete | Execute |
|----------|------|-------|--------|---------|
| events | Viewer+ | Operator+ | Admin | - |
| detections | Viewer+ | Analyst+ | Admin | - |
| baselines | Viewer+ | Analyst+ | Admin | - |
| alerts | Viewer+ | Operator+ | Admin | - |
| governance | Viewer+ | Admin | Admin | Admin |
| audit_logs | Auditor+ | System Only | - | - |
| analytics | Viewer+ | - | - | Analyst+ |
| configuration | Admin | Admin | Admin | - |

## Audit Logging

### Logged Events

All significant actions are logged:

- API calls (endpoint, user, response time)
- Authentication attempts (success/failure)
- Authorization checks (granted/denied)
- Data access (entity type, ID)
- Configuration changes (setting, old/new values)
- Drift detections (system, magnitude)
- Alerts triggered (type, severity)

### Log Entry Structure

```elixir
%{
  event_type: :api_call,
  timestamp: ~U[2024-01-28 10:30:00Z],
  user: "analyst-1",
  tenant_id: "tenant-abc",
  ip_address: "192.168.1.100",
  action: "create_events",
  resource: "events",
  result: :success,
  response_code: 200,
  response_time_ms: 45,
  metadata: %{event_count: 10}
}
```

### Querying Audit Logs

```elixir
# Query logs with filters
{:ok, logs} = AuditLogger.query_logs(%{
  event_type: :api_call,
  user: "analyst-1",
  start_time: ~U[2024-01-28 00:00:00Z],
  end_time: ~U[2024-01-28 23:59:59Z]
})
```

### Compliance Features

- **Immutable logs** - Entries cannot be modified after creation
- **Automatic retention** - Configurable retention periods
- **Sensitive data masking** - Passwords, tokens redacted
- **Export capabilities** - CSV/JSON export for auditors

## Secure Configuration

### Environment Variables

All sensitive configuration uses environment variables:

```bash
# Required in production
export AI_DRIFT_DATABASE_URL="postgres://user:pass@host/db"
export AI_DRIFT_API_KEYS="prod-key:system:default:admin"

# Optional security settings
export AI_DRIFT_REQUIRE_AUTH="true"  # Default: true in prod
export AI_DRIFT_RATE_LIMITING="true" # Default: true
export AI_DRIFT_AUDIT_LOGGING="true" # Default: true

# Rate limiting configuration
export AI_DRIFT_RATE_LIMIT_RPM="60"  # Requests per minute
export AI_DRIFT_RATE_LIMIT_BURST="10" # Burst capacity
```

### Configuration Loading

Configuration is loaded from environment with sensible defaults:

```elixir
# config/ai_drift.exs
config :ai_drift,
  require_auth: System.get_env("AI_DRIFT_REQUIRE_AUTH") != "false",
  api_keys: System.get_env("AI_DRIFT_API_KEYS"),
  database_url: System.get_env("AI_DRIFT_DATABASE_URL")
```

### Production Requirements

In production environment:
- Authentication is mandatory
- Rate limiting is enabled
- Audit logging is active
- Database URL must be provided
- API keys must be configured

## Security Best Practices

### 1. API Key Management

- **Rotate keys regularly** (recommended: monthly)
- **Use unique keys per service/user**
- **Store keys securely** (use secret management tools)
- **Monitor key usage** via audit logs
- **Blacklist compromised keys immediately**

### 2. Rate Limiting Tuning

- **Start conservative** (low limits, increase as needed)
- **Monitor 429 responses** to detect legitimate overuse
- **Whitelist internal services** carefully
- **Use different limits** for different endpoints
- **Implement backoff** in client applications

### 3. RBAC Implementation

- **Principle of least privilege** - Grant minimum required permissions
- **Regular access reviews** - Audit user roles quarterly
- **Separation of duties** - Split critical operations across roles
- **Time-based access** - Implement temporary elevated permissions
- **Multi-factor authentication** - Require for admin roles

### 4. Audit Log Management

- **Centralized logging** - Ship logs to SIEM system
- **Real-time alerting** - Monitor for suspicious patterns
- **Regular reviews** - Schedule weekly audit log reviews
- **Retention policy** - Keep logs per compliance requirements
- **Backup strategy** - Ensure logs are backed up

### 5. Network Security

- **TLS/HTTPS only** - Never transmit API keys over HTTP
- **IP whitelisting** - Restrict access to known networks
- **VPN/Private network** - Use for on-premise deployments
- **Firewall rules** - Limit ports and protocols
- **DDoS protection** - Use cloud-based protection services

## Testing Security

### Running Security Tests

```bash
# Run all security tests
mix test test/ai_drift_web/plugs/api_auth_test.exs
mix test test/ai_drift_web/plugs/rate_limiter_test.exs
mix test test/ai_drift/auth/rbac_test.exs

# Test with coverage
mix test --cover test/ai_drift/auth/
```

### Manual Testing

```bash
# Test authentication
curl -H "Authorization: Bearer ***REMOVED***" http://localhost:4000/api/v1/events
# Expected: 401 Unauthorized

# Test rate limiting
for i in {1..100}; do
  curl -H "Authorization: Bearer valid-key" http://localhost:4000/api/v1/events
done
# Expected: 429 Too Many Requests after limit

# Test RBAC
curl -H "Authorization: Bearer ***REMOVED***" -X POST http://localhost:4000/api/v1/events -d '{}'
# Expected: 403 Forbidden (viewers can't write)
```

## Incident Response

### Security Incident Checklist

1. **Detect** - Monitor audit logs and alerts
2. **Contain** - Blacklist compromised keys immediately
3. **Investigate** - Query audit logs for affected resources
4. **Remediate** - Rotate keys, patch vulnerabilities
5. **Document** - Create incident report with timeline
6. **Review** - Update security procedures

### Emergency Procedures

```elixir
# Blacklist all keys for a user
user_keys = ["key1", "key2", "key3"]
Enum.each(user_keys, fn key ->
  :ets.insert(:ai_drift_token_blacklist, {key, true})
end)

# Temporarily disable a user's access
RBAC.revoke_all_permissions("compromised-user")

# Enable emergency rate limiting
System.put_env("AI_DRIFT_RATE_LIMIT_RPM", "10")
System.put_env("AI_DRIFT_RATE_LIMIT_BURST", "1")
```

## Compliance

### Supported Standards

- **GDPR** - Data protection and privacy
- **SOC 2** - Security, availability, confidentiality
- **ISO 27001** - Information security management
- **HIPAA** - Healthcare data protection (with additional configuration)

### Compliance Features

- Complete audit trail
- Data encryption at rest and in transit
- Access control and authentication
- Data retention and deletion policies
- Privacy by design architecture

---

For security concerns or questions, contact the security team or create an issue in the project repository.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
