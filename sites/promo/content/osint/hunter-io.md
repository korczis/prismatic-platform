+++
title = "Hunter.io"
weight = 30
[extra]
icon = "envelope"
color = "cyan"
category = "global"
type = "email"
module = "HunterIo"
source_type = "email"
description = "Email finding and verification platform - discover and validate professional email addresses"
has_api = true
url = "https://hunter.io"
rate_limit = "Free: 25 req/mo, Starter: 500/mo, Growth: 5000/mo"
capabilities = ["Domain Email Search", "Email Finder", "Email Verification", "Company Email Patterns", "Author Finder", "Bulk Verification"]
+++

## Overview

Hunter.io is a leading email intelligence platform that discovers and verifies professional email addresses associated with companies and domains. It crawls billions of web pages, indexes email addresses found in public sources, and identifies the email naming patterns used by organizations. Hunter.io is widely used in sales, recruiting, and [OSINT](@/glossary/osint.md) investigations to find contact information for specific individuals at target organizations.

For OSINT analysts, Hunter.io provides a fast path to identifying individuals within an organization, mapping organizational communication patterns, and verifying the deliverability of discovered email addresses before using them in social engineering assessments or contact attempts.

## Key Features

- Domain-wide email discovery showing all known addresses at an organization
- Individual email finder combining name and domain to predict email addresses
- Real-time email verification with deliverability scoring
- Email pattern detection (e.g., firstname.lastname@company.com)

## Data Points

| Data Type | Description |
|-----------|-------------|
| **Email Addresses** | Professional emails discovered from public sources |
| **Email Patterns** | Organization's email naming convention |
| **Source URLs** | Web pages where the email was found |
| **Confidence Score** | Likelihood that a found or predicted email is valid |
| **Verification Status** | Deliverable, risky, undeliverable, or unknown |
| **Department** | Inferred department from job title and context |

## API Access

Hunter.io provides a [REST API](@/glossary/rest-api.md) at `https://api.hunter.io/v2/` with JSON responses. Authentication is via API key. The free tier includes 25 searches and 50 verifications per month. Paid plans range from Starter (500 searches/mo) to Enterprise (custom). All API endpoints support domain search, email finder, email verification, and account management. [Rate limiting](@/glossary/rate-limiting.md) is per-plan with clear quota tracking.

## Use Cases

- Identifying key personnel at target organizations during reconnaissance
- Building contact lists for authorized social engineering assessments
- Verifying email addresses before outreach or phishing simulation campaigns
- Mapping organizational structure through email pattern analysis
- Cross-referencing discovered emails with breach databases

## Integration

Prismatic Platform integrates Hunter.io as the primary email intelligence source. Discovered emails are correlated with Have I Been Pwned breach data, social media profiles, and company records from business registries. The adapter manages API quota allocation across investigations and caches verification results to minimize redundant API calls.

## Related Sources

- [Have I Been Pwned](/osint/haveibeenpwned/) - Check discovered emails against breach databases
- [SecurityTrails](/osint/securitytrails/) - DNS data for domain intelligence
- [BuiltWith](/osint/builtwith/) - Technology profiling for target domains
- [Shodan](/osint/shodan/) - Infrastructure intelligence for target organizations
- [DNSdumpster](/osint/dnsdumpster/) - DNS reconnaissance for domain mapping
