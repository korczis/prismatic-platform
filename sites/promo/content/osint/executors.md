+++
title = "Executors"
weight = 39
[extra]
category = "czech"
type = "legal"
module = "Executors"
description = "Czech Bailiff Proceedings Registry (Centralni evidence exekuci) - database of enforcement proceedings against debtors"
has_api = false
url = "https://www.ceecr.cz"
rate_limit = "Paid access per query, no bulk API"
capabilities = ["Execution Search", "Debtor Check", "Proceeding Status", "Executor Identification", "Amount Lookup", "Historical Records"]
+++

## Overview

The Czech Executors [Registry](@/glossary/registry-otp.md) (Centralni evidence exekuci, CEE) is the central database of all bailiff enforcement proceedings in the Czech Republic, maintained by the Chamber of Executors (Exekutorska komora CR) under Act No. 120/2001 Coll. (Execution Code). When a creditor obtains an enforceable court decision or arbitration award, they may initiate execution proceedings through a court-appointed executor (soudni exekutor). All such proceedings are registered in CEE.

For [OSINT](@/glossary/osint.md) purposes, execution proceedings are among the most critical negative indicators for entity and individual risk assessment. The presence of active executions against a company or individual signals severe financial distress, failed debt obligations, and potential inability to fulfill contractual commitments. Unlike [insolvency proceedings](@/osint/insolvencni-rejstrik.md), which are collective and typically result in a structured process, executions represent individual creditor enforcement actions and can accumulate -- an entity may have dozens of simultaneous execution proceedings.

## Data Coverage

| Data Type | Description |
|-----------|-------------|
| **Debtor** | Name, ICO/birth date of person or entity under execution |
| **Executor** | Appointed bailiff (soudni exekutor) name and office |
| **Court** | Authorizing court and case number |
| **Creditor** | Original creditor seeking enforcement |
| **Amount** | Claimed amount (where available) |
| **Status** | Active, completed, stayed, terminated |
| **Type** | Monetary, property seizure, eviction |
| **Date** | Commencement and completion dates |

### Execution Methods

| Method | Czech | Description |
|--------|-------|-------------|
| **Wage Garnishment** | Srazky ze mzdy | Employer redirects portion of salary |
| **Bank Account Seizure** | Prikaz k uhrade | Bank account frozen and debited |
| **Property Seizure** | Prodej nemovitosti | Real property auctioned |
| **Movable Seizure** | Prodej movitych veci | Movable property seized and sold |
| **Business Sale** | Prodej podniku | Entire business sold |
| **License Suspension** | Pozastaveni opravneni | Licenses suspended |

## Integration with Prismatic

The Executors registry provides the enforcement proceedings intelligence layer within the Prismatic platform, critical for credit risk assessment alongside [Insolvency Register](@/osint/insolvencni-rejstrik.md) data.

```elixir
# Check executions by ICO
{:ok, executions} = Executors.check("12345678")
# => %{
#   has_executions: true,
#   active_count: 3,
#   total_count: 7,
#   proceedings: [
#     %{
#       executor: "Mgr. Jan Novak, Exekutorsky urad Praha 5",
#       court: "Okresni soud v Praze 4",
#       case_number: "123 EX 456/24",
#       creditor: "CreditBank a.s.",
#       amount: 450_000,
#       status: :active,
#       commenced: ~D[2024-03-15]
#     }
#   ]
# }

# Check by person name and birth date
{:ok, result} = Executors.check_person(
  first_name: "Jan",
  last_name: "Novak",
  birth_date: ~D[1985-03-15]
)

# Get execution count (quick check)
{:ok, count} = Executors.count("12345678")

# Search by executor
{:ok, cases} = Executors.by_executor("Mgr. Jan Novak")
```

### Credit Risk Pipeline

```elixir
defmodule PrismaticPerimeter.Risk.ExecutionRiskAssessment do
  @moduledoc """
  Assesses execution-based credit risk by combining bailiff data
  with insolvency and company registry information.
  """

  def assess_execution_risk(ico) do
    with {:ok, executions} <- Executors.check(ico),
         {:ok, insolvency} <- InsolvencniRejstrik.check(ico),
         {:ok, company} <- Ares.get_full_details(ico),
         {:ok, properties} <- Cuzk.search_by_owner(ico) do
      {:ok, %{
        entity: company,
        execution_summary: %{
          active: executions.active_count,
          total: executions.total_count,
          total_claimed: sum_amounts(executions.proceedings)
        },
        insolvency_status: insolvency,
        property_assets: length(properties),
        asset_coverage: estimate_asset_coverage(properties, executions),
        risk_level: calculate_execution_risk(executions, insolvency),
        recommendation: risk_recommendation(executions, insolvency)
      }}
    end
  end
end
```

## Rate Limits and Access

| Aspect | Details |
|--------|---------|
| **Authentication** | Account required |
| **API** | No public API; web interface at ceecr.cz |
| **Rate Limit** | Per-query basis |
| **Data Format** | HTML (web results) |
| **Cost** | 60 CZK per query (approx. EUR 2.50) |
| **Coverage** | All execution proceedings in Czech Republic |

### Access Notes
- Unlike most Czech registers, CEE requires paid access per query
- Queries for entities require ICO; person queries require name + birth date
- Results show active and historical proceedings
- No bulk download or API available for automated processing

## Use Cases

### Credit Risk Assessment
- Pre-contract screening for business partners
- Ongoing monitoring of key customers and suppliers
- Credit decisioning input for financial institutions
- Combine with [Insolvency Register](@/osint/insolvencni-rejstrik.md) for complete distress picture

### Due Diligence
- M&A target execution history assessment
- Employee screening for financial positions (with consent)
- Cross-reference with [ARES](@/osint/ares.md) and [Justice.cz](@/osint/justice-cz.md)
- Property encumbrance verification with [CUZK](@/osint/cuzk.md)

### Asset Recovery
- Identify assets available for enforcement
- Track executor handling of debtor's property
- Monitor completion of execution proceedings

## Related Sources

- [Insolvency Register](@/osint/insolvencni-rejstrik.md) - Complementary insolvency data
- [CUZK](@/osint/cuzk.md) - Property records (execution liens visible)
- [ARES](@/osint/ares.md) - Entity identification for debtors
- [Justice.cz](@/osint/justice-cz.md) - Court records and corporate data
- [Court Cases](@/osint/court-cases.md) - Underlying court decisions
- [Nespolehlivy Platce](@/osint/nespolehlivy-platce.md) - VAT non-compliance correlation
