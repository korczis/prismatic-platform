+++
title = "EU Business Registry"
weight = 45
[extra]
category = "eu"
type = "company"
module = "Ebr"
description = "European Business Registry (EBR) and BRIS - interconnected European company registers providing cross-border entity verification"
has_api = true
url = "https://e-justice.europa.eu/489/EN/business_registers__search_for_a_company_in_the_eu.html"
rate_limit = "Public access through e-Justice portal"
capabilities = ["Cross-Border Company Search", "EU-Wide Entity Verification", "Interconnected Register Access", "Branch Registration Data", "Cross-Border Merger Tracking", "Disqualified Director Sharing"]
+++

## Overview

The European Business [Registry](@/glossary/registry-otp.md) (EBR) and its successor, the Business Registers Interconnection System (BRIS), provide interconnected access to company registers across EU/EEA member states. Mandated by EU Directive 2012/17/EU (as amended by Directive 2019/1151/EU), BRIS ensures that all national business registers are interconnected, enabling cross-border company searches, automatic notification of branch registrations, and sharing of disqualified director information.

For [OSINT](@/glossary/osint.md) purposes, BRIS/EBR provides the critical capability to trace corporate structures across European borders. When a Czech company operates a branch in Germany, or a French entity has a subsidiary registered in the Czech Republic, BRIS connects these registrations. This is essential for pan-European due diligence, beneficial ownership tracing, and understanding multi-jurisdictional corporate groups. The system covers 27 EU member states plus Iceland, Liechtenstein, and Norway.

## Data Coverage

| Data Type | Description |
|-----------|-------------|
| **Company Details** | Name, registration number, legal form, status |
| **Registered Office** | Address in home member state |
| **Legal Form** | National legal form with EU classification |
| **Directors** | Directors/officers (where shared by national register) |
| **Branch Registrations** | Cross-border branch registrations |
| **Mergers** | Cross-border merger notifications |
| **Disqualified Directors** | Directors disqualified in any member state |
| **Winding Up** | Cross-border winding-up/insolvency notifications |

### Connected Registers (Key Markets)

| Country | Register | National ID Format |
|---------|----------|-------------------|
| **Czech Republic** | [Justice.cz](@/osint/justice-cz.md) / [VR.cz](@/osint/vr-cz.md) | ICO (8 digits) |
| **Germany** | Handelsregister | HRB/HRA + number |
| **UK** | [Companies House](@/osint/companies-house.md) | Company number (8 digits) |
| **France** | Registre du Commerce (RCS) | SIREN (9 digits) |
| **Netherlands** | Kamer van Koophandel (KvK) | KvK number (8 digits) |
| **Austria** | Firmenbuch | FN + number |
| **Slovakia** | Obchodny register | ICO (8 digits) |
| **Poland** | KRS | KRS number (10 digits) |

### EUID - European Unique Identifier

Every company accessible through BRIS receives a standardized EUID in the format: `{country_code}.{register_code}.{registration_number}`. For example, a Czech s.r.o. might have EUID `CZ.OR.12345678`.

## Integration with Prismatic

EBR/BRIS provides the pan-European entity intelligence layer within the Prismatic platform, enabling cross-border corporate structure tracing and multi-jurisdictional due diligence.

```elixir
# Search across EU registers
{:ok, results} = Ebr.search("Prismatic", country: :all)
# => [
#   %{
#     euid: "CZ.OR.12345678",
#     name: "Prismatic s.r.o.",
#     country: :CZ,
#     register: "Obchodni rejstrik",
#     legal_form: "s.r.o.",
#     status: :active,
#     registration_number: "12345678"
#   },
#   %{
#     euid: "DE.HRB.123456",
#     name: "Prismatic GmbH",
#     country: :DE,
#     register: "Handelsregister",
#     legal_form: "GmbH",
#     status: :active,
#     registration_number: "HRB 123456"
#   }
# ]

# Get company details from specific national register
{:ok, company} = Ebr.get_company("CZ.OR.12345678")

# Find all branches of a company across EU
{:ok, branches} = Ebr.branches("CZ.OR.12345678")

# Check for cross-border mergers
{:ok, mergers} = Ebr.cross_border_mergers(country: :CZ, year: 2025)

# Check disqualified directors across EU
{:ok, disqualified} = Ebr.check_disqualified("Jan Novak", country: :all)

# Trace corporate group across EU
{:ok, group} = Ebr.trace_corporate_group("CZ.OR.12345678")
```

