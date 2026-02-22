# CLAUDE.md - Prismatic OSINT Business Financial Domain

## Overview

`prismatic_osint_business_financial` is the domain aggregation layer for international business and financial intelligence. It will unify and correlate data from 8 business/financial OSINT sources into comprehensive company profiles, ownership networks, and financial risk assessments.

**Status**: Pattern Propagation Complete (Phase 3 - November 16, 2025)
**Created**: CHARLIE Squad Operation: Mycelial Genesis Phase 3
**Pattern Origin**: Mycelial spore propagation from Czech Legal domain (98.7% success rate)

## Purpose

This application provides unified access to global business and financial data:

- **OpenCorporates**: Global business registry (200M+ companies)
- **Companies House (UK)**: UK company filings, accounts, officers
- **SEC EDGAR (USA)**: US public company filings (10-K, 10-Q, 8-K)
- **GLEIF**: Global LEI (Legal Entity Identifier) database
- **D&B (Dun & Bradstreet)**: Business credit reports (via API)
- **Sanctions Lists**: OFAC, UN, EU consolidated sanctions
- **UBO Registries**: Ultimate Beneficial Owner databases (EU)
- **OpenOwnership**: Global beneficial ownership data

## Mycelial Spore Application

### Spore 1: ETS Caching Pattern

**Application to Business/Financial Sources**:
- Cache company filings (24-hour TTL for static docs)
- Cache ownership data (12-hour TTL, changes slowly)
- Cache sanctions lists (6-hour TTL, updated regularly)
- Cache LEI records (48-hour TTL, very static)

**Domain-Specific Adaptations**:
```elixir
@cache_ttl_filings :timer.hours(24)      # Company filings rarely change
@cache_ttl_ownership :timer.hours(12)    # Ownership changes moderately
@cache_ttl_sanctions :timer.hours(6)     # Sanctions updated frequently
@cache_ttl_lei :timer.hours(48)          # LEI very stable
```

**Expected Benefits**:
- 95% reduction in API calls (business data very static)
- <1ms cache hit latency
- Significant API cost savings (commercial data sources expensive)

### Spore 2: Circuit Breaker Pattern

**Application to Business/Financial Sources**:
- Handle OpenCorporates rate limits (100 req/min free tier)
- Protect against Companies House API timeouts
- Manage SEC EDGAR throttling
- Fallback for commercial API failures (D&B, etc.)

**Domain-Specific Adaptations**:
```elixir
@circuit_breaker_threshold 3              # Stricter for rate-limited APIs
@circuit_breaker_timeout 300_000          # 5 minutes (longer recovery)
@rate_limit_buffer 0.8                    # Use 80% of rate limit, not 100%
```

### Spore 3: Source Behaviour Pattern

**Application to Business/Financial Sources**:
```elixir
@behaviour PrismaticOsintCore.Behaviours.Source

@impl true
def search_by_name(company_name, opts \\ [])     # Company name search
def search_by_jurisdiction(country, opts \\ []) # Search by country
def get_company(company_id, opts \\ [])          # Get specific company
def get_officers(company_id)                     # Get company officers
def get_filings(company_id, year)                # Get annual filings
def check_sanctions(entity_name)                 # Sanctions screening
def get_ownership_chain(company_id)              # UBO chain
def health_check()                               # Check API availability
def rate_limit_info()                            # Check API quota
```

### Spore 4: Rate Limiting Pattern

**Application to Business/Financial Sources**:
- OpenCorporates Free: 100 requests/minute, 5000/month
- Companies House: 600 requests/5 minutes
- SEC EDGAR: 10 requests/second (user-agent required)
- GLEIF: 60 requests/minute
- Commercial APIs: Variable (expensive, careful management)

**Domain-Specific Adaptations**:
```elixir
@rate_limits %{
  opencorporates_free: {100, :minute, 5000, :month},
  companies_house: {600, {5, :minutes}},
  sec_edgar: {10, :second},
  gleif: {60, :minute},
  dun_bradstreet: {50, :hour}  # Conservative for paid API
}
```

### Spore 5: International Data Parsing Pattern

**NEW DOMAIN-SPECIFIC PATTERN**:

**Date Formats** (varies by jurisdiction):
- US: `MM/DD/YYYY` (SEC filings)
- UK: `DD/MM/YYYY` (Companies House)
- ISO: `YYYY-MM-DD` (GLEIF, OpenCorporates)
- EU: `DD.MM.YYYY` (some registries)

