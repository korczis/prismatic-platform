# CER-lite HR Screening Pipeline

**Version**: 1.0.0
**Classification**: ARCHER SUPREME Product Pipeline Definition
**Date**: 2025-12-08
**Product**: CER-lite - Automated HR Background Screening

---

## Executive Summary

The CER-lite HR Screening pipeline provides automated background checks for HR departments and recruitment agencies. Delivers fast, compliant screening reports with risk assessment and hiring recommendations, designed for high-volume processing.

**Input Types**: Candidate Name, Birth Date, Email, Employer ICO
**Output**: Screening Report (5-15 pages) with Risk Level + Hiring Recommendation
**Target Market**: HR departments, recruitment agencies, staffing firms
**Pricing**: 250-1,500 CZK per screening (tiered by depth)

---

## Pipeline Architecture

```
                              CER-LITE HR SCREENING PIPELINE
    ================================================================================

    INPUT LAYER                     VERIFICATION LAYER                  OUTPUT LAYER
    -----------                     ------------------                  ------------

    +-------------+                 +------------------+                +--------------+
    | Candidate   |-------+         | Background       |                | Risk Level   |
    | - Name      |       |         | Verification     |                | (5 levels)   |
    | - Birth     |       |         +------------------+                +--------------+
    | - Email     |       |                  |                                 |
    | - Position  |       v                  v                                 v
    | - Access    |  +---------+    +------------------+    +---------+  +-----------+
    +-------------+  | Input   |--->| Registry Checks  |--->| Digital |->| Risk      |
                     | Validate|    | (Criminal/Civil) |    | Profile |  | Assess    |
                     +---------+    +------------------+    | Check   |  +-----------+
                          |                  |              +---------+       |
                          v                  v                   |            v
                     +---------+    +------------------+         v       +-----------+
                     | Employer|    | ISIR Check       |    +---------+  | Hiring    |
                     | Context |    | (Insolvency)     |    | OSINT   |  | Recommend |
                     | Lookup  |    +------------------+    | Screen  |  +-----------+
                     +---------+             |              +---------+       |
                          |                  v                   |            v
                          v         +------------------+         v       +-----------+
                     +---------+    | Executors Check  |    +---------+  | Report    |
                     | Position|    | (Debt/Enforce)   |    | Breach  |  | Generator |
                     | Risk    |    +------------------+    | Check   |  +-----------+
                     | Profile |             |              +---------+       |
                     +---------+             v                   |            v
                                    +------------------+         v       +-----------+
                                    | Education/Empl   |    +---------+  | SCREENING |
                                    | Verification     |    | Social  |  | REPORT    |
                                    +------------------+    | Screen  |  +-----------+
                                             |              +---------+
                                             v
                                    +------------------+
                                    | Sanctions/PEP    |
                                    | Check            |
                                    +------------------+
```

---

## Input Requirements

### Standard Employee Screening

```elixir
%{
  # Candidate Information (Required)
  name: "Jan Novak",                         # Full name as on ID
  birth_date: ~D[1985-03-15],               # Date of birth

  # Optional but Recommended
  email: "jan.novak@email.com",              # For OSINT screening
  phone: "+420 123 456 789",                # Optional
  address: "Praha 1, Vaclavske namesti 1",  # Optional

  # Employment Context
  employer_ico: "12345678",                  # Hiring company ICO
  position: "IT Administrator",              # Job title
  department: "IT",                          # Department
  access_level: :critical,                   # :standard | :elevated | :critical
  start_date: ~D[2025-01-15],               # Proposed start date

  # Screening Scope
  depth: :standard,                          # :basic | :standard | :comprehensive
  include_osint: true,                       # Digital footprint
  include_education: false,                  # Education verification
  include_employment: false,                 # Employment history
  rush: false                                # Priority processing
}
```

### Access Level Definitions

| Level | Description | Additional Checks |
|-------|-------------|-------------------|
| **standard** | General employee | Criminal, insolvency |
| **elevated** | Manager, finance | + OSINT, social, PEP |
| **critical** | IT admin, exec | + Full OSINT, sanctions, deep |

---

## Processing Steps

### Phase 1: Input Validation (< 1 second)

