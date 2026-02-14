+++
title = "URLScan"
weight = 14
[extra]
category = "global"
type = "threat"
module = "Urlscan"
description = "URL scanning service with visual screenshots, DOM analysis, and threat detection"
has_api = true
url = "https://urlscan.io"
rate_limit = "100 scans/day (free), 5000/day (paid), 100 results/search (free)"
capabilities = ["URL Scanning", "Screenshot Capture", "DOM Analysis", "Resource Tracking", "Phishing Detection", "Certificate Analysis", "Technology Detection"]
+++

## Overview

URLScan.io is a free service to scan and analyze websites. When a URL is submitted, URLScan visits the page with a real browser, captures a full-page screenshot, records all HTTP transactions, identifies technologies, extracts links and forms, and analyzes the page for indicators of malicious activity.

The service is widely used by SOC analysts, threat researchers, and security teams for rapid URL triage, phishing investigation, and web-based threat analysis.

## Data Coverage

| Data Type | Description |
|-----------|-------------|
| **Screenshots** | Full-page visual capture of the rendered page |
| **DOM** | Complete Document Object Model after JavaScript execution |
| **HTTP Transactions** | All requests/responses including headers and cookies |
| **Certificates** | [TLS](@/glossary/tls.md) certificate chain analysis |
| **Technologies** | CMS, frameworks, analytics, CDNs detected |
| **Links** | All extracted URLs, forms, and redirects |
| **IPs & ASNs** | Server infrastructure intelligence |
| **Verdicts** | Malicious, suspicious, or clean classification |
| **Similar Pages** | Visually or structurally similar scans |

### Scan Visibility Levels

| Level | Description |
|-------|-------------|
| **Public** | Visible to everyone, indexed, searchable |
| **Unlisted** | Accessible by URL only, not indexed |
| **Private** | Only visible to the submitter (paid feature) |

## Integration with Prismatic

URLScan serves as a key component in the Prismatic platform's threat analysis pipeline, particularly for phishing detection and web threat assessment within the [HAWKEYE](/apps/prismatic-hawkeye/) and [Prismatic Perimeter](/apps/prismatic-perimeter/) systems.

```elixir
# Submit a URL for scanning
{:ok, submission} = Urlscan.scan("https://suspicious-site.example.com",
  visibility: "unlisted",
  tags: ["phishing-investigation"]
)
# => %{uuid: "abc123", api_url: "...", visibility: "unlisted"}

# Get scan results (poll until complete)
{:ok, result} = Urlscan.result(submission.uuid)
# => %{
#   task: %{url: "https://suspicious-site.example.com", time: "2024-03-20T10:15:00Z"},
#   page: %{
#     url: "https://suspicious-site.example.com",
#     domain: "suspicious-site.example.com",
#     ip: "1.2.3.4",
#     server: "nginx",
#     tlsIssuer: "Let's Encrypt",
#     title: "Login - Example Corp"
#   },
#   verdicts: %{malicious: true, score: 85, categories: ["phishing"]},
#   stats: %{requests: 42, ips: 8, domains: 5},
#   screenshot: "https://urlscan.io/screenshots/abc123.png"
# }

# Search existing scans
{:ok, results} = Urlscan.search("domain:example.com AND page.title:\"Login\"")

# Get screenshot
{:ok, screenshot_url} = Urlscan.screenshot(submission.uuid)

# Get DOM content
{:ok, dom} = Urlscan.dom(submission.uuid)

# Search for similar pages (visual similarity)
{:ok, similar} = Urlscan.similar(submission.uuid)
```

### Phishing Detection Pipeline

```elixir
defmodule PrismaticPerimeter.Detection.PhishingAnalyzer do
  @moduledoc """
  Analyzes URLs for phishing indicators using URLScan
  and cross-references with VirusTotal.
  """

  def analyze_url(url) do
    with {:ok, scan} <- Urlscan.scan(url, visibility: "unlisted"),
         {:ok, result} <- poll_for_result(scan.uuid),
         {:ok, vt_report} <- Virustotal.url_report(url) do
      {:ok, %{
        url: url,
        is_phishing: result.verdicts.malicious,
        urlscan_score: result.verdicts.score,
        vt_detections: vt_report.positives,
        screenshot: result.screenshot,
        technologies: result.page.technologies,
        certificate_age: calculate_cert_age(result.page.tlsIssuer)
      }}
    end
  end
end
```

## Rate Limits and Access

| Tier | Scans/Day | Search Results | Features |
|------|-----------|---------------|----------|
| **Free** | 100 | 100 per query | Public scans, basic search |
| **Starter** | 5,000 | 10,000 | Unlisted scans, full search |
| **Professional** | 25,000 | Unlimited | Private scans, bulk API |
| **Enterprise** | Custom | Unlimited | Dedicated infrastructure |

### Authentication
API key required for scan submission and advanced search. Browsing public results does not require authentication.

## Use Cases

### Phishing Investigation
- Scan suspicious URLs without visiting them directly
- Capture visual evidence with screenshots
- Identify brand impersonation through DOM analysis

### Threat Hunting
- Search for known phishing kit fingerprints
- Find pages mimicking your brand across the Internet
- Track malware distribution infrastructure

### Security Operations
- Automate URL triage in email security pipelines
- Enrich alerts with visual context
- Cross-reference with [VirusTotal](/osint/virustotal/) for comprehensive verdicts

## Related Sources

- [VirusTotal](/osint/virustotal/) - Multi-engine file and URL scanning
- [AbuseIPDB](/osint/abuseipdb/) - IP reputation for servers hosting malicious content
- [Shodan](/osint/shodan/) - Infrastructure analysis of suspicious hosts
- [crt.sh](/osint/crtsh/) - [Certificate transparency](@/glossary/certificate-transparency.md) for newly registered domains
- [Have I Been Pwned](/osint/haveibeenpwned/) - Breach data linked to phishing campaigns
