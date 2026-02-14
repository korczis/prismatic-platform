+++
title = "NVD"
weight = 44
[extra]
icon = "bug"
color = "cyan"
category = "global"
type = "vulnerability"
module = "Nvd"
source_type = "vulnerability"
description = "NIST National Vulnerability Database - the US government repository of CVE vulnerability data with CVSS scoring"
has_api = true
url = "https://nvd.nist.gov"
rate_limit = "Free: 5 req/30sec (no key), 50 req/30sec (with key)"
capabilities = ["CVE Search", "CVSS Scoring", "CPE Matching", "Vulnerability Timeline", "Impact Analysis", "Bulk Data Feeds"]
+++

## Overview

The NVD (National Vulnerability Database) is the US government's authoritative repository of vulnerability management data, maintained by NIST (National Institute of Standards and Technology). It catalogs all CVEs (Common Vulnerabilities and Exposures) with structured analysis including CVSS (Common Vulnerability Scoring System) scores, affected product enumerations (CPE), weakness classifications (CWE), and references to advisories and patches. The NVD processes every [CVE](@/glossary/cve.md) published by MITRE's CVE Program and enriches it with additional analysis.

For [OSINT](@/glossary/osint.md) and security assessments, the NVD is the foundational source for vulnerability intelligence. It provides standardized severity scoring, affected product identification, and remediation guidance that enables systematic vulnerability management across any technology stack.

## Key Features

- Comprehensive CVE catalog with CVSS v3.1 and v4.0 scoring
- CPE (Common Platform Enumeration) for precise affected product matching
- CWE (Common Weakness Enumeration) classification for vulnerability types
- Historical vulnerability data dating back to 1999

## Data Points

| Data Type | Description |
|-----------|-------------|
| **CVE Details** | Vulnerability description, publication date, modification date |
| **CVSS Score** | Base, temporal, and environmental scores with vector strings |
| **Affected Products** | CPE entries identifying vulnerable software and hardware |
| **Weakness Type** | CWE classification of the underlying vulnerability class |
| **References** | Links to advisories, patches, and technical details |
| **Known Exploited** | CISA KEV (Known Exploited Vulnerabilities) catalog flag |

## API Access

The NVD provides a [REST API](@/glossary/rest-api.md) (NVD API 2.0) at `https://services.nvd.nist.gov/rest/json/cves/2.0` with JSON responses. Without an API key, requests are limited to 5 per 30-second window. Free API keys increase this to 50 per 30-second window. The API supports filtering by CVE ID, keyword, CVSS score range, CPE name, date range, and CWE. Bulk data feeds are available as JSON files updated every two hours.

## Use Cases

- Systematic [vulnerability assessment](@/glossary/vulnerability-assessment.md) of detected software versions
- CVSS-based risk prioritization for patch management
- CPE matching to determine whether specific products are affected
- Tracking newly published vulnerabilities relevant to organizational assets
- Compliance reporting requiring standardized vulnerability scoring

## Integration

Prismatic Platform integrates the NVD as the primary vulnerability intelligence source. When technology detection tools (BuiltWith, [Shodan](@/glossary/shodan.md), [Censys](@/glossary/censys.md)) identify software versions on target assets, the platform queries NVD to retrieve all known CVEs for those products. CVSS scores feed into the [Prismatic Perimeter](@/glossary/prismatic-perimeter.md) [security rating](@/glossary/security-rating.md) algorithm. Combined with Exploit-DB exploitability data, the platform produces risk-prioritized vulnerability reports.

## Related Sources

- [Exploit-DB](/osint/exploit-db/) - Public exploits for NVD-cataloged vulnerabilities
- [Shodan](/osint/shodan/) - Service detection revealing vulnerable software
- [BuiltWith](/osint/builtwith/) - Technology detection for CPE matching
- [Censys](/osint/censys/) - Internet scanning for vulnerability context
- [VirusTotal](/osint/virustotal/) - Malware samples exploiting known CVEs
