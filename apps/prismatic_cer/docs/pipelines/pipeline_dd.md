# Corporate Due Diligence Pipeline

**Version**: 1.0.0
**Classification**: ARCHER SUPREME Product Pipeline Definition
**Date**: 2025-12-08
**Product**: Corporate DD - Investment/Supplier Due Diligence Reports

---

## Executive Summary

The Corporate Due Diligence pipeline provides comprehensive company analysis for investment decisions, supplier vetting, and M&A due diligence. Delivers professional-grade reports with ownership analysis, financial health assessment, compliance screening, and risk scoring.

**Input Types**: Czech ICO, Company Name, Foreign Registration Number
**Output**: Professional DD Report (30-80 pages) with Risk Score (0-100)
**Target Market**: PE/VC firms, M&A advisors, procurement, banks
**Pricing**: 5,000-50,000 CZK per report (tiered by depth)

---

## Pipeline Architecture

```
                              CORPORATE DUE DILIGENCE PIPELINE
    ================================================================================

    INPUT LAYER                     ANALYSIS LAYER                      OUTPUT LAYER
    -----------                     --------------                      ------------

    +-------------+                 +------------------+                +--------------+
    | Company ID  |-------+         | Registry Mining  |                | DD Score     |
    | - ICO       |       |         | (8+ sources)     |                |   (0-100)    |
    | - Name      |       |         +------------------+                +--------------+
    | - Foreign   |       |                  |                                 |
    +-------------+       v                  v                                 v
                     +---------+    +------------------+    +---------+  +-----------+
                     | Company |--->| Ownership        |--->| Compl-  |->| Financial |
                     | Resolver|    | Analysis         |    | iance   |  | Health    |
                     +---------+    +------------------+    | Screen  |  | Analysis  |
                          |                  |              +---------+  +-----------+
                          v                  v                   |            |
                     +---------+    +------------------+         v            v
                     | ARES    |    | Beneficial       |    +---------+  +-----------+
                     | Lookup  |    | Owner Graph      |    | Sanc-   |  | Credit    |
                     |         |    | (6 sources)      |    | tions   |  | Scoring   |
                     +---------+    +------------------+    | Check   |  | Engine    |
                                             |              +---------+  +-----------+
                                             v                   |            |
                                    +------------------+         v            v
                                    | Nominee Risk     |    +---------+  +-----------+
                                    | Assessment       |    | PEP/    |  | LLM Risk  |
                                    +------------------+    | AML     |  | Analysis  |
                                             |              | Screen  |  +-----------+
                                             v              +---------+       |
                                    +------------------+         |            v
                                    | Cross-Border     |         v       +-----------+
                                    | Structure        |    +---------+  | Report    |
                                    | Analysis         |    | Legal   |  | Generator |
                                    +------------------+    | Issues  |  +-----------+
                                             |              +---------+       |
                                             v                   |            v
                                    +------------------+         v       +-----------+
                                    | Entity Graph     |    +---------+  | DD REPORT |
                                    | Visualization    |    | Risk    |  | OUTPUT    |
                                    +------------------+    | Matrix  |  +-----------+
                                                            +---------+
```

---

## Input Requirements

### 1. Czech Company (ICO)

```elixir
%{
  subject_type: :czech_company,
  ico: "12345678",                          # Required - 8-digit ICO

  # Scope configuration
  depth: :comprehensive,                     # :basic | :standard | :comprehensive
  include_subsidiaries: true,               # Analyze subsidiary network
  include_cross_border: true,               # EBR cross-border verification
  include_financials: true,                 # Financial statement analysis
  max_ownership_depth: 5,                   # Ownership chain depth

  # Context (optional)
  transaction_value: 10_000_000,            # For risk calibration
  purpose: :investment_dd,                  # :investment | :supplier | :ma | :kyc
  sector: :technology                       # Industry context
}
```

### 2. Company Name Search

```elixir
%{
  subject_type: :company_search,
  company_name: "Example Technology s.r.o.",  # Required
  country: "CZ",                              # Default: CZ
  city: "Praha",                              # Optional filter

  depth: :standard
}
```

### 3. Foreign Company (Cross-Border)

```elixir
%{
  subject_type: :foreign_company,
  registration_number: "HRB123456",          # Foreign reg number
  country: "DE",                              # ISO country code
  company_name: "German Parent GmbH",         # Optional

  include_czech_subsidiaries: true,          # Find CZ subsidiaries
  depth: :comprehensive
}
```

---

## Processing Steps

### Phase 1: Company Resolution (< 2 seconds)

```elixir
defmodule Pipeline.DD.CompanyResolver do
  def resolve(%{subject_type: :czech_company, ico: ico}) do
    with {:ok, ares_data} <- Ares.get_by_ico(ico),
         :ok <- validate_active_company(ares_data) do
      {:ok, build_company_profile(ares_data)}
    end
  end

  def resolve(%{subject_type: :company_search, company_name: name}) do
    with {:ok, results} <- Ares.search_by_name(name),
         {:ok, selected} <- select_best_match(results) do
      {:ok, build_company_profile(selected)}
    end
  end

  def resolve(%{subject_type: :foreign_company} = input) do
    with {:ok, ebr_data} <- EBR.get_company(input.registration_number, input.country) do
      {:ok, build_foreign_profile(ebr_data)}
    end
  end
end
```

### Phase 2: Registry Mining (5-15 seconds)

**Parallel Registry Queries:**

| Registry | Module | Timeout | Data Type |
|----------|--------|---------|-----------|
| **ARES** | `Ares.get_by_ico/1` | 10s | Basic company data |
| **Commercial Register** | `CommercialRegister.get_full_extract/1` | 30s | Full OR extract |
| **ISIR** | `ISIR.check_company/1` | 15s | Insolvency status |
| **Tax Authority** | `TaxAuthority.get_company_status/1` | 15s | VAT/unreliable payer |
| **Court Cases** | `CourtCases.search_by_ico/1` | 15s | Civil litigation |
| **Executors** | `Executors.check_company/1` | 15s | Execution proceedings |
| **Justice.cz** | `Justice.get_ownership_structure/1` | 30s | Ownership data |
| **EBR** | `EBR.get_cross_border_links/2` | 45s | EU structure |

```elixir
defmodule Pipeline.DD.RegistryMiner do
  @sources [
    {:ares, PrismaticOsintSources.Adapters.Czech.Ares},
    {:commercial_register, PrismaticOsintSources.Adapters.Czech.CommercialRegister},
    {:isir, PrismaticOsintSources.Adapters.Czech.Isir},
    {:tax_authority, PrismaticCer.TaxAuthority},
    {:court_cases, PrismaticOsintSources.Adapters.Czech.CourtCases},
    {:executors, PrismaticOsintSources.Adapters.Czech.Executors},
    {:justice, PrismaticOsintSources.Adapters.Czech.Justice},
    {:ebr, PrismaticOsintSources.Adapters.EU.EBR}
  ]

  def mine(company_profile, depth) do
    sources = sources_for_depth(depth)

    results =
      sources
      |> Task.async_stream(
        fn {name, module} ->
          {name, query_registry(module, company_profile.ico)}
        end,
        max_concurrency: 8,
        timeout: 60_000
      )
      |> collect_results()

    {:ok, results}
  end
end
```

### Phase 3: Ownership Analysis (3-10 seconds)

