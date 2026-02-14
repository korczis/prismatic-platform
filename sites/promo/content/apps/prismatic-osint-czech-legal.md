+++
title = "Prismatic OSINT Czech Legal"
weight = 33
[extra]
icon = "scale"
color = "amber"
description = "Czech legal and regulatory OSINT adapters - courts, insolvency, and public procurement"
category = "OSINT"
files = "240"
status = "Production"
+++

## Overview

Prismatic [OSINT](@/glossary/osint.md) Czech Legal provides specialized adapters for Czech legal and regulatory intelligence sources. It integrates with court registries, insolvency databases, public procurement portals, and regulatory bodies to support legal due diligence, compliance monitoring, and risk assessment within the Czech Republic.

## Key Features

### Court Intelligence
- Commercial register (Justice.cz) integration
- Court decision search and tracking
- Insolvency proceeding monitoring
- Execution and enforcement data

### Regulatory Data
- UOHS (competition authority) decisions
- CNB (central bank) regulated entity lists
- DPH (VAT) registration verification
- Trade licensing (RZP) data

### Public Procurement
- Verejne zakazky tender monitoring
- Contract award tracking
- Supplier performance history
- Procurement anomaly detection

## Integrated Sources

| Source | Data Type | Key Capability |
|--------|-----------|----------------|
| Justice.cz | Legal | Commercial register, court filings |
| Insolvencni rejstrik | Legal | Insolvency proceedings |
| Verejne zakazky | Procurement | Public tenders and awards |
| UOHS | Regulatory | Competition decisions |
| CNB | Financial | Regulated entities |
| DPH | Tax | VAT registration status |

## Usage

```elixir
# Full legal profile for Czech entity
{:ok, profile} = PrismaticOsintCzechLegal.legal_profile(ico: "12345678")

# Check insolvency status
{:ok, status} = PrismaticOsintCzechLegal.insolvency_check(ico: "12345678")

# Public procurement history
{:ok, history} = PrismaticOsintCzechLegal.procurement_history(ico: "12345678")
```
