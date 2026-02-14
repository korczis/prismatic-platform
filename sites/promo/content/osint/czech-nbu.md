+++
title = "NBU / Czech Security Authority"
weight = 60
[extra]
category = "czech"
type = "regulatory"
module = "CzechNbu"
description = "Czech National Security Authority - clearance registry and cybersecurity"
has_api = false
url = "https://nbu.cz"
rate_limit = "Public website, restricted data"
capabilities = ["Security Clearance Registry", "Classified Info Handling", "Cybersecurity Standards", "Supplier Verification", "NATO/EU Clearance", "Industrial Security"]
+++

## Overview

The National Security Authority (NBU - Narodni bezpecnostni urad) is the Czech Republic's central authority for security clearances, classified information protection, and cybersecurity governance. It maintains registries of security-cleared entities and individuals, administers the national security clearance process, and sets cybersecurity standards. For [OSINT](@/glossary/osint.md), NBU data reveals which companies and individuals hold security clearances and are authorized to handle classified information.

## Data Available

| Data Type | Description |
|-----------|-------------|
| **Entity Clearances** | Companies with facility security clearance |
| **Clearance Levels** | Confidential, Secret, Top Secret, NATO/EU |
| **Cybersecurity Standards** | National cybersecurity requirements |
| **Certification** | Certified products and systems for classified use |
| **Legislation** | Security-related laws and regulations |
| **Audit Reports** | Published compliance assessment summaries |

## Use Cases

### Supply Chain Security
- Verify if a contractor holds required security clearances
- Assess cleared supplier landscape for defense contracts
- Check clearance validity and scope
- Identify companies authorized for classified work

### Competitive Intelligence
- Map defense and security industry participants
- Identify cleared subcontractors and partners
- Track clearance grants and revocations
- Assess market access barriers in cleared sectors

### Compliance Assessment
- Verify cybersecurity standard compliance
- Check product certifications for sensitive environments
- Assess [NIS2](@/glossary/nis2.md) directive alignment
- Track regulatory evolution in Czech cybersecurity

## Integration

```elixir
# Search cleared entities
{:ok, entities} = CzechNbu.search_cleared("Example s.r.o.")

# Verify clearance
{:ok, clearance} = CzechNbu.verify_clearance(ico: "12345678")

# Get cybersecurity standards
{:ok, standards} = CzechNbu.standards(domain: :critical_infrastructure)
```

## Related Sources

- [ARES](/osint/ares/) - Business [registry](@/glossary/registry-otp.md) for entity identification
- [Verejne zakazky](/osint/verejne-zakazky/) - Defense procurement contracts
- [EU Sanctions](/osint/eu-sanctions/) - [Sanctions screening](@/glossary/sanctions-screening.md)
- [Justice.cz](/osint/justice-cz/) - Commercial register data
- [UOHS](/osint/uohs/) - Competition authority decisions
