+++
title = "BuiltWith"
weight = 36
[extra]
icon = "globe"
color = "cyan"
category = "global"
type = "domain"
module = "BuiltWith"
source_type = "domain"
description = "Technology profiling for websites - detect CMS, frameworks, analytics, CDN, and hosting technologies"
has_api = true
url = "https://builtwith.com"
rate_limit = "Free: limited lookups, Basic: $246/mo, Pro: $495/mo"
capabilities = ["Technology Detection", "CMS Identification", "Analytics Tracking", "CDN Detection", "Hosting Provider", "Technology Trends"]
+++

## Overview

BuiltWith is the leading technology profiling platform that identifies the software, frameworks, plugins, analytics tools, CDN providers, and hosting infrastructure used by any website. It tracks over 100,000 web technologies across 673 million websites and maintains historical data on technology adoption and changes. BuiltWith's database is continuously updated through automated web crawling and JavaScript analysis.

For [OSINT](@/glossary/osint.md) investigations, BuiltWith reveals the technical infrastructure of target organizations. This intelligence supports [vulnerability assessment](@/glossary/vulnerability-assessment.md) (identifying outdated software), competitive analysis, and technology-based targeting. Knowing that a target runs a specific CMS version or uses certain analytics tools can inform both defensive and offensive security assessments.

## Key Features

- Detection of 100,000+ web technologies including CMS, frameworks, and plugins
- Historical technology change tracking with timeline view
- Market share analytics for any technology category
- Lead generation based on technology usage patterns

## Data Points

| Data Type | Description |
|-----------|-------------|
| **CMS/Framework** | WordPress, Shopify, React, Django, etc. with version detection |
| **Analytics** | Google Analytics, Mixpanel, Hotjar, and other tracking tools |
| **CDN/Hosting** | Cloudflare, AWS, Azure, GCP, and hosting providers |
| **JavaScript Libraries** | jQuery, Bootstrap, Lodash, and frontend libraries |
| **Payment Systems** | Stripe, PayPal, Braintree and other payment processors |
| **Security Tools** | SSL providers, WAF, bot protection, security headers |

## API Access

BuiltWith provides a [REST API](@/glossary/rest-api.md) with JSON responses. The free tier offers limited lookups through the website. Paid API plans start at $246/month (Basic) and $495/month (Pro). The API supports single domain lookups, bulk queries, and technology-based lead lists. Enterprise plans include historical data access, relationship mapping, and dedicated support. Rate limits vary by plan.

## Use Cases

- Identifying vulnerable software versions on target websites
- Competitive intelligence through technology stack comparison
- Discovering organizations using specific technologies for lead generation
- Assessing the technical maturity of organizations through their tech choices
- Identifying third-party services and potential supply chain risks

## Integration

Prismatic Platform integrates BuiltWith as a technology intelligence source in the [Prismatic Perimeter](@/glossary/prismatic-perimeter.md) [EASM](@/glossary/easm.md) module. Detected technologies are cross-referenced with vulnerability databases (NVD, Exploit-DB) to identify potential security weaknesses. Technology profiles also feed into organizational assessment reports, providing context about the technical sophistication and investment patterns of investigated entities.

## Related Sources

- [SecurityTrails](/osint/securitytrails/) - DNS and domain infrastructure intelligence
- [Shodan](/osint/shodan/) - Service detection from the network perspective
- [NVD](/osint/nvd/) - Vulnerability data for detected software versions
- [Exploit-DB](/osint/exploit-db/) - Exploits for identified technologies
- [Censys](/osint/censys/) - Certificate and service data
