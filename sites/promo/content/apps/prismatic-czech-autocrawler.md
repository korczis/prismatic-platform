+++
title = "Prismatic Czech Autocrawler"
weight = 42
[extra]
icon = "flag"
color = "blue"
description = "Automated crawler for Czech government registries and public data sources"
category = "Collection"
files = "185"
status = "Development"
+++

## Overview

Prismatic Czech Autocrawler automates data collection from Czech government registries and public data sources. It handles the specific authentication patterns, anti-bot protections, and data formats used by Czech public administration portals. The autocrawler maintains fresh copies of [registry](@/glossary/registry-otp.md) data for offline analysis and cross-referencing.

## Key Features

### Registry Integration
- ARES (business registry) bulk data collection
- Justice.cz company filing extraction
- Insolvency registry monitoring
- Public procurement tender tracking

### Czech-Specific Handling
- ICO/DIC validation and formatting
- Czech date and currency parsing
- Diacritics-aware text processing
- Czech legal entity type recognition

### Data Freshness
- Incremental update detection
- Change notification on registry updates
- Historical version preservation
- Data quality validation on import

## Supported Registries

| Registry | Frequency | Data Volume |
|----------|-----------|-------------|
| ARES | Daily | ~3M entities |
| Justice.cz | Daily | ~800K filings |
| Insolvencni rejstrik | Hourly | ~200K proceedings |
| Verejne zakazky | Hourly | ~500K tenders |
| Registr smluv | Hourly | ~3M contracts |
| CEDR | Daily | ~2M subsidies |

## Usage

```elixir
# Run incremental update
{:ok, stats} = PrismaticCzechAutocrawler.update(:ares, mode: :incremental)

# Full sync for a registry
{:ok, stats} = PrismaticCzechAutocrawler.sync(:justice, mode: :full)

# Check data freshness
{:ok, freshness} = PrismaticCzechAutocrawler.freshness()
```
