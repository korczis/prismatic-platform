+++
title = "Investigation Command Patterns"
description = "Reusable fragment from .claude/fragments"
weight = 100

[extra]
category = "fragment"
prompt_type = "fragment"
tags = ["fragment", "czech", "investigation", "agent", "security"]
source = ".claude/fragments"
source_file = ".claude/fragments/investigation-patterns.md"
provider = "any"
variables = ["company_name", "compliance_standard", "customization_notes", "czech_entity_ico", "domain_name", "email_address", "integration_target", "ip_address", "person_name", "risk_threshold"]
complexity = "intermediate"
stability = "stable"
token_estimate = 3196
use_cases = ["Code snippet integration", "Reusable component", "Czech entity investigation", "Email intelligence gathering", "Due diligence assessment"]
related_prompts = ["investigation-methodology-detailed", "osint-prompts-library", "google-dorks-comprehensive-library", "czech-public-data-sources", "czech-registry-patterns"]
output_type = "object"
output_properties = {"code_snippet": "string", "integration_guide": "string"}
date_created = "2026-02-22"
date_updated = "2026-02-22"
+++

## Subject Detection Patterns

### Email Address Detection
```regex
Email Pattern: ^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$

Examples:
  ✓ korczis@gmail.com
  ✓ john.doe@company.com
  ✓ jan.novak@seznam.cz
  ✓ user+tag@domain.co.uk
  ✗ invalid@
  ✗ @domain.com
  ✗ user@domain
```

### Domain/URL Detection
```regex
Domain Pattern: ^(https?://)?([\da-z\.-]+)\.([a-z\.]{2,6})([\/\w \.-]*)*\/?$

Examples:
  ✓ example.com
  ✓ https://www.example.com
  ✓ sub.domain.example.com
  ✓ example.com/path/to/resource
  ✗ not-a-domain
  ✗ http://
  ✗ .com
```

### Czech Company (IČO) Detection
```regex
IČO Pattern: ^(IČO:?\s*)?[0-9]{8}$

Examples:
  ✓ 12345678
  ✓ IČO: 12345678
  ✓ IČO:12345678
  ✓ ico 12345678
  ✗ 1234567 (too short)
  ✗ 123456789 (too long)
  ✗ 1234567a (not numeric)
```

### Person Name Detection
```regex
Czech Name Pattern: ^[A-ZÁČĎÉĚÍŇÓŘŠŤÚŮÝŽ][a-záčďéěíňóřšťúůýž]+(\s+[A-ZÁČĎÉĚÍŇÓŘŠŤÚŮÝŽ][a-záčďéěíňóřšťúůýž]+)+$
International Pattern: ^[A-Z][a-z]+(\s+[A-Z][a-z]+)+$

Examples:
  ✓ Jan Novák
  ✓ Ondřej Žáruba
  ✓ John Smith
  ✓ Marie Svobodová
  ✗ jan novak (lowercase)
  ✗ JAN NOVAK (uppercase)
  ✗ J.Novák (abbreviation)
```

### Phone Number Detection
```regex
International Pattern: ^(\+\d{1,3}[- ]?)?\d{3}[- ]?\d{3}[- ]?\d{3,4}$
Czech Pattern: ^(\+420)?[- ]?\d{3}[- ]?\d{3}[- ]?\d{3}$

Examples:
  ✓ +420 777 123 456
  ✓ +1 555 123 4567
  ✓ 777123456
  ✓ +420-777-123-456
  ✗ 123 (too short)
  ✗ +abc-123-456 (invalid characters)
```

### IP Address Detection
```regex
IPv4 Pattern: ^((25[0-5]|2[0-4][0-9]|[01]?[0-9][0-9]?)\.){3}(25[0-5]|2[0-4][0-9]|[01]?[0-9][0-9]?)$
IPv6 Pattern: ^(([0-9a-fA-F]{1,4}:){7,7}[0-9a-fA-F]{1,4}|([0-9a-fA-F]{1,4}:){1,7}:|([0-9a-fA-F]{1,4}:){1,6}:[0-9a-fA-F]{1,4})$

Examples:
  ✓ 192.168.1.1
  ✓ 8.8.8.8
  ✓ 2001:0db8:85a3:0000:0000:8a2e:0370:7334
  ✗ 256.1.1.1 (out of range)
  ✗ 192.168.1 (incomplete)
```

