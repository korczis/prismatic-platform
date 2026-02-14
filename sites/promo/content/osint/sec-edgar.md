+++
title = "SEC EDGAR"
weight = 44
[extra]
category = "us"
type = "financial"
module = "SecEdgar"
description = "US Securities and Exchange Commission EDGAR - electronic database of corporate filings, financial disclosures, and insider transactions"
has_api = true
url = "https://www.sec.gov/edgar"
rate_limit = "10 requests per second"
capabilities = ["Filing Search", "Company Lookup", "Insider Trading Data", "Financial Statement Extraction", "Form Type Filtering", "Full-Text Search", "XBRL Data"]
+++

## Overview

EDGAR (Electronic Data Gathering, Analysis, and Retrieval) is the SEC's primary system for receiving, processing, and disseminating corporate filings required under the Securities Exchange Act of 1934 and the Securities Act of 1933. All publicly traded companies in the United States, as well as foreign private issuers listed on US exchanges, must file periodic reports, registration statements, proxy materials, and other disclosures through EDGAR.

For [OSINT](@/glossary/osint.md) purposes, EDGAR is among the most valuable financial intelligence sources globally. It provides access to annual reports (10-K), quarterly reports (10-Q), insider trading disclosures (Form 4), beneficial ownership reports (Schedule 13D/G), proxy statements (DEF 14A), and hundreds of other filing types. The data reveals executive compensation, related-party transactions, risk factors, legal proceedings, and material contracts -- intelligence that is directly relevant to due diligence, competitive analysis, and investment research.

## Data Coverage

| Data Type | Description |
|-----------|-------------|
| **Annual Reports (10-K)** | Comprehensive annual financial and business disclosure |
| **Quarterly Reports (10-Q)** | Quarterly financial statements and MD&A |
| **Current Reports (8-K)** | Material event disclosures (M&A, leadership changes) |
| **Proxy Statements (DEF 14A)** | Executive compensation, board composition, shareholder votes |
| **Insider Trading (Form 4)** | Director and officer securities transactions |
| **Beneficial Ownership (13D/G)** | 5%+ ownership stake disclosures |
| **Registration (S-1)** | IPO registration statements |
| **Foreign Filers (20-F, 6-K)** | Foreign private issuer annual and current reports |
| **XBRL Financial Data** | Machine-readable financial statements |

### Key Filing Types

| Form | Description | OSINT Value |
|------|-------------|-------------|
| **10-K** | Annual report | Financial performance, risk factors, legal proceedings |
| **10-Q** | Quarterly report | Recent financial trends, management discussion |
| **8-K** | Current report | Material events (M&A, bankruptcy, officer changes) |
| **DEF 14A** | Proxy statement | Executive pay, board composition, related-party deals |
| **Form 4** | Insider transactions | Director/officer buying/selling signals |
| **13D** | Activist ownership | Hostile takeover indicators, activist campaigns |
| **S-1** | IPO registration | Pre-IPO company details and financials |

## Integration with Prismatic

SEC EDGAR provides the US financial disclosure intelligence layer within the Prismatic platform, enabling cross-border financial analysis for entities with US market exposure.

```elixir
# Search for a company
{:ok, companies} = SecEdgar.search("Prismatic")
# => [
#   %{
#     cik: "0001234567",
#     company_name: "Prismatic Inc.",
#     ticker: "PRISM",
#     sic: "7372",
#     state: "CA",
#     filings_url: "https://www.sec.gov/cgi-bin/browse-edgar?action=getcompany&CIK=0001234567"
#   }
# ]

# Get recent filings
{:ok, filings} = SecEdgar.filings("0001234567", form_type: "10-K")
# => [
#   %{
#     form_type: "10-K",
#     filing_date: ~D[2025-02-28],
#     period: ~D[2024-12-31],
#     accession_number: "0001234567-25-000123",
#     primary_document: "prismatic-10k.htm",
#     file_urls: [...]
#   }
# ]

# Get insider trading activity
{:ok, insider} = SecEdgar.insider_transactions("0001234567")

# Get beneficial ownership filings
{:ok, ownership} = SecEdgar.beneficial_ownership("0001234567")

# Full-text search across all filings
{:ok, results} = SecEdgar.full_text_search("cybersecurity risk", form_type: "10-K")

# Get XBRL financial data
{:ok, financials} = SecEdgar.xbrl_financials("0001234567", period: ~D[2024-12-31])
# => %{revenue: 1_500_000_000, net_income: 150_000_000, total_assets: 3_200_000_000, ...}

# Get company facts (structured XBRL)
{:ok, facts} = SecEdgar.company_facts("0001234567")
```