**Company Identifiers**:
- LEI: `529900T8BM49AURSDO55` (20 chars)
- UK Company Number: `12345678` (8 digits)
- US CIK: `0001234567` (10 digits, SEC)
- EU VAT: `GB123456789` (country prefix)

**Currency Handling**:
- Multi-currency support (USD, EUR, GBP, etc.)
- Exchange rate conversion
- Financial amount parsing

**Address Formats**:
- US: Street, City, State ZIP
- UK: Street, City, Postcode
- EU: Street, Postal Code City, Country

```elixir
def parse_financial_date(date_string, jurisdiction) do
  case jurisdiction do
    :us -> parse_us_date(date_string)
    :uk -> parse_uk_date(date_string)
    :eu -> parse_eu_date(date_string)
    _ -> Date.from_iso8601(date_string)
  end
end

def parse_company_identifier(identifier) do
  cond do
    String.length(identifier) == 20 and String.match?(identifier, ~r/^[A-Z0-9]{20}$/) ->
      {:lei, identifier}
    String.length(identifier) == 8 and String.match?(identifier, ~r/^[0-9]{8}$/) ->
      {:uk_company_number, identifier}
    String.match?(identifier, ~r/^[0-9]{10}$/) ->
      {:us_cik, identifier}
    true ->
      {:unknown, identifier}
  end
end

def parse_financial_amount(amount_string, currency) do
  # Handle thousands separators, currency symbols
  amount_string
  |> String.replace(~r/[^0-9.-]/, "")
  |> Decimal.new()
  |> then(&%{amount: &1, currency: currency})
end
```

### Spore 6: HTML/PDF Parsing Pattern

**Application to Business/Financial Sources**:
- SEC EDGAR filings (HTML + XBRL)
- Companies House PDFs (annual accounts)
- OpenCorporates HTML pages
- Sanctions list PDFs

**Domain-Specific Adaptations**:
```elixir
def parse_sec_filing(html) do
  html
  |> Floki.find("div.filing")
  |> extract_filing_metadata()
  |> extract_financial_tables()
  |> extract_signatures()
end

def parse_companies_house_filing(pdf_path) do
  # PDF parsing for UK annual accounts
  # Extract balance sheet, P&L, directors
end
```

### Spore 7: Confidence Scoring Pattern

**Application to Business/Financial Sources**:
- Official registries (Companies House, SEC): 1.0
- GLEIF (verified): 0.95
- OpenCorporates (aggregated): 0.85
- Commercial providers (D&B): 0.90
- Sanctions lists (official): 1.0
- UBO registries (self-reported): 0.75

```elixir
def calculate_confidence(source_type, data_age, verification) do
  base = source_confidence(source_type)
  age_penalty = if data_age > 365, do: -0.1, else: 0.0
  verified_bonus = if verification, do: 0.05, else: 0.0

  max(min(base + age_penalty + verified_bonus, 1.0), 0.5)
end
```

## Planned Domain Architecture

### Modules (To Be Implemented)

```
lib/prismatic_osint_business_financial/
├── application.ex              # OTP application
├── domain.ex                   # Main API - unified access
├── correlation.ex              # Cross-source correlation
├── entity_resolver.ex          # Entity deduplication (companies, officers)
├── ownership_analyzer.ex       # UBO chain analysis
├── sanctions_screener.ex       # Real-time sanctions checking
├── financial_analyzer.ex       # Financial health assessment
└── network_builder.ex          # Corporate network mapping
```

### Correlation Strategy

**Primary Keys**:
- LEI (Legal Entity Identifier) - global standard
- National company numbers (UK, US CIK, etc.)
- VAT numbers (EU)
- D-U-N-S numbers (Dun & Bradstreet)

**Secondary Correlation**:
- Company name matching (fuzzy, international)
- Officer name matching (directors, UBOs)
- Address matching (registered offices)
- Date of incorporation matching

### Risk Assessment (Business/Financial-Specific)

**Risk Factors**:
- Sanctions match (any list): +1.0 (CRITICAL)
- Recent insolvency: +0.5
- Multiple dissolved companies (officers): +0.3
- PEP (Politically Exposed Person) officers: +0.4
- High-risk jurisdiction: +0.3
- Late filings/fines: +0.2
- Adverse media: +0.3
- Complex ownership structure: +0.2

**Risk Levels**:
- 0.0-0.2: Low risk
- 0.2-0.4: Medium risk
- 0.4-0.6: High risk
- 0.6-0.8: Very high risk
- 0.8-1.0: Critical risk (sanctions, fraud)

## Usage Examples (Planned)

### Example 1: Company Due Diligence

```elixir
# Search company globally
{:ok, profile} = PrismaticOsintBusinessFinancial.Domain.get_company_profile(
  lei: "529900T8BM49AURSDO55"
)

# Check sanctions
{:ok, sanctions_result} = PrismaticOsintBusinessFinancial.SanctionsScreener.check(%{
  name: profile.name,
  jurisdiction: profile.jurisdiction,
  lei: profile.lei
})

# Analyze ownership chain
{:ok, ownership} = PrismaticOsintBusinessFinancial.OwnershipAnalyzer.get_ubo_chain(
  lei: profile.lei
)

# Risk assessment
case profile.risk_assessment.level do
  :low -> "Proceed with standard checks"
  :medium -> "Enhanced due diligence required"
  :high -> "Senior approval needed"
  :very_high -> "Escalate to compliance"
  :critical -> "Do not proceed - sanctions/fraud risk"
end
```

### Example 2: Officer Background Check

```elixir
# Search officer across all registries
{:ok, officer_profile} = PrismaticOsintBusinessFinancial.Domain.search_officer(
  name: "John Smith",
  dob: ~D[1970-01-01]
)

# Get all associated companies
companies = officer_profile.companies

# Check for red flags
red_flags = [
  multiple_dissolutions?: length(Enum.filter(companies, &(&1.status == :dissolved))) > 3,
  sanctioned?: officer_profile.sanctions_match,
  pep?: officer_profile.pep_status,
  adverse_media?: !Enum.empty?(officer_profile.adverse_media)
]
```

### Example 3: Corporate Network Analysis

```elixir
# Map corporate network
{:ok, network} = PrismaticOsintBusinessFinancial.NetworkBuilder.build_network(
  root_lei: "529900T8BM49AURSDO55",
  depth: 3  # 3 levels of ownership
)

# Identify high-risk entities in network
high_risk_nodes = network.nodes
  |> Enum.filter(&(&1.risk_level in [:very_high, :critical]))

# Check for circular ownership
{:ok, cycles} = PrismaticOsintBusinessFinancial.NetworkBuilder.detect_cycles(network)
```

## Performance Characteristics (Expected)

### Response Times
- LEI lookup: 100-300ms (GLEIF API fast)
- OpenCorporates search: 500-2000ms (free tier slower)
- SEC filing retrieval: 1-3 seconds
- Ownership chain: 2-5 seconds (multiple API calls)
- Comprehensive profile: 5-10 seconds

### Caching Benefits
- Cache hit rate: ~95% (business data very static)
- TTL: 12-48 hours depending on data type
- API cost reduction: 90-95% (critical for paid APIs)

## Implementation Priority

### Phase 1: Core Sources (High Priority)
1. OpenCorporates API (free tier)
2. Companies House API (UK)
3. GLEIF API (LEI)
4. OFAC sanctions list
5. EU consolidated sanctions

### Phase 2: Financial Data (Medium Priority)
6. SEC EDGAR (US filings)
7. OpenOwnership (UBO data)
8. UN sanctions list

### Phase 3: Commercial APIs (Lower Priority - Requires Licenses)
9. Dun & Bradstreet API
10. (Reserved for future commercial integrations)

## Related Documentation

### Pattern Library
- **[Mycelial Spores](../../.claude/patterns/mycelial-spores-czech-legal.md)** - Pattern catalog
- **[ETS Caching Template](../../.claude/patterns/templates/ets-caching-template.ex)** - Caching pattern
- **[Circuit Breaker Template](../../.claude/patterns/templates/circuit-breaker-template.ex)** - Fault tolerance

### Reference Implementations
- **[Czech Legal Domain](../prismatic_osint_czech_legal/CLAUDE.md)** - Domain aggregation pattern
- **[EU Institutions Domain](../prismatic_osint_eu_institutions/CLAUDE.md)** - Cross-domain correlation

---

**Pattern Propagation Status**: ✅ COMPLETE
**Implementation Status**: 🔜 READY FOR DEVELOPMENT
**Success Rate Projection**: 95%+ (based on proven patterns)

*CHARLIE Squad - Phase 3 Deliverable*
*Operation: Mycelial Genesis - Cross-Domain Emergence*
*Pattern Application Guide - November 16, 2025*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
