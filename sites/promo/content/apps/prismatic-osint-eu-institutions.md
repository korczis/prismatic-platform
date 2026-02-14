+++
title = "Prismatic OSINT EU Institutions"
weight = 66
[extra]
icon = "flag"
color = "blue"
description = "EU institutional data adapters - ECB, Europol, EU sanctions, and regulatory bodies"
category = "OSINT"
files = "150"
status = "Production"
+++

## Overview

Prismatic [OSINT](@/glossary/osint.md) EU Institutions provides adapters for European Union institutional data sources. It integrates with EU sanctions lists, ECB financial data, Europol threat assessments, and EU regulatory databases for comprehensive European intelligence collection.

## Key Features

### EU Sanctions
- Consolidated EU sanctions list screening
- Real-time update monitoring
- Entity matching with fuzzy name resolution
- Sanctions program categorization

### Financial Intelligence
- ECB reference rates and monetary data
- EU trade statistics
- Financial regulation entity lists
- State aid database access

### Regulatory Data
- EU regulatory body decision databases
- European Chemicals Agency (ECHA) data
- European Medicines Agency (EMA) authorization
- EU procurement data (TED)

## Integrated Sources

| Source | Data Type | Key Capability |
|--------|-----------|----------------|
| EU Sanctions List | Sanctions | Consolidated restrictive measures |
| TED (Tenders) | Procurement | EU-wide public procurement |
| ECB | Financial | Exchange rates, monetary statistics |
| Europol | Threat | SOCTA, IOCTA threat assessments |
| ECHA | Regulatory | Chemical substance registration |
| EMA | Regulatory | Medicinal product authorization |

## Usage

```elixir
# EU sanctions screening
{:ok, result} = PrismaticOsintEuInstitutions.sanctions_screen("Entity Name")

# EU procurement search
{:ok, tenders} = PrismaticOsintEuInstitutions.ted_search(
  keywords: "cybersecurity", country: "CZ")

# ECB data
{:ok, rates} = PrismaticOsintEuInstitutions.ecb_rates(:CZK)
```
