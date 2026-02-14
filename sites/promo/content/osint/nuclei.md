+++
title = "Nuclei Templates"
weight = 58
[extra]
category = "global"
type = "vulnerability"
module = "Nuclei"
description = "Community-powered vulnerability scanner with 7000+ detection templates"
has_api = false
url = "https://nuclei.projectdiscovery.io"
rate_limit = "Self-hosted, unlimited"
capabilities = ["Vulnerability Scanning", "Misconfiguration Detection", "Exposed Panel Discovery", "CVE Detection", "Technology Detection", "Custom Templates"]
+++

## Overview

Nuclei is an open-source vulnerability scanner by ProjectDiscovery that uses YAML-based templates to detect security vulnerabilities, misconfigurations, and exposed services. With over 7,000 community-contributed templates, it covers CVEs, default credentials, exposed panels, misconfigurations, and technology detection. Nuclei's template-driven approach makes it highly extensible and continuously updated by the security community.

## Data Available

| Data Type | Description |
|-----------|-------------|
| **[CVE](@/glossary/cve.md) Detection** | Checks for known CVEs across web applications |
| **Misconfigurations** | Default configs, debug modes, info disclosure |
| **Exposed Panels** | Admin interfaces, login pages, dashboards |
| **Default Logins** | Default credential verification |
| **Technology Stack** | Framework and version detection |
| **Network Services** | [Protocol](@/glossary/protocol.md)-level vulnerability checks |

## Template Categories

| Category | Templates | Coverage |
|----------|-----------|----------|
| CVE | 2,000+ | Known vulnerabilities by CVE ID |
| Misconfiguration | 1,000+ | Default configs, debug endpoints |
| Exposure | 800+ | Admin panels, sensitive files |
| Default Login | 400+ | Default credential pairs |
| Technology | 500+ | Framework and CMS detection |
| DNS | 200+ | Zone transfer, subdomain takeover |
| Network | 300+ | Protocol-specific checks |

## Use Cases

### Vulnerability Assessment
- Rapid scanning of web applications against known CVEs
- Continuous security monitoring with scheduled scans
- Custom template creation for organization-specific checks
- Integration with CI/CD for security-as-code

### Attack Surface Reduction
- Detect exposed admin panels and sensitive endpoints
- Find services with default credentials
- Identify information disclosure vulnerabilities
- Check for misconfigured cloud services

### Compliance Checking
- Verify security headers and configurations
- Check SSL/[TLS](@/glossary/tls.md) configuration quality
- Detect exposed sensitive files (backups, configs)
- Audit web application security controls

## Integration

```elixir
# Run nuclei scan against target
{:ok, results} = Nuclei.scan("example.com", templates: [:cves, :misconfig])

# Check specific CVE
{:ok, vuln} = Nuclei.check("example.com", cve: "CVE-2023-44487")

# Technology detection
{:ok, tech} = Nuclei.detect_tech("example.com")

# Custom template scan
{:ok, results} = Nuclei.scan("example.com", template_path: "/custom/template.yaml")
```

## Related Sources

- [NVD](/osint/nvd/) - National Vulnerability Database for CVE details
- [Exploit-DB](/osint/exploit-db/) - Exploit database with proof-of-concepts
- [Shodan](/osint/shodan/) - Pre-scanned internet asset data
- [MITRE ATT&CK](/osint/mitre-attack/) - TTP mapping for findings
- [FullHunt](/osint/fullhunt/) - [Attack surface](@/glossary/attack-surface.md) discovery platform
