+++
title = "Insolvency Register"
weight = 22
[extra]
category = "czech"
type = "company"
module = "InsolvencniRejstrik"
description = "Czech Insolvency Register (ISIR) tracking bankruptcy and insolvency proceedings"
has_api = true
url = "https://isir.justice.cz"
rate_limit = "No official limit, ISIR REST API available"
capabilities = ["Insolvency Search", "Proceeding Status", "Creditor Lists", "Debtor Information", "Court Documents", "Real-Time Updates"]
+++

## Overview

The Czech Insolvency Register (Insolvencni rejstrik, ISIR) is the official public register maintained by the Ministry of Justice of the Czech Republic. It provides comprehensive information about all insolvency proceedings conducted by Czech courts, including bankruptcies (konkurs), reorganizations (reorganizace), and debt relief proceedings (oddluzeni).

ISIR is critical for due diligence, credit risk assessment, and compliance workflows. Any entity -- natural or legal person -- subject to insolvency proceedings in the Czech Republic will be recorded here with full procedural history.

## Data Coverage

| Data Type | Description |
|-----------|-------------|
| **Debtor Information** | Name, ICO/birth number, address |
| **Proceeding Type** | Konkurs, reorganizace, oddluzeni |
| **Proceeding Status** | Filed, approved, active, completed, dismissed |
| **Insolvency Administrator** | Appointed administrator details |
| **Creditor Claims** | Filed claims with amounts and status |
| **Court Decisions** | All decisions, orders, and resolutions |
| **Key Dates** | Filing, approval, distribution, completion |
| **Distribution Schedule** | Creditor payment schedule and fulfillment |

### Proceeding Types

| Type | Czech | Description |
|------|-------|-------------|
| **Bankruptcy** | Konkurs | Liquidation of debtor's assets |
| **Reorganization** | Reorganizace | Business restructuring plan |
| **Debt Relief** | Oddluzeni | Individual debt relief (5-year plan) |
| **Moratorium** | Moratorium | Temporary protection from creditors |

## Integration with Prismatic

The Insolvency Register is a core data source for the Prismatic platform's risk assessment and due diligence pipelines, integrated with the Czech [registry](@/glossary/registry-otp.md) intelligence layer.

```elixir
# Search by company ICO
{:ok, proceedings} = InsolvencniRejstrik.search(ico: "12345678")
# => [
#   %{
#     case_number: "KSBR 44 INS 12345/2024",
#     debtor: "Example s.r.o.",
#     ico: "12345678",
#     type: :konkurs,
#     status: :active,
#     filed_date: ~D[2024-01-15],
#     administrator: "JUDr. Jana Novakova",
#     court: "Krajsky soud v Brne"
#   }
# ]

# Search by person name
{:ok, results} = InsolvencniRejstrik.search(
  first_name: "Jan",
  last_name: "Novak",
  birth_date: ~D[1985-03-15]
)

# Get full proceeding details
{:ok, detail} = InsolvencniRejstrik.get_proceeding("KSBR 44 INS 12345/2024")
# => %{
#   case_number: "KSBR 44 INS 12345/2024",
#   debtor: %{name: "Example s.r.o.", ico: "12345678", address: "..."},
#   type: :konkurs,
#   status: :active,
#   creditor_claims: [
#     %{creditor: "Bank A", amount: 5_000_000, status: :accepted},
#     %{creditor: "Supplier B", amount: 1_200_000, status: :disputed}
#   ],
#   court_decisions: [...],
#   key_dates: %{filed: ~D[2024-01-15], approved: ~D[2024-03-01]}
# }

# Quick insolvency check (boolean)
{:ok, check} = InsolvencniRejstrik.check("12345678")
# => %{has_proceedings: true, active_count: 1, historical_count: 0}

# Monitor for new proceedings (webhook-style)
{:ok, _} = InsolvencniRejstrik.subscribe(ico: "12345678", callback: &notify/1)
```

### Credit Risk Assessment Pipeline

```elixir
defmodule PrismaticPerimeter.Risk.CzechCreditAssessment do
  @moduledoc """
  Assesses credit risk for Czech entities by combining insolvency data
  with company registry information.
  """

  def assess_credit_risk(ico) do
    with {:ok, insolvency} <- InsolvencniRejstrik.check(ico),
         {:ok, company} <- Ares.get_full_details(ico),
         {:ok, filings} <- JusticeCz.filings(ico) do
      risk_factors = []

      risk_factors =
        if insolvency.has_proceedings do
          [{:insolvency, :critical, "Active insolvency proceeding"} | risk_factors]
        else
          risk_factors
        end

      risk_factors =
        if missing_financial_statements?(filings) do
          [{:missing_filings, :high, "Missing annual financial statements"} | risk_factors]
        else
          risk_factors
        end

      {:ok, %{
        ico: ico,
        company_name: company.nazev,
        risk_level: calculate_overall_risk(risk_factors),
        risk_factors: risk_factors,
        insolvency_status: insolvency,
        recommendation: generate_recommendation(risk_factors)
      }}
    end
  end
end
```

## Rate Limits and Access

| Aspect | Details |
|--------|---------|
| **Authentication** | None required (public register) |
| **API** | ISIR [REST API](@/glossary/rest-api.md) available (isir.justice.cz) |
| **Rate Limit** | No official limit; responsible use expected |
| **Data Format** | JSON (REST API), HTML (web interface) |
| **Cost** | Free access |
| **Real-Time** | Near real-time updates as courts publish decisions |

### ISIR REST API
Unlike most Czech public registers, ISIR provides a proper REST API:
- `GET /isir/doc/isir_ws.html` - API documentation
- Structured JSON responses
- Event-based updates for monitoring

## Use Cases

### Credit Risk Assessment
- Pre-contract insolvency screening for business partners
- Ongoing monitoring of key suppliers and customers
- Credit decisioning input for financial institutions

### Due Diligence
- Part of comprehensive Czech entity checks with [ARES](/osint/ares/), [Justice.cz](/osint/justice-cz/), and [RZP](/osint/rzp/)
- M&A target insolvency history verification
- Vendor qualification for [NIS2](/apps/prismatic-compliance/) supply chain requirements

### Legal and Compliance
- Creditor claim filing monitoring
- Insolvency administrator identification
- Court decision tracking for ongoing proceedings

## Related Sources

- [ARES](/osint/ares/) - Czech business register aggregator
- [Justice.cz](/osint/justice-cz/) - Commercial Register with filings
- [RZP](/osint/rzp/) - Trade Licensing Register
- [VR.cz](/osint/vr-cz/) - Czech Business Registry
- [EU Sanctions](/osint/eu-sanctions/) - [Sanctions screening](@/glossary/sanctions-screening.md) for compliance