```elixir
defmodule Pipeline.CER.InputValidator do
  def validate(input) do
    with :ok <- validate_required_fields(input),
         :ok <- validate_name_format(input.name),
         :ok <- validate_birth_date(input.birth_date),
         {:ok, normalized} <- normalize_input(input) do
      {:ok, normalized}
    end
  end

  defp validate_required_fields(input) do
    required = [:name, :birth_date, :employer_ico, :position, :access_level]

    missing = Enum.filter(required, fn field -> is_nil(Map.get(input, field)) end)

    if Enum.empty?(missing) do
      :ok
    else
      {:error, {:missing_fields, missing}}
    end
  end

  defp validate_birth_date(birth_date) do
    age = Date.diff(Date.utc_today(), birth_date) / 365

    cond do
      age < 15 -> {:error, :too_young}
      age > 100 -> {:error, :invalid_birth_date}
      true -> :ok
    end
  end
end
```

### Phase 2: Employer Context (< 2 seconds)

```elixir
defmodule Pipeline.CER.EmployerContext do
  @moduledoc """
  Validates employer and determines screening requirements.
  """

  def load(employer_ico) do
    with {:ok, company_data} <- Ares.get_by_ico(employer_ico),
         {:ok, compliance_level} <- determine_compliance_level(company_data) do
      {:ok, %{
        company_name: company_data.name,
        ico: employer_ico,
        sector: company_data.sector,
        is_critical_infrastructure: is_critical_infrastructure?(company_data),
        compliance_level: compliance_level,
        mandatory_checks: mandatory_checks_for_level(compliance_level)
      }}
    end
  end

  defp is_critical_infrastructure?(company_data) do
    # Check against CER Law 266/2025 Sb. criteria
    critical_sectors = [:energy, :transport, :health, :finance, :digital_infrastructure,
                        :water, :public_administration, :space]

    company_data.sector in critical_sectors
  end

  defp mandatory_checks_for_level(:cer_critical) do
    [:criminal, :insolvency, :executors, :sanctions, :osint, :education, :employment]
  end

  defp mandatory_checks_for_level(:cer_standard) do
    [:criminal, :insolvency, :executors, :osint]
  end

  defp mandatory_checks_for_level(:general) do
    [:criminal, :insolvency]
  end
end
```

### Phase 3: Criminal Record Check (2-5 seconds)

```elixir
defmodule Pipeline.CER.CriminalCheck do
  @moduledoc """
  Criminal record verification using available data sources.

  Note: Direct criminal record access requires official authorization.
  This module uses available public sources (court cases, media).
  """

  def check(candidate, employer_context) do
    # Court case search by name
    court_results = search_court_cases(candidate)

    # InfoSoud check for criminal proceedings
    criminal_proceedings = search_criminal_proceedings(candidate)

    # Media search for criminal mentions
    media_mentions = search_criminal_media(candidate)

    {:ok, %{
      court_cases: court_results,
      criminal_proceedings: criminal_proceedings,
      media_mentions: media_mentions,
      has_criminal_indicators: has_criminal_indicators?(court_results, criminal_proceedings),
      severity: calculate_criminal_severity(court_results, criminal_proceedings),
      recommendation: generate_criminal_recommendation(court_results, criminal_proceedings, employer_context)
    }}
  end

  defp search_court_cases(candidate) do
    # Use existing court case adapter
    case CourtCases.search_by_name(candidate.name) do
      {:ok, cases} -> filter_relevant_cases(cases, candidate)
      {:error, _} -> []
    end
  end

  defp has_criminal_indicators?(court_results, proceedings) do
    criminal_cases = Enum.filter(court_results, & &1.type == :criminal)
    length(criminal_cases) > 0 or length(proceedings) > 0
  end
end
```

### Phase 4: Insolvency Check (2-3 seconds)

```elixir
defmodule Pipeline.CER.InsolvencyCheck do
  @moduledoc """
  ISIR (Insolvency Register) verification.
  """

  def check(candidate) do
    # Use existing ISIR adapter
    case ISIR.search_by_name(candidate.name, candidate.birth_date) do
      {:ok, results} ->
        active_insolvencies = Enum.filter(results, & &1.status == :active)
        resolved_insolvencies = Enum.filter(results, & &1.status == :resolved)

        {:ok, %{
          has_active_insolvency: length(active_insolvencies) > 0,
          active_count: length(active_insolvencies),
          resolved_count: length(resolved_insolvencies),
          insolvency_records: results,
          risk_level: calculate_insolvency_risk(results),
          details: format_insolvency_details(results)
        }}

      {:error, reason} ->
        {:ok, %{
          has_active_insolvency: false,
          check_error: reason,
          risk_level: :unknown
        }}
    end
  end

  defp calculate_insolvency_risk(records) do
    active = Enum.count(records, & &1.status == :active)
    recent_resolved = Enum.count(records, fn r ->
      r.status == :resolved and Date.diff(Date.utc_today(), r.resolved_date) < 365 * 3
    end)

    cond do
      active > 0 -> :critical
      recent_resolved > 0 -> :high
      length(records) > 0 -> :medium
      true -> :minimal
    end
  end
end
```

