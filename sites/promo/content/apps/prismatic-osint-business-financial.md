+++
title = "Prismatic OSINT Business"
weight = 32
[extra]
icon = "building-office"
color = "emerald"
description = "Business and financial OSINT adapters - company data, sanctions, and financial intelligence"
category = "OSINT"
files = "310"
status = "Production"
+++

## Overview

Prismatic [OSINT](@/glossary/osint.md) Business provides adapters for business and financial intelligence sources. It integrates with corporate registries, sanctions databases, financial disclosure systems, and business intelligence platforms to build comprehensive entity profiles for due diligence and risk assessment.

## Key Features

### Company Intelligence
- Multi-[registry](@/glossary/registry-otp.md) company search and verification
- Officer and director identification
- Corporate structure mapping (parent/subsidiary)
- Filing and disclosure tracking

### Financial Intelligence
- [Sanctions screening](@/glossary/sanctions-screening.md) across OFAC, EU, UN lists
- PEP (Politically Exposed Person) identification
- Adverse media monitoring
- Financial statement analysis

### Czech Business Sources
- ARES integration (business registry)
- Justice.cz (commercial register)
- RZP (trade licenses)
- CEDR (subsidy tracking)

## Integrated Sources

| Source | Data Type | Key Capability |
|--------|-----------|----------------|
| Open Corporates | Company | Global corporate data |
| Crunchbase | Business | Startup and funding data |
| OFAC | Sanctions | US sanctions screening |
| EU Sanctions | Sanctions | EU restrictive measures |
| ARES | Company | Czech business registry |
| CEDR | Financial | Czech subsidy tracking |

## Usage

```elixir
# Full company profile
{:ok, profile} = PrismaticOsintBusiness.company_profile(ico: "12345678")

# Sanctions screening
{:ok, result} = PrismaticOsintBusiness.sanctions_check("Entity Name")

# Cross-registry verification
{:ok, verified} = PrismaticOsintBusiness.verify_entity(
  name: "Example s.r.o.",
  ico: "12345678",
  sources: [:ares, :justice, :open_corporates]
)
```
