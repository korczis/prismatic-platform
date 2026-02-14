+++
title = "VirusTotal"
weight = 3
[extra]
category = "global"
type = "threat"
module = "Virustotal"
description = "Multi-antivirus scanning service with 70+ security vendors"
has_api = true
url = "https://virustotal.com"
rate_limit = "4 req/min (free), 1000 req/day (premium)"
capabilities = ["File Scanning", "URL Analysis", "Domain Reputation", "IP Intelligence", "Behavior Analysis", "YARA Rules"]
+++

## Overview

VirusTotal is Google's free online service that analyzes files and URLs for viruses, worms, trojans, and other malicious content. It aggregates results from 70+ antivirus engines and website scanners.

## Capabilities

| Feature | Description |
|---------|-------------|
| **File Analysis** | Scan files against 70+ AV engines |
| **URL Scanning** | Check URLs for malware and phishing |
| **Domain Intel** | [WHOIS](@/glossary/whois.md), DNS, subdomains, reputation |
| **IP Intelligence** | Geolocation, ASN, passive DNS |
| **Behavior** | Sandbox execution results |
| **Graph** | Relationship visualization |

## Data Available

### File Analysis
- Detection ratio (e.g., 45/70 engines)
- File type and magic bytes
- Hashes (MD5, SHA1, SHA256)
- PE/ELF/Mach-O metadata
- Embedded URLs and IPs
- Sandbox behavior reports

### URL/Domain Analysis
- Categorization (malware, phishing, etc.)
- HTTP response analysis
- Redirects and final URL
- Downloaded files
- Related domains

### IP Intelligence
- Geolocation
- ASN and network owner
- Communicating files
- Downloaded files
- URLs hosted

## Integration

```elixir
# Scan a file
{:ok, result} = Virustotal.scan_file("/path/to/file")

# Check URL reputation
{:ok, report} = Virustotal.url_report("https://example.com")

# Get domain info
{:ok, domain} = Virustotal.domain("example.com")

# Search for related samples
{:ok, files} = Virustotal.search("type:peexe positives:5+")
```

## Query Modifiers

```bash
# Files detected by specific engine
engines:kaspersky positives:1+

# Specific file type
type:pdf tag:exploit

# By signature
signature:"Trojan.Generic"

# By behavior
behavior:"Creates mutex"

# Content search (VT Intelligence)
content:"password"
```

## API Tiers

| Tier | Lookups | Features |
|------|---------|----------|
| Free | 500/day | Basic lookups, rate limited |
| Premium | 20,000/day | Full API, no rate limit |
| VT Intelligence | Unlimited | Content search, YARA, hunting |
| VT Enterprise | Custom | Private scanning, SLA |

## Use Cases

### Threat Hunting
- Search for samples by behavior
- Track malware families
- Monitor campaigns with YARA

### Incident Response
- Quick IOC validation
- File and URL triage
- Attribution research

### Security Operations
- Automated sandboxing
- Alert enrichment
- Blocklist generation

## Related Sources

- [URLScan](/osint/urlscan/) - URL scanning with screenshots and DOM analysis
- [AbuseIPDB](/osint/abuseipdb/) - IP reputation for infrastructure analysis
- [Shodan](/osint/shodan/) - Internet device search for host context
- [Have I Been Pwned](/osint/haveibeenpwned/) - Breach data correlation
- [GreyNoise](/osint/greynoise/) - Internet noise and scanner identification
