# Security Documentation

This document outlines the security measures, requirements, and best practices for the Prismatic Platform.

## Table of Contents

- [Security Overview](#security-overview)
- [JWT Secrets](#jwt-secrets)
- [Security Headers](#security-headers)
- [Rate Limiting](#rate-limiting)
- [Environment Variables](#environment-variables)
- [Production Deployment Checklist](#production-deployment-checklist)
- [Security Configuration](#security-configuration)

## Security Overview

The Prismatic Platform implements multiple layers of security:

1. **Runtime-only secrets** - No default fallbacks in production
2. **Security headers** - OWASP-recommended headers on all responses
3. **Rate limiting** - Protection against abuse and DoS attacks
4. **Application validation** - Fails fast if secrets are missing

## JWT Secrets

### Requirements

JWT secrets **MUST** be set via environment variables in production. The application will fail to start if these are missing.

### Required Secrets

#### JWT_SECRET

Used for signing and verifying JWT tokens for API authentication.

**Generate:**
```bash
mix phx.gen.secret 64
```

**Set:**
```bash
export JWT_SECRET="your-generated-secret-here"
```

**Configuration:**
- Algorithm: HS256
- Expiration: 24 hours
- Refresh: 168 hours (7 days)

#### SECRET_KEY_BASE

Used for signing session cookies and other Phoenix-related cryptographic operations.

**Generate:**
```bash
mix phx.gen.secret 64
```

**Set:**
```bash
export SECRET_KEY_BASE="your-generated-secret-here"
```

#### MCP_TOKEN

Used for authenticating Model Context Protocol (MCP) requests.

**Generate:**
```bash
mix phx.gen.secret 48
```

**Set:**
```bash
export MCP_TOKEN="your-generated-token-here"
```

### Development vs Production

- **Development**: Uses generated fallback secrets for convenience
- **Test**: Uses fixed secrets for deterministic testing
- **Production**: **REQUIRES** environment variables (no fallbacks)

## Security Headers

All HTTP responses include the following security headers:

### Content-Security-Policy (CSP)

Prevents XSS attacks by controlling which resources can be loaded.

```
default-src 'self';
script-src 'self' 'unsafe-inline' 'unsafe-eval' https://cdn.jsdelivr.net;
style-src 'self' 'unsafe-inline' https://cdn.jsdelivr.net;
img-src 'self' data: https:;
font-src 'self' data: https://cdn.jsdelivr.net;
connect-src 'self' ws: wss:;
frame-ancestors 'self';
form-action 'self';
base-uri 'self'
```

**Purpose:**
- Prevents unauthorized script execution
- Restricts resource loading to trusted sources
- Protects against clickjacking

### Strict-Transport-Security (HSTS)

Forces HTTPS connections for 1 year.

```
max-age=31536000; includeSubDomains
```

**Purpose:**
- Prevents man-in-the-middle attacks
- Forces encrypted connections
- Protects against protocol downgrade attacks

### X-Frame-Options

Prevents clickjacking attacks.

```
SAMEORIGIN
```

**Purpose:**
- Prevents embedding in iframes from other domains
- Protects against clickjacking

### X-Content-Type-Options

Prevents MIME type sniffing.

```
nosniff
```

**Purpose:**
- Prevents browsers from interpreting files as different MIME types
- Reduces XSS attack surface

### X-XSS-Protection

Legacy XSS protection (for older browsers).

```
1; mode=block
```

**Purpose:**
- Enables browser's built-in XSS filter
- Blocks page rendering if XSS detected

### Referrer-Policy

Controls referrer information sent with requests.

```
strict-origin-when-cross-origin
```

**Purpose:**
- Protects user privacy
- Prevents leaking sensitive information in URLs

### Permissions-Policy

Restricts access to browser features.

```
geolocation=(), microphone=(), camera=(), payment=(), usb=(), magnetometer=(), gyroscope=(), accelerometer=()
```

**Purpose:**
- Limits feature access by default
- Reduces attack surface
- Protects user privacy

## Rate Limiting

Rate limiting protects against abuse and ensures fair resource usage.

### Configuration

#### API Endpoints
- **Limit**: 100 requests per minute
- **Window**: 60 seconds
- **Identifier**: API key, session ID, or IP address

#### Authentication Endpoints
- **Limit**: 5 requests per minute (stricter)
- **Window**: 60 seconds
- **Identifier**: IP address

#### Browser Endpoints
- **Limit**: 200 requests per minute
- **Window**: 60 seconds
- **Identifier**: Session ID or IP address

### Response Headers

Rate limit information is included in all responses:

```
X-RateLimit-Limit: 100
X-RateLimit-Remaining: 95
X-RateLimit-Reset: 1234567890
```

### Rate Limit Exceeded

When rate limit is exceeded:

- **Status Code**: 429 Too Many Requests
- **Response**: JSON error with retry information
- **Header**: `Retry-After` specifies seconds to wait

**Example Response:**
```json
{
  "error": "Rate limit exceeded",
  "message": "Too many requests. Please slow down and try again later.",
  "code": "RATE_LIMIT_EXCEEDED",
  "timestamp": "2024-01-01T00:00:00Z"
}
```

### Client Identification

Rate limiting tracks clients by (in order of priority):

1. **API Key** (`X-API-Key` header)
2. **Session ID** (authenticated users)
3. **IP Address** (fallback)

The system checks multiple proxy headers for accurate IP detection:
- `X-Forwarded-For`
- `X-Real-IP`
- `CF-Connecting-IP` (Cloudflare)
- `X-Client-IP`

## Environment Variables

### Required in Production

| Variable | Purpose | Generate With |
|----------|---------|---------------|
| `JWT_SECRET` | JWT token signing | `mix phx.gen.secret 64` |
| `SECRET_KEY_BASE` | Session encryption | `mix phx.gen.secret 64` |
| `MCP_TOKEN` | MCP authentication | `mix phx.gen.secret 48` |

### Optional

| Variable | Purpose | Default |
|----------|---------|---------|
| `DEEPGRAM_API_KEY` | Audio transcription | None |
| `ASSEMBLYAI_API_KEY` | Audio transcription | None |

## Production Deployment Checklist

### Pre-Deployment

- [ ] Generate strong JWT_SECRET (64+ bytes)
- [ ] Generate strong SECRET_KEY_BASE (64+ bytes)
- [ ] Generate strong MCP_TOKEN (48+ bytes)
- [ ] Set all required environment variables
- [ ] Enable force_ssl in production config
- [ ] Verify CSP policy matches your CDN/assets
- [ ] Configure rate limiting for your traffic patterns
- [ ] Set up SSL/TLS certificates
- [ ] Configure firewall rules

### Deployment

- [ ] Deploy application
- [ ] Verify secrets validation at startup
- [ ] Test security headers are present
- [ ] Test rate limiting is active
- [ ] Verify HTTPS redirect works
- [ ] Check HSTS header is set
- [ ] Test authentication flows
- [ ] Monitor logs for security issues

### Post-Deployment

- [ ] Run security scan (e.g., OWASP ZAP)
- [ ] Verify rate limiting thresholds
- [ ] Monitor for failed authentication attempts
- [ ] Review audit logs
- [ ] Set up security monitoring alerts
- [ ] Test backup/restore procedures
- [ ] Document incident response plan

## Security Configuration

### Runtime Configuration

Security settings are configured in `config/runtime.exs` for production:

```elixir
config :prismatic_web, :security,
  force_ssl: true,
  hsts_max_age: 31_536_000,
  csp_enabled: true,
  rate_limiting_enabled: true
```

### Development Configuration

Development uses relaxed settings for easier testing:

- JWT secrets have fallback values
- Rate limiting is more lenient
- HSTS is disabled
- SSL is not required

### Test Configuration

Test environment uses fixed secrets for deterministic testing:

- Fixed JWT secrets
- Very high rate limits
- Security headers still enabled
- No SSL requirement

## Security Best Practices

### Secret Management

1. **Never commit secrets to version control**
2. **Use environment variables in production**
3. **Rotate secrets regularly** (quarterly recommended)
4. **Use different secrets per environment**
5. **Store secrets in secure vaults** (HashiCorp Vault, AWS Secrets Manager, etc.)

### Rate Limiting

1. **Adjust limits based on usage patterns**
2. **Monitor rate limit hits**
3. **Use stricter limits for sensitive endpoints**
4. **Implement gradual backoff**
5. **Log rate limit violations**

### Headers

1. **Review CSP policy regularly**
2. **Test headers in staging first**
3. **Monitor CSP violations**
4. **Update CSP as you add new resources**
5. **Test in multiple browsers**

## Monitoring and Auditing

### What to Monitor

- Failed authentication attempts
- Rate limit violations
- CSP violations
- Unusual traffic patterns
- Error rates
- Geographic anomalies

### Logging

Security events are logged with the following metadata:

- Timestamp
- Client identifier (IP/API key/session)
- Request path and method
- Violation type
- Response status

### Audit Trail

The following events generate audit logs:

- Authentication successes/failures
- Rate limit exceeded
- Secret validation failures
- Configuration changes
- Administrative actions

## Incident Response

### Security Incident

If a security incident is detected:

1. **Assess severity** - Determine impact and scope
2. **Contain** - Block malicious actors if needed
3. **Investigate** - Review logs and determine root cause
4. **Remediate** - Fix vulnerability or configuration
5. **Monitor** - Watch for recurrence
6. **Document** - Record incident and response

### Secret Compromise

If secrets are compromised:

1. **Generate new secrets immediately**
2. **Update environment variables**
3. **Restart application**
4. **Invalidate old tokens/sessions**
5. **Notify affected users if needed**
6. **Review access logs**

## Support

For security concerns or to report vulnerabilities:

- **Email**: security@prismatic-platform.com (if applicable)
- **Internal**: Contact security team
- **Urgent**: Follow incident response procedures

## References

- [OWASP Security Headers](https://owasp.org/www-project-secure-headers/)
- [CSP Guide](https://developer.mozilla.org/en-US/docs/Web/HTTP/CSP)
- [Rate Limiting Best Practices](https://cloud.google.com/architecture/rate-limiting-strategies-techniques)
- [Phoenix Security Guide](https://hexdocs.pm/phoenix/security.html)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