### Cryptocurrency Address Detection
```regex
Bitcoin Pattern: ^(bc1|[13])[a-zA-HJ-NP-Z0-9]{25,39}$
Ethereum Pattern: ^0x[a-fA-F0-9]{40}$

Examples:
  ✓ bc1qxy2kgdygjrsqtzq2n0yrf2493p83kkfjhx0wlh
  ✓ 1A1zP1eP5QGefi2DMPTfTL5SLmv7DivfNa
  ✓ 0x742d35Cc6634C0532925a3b844Bc9e7595f0bEb
  ✗ invalid-crypto-address
```

### Physical Address Detection
```regex
Czech Address Pattern: ^[A-Za-záčďéěíňóřšťúůýž\s]+\d+,\s*\d{3}\s*\d{2}\s*[A-Za-záčďéěíňóřšťúůýž\s]+$

Examples:
  ✓ Václavské náměstí 1, 110 00 Praha
  ✓ Hlavní 123, 602 00 Brno
  ✗ Street 123 (no postal code)
  ✗ 123 Street (wrong order)
```

## Investigation Prompt Templates

### Email Investigation Prompt
```markdown
# Email Investigation: {EMAIL}

## Investigation Parameters
- Subject: {EMAIL}
- Depth: {DEPTH}
- Estimated Duration: {DURATION}

## Investigation Objectives
1. Identity Discovery: Full name, age, location, occupation
2. Digital Footprint: Social media profiles, professional networks
3. Network Mapping: Contacts, associations, relationships
4. Location Intelligence: Addresses, property ownership
5. Risk Assessment: Data breaches, security concerns

## Primary Investigation Tracks
Track 1: Multi-engine search and profile discovery
Track 2: Social media and professional network analysis
Track 3: Contact and relationship network mapping
Track 4: Location and property intelligence
Track 5: Data breach and security analysis

## Expected Deliverables
- Complete digital profile
- Social network map
- Location timeline
- Risk assessment
- Evidence package
```

### Domain Investigation Prompt
```markdown
# Domain Investigation: {DOMAIN}

## Investigation Parameters
- Subject: {DOMAIN}
- Depth: {DEPTH}
- Estimated Duration: {DURATION}

## Investigation Objectives
1. Domain Registration: WHOIS, registrar, history
2. Infrastructure Mapping: DNS, hosting, technology stack
3. Security Assessment: SSL/TLS, vulnerabilities
4. Content Analysis: Site structure, purpose
5. Related Assets: Subdomains, related domains

## Primary Investigation Tracks
Track 1: WHOIS and registration analysis
Track 2: DNS and infrastructure mapping
Track 3: Security vulnerability assessment
Track 4: Content and technology analysis
Track 5: Related domain discovery

## Expected Deliverables
- Complete infrastructure report
- Security assessment
- Technology stack analysis
- Related domain mapping
- Evidence package
```

### Czech Company Investigation Prompt
```markdown
# Czech Company Investigation: IČO {ICO}

## Investigation Parameters
- Subject: IČO {ICO}
- Depth: {DEPTH}
- Estimated Duration: {DURATION}

## Investigation Objectives
1. ARES Registry: Complete company profile
2. Commercial Register: Statutory bodies, ownership
3. Financial Analysis: Statements, ratios, trends
4. Legal Intelligence: Court cases, proceedings
5. Property Holdings: Real estate, assets

## Primary Investigation Tracks
Track 1: ARES registry comprehensive analysis
Track 2: Commercial register deep dive
Track 3: Financial statement analysis
Track 4: Legal proceedings and compliance
Track 5: Property and asset investigation

## Expected Deliverables
- Complete due diligence report
- Financial analysis
- Ownership structure
- Legal risk assessment
- Evidence package
```

