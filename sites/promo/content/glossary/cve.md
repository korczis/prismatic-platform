+++
title = "CVE"
weight = 23
[extra]
category = "security"
description = "Standardized identifiers for publicly known cybersecurity vulnerabilities"
related_terms = ["vulnerability-assessment", "penetration-testing", "easm", "security-rating", "risk-score", "threat-intelligence"]
+++

## Definition

CVE (Common Vulnerabilities and Exposures) is a standardized identification system maintained by MITRE Corporation for publicly disclosed cybersecurity vulnerabilities. Each CVE entry receives a unique identifier (e.g., CVE-2024-12345), a description, and references to advisories and patches. The CVSS (Common Vulnerability Scoring System) assigns severity scores from 0.0 to 10.0. CVE data enables consistent vulnerability tracking, prioritization, and remediation across security tools, scanners, and compliance frameworks.

## Context in Prismatic

The Prismatic Platform integrates CVE data within Prismatic Perimeter's security assessment pipeline. External asset scanning checks discovered services against known CVE databases to identify exposed vulnerabilities. Security rating calculations weight CVE severity scores (CVSS) and patch availability when computing A-F grades. The threat intelligence pipeline in the OSINT framework correlates CVE data with Shodan and Censys service fingerprints to assess exploitability. Dependency scanning across the platform's Hex packages checks for known CVEs in the Erlang/Elixir ecosystem.

## Key Characteristics

- **Unique Identifiers**: Standardized CVE-YYYY-NNNNN format enables unambiguous vulnerability reference
- **CVSS Scoring**: Severity ratings from 0.0-10.0 quantify impact for prioritized remediation
- **Public Database**: NVD (National Vulnerability Database) provides searchable CVE data with enrichment
- **Tool Integration**: Security scanners, SIEMs, and compliance tools share CVE as common language

## Related Terms

- [Vulnerability Assessment](@/glossary/vulnerability-assessment.md) - Process that uses CVE data to evaluate exposure
- [Security Rating](@/glossary/security-rating.md) - Grades that factor CVE exposure into scoring
- [Risk Score](@/glossary/risk-score.md) - Quantified risk incorporating CVE severity data
- [Threat Intelligence](@/glossary/threat-intelligence.md) - Intelligence feeds that distribute CVE information
- [EASM](@/glossary/easm.md) - Attack surface management checking assets against CVE databases

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
