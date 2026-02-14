+++
title = "Companies House"
weight = 43
[extra]
category = "uk"
type = "company"
module = "CompaniesHouse"
description = "UK Companies House - the official registry of companies and directors in England, Wales, Scotland, and Northern Ireland"
has_api = true
url = "https://developer.company-information.service.gov.uk"
rate_limit = "600 requests per 5 minutes (authenticated)"
capabilities = ["Company Search", "Director Lookup", "Filing History", "Annual Accounts", "PSC Register", "Insolvency Status", "Disqualified Directors"]
+++

## Overview

Companies House is the official UK company [registry](@/glossary/registry-otp.md), maintaining records of over 5 million companies incorporated in England, Wales, Scotland, and Northern Ireland. Under the Companies Act 2006, all limited companies, limited liability partnerships (LLPs), and certain other business entities must register with Companies House and file annual returns, accounts, and notification of changes.

For [OSINT](@/glossary/osint.md) purposes, Companies House provides one of the most comprehensive and accessible company registries globally. Its free [REST API](@/glossary/rest-api.md) and bulk data downloads make it a model for open corporate data. The registry includes company details, director appointments and resignations, filing histories, annual accounts, Persons with Significant Control (PSC) data, and insolvency indicators. This makes it indispensable for due diligence on UK entities, cross-border investigations, and beneficial ownership tracing.

## Data Coverage

| Data Type | Description |
|-----------|-------------|
| **Company Details** | Name, number, type, status, incorporation date |
| **Registered Office** | Current and previous registered addresses |
| **Directors/Officers** | Current and resigned officers with appointment dates |
| **Company Secretary** | Secretary details (where appointed) |
| **PSC** | Persons with Significant Control (beneficial owners) |
| **Filing History** | All filed documents (annual returns, accounts, resolutions) |
| **Annual Accounts** | Financial statements filed with CH |
| **SIC Codes** | Standard Industrial Classification (activity codes) |
| **Insolvency** | Liquidation, administration, receivership indicators |
| **Charges** | Registered charges (mortgages, debentures) |
| **Disqualified Directors** | Directors banned from acting |

### Company Types

| Type | Description |
|------|-------------|
| **Ltd** | Private limited by shares (most common) |
| **PLC** | Public limited company |
| **LLP** | Limited liability partnership |
| **UC** | Unlimited company |
| **SE** | Societas Europaea |
| **LP** | Limited partnership |
| **OC** | Overseas company (branch registration) |

## Integration with Prismatic

Companies House provides the UK entity intelligence layer within the Prismatic platform, enabling cross-border due diligence and corporate structure tracing for entities with UK connections.

```elixir
# Search by company name
{:ok, results} = CompaniesHouse.search("Prismatic")
# => [
#   %{
#     company_number: "12345678",
#     company_name: "PRISMATIC LTD",
#     company_type: :ltd,
#     company_status: :active,
#     date_of_creation: ~D[2020-01-15],
#     registered_office: %{
#       address_line_1: "123 High Street",
#       locality: "London",
#       postal_code: "EC1A 1BB",
#       country: "England"
#     },
#     sic_codes: ["62012"]
#   }
# ]

# Get full company profile
{:ok, company} = CompaniesHouse.get_company("12345678")

# Get officers (directors)
{:ok, officers} = CompaniesHouse.officers("12345678")

# Get Persons with Significant Control
{:ok, pscs} = CompaniesHouse.psc("12345678")
# => [%{name: "John Smith", nature_of_control: ["ownership-of-shares-75-to-100-percent"]}]

# Get filing history
{:ok, filings} = CompaniesHouse.filings("12345678")

# Get charges (mortgages)
{:ok, charges} = CompaniesHouse.charges("12345678")

# Search for director across all companies
{:ok, appointments} = CompaniesHouse.director_search("John Smith")

# Check disqualified directors register
{:ok, disqualified} = CompaniesHouse.check_disqualified("John Smith")
```

### Cross-Border Due Diligence Pipeline

```elixir
defmodule PrismaticPerimeter.DueDiligence.CrossBorder do
  @moduledoc """
  Cross-border due diligence combining UK Companies House
  data with Czech registry and sanctions screening.
  """

  def uk_entity_check(company_number) do
    with {:ok, company} <- CompaniesHouse.get_company(company_number),
         {:ok, officers} <- CompaniesHouse.officers(company_number),
         {:ok, pscs} <- CompaniesHouse.psc(company_number),
         {:ok, eu_sanctions} <- EuSanctions.search(company.company_name),
         {:ok, ofac_sanctions} <- Ofac.search(company.company_name) do
      # Check if any officers/PSCs appear in Czech registers
      czech_connections = check_czech_connections(officers, pscs)

      {:ok, %{
        uk_entity: company,
        officers: officers,
        beneficial_owners: pscs,
        sanctions_screening: %{eu: eu_sanctions, ofac: ofac_sanctions},
        czech_connections: czech_connections,
        risk_assessment: assess_cross_border_risk(company, officers, pscs)
      }}
    end
  end
end
```

## Rate Limits and Access

| Aspect | Details |
|--------|---------|
| **Authentication** | API key required (free registration) |
| **Rate Limit** | 600 requests per 5 minutes |
| **Data Format** | JSON (REST API), XML, CSV (bulk) |
| **Cost** | Free API access; bulk downloads available |
| **Coverage** | 5M+ UK companies and LLPs |
| **API Documentation** | https://developer.company-information.service.gov.uk |

### API Endpoints

| Endpoint | Description |
|----------|-------------|
| `/search/companies` | Company name search |
| `/company/{number}` | Company profile |
| `/company/{number}/officers` | Officer list |
| `/company/{number}/persons-with-significant-control` | PSC data |
| `/company/{number}/filing-history` | Filed documents |
| `/company/{number}/charges` | Registered charges |

## Use Cases

### Cross-Border Due Diligence
- Verify UK entities referenced in Czech business relationships
- Trace beneficial ownership through PSC data
- Screen directors against disqualified directors register
- Combine with [EU Sanctions](@/osint/eu-sanctions.md) and [OFAC](@/osint/ofac.md)

### Corporate Structure Analysis
- Map multi-jurisdictional corporate groups
- Trace director networks across companies
- Identify dormant and shell company patterns
- Cross-reference with [EBR](@/osint/ebr.md) for European group structures

### Financial Intelligence
- Access filed annual accounts for financial analysis
- Track charge registrations for secured lending intelligence
- Monitor insolvency indicators
- Cross-reference with [SEC EDGAR](@/osint/sec-edgar.md) for US-listed UK entities

## Related Sources

- [EBR](@/osint/ebr.md) - European Business Registry for cross-EU lookups
- [SEC EDGAR](@/osint/sec-edgar.md) - US filings for dual-listed UK companies
- [ARES](@/osint/ares.md) - Czech entity cross-referencing
- [EU Sanctions](@/osint/eu-sanctions.md) - [Sanctions screening](@/glossary/sanctions-screening.md)
- [OFAC](@/osint/ofac.md) - US sanctions for UK entities with US exposure
- [Justice.cz](@/osint/justice-cz.md) - Czech corporate details for UK-CZ connections
