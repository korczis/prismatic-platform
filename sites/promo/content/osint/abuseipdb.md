+++
title = "AbuseIPDB"
weight = 10
[extra]
category = "global"
type = "ip"
module = "AbuseIpdb"
description = "Global IP address abuse reporting and reputation database"
has_api = true
url = "https://www.abuseipdb.com"
rate_limit = "1000 checks/day (free), 5000/day (basic), unlimited (premium)"
capabilities = ["IP Reputation Check", "Abuse Confidence Scoring", "Report Submission", "Bulk Checking", "CIDR Range Check", "Blacklist Export"]
+++

## Overview

AbuseIPDB is a project dedicated to helping combat the spread of hackers, spammers, and abusive activity on the Internet. It provides a central repository where webmasters, sysadmins, and other interested parties can report IP addresses engaged in malicious activity such as hacking attempts, spam, and DDoS attacks.

The database aggregates reports from thousands of contributors worldwide, producing a confidence score (0-100%) that indicates how likely an IP address is to be engaging in abusive behavior.

## Data Coverage

| Data Type | Description |
|-----------|-------------|
| **Abuse Confidence Score** | 0-100% likelihood of malicious behavior |
| **Report Categories** | 22 categories including DDoS, brute force, spam, port scan |
| **Report Count** | Total number of abuse reports for an IP |
| **Distinct Reporters** | Number of unique sources reporting an IP |
| **Country of Origin** | Geographic location of the IP address |
| **ISP/Organization** | Network owner information |
| **Usage Type** | Commercial, residential, data center, etc. |
| **Historical Reports** | Timestamped abuse reports with categories |

## Integration with Prismatic

The Prismatic platform integrates AbuseIPDB through the [OSINT](@/glossary/osint.md) adapter layer, enabling automated IP reputation checks during [attack surface](@/glossary/attack-surface.md) assessments and [threat intelligence](@/glossary/threat-intelligence.md) workflows.

```elixir
# Check IP reputation
{:ok, report} = AbuseIpdb.check("1.2.3.4")
# => %{
#   abuse_confidence_score: 87,
#   total_reports: 342,
#   distinct_users: 56,
#   country_code: "CN",
#   isp: "China Telecom",
#   usage_type: "Data Center/Web Hosting"
# }

# Check IP reputation with verbose report history
{:ok, report} = AbuseIpdb.check("1.2.3.4", max_age_in_days: 90, verbose: true)

# Report abusive IP
{:ok, _} = AbuseIpdb.report("1.2.3.4",
  categories: [18, 22],  # DDoS Attack, SSH brute force
  comment: "Detected automated SSH brute force attempts"
)

# Bulk check multiple IPs
{:ok, results} = AbuseIpdb.check_bulk(["1.2.3.4", "5.6.7.8", "9.10.11.12"])

# Check CIDR range
{:ok, range_report} = AbuseIpdb.check_cidr("1.2.3.0/24")

# Get blacklist (high-confidence abusive IPs)
{:ok, blacklist} = AbuseIpdb.blacklist(confidence_minimum: 90, limit: 10_000)
```

### Pipeline Integration

AbuseIPDB feeds into the [Prismatic Perimeter](/apps/prismatic-perimeter/) [security rating](@/glossary/security-rating.md)s and is used by the [HAWKEYE](/apps/prismatic-hawkeye/) visitor intelligence system for real-time threat assessment.

```elixir
# Used within Perimeter security rating pipeline
defmodule PrismaticPerimeter.Enrichment.IpReputation do
  def enrich_ip(ip_address) do
    with {:ok, abuse_report} <- AbuseIpdb.check(ip_address),
         {:ok, shodan_host} <- Shodan.host(ip_address) do
      {:ok, merge_intelligence(abuse_report, shodan_host)}
    end
  end
end
```

## Rate Limits and Access

| Tier | Daily Checks | Reports/Day | Blacklist Access | Bulk Check |
|------|-------------|-------------|-----------------|------------|
| **Free** | 1,000 | 500 | 10,000 IPs | No |
| **Basic** | 5,000 | 1,000 | 50,000 IPs | Yes |
| **Premium** | 50,000 | 5,000 | 500,000 IPs | Yes |
| **Enterprise** | Unlimited | Unlimited | Full list | Yes |

### Authentication
All API requests require an API key passed in the `Key` HTTP header. Free tier requires email verification.

## Use Cases

### Perimeter Security
- Validate IPs discovered during [attack surface mapping](/apps/prismatic-perimeter/)
- Identify known-malicious IPs targeting your infrastructure
- Feed threat intelligence into [security ratings](/apps/prismatic-perimeter/)

### Incident Response
- Quickly triage IP addresses observed in logs
- Correlate with [VirusTotal](/osint/virustotal/) for comprehensive threat context
- Build evidence packages for law enforcement

### Network Defense
- Generate dynamic blocklists from high-confidence reports
- Automate firewall rule generation
- Monitor for abuse targeting your IP ranges

## Related Sources

- [Shodan](/osint/shodan/) - Internet-wide device scanning with port and banner data
- [VirusTotal](/osint/virustotal/) - Multi-engine malware and URL scanning
- [GreyNoise](/osint/greynoise/) - Internet noise analysis and benign scanner identification
- [Censys](/osint/censys/) - Internet-wide scanning with certificate intelligence
- [URLScan](/osint/urlscan/) - URL analysis with screenshot and DOM capture
