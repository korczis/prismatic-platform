+++
title = "OSV.dev"
weight = 59
[extra]
category = "global"
type = "vulnerability"
module = "OsvDev"
description = "Google's open source vulnerability database with ecosystem-specific advisories"
has_api = true
url = "https://osv.dev"
rate_limit = "No rate limit, open API"
capabilities = ["Vulnerability Search", "Package Scanning", "Ecosystem Coverage", "SBOM Analysis", "Dependency Checking", "Advisory Aggregation"]
+++

## Overview

OSV.dev is Google's open-source vulnerability database that aggregates vulnerability advisories from multiple ecosystems into a unified, machine-readable format. It covers vulnerabilities in open-source packages across all major ecosystems including npm, PyPI, crates.io, [Hex](@/glossary/hex.md), Go, Maven, and more. OSV provides precise version-level affected ranges, making it ideal for automated dependency scanning and software composition analysis.

## Data Available

| Data Type | Description |
|-----------|-------------|
| **Vulnerability Details** | Description, severity, affected versions |
| **Affected Packages** | Precise version ranges per ecosystem |
| **Fix Information** | Fixed versions and patch details |
| **References** | [CVE](@/glossary/cve.md) IDs, advisories, patches |
| **Ecosystem Coverage** | npm, PyPI, Go, crates.io, Hex, Maven, etc. |
| **SBOM Integration** | CycloneDX and SPDX format support |

## Use Cases

### Supply Chain Security
- Scan dependencies for known vulnerabilities
- Monitor for new advisories affecting your stack
- Generate vulnerability reports from SBOMs
- Track remediation progress across projects

### Elixir/Hex Security
- Check Hex packages for known vulnerabilities
- Monitor Erlang/[OTP](@/glossary/otp.md) advisories
- Track security fixes across [Elixir](@/glossary/elixir.md) ecosystem
- Integrate with [mix](@/glossary/mix.md) audit workflows

### CI/CD Integration
- Automated vulnerability scanning in pipelines
- Block deployments with critical vulnerabilities
- Generate compliance reports
- Track vulnerability remediation SLAs

## Integration

```elixir
# Query vulnerability by ID
{:ok, vuln} = OsvDev.get("GHSA-xxxx-yyyy-zzzz")

# Scan a package
{:ok, vulns} = OsvDev.query(ecosystem: "Hex", package: "phoenix", version: "1.7.0")

# Batch scan dependencies
{:ok, report} = OsvDev.scan_lockfile("mix.lock")

# Search across ecosystems
{:ok, results} = OsvDev.search("sql injection", ecosystem: "npm")
```

## Related Sources

- [NVD](/osint/nvd/) - National Vulnerability Database
- [Exploit-DB](/osint/exploit-db/) - Exploit proof-of-concepts
- [MITRE ATT&CK](/osint/mitre-attack/) - Adversary technique mapping
- [Nuclei](/osint/nuclei/) - Template-based vulnerability scanning
- [VirusTotal](/osint/virustotal/) - Malware and threat analysis