### Phase 5: Execution Proceedings Check (2-3 seconds)

```elixir
defmodule Pipeline.CER.ExecutionCheck do
  @moduledoc """
  Check for execution proceedings (debt enforcement).
  """

  def check(candidate) do
    case Executors.search_by_name(candidate.name, candidate.birth_date) do
      {:ok, results} ->
        active_executions = Enum.filter(results, & &1.status == :active)

        {:ok, %{
          has_active_executions: length(active_executions) > 0,
          execution_count: length(active_executions),
          total_debt_estimate: estimate_total_debt(active_executions),
          execution_records: results,
          risk_level: calculate_execution_risk(results),
          details: format_execution_details(results)
        }}

      {:error, reason} ->
        {:ok, %{
          has_active_executions: false,
          check_error: reason,
          risk_level: :unknown
        }}
    end
  end

  defp calculate_execution_risk(records) do
    active_count = Enum.count(records, & &1.status == :active)

    cond do
      active_count >= 5 -> :critical
      active_count >= 2 -> :high
      active_count == 1 -> :medium
      true -> :minimal
    end
  end
end
```

### Phase 6: Digital Profile Screening (5-15 seconds)

```elixir
defmodule Pipeline.CER.DigitalScreening do
  @moduledoc """
  OSINT-based digital footprint analysis.
  Uses existing PrismaticCer.OSINT.DigitalProfile module.
  """

  def screen(candidate, access_level) do
    # Only if email provided
    if candidate.email do
      case DigitalProfile.gather(candidate.email, depth: depth_for_access(access_level)) do
        {:ok, profile} ->
          findings = DigitalProfile.to_findings(profile)

          {:ok, %{
            email_checked: candidate.email,
            risk_score: profile.risk_score,
            risk_level: profile.risk_level,
            breach_exposure: profile.breach_exposure,
            dark_web_signals: profile.dark_web_signals,
            social_profiles: profile.social_profiles,
            findings: findings,
            recommendations: generate_osint_recommendations(profile)
          }}

        {:error, reason} ->
          {:ok, %{
            email_checked: candidate.email,
            check_error: reason,
            risk_level: :unknown
          }}
      end
    else
      {:ok, %{
        email_checked: nil,
        skipped: true,
        reason: :no_email_provided
      }}
    end
  end

  defp depth_for_access(:standard), do: :basic
  defp depth_for_access(:elevated), do: :standard
  defp depth_for_access(:critical), do: :comprehensive
end
```

### Phase 7: Sanctions & PEP Check (3-5 seconds)

```elixir
defmodule Pipeline.CER.SanctionsCheck do
  @moduledoc """
  Sanctions and PEP screening for elevated/critical positions.
  """

  def check(candidate, access_level) when access_level in [:elevated, :critical] do
    # Sanctions screening
    {:ok, sanctions_result} = Sanctions.screen_entity(
      candidate.name,
      :person,
      name: candidate.name
    )

    # PEP check would go here (requires PEP database)
    pep_result = check_pep_status(candidate)

    {:ok, %{
      sanctions_hit: sanctions_result.hit,
      sanctions_confidence: sanctions_result.confidence,
      sanctions_matches: sanctions_result.matches,
      pep_status: pep_result,
      requires_enhanced_dd: sanctions_result.hit or pep_result.is_pep,
      risk_level: calculate_sanctions_risk(sanctions_result, pep_result)
    }}
  end

  def check(_candidate, :standard) do
    {:ok, %{skipped: true, reason: :not_required_for_standard_access}}
  end

  defp check_pep_status(candidate) do
    # PEP check implementation
    # Would integrate with PEP database
    %{
      is_pep: false,
      pep_level: nil,
      pep_position: nil,
      pep_country: nil,
      check_date: Date.utc_today()
    }
  end
end
```

### Phase 8: Risk Assessment Engine (1-3 seconds)

```elixir
defmodule Pipeline.CER.RiskAssessor do
  @moduledoc """
  Combines all check results into unified risk assessment.
  Uses existing PrismaticCer.Risk.Calculator patterns.
  """

  @risk_weights %{
    criminal: 0.30,
    insolvency: 0.20,
    execution: 0.15,
    osint: 0.15,
    sanctions: 0.15,
    other: 0.05
  }

  def assess(check_results, position_context) do
    # Calculate component risk scores
    component_scores = %{
      criminal: get_criminal_score(check_results.criminal),
      insolvency: get_insolvency_score(check_results.insolvency),
      execution: get_execution_score(check_results.execution),
      osint: get_osint_score(check_results.osint),
      sanctions: get_sanctions_score(check_results.sanctions)
    }

    # Weighted base score
    base_score = calculate_weighted_score(component_scores)

    # Apply position-based adjustments
    adjusted_score = apply_position_adjustments(base_score, position_context)

    # Apply priority floors for critical findings
    final_score = apply_priority_floors(adjusted_score, check_results)

    # Determine risk level
    risk_level = score_to_risk_level(final_score)

    # Generate hiring recommendation
    recommendation = generate_recommendation(risk_level, check_results, position_context)

    {:ok, %{
      risk_score: final_score,
      risk_level: risk_level,
      component_scores: component_scores,
      recommendation: recommendation,
      red_flags: identify_red_flags(check_results),
      requires_review: needs_manual_review?(risk_level, check_results)
    }}
  end

  defp score_to_risk_level(score) when score < 0.1, do: :minimal
  defp score_to_risk_level(score) when score < 0.3, do: :low
  defp score_to_risk_level(score) when score < 0.5, do: :medium
  defp score_to_risk_level(score) when score < 0.7, do: :high
  defp score_to_risk_level(_), do: :critical

  defp generate_recommendation(risk_level, check_results, position_context) do
    cond do
      risk_level == :critical ->
        %{
          action: :do_not_hire,
          reason: "Critical risk factors identified",
          requires_approval: true
        }

      risk_level == :high and position_context.access_level == :critical ->
        %{
          action: :do_not_hire,
          reason: "High risk incompatible with critical access level",
          requires_approval: true
        }

      risk_level == :high ->
        %{
          action: :review_required,
          reason: "Elevated risk requires management approval",
          requires_approval: true
        }

      risk_level == :medium ->
        %{
          action: :proceed_with_monitoring,
          reason: "Moderate risk - enhanced monitoring recommended",
          requires_approval: false
        }

      true ->
        %{
          action: :proceed,
          reason: "Risk level acceptable",
          requires_approval: false
        }
    end
  end
end
```

### Phase 9: Report Generation (2-5 seconds)

```elixir
defmodule Pipeline.CER.ReportGenerator do
  @moduledoc """
  HR screening report generation.
  """

  def generate(candidate, check_results, risk_assessment, employer_context) do
    report_sections = %{
      header: build_header(candidate, employer_context, risk_assessment),
      executive_summary: build_executive_summary(risk_assessment),
      candidate_profile: build_candidate_profile(candidate),
      criminal_section: build_criminal_section(check_results.criminal),
      insolvency_section: build_insolvency_section(check_results.insolvency),
      execution_section: build_execution_section(check_results.execution),
      digital_section: build_digital_section(check_results.osint),
      sanctions_section: build_sanctions_section(check_results.sanctions),
      risk_summary: build_risk_summary(risk_assessment),
      recommendation: build_recommendation_section(risk_assessment.recommendation),
      methodology: build_methodology_section(),
      disclaimer: build_disclaimer()
    }

    html = render_screening_report_html(report_sections)

    {:ok, pdf_binary} = ChromicPDF.print_to_pdf({:html, html}, @pdf_options)

    {:ok, save_screening_report(pdf_binary, candidate, employer_context)}
  end

  defp build_header(candidate, employer, risk_assessment) do
    %{
      candidate_name: candidate.name,
      position: candidate.position,
      access_level: candidate.access_level,
      employer_name: employer.company_name,
      screening_date: Date.utc_today(),
      risk_level: risk_assessment.risk_level,
      recommendation: risk_assessment.recommendation.action
    }
  end
end
```

