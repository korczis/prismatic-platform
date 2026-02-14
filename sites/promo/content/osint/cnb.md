+++
title = "CNB"
weight = 13
[extra]
icon = "chart-bar"
color = "blue"
category = "czech"
type = "company"
module = "Cnb"
source_type = "financial"
description = "Czech National Bank - registry of regulated financial entities, exchange rates, and supervisory data"
has_api = true
url = "https://www.cnb.cz"
rate_limit = "No official limit, public data"
capabilities = ["Regulated Entity Lookup", "License Verification", "Exchange Rate Data", "Financial Institution Registry", "Supervisory Decisions", "AML Obligated Entities"]
+++

## Overview

CNB (Ceska narodni banka) is the central bank of the Czech Republic and the primary financial market [supervisor](@/glossary/supervisor.md). It maintains public registries of all regulated financial entities including banks, insurance companies, investment firms, payment institutions, electronic money issuers, and foreign exchange offices. CNB's ARAD database system also provides comprehensive economic and financial statistics.

For [OSINT](@/glossary/osint.md) and compliance investigations, CNB registries are essential for verifying that financial entities hold valid licenses, identifying the scope of permitted activities, and checking supervisory actions or sanctions imposed on regulated entities.

## Key Features

- Complete [registry](@/glossary/registry-otp.md) of all CNB-licensed financial entities
- License verification with scope of permitted activities
- Historical supervisory decisions and enforcement actions
- Daily exchange rates and comprehensive economic statistics

## Data Points

| Data Type | Description |
|-----------|-------------|
| **Licensed Entities** | Banks, insurers, investment firms, payment institutions |
| **License Details** | License number, date of issue, permitted activities |
| **Supervisory Actions** | Fines, license revocations, warnings, administrative proceedings |
| **Exchange Rates** | Official daily CNB exchange rates for 30+ currencies |
| **Financial Statistics** | ARAD database with economic indicators |
| **AML Registers** | Lists of obligated entities under AML/CFT regulations |

## API Access

CNB provides open data through multiple channels. The ARAD statistical database offers [REST API](@/glossary/rest-api.md) access for exchange rates and economic data. Regulated entity registries are available through the web portal at `https://apl.cnb.cz/apljerrsdad/JERRS.WEB.STRED_SEZNAM.SEZNAM` and as downloadable datasets. No authentication is required for public data. Exchange rate API is freely available in XML and JSON formats.

## Use Cases

- Verifying that a financial entity holds a valid CNB license
- Due diligence on counterparties in financial transactions
- Checking for supervisory actions or sanctions against regulated entities
- Identifying the full scope of activities a financial entity is authorized to perform
- AML/CFT compliance verification of obligated entities

## Integration

Prismatic Platform integrates CNB registry data as a critical compliance verification source. Financial entity lookups are cross-referenced with ARES business data and EU/OFAC sanctions lists to provide comprehensive KYC/AML screening. The adapter automatically validates license status and flags entities with supervisory actions or revoked authorizations.

## Related Sources

- [ARES](/osint/ares/) - Czech business registry for entity identification
- [EU Sanctions](/osint/eu-sanctions/) - EU sanctions list for compliance screening
- [OFAC](/osint/ofac/) - US Treasury sanctions list
- [DPH](/osint/dph/) - Czech VAT payer registry
- [Justice.cz](/osint/justice-cz/) - Commercial Register with company details