### Person Investigation Prompt
```markdown
# Person Investigation: {NAME}

## Investigation Parameters
- Subject: {NAME}
- Depth: {DEPTH}
- Estimated Duration: {DURATION}

## Investigation Objectives
1. Identity Verification: Validate identity, location
2. Professional Background: Employment, education
3. Digital Presence: Social media, online activity
4. Property and Assets: Real estate, business ownership
5. Legal Intelligence: Court records, proceedings

## Primary Investigation Tracks
Track 1: Identity verification and validation
Track 2: Professional and educational background
Track 3: Social media and digital presence
Track 4: Property and business ownership
Track 5: Legal and public records

## Expected Deliverables
- Complete personal profile
- Professional background report
- Social network analysis
- Property and asset inventory
- Evidence package
```

## Risk Assessment Prompt Patterns

### Multi-Factor Risk Scoring Template
```yaml
Risk Assessment Framework:
  Identity Risk:
    - Identity verification confidence: {0-100}
    - Multiple identity indicators: {Yes/No}
    - Identity theft concerns: {Low/Medium/High}

  Legal Risk:
    - Criminal record indicators: {Yes/No}
    - Civil litigation history: {Count}
    - Regulatory compliance issues: {Low/Medium/High}

  Financial Risk:
    - Credit risk indicators: {Low/Medium/High}
    - Insolvency proceedings: {Yes/No}
    - Financial red flags: {Count}

  Operational Risk:
    - Business continuity concerns: {Low/Medium/High}
    - Key person dependencies: {Yes/No}
    - Infrastructure vulnerabilities: {Low/Medium/High}

  Reputational Risk:
    - Negative media coverage: {Count}
    - Social sentiment: {Positive/Neutral/Negative}
    - Controversy indicators: {Yes/No}

Overall Risk Score: {0-100}
Risk Classification: {Low/Medium/High/Critical}
```

## Report Generation Patterns

### Executive Summary Template
```markdown
# Executive Summary

## Subject Information
- Subject: {SUBJECT}
- Subject Type: {TYPE}
- Investigation Date: {DATE}
- Investigation Depth: {DEPTH}

## Key Findings
1. {FINDING_1}
2. {FINDING_2}
3. {FINDING_3}
4. {FINDING_4}
5. {FINDING_5}

## Risk Assessment
- Overall Risk Score: {SCORE}/100
- Risk Classification: {CLASSIFICATION}
- Primary Risk Factors:
  - {RISK_FACTOR_1}
  - {RISK_FACTOR_2}
  - {RISK_FACTOR_3}

## Immediate Recommendations
1. {RECOMMENDATION_1}
2. {RECOMMENDATION_2}
3. {RECOMMENDATION_3}

## Investigation Scope
- Sources Consulted: {COUNT}
- Data Points Collected: {COUNT}
- Confidence Level: {PERCENTAGE}%
- Investigation Duration: {HOURS} hours
```

### Detailed Findings Template
```markdown
# Detailed Investigation Findings

## Subject Profile
### Identity Information
- Full Name: {NAME}
- Date of Birth: {DOB}
- Location: {LOCATION}
- Contact: {CONTACT}

### Professional Background
- Current Employer: {EMPLOYER}
- Position: {POSITION}
- Industry: {INDUSTRY}
- Education: {EDUCATION}

### Digital Presence
- Email Addresses: {EMAILS}
- Social Media Profiles: {PROFILES}
- Professional Networks: {NETWORKS}
- Websites: {WEBSITES}

## Network Analysis
### Direct Connections (1st Degree)
- Family: {FAMILY_COUNT}
- Professional: {PROFESSIONAL_COUNT}
- Social: {SOCIAL_COUNT}

### Relationship Map
{NETWORK_DIAGRAM}

## Financial Intelligence
### Assets and Holdings
- Real Estate: {PROPERTY_COUNT}
- Business Interests: {BUSINESS_COUNT}
- Estimated Net Worth: {NET_WORTH}

### Financial Risk Indicators
- Credit Risk: {CREDIT_RISK}
- Insolvency Risk: {INSOLVENCY_RISK}
- Financial Red Flags: {RED_FLAGS}

## Risk Assessment
### Risk Breakdown
- Identity Risk: {IDENTITY_RISK}
- Legal Risk: {LEGAL_RISK}
- Financial Risk: {FINANCIAL_RISK}
- Operational Risk: {OPERATIONAL_RISK}
- Reputational Risk: {REPUTATIONAL_RISK}

### Overall Assessment
- Risk Score: {SCORE}/100
- Classification: {CLASSIFICATION}
- Confidence: {CONFIDENCE}%

## Evidence Index
- Total Sources: {SOURCE_COUNT}
- Screenshots: {SCREENSHOT_COUNT}
- Documents: {DOCUMENT_COUNT}
- Verification Status: {VERIFICATION}
```

