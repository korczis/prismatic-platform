+++
title = "SSLMate Cert Spotter"
weight = 40
[extra]
category = "global"
type = "domain"
module = "Sslmate"
description = "Certificate Transparency monitoring service for certificate discovery and unauthorized issuance detection"
has_api = true
url = "https://sslmate.com/certspotter/"
rate_limit = "Free: 100 queries/hr; Paid: 1000 queries/hr"
capabilities = ["CT Log Monitoring", "Certificate Discovery", "Subdomain Enumeration", "Unauthorized Certificate Detection", "Certificate Expiry Alerts", "Wildcard Certificate Tracking", "Issuance Notifications", "Historical Certificate Data"]
+++

## Overview

SSLMate Cert Spotter is a [Certificate Transparency](@/glossary/certificate-transparency.md) (CT) monitoring service that continuously watches all public CT logs for certificates issued for monitored domains. When a new certificate is detected, Cert Spotter sends real-time notifications, enabling security teams to immediately detect unauthorized certificate issuance, rogue CAs, or malicious activity targeting their domains.

Unlike search-oriented tools like [crt.sh](@/osint/crtsh.md), Cert Spotter focuses on proactive monitoring and alerting. It automatically detects and notifies about new certificates within minutes of issuance, making it essential for organizations that need to maintain strict certificate governance and detect potential man-in-the-middle attack preparations.

Within the Prismatic Platform, SSLMate Cert Spotter provides real-time certificate monitoring for the [Prismatic Perimeter](@/apps/prismatic-perimeter.md) [EASM](@/glossary/easm.md) module, complementing [crt.sh](@/osint/crtsh.md) for certificate-based subdomain discovery with active monitoring capabilities.

## Data Coverage

| Data Type | Description |
|-----------|-------------|
| **Certificate Details** | Full X.509 certificate data (subject, SANs, issuer, validity) |
| **Issuance Events** | Real-time notifications of new certificate issuance |
| **Certificate Authority** | Issuing CA identification and trust chain |
| **Domain Names** | All domain names from CN and SAN fields |
| **Wildcard Certificates** | Detection and tracking of wildcard certificates |
| **Precertificates** | Pre-issuance certificates from CT logs |
| **Expiry Information** | Certificate validity period and expiry dates |
| **Historical Data** | All certificates ever issued for monitored domains |

### Certificate Transparency Flow

```
CA issues cert for *.example.com
    |
    v
Certificate logged to CT logs
    |
    v
Cert Spotter detects new certificate (< 5 minutes)
    |
    v
Notification sent: webhook / email / API
    |
    v
Prismatic evaluates: authorized or suspicious?
```

## Integration with Prismatic

SSLMate Cert Spotter provides real-time certificate intelligence for the Prismatic Platform's certificate governance and subdomain discovery workflows.

```elixir
# List certificates for a domain (issuances from CT logs)
{:ok, certs} = SslMate.list_issuances("example.com")
# => %{
#   issuances: [
#     %{id: "abc123",
#       dns_names: ["example.com", "www.example.com", "api.example.com"],
#       issuer: "Let's Encrypt Authority X3",
#       not_before: ~U[2024-01-15 00:00:00Z],
#       not_after: ~U[2024-04-15 00:00:00Z],
#       cert_sha256: "abcdef...",
#       pubkey_sha256: "123456...",
#       type: "cert"},
#     ...
#   ]
# }

# Search for certificates including subdomains
{:ok, certs} = SslMate.list_issuances("example.com", include_subdomains: true)

# Get certificate details by SHA-256 hash
{:ok, cert} = SslMate.get_certificate("abcdef1234567890...")

# Set up domain monitoring (webhook notifications)
{:ok, monitor} = SslMate.monitor_domain("example.com",
  webhook_url: "https://prismatic.example.com/webhooks/certspotter",
  include_subdomains: true
)

# List all monitored domains
{:ok, monitored} = SslMate.list_monitored_domains()

# Extract unique subdomains from certificate history
{:ok, subdomains} = SslMate.enumerate_subdomains("example.com")
```

### Certificate Governance Pipeline

```elixir
defmodule PrismaticPerimeter.CertGovernance.Monitor do
  @moduledoc """
  Monitors certificate issuance for managed domains using SSLMate
  Cert Spotter, detecting unauthorized certificates and rogue CAs.
  """

  def process_certificate_event(event) do
    with {:ok, cert} <- parse_certificate(event),
         {:ok, policy} <- load_certificate_policy(cert.dns_names),
         {:ok, assessment} <- assess_certificate(cert, policy) do
      case assessment.verdict do
        :authorized ->
          {:ok, :acknowledged}

        :suspicious ->
          alert_security_team(cert, assessment)
          {:ok, :alert_sent}

        :unauthorized ->
          alert_security_team(cert, assessment)
          initiate_revocation_workflow(cert)
          {:ok, :revocation_initiated}
      end
    end
  end

  defp assess_certificate(cert, policy) do
    checks = [
      {:authorized_ca, cert.issuer in policy.authorized_cas},
      {:known_domain, all_domains_authorized?(cert.dns_names, policy)},
      {:valid_key_size, cert.key_size >= policy.minimum_key_size},
      {:expected_validity, cert.validity_days <= policy.max_validity_days}
    ]

    {:ok, %{
      verdict: determine_verdict(checks),
      failed_checks: Enum.reject(checks, fn {_, v} -> v end),
      certificate: cert
    }}
  end
end
```

## Rate Limits and Access

| Tier | Queries/Hour | Monitored Domains | Features |
|------|-------------|------------------|----------|
| **Free** | 100 | 5 | Basic monitoring, email alerts |
| **Personal** | 500 | 25 | Webhook notifications, API access |
| **Business** | 1,000 | 250 | Priority monitoring, bulk API |
| **Enterprise** | Custom | Unlimited | SLA, dedicated support |

### Authentication
API key required via `Authorization: Bearer` header. Free tier available with registration.

## Use Cases

### Certificate Governance
- Detect unauthorized certificate issuance for managed domains
- Monitor for rogue CA activity targeting organizational domains
- Enforce certificate policies (authorized CAs, key sizes, validity periods)

### Subdomain Discovery
- Discover subdomains from certificate Subject Alternative Names
- Complement [crt.sh](@/osint/crtsh.md) with [real-time monitoring](@/capabilities/real-time-monitoring.md) capability
- Feed discovered subdomains into [Perimeter](@/apps/prismatic-perimeter.md) asset inventory

### Security Monitoring
- Detect potential MitM attack preparation (unauthorized cert issuance)
- Monitor certificate lifecycle for expiry risk management
- Track certificate issuance patterns for anomaly detection

## Related Sources

- [crt.sh](@/osint/crtsh.md) - Certificate Transparency log search engine
- [Censys](@/osint/censys.md) - Internet scanning with certificate intelligence
- [SecurityTrails](@/osint/securitytrails.md) - DNS and [WHOIS](@/glossary/whois.md) history for domain context
- [Shodan](@/osint/shodan.md) - SSL/[TLS](@/glossary/tls.md) certificate analysis on discovered hosts
- [DNSDumpster](@/osint/dnsdumpster.md) - DNS reconnaissance and mapping
