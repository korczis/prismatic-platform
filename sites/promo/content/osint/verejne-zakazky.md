+++
title = "Verejne zakazky"
weight = 17
[extra]
icon = "document-text"
color = "blue"
category = "czech"
type = "company"
module = "VerejneZakazky"
source_type = "registry"
description = "Czech Public Procurement portal - tenders, bids, contract awards, and procurement analytics"
has_api = true
url = "https://www.vestnikverejnychzakazek.cz"
rate_limit = "Open data, no official rate limit"
capabilities = ["Tender Search", "Contract Award Tracking", "Bidder Analysis", "Procurement Statistics", "ICO-Based Lookup", "Historical Procurement Data"]
+++

## Overview

Vestnik verejnych zakazek (Public Procurement Bulletin) is the official Czech public procurement portal operated by the Ministry for Regional Development. It publishes all public procurement notices required by Czech law (Act No. 134/2016 Sb. on Public Procurement) and EU procurement directives (2014/24/EU and 2014/25/EU), including tender announcements, qualification requirements, bid submissions, contract awards, and modifications. The portal also feeds into the EU TED (Tenders Electronic Daily) system for above-threshold procurements, creating a bidirectional flow of procurement intelligence between Czech and EU databases.

For [OSINT](@/glossary/osint.md) investigations, the procurement portal reveals competitive dynamics between bidders, pricing patterns, win rates of specific companies, and relationships between contracting authorities and their preferred suppliers. Public procurement in the Czech Republic represents approximately CZK 600-700 billion annually, making procurement data an essential intelligence source for understanding government-private sector financial relationships. The complete lifecycle from tender notice through contract award provides transparency into how public funds are allocated to private companies.

The portal is complemented by ISVZ (Informacni system o verejnych zakazkach), the Information System on Public Contracts, which maintains structured data on all procurement procedures. Together, these systems provide the most comprehensive view of Czech public procurement available, covering everything from small municipal purchases to major infrastructure projects worth billions of CZK.

For OSINT analysts, the combination of procurement data with [Registr smluv](@/osint/registr-smluv.md) contract data creates a complete pipeline from procurement procedure through contract execution. This enables analysis of the full procurement lifecycle: how contracts are tendered, who competes, who wins, at what price, and what the resulting contracts contain.

## Data Sources and Coverage

The portal covers all procurement procedures subject to Czech procurement law, with data available from multiple integration points.

| Data Category | Description | Completeness |
|--------------|-------------|-------------|
| **Tender Notices** | Public contract opportunities with specifications and deadlines | Complete (legally required) |
| **Bidder Information** | Companies that submitted bids, their prices, and evaluation scores | Complete for awarded contracts |
| **Contract Awards** | Winning bidder, final price, award criteria and scoring | Complete |
| **Contracting Authority** | Issuing entity, contact details, procurement department | Complete |
| **Contract Modifications** | Amendments, price changes, scope modifications | Complete (post-2016) |
| **Cancellations** | Cancelled procedures with stated reasons | Complete |
| **Qualification Requirements** | Technical, economic, and professional requirements | Complete |
| **Evaluation Criteria** | Award criteria weightings and evaluation methodology | Complete |
| **Subcontractor Declarations** | Declared subcontractors for awarded contracts | Where applicable |

### Procurement Categories

| Category | Description | Annual Volume |
|----------|-------------|---------------|
| **Supply Contracts** | Purchase of goods, materials, equipment | 15,000+ |
| **Service Contracts** | Consultancy, IT services, maintenance, cleaning | 20,000+ |
| **Works Contracts** | Construction, renovation, infrastructure | 10,000+ |
| **Framework Agreements** | Multi-year agreements with periodic ordering | 5,000+ |
| **Dynamic Purchasing Systems** | Electronic ordering systems for routine purchases | 2,000+ |
| **Concession Contracts** | Service or works concessions | 500+ |

### Procurement Procedure Types

| Procedure | Description | Threshold |
|-----------|-------------|-----------|
| **Open Procedure** | Any interested operator may submit a tender | Above-threshold |
| **Restricted Procedure** | Two-stage: qualification then invitation to tender | Above-threshold |
| **Negotiated Without Publication** | Direct negotiation with selected suppliers | Below-threshold or exceptions |
| **Simplified Undercut** | Simplified procedure for below-threshold contracts | Below EU thresholds |
| **Innovation Partnership** | R&D-focused procurement for novel solutions | Any value |
| **Design Contest** | Competitive selection for creative/design work | Any value |

