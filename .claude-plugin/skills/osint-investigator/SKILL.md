---
name: osint-investigator
description: OSINT and intelligence gathering skill - automated reconnaissance, email investigation, and data correlation
allowed-tools: Read, WebFetch, WebSearch, Bash, Grep
---

# OSINT Investigator Skill

## When to Use

Automatically activate when:
- Investigating email addresses or domains
- Performing reconnaissance on targets
- Correlating data from multiple sources
- Analyzing digital footprints
- Building intelligence reports

## Capabilities

### Email OSINT
- Domain verification (MX, SPF, DKIM, DMARC)
- Breach database correlation
- Social media discovery
- Professional network mapping

### Domain Intelligence
- WHOIS analysis
- DNS enumeration
- SSL certificate inspection
- Historical records (Wayback)

### Social Footprint
- Username enumeration
- Profile correlation
- Activity timeline
- Connection mapping

## Investigation Workflow

```
1. Target Definition
   └── Identify scope and constraints

2. Passive Reconnaissance
   ├── Domain analysis
   ├── Public records
   └── Social footprint

3. Data Correlation
   ├── Cross-reference findings
   ├── Timeline construction
   └── Pattern identification

4. Report Generation
   ├── Executive summary
   ├── Detailed findings
   └── Recommendations
```

## Ethical Guidelines

**MANDATORY COMPLIANCE**:
- Only investigate with proper authorization
- Respect privacy boundaries
- No unauthorized access attempts
- Document all activities
- Report illegal findings appropriately

## Available Sources

### Public Records
- Business registrations
- Court records
- Property records
- Patent/trademark databases

### Technical Sources
- DNS records
- SSL certificates
- IP geolocation
- BGP routing

### Social Sources
- LinkedIn (public)
- Twitter/X (public)
- GitHub (public)
- Forums/communities

## Output Format

```markdown
# Intelligence Report: [Target]

## Executive Summary
[Brief overview of findings]

## Target Profile
- Identifiers: [emails, usernames, etc.]
- Domains: [associated domains]
- Presence: [online platforms]

## Findings
### [Category 1]
[Detailed findings with evidence]

### [Category 2]
[Detailed findings with evidence]

## Timeline
[Chronological activity]

## Recommendations
[Next steps, follow-up actions]

## Sources
[List of sources used]
```

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../../docs/ghl/README.md)
