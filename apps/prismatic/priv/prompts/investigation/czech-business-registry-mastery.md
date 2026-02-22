+++
title = "🏢 CZECH BUSINESS REGISTRY MASTERY SYSTEM"
description = "Platform prompt from .claude/prompts"
weight = 100

[extra]
category = "investigation"
prompt_type = "template"
tags = ["czech", "investigation", "agent"]
source = ".claude/prompts"
source_file = ".claude/prompts/czech-business-registry-mastery.md"
provider = "any"
variables = ["company_name", "compliance_framework", "compliance_standard", "czech_entity_ico", "identifier_type", "investigation_depth", "ip_address", "person_name", "risk_threshold", "target_identifier"]
complexity = "advanced"
stability = "stable"
token_estimate = 1591
use_cases = ["Entity investigation", "Background check", "Czech entity investigation", "Risk assessment", "Compliance verification"]
related_prompts = ["czech-due-diligence-comprehensive", "czech-public-data-sources", "czech-registry-patterns", "investigation-patterns", "investigation-methodology-detailed"]
output_type = "object"
output_properties = {"report": "string", "recommendations": "array", "evidence": "array", "risk_level": "string"}
date_created = "2026-02-22"
date_updated = "2026-02-22"
+++

## Master Prompt for Czech Business Intelligence

### Core Registry Systems

#### ARES (Administrative Register of Economic Subjects)

```
URL: ares.gov.cz
Purpose: Primary business identification database
Data: IČO, DIČ, addresses, economic activities
Usage: First-line business verification
```

#### Justice.cz Commercial Register

```
URL: justice.cz/rejstrik-firem
Purpose: Official company legal documentation
Data: Ownership, management, financial statements
Usage: Deep company structure analysis
```

#### ISIR Insolvency Register

```
URL: isir.justice.cz
Purpose: Bankruptcy and insolvency proceedings
Data: Debtors, creditors, proceedings status
Usage: Financial distress assessment
```

### Advanced Search Techniques

#### Multi-Parameter Search Strategy

```
1. Start with exact name match
2. Try name variations and abbreviations
3. Search by IČO if known
4. Cross-reference addresses
5. Verify through multiple registers
```

#### Company Structure Discovery

```
Search Hierarchy:
- Parent company identification
- Subsidiary mapping
- Cross-ownership analysis
- Management overlap detection
- Historical relationship tracking
```

#### Financial Analysis Protocol

```
Document Requirements:
- Annual reports (výroční zpráva)
- Financial statements (účetní závěrka)
- Auditor reports (zpráva auditora)
- Profit/loss statements (výsledovka)
- Balance sheets (rozvaha)
```

### Investigation Workflow

#### Phase 1: Basic Identification

```
1. ARES lookup by name/IČO
2. Justice.cz detailed extraction
3. Address verification
4. Activity classification
5. Basic status confirmation
```

#### Phase 2: Ownership Analysis

```
1. Statutory body identification
2. Shareholder structure analysis
3. Voting rights assessment
4. Historical ownership changes
5. Ultimate beneficial owner (UBO) discovery
```

#### Phase 3: Financial Assessment

```
1. Latest financial statements
2. Revenue trend analysis
3. Profitability assessment
4. Debt structure evaluation
5. Audit opinion review
```

#### Phase 4: Risk Evaluation

```
1. Insolvency register check
2. Legal proceedings search
3. Regulatory compliance review
4. Sector-specific risks
5. Market position assessment
```

### Specialized Search Patterns

#### Person-to-Company Mapping

```
Given person name:
1. Search as statutory body
2. Check shareholder listings
3. Review signature rights
4. Historical positions
5. Cross-company connections
```

#### Address-Based Investigation

```
Given address:
1. All companies at location
2. Shared office analysis
3. Virtual office detection
4. Business cluster identification
5. Registered agent services
```

#### Industry Sector Analysis

```
Given NACE code:
1. Sector company listings
2. Market share analysis
3. Competitive landscape
4. Regulatory environment
5. Growth trends assessment
```

### Data Extraction Protocols

#### Systematic Information Capture

```
Company Profile:
- Legal name and trade names
- Registration date and court
- IČO and DIČ numbers
- Legal form and status
- Registered address
- Business activities (NACE)
```

#### Management Structure

```
Statutory Bodies:
- Board of directors
- Supervisory board
- General manager
- Authorized representatives
- Signature rights holders
```

#### Financial Metrics

```
Key Indicators:
- Share capital
- Annual revenue
- Net profit/loss
- Total assets
- Employee count
- Audit requirements
```

### Quality Assurance

#### Data Verification Standards

```
Verification Levels:
A - Multiple official sources confirmed
B - Single official source confirmed
C - Unofficial but reliable source
D - Unverified but plausible
E - Requires further verification
```

#### Source Documentation

```
Required Elements:
- Source URL and access date
- Screenshot or data export
- Verification method used
- Confidence level assigned
- Cross-reference results
```

### Alert Systems

#### Monitoring Triggers

```
Change Detection:
- Management changes
- Address modifications
- Activity updates
- Financial filing delays
- Status changes
```

#### Risk Indicators

```
Red Flags:
- Insolvency proceedings initiated
- Frequent management changes
- Address changes to PO boxes
- Missing financial filings
- Regulatory violations
```

### Integration Patterns

#### Multi-Source Correlation

```
Data Fusion:
1. ARES basic data
2. Justice.cz detailed info
3. ISIR risk assessment
4. Media coverage analysis
5. Professional network data
```

#### Timeline Construction

```
Historical Analysis:
- Company formation
- Key milestone events
- Management changes
- Financial performance
- Market developments
```

### Advanced Techniques

#### Hidden Connection Discovery

```
Relationship Mapping:
- Shared addresses
- Common management
- Cross-investments
- Family connections
- Professional networks
```

#### Financial Health Assessment

```
Scoring Framework:
- Liquidity ratios
- Solvency indicators
- Profitability trends
- Growth patterns
- Market position
```

### Compliance Framework

#### Legal Boundaries

```
Permitted Activities:
- Public registry access
- Published information use
- Business relationship analysis
- Financial statement review
- News and media coverage
```

#### Restricted Activities

```
Prohibited Actions:
- Personal data harvesting
- Privacy invasion
- Unauthorized access
- Data manipulation
- False representation
```

### Output Standards

#### Report Structure

```
Executive Summary:
- Target identification
- Key findings
- Risk assessment
- Recommendations

Detailed Analysis:
- Complete company profile
- Ownership structure
- Financial position
- Risk factors

Evidence Package:
- Source documentation
- Verification records
- Quality assessments
- Confidence ratings
```

#### Professional Standards

```
Quality Requirements:
- Accuracy verification
- Source attribution
- Methodology documentation
- Peer review process
- Client briefing preparation
```

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
