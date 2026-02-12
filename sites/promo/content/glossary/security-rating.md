+++
title = "Security Rating"
weight = 26
[extra]
description = "A-F grading system with numeric scores (300-900) for organization security posture"
category = "security"
related_app = "prismatic-perimeter"
related_terms = ["easm", "nis2", "zkb", "risk-score", "greynoise", "shodan"]
+++

## Definition

A Security Rating is a quantified assessment of an organization's external security posture, expressed as a letter grade (A through F) with a numeric score ranging from 300 to 900. The rating incorporates evidence from asset discovery, vulnerability assessment, configuration analysis, and compliance posture into a single actionable metric with industry percentile comparison.

## Context in Prismatic

Within the Prismatic Platform, Security Ratings are produced by the Prismatic Perimeter EASM system. Ratings are evidence-based with confidence levels, computed through automated scanning and analysis of an organization's external attack surface. The system competes with commercial platforms like BitSight, Black Kite, and SecurityScorecard, providing comparable rating granularity with the additional capability of NIS2 and ZKB compliance integration.

## Key Characteristics

- **Dual Scale**: Letter grades (A-F) for quick assessment with 300-900 numeric precision for detailed comparison
- **Evidence-Based**: Every rating component is backed by specific evidence with confidence levels
- **Compliance-Integrated**: NIS2 and ZKB compliance posture directly influences the overall rating
- **Industry Percentile**: Ratings include percentile comparison against industry benchmarks

## Related Terms

- [EASM](@/glossary/easm.md) - The system producing security ratings through external scanning
- [NIS2 Directive](@/glossary/nis2.md) - EU compliance factor influencing ratings
- [ZKB](@/glossary/zkb.md) - Czech compliance factor influencing ratings
- [HAWKEYE](@/glossary/hawkeye.md) - Visitor intelligence contributing to security posture
- [Confidence Threshold](@/glossary/confidence-threshold.md) - Rating confidence methodology

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
