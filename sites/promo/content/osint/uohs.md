+++
title = "UOHS"
weight = 16
[extra]
icon = "scale"
color = "blue"
category = "czech"
type = "company"
module = "Uohs"
source_type = "legal"
description = "Czech Competition Authority - public decisions on antitrust, mergers, public procurement oversight, and state aid"
has_api = false
url = "https://www.uohs.cz"
rate_limit = "Web scraping only, no official API"
capabilities = ["Antitrust Decisions", "Merger Approvals", "Public Procurement Reviews", "State Aid Decisions", "Cartel Investigations", "Market Dominance Cases"]
+++

## Overview

UOHS (Urad pro ochranu hospodarske souteze) is the Czech Office for the Protection of Competition, the national authority responsible for competition law enforcement, merger control, public procurement supervision, and state aid monitoring. UOHS publishes its administrative decisions, which contain detailed information about investigated companies, market analyses, penalties imposed, and remedies required.

For [OSINT](@/glossary/osint.md) analysts, UOHS decisions reveal competitive dynamics between companies, attempted mergers and acquisitions, cartel behavior, abuse of market dominance, and irregularities in public procurement processes. These decisions often contain non-public business information disclosed during investigations.

## Key Features

- Full-text administrative decisions database searchable by entity
- Merger and acquisition approval records with market analysis
- Public procurement review decisions identifying bid-rigging and irregularities
- Penalty records and compliance obligations imposed on companies

## Data Points

| Data Type | Description |
|-----------|-------------|
| **Antitrust Decisions** | Cartel findings, dominance abuse, anticompetitive agreements |
| **Merger Decisions** | Approval, conditional approval, or prohibition of concentrations |
| **Procurement Reviews** | Decisions on challenged public procurement procedures |
| **State Aid Assessments** | Compatibility reviews of state support measures |
| **Penalty Records** | Fines and sanctions imposed on violating entities |
| **Market Analysis** | Relevant market definitions and competitive assessments |

## API Access

UOHS does not provide an official API. Decision documents are published on the UOHS website in the collections database (sbirky rozhodnuti). Access is through web scraping or manual search. Decisions are published in PDF format with metadata including case number, date, parties involved, and decision type. The Prismatic adapter handles structured extraction from these published documents.

## Use Cases

- Identifying companies involved in cartel investigations or anticompetitive behavior
- Checking merger and acquisition history of target companies
- Reviewing public procurement challenges and irregularities
- Assessing regulatory risk for companies with UOHS enforcement history
- Competitive intelligence through published market analysis in merger decisions

## Integration

Prismatic Platform integrates UOHS decision data as a regulatory intelligence source. Published decisions are parsed and indexed, with entity mentions cross-referenced against ARES company records. The adapter extracts structured information from decision documents including parties, penalties, and market definitions, feeding into the platform's entity risk scoring system.

## Related Sources

- [Verejne zakazky](/osint/verejne-zakazky/) - Public procurement portal reviewed by UOHS
- [ARES](/osint/ares/) - Czech business [registry](@/glossary/registry-otp.md) for entity identification
- [Hlidac statu](/osint/hlidac-statu/) - Government watchdog with procurement analytics
- [Justice.cz](/osint/justice-cz/) - Commercial Register for company structure
- [Registr smluv](/osint/registr-smluv/) - Czech Contract Registry