---

## Risk Scoring Algorithm

### Component Weights

| Component | Weight | Description |
|-----------|--------|-------------|
| **Criminal** | 30% | Criminal record, court cases |
| **Insolvency** | 20% | Active/resolved insolvency |
| **Execution** | 15% | Debt enforcement proceedings |
| **OSINT** | 15% | Digital footprint, breaches |
| **Sanctions/PEP** | 15% | Sanctions, political exposure |
| **Other** | 5% | Additional factors |

### Scoring Formula

```elixir
def calculate_risk_score(components) do
  weights = %{
    criminal: 0.30,
    insolvency: 0.20,
    execution: 0.15,
    osint: 0.15,
    sanctions: 0.15,
    other: 0.05
  }

  base_score =
    components
    |> Enum.map(fn {key, score} -> score * Map.get(weights, key, 0) end)
    |> Enum.sum()

  # Apply priority floors
  apply_priority_floors(base_score, components)
end
```

### Priority Floors (Non-Negotiable)

| Condition | Min Risk Score | Recommendation |
|-----------|----------------|----------------|
| Active criminal case | 0.85 | DO_NOT_HIRE |
| Sanctions match (high) | 0.90 | DO_NOT_HIRE |
| Active insolvency | 0.70 | REVIEW_REQUIRED |
| Multiple executions (>3) | 0.65 | REVIEW_REQUIRED |
| Critical breach exposure | 0.60 | REVIEW_REQUIRED |
| PEP status + critical access | 0.70 | REVIEW_REQUIRED |

### Access Level Adjustments

| Access Level | Score Modifier | Threshold Adjustment |
|--------------|----------------|----------------------|
| **standard** | 1.0x | Normal thresholds |
| **elevated** | 1.15x | Stricter thresholds |
| **critical** | 1.3x | Most stringent |

---

## Output Formats

### Primary Output: Screening Report PDF

**Structure (5-15 pages):**

1. **Cover Page** - Candidate name, position, risk badge, date
2. **Executive Summary** (1 page)
   - Risk level (color-coded badge)
   - Hiring recommendation
   - Key findings summary
3. **Candidate Profile** (1 page)
   - Personal information
   - Position details
   - Access level
4. **Background Checks** (3-8 pages)
   - Criminal record findings
   - Insolvency status
   - Execution proceedings
   - Digital footprint (if applicable)
   - Sanctions/PEP (if applicable)
5. **Risk Assessment** (1 page)
   - Risk score gauge
   - Component breakdown
   - Red flags identified
6. **Recommendation** (1 page)
   - Clear action guidance
   - Conditions (if any)
   - Monitoring recommendations
7. **Methodology & Disclaimer** (1 page)

### Secondary Outputs

```elixir
# JSON API response
%{
  screening_id: "SCR-20251208-123456",
  candidate: %{name: "Jan Novak", position: "IT Administrator"},
  risk_level: :low,
  risk_score: 0.22,
  recommendation: %{
    action: :proceed,
    requires_approval: false
  },
  red_flags: [],
  pdf_path: "/reports/screening/SCR-xxx.pdf",
  generated_at: ~U[2025-12-08 10:00:00Z],
  valid_until: ~D[2025-03-08]  # 90-day validity
}
```

### Hiring Recommendation Badges

| Badge | Color | Action |
|-------|-------|--------|
| **PROCEED** | Green | Hire without restrictions |
| **PROCEED_WITH_MONITORING** | Yellow | Hire with enhanced monitoring |
| **REVIEW_REQUIRED** | Orange | Requires management approval |
| **DO_NOT_HIRE** | Red | Do not proceed with hiring |

---

## Compliance Considerations

### Legal Framework

- **Labor Code**: Relevant background check limitations
- **GDPR**: Candidate consent, data minimization
- **CER Law 266/2025**: Critical infrastructure requirements
- **Anti-Discrimination**: Fair hiring practices

### Required Consents

```elixir
# Consent tracking
%{
  screening_id: "SCR-xxx",
  consents: [
    %{type: :background_check, obtained: true, date: ~D[2025-12-08]},
    %{type: :osint_screening, obtained: true, date: ~D[2025-12-08]},
    %{type: :data_retention, obtained: true, date: ~D[2025-12-08]}
  ],
  candidate_notification: :completed
}
```

