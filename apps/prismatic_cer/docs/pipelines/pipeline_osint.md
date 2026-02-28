# OSINT Deep Dossier Pipeline

**Version**: 1.0.0
**Classification**: ARCHER SUPREME Product Pipeline Definition
**Date**: 2025-12-08
**Product**: Deep Dossier - Professional OSINT Investigation Report

---

## Executive Summary

The OSINT Deep Dossier pipeline provides comprehensive intelligence gathering and risk assessment for individuals and entities, generating professional-grade investigation reports with scoring and evidence.

**Input Types**: Person, Email, Domain, Phone Number, Company ICO
**Output**: Professional PDF Dossier (50-100 pages) with Risk Score (0-100)
**Target Market**: Private investigators, law firms, corporate security, journalism
**Pricing**: 2,500-15,000 CZK per dossier (tiered by depth)

---

## Pipeline Architecture

```
                                    OSINT DEEP DOSSIER PIPELINE
    ================================================================================

    INPUT LAYER                     ENRICHMENT LAYER                    OUTPUT LAYER
    -----------                     ----------------                    ------------

    +-------------+                 +------------------+                +--------------+
    | Subject ID  |-------+         | OSINT Adapters   |                |  Risk Score  |
    | - Person    |       |         | (16+ sources)    |                |   (0-100)    |
    | - Email     |       |         +------------------+                +--------------+
    | - Domain    |       |                  |                                 |
    | - Phone     |       v                  v                                 v
    | - ICO       |  +---------+    +------------------+    +---------+  +-----------+
    +-------------+  | Intake  |--->| Data Collection  |--->| Fusion  |->| Analysis  |
                     | Validator|   | Orchestrator     |    | Engine  |  | Engine    |
                     +---------+    +------------------+    +---------+  +-----------+
                          |                  |                   |            |
                          v                  v                   v            v
                     +---------+    +------------------+    +---------+  +-----------+
                     | Subject |    | Czech Registries |    | Entity  |  | LLM Risk  |
                     | Profile |    | - ARES           |    | Linking |  | Analysis  |
                     |   DB    |    | - ISIR           |    | Graph   |  | (GPT-4)   |
                     +---------+    | - OR/Justice     |    +---------+  +-----------+
                                    | - Court Cases    |         |            |
                                    | - Executors      |         v            v
                                    +------------------+    +---------+  +-----------+
                                             |              | Cross-  |  | Evidence  |
                                             v              | Ref DB  |  | Compiler  |
                                    +------------------+    +---------+  +-----------+
                                    | International    |                      |
                                    | - HIBP Breaches  |                      v
                                    | - Social Media   |              +-------------+
                                    | - Dark Web Intel |              | PDF Report  |
                                    | - Sanctions      |              | Generator   |
                                    +------------------+              +-------------+
                                                                            |
                                                                            v
                                                                      +-----------+
                                                                      | DOSSIER   |
                                                                      | OUTPUT    |
                                                                      +-----------+
```

---

## Input Requirements

### 1. Person Subject

```elixir
%{
  subject_type: :person,
  # Primary identifiers (at least one required)
  name: "Jan Novak",                        # Required
  birth_date: ~D[1985-03-15],               # Optional, improves matching
  email: "jan.novak@example.com",           # Optional, enables OSINT depth
  phone: "+420 123 456 789",                # Optional

  # Context enrichment
  employer_ico: "12345678",                 # Optional
  known_addresses: ["Praha 1, ..."],        # Optional
  known_aliases: ["Johnny N."],             # Optional

  # Scope configuration
  depth: :comprehensive,                    # :basic | :standard | :comprehensive
  include_osint: true,                      # Digital footprint
  include_social: true,                     # Social media
  include_financial: true,                  # Financial indicators
  include_criminal: true,                   # Criminal records
  include_dark_web: true                    # Dark web exposure
}
```

### 2. Email Subject

```elixir
%{
  subject_type: :email,
  email: "target@domain.com",               # Required

  # Optional context
  associated_name: "Jan Novak",             # If known
  organization: "Company s.r.o.",           # If known

  depth: :comprehensive
}
```

### 3. Domain Subject

```elixir
%{
  subject_type: :domain,
  domain: "target-company.cz",              # Required

  # Scope
  include_whois: true,
  include_dns: true,
  include_certificates: true,
  include_subdomains: true,
  include_employees: true,                  # Discover employee emails
  max_depth: 3                              # Subdomain enumeration depth
}
```

---

## Processing Steps

