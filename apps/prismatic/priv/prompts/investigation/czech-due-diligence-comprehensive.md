+++
title = "🇨🇿 CZECH REPUBLIC COMPREHENSIVE DUE DILIGENCE SYSTEM"
description = "Platform prompt from .claude/prompts"
weight = 100

[extra]
category = "investigation"
prompt_type = "template"
tags = ["czech", "investigation"]
source = ".claude/prompts"
source_file = ".claude/prompts/czech-due-diligence-comprehensive.md"
provider = "any"
variables = ["company_name", "compliance_framework", "compliance_standard", "czech_entity_ico", "identifier_type", "investigation_depth", "ip_address", "person_name", "risk_threshold", "target_identifier"]
complexity = "advanced"
stability = "stable"
token_estimate = 1108
use_cases = ["Entity investigation", "Background check", "Czech entity investigation", "Due diligence assessment", "Risk assessment"]
related_prompts = ["czech-business-registry-mastery", "comprehensive-european-osint-prompts-library", "czech-public-data-sources", "czech-registry-patterns", "investigation-patterns"]
output_type = "object"
output_properties = {"report": "string", "recommendations": "array", "evidence": "array", "risk_level": "string"}
date_created = "2026-02-22"
date_updated = "2026-02-22"
+++

## Overview

Advanced prompt template for conducting thorough due diligence investigations in the Czech Republic,
leveraging all available public registries, databases, and intelligence sources.

## Core Investigation Framework

### Phase 1: Primary Identity Verification

```
Target: [NAME], [AGE], [LOCATION]
Verify through:
1. ARES Business Registry (ares.gov.cz)
2. Justice.cz Commercial Register
3. ISIR Insolvency Register
4. Electoral Roll (volby.cz)
5. Property Cadastre (cuzk.gov.cz)
```

### Phase 2: Business & Financial Intelligence

```
Business Positions:
- Current company roles
- Historical positions
- Board memberships
- Shareholding structures
- Financial statements analysis

Financial Exposure:
- Bank relationships
- Credit facilities
- Debt obligations
- Insolvency proceedings
- Tax compliance status
```

### Phase 3: Asset Discovery & Valuation

```
Real Estate Portfolio:
- Primary residence
- Commercial properties
- Investment properties
- Development projects
- Agricultural land

Movable Assets:
- Vehicle registrations
- Luxury items
- Art collections
- Intellectual property
```

### Phase 4: Network Analysis

```
Professional Networks:
- Business partners
- Co-investors
- Board colleagues
- Advisory positions

Personal Networks:
- Family connections
- Educational background
- Social affiliations
- Political involvement
```

### Phase 5: Risk Assessment

```
Legal Risks:
- Criminal proceedings
- Civil litigation
- Regulatory violations
- Sanctions screening

Financial Risks:
- Debt exposure
- Market volatility
- Liquidity concerns
- Currency exposure

Operational Risks:
- Key person dependency
- Regulatory changes
- Market disruption
- Competitive threats
```

## Investigation Methodology

### Data Collection Hierarchy

1. **Primary Sources**: Official registries, court filings
1. **Secondary Sources**: Media coverage, industry reports
1. **Tertiary Sources**: Social media, professional networks
1. **Verification**: Cross-reference multiple sources

### Quality Standards

- Minimum 3 source verification for key facts
- Date stamp all information sources
- Assess source reliability (A-E scale)
- Document confidence levels (High/Medium/Low)

### Legal Compliance

- Public information only
- Respect privacy boundaries
- Follow GDPR requirements
- Document legitimate business purpose

## Output Structure

### Executive Summary

- Target identification
- Key findings summary
- Risk assessment overview
- Recommendation level

### Detailed Analysis

- Complete business history
- Asset inventory with valuations
- Network mapping
- Financial position analysis

### Evidence Documentation

- Source citations for all claims
- Confidence level indicators
- Date/time stamps
- Verification status

### Strategic Recommendations

- Partnership suitability
- Investment recommendations
- Risk mitigation strategies
- Monitoring requirements

## Quality Control

### Verification Checklist

- [ ] All major facts triple-verified
- [ ] Sources properly cited
- [ ] Confidence levels assigned
- [ ] Legal compliance confirmed
- [ ] Output format standardized

### Review Process

1. Initial investigation complete
1. Peer review conducted
1. Source verification audit
1. Final quality assessment
1. Approval for distribution

## Escalation Protocols

### Red Flags Requiring Escalation

- Criminal convictions
- Sanctions listings
- Insolvency proceedings
- Regulatory violations
- Significant litigation

### Escalation Procedure

1. Immediate notification to supervisor
1. Enhanced investigation protocols
1. Legal review requirement
1. Senior approval needed
1. Special handling procedures

## Continuous Improvement

### Performance Metrics

- Investigation completion time
- Source verification accuracy
- Client satisfaction scores
- Follow-up accuracy rate

### Process Refinement

- Regular methodology updates
- New source integration
- Technology enhancement
- Training improvements

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
