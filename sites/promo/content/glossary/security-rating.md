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

## Context

Within the Prismatic Platform, Security Ratings are produced by the Prismatic Perimeter EASM system. Ratings are evidence-based with confidence levels, computed through automated scanning and analysis of an organization's external attack surface. The system competes with commercial platforms like BitSight, Black Kite, and SecurityScorecard, providing comparable rating granularity with the additional capability of NIS2 and ZKB compliance integration.

## See Also

- [EASM](/glossary/easm/) - The system producing security ratings
- [NIS2 Directive](/glossary/nis2/) - EU compliance factor in ratings
- [ZKB](/glossary/zkb/) - Czech compliance factor in ratings
- [Confidence Threshold](/glossary/confidence-threshold/) - Rating confidence methodology