### Phase 1: Intake Validation (< 1 second)

```elixir
defmodule Pipeline.OSINT.IntakeValidator do
  def validate(input) do
    with :ok <- validate_subject_type(input),
         :ok <- validate_required_fields(input),
         :ok <- validate_identifiers(input),
         {:ok, normalized} <- normalize_input(input) do
      {:ok, normalized}
    end
  end

  defp validate_identifiers(%{subject_type: :person} = input) do
    if input[:name] || input[:email] || input[:phone] do
      :ok
    else
      {:error, :no_primary_identifier}
    end
  end
end
```

### Phase 2: Data Collection Orchestrator (5-30 seconds)

**Parallel OSINT Source Queries:**

| Source | Module | Timeout | Data Type |
|--------|--------|---------|-----------|
| **ARES** | `PrismaticOsintSources.Adapters.Czech.Ares` | 10s | Company registration |
| **ISIR** | `PrismaticOsintSources.Adapters.Czech.ISIR` | 15s | Insolvency records |
| **Commercial Register** | `PrismaticOsintSources.Adapters.Czech.CommercialRegister` | 30s | Beneficial owners |
| **Justice.cz** | `PrismaticOsintSources.Adapters.Czech.Justice` | 30s | Ownership structure |
| **Court Cases** | `PrismaticOsintSources.Adapters.Czech.CourtCases` | 15s | Civil/criminal cases |
| **Executors** | `PrismaticOsintSources.Adapters.Czech.Executors` | 15s | Execution proceedings |
| **HIBP** | `PrismaticCer.OSINT.DigitalProfile` | 30s | Breach exposure |
| **Sanctions** | `PrismaticCer.Sanctions` | 30s | EU/OFAC/UN lists |
| **Tax Authority** | `PrismaticCer.TaxAuthority` | 15s | VAT/unreliable payer |
| **Social Mining** | `Prismatic.Agents.Osint.*` | 45s | Social profiles |
| **Dark Web Intel** | `PrismaticCer.OSINT.TechnicalSecurity` | 40s | Compromise signals |
| **Email Intel** | `Prismatic.Agents.Osint.EmailIntelligence` | 30s | Email footprint |

```elixir
defmodule Pipeline.OSINT.DataCollector do
  def collect(subject, depth) do
    sources = sources_for_depth(depth)

    results =
      sources
      |> Task.async_stream(
        fn source -> {source, query_source(source, subject)} end,
        max_concurrency: 12,
        timeout: 60_000
      )
      |> Enum.map(&handle_result/1)
      |> Map.new()

    {:ok, results}
  end

  defp sources_for_depth(:basic), do: [:ares, :isir, :court_cases]
  defp sources_for_depth(:standard), do: sources_for_depth(:basic) ++ [:executors, :sanctions, :hibp]
  defp sources_for_depth(:comprehensive), do: @all_sources
end
```

### Phase 3: Entity Linking & Fusion (2-5 seconds)

```elixir
defmodule Pipeline.OSINT.FusionEngine do
  @moduledoc """
  Merges data from multiple sources with conflict resolution.
  Uses KuzuDB graph for relationship mapping.
  """

  def fuse(collected_data, subject) do
    # Build entity graph
    {:ok, graph} = build_entity_graph(collected_data)

    # Resolve identity conflicts
    resolved_entities = resolve_identities(graph)

    # Link related entities
    linked_graph = link_entities(resolved_entities)

    # Extract relationship network
    network = extract_network(linked_graph, subject)

    {:ok, %{
      primary_entity: resolved_entities.primary,
      related_entities: resolved_entities.related,
      relationship_network: network,
      data_sources: collected_data
    }}
  end
end
```

### Phase 4: Risk Analysis Engine (3-10 seconds)