## Quality Assurance Patterns

### Source Verification Checklist
```yaml
Source Verification Standards:
  Primary Sources (Official):
    - Government registries: ✓ Verified
    - Court records: ✓ Verified
    - Official databases: ✓ Verified
    Confidence Boost: +10%

  Secondary Sources (Professional):
    - Professional databases: ✓ Cross-referenced
    - Industry reports: ✓ Cross-referenced
    - Media sources: ✓ Cross-referenced
    Confidence Boost: +5%

  Tertiary Sources (Public):
    - Social media: ✓ Validated
    - Public forums: ✓ Validated
    - User-generated content: ✓ Validated
    Confidence Boost: +0%

Minimum Verification Standard:
  - Critical facts: 3+ source confirmation
  - Standard facts: 2+ source confirmation
  - Supporting facts: 1+ source confirmation
```

### Data Quality Assessment
```yaml
Data Quality Metrics:
  Completeness:
    - Required fields populated: {PERCENTAGE}%
    - Optional fields populated: {PERCENTAGE}%
    - Data gaps identified: {COUNT}

  Accuracy:
    - Cross-verified facts: {PERCENTAGE}%
    - Conflicting data points: {COUNT}
    - Unverified claims: {COUNT}

  Timeliness:
    - Data age (days): {DAYS}
    - Last updated: {DATE}
    - Historical completeness: {PERCENTAGE}%

  Relevance:
    - Investigation relevance: {PERCENTAGE}%
    - Information value: {HIGH/MEDIUM/LOW}
    - Actionability: {PERCENTAGE}%
```

## Agent Coordination Patterns

### Multi-Agent Task Distribution
```yaml
Email Investigation Agent Coordination:
  Primary Agent: email-intelligence-specialist
    Tasks:
      - Multi-engine search orchestration
      - Profile discovery and extraction
      - Email validation and verification
      - Primary report compilation

  Supporting Agent 1: osint-intelligence-operative
    Tasks:
      - Social media intelligence gathering
      - Public records analysis
      - Data breach database search
      - Supporting evidence collection

  Supporting Agent 2: social-media-network-analyst
    Tasks:
      - Network relationship mapping
      - Social graph construction
      - Influence analysis
      - Behavioral pattern recognition

  Supporting Agent 3: cross-border-identity-specialist
    Tasks:
      - Identity validation across jurisdictions
      - International records search
      - Cross-border correlation
      - Identity confidence scoring
```

### Progress Reporting Pattern
```markdown
## Investigation Progress Report

### Current Status
- Phase: {PHASE_NAME}
- Progress: {PERCENTAGE}%
- Elapsed Time: {HOURS} hours
- Estimated Completion: {HOURS} hours remaining

### Completed Tracks
✓ Track 1: {TRACK_NAME} - {FINDINGS_COUNT} findings
✓ Track 2: {TRACK_NAME} - {FINDINGS_COUNT} findings
⏳ Track 3: {TRACK_NAME} - In progress
⏳ Track 4: {TRACK_NAME} - Pending
⏳ Track 5: {TRACK_NAME} - Pending

### Key Discoveries
- {DISCOVERY_1}
- {DISCOVERY_2}
- {DISCOVERY_3}

### Next Steps
1. {NEXT_STEP_1}
2. {NEXT_STEP_2}
3. {NEXT_STEP_3}
```

---

**Pattern Library Status**: COMPLETE
**Integration**: Ready for investigation workflow
**Quality**: Production-ready patterns and templates
**Maintenance**: Regular updates with new patterns

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
