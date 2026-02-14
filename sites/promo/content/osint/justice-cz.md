+++
title = "Justice.cz"
weight = 20
[extra]
category = "czech"
type = "company"
module = "JusticeCz"
description = "Czech Commercial Register (Obchodni rejstrik) with company filings and statutory body records"
has_api = true
url = "https://or.justice.cz"
rate_limit = "No official limit, recommended 1 req/sec"
capabilities = ["Company Search", "Filing History", "Statutory Bodies", "Financial Statements", "Insolvency Cross-Reference", "Court Documents"]
+++

## Overview

Justice.cz hosts the official Czech Commercial Register (Obchodni rejstrik), maintained by regional courts across the Czech Republic. Unlike [ARES](/osint/ares/), which aggregates data from multiple registers, Justice.cz provides direct access to the source commercial register data including full filing histories, court decisions, and statutory body details.

The Commercial Register is the authoritative legal source for Czech company information. Company existence, legal form changes, mergers, liquidations, and all statutory body appointments are recorded here. For due diligence and compliance purposes, Justice.cz provides the most comprehensive and legally binding data.

## Data Coverage

| Data Type | Description |
|-----------|-------------|
| **Company Details** | Name, ICO, legal form, registered address, date of incorporation |
| **Statutory Bodies** | Directors, board members, supervisory board, proxy holders |
| **Shareholders** | Ownership structure and share capital details |
| **Filing History** | All documents filed with the court (Sbirka listin) |
| **Financial Statements** | Annual reports, balance sheets, P&L (from filings) |
| **Court Decisions** | Liquidation, bankruptcy, mergers, transformations |
| **Branch Offices** | Registered branch locations |
| **Trade Restrictions** | Restrictions on statutory body actions |

### Document Collection (Sbirka listin)

Justice.cz uniquely provides access to the complete filing collection:
- Annual financial statements (ucetni zaverky)
- Articles of association (zakladatelska listina / spolecenska smlouva)
- Shareholder meeting minutes (zapisy z valnych hromad)
- Court decisions and decrees
- Expert valuations (znalecke posudky)
- Transformation projects (projekty premeny)

## Integration with Prismatic

Justice.cz serves as the authoritative Czech company data source within the Prismatic platform, complementing [ARES](/osint/ares/) data with detailed filings and statutory body histories.

```elixir
# Search for a company
{:ok, results} = JusticeCz.search(name: "Prismatic")
# => [%{ico: "12345678", name: "Prismatic s.r.o.", court: "Praha", section: "C", insert: "123456"}]

# Get full company details
{:ok, company} = JusticeCz.get_company("12345678")
# => %{
#   ico: "12345678",
#   name: "Prismatic s.r.o.",
#   legal_form: "spolecnost s rucenim omezenym",
#   registered_address: "Vaclavske namesti 1, Praha 1, 110 00",
#   date_of_incorporation: ~D[2020-01-15],
#   statutory_bodies: [
#     %{name: "Jan Novak", function: "jednatel", since: ~D[2020-01-15]},
#     %{name: "Eva Svobodova", function: "jednatel", since: ~D[2022-06-01]}
#   ],
#   share_capital: %{amount: 200_000, currency: "CZK", paid_up: true},
#   shareholders: [
#     %{name: "Jan Novak", share: "100%", type: "physical_person"}
#   ]
# }

# Get filing history
{:ok, filings} = JusticeCz.filings("12345678")
# => [
#   %{type: :annual_report, date: ~D[2024-06-30], document_url: "..."},
#   %{type: :articles_of_association, date: ~D[2020-01-15], document_url: "..."}
# ]

# Get statutory body history (all changes)
{:ok, history} = JusticeCz.statutory_body_history("12345678")

# Cross-reference with insolvency register
{:ok, insolvency} = JusticeCz.check_insolvency("12345678")
```

### Due Diligence Pipeline

```elixir
defmodule PrismaticPerimeter.DueDiligence.CzechCompanyReport do
  @moduledoc """
  Generates comprehensive Czech company due diligence reports
  by combining data from Justice.cz, ARES, RZP, and Insolvency Register.
  """

  def generate_report(ico) do
    with {:ok, justice_data} <- JusticeCz.get_company(ico),
         {:ok, ares_data} <- Ares.get_full_details(ico),
         {:ok, rzp_data} <- Rzp.get_licenses(ico),
         {:ok, insolvency} <- InsolvencniRejstrik.check(ico) do
      {:ok, %{
        company: justice_data,
        business_activities: ares_data.predmety_podnikani,
        trade_licenses: rzp_data,
        insolvency_status: insolvency,
        risk_score: calculate_risk(justice_data, insolvency),
        filings_complete: check_filing_compliance(justice_data)
      }}
    end
  end
end
```

## Rate Limits and Access

| Aspect | Details |
|--------|---------|
| **Authentication** | None required (public register) |
| **Rate Limit** | No official limit; responsible use recommended |
| **Data Format** | HTML (web scraping), ISIR API for insolvency data |
| **Cost** | Free access to all public data |
| **Language** | Czech only |

### Technical Notes
- The Commercial Register does not provide a structured [REST API](@/glossary/rest-api.md)
- Data extraction requires HTML parsing of the or.justice.cz web interface
- The filing collection (Sbirka listin) documents are typically PDFs
- Insolvency data has a separate ISIR REST API

## Use Cases

### Corporate Due Diligence
- Verify company existence and legal standing
- Review statutory body composition and changes
- Analyze financial statements from filings
- Check for liquidation or bankruptcy proceedings

### Compliance (KYC/AML)
- Ultimate beneficial owner (UBO) identification
- Politically Exposed Person (PEP) screening via statutory bodies
- Cross-reference with [EU Sanctions](/osint/eu-sanctions/) and [OFAC](/osint/ofac/) lists
- [NIS2](/apps/prismatic-compliance/) supply chain due diligence

### Corporate Intelligence
- Track competitor corporate structure changes
- Monitor mergers and acquisitions activity
- Identify related companies through shared statutory bodies

## Related Sources

- [ARES](/osint/ares/) - Aggregated Czech business register (faster lookups)
- [RZP](/osint/rzp/) - Czech Trade Licensing Register
- [Insolvency Register](/osint/insolvencni-rejstrik/) - Czech insolvency proceedings
- [VR.cz](/osint/vr-cz/) - Czech Business [Registry](@/glossary/registry-otp.md) alternative view
- [EU Sanctions](/osint/eu-sanctions/) - EU sanctions list cross-referencing
