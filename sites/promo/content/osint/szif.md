+++
title = "SZIF"
weight = 61
[extra]
category = "czech"
type = "financial"
module = "Szif"
description = "Czech State Agricultural Intervention Fund - EU agricultural subsidies and grants"
has_api = false
url = "https://szif.cz"
rate_limit = "Public website, open data available"
capabilities = ["Subsidy Recipients", "Payment Data", "CAP Payments", "Rural Development", "Market Intervention", "Cross-Compliance Data"]
+++

## Overview

SZIF (Statni zemedelsky intervencni fond) is the Czech State Agricultural Intervention Fund, the national paying agency for EU Common Agricultural Policy (CAP) funds and national agricultural subsidies. It distributes billions of CZK annually in direct payments, rural development grants, and market intervention measures. SZIF publishes beneficiary data as required by EU transparency regulations, making it a valuable [OSINT](@/glossary/osint.md) source for agricultural sector intelligence and subsidy fraud detection.

## Data Available

| Data Type | Description |
|-----------|-------------|
| **Direct Payments** | Per-hectare payments, greening, young farmer support |
| **Rural Development** | Investment grants, agri-environment measures |
| **Market Intervention** | Wine, fruit, vegetable sector support |
| **Recipient Details** | Name, municipality, payment amount, program |
| **Payment History** | Annual payment records per recipient |
| **Cross-Compliance** | Sanction reductions for non-compliance |

## Use Cases

### Financial Intelligence
- Track agricultural subsidy distribution patterns
- Identify largest subsidy recipients
- Detect potential subsidy fraud indicators
- Map land concentration and ownership

### Due Diligence
- Verify agricultural income claims
- Assess subsidy dependency of agricultural entities
- Check compliance history for business partners
- Cross-reference with land [registry](@/glossary/registry-otp.md) data

### Market Analysis
- Map agricultural production by region
- Track EU fund utilization rates
- Analyze rural development investment patterns
- Monitor sector-specific support programs

## Integration

```elixir
# Search subsidy recipients
{:ok, recipients} = Szif.search("Example Farm s.r.o.")

# Get payment history
{:ok, payments} = Szif.payments(ico: "12345678", year: 2025)

# Regional analysis
{:ok, region} = Szif.by_region("CZ064", year: 2025)
```

## Related Sources

- [CEDR](/osint/cedr/) - Central subsidy register (all sectors)
- [ARES](/osint/ares/) - Business registry for entity identification
- [CUZK](/osint/cuzk/) - Land registry for property verification
- [Nahlizeni do KN](/osint/nahlizeni-kn/) - Property ownership lookup
- [Registr smluv](/osint/registr-smluv/) - Agricultural public contracts
