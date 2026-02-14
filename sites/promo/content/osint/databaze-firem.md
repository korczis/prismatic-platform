+++
title = "Databaze firem"
weight = 53
[extra]
category = "czech"
type = "company"
module = "DatabazeFirem"
description = "Czech business directory with company profiles, contacts, and financial data"
has_api = false
url = "https://www.databazeknih.cz"
rate_limit = "Web interface, no official API"
capabilities = ["Company Search", "Contact Information", "Financial Summaries", "Industry Classification", "Business Relationships", "Regional Analysis"]
+++

## Overview

Databaze firem is a comprehensive Czech business directory aggregating company information from official registries and commercial sources. It provides searchable profiles of Czech businesses including contact details, industry classification, financial summaries, and organizational relationships. For [OSINT](@/glossary/osint.md) analysis, it serves as a quick-access aggregator that combines data from multiple official sources into a single searchable interface.

## Data Available

| Data Type | Description |
|-----------|-------------|
| **Company Profiles** | Name, ICO, DIC, legal form, registered address |
| **Contact Details** | Phone, email, website, social media |
| **Financial Data** | Revenue ranges, employee counts, turnover |
| **Industry Classification** | CZ-NACE codes and business activities |
| **Management** | Directors, board members, statutory representatives |
| **Related Entities** | Subsidiaries, parent companies, branches |

## Use Cases

### Business Intelligence
- Quick company lookup and verification
- Contact discovery for outreach and investigation
- Industry analysis and competitive mapping
- Regional business landscape assessment

### Due Diligence
- Initial screening of business partners
- Verify company existence and active status
- Cross-reference management with other registries
- Identify related companies and group structures

### Market Research
- Map industry participants by CZ-NACE code
- Analyze business density by region
- Identify potential clients or partners
- Track new company registrations

## Integration

Prismatic Platform uses business directory data as a supplementary source for Czech entity enrichment, cross-referencing with authoritative ARES data.

```elixir
# Search companies
{:ok, results} = DatabazeFirem.search("Example s.r.o.")

# Get company detail
{:ok, company} = DatabazeFirem.detail(ico: "12345678")

# Search by industry
{:ok, companies} = DatabazeFirem.by_nace("62.01")
```

## Related Sources

- [ARES](/osint/ares/) - Authoritative Czech business [registry](@/glossary/registry-otp.md)
- [Justice.cz](/osint/justice-cz/) - Official commercial register
- [RZP](/osint/rzp/) - Czech trade licensing register
- [Open Corporates](/osint/open-corporates/) - Global company data
- [Hlidac statu](/osint/hlidac-statu/) - Government watchdog analytics