### Financial Intelligence Pipeline

```elixir
defmodule PrismaticPerimeter.Intelligence.USFinancialIntelligence do
  @moduledoc """
  Extracts financial intelligence from SEC filings
  for cross-border analysis and due diligence.
  """

  def analyze_us_entity(cik) do
    with {:ok, company} <- SecEdgar.company_info(cik),
         {:ok, annual} <- SecEdgar.filings(cik, form_type: "10-K", limit: 3),
         {:ok, insider} <- SecEdgar.insider_transactions(cik),
         {:ok, ownership} <- SecEdgar.beneficial_ownership(cik),
         {:ok, sanctions} <- EuSanctions.search(company.company_name) do
      {:ok, %{
        entity: company,
        financial_filings: annual,
        insider_activity: summarize_insider(insider),
        major_shareholders: ownership,
        sanctions_status: sanctions,
        risk_indicators: extract_risk_factors(annual),
        legal_proceedings: extract_legal_proceedings(annual)
      }}
    end
  end
end
```

## Rate Limits and Access

| Aspect | Details |
|--------|---------|
| **Authentication** | None required; User-Agent header with email required |
| **Rate Limit** | 10 requests per second |
| **Data Format** | HTML, XML, JSON, XBRL |
| **Cost** | Free access |
| **Coverage** | All SEC-registered entities (~8,000+ reporting companies) |
| **API Documentation** | https://www.sec.gov/os/accessing-edgar-data |
| **Bulk Data** | Full-text search index and XBRL datasets available |

### API Endpoints

| Endpoint | Description |
|----------|-------------|
| `/cgi-bin/browse-edgar` | Company and filing search |
| `/api/xbrl/companyfacts/CIK{cik}.json` | Structured financial data |
| `/cgi-bin/viewer?action=view&cik={cik}` | Interactive filing viewer |
| `/efts/currentevent/` | Full-text search engine |

## Use Cases

### Financial Due Diligence
- Analyze annual and quarterly financial statements
- Review risk factor disclosures and legal proceedings
- Track executive compensation and related-party transactions
- Cross-reference with [Companies House](@/osint/companies-house.md) for dual-listed companies

### Insider Trading Analysis
- Monitor director and officer securities transactions
- Detect unusual buying/selling patterns before major events
- Track beneficial ownership stake changes
- Identify activist investor campaigns (13D filings)

### Cross-Border Intelligence
- US filings for companies with Czech/EU operations
- Subsidiary and geographic segment disclosures
- Cross-reference with [EU Sanctions](@/osint/eu-sanctions.md) and [OFAC](@/osint/ofac.md)
- Track foreign private issuer filings (20-F)

## Related Sources

- [Companies House](@/osint/companies-house.md) - UK company data for dual-listed entities
- [EBR](@/osint/ebr.md) - European Business [Registry](@/glossary/registry-otp.md) for EU subsidiaries
- [OFAC](@/osint/ofac.md) - US sanctions (same jurisdiction)
- [EU Sanctions](@/osint/eu-sanctions.md) - EU sanctions for cross-border screening
- [ARES](@/osint/ares.md) - Czech subsidiary identification
- [Justice.cz](@/osint/justice-cz.md) - Czech entity cross-referencing
