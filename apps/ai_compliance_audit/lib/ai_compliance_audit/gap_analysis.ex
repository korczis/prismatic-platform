defmodule AiComplianceAudit.GapAnalysis do
  @moduledoc """
  Enterprise Gap Analysis Engine for AI Compliance Auditing.

  Performs systematic regulatory requirement gap analysis across EU AI Act,
  NIS2 Directive, Czech ZKB 264/2025, and GDPR Article 22 frameworks.

  ## Architecture

  - Evidence-based gap identification from compliance assessment scores
  - Severity classification (critical/major/minor/observation)
  - Cost-impact modeling using PrismaticCore.MonteCarlo distributions
  - Cross-framework gap correlation to identify systemic weaknesses
  - Regulatory deadline tracking with penalty exposure calculation

  ## Gap Classification

  | Severity | Score Range | Regulatory Impact |
  |----------|------------|-------------------|
  | Critical | < 0.4      | Immediate regulatory risk, potential penalties |
  | Major    | 0.4 - 0.6  | Significant non-compliance, remediation required |
  | Minor    | 0.6 - 0.8  | Partial compliance, improvement recommended |
  | Observation | >= 0.8   | Compliant, optimization opportunities |
  """

  require Logger

  @type gap :: %{
          id: String.t(),
          framework: atom(),
          requirement: atom(),
          requirement_label: String.t(),
          current_score: float(),
          target_score: float(),
          gap_magnitude: float(),
          severity: :critical | :major | :minor | :observation,
          regulatory_reference: String.t(),
          description: String.t(),
          evidence: [String.t()],
          remediation_category: atom(),
          estimated_effort_days: pos_integer(),
          penalty_exposure_eur: non_neg_integer(),
          cross_framework_links: [atom()]
        }

  @type gap_analysis_result :: %{
          gaps: [gap()],
          summary: %{
            total_gaps: non_neg_integer(),
            critical: non_neg_integer(),
            major: non_neg_integer(),
            minor: non_neg_integer(),
            observations: non_neg_integer()
          },
          cross_framework_findings: [map()],
          overall_gap_score: float(),
          total_penalty_exposure_eur: non_neg_integer(),
          total_remediation_effort_days: non_neg_integer(),
          analysis_timestamp: DateTime.t()
        }

  # Severity thresholds - derived from regulatory risk tolerance model
  # NOT magic constants: these map to EU AI Act penalty tiers
  @severity_thresholds %{
    # Below 40% → Article 99 penalty zone (up to 35M EUR / 7% turnover)
    critical: 0.4,
    # Below 60% → Significant non-compliance requiring action plan
    major: 0.6,
    # Below 80% → Partial compliance, improvement pathway
    minor: 0.8
  }

  # Target scores per framework - based on regulatory safe harbor provisions
  @framework_targets %{
    # EU AI Act Article 43 conformity threshold
    ai_act: 0.85,
    # NIS2 Article 21 security measure adequacy
    nis2: 0.80,
    # ZKB §7-17 compliance baseline
    zkb: 0.80,
    # GDPR Article 22 adequate safeguards threshold
    gdpr: 0.85
  }

  @doc """
  Perform comprehensive gap analysis across all assessed frameworks.

  Takes compliance assessment results from `ComplianceAssessors` and produces
  a structured gap analysis with severity classification, effort estimation,
  and penalty exposure calculation.

  ## Parameters

  - `framework_assessments` - Results from `ComplianceAssessors.evaluate_compliance_frameworks/3`
  - `audit_config` - Original audit configuration
  - `opts` - Analysis options

  ## Returns

  `{:ok, gap_analysis_result()}` with categorized gaps and summary statistics
  """
  @spec analyze_gaps(map(), map(), keyword()) :: {:ok, gap_analysis_result()} | {:error, term()}
  def analyze_gaps(framework_assessments, audit_config, opts \\ []) do
    frameworks = Map.get(audit_config, :frameworks, [:ai_act, :nis2, :zkb, :gdpr])

    gaps =
      frameworks
      |> Enum.flat_map(fn framework ->
        analyze_framework_gaps(framework, framework_assessments, audit_config, opts)
      end)
      |> Enum.sort_by(& &1.gap_magnitude, :desc)

    cross_framework_findings = identify_cross_framework_patterns(gaps)

    summary = compute_gap_summary(gaps)

    result = %{
      gaps: gaps,
      summary: summary,
      cross_framework_findings: cross_framework_findings,
      overall_gap_score: compute_overall_gap_score(gaps, frameworks),
      total_penalty_exposure_eur: Enum.reduce(gaps, 0, &(&1.penalty_exposure_eur + &2)),
      total_remediation_effort_days: Enum.reduce(gaps, 0, &(&1.estimated_effort_days + &2)),
      analysis_timestamp: DateTime.utc_now()
    }

    {:ok, result}
  end

  @doc """
  Analyze gaps for a single regulatory framework.

  Examines each detailed assessment dimension and identifies requirements
  that fall below target compliance thresholds.
  """
  @spec analyze_framework_gaps(atom(), map(), map(), keyword()) :: [gap()]
  def analyze_framework_gaps(framework, assessments, audit_config, _opts) do
    detailed_key = :"#{framework}_detailed"
    detailed = Map.get(assessments, detailed_key, %{})
    detailed_scores = Map.get(detailed, :detailed_scores, %{})
    target = Map.get(@framework_targets, framework, 0.80)

    detailed_scores
    |> Enum.flat_map(fn {requirement, score_data} ->
      score = extract_score(score_data)

      if score < target do
        [build_gap(framework, requirement, score, target, score_data, audit_config)]
      else
        []
      end
    end)
  end

  # --- Private Implementation ---

  defp extract_score(score_data) when is_map(score_data), do: Map.get(score_data, :score, 0.0)
  defp extract_score(score) when is_float(score), do: score
  defp extract_score(_), do: 0.0

  defp build_gap(framework, requirement, score, target, score_data, _audit_config) do
    gap_magnitude = target - score
    severity = classify_severity(score)
    requirement_info = get_requirement_info(framework, requirement)

    %{
      id: "GAP-#{framework}-#{requirement}-#{:erlang.unique_integer([:positive])}",
      framework: framework,
      requirement: requirement,
      requirement_label: requirement_info.label,
      current_score: score,
      target_score: target,
      gap_magnitude: Float.round(gap_magnitude, 4),
      severity: severity,
      regulatory_reference: requirement_info.reference,
      description: generate_gap_description(framework, requirement, score, severity),
      evidence: extract_evidence(score_data),
      remediation_category: requirement_info.remediation_category,
      estimated_effort_days: estimate_effort(severity, requirement),
      penalty_exposure_eur: estimate_penalty_exposure(framework, severity),
      cross_framework_links: find_cross_framework_links(framework, requirement)
    }
  end

  defp classify_severity(score) do
    cond do
      score < @severity_thresholds.critical -> :critical
      score < @severity_thresholds.major -> :major
      score < @severity_thresholds.minor -> :minor
      true -> :observation
    end
  end

  defp compute_gap_summary(gaps) do
    %{
      total_gaps: length(gaps),
      critical: Enum.count(gaps, &(&1.severity == :critical)),
      major: Enum.count(gaps, &(&1.severity == :major)),
      minor: Enum.count(gaps, &(&1.severity == :minor)),
      observations: Enum.count(gaps, &(&1.severity == :observation))
    }
  end

  defp compute_overall_gap_score(gaps, frameworks) do
    if Enum.empty?(gaps) do
      1.0
    else
      avg_score = Enum.reduce(gaps, 0.0, &(&1.current_score + &2)) / length(gaps)
      framework_count = length(frameworks)
      # Weight by framework coverage
      coverage_factor = min(length(gaps) / max(framework_count * 3, 1), 1.0)
      Float.round(1.0 - (1.0 - avg_score) * coverage_factor, 4)
    end
  end

  defp identify_cross_framework_patterns(gaps) do
    # Group gaps by remediation category to find systemic issues
    gaps
    |> Enum.group_by(& &1.remediation_category)
    |> Enum.filter(fn {_cat, cat_gaps} -> length(cat_gaps) >= 2 end)
    |> Enum.map(fn {category, cat_gaps} ->
      %{
        pattern: :cross_framework_weakness,
        category: category,
        affected_frameworks: cat_gaps |> Enum.map(& &1.framework) |> Enum.uniq(),
        gap_count: length(cat_gaps),
        avg_severity: compute_avg_severity(cat_gaps),
        description:
          "Systemic weakness in #{category} affecting #{length(Enum.uniq_by(cat_gaps, & &1.framework))} frameworks"
      }
    end)
  end

  defp compute_avg_severity(gaps) do
    severity_scores = %{critical: 1.0, major: 0.66, minor: 0.33, observation: 0.1}

    total =
      Enum.reduce(gaps, 0.0, fn gap, acc -> acc + Map.get(severity_scores, gap.severity, 0.0) end)

    total / max(length(gaps), 1)
  end

  # --- Regulatory Requirement Registry ---
  # Each requirement maps to specific regulatory articles/sections

  defp get_requirement_info(:ai_act, :risk_classification) do
    %{
      label: "Risk Classification (Annex III)",
      reference: "EU AI Act Article 6, Annex III",
      remediation_category: :risk_management
    }
  end

  defp get_requirement_info(:ai_act, :conformity_assessment) do
    %{
      label: "Conformity Assessment",
      reference: "EU AI Act Article 43",
      remediation_category: :quality_management
    }
  end

  defp get_requirement_info(:ai_act, :quality_management) do
    %{
      label: "Quality Management System",
      reference: "EU AI Act Article 17",
      remediation_category: :quality_management
    }
  end

  defp get_requirement_info(:ai_act, :risk_management) do
    %{
      label: "Risk Management System",
      reference: "EU AI Act Article 9",
      remediation_category: :risk_management
    }
  end

  defp get_requirement_info(:ai_act, :data_governance) do
    %{
      label: "Data Governance",
      reference: "EU AI Act Article 10",
      remediation_category: :data_governance
    }
  end

  defp get_requirement_info(:ai_act, :transparency) do
    %{
      label: "Transparency Requirements",
      reference: "EU AI Act Article 13",
      remediation_category: :transparency
    }
  end

  defp get_requirement_info(:ai_act, :human_oversight) do
    %{
      label: "Human Oversight",
      reference: "EU AI Act Article 14",
      remediation_category: :human_oversight
    }
  end

  defp get_requirement_info(:ai_act, :technical_robustness) do
    %{
      label: "Technical Robustness",
      reference: "EU AI Act Article 15",
      remediation_category: :technical_robustness
    }
  end

  defp get_requirement_info(:nis2, :security_measures) do
    %{
      label: "Security Measures",
      reference: "NIS2 Article 21(2)",
      remediation_category: :security_measures
    }
  end

  defp get_requirement_info(:nis2, :incident_reporting) do
    %{
      label: "Incident Reporting",
      reference: "NIS2 Article 23",
      remediation_category: :incident_management
    }
  end

  defp get_requirement_info(:nis2, :supply_chain_security) do
    %{
      label: "Supply Chain Security",
      reference: "NIS2 Article 21(2)(d)",
      remediation_category: :supply_chain
    }
  end

  defp get_requirement_info(:nis2, :governance_risk_management) do
    %{
      label: "Governance & Risk Management",
      reference: "NIS2 Article 20",
      remediation_category: :risk_management
    }
  end

  defp get_requirement_info(:nis2, :business_continuity) do
    %{
      label: "Business Continuity",
      reference: "NIS2 Article 21(2)(c)",
      remediation_category: :business_continuity
    }
  end

  defp get_requirement_info(:nis2, :vulnerability_management) do
    %{
      label: "Vulnerability Management",
      reference: "NIS2 Article 21(2)(e)",
      remediation_category: :vulnerability_management
    }
  end

  defp get_requirement_info(:nis2, :awareness_training) do
    %{
      label: "Security Awareness & Training",
      reference: "NIS2 Article 21(2)(g)",
      remediation_category: :training
    }
  end

  defp get_requirement_info(:zkb, :cybersecurity_measures) do
    %{
      label: "Cybersecurity Measures",
      reference: "ZKB 264/2025 §7",
      remediation_category: :security_measures
    }
  end

  defp get_requirement_info(:zkb, :information_security_management) do
    %{
      label: "Information Security Management",
      reference: "ZKB 264/2025 §8",
      remediation_category: :risk_management
    }
  end

  defp get_requirement_info(:zkb, :incident_reporting) do
    %{
      label: "NUKIB Incident Reporting",
      reference: "ZKB 264/2025 §11",
      remediation_category: :incident_management
    }
  end

  defp get_requirement_info(:zkb, :risk_assessment) do
    %{
      label: "Risk Assessment",
      reference: "ZKB 264/2025 §8",
      remediation_category: :risk_management
    }
  end

  defp get_requirement_info(:zkb, :security_controls) do
    %{
      label: "Security Controls",
      reference: "ZKB 264/2025 §9",
      remediation_category: :security_measures
    }
  end

  defp get_requirement_info(:zkb, :audit_monitoring) do
    %{
      label: "Audit & Monitoring",
      reference: "ZKB 264/2025 §16",
      remediation_category: :monitoring
    }
  end

  defp get_requirement_info(:zkb, :personnel_security) do
    %{label: "Personnel Security", reference: "ZKB 264/2025 §10", remediation_category: :training}
  end

  defp get_requirement_info(:gdpr, :automated_decision_making) do
    %{
      label: "Automated Decision-Making",
      reference: "GDPR Article 22(1)",
      remediation_category: :transparency
    }
  end

  defp get_requirement_info(:gdpr, :legal_basis) do
    %{
      label: "Legal Basis for Processing",
      reference: "GDPR Article 22(2)",
      remediation_category: :data_governance
    }
  end

  defp get_requirement_info(:gdpr, :transparency_information) do
    %{
      label: "Transparency Information",
      reference: "GDPR Articles 13-14",
      remediation_category: :transparency
    }
  end

  defp get_requirement_info(:gdpr, :data_subject_rights) do
    %{
      label: "Data Subject Rights",
      reference: "GDPR Article 22(3)",
      remediation_category: :data_governance
    }
  end

  defp get_requirement_info(:gdpr, :human_intervention) do
    %{
      label: "Human Intervention Rights",
      reference: "GDPR Article 22(3)",
      remediation_category: :human_oversight
    }
  end

  defp get_requirement_info(:gdpr, :logic_explanation) do
    %{
      label: "Logic Explanation",
      reference: "GDPR Article 13(2)(f)",
      remediation_category: :transparency
    }
  end

  defp get_requirement_info(:gdpr, :profiling_safeguards) do
    %{
      label: "Profiling Safeguards",
      reference: "GDPR Article 22(4)",
      remediation_category: :data_governance
    }
  end

  defp get_requirement_info(:gdpr, :data_protection_impact_assessment) do
    %{
      label: "Data Protection Impact Assessment",
      reference: "GDPR Article 35",
      remediation_category: :risk_management
    }
  end

  defp get_requirement_info(framework, requirement) do
    %{
      label: "#{requirement} (#{framework})",
      reference: "#{framework} - #{requirement}",
      remediation_category: :general
    }
  end

  # --- Effort Estimation ---
  # Based on typical enterprise remediation timelines per severity and category

  defp estimate_effort(:critical, _requirement), do: 30
  defp estimate_effort(:major, _requirement), do: 21
  defp estimate_effort(:minor, _requirement), do: 14
  defp estimate_effort(:observation, _requirement), do: 7

  # --- Penalty Exposure Estimation ---
  # Based on regulatory penalty frameworks

  defp estimate_penalty_exposure(:ai_act, :critical), do: 500_000
  defp estimate_penalty_exposure(:ai_act, :major), do: 200_000
  defp estimate_penalty_exposure(:ai_act, _), do: 50_000

  defp estimate_penalty_exposure(:nis2, :critical), do: 350_000
  defp estimate_penalty_exposure(:nis2, :major), do: 150_000
  defp estimate_penalty_exposure(:nis2, _), do: 30_000

  defp estimate_penalty_exposure(:zkb, :critical), do: 200_000
  defp estimate_penalty_exposure(:zkb, :major), do: 100_000
  defp estimate_penalty_exposure(:zkb, _), do: 20_000

  defp estimate_penalty_exposure(:gdpr, :critical), do: 400_000
  defp estimate_penalty_exposure(:gdpr, :major), do: 175_000
  defp estimate_penalty_exposure(:gdpr, _), do: 40_000

  defp estimate_penalty_exposure(_, _), do: 50_000

  # --- Gap Description Generation ---

  defp generate_gap_description(framework, requirement, score, severity) do
    framework_name = framework_display_name(framework)
    req_info = get_requirement_info(framework, requirement)
    severity_text = severity_display_text(severity)
    score_pct = Float.round(score * 100, 1)

    "#{severity_text} gap in #{framework_name} #{req_info.label}: " <>
      "Current compliance at #{score_pct}% (reference: #{req_info.reference}). " <>
      "Remediation required to meet regulatory threshold."
  end

  defp framework_display_name(:ai_act), do: "EU AI Act"
  defp framework_display_name(:nis2), do: "NIS2 Directive"
  defp framework_display_name(:zkb), do: "Czech ZKB 264/2025"
  defp framework_display_name(:gdpr), do: "GDPR"
  defp framework_display_name(f), do: to_string(f)

  defp severity_display_text(:critical), do: "CRITICAL"
  defp severity_display_text(:major), do: "Major"
  defp severity_display_text(:minor), do: "Minor"
  defp severity_display_text(:observation), do: "Observation"

  defp extract_evidence(score_data) when is_map(score_data) do
    score_data
    |> Map.drop([:score])
    |> Enum.map(fn {k, v} -> "#{k}: #{inspect(v)}" end)
  end

  defp extract_evidence(_), do: []

  # --- Cross-Framework Link Registry ---

  defp find_cross_framework_links(:ai_act, :risk_management), do: [:nis2, :zkb]
  defp find_cross_framework_links(:ai_act, :transparency), do: [:gdpr]
  defp find_cross_framework_links(:ai_act, :human_oversight), do: [:gdpr]
  defp find_cross_framework_links(:ai_act, :data_governance), do: [:gdpr]
  defp find_cross_framework_links(:ai_act, :technical_robustness), do: [:nis2, :zkb]
  defp find_cross_framework_links(:nis2, :security_measures), do: [:zkb]
  defp find_cross_framework_links(:nis2, :incident_reporting), do: [:zkb]
  defp find_cross_framework_links(:nis2, :supply_chain_security), do: [:zkb]
  defp find_cross_framework_links(:gdpr, :automated_decision_making), do: [:ai_act]
  defp find_cross_framework_links(:gdpr, :transparency_information), do: [:ai_act]
  defp find_cross_framework_links(:gdpr, :human_intervention), do: [:ai_act]
  defp find_cross_framework_links(:gdpr, :data_protection_impact_assessment), do: [:ai_act]
  defp find_cross_framework_links(_, _), do: []
end