```elixir
defmodule Pipeline.DD.OwnershipAnalyzer do
  @moduledoc """
  Multi-source beneficial ownership verification using PrismaticCer.BeneficialOwnership.
  Builds complete ownership graph with nominee risk assessment.
  """

  def analyze(company_profile, registry_data, opts) do
    # Use existing BeneficialOwnership module with all sources
    ownership_opts = [
      sources: [:tax_authority, :justice, :commercial_register, :rejstrik_firem, :ares, :ebr, :isir_deep],
      assess_nominee_risk: true,
      cache: true
    ]

    with {:ok, ownership_result} <- BeneficialOwnership.verify(company_profile.ico, ownership_opts),
         {:ok, cross_border} <- BeneficialOwnership.verify_cross_border_ownership(company_profile.ico, opts) do

      # Build ownership graph for visualization
      graph = build_ownership_graph(ownership_result, cross_border)

      # Calculate ownership complexity score
      complexity = calculate_ownership_complexity(graph)

      {:ok, %{
        beneficial_owners: ownership_result.beneficial_owners,
        ownership_graph: graph,
        cross_border_structure: cross_border,
        nominee_risk: ownership_result.nominee_risk_assessment,
        complexity_score: complexity,
        verification_confidence: ownership_result.confidence,
        verification_sources: ownership_result.verification_sources
      }}
    end
  end

  defp calculate_ownership_complexity(graph) do
    # Score based on:
    # - Number of ownership levels
    # - Number of jurisdictions
    # - Indirect ownership percentage
    # - Nominee indicators

    levels = graph.max_depth
    jurisdictions = length(graph.countries_involved)
    indirect_pct = calculate_indirect_percentage(graph)

    base_score = (levels * 15) + (jurisdictions * 10) + (indirect_pct * 0.3)
    min(round(base_score), 100)
  end
end
```

### Phase 4: Compliance Screening (5-15 seconds)

```elixir
defmodule Pipeline.DD.ComplianceScreener do
  @moduledoc """
  Comprehensive compliance screening using existing Prismatic modules.
  """

  def screen(company_profile, ownership_data) do
    # Screen company
    {:ok, company_sanctions} = Sanctions.screen_entity(
      company_profile.ico,
      :company,
      name: company_profile.name
    )

    # Screen all beneficial owners
    owner_screenings =
      ownership_data.beneficial_owners
      |> Task.async_stream(fn owner ->
        screen_owner(owner)
      end, max_concurrency: 5, timeout: 30_000)
      |> Enum.map(&extract_result/1)

    # PEP screening for owners
    pep_results = screen_for_pep(ownership_data.beneficial_owners)

    # AML red flags
    aml_flags = detect_aml_red_flags(company_profile, ownership_data)

    {:ok, %{
      company_sanctions: company_sanctions,
      owner_sanctions: owner_screenings,
      pep_exposure: pep_results,
      aml_red_flags: aml_flags,
      overall_compliance_score: calculate_compliance_score(company_sanctions, owner_screenings, pep_results, aml_flags)
    }}
  end

  defp detect_aml_red_flags(company, ownership) do
    flags = []

    # Shell company indicators
    flags = if shell_company_indicators?(company, ownership) do
      [:shell_company_risk | flags]
    else
      flags
    end

    # Offshore jurisdiction exposure
    flags = if offshore_exposure?(ownership) do
      [:offshore_jurisdiction | flags]
    else
      flags
    end

    # Nominee structure
    flags = if ownership.nominee_risk && ownership.nominee_risk.overall_risk == :high do
      [:nominee_structure | flags]
    else
      flags
    end

    # Layered ownership
    flags = if ownership.ownership_graph.max_depth > 3 do
      [:complex_layering | flags]
    else
      flags
    end

    flags
  end
end
```

### Phase 5: Financial Health Analysis (3-8 seconds)

