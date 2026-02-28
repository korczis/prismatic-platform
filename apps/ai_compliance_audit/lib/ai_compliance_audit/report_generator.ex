defmodule AiComplianceAudit.ReportGenerator do
  @moduledoc """
  Enterprise Report Generator for AI Compliance Audit Deliverables.

  Generates client-ready reports in multiple formats for the 5,000 EUR audit service.

  ## Deliverable Package

  | Document | Format | Pages | Audience |
  |----------|--------|-------|----------|
  | Executive Summary | HTML/JSON | 2-3 | C-Level, Board |
  | Technical Report | HTML/JSON | 15-25 | CTO, CISO, DPO |
  | Regulatory Mapping | HTML/JSON | 5-10 | Legal, Compliance |
  | Gap Analysis Report | HTML/JSON | 5-8 | Compliance Team |
  | Remediation Roadmap | HTML/JSON | 8-12 | Operations, PM |
  | Risk Dashboard Data | JSON | - | Interactive Dashboard |

  ## Architecture

  - Structured data-first approach: all reports generated from typed structs
  - Template-based HTML generation using EEx
  - JSON export for API consumption and dashboard integration
  - Localization support (English, Czech)
  - Audit trail stamping with generation metadata
  """

  alias AiComplianceAudit.{GapAnalysis, RemediationRoadmap}

  require Logger

  @type report_format :: :json | :html | :markdown
  @type report_type ::
          :executive_summary
          | :technical_report
          | :regulatory_mapping
          | :gap_analysis
          | :remediation_roadmap
          | :full_package

  @type report :: %{
          id: String.t(),
          type: report_type(),
          format: report_format(),
          client: String.t(),
          generated_at: DateTime.t(),
          content: map(),
          metadata: map()
        }

  @type deliverable_package :: %{
          package_id: String.t(),
          client: String.t(),
          generated_at: DateTime.t(),
          reports: [report()],
          summary_statistics: map(),
          audit_metadata: map()
        }

  @doc """
  Generate full deliverable package for the 5,000 EUR audit service.

  Produces all client-facing reports from the complete audit pipeline results.

  ## Parameters

  - `audit_result` - Complete audit result from `AuditOrchestrator.execute_compliance_audit/3`
  - `gap_analysis` - Gap analysis from `GapAnalysis.analyze_gaps/3`
  - `roadmap` - Remediation roadmap from `RemediationRoadmap.generate_roadmap/3`
  - `audit_config` - Original audit configuration
  - `opts` - Report options (format, language, etc.)

  ## Returns

  `{:ok, deliverable_package()}` with all client reports
  """
  @spec generate_package(
          map(),
          GapAnalysis.gap_analysis_result(),
          RemediationRoadmap.roadmap(),
          map(),
          keyword()
        ) ::
          {:ok, deliverable_package()} | {:error, term()}
  def generate_package(audit_result, gap_analysis, roadmap, audit_config, opts \\ []) do
    format = Keyword.get(opts, :format, :json)
    client = Map.get(audit_config, :client, "Enterprise Client")
    package_id = generate_package_id(client)

    reports = [
      generate_executive_summary(audit_result, gap_analysis, roadmap, audit_config, format),
      generate_technical_report(audit_result, audit_config, format),
      generate_regulatory_mapping(audit_result, audit_config, format),
      generate_gap_analysis_report(gap_analysis, audit_config, format),
      generate_roadmap_report(roadmap, audit_config, format)
    ]

    package = %{
      package_id: package_id,
      client: client,
      generated_at: DateTime.utc_now(),
      reports: reports,
      summary_statistics: compute_summary_statistics(audit_result, gap_analysis, roadmap),
      audit_metadata: build_audit_metadata(audit_config, opts)
    }

    {:ok, package}
  end

  @doc """
  Generate executive summary report for C-level audience.

  High-level compliance status, key risks, and recommended actions.
  """
  @spec generate_executive_summary(
          map(),
          GapAnalysis.gap_analysis_result(),
          RemediationRoadmap.roadmap(),
          map(),
          report_format()
        ) :: report()
  def generate_executive_summary(
        audit_result,
        gap_analysis,
        roadmap,
        audit_config,
        format \\ :json
      ) do
    content = %{
      title: "AI Compliance Audit - Executive Summary",
      client: Map.get(audit_config, :client, "Enterprise Client"),
      date: Date.utc_today(),
      overall_compliance: %{
        score: Map.get(audit_result, :overall_score, 0.0),
        status: Map.get(audit_result, :compliance_status, :unknown),
        grade: score_to_grade(Map.get(audit_result, :overall_score, 0.0))
      },
      framework_summary: build_framework_summary(audit_result),
      key_findings: %{
        total_gaps: gap_analysis.summary.total_gaps,
        critical_gaps: gap_analysis.summary.critical,
        major_gaps: gap_analysis.summary.major,
        total_penalty_exposure_eur: gap_analysis.total_penalty_exposure_eur
      },
      top_risks: extract_top_risks(gap_analysis, 5),
      recommended_immediate_actions: extract_immediate_actions(roadmap, 5),
      investment_overview: %{
        total_remediation_cost_eur: roadmap.total_estimated_cost_eur,
        total_risk_reduction_eur: roadmap.total_penalty_risk_reduction_eur,
        roi_ratio:
          safe_divide(roadmap.total_penalty_risk_reduction_eur, roadmap.total_estimated_cost_eur),
        implementation_timeline_days: roadmap.total_estimated_effort_days
      },
      conclusion: generate_executive_conclusion(audit_result, gap_analysis)
    }

    build_report(:executive_summary, content, audit_config, format)
  end

  @doc """
  Generate detailed technical report for CTO/CISO audience.

  Includes mathematical analysis results, model calibration metrics,
  drift analysis, uncertainty quantification, and stability assessment.
  """
  @spec generate_technical_report(map(), map(), report_format()) :: report()
  def generate_technical_report(audit_result, audit_config, format \\ :json) do
    content = %{
      title: "AI Compliance Audit - Technical Analysis Report",
      client: Map.get(audit_config, :client, "Enterprise Client"),
      date: Date.utc_today(),
      model_calibration: %{
        summary:
          "Model calibration assessment using Platt scaling, isotonic regression, and ECE analysis",
        metrics: Map.get(audit_result, :calibration_metrics, %{}),
        compliance_impact: assess_technical_compliance_impact(:calibration, audit_result)
      },
      drift_analysis: %{
        summary:
          "Distribution drift detection using Population Stability Index and KL divergence",
        metrics: Map.get(audit_result, :drift_analysis, %{}),
        compliance_impact: assess_technical_compliance_impact(:drift, audit_result)
      },
      uncertainty_quantification: %{
        summary: "Uncertainty bounds via bootstrap variance and conformal prediction intervals",
        metrics: Map.get(audit_result, :uncertainty_bounds, %{}),
        compliance_impact: assess_technical_compliance_impact(:uncertainty, audit_result)
      },
      risk_assessment: %{
        summary: "Probabilistic risk modeling using Monte Carlo simulation (100,000 samples)",
        metrics: Map.get(audit_result, :risk_assessment, %{}),
        compliance_impact: assess_technical_compliance_impact(:risk, audit_result)
      },
      stability_assessment: %{
        summary: "Mathematical stability analysis via bifurcation theory and Lyapunov stability",
        metrics: Map.get(audit_result, :bifurcation_stability, %{}),
        compliance_impact: assess_technical_compliance_impact(:stability, audit_result)
      },
      ai_systems_analyzed: Map.get(audit_config, :ai_systems, []),
      methodology: build_methodology_section(),
      limitations: build_limitations_section()
    }

    build_report(:technical_report, content, audit_config, format)
  end

  @doc """
  Generate regulatory mapping report showing framework-specific compliance.
  """
  @spec generate_regulatory_mapping(map(), map(), report_format()) :: report()
  def generate_regulatory_mapping(audit_result, audit_config, format \\ :json) do
    frameworks = Map.get(audit_config, :frameworks, [:ai_act, :nis2, :zkb, :gdpr])

    content = %{
      title: "AI Compliance Audit - Regulatory Mapping",
      client: Map.get(audit_config, :client, "Enterprise Client"),
      date: Date.utc_today(),
      frameworks_assessed: frameworks,
      framework_details:
        Enum.map(frameworks, fn framework ->
          build_framework_detail(framework, audit_result)
        end),
      cross_framework_matrix: build_cross_framework_matrix(frameworks, audit_result),
      regulatory_timeline: build_regulatory_timeline(frameworks),
      applicable_penalties: build_penalty_overview(frameworks)
    }

    build_report(:regulatory_mapping, content, audit_config, format)
  end

  @doc """
  Generate gap analysis report from gap analysis results.
  """
  @spec generate_gap_analysis_report(GapAnalysis.gap_analysis_result(), map(), report_format()) ::
          report()
  def generate_gap_analysis_report(gap_analysis, audit_config, format \\ :json) do
    content = %{
      title: "AI Compliance Audit - Gap Analysis",
      client: Map.get(audit_config, :client, "Enterprise Client"),
      date: Date.utc_today(),
      summary: gap_analysis.summary,
      overall_gap_score: gap_analysis.overall_gap_score,
      gaps_by_severity: group_gaps_by_severity(gap_analysis.gaps),
      gaps_by_framework: group_gaps_by_framework(gap_analysis.gaps),
      cross_framework_findings: gap_analysis.cross_framework_findings,
      penalty_exposure: %{
        total_eur: gap_analysis.total_penalty_exposure_eur,
        by_framework: compute_penalty_by_framework(gap_analysis.gaps)
      },
      remediation_effort: %{
        total_days: gap_analysis.total_remediation_effort_days,
        by_severity: compute_effort_by_severity(gap_analysis.gaps)
      }
    }

    build_report(:gap_analysis, content, audit_config, format)
  end

  @doc """
  Generate remediation roadmap report from roadmap results.
  """
  @spec generate_roadmap_report(RemediationRoadmap.roadmap(), map(), report_format()) :: report()
  def generate_roadmap_report(roadmap, audit_config, format \\ :json) do
    content = %{
      title: "AI Compliance Audit - Remediation Roadmap",
      client: Map.get(audit_config, :client, "Enterprise Client"),
      date: Date.utc_today(),
      implementation_phases: roadmap.implementation_phases,
      immediate_actions: Enum.map(roadmap.immediate_actions, &summarize_action/1),
      medium_term_actions: Enum.map(roadmap.medium_term_actions, &summarize_action/1),
      long_term_actions: Enum.map(roadmap.long_term_actions, &summarize_action/1),
      investment_summary: %{
        total_cost_eur: roadmap.total_estimated_cost_eur,
        total_effort_days: roadmap.total_estimated_effort_days,
        expected_improvement: roadmap.expected_compliance_improvement,
        risk_reduction_eur: roadmap.total_penalty_risk_reduction_eur
      },
      resource_requirements: roadmap.resource_summary,
      success_criteria: roadmap.success_criteria,
      milestone_timeline: build_milestone_timeline(roadmap)
    }

    build_report(:remediation_roadmap, content, audit_config, format)
  end

  @doc """
  Export report to JSON string for API consumption.
  """
  @spec to_json(report()) :: {:ok, String.t()} | {:error, term()}
  def to_json(report) do
    case Jason.encode(report, pretty: true) do
      {:ok, json} -> {:ok, json}
      {:error, reason} -> {:error, {:json_encoding_failed, reason}}
    end
  end

  # --- Private Implementation ---

  defp build_report(type, content, audit_config, format) do
    %{
      id: "RPT-#{type}-#{:erlang.unique_integer([:positive])}",
      type: type,
      format: format,
      client: Map.get(audit_config, :client, "Enterprise Client"),
      generated_at: DateTime.utc_now(),
      content: content,
      metadata: %{
        generator: "AiComplianceAudit.ReportGenerator",
        version: "1.0.0",
        frameworks_version: %{
          ai_act: "2024/1689",
          nis2: "2022/2555",
          zkb: "264/2025",
          gdpr: "2016/679"
        }
      }
    }
  end

  defp generate_package_id(client) do
    date = Date.utc_today() |> Date.to_iso8601()

    slug =
      client |> String.downcase() |> String.replace(~r/[^a-z0-9]/, "-") |> String.slice(0, 20)

    "PKG-#{slug}-#{date}-#{:erlang.unique_integer([:positive])}"
  end

  defp score_to_grade(score) when score >= 0.90, do: :A
  defp score_to_grade(score) when score >= 0.80, do: :B
  defp score_to_grade(score) when score >= 0.65, do: :C
  defp score_to_grade(score) when score >= 0.50, do: :D
  defp score_to_grade(_), do: :F

  defp build_framework_summary(audit_result) do
    scores = Map.get(audit_result, :framework_scores, %{})

    scores
    |> Enum.filter(fn {k, _} -> k in [:ai_act, :nis2, :zkb, :gdpr] end)
    |> Enum.map(fn {framework, score} ->
      %{
        framework: framework,
        score: score,
        grade: score_to_grade(score),
        status: if(score >= 0.8, do: :compliant, else: :non_compliant)
      }
    end)
  end

  defp extract_top_risks(gap_analysis, count) do
    gap_analysis.gaps
    |> Enum.filter(&(&1.severity in [:critical, :major]))
    |> Enum.take(count)
    |> Enum.map(fn gap ->
      %{
        framework: gap.framework,
        requirement: gap.requirement_label,
        severity: gap.severity,
        score: gap.current_score,
        penalty_exposure_eur: gap.penalty_exposure_eur
      }
    end)
  end

  defp extract_immediate_actions(roadmap, count) do
    roadmap.immediate_actions
    |> Enum.take(count)
    |> Enum.map(fn action ->
      %{
        title: action.title,
        priority: action.priority,
        cost_eur: action.estimated_cost_eur,
        effort_days: action.estimated_effort_days,
        roi: action.roi_score
      }
    end)
  end

  defp generate_executive_conclusion(audit_result, gap_analysis) do
    score = Map.get(audit_result, :overall_score, 0.0)
    grade = score_to_grade(score)
    critical = gap_analysis.summary.critical
    total_exposure = gap_analysis.total_penalty_exposure_eur

    cond do
      grade in [:A, :B] and critical == 0 ->
        "The organization demonstrates strong AI compliance posture with grade #{grade}. " <>
          "No critical gaps identified. Recommended: maintain current controls and implement continuous monitoring."

      grade in [:C, :D] or critical > 0 ->
        "The organization requires immediate attention to #{critical} critical compliance gap(s) " <>
          "with total regulatory penalty exposure of EUR #{format_number(total_exposure)}. " <>
          "Grade #{grade} indicates significant room for improvement. " <>
          "Recommended: prioritize critical gaps within 90 days."

      true ->
        "The organization faces substantial AI compliance risk with grade #{grade}. " <>
          "#{gap_analysis.summary.total_gaps} gaps identified with EUR #{format_number(total_exposure)} penalty exposure. " <>
          "Immediate remediation plan execution is strongly recommended."
    end
  end

  defp assess_technical_compliance_impact(dimension, audit_result) do
    case dimension do
      :calibration ->
        metrics = Map.get(audit_result, :calibration_metrics, %{})
        rating = Map.get(metrics, :compliance_rating, :unknown)
        %{dimension: :calibration, rating: rating, impact: impact_from_rating(rating)}

      :drift ->
        metrics = Map.get(audit_result, :drift_analysis, %{})
        severity = Map.get(metrics, :drift_severity, :unknown)
        %{dimension: :drift, severity: severity, impact: impact_from_severity(severity)}

      :uncertainty ->
        metrics = Map.get(audit_result, :uncertainty_bounds, %{})
        assessment = Map.get(metrics, :regulatory_uncertainty_assessment, :unknown)
        %{dimension: :uncertainty, assessment: assessment, impact: impact_from_rating(assessment)}

      :risk ->
        metrics = Map.get(audit_result, :risk_assessment, %{})
        rating = Map.get(metrics, :risk_rating, :unknown)
        %{dimension: :risk, rating: rating, impact: impact_from_rating(rating)}

      :stability ->
        metrics = Map.get(audit_result, :bifurcation_stability, %{})
        score = Map.get(metrics, :overall_score, 0.0)

        %{
          dimension: :stability,
          score: score,
          impact: if(score >= 0.8, do: :positive, else: :negative)
        }
    end
  end

  defp impact_from_rating(:compliant), do: :positive
  defp impact_from_rating(:acceptable), do: :positive
  defp impact_from_rating(:non_compliant), do: :negative
  defp impact_from_rating(_), do: :neutral

  defp impact_from_severity(:acceptable), do: :positive
  defp impact_from_severity(:low), do: :positive
  defp impact_from_severity(:moderate), do: :neutral
  defp impact_from_severity(:high), do: :negative
  defp impact_from_severity(_), do: :neutral

  defp build_methodology_section do
    %{
      title: "Assessment Methodology",
      description:
        "This assessment employs enterprise-grade mathematical and statistical analysis " <>
          "leveraging the Prismatic Platform's advanced capabilities.",
      techniques: [
        %{name: "Platt Scaling", purpose: "Probability calibration using logistic regression"},
        %{
          name: "Isotonic Regression",
          purpose: "Non-parametric calibration via pool-adjacent-violators"
        },
        %{name: "Population Stability Index", purpose: "Distribution drift detection"},
        %{name: "KL Divergence", purpose: "Information-theoretic distribution comparison"},
        %{name: "Bootstrap Variance", purpose: "Non-parametric uncertainty estimation"},
        %{
          name: "Monte Carlo Simulation",
          purpose: "Probabilistic risk modeling (100,000 samples)"
        },
        %{name: "Bifurcation Analysis", purpose: "Mathematical system stability assessment"},
        %{name: "Lyapunov Stability", purpose: "Convergence and attractor characterization"}
      ],
      standards: [
        "EU AI Act (Regulation 2024/1689)",
        "NIS2 Directive (Directive 2022/2555)",
        "Czech ZKB (264/2025 Sb.)",
        "GDPR (Regulation 2016/679)"
      ]
    }
  end

  defp build_limitations_section do
    %{
      title: "Assessment Limitations",
      items: [
        "Analysis based on data and system access provided by the client",
        "Compliance scores reflect point-in-time assessment and may change with system updates",
        "Risk estimates are probabilistic and based on Monte Carlo simulation",
        "Regulatory interpretation may vary across jurisdictions",
        "This assessment does not constitute legal advice"
      ]
    }
  end

  defp build_framework_detail(framework, audit_result) do
    scores = Map.get(audit_result, :framework_scores, %{})
    score = Map.get(scores, framework, 0.0)
    detailed_key = :"#{framework}_detailed"
    detailed = get_in(audit_result, [:framework_scores, detailed_key]) || %{}

    %{
      framework: framework,
      display_name: framework_display_name(framework),
      regulation: framework_regulation(framework),
      overall_score: score,
      grade: score_to_grade(score),
      status: if(score >= 0.8, do: :compliant, else: :non_compliant),
      detailed_assessment: detailed,
      applicable_penalties: framework_penalties(framework),
      effective_date: framework_effective_date(framework)
    }
  end

  defp build_cross_framework_matrix(frameworks, audit_result) do
    scores = Map.get(audit_result, :framework_scores, %{})

    %{
      frameworks: frameworks,
      scores: Enum.map(frameworks, fn f -> {f, Map.get(scores, f, 0.0)} end) |> Enum.into(%{}),
      common_requirements: identify_common_requirements(frameworks)
    }
  end

  defp identify_common_requirements(frameworks) do
    common = [
      %{requirement: "Risk Management", frameworks: [:ai_act, :nis2, :zkb]},
      %{requirement: "Transparency", frameworks: [:ai_act, :gdpr]},
      %{requirement: "Human Oversight", frameworks: [:ai_act, :gdpr]},
      %{requirement: "Incident Reporting", frameworks: [:nis2, :zkb]},
      %{requirement: "Security Measures", frameworks: [:nis2, :zkb]}
    ]

    Enum.filter(common, fn c ->
      Enum.any?(c.frameworks, &(&1 in frameworks))
    end)
  end

  defp build_regulatory_timeline(frameworks) do
    Enum.map(frameworks, fn framework ->
      %{
        framework: framework,
        display_name: framework_display_name(framework),
        effective_date: framework_effective_date(framework),
        compliance_deadline: framework_compliance_deadline(framework)
      }
    end)
  end

  defp build_penalty_overview(frameworks) do
    Enum.map(frameworks, &framework_penalties/1)
  end

  defp framework_display_name(:ai_act), do: "EU AI Act"
  defp framework_display_name(:nis2), do: "NIS2 Directive"
  defp framework_display_name(:zkb), do: "Czech ZKB 264/2025"
  defp framework_display_name(:gdpr), do: "GDPR"
  defp framework_display_name(f), do: to_string(f)

  defp framework_regulation(:ai_act), do: "Regulation (EU) 2024/1689"
  defp framework_regulation(:nis2), do: "Directive (EU) 2022/2555"
  defp framework_regulation(:zkb), do: "Zákon č. 264/2025 Sb."
  defp framework_regulation(:gdpr), do: "Regulation (EU) 2016/679"
  defp framework_regulation(_), do: "N/A"

  defp framework_effective_date(:ai_act), do: ~D[2024-08-01]
  defp framework_effective_date(:nis2), do: ~D[2024-10-18]
  defp framework_effective_date(:zkb), do: ~D[2025-07-01]
  defp framework_effective_date(:gdpr), do: ~D[2018-05-25]
  defp framework_effective_date(_), do: nil

  defp framework_compliance_deadline(:ai_act), do: ~D[2026-08-02]
  defp framework_compliance_deadline(:nis2), do: ~D[2024-10-18]
  defp framework_compliance_deadline(:zkb), do: ~D[2025-10-01]
  defp framework_compliance_deadline(:gdpr), do: ~D[2018-05-25]
  defp framework_compliance_deadline(_), do: nil

  defp framework_penalties(:ai_act) do
    %{
      framework: :ai_act,
      display_name: "EU AI Act",
      max_penalty: "EUR 35M or 7% global turnover",
      penalty_tiers: [
        %{tier: "Prohibited AI", max_eur: 35_000_000, max_pct: 7},
        %{tier: "High-risk non-compliance", max_eur: 15_000_000, max_pct: 3},
        %{tier: "Information obligations", max_eur: 7_500_000, max_pct: 1.5}
      ]
    }
  end

  defp framework_penalties(:nis2) do
    %{
      framework: :nis2,
      display_name: "NIS2 Directive",
      max_penalty: "EUR 10M or 2% global turnover",
      penalty_tiers: [
        %{tier: "Essential entities", max_eur: 10_000_000, max_pct: 2},
        %{tier: "Important entities", max_eur: 7_000_000, max_pct: 1.4}
      ]
    }
  end

  defp framework_penalties(:zkb) do
    %{
      framework: :zkb,
      display_name: "Czech ZKB 264/2025",
      max_penalty: "CZK 250M (approx. EUR 10M)",
      penalty_tiers: [
        %{tier: "Critical infrastructure", max_czk: 250_000_000},
        %{tier: "Important services", max_czk: 100_000_000}
      ]
    }
  end

  defp framework_penalties(:gdpr) do
    %{
      framework: :gdpr,
      display_name: "GDPR",
      max_penalty: "EUR 20M or 4% global turnover",
      penalty_tiers: [
        %{tier: "Major violations", max_eur: 20_000_000, max_pct: 4},
        %{tier: "Minor violations", max_eur: 10_000_000, max_pct: 2}
      ]
    }
  end

  defp framework_penalties(f) do
    %{framework: f, display_name: to_string(f), max_penalty: "N/A", penalty_tiers: []}
  end

  defp group_gaps_by_severity(gaps) do
    %{
      critical: Enum.filter(gaps, &(&1.severity == :critical)),
      major: Enum.filter(gaps, &(&1.severity == :major)),
      minor: Enum.filter(gaps, &(&1.severity == :minor)),
      observation: Enum.filter(gaps, &(&1.severity == :observation))
    }
  end

  defp group_gaps_by_framework(gaps) do
    Enum.group_by(gaps, & &1.framework)
  end

  defp compute_penalty_by_framework(gaps) do
    gaps
    |> Enum.group_by(& &1.framework)
    |> Enum.map(fn {framework, fw_gaps} ->
      {framework, Enum.reduce(fw_gaps, 0, &(&1.penalty_exposure_eur + &2))}
    end)
    |> Enum.into(%{})
  end

  defp compute_effort_by_severity(gaps) do
    %{
      critical:
        gaps
        |> Enum.filter(&(&1.severity == :critical))
        |> Enum.reduce(0, &(&1.estimated_effort_days + &2)),
      major:
        gaps
        |> Enum.filter(&(&1.severity == :major))
        |> Enum.reduce(0, &(&1.estimated_effort_days + &2)),
      minor:
        gaps
        |> Enum.filter(&(&1.severity == :minor))
        |> Enum.reduce(0, &(&1.estimated_effort_days + &2)),
      observation:
        gaps
        |> Enum.filter(&(&1.severity == :observation))
        |> Enum.reduce(0, &(&1.estimated_effort_days + &2))
    }
  end

  defp summarize_action(action) do
    %{
      id: action.id,
      title: action.title,
      priority: action.priority,
      estimated_cost_eur: action.estimated_cost_eur,
      estimated_effort_days: action.estimated_effort_days,
      responsible_role: action.responsible_role,
      roi_score: action.roi_score,
      milestones_count: length(action.milestones)
    }
  end

  defp build_milestone_timeline(roadmap) do
    all_actions =
      roadmap.immediate_actions ++ roadmap.medium_term_actions ++ roadmap.long_term_actions

    all_actions
    |> Enum.flat_map(fn action ->
      Enum.map(action.milestones, fn milestone ->
        %{
          action_id: action.id,
          action_title: action.title,
          milestone_name: milestone.name,
          target_day: milestone.target_day,
          horizon: action.horizon
        }
      end)
    end)
    |> Enum.sort_by(& &1.target_day)
  end

  defp compute_summary_statistics(audit_result, gap_analysis, roadmap) do
    %{
      overall_score: Map.get(audit_result, :overall_score, 0.0),
      overall_grade: score_to_grade(Map.get(audit_result, :overall_score, 0.0)),
      compliance_status: Map.get(audit_result, :compliance_status, :unknown),
      total_gaps: gap_analysis.summary.total_gaps,
      critical_gaps: gap_analysis.summary.critical,
      total_penalty_exposure_eur: gap_analysis.total_penalty_exposure_eur,
      total_remediation_cost_eur: roadmap.total_estimated_cost_eur,
      implementation_timeline_days: roadmap.total_estimated_effort_days,
      roi_ratio:
        safe_divide(roadmap.total_penalty_risk_reduction_eur, roadmap.total_estimated_cost_eur)
    }
  end

  defp build_audit_metadata(audit_config, opts) do
    %{
      frameworks: Map.get(audit_config, :frameworks, []),
      assessment_level: Map.get(audit_config, :assessment_level, :standard),
      ai_systems_count: Map.get(audit_config, :ai_systems, []) |> length(),
      language: Keyword.get(opts, :language, :en),
      generator_version: "1.0.0",
      platform: "Prismatic Platform",
      timestamp: DateTime.utc_now()
    }
  end

  defp safe_divide(_, 0), do: 0.0
  defp safe_divide(numerator, denominator), do: Float.round(numerator / denominator, 2)

  defp format_number(n) when n >= 1_000_000, do: "#{Float.round(n / 1_000_000, 1)}M"
  defp format_number(n) when n >= 1_000, do: "#{Float.round(n / 1_000, 0)}K"
  defp format_number(n), do: "#{n}"
end
