+++
title = "CUZK"
weight = 12
[extra]
icon = "document-text"
color = "blue"
category = "czech"
type = "company"
module = "Cuzk"
source_type = "registry"
description = "Czech Cadastral Office - land and property ownership registry for the Czech Republic"
has_api = true
url = "https://www.cuzk.cz"
rate_limit = "DPMR/WSDP services, registered access required"
capabilities = ["Property Search", "Ownership Lookup", "Parcel Information", "Building Registry", "Title Deed Access", "Geospatial Data"]
+++

## Overview

CUZK (Cesky urad zememericky a katastralni) is the Czech Office for Surveying, Mapping, and Cadastre. It maintains the official land [registry](@/glossary/registry-otp.md) (katastr nemovitosti) containing records of all real estate ownership, encumbrances, liens, and easements across the Czech Republic. The cadastral database covers approximately 23 million parcels and is the authoritative source for property ownership verification.

For [OSINT](@/glossary/osint.md) investigations, CUZK reveals property holdings of individuals and companies, enabling asset tracing, wealth assessment, and identification of hidden beneficial ownership through property networks.

## Key Features

- Complete property ownership records for the entire Czech Republic
- Historical ownership chain (list vlastnictvi) for any parcel
- Geospatial visualization through the CUZK map portal
- Encumbrance and lien records including mortgages and easements

## Data Points

| Data Type | Description |
|-----------|-------------|
| **Ownership Records** | Current and historical owners of every parcel and building |
| **Parcel Information** | Area, land use type, cadastral territory, protection status |
| **Building Data** | Building type, purpose, address, floor count |
| **Encumbrances** | Mortgages, liens, easements, pre-emptive rights |
| **Title Deeds** | Full listy vlastnictvi with all rights and obligations |
| **Geospatial Data** | Cadastral maps, parcel boundaries, coordinate systems |

## API Access

CUZK provides several data access channels. The free nahlizeni.cuzk.cz web portal allows basic lookups. Programmatic access is available through the DPMR (Dalkovy pristup do katastru nemovitosti) service requiring registration and per-query fees. Bulk data exports are available through RUIN and VFK formats. The WSDP web services offer structured queries for registered users.

## Use Cases

- Asset tracing and wealth profiling through property ownership analysis
- Identifying undisclosed property holdings of politically exposed persons
- Verifying collateral for financial due diligence
- Mapping corporate real estate portfolios by ICO
- Detecting property transfers that may indicate asset hiding

## Integration

Prismatic Platform integrates CUZK data for asset intelligence and property-based [entity resolution](@/glossary/entity-resolution.md). Property ownership records are cross-referenced with ARES company data, Justice.cz beneficial ownership records, and Insolvency Register proceedings to build comprehensive asset profiles. The adapter handles the CUZK-specific data formats and maps them to the platform's unified entity model.

## Related Sources

- [ARES](/osint/ares/) - Czech business registry for owner company identification
- [Justice.cz](/osint/justice-cz/) - Commercial Register with company directors
- [Insolvencni rejstrik](/osint/insolvencni-rejstrik/) - Insolvency proceedings affecting property
- [Registr smluv](/osint/registr-smluv/) - Public contracts related to property transactions
- [VR.cz](/osint/vr-cz/) - Czech public registers with beneficial owners