```elixir
defmodule Pipeline.DD.FinancialAnalyzer do
  @moduledoc """
  Financial health scoring using available data sources.
  """

  def analyze(company_profile, registry_data) do
    # Extract financial indicators from registry data
    financial_data = %{
      share_capital: extract_share_capital(registry_data),
      legal_form: company_profile.legal_form,
      founded_date: company_profile.founded_date,
      unreliable_payer: get_unreliable_payer_status(registry_data),
      insolvency_status: get_insolvency_status(registry_data),
      execution_count: count_executions(registry_data),
      court_case_count: count_court_cases(registry_data),
      tax_debts: get_tax_debt_indicators(registry_data)
    }

    # Calculate financial health score
    health_score = calculate_financial_health(financial_data)

    # Credit risk estimation
    credit_risk = estimate_credit_risk(financial_data)

    # Going concern assessment
    going_concern = assess_going_concern(financial_data)

    {:ok, %{
      financial_data: financial_data,
      health_score: health_score,
      credit_risk: credit_risk,
      going_concern: going_concern,
      red_flags: identify_financial_red_flags(financial_data),
      recommendations: generate_financial_recommendations(financial_data)
    }}
  end

  defp calculate_financial_health(data) do
    base_score = 100

    # Deductions
    score = base_score
    score = if data.unreliable_payer, do: score - 30, else: score
    score = if data.insolvency_status == :active, do: score - 50, else: score
    score = if data.insolvency_status == :resolved, do: score - 15, else: score
    score = score - min(data.execution_count * 10, 30)
    score = score - min(data.court_case_count * 5, 20)

    # Share capital adjustment
    score = if low_share_capital?(data.share_capital), do: score - 10, else: score

    max(score, 0)
  end
end
```

### Phase 6: Legal Issues Analysis (2-5 seconds)

```elixir
defmodule Pipeline.DD.LegalAnalyzer do
  @moduledoc """
  Comprehensive legal exposure analysis.
  """

  def analyze(company_profile, registry_data) do
    legal_issues = %{
      insolvency: extract_insolvency_details(registry_data.isir),
      court_cases: extract_court_cases(registry_data.court_cases),
      executions: extract_executions(registry_data.executors),
      regulatory_issues: check_regulatory_violations(company_profile),
      statutory_changes: analyze_statutory_changes(registry_data.commercial_register)
    }

    # Severity scoring
    severity_scores = calculate_legal_severity(legal_issues)

    # Timeline analysis
    timeline = build_legal_timeline(legal_issues)

    # Pattern detection
    patterns = detect_legal_patterns(legal_issues)

    {:ok, %{
      legal_issues: legal_issues,
      severity_scores: severity_scores,
      timeline: timeline,
      patterns: patterns,
      total_exposure: calculate_total_legal_exposure(severity_scores),
      material_issues: filter_material_issues(legal_issues)
    }}
  end
end
```

### Phase 7: LLM Risk Synthesis (5-15 seconds)

```elixir
defmodule Pipeline.DD.RiskSynthesizer do
  @moduledoc """
  LLM-powered risk synthesis and narrative generation.
  """

  def synthesize(analysis_results) do
    # Prepare context for LLM
    context = build_llm_context(analysis_results)

    # Generate risk narrative
    {:ok, narrative} = generate_risk_narrative(context)

    # Generate key findings
    {:ok, key_findings} = extract_key_findings(context)

    # Generate recommendations
    {:ok, recommendations} = generate_recommendations(context)

    # Calculate overall DD score
    dd_score = calculate_dd_score(analysis_results)

    {:ok, %{
      dd_score: dd_score,
      risk_level: score_to_risk_level(dd_score),
      executive_narrative: narrative,
      key_findings: key_findings,
      recommendations: recommendations,
      deal_breakers: identify_deal_breakers(analysis_results),
      risk_matrix: build_risk_matrix(analysis_results)
    }}
  end

  defp calculate_dd_score(results) do
    # Weighted combination of all analyses
    weights = %{
      ownership_complexity: 0.15,
      compliance_score: 0.25,
      financial_health: 0.25,
      legal_exposure: 0.20,
      operational_risk: 0.15
    }

    base_score =
      weights
      |> Enum.map(fn {key, weight} ->
        score = get_component_score(results, key)
        score * weight
      end)
      |> Enum.sum()

    # Apply priority floors for critical issues
    apply_critical_floors(base_score, results)
  end
end
```

### Phase 8: Report Generation (5-20 seconds)

