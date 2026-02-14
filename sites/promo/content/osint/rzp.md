+++
title = "RZP"
weight = 21
[extra]
category = "czech"
type = "company"
module = "Rzp"
description = "Czech Trade Licensing Register (Zivnostensky rejstrik) for business license verification"
has_api = true
url = "https://www.rzp.cz"
rate_limit = "No official limit, recommended 1 req/sec"
capabilities = ["License Search", "ICO Lookup", "License Type Verification", "Person Search", "License History", "Business Activity Classification"]
+++

## Overview

RZP (Rejstrik zivnostenskeho podnikani) is the Czech Republic's Trade Licensing Register, maintained by the Ministry of Industry and Trade. It contains records of all trade licenses (zivnostenska opravneni) issued to natural and legal persons conducting business in the Czech Republic.

While [ARES](/osint/ares/) aggregates trade license data, RZP is the authoritative source maintained by the licensing authorities themselves. It provides detailed information about license types, validity, scope of authorized activities, and any restrictions or suspensions.

## Data Coverage

| Data Type | Description |
|-----------|-------------|
| **License Holder** | Name, ICO, address of the licensed entity |
| **License Type** | Volna (free), Remeslna (craft), Vazana (regulated), Koncesovana (concession) |
| **Business Activities** | Authorized scope of trade activities |
| **Validity** | License issue date, expiry, and current status |
| **Responsible Person** | Named responsible representative for regulated trades |
| **Suspensions** | Any license suspensions or restrictions |
| **Licensing Authority** | Which office issued the license |
| **Establishment Addresses** | Physical locations where the trade is conducted |

### License Types (Czech Trade Law)

| Type | Czech Name | Requirements |
|------|-----------|-------------|
| **Free Trade** | Volna zivnost | Registration only, no special qualifications |
| **Craft Trade** | Remeslna zivnost | Professional qualification required |
| **Regulated Trade** | Vazana zivnost | Specific education or certification |
| **Concession Trade** | Koncesovana zivnost | State approval + qualifications |

## Integration with Prismatic

RZP integrates with the Prismatic platform as part of the Czech [registry](@/glossary/registry-otp.md) intelligence pipeline, feeding into due diligence, compliance, and entity verification workflows.

```elixir
# Search by company ICO
{:ok, licenses} = Rzp.get_licenses("12345678")
# => [
#   %{
#     type: :volna,
#     activity: "Vyroby, obchod a sluzby neuvedene v prilohach 1 az 3 zivnostenskeho zakona",
#     valid_from: ~D[2020-01-15],
#     valid_to: nil,
#     status: :active
#   },
#   %{
#     type: :remeslna,
#     activity: "Hostinska cinnost",
#     valid_from: ~D[2021-06-01],
#     valid_to: nil,
#     status: :active,
#     responsible_person: "Jan Novak"
#   }
# ]

# Search by person name
{:ok, results} = Rzp.search_person(first_name: "Jan", last_name: "Novak")

# Search by business activity
{:ok, entities} = Rzp.search_activity("Hostinska cinnost")

# Verify license status
{:ok, status} = Rzp.verify_license("12345678", activity: "Hostinska cinnost")
# => %{valid: true, type: :remeslna, status: :active}

# Get complete license history (including expired/suspended)
{:ok, history} = Rzp.license_history("12345678")

# Check for any suspensions
{:ok, suspensions} = Rzp.check_suspensions("12345678")
```

### Entity Verification Pipeline

```elixir
defmodule PrismaticPerimeter.Verification.CzechEntityVerifier do
  @moduledoc """
  Verifies Czech business entity legitimacy by cross-referencing
  ARES, Justice.cz, and RZP data.
  """

  def verify_entity(ico) do
    with {:ok, ares} <- Ares.get_by_ico(ico),
         {:ok, licenses} <- Rzp.get_licenses(ico),
         {:ok, justice} <- JusticeCz.get_company(ico) do
      {:ok, %{
        entity_exists: true,
        name_consistent: ares.nazev == justice.name,
        active_licenses: Enum.count(licenses, &(&1.status == :active)),
        has_required_licenses: verify_required_licenses(ares, licenses),
        statutory_bodies_current: check_statutory_bodies(justice),
        risk_indicators: identify_risk_indicators(ares, licenses, justice)
      }}
    end
  end

  defp verify_required_licenses(ares, licenses) do
    # Cross-reference declared business activities with held licenses
    required = extract_regulated_activities(ares.predmety_podnikani)
    held = Enum.map(licenses, & &1.activity)
    Enum.all?(required, &(&1 in held))
  end
end
```

## Rate Limits and Access

| Aspect | Details |
|--------|---------|
| **Authentication** | None required (public register) |
| **Rate Limit** | No official limit; responsible use recommended |
| **Data Format** | HTML (web interface), partial XML support |
| **Cost** | Free access |
| **Language** | Czech only |
| **Coverage** | All active and historical trade licenses |

### Technical Notes
- No official [REST API](@/glossary/rest-api.md); data accessed via web scraping or ARES integration
- [ARES](/osint/ares/) provides a structured API that includes RZP data
- Historical data available for expired and suspended licenses
- Establishment addresses may differ from registered company address

## Use Cases

### Business License Verification
- Verify that a company holds required licenses for claimed activities
- Check for suspended or revoked licenses
- Identify responsible persons for regulated trades

### Due Diligence
- Part of comprehensive Czech entity verification alongside [ARES](/osint/ares/) and [Justice.cz](/osint/justice-cz/)
- Verify business scope matches claimed operations
- Cross-reference license data with [Insolvency Register](/osint/insolvencni-rejstrik/)

### Compliance
- KYC verification of Czech business entities
- Supply chain vendor verification for [NIS2](/apps/prismatic-compliance/) compliance
- Anti-money laundering checks for regulated activities

## Related Sources

- [ARES](/osint/ares/) - Aggregated Czech business register (includes RZP data)
- [Justice.cz](/osint/justice-cz/) - Commercial Register with filings
- [Insolvency Register](/osint/insolvencni-rejstrik/) - Insolvency proceedings
- [VR.cz](/osint/vr-cz/) - Czech Business Registry
- [EU Sanctions](/osint/eu-sanctions/) - EU sanctions list for compliance screening