## API Integration

The portal provides structured data through XML feeds, open data exports, and the ISVZ data service. The Czech National Open Data Catalogue (data.gov.cz) provides machine-readable procurement datasets.

### Data Access Points

| Access Point | Format | Description |
|-------------|--------|-------------|
| **Vestnik VZ Web** | HTML | Web search interface at vestnikverejnychzakazek.cz |
| **ISVZ Open Data** | XML/JSON | Structured procurement data exports |
| **data.gov.cz** | CSV/JSON | National Open Data Catalogue |
| **TED/EU** | XML | EU Tenders Electronic Daily (above-threshold) |
| **Profil zadavatele** | XML | Contracting authority procurement profiles |

### ISVZ Data Endpoints

| Endpoint | Method | Description |
|----------|--------|-------------|
| `/isvz/search` | GET | Search procurement procedures |
| `/isvz/detail/{id}` | GET | Get procedure details |
| `/isvz/export` | GET | Bulk data export |
| `/isvz/stats` | GET | Procurement statistics |

## Query Examples

### curl Examples

```bash
# Search procurement notices (web scraping)
curl "https://www.vestnikverejnychzakazek.cz/SearchForm/Search?query=IT+services"

# Download open data from national catalogue
curl -O "https://data.gov.cz/datova-sada/verejne-zakazky-2025.csv"

# Search EU TED for Czech above-threshold procurements
curl "https://ted.europa.eu/api/v3.0/notices/search?query=CY%3D%22CZ%22&limit=100"

# Get contracting authority procurement profile
curl "https://www.vestnikverejnychzakazek.cz/ProfilZadavatele/Detail/{profile_id}"

# Download ISVZ structured data
curl "https://isvz.nipez.cz/isvz/export?format=json&year=2025"
```

### Elixir Integration

```elixir
# Search procurement procedures by keyword
{:ok, results} = PrismaticOsint.VerejneZakazky.search("kyberneticka bezpecnost",
  year: 2025,
  status: :awarded
)
# => %{
#   total: 47,
#   procurements: [
#     %{id: "VZ-2025-012345",
#       title: "Cybersecurity monitoring services",
#       contracting_authority: %{name: "Ministerstvo vnitra", ico: "00007064"},
#       estimated_value: 25_000_000,
#       procedure_type: :open,
#       award: %{
#         winner: %{name: "Security Corp s.r.o.", ico: "12345678"},
#         final_price: 22_500_000,
#         bid_count: 5,
#         award_date: ~D[2025-06-15]
#       }}
#   ]
# }

# Get all procurements for a specific company (as bidder or winner)
{:ok, company_procurement} = PrismaticOsint.VerejneZakazky.by_company("12345678",
  role: :any,
  year_from: 2020
)
# => %{
#   ico: "12345678",
#   company_name: "IT Services s.r.o.",
#   as_winner: %{count: 23, total_value: 145_000_000},
#   as_bidder: %{count: 45, total_value: 320_000_000},
#   win_rate: 0.51,
#   avg_bid_to_award_ratio: 0.92,
#   top_clients: [
#     %{name: "Min. financí", contracts: 8, total: 65_000_000},
#     %{name: "CSSZ", contracts: 5, total: 45_000_000}
#   ]
# }

# Analyze contracting authority procurement patterns
{:ok, authority} = PrismaticOsint.VerejneZakazky.authority_profile("00007064",
  year: 2025
)
# => %{
#   name: "Ministerstvo vnitra",
#   ico: "00007064",
#   total_procurements_2025: 156,
#   total_value_2025: 2_350_000_000,
#   by_procedure: %{open: 45, restricted: 12, negotiated: 99},
#   top_suppliers: [
#     %{name: "Big IT a.s.", contracts: 15, total: 450_000_000}
#   ],
#   single_bidder_rate: 0.35,  # 35% with only one bid
#   cancellation_rate: 0.08    # 8% cancelled
# }

# Detect procurement anomalies
{:ok, anomalies} = PrismaticOsint.VerejneZakazky.detect_anomalies("00007064",
  checks: [:single_bidder, :price_clustering, :bid_rotation, :winner_concentration]
)
# => %{
#   single_bidder_anomaly: :elevated,  # 35% vs 25% national average
#   price_clustering: :none,
#   bid_rotation: :suspected,  # Pattern: A->B->C->A among 3 suppliers
#   winner_concentration: :high  # Top 3 suppliers win 60% of contracts
# }

# Cross-reference with contract registry
{:ok, lifecycle} = PrismaticOsint.Pipeline.procurement_lifecycle("VZ-2025-012345",
  sources: [:verejne_zakazky, :registr_smluv, :uohs, :hlidac_statu]
)
```

