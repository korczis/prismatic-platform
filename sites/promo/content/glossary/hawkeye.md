+++
title = "HAWKEYE"
weight = 72
[extra]
description = "Visitor Intelligence system with behavioral analysis and threat detection"
category = "security"
related_app = "prismatic-visitor-intelligence"
related_terms = ["easm", "osint", "threat-intelligence", "color-teams"]
+++

## Definition

HAWKEYE is the platform's Visitor Intelligence system that performs behavioral analysis of web visitors, correlates visitor patterns with threat intelligence, and provides real-time security posture awareness. It combines technical fingerprinting, behavioral profiling, and OSINT enrichment to classify visitors and detect potential threats.

## Context

Within the Prismatic Platform, HAWKEYE is implemented in the `prismatic_visitor_intelligence` application. It complements Prismatic Perimeter's external-facing EASM with internal visitor-facing intelligence. HAWKEYE's behavioral analysis feeds into the platform's broader security ecosystem, providing visitor-level signals that Blue Team's `blue-signal-aggregator` can correlate with external threat intelligence. The system includes OWASP compliance, GDPR-aware data handling, and role-based access control as tracked in the Hawkeye Security & Compliance milestone.

## See Also

- [EASM](/glossary/easm/) - External attack surface complementing HAWKEYE
- [OSINT](/glossary/osint/) - Intelligence enrichment for visitor data
- [Threat Intelligence](/glossary/threat-intelligence/) - Context for visitor classification
- [Blue Team](/glossary/blue-team/) - Consumes HAWKEYE signals
