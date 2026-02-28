# Hawkeye Network Security Architecture

**Date**: 2025-12-25
**Version**: 1.0.0
**Classification**: Infrastructure Security

---

## 1. Network Topology

### 1.1 Production Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                         INTERNET                                 │
│                            │                                     │
│                     ┌──────▼──────┐                             │
│                     │   Fly.io    │                             │
│                     │   Anycast   │                             │
│                     │    Edge     │                             │
│                     └──────┬──────┘                             │
│                            │ TLS 1.3                            │
├────────────────────────────┼────────────────────────────────────┤
│      FLY.IO PRIVATE NETWORK (6PN)                               │
│                            │                                     │
│    ┌───────────────────────┼───────────────────────┐            │
│    │                       │                       │            │
│    ▼                       ▼                       ▼            │
│ ┌──────────┐        ┌──────────┐           ┌──────────┐        │
│ │ hawkeye  │        │ hawkeye  │           │ hawkeye  │        │
│ │  app-1   │◄──────►│  app-2   │◄─────────►│  app-N   │        │
│ │  (iad)   │  mesh  │  (lhr)   │   mesh    │  (nrt)   │        │
│ └────┬─────┘        └────┬─────┘           └────┬─────┘        │
│      │                   │                      │               │
│      └───────────────────┼──────────────────────┘               │
│                          │                                      │
│                   ┌──────▼──────┐                               │
│                   │  PostgreSQL │                               │
│                   │   Cluster   │                               │
│                   │  (private)  │                               │
│                   └─────────────┘                               │
└─────────────────────────────────────────────────────────────────┘
```

### 1.2 Network Segments

| Segment | CIDR | Purpose | Access |
|---------|------|---------|--------|
| Public Edge | Anycast | Client connections | Internet |
| App Network | fdaa::/16 | App-to-app mesh | Private |
| Database | fdaa:x:y::/48 | PostgreSQL cluster | App only |
| Internal | 172.16.0.0/12 | Service mesh | Private |

---

## 2. Transport Layer Security

### 2.1 TLS Configuration

```elixir
# Production TLS config
config :prismatic_web, PrismaticWeb.Endpoint,
  https: [
    port: 443,
    cipher_suite: :strong,
    versions: [:"tlsv1.3", :"tlsv1.2"],
    ciphers: [
      # TLS 1.3 ciphers (preferred)
      "TLS_AES_256_GCM_SHA384",
      "TLS_CHACHA20_POLY1305_SHA256",
      "TLS_AES_128_GCM_SHA256",
      # TLS 1.2 fallback
      "ECDHE-RSA-AES256-GCM-SHA384",
      "ECDHE-RSA-AES128-GCM-SHA256"
    ],
    honor_cipher_order: true,
    secure_renegotiate: true,
    reuse_sessions: true,
    # HSTS
    hsts: [
      max_age: 31_536_000,
      include_subdomains: true,
      preload: true
    ]
  ]
```

### 2.2 Certificate Management

| Component | Certificate Type | Renewal |
|-----------|-----------------|---------|
| Edge (Fly.io) | Fly.io managed | Automatic |
| Database | PostgreSQL self-signed | Manual |
| Internal | mTLS certificates | Automatic |

### 2.3 TLS Verification Checklist

- [x] TLS 1.3 preferred
- [x] TLS 1.2 as fallback only
- [x] Strong cipher suites only
- [x] Perfect Forward Secrecy (PFS)
- [x] HSTS enabled with preload
- [x] Certificate pinning (mobile clients)
- [ ] OCSP stapling (Fly.io managed)

---

## 3. Firewall Rules

### 3.1 Ingress Rules

| Priority | Source | Destination | Port | Protocol | Action |
|----------|--------|-------------|------|----------|--------|
| 100 | Any | App | 443 | TCP | ALLOW |
| 200 | Any | App | 80 | TCP | REDIRECT 443 |
| 300 | Health Check | App | 8080 | TCP | ALLOW |
| 999 | Any | App | * | * | DENY |

### 3.2 Egress Rules

| Priority | Source | Destination | Port | Protocol | Action |
|----------|--------|-------------|------|----------|--------|
| 100 | App | Database | 5432 | TCP | ALLOW |
| 200 | App | Redis | 6379 | TCP | ALLOW |
| 300 | App | Meilisearch | 7700 | TCP | ALLOW |
| 400 | App | External APIs | 443 | TCP | ALLOW |
| 999 | App | Any | * | * | DENY |

### 3.3 Internal Rules

| Priority | Source | Destination | Port | Protocol | Action |
|----------|--------|-------------|------|----------|--------|
| 100 | App | App | * | TCP | ALLOW |
| 200 | App | Database | 5432 | TCP | ALLOW |
| 300 | Prometheus | App | 9090 | TCP | ALLOW |
| 999 | Any | Any | * | * | DENY |

---

## 4. DDoS Protection

### 4.1 Fly.io Edge Protection

```
┌────────────────────────────────────────┐
│           Fly.io Edge                  │
├────────────────────────────────────────┤
│ • Anycast routing (global)             │
│ • Automatic DDoS mitigation            │
│ • Connection rate limiting             │
│ • Geographic distribution              │
└────────────────────────────────────────┘
```

### 4.2 Application-Level Protection

```elixir
# Rate limiting configuration
defmodule PrismaticWeb.RateLimiter do
  use Hammer, backend: :redis

  @limits [
    # Per-IP limits
    {"ip:req", :timer.minutes(1), 100},
    {"ip:auth", :timer.minutes(5), 10},

    # Per-site limits
    {"site:req", :timer.minutes(1), 1000},
    {"site:events", :timer.minutes(1), 10_000},

    # Burst protection
    {"ip:burst", :timer.seconds(1), 20}
  ]

  def check_rate(key, scale, limit) do
    case Hammer.check_rate(key, scale, limit) do
      {:allow, _count} -> :ok
      {:deny, retry_after} -> {:error, {:rate_limited, retry_after}}
    end
  end
end
```

### 4.3 Protection Metrics

| Attack Type | Mitigation | Response |
|-------------|-----------|----------|
| Volumetric | Fly.io edge | Automatic |
| Protocol | Connection limits | Automatic |
| Application | Rate limiting | 429 + backoff |
| Slowloris | Timeout config | Connection drop |

---

## 5. API Security

### 5.1 Request Validation Pipeline

```
┌─────────────┐    ┌─────────────┐    ┌─────────────┐
│   TLS       │───►│   Rate      │───►│   Auth      │
│ Termination │    │   Limit     │    │   Check     │
└─────────────┘    └─────────────┘    └──────┬──────┘
                                             │
┌─────────────┐    ┌─────────────┐    ┌──────▼──────┐
│   Process   │◄───│   Sanitize  │◄───│   Validate  │
│   Request   │    │   Input     │    │   Payload   │
└─────────────┘    └─────────────┘    └─────────────┘
```

### 5.2 Security Headers

```elixir
# Security headers plug
defmodule PrismaticWeb.Plugs.SecurityHeaders do
  import Plug.Conn

  def call(conn, _opts) do
    conn
    |> put_resp_header("x-content-type-options", "nosniff")
    |> put_resp_header("x-frame-options", "DENY")
    |> put_resp_header("x-xss-protection", "1; mode=block")
    |> put_resp_header("referrer-policy", "strict-origin-when-cross-origin")
    |> put_resp_header("permissions-policy", "geolocation=(), microphone=(), camera=()")
    |> put_resp_header("content-security-policy", csp_header())
  end

  defp csp_header do
    "default-src 'self'; " <>
    "script-src 'self' 'unsafe-inline'; " <>
    "style-src 'self' 'unsafe-inline'; " <>
    "img-src 'self' data: https:; " <>
    "connect-src 'self'; " <>
    "frame-ancestors 'none'"
  end
end
```

### 5.3 CORS Configuration

```elixir
# CORS for visitor tracking SDK
config :cors_plug,
  origin: ["https://*.customer-domain.com"],
  methods: ["GET", "POST", "OPTIONS"],
  headers: ["Authorization", "Content-Type", "X-Hawkeye-Site-ID", "X-Hawkeye-Timestamp", "X-Hawkeye-Signature"],
  expose: ["X-Request-Id"],
  max_age: 86400,
  credentials: true
```

---

## 6. Database Network Security

### 6.1 Connection Security

```elixir
# PostgreSQL connection with SSL
config :prismatic, Prismatic.Repo,
  url: System.get_env("DATABASE_URL"),
  ssl: true,
  ssl_opts: [
    verify: :verify_peer,
    cacertfile: "/path/to/ca-cert.pem",
    server_name_indication: 'hawkeye-db.internal',
    customize_hostname_check: [
      match_fun: :public_key.pkix_verify_hostname_match_fun(:https)
    ]
  ],
  pool_size: 10,
  socket_options: [:inet6]
```

### 6.2 Access Control

| Role | Access | Scope |
|------|--------|-------|
| hawkeye_app | SELECT, INSERT, UPDATE | Production tables |
| hawkeye_migrate | ALL | Schema changes |
| hawkeye_readonly | SELECT | Reporting only |
| hawkeye_backup | SELECT | Backup operations |

### 6.3 Connection Limits

```sql
-- PostgreSQL connection limits
ALTER ROLE hawkeye_app CONNECTION LIMIT 50;
ALTER ROLE hawkeye_readonly CONNECTION LIMIT 10;
ALTER ROLE hawkeye_backup CONNECTION LIMIT 2;

-- Idle timeout
ALTER SYSTEM SET idle_in_transaction_session_timeout = '30s';
```

---

## 7. Service Mesh Security

### 7.1 Fly.io Private Networking (6PN)

```
┌─────────────────────────────────────────────┐
│              6PN Private Network             │
│                                              │
│  ┌──────────┐      ┌──────────┐             │
│  │ App A    │◄────►│ App B    │             │
│  │ .internal│ mTLS │ .internal│             │
│  └──────────┘      └──────────┘             │
│        │                 │                   │
│        ▼                 ▼                   │
│  ┌────────────────────────────────┐         │
│  │     PostgreSQL (private DNS)   │         │
│  │     hawkeye-db.internal        │         │
│  └────────────────────────────────┘         │
└─────────────────────────────────────────────┘
```

### 7.2 DNS Configuration

| Service | Private DNS | Port |
|---------|-------------|------|
| Web App | hawkeye.internal | 8080 |
| Database | hawkeye-db.internal | 5432 |
| Redis | hawkeye-redis.internal | 6379 |
| Meilisearch | hawkeye-search.internal | 7700 |

### 7.3 mTLS Between Services

```elixir
# Service-to-service authentication
defmodule Hawkeye.ServiceAuth do
  @service_tokens %{
    "hawkeye-worker" => {:system, "WORKER_SERVICE_TOKEN"},
    "hawkeye-scheduler" => {:system, "SCHEDULER_SERVICE_TOKEN"}
  }

  def verify_service(conn) do
    with {:ok, token} <- get_service_token(conn),
         {:ok, service} <- verify_token(token) do
      {:ok, service}
    end
  end
end
```

---

## 8. Monitoring & Alerting

### 8.1 Network Metrics

| Metric | Threshold | Alert |
|--------|-----------|-------|
| Request latency (p99) | > 500ms | Warning |
| Request latency (p99) | > 2000ms | Critical |
| Error rate | > 1% | Warning |
| Error rate | > 5% | Critical |
| Connection pool exhaustion | > 80% | Warning |
| Rate limit hits | > 100/min | Info |

### 8.2 Security Events

| Event | Severity | Action |
|-------|----------|--------|
| Failed auth (5+ in 1min) | Medium | Alert + temporary block |
| Unusual traffic pattern | Medium | Alert + investigation |
| Port scan detected | High | Alert + block |
| Certificate expiry (< 7 days) | High | Alert + renewal |

### 8.3 Telemetry Integration

```elixir
# Network telemetry events
:telemetry.attach_many(
  "hawkeye-network-metrics",
  [
    [:phoenix, :endpoint, :stop],
    [:phoenix, :socket, :connect],
    [:ecto, :repo, :query],
    [:finch, :request, :stop]
  ],
  &HawkeyeMetrics.handle_event/4,
  nil
)
```

---

## 9. Incident Response (Network)

### 9.1 Network Incident Playbook

| Incident | Detection | Response |
|----------|-----------|----------|
| DDoS Attack | Traffic spike | Fly.io auto-mitigation |
| Service Outage | Health check failure | Auto-restart + alert |
| Database Connection Loss | Pool exhaustion | Fallback + alert |
| Certificate Expiry | Monitoring | Auto-renewal trigger |

### 9.2 Emergency Actions

```bash
# Block specific IP
fly machines exec hawkeye-app -- iptables -A INPUT -s $BAD_IP -j DROP

# Enable maintenance mode
fly secrets set MAINTENANCE_MODE=true

# Scale up for traffic spike
fly scale count 5 --region iad

# Force certificate renewal
fly certs remove hawkeye.example.com
fly certs add hawkeye.example.com
```

---

## 10. Compliance Mapping

### 10.1 Security Standards

| Standard | Requirement | Implementation |
|----------|-------------|----------------|
| PCI-DSS 4.1 | Encrypt cardholder data in transit | TLS 1.3 enforced |
| SOC 2 CC6.1 | Logical access controls | Network segmentation |
| GDPR Art. 32 | Encryption of personal data | TLS + at-rest encryption |
| ISO 27001 A.13.1 | Network controls | Firewall rules |

---

## 11. Implementation Checklist

### Transport Security
- [x] TLS 1.3 default
- [x] Strong cipher suites
- [x] HSTS enabled
- [x] Certificate auto-renewal
- [ ] OCSP stapling verification

### Network Segmentation
- [x] Private database network
- [x] Service mesh isolation
- [x] Firewall rules documented
- [ ] Network policy enforcement

### DDoS Protection
- [x] Fly.io edge protection
- [x] Rate limiting implemented
- [x] Burst protection
- [x] Geographic distribution

### Monitoring
- [x] Latency metrics
- [x] Error rate tracking
- [x] Security event logging
- [ ] Real-time dashboard

---

**Document Owner**: ARCHER SUPREME Protocol
**Last Review**: 2025-12-25
**Next Review**: 2026-03-25

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
