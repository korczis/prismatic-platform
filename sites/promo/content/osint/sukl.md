+++
title = "SUKL"
weight = 33
[extra]
category = "czech"
type = "company"
module = "Sukl"
description = "State Institute for Drug Control (SUKL) - pharmaceutical registry covering medicinal products, pharmacies, clinical trials, and licensed distributors"
has_api = true
url = "https://www.sukl.cz"
rate_limit = "Public database access, API for registered users"
capabilities = ["Drug Registry Search", "Pharmacy Lookup", "Clinical Trial Registry", "Distributor Verification", "Adverse Event Database", "API Numbering"]
+++

## Overview

SUKL (Statni ustav pro kontrolu leciv) is the Czech Republic's pharmaceutical regulatory authority, operating under Act No. 378/2007 Coll. (on Pharmaceuticals). SUKL maintains comprehensive registries of all authorized medicinal products, licensed pharmacies, clinical trials, pharmaceutical distributors, and adverse drug events in the Czech Republic. As the national competent authority under EU pharmaceutical legislation, SUKL data integrates with the European Medicines Agency (EMA) databases.

For [OSINT](@/glossary/osint.md) purposes, SUKL provides essential intelligence for healthcare sector analysis, pharmaceutical company profiling, clinical trial tracking, and supply chain verification. The pharmacy and distributor registries enable verification of licensed entities in the pharmaceutical supply chain, while the drug [registry](@/glossary/registry-otp.md) reveals product portfolios and market authorization status.

## Data Coverage

| Data Type | Description |
|-----------|-------------|
| **Medicinal Products** | Authorized drugs with SUKL codes, ATC classification |
| **Pharmacies** | Licensed pharmacies with addresses and operators |
| **Distributors** | Licensed pharmaceutical distributors |
| **Clinical Trials** | Registered clinical trials in the Czech Republic |
| **Adverse Events** | Pharmacovigilance reports (ADRR) |
| **API Substances** | Active pharmaceutical ingredient registrations |
| **Medical Devices** | Medical device notifications |
| **Pricing** | Maximum prices and reimbursement levels |

### Drug Registry Fields

| Field | Description |
|-------|-------------|
| **SUKL Code** | Unique product identifier |
| **Name** | Brand and generic name |
| **ATC Code** | Anatomical Therapeutic Chemical classification |
| **MAH** | Marketing Authorization Holder |
| **Strength** | Active substance dosage |
| **Form** | Pharmaceutical form (tablet, injection, etc.) |
| **Status** | Authorized, suspended, withdrawn |
| **Reimbursement** | Public health insurance reimbursement level |

## Integration with Prismatic

SUKL provides the pharmaceutical intelligence layer within the Prismatic platform, enabling healthcare sector analysis and supply chain verification.

```elixir
# Search medicinal products
{:ok, drugs} = Sukl.search_drugs("paracetamol")
# => [
#   %{
#     sukl_code: "0012345",
#     name: "Paralen 500",
#     atc_code: "N02BE01",
#     mah: "Zentiva k.s.",
#     strength: "500 mg",
#     form: :tablet,
#     status: :authorized,
#     reimbursement: %{group: "N02BE01", level: :full}
#   }
# ]

# Search pharmacies by location
{:ok, pharmacies} = Sukl.search_pharmacies(city: "Praha")
# => [%{name: "Lekarna U Zlateho lva", address: "...", operator_ico: "12345678", license: "..."}]

# Verify pharmaceutical distributor
{:ok, distributor} = Sukl.verify_distributor("87654321")

# Search clinical trials
{:ok, trials} = Sukl.clinical_trials(sponsor: "Pfizer", status: :ongoing)

# Get product portfolio for a MAH
{:ok, portfolio} = Sukl.mah_portfolio("Zentiva k.s.")

# Check adverse events for a product
{:ok, events} = Sukl.adverse_events(sukl_code: "0012345")
```

### Pharmaceutical Supply Chain Verification

```elixir
defmodule PrismaticPerimeter.Healthcare.SupplyChainVerification do
  @moduledoc """
  Verifies pharmaceutical supply chain entities by cross-referencing
  SUKL licensing data with company registers.
  """

  def verify_pharma_entity(ico) do
    with {:ok, company} <- Ares.get_full_details(ico),
         {:ok, sukl_licenses} <- Sukl.verify_distributor(ico),
         {:ok, rzp_licenses} <- Rzp.get_licenses(ico),
         {:ok, sanctions} <- EuSanctions.search(company.nazev) do
      {:ok, %{
        entity: company,
        sukl_authorization: sukl_licenses,
        trade_licenses: rzp_licenses,
        sanctions_status: sanctions,
        supply_chain_risk: assess_pharma_risk(sukl_licenses, sanctions),
        verification_status: determine_verification(sukl_licenses)
      }}
    end
  end
end
```

## Rate Limits and Access

| Aspect | Details |
|--------|---------|
| **Authentication** | None for public databases; API requires registration |
| **Rate Limit** | No official limit for web access |
| **Data Format** | HTML (web), XML/CSV (data exports) |
| **Cost** | Free access to all public registries |
| **Coverage** | ~70,000 medicinal products, ~7,000 pharmacies |

## Use Cases

### Pharmaceutical Intelligence
- Map market authorization holder portfolios
- Track drug approvals and withdrawals
- Monitor clinical trial activity by sponsor and therapeutic area
- Pricing and reimbursement analysis

### Supply Chain Compliance
- Verify pharmacy and distributor licensing
- Ensure supply chain integrity for pharmaceutical products
- Cross-reference with [ARES](@/osint/ares.md) and [RZP](@/osint/rzp.md) for entity verification
- [NIS2](@/glossary/nis2.md) healthcare sector compliance

### Healthcare Sector Analysis
- Pharmacy density and coverage mapping
- Distributor network analysis
- Combine with [CNB](@/osint/cnb.md) for health insurance entity verification

## Related Sources

- [ARES](@/osint/ares.md) - Entity identification for pharmaceutical companies
- [RZP](@/osint/rzp.md) - Trade license verification for pharmacies
- [Justice.cz](@/osint/justice-cz.md) - Corporate details of pharma companies
- [CEDR](@/osint/cedr.md) - Healthcare sector subsidies
- [EU Sanctions](@/osint/eu-sanctions.md) - [Sanctions screening](@/glossary/sanctions-screening.md) for pharma entities
