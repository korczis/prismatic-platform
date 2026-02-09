+++
title = "GreyNoise"
weight = 9
[extra]
category = "security"
description = "Internet noise analysis platform that identifies benign scanners and background noise to reduce false positives in threat detection."
related_terms = ["shodan", "censys", "security-rating", "threat-intelligence"]
+++

## Definition

GreyNoise is a cybersecurity intelligence platform that collects and analyzes internet background noise -- the constant barrage of automated scanning, crawling, and probing that constitutes the internet's "weather." By cataloging which IP addresses are mass-scanning (benign security researchers, search engines, botnets), GreyNoise helps analysts distinguish targeted attacks from opportunistic background noise, dramatically reducing false positives in threat detection.

GreyNoise categorizes traffic as benign, malicious, or unknown, with context on the scanning entity's identity and intent.

## Context in Prismatic

The Prismatic Platform integrates GreyNoise in the Perimeter module to contextualize findings from Shodan and Censys. When an exposed service is detected, GreyNoise data determines whether incoming traffic to that service represents targeted threat activity or background noise. This context significantly improves security rating accuracy by preventing benign scanner activity from inflating risk scores. GreyNoise acts as the third independent signal source for the Signal Plurality axiom.

## Key Characteristics

- **Noise Classification**: Distinguishes targeted attacks from background scanning
- **IP Context**: Identifies scanning entities (researchers, bots, CDNs, malware)
- **False Positive Reduction**: Prevents benign activity from triggering alerts
- **API Integration**: Real-time lookup API for IP reputation and context

## Related Terms

- [Shodan](@/glossary/shodan.md) - Scanning platform complemented by GreyNoise context
- [Censys](@/glossary/censys.md) - Discovery platform complemented by GreyNoise
- [Security Rating](@/glossary/security-rating.md) - Grades improved by noise filtering
- [Threat Intelligence](@/glossary/threat-intelligence.md) - Broader category including GreyNoise

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture
