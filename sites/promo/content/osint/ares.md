+++
title = "ARES"
weight = 2
[extra]
category = "czech"
type = "company"
module = "Ares"
description = "Access Register of Economic Subjects - the central Czech business registry"
has_api = true
url = "https://ares.gov.cz"
rate_limit = "No official limit, recommended 1 req/sec"
capabilities = ["Company Search", "ICO Lookup", "DIC Validation", "Company Details", "Statutory Bodies", "Address Verification"]
+++

## Overview

ARES (Administrativní registr ekonomických subjektů) is the central information system of the Czech Republic that aggregates data from multiple public registers. It provides a unified interface to search for economic subjects registered in the Czech Republic.

## Data Sources

ARES aggregates data from:

| [Registry](@/glossary/registry-otp.md) | Data Type |
|----------|-----------|
| **Obchodní rejstřík** | Commercial companies |
| **Živnostenský rejstřík** | Trade licenses |
| **RES** | Statistical register |
| **DPH** | VAT payer registry |
| **Registr plátců spotřební daně** | Excise duty payers |

## Available Data

### Company Information
- Legal name and trade name
- ICO (Company ID) and DIC (Tax ID)
- Legal form
- Date of incorporation
- Registered address
- Business activities (NACE codes)

### Statutory Bodies
- Directors and board members
- Shareholders (for some entities)
- Authorized signatories

### Financial Indicators
- Capital structure
- Number of employees (range)
- Annual turnover category

## Query Examples

```elixir
# Search by company name
{:ok, results} = Ares.search(name: "Prismatic")

# Lookup by ICO
{:ok, company} = Ares.get_by_ico("12345678")

# Validate DIC
{:ok, valid?} = Ares.validate_dic("CZ12345678")

# Get full details
{:ok, details} = Ares.get_full_details("12345678")
```

## Response Format

```elixir
%{
  ico: "12345678",
  dic: "CZ12345678",
  nazev: "Example s.r.o.",
  pravni_forma: "112",
  datum_vzniku: ~D[2020-01-15],
  adresa: %{
    ulice: "Václavské náměstí",
    cislo: "1",
    obec: "Praha",
    psc: "11000"
  },
  predmety_podnikani: [
    "Výroba, obchod a služby neuvedené v přílohách 1 až 3 živnostenského zákona"
  ]
}
```

## Integration Tips

### Rate Limiting
While ARES doesn't publish official rate limits, we recommend:
- Maximum 1 request per second
- Implement exponential backoff
- Cache results for 24 hours

### Error Handling
```elixir
case Ares.get_by_ico(ico) do
  {:ok, company} -> process_company(company)
  {:error, :not_found} -> handle_missing()
  {:error, :rate_limited} -> retry_later()
  {:error, reason} -> log_error(reason)
end
```

## Related Sources

- [Justice.cz](/osint/justice-cz/) - Commercial Register with detailed filings
- [RZP](/osint/rzp/) - Trade Licensing Register
- [Insolvency Register](/osint/insolvencni-rejstrik/) - Czech insolvency proceedings
- [VR.cz](/osint/vr-cz/) - Czech Business Registry with beneficial owners
- [EU Sanctions](/osint/eu-sanctions/) - EU sanctions list for entity screening
