+++
title = "IPQualityScore"
weight = 31
[extra]
category = "global"
type = "ip"
module = "Ipqualityscore"
description = "Fraud prevention platform with IP reputation, email validation, phone verification, and proxy detection"
has_api = true
url = "https://www.ipqualityscore.com"
rate_limit = "5000 req/mo (free), 100000 req/mo (starter), unlimited (enterprise)"
capabilities = ["IP Fraud Score", "Proxy/VPN Detection", "Email Validation", "Phone Validation", "URL Scanning", "Device Fingerprinting", "Leaked Data Check", "Transaction Scoring"]
+++

## Overview

IPQualityScore (IPQS) is a comprehensive fraud prevention and threat detection platform that provides real-time risk scoring for IP addresses, email addresses, phone numbers, and URLs. IPQS processes over 3 billion API requests monthly, analyzing signals from proxy/VPN detection, behavioral analysis, device fingerprinting, and machine learning models to produce a 0-100 fraud score.

What makes IPQS particularly valuable for [OSINT](@/glossary/osint.md) is its multi-dimensional approach: rather than just scoring IPs, it provides a unified fraud assessment across email, phone, device, and network layers. This allows investigators to build a comprehensive risk profile from any starting identifier.

Within the Prismatic Platform, IPQualityScore provides fraud scoring and validation capabilities for the [HAWKEYE](@/apps/prismatic-hawkeye.md) visitor intelligence system and feeds risk signals into the [Prismatic Perimeter](@/apps/prismatic-perimeter.md) [security rating](@/glossary/security-rating.md) engine.

## Data Coverage

| Data Type | Description |
|-----------|-------------|
| **IP Fraud Score** | 0-100 [risk score](@/glossary/risk-score.md) based on behavioral and network analysis |
| **Proxy Detection** | VPN, proxy, Tor, residential proxy identification |
| **Bot Detection** | Automated traffic and crawler identification |
| **Email Validation** | Deliverability, disposable detection, fraud scoring |
| **Phone Validation** | Active status, carrier, line type, fraud risk |
| **URL Scanning** | Phishing, malware, and parking domain detection |
| **Device Fingerprint** | Browser, OS, hardware analysis for fraud detection |
| **Leaked Credentials** | Email and password exposure from breaches |
| **Connection Type** | Residential, mobile, corporate, data center |
| **Abuse Velocity** | Rate of abuse reports for an IP over time |

### Fraud Score Interpretation

| Score Range | Classification | Recommended Action |
|-------------|---------------|-------------------|
| **0-25** | Low Risk | Allow transaction |
| **26-50** | Moderate Risk | Additional verification |
| **51-75** | High Risk | Manual review required |
| **76-100** | Critical Risk | Block or escalate |

## Integration with Prismatic

IPQualityScore feeds fraud intelligence into the Prismatic Platform, complementing [IPInfo](@/osint/ipinfo.md) geolocation and [AbuseIPDB](@/osint/abuseipdb.md) reputation data.

```elixir
# Score an IP address
{:ok, score} = IpQualityScore.check_ip("1.2.3.4")
# => %{
#   success: true,
#   fraud_score: 85,
#   country_code: "RU",
#   city: "Moscow",
#   isp: "DataLine Ltd",
#   organization: "DataLine",
#   is_crawler: false,
#   timezone: "Europe/Moscow",
#   mobile: false,
#   proxy: true,
#   vpn: true,
#   tor: false,
#   active_vpn: true,
#   active_tor: false,
#   recent_abuse: true,
#   bot_status: false,
#   abuse_velocity: "high"
# }

# Validate an email address
{:ok, email_result} = IpQualityScore.validate_email("user@example.com")
# => %{
#   valid: true,
#   disposable: false,
#   smtp_score: 3,
#   overall_score: 1,
#   dns_valid: true,
#   honeypot: false,
#   deliverability: "high",
#   spam_trap_score: "none",
#   leaked: true,
#   fraud_score: 15
# }

# Validate a phone number
{:ok, phone_result} = IpQualityScore.validate_phone("+14155550123")
# => %{valid: true, active: true, carrier: "T-Mobile", line_type: "Wireless",
#       fraud_score: 10, risky: false, prepaid: false}

# Scan a URL for threats
{:ok, url_result} = IpQualityScore.scan_url("https://suspicious-site.com/login")
# => %{unsafe: true, domain_rank: 0, phishing: true, malware: false,
#       parking: false, spamming: false, fraud_score: 95}

# Check for leaked credentials
{:ok, leak_check} = IpQualityScore.leaked_check("user@example.com")
```

### Multi-Layer Fraud Detection Pipeline

```elixir
defmodule PrismaticHawkeye.FraudDetection.MultiLayerScorer do
  @moduledoc """
  Multi-layer fraud detection combining IPQualityScore with
  IPInfo, AbuseIPDB, and EmailRep for comprehensive risk assessment.
  """

  def assess_visitor(ip, email, _user_agent) do
    tasks = [
      Task.async(fn -> IpQualityScore.check_ip(ip) end),
      Task.async(fn -> IpQualityScore.validate_email(email) end),
      Task.async(fn -> IpInfo.lookup(ip) end),
      Task.async(fn -> EmailRep.query(email) end)
    ]

    [ip_score, email_score, ip_info, email_rep] = Task.await_many(tasks, 10_000)

    {:ok, %{
      ip: ip,
      email: email,
      ip_fraud_score: ip_score[:fraud_score],
      email_fraud_score: email_score[:fraud_score],
      is_proxy: ip_score[:proxy] || ip_score[:vpn],
      is_disposable: email_score[:disposable],
      geolocation: %{country: ip_info[:country], city: ip_info[:city]},
      email_reputation: email_rep[:reputation],
      composite_risk: calculate_composite_risk(ip_score, email_score, email_rep),
      action: determine_action(ip_score, email_score)
    }}
  end
end
```

## Rate Limits and Access

| Tier | Requests/Month | Features |
|------|---------------|----------|
| **Free** | 5,000 | IP scoring, basic email validation |
| **Starter** | 100,000 | All endpoints, phone validation |
| **Business** | 1,000,000 | Device fingerprinting, webhooks |
| **Enterprise** | Unlimited | Custom models, dedicated support |

### Authentication
API key passed as URL parameter. Free tier available with registration.

## Use Cases

### Fraud Prevention
- Score visitor IPs in real-time for the [HAWKEYE](@/apps/prismatic-hawkeye.md) system
- Validate email addresses during registration workflows
- Detect VPN/proxy usage for access control policies

### Phishing Detection
- Scan suspicious URLs for phishing indicators
- Validate email sender reputation in security workflows
- Cross-reference with [PhishTank](@/osint/phishtank.md) for community verification

### Identity Verification
- Multi-factor validation (IP + email + phone) for KYC workflows
- Detect disposable emails and virtual phone numbers
- Correlate with [EmailRep](@/osint/emailrep.md) for email reputation context

## Related Sources

- [IPInfo](@/osint/ipinfo.md) - IP geolocation and ASN intelligence
- [AbuseIPDB](@/osint/abuseipdb.md) - Community IP abuse reporting
- [EmailRep](@/osint/emailrep.md) - Email reputation scoring
- [GreyNoise](@/osint/greynoise.md) - Internet scanner identification
- [PhishTank](@/osint/phishtank.md) - Community phishing URL verification
- [MaxMind](@/osint/maxmind.md) - GeoIP and fraud detection databases
