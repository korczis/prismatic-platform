+++
title = "DPH"
weight = 14
[extra]
icon = "document-text"
color = "blue"
category = "czech"
type = "company"
module = "Dph"
source_type = "registry"
description = "Czech VAT Payer Registry - verification of VAT registration status and unreliable payer flags"
has_api = true
url = "https://adisreg.mfcr.cz/adistc/DphReg"
rate_limit = "No official limit, public data"
capabilities = ["VAT Number Validation", "Unreliable Payer Check", "Bank Account Verification", "Registration Status", "DIC Lookup", "Bulk Screening"]
+++

## Overview

The DPH [registry](@/glossary/registry-otp.md) (Dan z pridane hodnoty) is maintained by the Czech Financial Administration (Financni sprava) and provides authoritative information about VAT-registered entities in the Czech Republic. Critically, it includes the "Nespolehlivy platce DPH" (unreliable VAT payer) designation -- a public flag indicating that a taxpayer has serious VAT compliance failures. Business partners of unreliable payers face joint liability for unpaid VAT.

For [OSINT](@/glossary/osint.md) and due diligence, the DPH registry is essential for verifying the tax status of Czech business partners and identifying entities flagged as unreliable, which is a strong risk indicator.

## Key Features

- Real-time VAT registration status verification
- Unreliable payer (nespolehlivy platce) flag lookup
- Published bank accounts for VAT payment verification
- VIES integration for EU-wide VAT number validation

## Data Points

| Data Type | Description |
|-----------|-------------|
| **VAT Status** | Active, suspended, or cancelled VAT registration |
| **DIC Number** | Tax identification number (CZxxxxxxxx format) |
| **Unreliable Flag** | Whether entity is designated as unreliable VAT payer |
| **Published Accounts** | Bank accounts registered for VAT payments |
| **Registration Date** | Date of VAT registration and any changes |
| **Group Registration** | VAT group membership if applicable |

## API Access

The Czech Financial Administration provides a public XML web service for VAT payer verification at `https://adisreg.mfcr.cz/adistc/`. Individual DIC lookups and unreliable payer checks are available without authentication. For EU-wide validation, the VIES (VAT Information Exchange System) API provided by the European Commission can validate any EU VAT number. No rate limits are officially published.

## Use Cases

- Mandatory due diligence before entering into business relationships with Czech entities
- Verifying VAT numbers on invoices to avoid joint liability
- Screening suppliers for unreliable payer designation
- Confirming that payments are made to published bank accounts
- Bulk screening of business partner portfolios for compliance

## Integration

Prismatic Platform integrates the DPH registry as a core compliance verification source in the Czech entity analysis pipeline. Every Czech company profile is automatically enriched with VAT status and unreliable payer flags. The adapter also cross-references published bank accounts with payment records and triggers alerts when a business partner's status changes to unreliable.

## Related Sources

- [ARES](/osint/ares/) - Czech business registry that also aggregates DPH data
- [RZP](/osint/rzp/) - Trade Licensing Register
- [CNB](/osint/cnb/) - Czech National Bank regulated entities
- [Hlidac statu](/osint/hlidac-statu/) - Government watchdog with company analytics
- [Justice.cz](/osint/justice-cz/) - Commercial Register for company details
