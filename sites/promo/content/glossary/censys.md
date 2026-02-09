+++
title = "Censys"
weight = 9
[extra]
category = "security"
description = "Internet-wide scan data platform providing comprehensive visibility into hosts, certificates, and services across the public internet."
related_terms = ["shodan", "easm", "signal-plurality", "attack-surface", "greynoise"]
+++

## Definition

Censys is a security intelligence platform that performs continuous internet-wide scans, cataloging hosts, services, certificates, and software across the public internet. Founded by researchers from the University of Michigan, Censys uses the ZMap scanner to achieve comprehensive IPv4 coverage and provides structured, searchable data via API and web interface. Censys differentiates from Shodan through its strong focus on TLS/SSL certificate transparency and its academic rigor in scan methodology.

Censys is widely used for attack surface discovery, certificate monitoring, and exposure analysis.

## Context in Prismatic

Censys serves as a complementary data source alongside Shodan in the Prismatic Perimeter module. The platform queries Censys for certificate data, host services, and autonomous system information during attack surface discovery. As required by the Signal Plurality axiom, Censys findings corroborate or contradict Shodan data, providing the independent second signal needed for confident security assessments.

## Key Characteristics

- **Certificate Focus**: Deep TLS/SSL certificate transparency integration
- **Structured Data**: Well-typed, queryable data model for hosts and services
- **Academic Rigor**: Founded on peer-reviewed scanning methodology (ZMap)
- **API Access**: RESTful API for programmatic integration

## Related Terms

- [Shodan](@/glossary/shodan.md) - Complementary internet scanning platform
- [EASM](@/glossary/easm.md) - Attack surface management consuming Censys data
- [Signal Plurality](@/glossary/signal-plurality.md) - Axiom requiring Censys as corroborating source
- [Attack Surface](@/glossary/attack-surface.md) - What Censys helps discover

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture
