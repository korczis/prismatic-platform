+++
title = "ERU / Czech Energy Regulator"
weight = 54
[extra]
category = "czech"
type = "regulatory"
module = "Eru"
description = "Czech Energy Regulatory Office - license holders and energy market data"
has_api = false
url = "https://eru.cz"
rate_limit = "Public website, no official API"
capabilities = ["License Search", "Market Data", "Price Regulation", "Consumer Protection", "Operator Registry", "Energy Statistics"]
+++

## Overview

The Energy Regulatory Office (ERU - Energeticky regulacni urad) is the Czech national authority for energy market regulation. It maintains a public [registry](@/glossary/registry-otp.md) of all licensed energy operators in the Czech Republic including electricity generators, distributors, and traders as well as gas and heating companies. For [OSINT](@/glossary/osint.md) purposes, ERU data reveals the energy sector landscape, operator licenses, and regulatory compliance status.

## Data Available

| Data Type | Description |
|-----------|-------------|
| **License Registry** | All licensed energy operators with license details |
| **Operator Details** | Company name, ICO, address, license scope |
| **Market Data** | Energy prices, market statistics, reports |
| **Regulatory Decisions** | Enforcement actions and compliance rulings |
| **Consumer Data** | Complaint statistics, switching rates |
| **Energy Statistics** | Production, consumption, import/export data |

## Use Cases

### Sector Intelligence
- Map all active energy operators in Czech Republic
- Identify new market entrants and license grants
- Track regulatory actions and compliance issues
- Monitor energy market structure changes

### Due Diligence
- Verify energy company licenses and authorized activities
- Check for regulatory sanctions or investigations
- Assess operator compliance history
- Identify beneficial owners of energy assets

### Market Analysis
- Analyze energy price trends and regulation
- Map distribution network operators
- Track renewable energy license growth
- Monitor cross-border energy flows

## Integration

```elixir
# Search energy operators
{:ok, operators} = Eru.search_operators("solar")

# Get operator details
{:ok, detail} = Eru.operator(ico: "12345678")

# List licenses by type
{:ok, licenses} = Eru.licenses(type: :electricity_generation)
```

## Related Sources

- [ARES](/osint/ares/) - Business registry for operator identification
- [Registr smluv](/osint/registr-smluv/) - Energy sector public contracts
- [Verejne zakazky](/osint/verejne-zakazky/) - Energy procurement
- [CEDR](/osint/cedr/) - Subsidies for energy projects
- [Hlidac statu](/osint/hlidac-statu/) - Watchdog analytics on energy sector