### Pan-European Due Diligence Pipeline

```elixir
defmodule PrismaticPerimeter.DueDiligence.PanEuropean do
  @moduledoc """
  Pan-European due diligence combining BRIS data
  with national registers and sanctions screening.
  """

  def eu_entity_check(euid) do
    with {:ok, entity} <- Ebr.get_company(euid),
         {:ok, branches} <- Ebr.branches(euid),
         {:ok, eu_sanctions} <- EuSanctions.search(entity.name),
         {:ok, ofac_sanctions} <- Ofac.search(entity.name) do
      # Enrich with national register data where available
      national_data = case entity.country do
        :CZ -> fetch_czech_data(entity.registration_number)
        :UK -> fetch_uk_data(entity.registration_number)
        _ -> %{source: :bris_only}
      end

      {:ok, %{
        entity: entity,
        branches: branches,
        national_enrichment: national_data,
        sanctions: %{eu: eu_sanctions, ofac: ofac_sanctions},
        cross_border_risk: assess_cross_border_risk(entity, branches),
        jurisdiction_count: count_jurisdictions(entity, branches)
      }}
    end
  end

  defp fetch_czech_data(ico) do
    with {:ok, ares} <- Ares.get_full_details(ico),
         {:ok, justice} <- JusticeCz.get_company(ico),
         {:ok, insolvency} <- InsolvencniRejstrik.check(ico) do
      %{ares: ares, justice: justice, insolvency: insolvency}
    end
  end
end
```

## Rate Limits and Access

| Aspect | Details |
|--------|---------|
| **Authentication** | None required for e-Justice portal |
| **API** | Web-based search through e-Justice portal; some national APIs |
| **Rate Limit** | Web interface limitations apply |
| **Data Format** | HTML (portal), varies by national register |
| **Cost** | Free search; some national registers charge for extracts |
| **Coverage** | 27 EU + 3 EEA member states |

### Access Notes
- BRIS is primarily accessible through the European e-Justice portal
- Data depth varies by member state (some share more than minimum requirements)
- For detailed data, consider querying national registers directly
- The Czech register provides comprehensive data through BRIS

## Use Cases

### Cross-Border Due Diligence
- Verify entity existence across EU member states
- Trace corporate group structures spanning multiple jurisdictions
- Check for disqualified directors in any EU country
- Combine with [EU Sanctions](@/osint/eu-sanctions.md) for comprehensive screening

### Branch and Subsidiary Tracking
- Identify all EU branches of a parent company
- Monitor cross-border merger activity
- Track entity migration between member states
- Verify branch registrations for compliance

### Multi-Jurisdictional Compliance
- [NIS2](@/glossary/nis2.md) supply chain due diligence across EU borders
- KYC/AML entity verification for cross-border transactions
- Cross-reference with national registers for detailed data
- Combine with [OFAC](@/osint/ofac.md) for US nexus entities

## Related Sources

- [ARES](@/osint/ares.md) - Czech national register (connected via BRIS)
- [Justice.cz](@/osint/justice-cz.md) - Czech Commercial Register (BRIS source)
- [Companies House](@/osint/companies-house.md) - UK register (connected via BRIS)
- [SEC EDGAR](@/osint/sec-edgar.md) - US filings for EU companies listed in US
- [EU Sanctions](@/osint/eu-sanctions.md) - EU [sanctions screening](@/glossary/sanctions-screening.md)
- [OFAC](@/osint/ofac.md) - US sanctions for entities with US exposure
