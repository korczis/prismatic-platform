+++
title = "Nespolehlivy Platce"
weight = 38
[extra]
category = "czech"
type = "financial"
module = "NespolehlivyPlatce"
description = "Unreliable VAT Payer List - Czech Financial Administration registry of entities flagged for serious VAT compliance failures"
has_api = true
url = "https://adisreg.mfcr.cz/adistc/DphReg"
rate_limit = "Public access via ADIS"
capabilities = ["Unreliable Status Check", "Flagging Date Lookup", "Reason Classification", "Published Account Verification", "Batch Screening", "Historical Status"]
+++

## Overview

Nespolehlivy Platce DPH (Unreliable VAT Payer) is a public list maintained by the Czech Financial Administration under Section 106a of Act No. 235/2004 Coll. (VAT Act). Entities are placed on this list when they seriously breach their VAT obligations -- including repeated failure to file VAT returns, failure to pay assessed VAT, or engaging in transactions designed to evade VAT. The designation carries severe business consequences: any entity paying an unreliable VAT payer to an account not published in the [DPH](@/osint/dph.md) [registry](@/glossary/registry-otp.md) becomes jointly liable for the unpaid VAT (guarantee liability under Section 109 VAT Act).

For OSINT purposes, this list is one of the strongest negative indicators available in Czech public registers. Designation as an unreliable payer signals serious financial distress, tax evasion, or administrative neglect. It is a critical screening input for any business engagement with Czech entities, particularly for supply chain due diligence and KYC/AML processes.

## Data Coverage

| Data Type | Description |
|-----------|-------------|
| **DIC** | Tax identification number of unreliable payer |
| **ICO** | Company identification number |
| **Entity Name** | Name of the flagged entity |
| **Flagging Date** | Date of unreliable designation |
| **Reason** | Category of VAT violation |
| **Published Accounts** | Bank accounts (or lack thereof) |
| **Status** | Currently unreliable, or designation removed |

### Flagging Criteria

| Reason | Description | Severity |
|--------|-------------|----------|
| **Repeated Non-Filing** | 3+ consecutive missed VAT returns | High |
| **VAT Arrears** | Significant unpaid VAT liabilities | High |
| **Missing Accounts** | No published bank accounts | Medium |
| **Fraud Indicators** | Involvement in carousel fraud patterns | Critical |
| **Administrator Designation** | Tax administrator discretionary decision | Variable |

## Integration with Prismatic

The Unreliable VAT Payer list provides a critical negative screening layer within the Prismatic platform, integrated tightly with [DPH](@/osint/dph.md) registry data and entity verification from [ARES](@/osint/ares.md).

```elixir
# Check if entity is unreliable
{:ok, check} = NespolehlivyPlatce.check("CZ12345678")
# => %{
#   dic: "CZ12345678",
#   ico: "12345678",
#   unreliable: true,
#   flagged_since: ~D[2024-06-15],
#   reason: :repeated_non_filing,
#   published_accounts: []
# }

# Batch screening
{:ok, results} = NespolehlivyPlatce.batch_check([
  "CZ12345678", "CZ87654321", "CZ11223344"
])
# => [
#   %{dic: "CZ12345678", unreliable: true},
#   %{dic: "CZ87654321", unreliable: false},
#   %{dic: "CZ11223344", unreliable: false}
# ]

# Check with full context (includes ARES data)
{:ok, full} = NespolehlivyPlatce.check_with_context("CZ12345678")

# Monitor for new additions
{:ok, new_additions} = NespolehlivyPlatce.recent_additions(since: ~D[2025-01-01])

# Get full unreliable payer list
{:ok, full_list} = NespolehlivyPlatce.full_list()
```

### Vendor Screening Pipeline

```elixir
defmodule PrismaticPerimeter.Compliance.VendorScreening do
  @moduledoc """
  Screens vendors for VAT reliability as part of
  supplier onboarding and ongoing monitoring.
  """

  def screen_vendor(ico) do
    dic = "CZ#{ico}"

    with {:ok, unreliable} <- NespolehlivyPlatce.check(dic),
         {:ok, vat_status} <- Dph.validate(dic),
         {:ok, company} <- Ares.get_full_details(ico),
         {:ok, insolvency} <- InsolvencniRejstrik.check(ico) do
      {:ok, %{
        entity: company,
        vat_status: vat_status,
        unreliable_payer: unreliable.unreliable,
        insolvency_proceedings: insolvency.has_proceedings,
        guarantee_liability_risk: unreliable.unreliable && Enum.empty?(unreliable.published_accounts),
        overall_risk: calculate_vendor_risk(unreliable, insolvency),
        recommended_action: recommend_action(unreliable, insolvency),
        safe_payment_accounts: vat_status.published_accounts
      }}
    end
  end
end
```

## Rate Limits and Access

| Aspect | Details |
|--------|---------|
| **Authentication** | None required |
| **API** | ADIS register (MFCR), also accessible via ARES |
| **Rate Limit** | No official limit |
| **Data Format** | HTML (web), XML (ARES integration) |
| **Cost** | Free access |
| **Update Frequency** | Updated as designations are issued/removed |

## Use Cases

### Payment Risk Mitigation
- Screen all vendors before payment to avoid guarantee liability
- Verify published bank accounts before VAT-relevant transfers
- Implement automated payment blocking for unreliable payers
- Combine with [DPH](@/osint/dph.md) for complete VAT compliance

### Supplier Due Diligence
- Red-flag unreliable payers during vendor onboarding
- Ongoing monitoring of existing supplier base
- Cross-reference with [Insolvency Register](@/osint/insolvencni-rejstrik.md) for distress signals
- Include in comprehensive checks with [ARES](@/osint/ares.md) and [Justice.cz](@/osint/justice-cz.md)

### Fraud Detection
- Identify potential carousel fraud participants
- Track entities cycling between unreliable and reliable status
- Map networks of related unreliable payers
- Support [Hlidac Statu](@/osint/hlidac-statu.md) anti-corruption analysis

## Related Sources

- [DPH](@/osint/dph.md) - VAT payer registry with published bank accounts
- [ARES](@/osint/ares.md) - Entity identification and verification
- [Insolvency Register](@/osint/insolvencni-rejstrik.md) - Insolvency as correlated risk factor
- [Justice.cz](@/osint/justice-cz.md) - Corporate details of flagged entities
- [CNB](@/osint/cnb.md) - Financial entity verification
- [Hlidac Statu](@/osint/hlidac-statu.md) - Cross-referenced entity analytics
