+++
title = "Nahlizeni do KN"
weight = 48
[extra]
category = "czech"
type = "property"
module = "NahlizeniKn"
description = "Czech Land Registry remote access - property ownership and encumbrances"
has_api = false
url = "https://nahlizenidokn.cuzk.cz"
rate_limit = "Web interface, no official API"
capabilities = ["Property Search", "Ownership Lookup", "Encumbrance Check", "Parcel Information", "Building Data", "Map Integration"]
+++

## Overview

Nahlizeni do katastru nemovitosti (Remote Access to the Land [Registry](@/glossary/registry-otp.md)) is the public web interface to the Czech Cadastral Office (CUZK) database. It provides free access to basic property information including ownership, encumbrances, property descriptions, and geographic data. For [OSINT](@/glossary/osint.md) purposes, it reveals who owns specific properties, what liens or mortgages exist, and the history of ownership transfers. The complete dataset is the authoritative source for all real estate intelligence in the Czech Republic.

## Data Available

| Data Type | Description |
|-----------|-------------|
| **Ownership** | Current owner name, ownership share, acquisition date |
| **Property Details** | Parcel number, area, land type, building description |
| **Encumbrances** | Mortgages, liens, easements, pre-emption rights |
| **Legal Relations** | Co-ownership, community property, trust holdings |
| **Proceedings** | Active cadastral proceedings (transfers, changes) |
| **Maps** | Cadastral maps with parcel boundaries |

## Use Cases

### Asset Investigation
- Verify real estate holdings of persons of interest
- Identify undisclosed property ownership
- Map property portfolios of corporate entities
- Detect beneficial ownership through corporate property chains

### Financial Due Diligence
- Check encumbrances before financial transactions
- Verify collateral for lending decisions
- Identify hidden liabilities on properties
- Assess total asset value of entities

### Corporate Intelligence
- Map corporate real estate portfolios
- Identify related entities through shared property ownership
- Detect shell companies holding valuable real estate
- Track property transfer patterns

## Search Methods

| Method | Input | Returns |
|--------|-------|---------|
| By Address | Street, city | Parcels at that address |
| By Parcel | Cadastral area + parcel number | Full property detail |
| By Owner | Name or ICO | All owned properties |
| By Proceeding | Proceeding number | Status and details |
| By Map | Interactive map click | Parcel identification |

## Integration

Prismatic Platform integrates CUZK data as part of the Czech entity intelligence pipeline. Property ownership data is correlated with ARES business records, Insolvency Registry filings, and CEDR subsidy data to build comprehensive asset profiles.

```elixir
# Search property by address
{:ok, parcels} = NahlizeniKn.search_address("Praha", "Vinohradska 12")

# Get ownership details
{:ok, ownership} = NahlizeniKn.ownership(cadastral_area: "Praha", parcel: "1234")

# Check encumbrances
{:ok, liens} = NahlizeniKn.encumbrances(property_id)

# Full property portfolio for entity
{:ok, portfolio} = NahlizeniKn.portfolio_by_ico("12345678")
```

## Related Sources

- [CUZK](/osint/cuzk/) - Czech Office for Surveying, Mapping and Cadastre
- [ARES](/osint/ares/) - Czech business registry for entity identification
- [Insolvencni rejstrik](/osint/insolvencni-rejstrik/) - Insolvency proceedings affecting property
- [Justice.cz](/osint/justice-cz/) - Court decisions on property disputes
- [Registr smluv](/osint/registr-smluv/) - Public contracts involving state property