```elixir
defmodule Pipeline.OSINT.RiskAnalyzer do
  @moduledoc """
  Calculates epistemic risk score (0-100) with interpretable reasoning.
  Uses LLM for advanced pattern recognition.
  """

  @risk_categories [
    :legal_exposure,       # Court cases, insolvency, executions
    :financial_risk,       # Debt, unreliable payer, poor credit
    :digital_exposure,     # Breaches, dark web, credential dumps
    :reputational_risk,    # Negative media, social red flags
    :compliance_risk,      # Sanctions, PEP, regulatory issues
    :security_risk         # Technical vulnerabilities, account compromise
  ]

  def analyze(fused_data) do
    # Calculate category scores
    category_scores =
      @risk_categories
      |> Enum.map(fn cat -> {cat, calculate_category_score(cat, fused_data)} end)
      |> Map.new()

    # LLM-enhanced analysis for pattern detection
    {:ok, llm_analysis} = analyze_with_llm(fused_data)

    # Combine into final score
    base_score = weighted_average(category_scores)
    adjusted_score = apply_llm_adjustments(base_score, llm_analysis)

    # Build reasoning chain
    reasoning = build_reasoning_chain(category_scores, llm_analysis)

    {:ok, %{
      overall_score: adjusted_score,
      risk_level: score_to_level(adjusted_score),
      category_breakdown: category_scores,
      llm_insights: llm_analysis.insights,
      reasoning_chain: reasoning,
      confidence: calculate_confidence(fused_data)
    }}
  end

  defp score_to_level(score) when score < 20, do: :minimal
  defp score_to_level(score) when score < 40, do: :low
  defp score_to_level(score) when score < 60, do: :medium
  defp score_to_level(score) when score < 80, do: :high
  defp score_to_level(_), do: :critical
end
```

### Phase 5: Evidence Compilation (1-3 seconds)

```elixir
defmodule Pipeline.OSINT.EvidenceCompiler do
  def compile(fused_data, risk_analysis) do
    evidence_nodes =
      fused_data.data_sources
      |> Enum.flat_map(&extract_evidence_nodes/1)
      |> Enum.map(&enrich_with_confidence/1)
      |> Enum.sort_by(& &1.relevance_score, :desc)

    {:ok, %{
      evidence_nodes: evidence_nodes,
      source_summary: summarize_sources(fused_data),
      citation_links: build_citations(evidence_nodes),
      screenshot_requests: identify_screenshots_needed(evidence_nodes)
    }}
  end
end
```

### Phase 6: PDF Report Generation (5-15 seconds)

```elixir
defmodule Pipeline.OSINT.ReportGenerator do
  @moduledoc """
  Generates professional PDF dossier using ChromicPDF.
  """

  def generate(subject, fused_data, risk_analysis, evidence) do
    # Select template based on subject type
    template = select_template(subject.subject_type)

    # Render HTML with all sections
    html = render_dossier_html(%{
      subject: subject,
      executive_summary: build_executive_summary(risk_analysis),
      risk_dashboard: build_risk_dashboard(risk_analysis),
      subject_profile: build_profile_section(fused_data),
      legal_findings: build_legal_section(fused_data),
      financial_findings: build_financial_section(fused_data),
      digital_footprint: build_digital_section(fused_data),
      relationship_network: build_network_section(fused_data),
      evidence_appendix: build_evidence_appendix(evidence),
      methodology: build_methodology_section(),
      disclaimer: build_disclaimer()
    })

    # Generate PDF
    {:ok, pdf_binary} = ChromicPDF.print_to_pdf({:html, html}, @pdf_options)

    # Save and return path
    {:ok, save_report(pdf_binary, subject)}
  end
end
```

---

## Risk Scoring Algorithm

### Category Weights

| Category | Weight | Description |
|----------|--------|-------------|
| **Legal Exposure** | 25% | Court cases, insolvency, executions |
| **Financial Risk** | 20% | Debt indicators, unreliable payer |
| **Digital Exposure** | 20% | Breaches, dark web, credentials |
| **Compliance Risk** | 15% | Sanctions, PEP, regulatory |
| **Reputational Risk** | 10% | Media, social signals |
| **Security Risk** | 10% | Technical vulnerabilities |

### Scoring Formula

```elixir
def calculate_overall_score(category_scores) do
  weights = %{
    legal_exposure: 0.25,
    financial_risk: 0.20,
    digital_exposure: 0.20,
    compliance_risk: 0.15,
    reputational_risk: 0.10,
    security_risk: 0.10
  }

  base_score =
    category_scores
    |> Enum.map(fn {cat, score} -> score * Map.get(weights, cat, 0) end)
    |> Enum.sum()

  # Apply priority floors for critical conditions
  floors = calculate_priority_floors(category_scores)

  max(base_score, floors.critical, floors.high_risk)
end
```

### Priority Floors (Critical Override)

| Condition | Floor Score | Description |
|-----------|-------------|-------------|
| Active criminal case | 85 | Cannot be diluted |
| Sanctions match (high conf) | 95 | Absolute critical |
| Active insolvency | 80 | Financial distress |
| Multiple breaches + credentials | 75 | High exposure |
| Dark web credential dump | 70 | Security critical |