## Data Schema

| Field | Type | Description |
|-------|------|-------------|
| `procurement.id` | string | Unique procurement identifier |
| `procurement.title` | string | Procurement title/subject |
| `procurement.cpv_codes` | array | Common Procurement Vocabulary codes |
| `procurement.estimated_value` | number | Estimated contract value in CZK |
| `procurement.procedure_type` | enum | Open, restricted, negotiated, simplified |
| `procurement.status` | enum | Published, open, evaluation, awarded, cancelled |
| `procurement.publication_date` | date | Date of notice publication |
| `procurement.submission_deadline` | datetime | Deadline for bid submission |
| `authority.name` | string | Contracting authority legal name |
| `authority.ico` | string | Contracting authority ICO |
| `authority.type` | enum | Ministry, agency, municipality, state enterprise |
| `award.winner_name` | string | Name of the winning bidder |
| `award.winner_ico` | string | Winner's company identification number |
| `award.final_price` | number | Awarded contract price in CZK |
| `award.bid_count` | integer | Number of bids received |
| `award.award_date` | date | Date of contract award decision |
| `award.criteria` | array | Evaluation criteria and weights |
| `bidders[].name` | string | Bidder company name |
| `bidders[].ico` | string | Bidder ICO |
| `bidders[].price` | number | Bid price in CZK |
| `bidders[].score` | number | Evaluation score |
| `modification.type` | enum | Price change, scope change, duration change |
| `modification.original_value` | number | Original contract value |
| `modification.modified_value` | number | Modified contract value |

## Use Cases

### Bid-Rigging Detection

Analysis of bidding patterns across multiple procurement procedures reveals potential bid-rigging indicators. Consistent bid rotation among a small group of companies, unusually narrow price spreads between bidders, and companies that submit losing bids with predictably higher prices all suggest coordinated bidding. Cross-referencing with [UOHS](@/osint/uohs.md) cartel decisions provides confirmed examples of these patterns.

### Supplier Dependency Analysis

By aggregating procurement data over multiple years, analysts identify companies whose revenue is heavily concentrated in public procurement. High dependency on a single contracting authority or government sector creates business risk and may indicate preferential relationships that warrant investigation.

### Contracting Authority Assessment

Analysis of procurement patterns by contracting authority reveals institutional procurement practices. Authorities with high rates of single-bidder procedures, frequent use of negotiated procedures without publication, or concentration of contracts among a few suppliers may have procurement governance issues.

### Competitive Intelligence

Procurement data reveals the pricing strategies and competitive positioning of companies in public markets. Bid prices, win rates, and the types of contracts pursued provide intelligence about competitor capabilities and market positioning that is unavailable through any other public source.

### Due Diligence

Companies involved in public procurement generate extensive public records through the procurement process. Due diligence on these companies should include analysis of their procurement win rates, pricing patterns, the types of contracts they pursue, and any procurement review decisions from [UOHS](@/osint/uohs.md) that involve them.

### Procurement Integrity Monitoring

Civil society organizations and investigative journalists use procurement data to monitor the integrity of public spending. Statistical analysis of procurement patterns identifies systemic issues including market concentration, procedural shortcuts, and potential corruption indicators.

## Limitations

| Limitation | Impact | Mitigation |
|------------|--------|------------|
| **Below-threshold gaps** | Small contracts below procurement thresholds not published | Use [Registr smluv](@/osint/registr-smluv.md) for contracts above CZK 50,000 |
| **Data quality variability** | Free-text fields (titles, descriptions) vary in quality | Use CPV codes and ICO numbers for structured analysis |
| **Complex data model** | Procurement procedures have many stages and statuses | Build simplified analytical models for investigation use |
| **Historical data limits** | Comprehensive digital records begin around 2006 | Supplement with UOHS decision history for older cases |
| **Bid details** | Individual bid prices not always published for below-threshold | Focus on above-threshold procurements for full bid data |
| **No beneficial ownership** | Procurement records show company names but not owners | Cross-reference with [Justice.cz](@/osint/justice-cz.md) for ownership |