```elixir
defmodule Pipeline.DD.ReportGenerator do
  @moduledoc """
  Professional DD report generation using ChromicPDF.
  """

  def generate(company_profile, analysis_results, synthesis) do
    report_sections = %{
      cover: build_cover_page(company_profile, synthesis),
      executive_summary: build_executive_summary(synthesis),
      company_overview: build_company_overview(company_profile),
      ownership_structure: build_ownership_section(analysis_results.ownership),
      compliance_analysis: build_compliance_section(analysis_results.compliance),
      financial_analysis: build_financial_section(analysis_results.financial),
      legal_analysis: build_legal_section(analysis_results.legal),
      risk_assessment: build_risk_section(synthesis),
      entity_graph: render_ownership_graph(analysis_results.ownership.ownership_graph),
      appendices: build_appendices(analysis_results),
      methodology: build_methodology_section(),
      disclaimer: build_legal_disclaimer()
    }

    html = render_dd_report_html(report_sections)

    {:ok, pdf_binary} = ChromicPDF.print_to_pdf({:html, html}, @pdf_options)

    {:ok, save_dd_report(pdf_binary, company_profile)}
  end
end
```

---

## Risk Scoring Algorithm

### Component Weights

| Component | Weight | Description |
|-----------|--------|-------------|
| **Compliance Score** | 25% | Sanctions, PEP, AML flags |
| **Financial Health** | 25% | Credit risk, solvency |
| **Legal Exposure** | 20% | Court cases, insolvency, executions |
| **Ownership Risk** | 15% | Complexity, nominee, opacity |
| **Operational Risk** | 15% | Age, sector, management |

### DD Score Formula

```elixir
def calculate_dd_score(components) do
  weights = %{
    compliance: 0.25,
    financial: 0.25,
    legal: 0.20,
    ownership: 0.15,
    operational: 0.15
  }

  # Invert scores (higher component score = lower risk)
  # DD Score: 0 = high risk, 100 = low risk
  base_score =
    components
    |> Enum.map(fn {key, component_score} ->
      weight = Map.get(weights, key, 0)
      (100 - component_score) * weight
    end)
    |> Enum.sum()

  # Invert final score for intuitive reading
  100 - base_score
end
```

### Priority Floors (Critical Override)

| Condition | Max DD Score | Description |
|-----------|--------------|-------------|
| Active sanctions match | 10 | Absolute deal breaker |
| Active insolvency | 20 | Major financial distress |
| Liquidation status | 15 | Company winding down |
| High-confidence PEP | 30 | Regulatory exposure |
| Multiple AML flags | 25 | Compliance risk |
| Unreliable VAT payer | 40 | Tax compliance issues |

---

## Output Formats

### Primary Output: DD Report PDF

**Structure (30-80 pages):**

1. **Cover Page** - Company name, ICO, report date, DD score badge
2. **Executive Summary** (2-3 pages)
   - DD score and risk level
   - Key findings (top 5)
   - Deal breakers (if any)
   - Recommendations
3. **Company Overview** (3-5 pages)
   - Legal information
   - Business activities
   - Key personnel
   - Company timeline
4. **Ownership Structure** (5-10 pages)
   - Beneficial owners table
   - Ownership graph visualization
   - Cross-border structure
   - Nominee risk assessment
5. **Compliance Analysis** (5-8 pages)
   - Sanctions screening results
   - PEP exposure
   - AML red flags
   - Regulatory status
6. **Financial Analysis** (5-10 pages)
   - Financial health score
   - Credit risk assessment
   - Going concern analysis
   - Key ratios (if available)
7. **Legal Analysis** (5-10 pages)
   - Insolvency status
   - Court cases
   - Execution proceedings
   - Legal timeline
8. **Risk Assessment** (3-5 pages)
   - Risk matrix
   - Category breakdown
   - Trend analysis
   - Peer comparison
9. **Entity Relationship Graph** (2-3 pages)
   - Interactive ownership visualization
   - Related entities