### Data Retention

| Data Type | Retention Period | Notes |
|-----------|------------------|-------|
| Screening report | 3 years | HR record |
| Raw check data | 90 days | Then anonymized |
| Consent records | 6 years | Legal requirement |
| Audit logs | 5 years | Compliance |

### Audit Trail

```elixir
# Full audit logging
%{
  screening_id: "SCR-xxx",
  requested_by: "hr@company.cz",
  purpose: :pre_employment,
  candidate_name_hash: "sha256:...",
  checks_performed: [...],
  data_sources: [...],
  timestamp: ~U[2025-12-08 10:00:00Z],
  consent_reference: "CNS-xxx"
}
```

---

## Performance Targets

| Metric | Target | Notes |
|--------|--------|-------|
| **Basic screening** | < 15 seconds | Criminal + insolvency |
| **Standard screening** | < 30 seconds | + executions + OSINT |
| **Comprehensive** | < 60 seconds | All checks + LLM |
| **PDF generation** | < 5 seconds | Compact report |
| **Throughput** | 500 screenings/hour | Batch processing |

---

## Integration Points

### Existing Prismatic Infrastructure

| Component | Usage |
|-----------|-------|
| `PrismaticCer.Screening` | Core screening logic |
| `PrismaticCer.OSINT.DigitalProfile` | Email/breach intelligence |
| `PrismaticCer.Sanctions` | Sanctions screening |
| `PrismaticCer.Risk.Calculator` | Risk scoring patterns |
| `PrismaticCer.Reporting` | PDF generation |
| `PrismaticOsintSources.Adapters.Czech.ISIR` | Insolvency registry |
| `PrismaticOsintSources.Adapters.Czech.Executors` | Execution registry |
| `PrismaticOsintSources.Adapters.Czech.CourtCases` | Court case search |
| `PrismaticStorage` | Result persistence |

### External APIs

| API | Purpose | Rate Limit |
|-----|---------|------------|
| ISIR | Insolvency | No limit |
| Executors | Debt enforcement | 60/min |
| HIBP | Breach data | 1/1.5s |
| Court DB | Case search | 100/min |

---

## Elixir Module Structure

```
apps/prismatic_cer/lib/prismatic_cer/products/cer_lite/
├── pipeline.ex              # Main pipeline orchestrator
├── input_validator.ex       # Input validation
├── employer_context.ex      # Employer lookup
├── checks/
│   ├── criminal_check.ex    # Criminal record
│   ├── insolvency_check.ex  # ISIR check
│   ├── execution_check.ex   # Executors check
│   ├── digital_screening.ex # OSINT screening
│   ├── sanctions_check.ex   # Sanctions/PEP
│   └── education_check.ex   # Education verification
├── risk_assessor.ex         # Risk calculation
├── report_generator.ex      # PDF generation
├── templates/
│   └── screening_report.html.eex
└── schemas/
    ├── screening_input.ex
    ├── screening_output.ex
    └── check_result.ex
```

---

## Batch Processing Support

```elixir
defmodule Pipeline.CER.BatchProcessor do
  @moduledoc """
  High-volume batch screening for large HR operations.
  """

  def process_batch(candidates, employer_ico, opts \\ []) do
    concurrency = Keyword.get(opts, :concurrency, 10)
    callback = Keyword.get(opts, :callback)

    {:ok, employer_context} = EmployerContext.load(employer_ico)

    results =
      candidates
      |> Task.async_stream(
        fn candidate ->
          result = Pipeline.CER.run(candidate, employer_context)
          if callback, do: callback.(result)
          result
        end,
        max_concurrency: concurrency,
        timeout: 120_000
      )
      |> Enum.map(&extract_result/1)

    {:ok, %{
      total: length(candidates),
      completed: length(Enum.filter(results, & &1.status == :ok)),
      failed: length(Enum.filter(results, & &1.status == :error)),
      results: results
    }}
  end
end
```

---

**ARCHER SUPREME TACTICAL ASSESSMENT**: This pipeline leverages 85%+ of existing Prismatic infrastructure - `PrismaticCer.Screening`, `PrismaticCer.OSINT.DigitalProfile`, `PrismaticCer.Sanctions`, and all Czech registry adapters are already production-ready. Primary new development is the streamlined orchestration and batch processing. Estimated implementation: 1 week.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