---

## Output Formats

### Primary Output: PDF Dossier

**Structure (50-100 pages):**

1. **Cover Page** - Subject, date, classification, dossier ID
2. **Executive Summary** (1-2 pages) - Key findings, risk score, recommendations
3. **Risk Dashboard** (1 page) - Visual risk breakdown, score gauge
4. **Subject Profile** (3-5 pages) - Identity, affiliations, timeline
5. **Legal Findings** (5-15 pages) - Court cases, insolvency, executions
6. **Financial Analysis** (3-8 pages) - Company connections, debt indicators
7. **Digital Footprint** (5-10 pages) - Breach exposure, social presence
8. **Relationship Network** (3-5 pages) - Entity graph, connections
9. **Evidence Appendix** (10-30 pages) - Source documents, screenshots
10. **Methodology** (2 pages) - Data sources, confidence levels
11. **Legal Disclaimer** (1 page)

### Secondary Outputs

```elixir
# JSON export for API consumers
%{
  dossier_id: "DOS-20251208-123456",
  subject: %{...},
  risk_score: 67,
  risk_level: :high,
  category_scores: %{...},
  key_findings: [...],
  pdf_path: "/reports/dossier_DOS-xxx.pdf",
  generated_at: ~U[2025-12-08 10:00:00Z]
}
```

---

## Compliance Considerations

### Data Protection (GDPR)

- **Purpose limitation**: Investigation/due diligence only
- **Data minimization**: Collect only relevant data
- **Retention**: 90-day default, configurable
- **Subject access**: Export capability for DSAR
- **Audit trail**: Full logging of data access

### Legal Basis

- **Legitimate interest**: Due diligence investigations
- **Consent**: Where obtained from subject
- **Legal obligation**: Compliance requirements

### Ethical Guidelines

- **No harassment**: Dossiers for legitimate purposes only
- **Accuracy**: Sources verified where possible
- **Context**: Findings presented with context
- **Proportionality**: Depth appropriate to purpose

---

## Performance Targets

| Metric | Target | Notes |
|--------|--------|-------|
| **Basic dossier** | < 30 seconds | Essential sources only |
| **Standard dossier** | < 90 seconds | Full Czech sources |
| **Comprehensive** | < 5 minutes | All sources + LLM analysis |
| **PDF generation** | < 15 seconds | Using ChromicPDF |
| **Throughput** | 100 dossiers/hour | With adequate resources |

---

## Integration Points

### Existing Prismatic Infrastructure

| Component | Usage |
|-----------|-------|
| `PrismaticCer.Screening` | Employee screening data |
| `PrismaticCer.Vetting` | Company vetting data |
| `PrismaticCer.Sanctions` | Sanctions screening |
| `PrismaticCer.BeneficialOwnership` | Ownership verification |
| `PrismaticCer.OSINT.DigitalProfile` | Breach/email intelligence |
| `PrismaticCer.OSINT.TechnicalSecurity` | Security signals |
| `PrismaticCer.OSINT.LegalEconomicRisk` | Legal risk analysis |
| `PrismaticCer.Reporting` | PDF generation engine |
| `PrismaticStorage` | Result persistence |
| `Prismatic.Agents.Osint.*` | 40+ OSINT agents |

### External APIs

| API | Purpose | Rate Limit |
|-----|---------|------------|
| HIBP | Breach data | 1/1.5s |
| EU Sanctions | Sanctions list | Cached 24h |
| OFAC | US sanctions | Cached 24h |
| ARES | Company data | 100/min |

---

## Elixir Module Structure

```
apps/prismatic_cer/lib/prismatic_cer/products/osint_dossier/
├── pipeline.ex              # Main pipeline orchestrator
├── intake_validator.ex      # Input validation
├── data_collector.ex        # Source orchestration
├── fusion_engine.ex         # Data merging
├── risk_analyzer.ex         # Risk scoring
├── evidence_compiler.ex     # Evidence preparation
├── report_generator.ex      # PDF generation
├── templates/
│   ├── dossier_person.html.eex
│   ├── dossier_email.html.eex
│   └── dossier_domain.html.eex
└── schemas/
    ├── dossier_input.ex
    ├── dossier_output.ex
    └── evidence_node.ex
```

---

**ARCHER SUPREME TACTICAL ASSESSMENT**: This pipeline leverages 80%+ of existing Prismatic infrastructure. Primary new development is the fusion engine and PDF template design. Estimated implementation: 2-3 weeks.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