10. **Appendices** (10-20 pages)
    - Source documents
    - Registry extracts
    - Screening results
11. **Methodology** (2 pages)
12. **Legal Disclaimer** (1 page)

### Secondary Outputs

```elixir
# JSON API response
%{
  dd_report_id: "DD-20251208-12345678",
  company: %{ico: "12345678", name: "Example s.r.o."},
  dd_score: 67,
  risk_level: :medium,
  key_findings: [...],
  deal_breakers: [],
  recommendations: [...],
  pdf_path: "/reports/dd/DD-20251208-12345678.pdf",
  generated_at: ~U[2025-12-08 10:00:00Z]
}
```

---

## Compliance Considerations

### Regulatory Framework

- **AML Directive (6AMLD)**: Enhanced due diligence requirements
- **CER Law 266/2025 Sb.**: Supplier vetting for critical infrastructure
- **NIS2 Law 264/2025 Sb.**: Supply chain security
- **GDPR**: Personal data in ownership structures

### Data Handling

- **Beneficial owner data**: Special category under GDPR
- **PEP data**: Sensitive, requires justification
- **Financial data**: Business confidentiality
- **Retention**: 5 years for AML, configurable

### Audit Trail

```elixir
# Full audit logging
%{
  report_id: "DD-xxx",
  requested_by: "user@client.com",
  purpose: :investment_dd,
  subject_ico: "12345678",
  sources_queried: [...],
  data_accessed: [...],
  timestamp: ~U[2025-12-08 10:00:00Z],
  justification: "Pre-investment due diligence"
}
```

---

## Performance Targets

| Metric | Target | Notes |
|--------|--------|-------|
| **Basic DD** | < 30 seconds | ARES + ISIR + sanctions |
| **Standard DD** | < 90 seconds | Full registry + compliance |
| **Comprehensive DD** | < 5 minutes | All sources + LLM analysis |
| **PDF generation** | < 20 seconds | Full report rendering |
| **Throughput** | 50 reports/hour | With adequate resources |

---

## Integration Points

### Existing Prismatic Infrastructure

| Component | Usage |
|-----------|-------|
| `PrismaticCer.Vetting` | Core supplier vetting |
| `PrismaticCer.BeneficialOwnership` | 6-source ownership verification |
| `PrismaticCer.Sanctions` | EU/OFAC/UN screening |
| `PrismaticCer.TaxAuthority` | VAT/unreliable payer |
| `PrismaticCer.NomineeRisk` | Nominee detection |
| `PrismaticCer.Reporting` | PDF generation engine |
| `PrismaticCer.Risk.Calculator` | Risk scoring |
| `PrismaticOsintSources.Adapters.Czech.*` | Registry adapters |
| `PrismaticOsintSources.Adapters.EU.EBR` | Cross-border |
| `Prismatic.LLM.*` | LLM integration |

---

## Elixir Module Structure

```
apps/prismatic_cer/lib/prismatic_cer/products/corporate_dd/
├── pipeline.ex              # Main pipeline orchestrator
├── company_resolver.ex      # ICO/name resolution
├── registry_miner.ex        # Registry queries
├── ownership_analyzer.ex    # Ownership analysis
├── compliance_screener.ex   # Sanctions/PEP/AML
├── financial_analyzer.ex    # Financial health
├── legal_analyzer.ex        # Legal issues
├── risk_synthesizer.ex      # LLM synthesis
├── report_generator.ex      # PDF generation
├── templates/
│   ├── dd_report.html.eex
│   └── ownership_graph.svg.eex
└── schemas/
    ├── dd_input.ex
    ├── dd_output.ex
    └── dd_components.ex
```

---

**ARCHER SUPREME TACTICAL ASSESSMENT**: This pipeline leverages 90%+ of existing Prismatic infrastructure - `BeneficialOwnership`, `Sanctions`, `TaxAuthority`, and all Czech registry adapters are already production-ready. Primary new development is the orchestration layer and PDF template. Estimated implementation: 1-2 weeks.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