## Legal and Ethical Considerations

**Public Data by Law**: Czech procurement law (Act 134/2016 Sb.) mandates publication of procurement notices, contract awards, and related documents. This data is explicitly intended for public access and transparency.

**EU Transparency**: Above-threshold procurements are also published in the EU TED system pursuant to EU procurement directives. EU-level data is freely accessible for analysis and research purposes.

**Commercial Sensitivity**: Published bid prices and evaluation scores are public by law, but analysts should be aware that this data reveals pricing strategies that companies may consider commercially sensitive.

**Statistical Analysis**: Using procurement data for statistical analysis of patterns (bid-rigging indicators, concentration metrics) is a legitimate analytical activity widely practiced by competition authorities, academics, and investigative journalists.

## Integration with Prismatic Platform

Within the [Prismatic Platform](@/apps/prismatic.md), public procurement data serves as a core component of the Czech business intelligence pipeline.

- **Procurement Analytics Dashboard**: The platform provides real-time procurement monitoring with statistical anomaly detection for bid-rigging, concentration, and procedural irregularity indicators.
- **Supplier Intelligence**: Procurement records build comprehensive supplier profiles including win rates, pricing patterns, client concentration, and competitive positioning.
- **Cross-Registry Correlation**: Procurement data is cross-referenced with [ARES](@/osint/ares.md) company data, [Registr smluv](@/osint/registr-smluv.md) contracts, [CEDR](@/osint/cedr.md) subsidies, and [Hlidac statu](@/osint/hlidac-statu.md) analytics for comprehensive government-business relationship mapping.
- **Integrity Monitoring**: Statistical analysis of procurement patterns feeds into the platform's entity risk scoring, flagging companies and authorities with anomalous procurement behavior.
- **UOHS Cross-Reference**: Procurement data is automatically cross-referenced with [UOHS](@/osint/uohs.md) procurement review decisions to identify entities with regulatory enforcement history.
- **EU TED Integration**: Above-threshold procurements are correlated with EU TED data for cross-border procurement intelligence.

## Best Practices

1. **Use CPV codes for sector analysis**: Common Procurement Vocabulary codes provide standardized classification of procurement subjects, enabling sector-level analysis across contracting authorities.

2. **Calculate win rates over time**: A company's win rate across multiple procurement procedures is more informative than individual contract awards. Track win rates over 3-5 year periods for reliable patterns.

3. **Monitor single-bidder rates**: Procurement procedures with only one bidder may indicate market issues (too restrictive requirements, insufficient competition) or deliberate restriction. Compare against sector averages.

4. **Cross-reference with Registr smluv**: The procurement award only tells part of the story. Cross-reference with [Registr smluv](@/osint/registr-smluv.md) to see the actual contract terms, amendments, and final costs.

5. **Track price-to-estimate ratios**: Compare awarded prices against estimated values. Consistently high ratios may indicate inflated estimates; very low ratios may indicate predatory pricing or unsustainable bids.

6. **Analyze modification patterns**: Contract modifications that significantly increase price or scope after award may indicate strategic underbidding followed by change-order exploitation.

7. **Use Hlidac statu analytics**: [Hlidac statu](@/osint/hlidac-statu.md) provides pre-computed procurement analytics for many Czech entities, saving analysis time for common investigations.

## Related Providers

- [Registr smluv](@/osint/registr-smluv.md) - Contracts resulting from procurement awards
- [UOHS](@/osint/uohs.md) - Competition authority reviewing procurement irregularities
- [Hlidac statu](@/osint/hlidac-statu.md) - Government watchdog with procurement analytics
- [ARES](@/osint/ares.md) - Czech business registry for bidder identification
- [Justice.cz](@/osint/justice-cz.md) - Commercial Register for ownership of procurement winners
- [CEDR](@/osint/cedr.md) - Central Register of Subsidies for cross-funding analysis
