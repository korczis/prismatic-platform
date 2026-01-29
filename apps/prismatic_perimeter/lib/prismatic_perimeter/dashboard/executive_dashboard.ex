defmodule PrismaticPerimeter.Dashboard.ExecutiveDashboard do
  @moduledoc """
  Executive dashboard for Prismatic Perimeter.

  Provides high-level security posture visualization and insights
  for executive stakeholders.

  ## Features

  - Security rating overview (A-F grades)
  - Risk trend analysis
  - Compliance status (NIS2, ZKB)
  - Critical findings summary
  - Peer comparison metrics
  - Attack surface metrics

  ## Dashboards

  - Executive Summary
  - Risk Overview
  - Compliance Status
  - Threat Intelligence
  - Historical Trends
  """

  alias PrismaticPerimeter.Risk.UnifiedScorer
  alias PrismaticPerimeter.Compliance.Assessor
  alias PrismaticPerimeter.AttackSurface.Monitor
  alias PrismaticPerimeter.Reporting.SecurityRating

  @doc """
  Generates executive summary dashboard data.
  """
  @spec executive_summary(String.t()) :: {:ok, map()} | {:error, term()}
  def executive_summary(organization) do
    with {:ok, rating} <- SecurityRating.calculate_rating(organization),
         {:ok, risk} <- UnifiedScorer.calculate_unified_score(organization),
         {:ok, compliance} <- Assessor.assess_compliance(organization, [:nis2, :zkb_264_2025]),
         {:ok, surface} <- Monitor.get_attack_surface(organization) do

      summary = %{
        security_rating: format_rating(rating),
        risk_score: format_risk(risk),
        compliance_status: format_compliance(compliance),
        attack_surface: format_surface(surface),
        critical_findings: get_critical_findings(organization),
        trend: calculate_trend(organization),
        recommendations: generate_recommendations(rating, risk, compliance),
        last_updated: DateTime.utc_now()
      }

      {:ok, summary}
    end
  end

  @doc """
  Generates risk overview dashboard data.
  """
  @spec risk_overview(String.t()) :: {:ok, map()} | {:error, term()}
  def risk_overview(organization) do
    with {:ok, current_risk} <- UnifiedScorer.calculate_unified_score(organization),
         {:ok, historical} <- get_historical_risk(organization),
         {:ok, categories} <- get_risk_categories(organization) do

      overview = %{
        current_risk: current_risk,
        risk_trend: calculate_risk_trend(historical),
        risk_categories: categories,
        top_risks: get_top_risks(organization, 5),
        risk_distribution: calculate_distribution(categories),
        mitigation_status: get_mitigation_status(organization),
        projected_risk: project_future_risk(current_risk, historical)
      }

      {:ok, overview}
    end
  end

  @doc """
  Generates compliance dashboard data.
  """
  @spec compliance_dashboard(String.t()) :: {:ok, map()} | {:error, term()}
  def compliance_dashboard(organization) do
    frameworks = [:nis2, :zkb_264_2025]

    with {:ok, assessment} <- Assessor.assess_compliance(organization, frameworks) do
      dashboard = %{
        overall_compliance: calculate_overall_compliance(assessment),
        framework_status: format_framework_status(assessment),
        control_coverage: calculate_control_coverage(assessment),
        gaps: identify_compliance_gaps(assessment),
        remediation_timeline: generate_timeline(assessment),
        regulatory_updates: get_regulatory_updates(),
        certification_status: get_certifications(organization)
      }

      {:ok, dashboard}
    end
  end

  @doc """
  Generates threat intelligence dashboard data.
  """
  @spec threat_dashboard(String.t()) :: {:ok, map()} | {:error, term()}
  def threat_dashboard(organization) do
    with {:ok, intel} <- get_threat_intelligence(organization),
         {:ok, iocs} <- get_active_iocs(organization),
         {:ok, actors} <- get_threat_actors(organization) do

      dashboard = %{
        active_threats: count_active_threats(intel),
        threat_level: determine_threat_level(intel),
        ioc_summary: summarize_iocs(iocs),
        threat_actors: format_actors(actors),
        vulnerability_exposure: get_vulnerability_exposure(organization),
        dark_web_mentions: get_dark_web_mentions(organization),
        threat_trends: calculate_threat_trends(intel)
      }

      {:ok, dashboard}
    end
  end

  @doc """
  Generates historical trend analysis.
  """
  @spec historical_trends(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def historical_trends(organization, opts \\ []) do
    period = Keyword.get(opts, :period, :last_90_days)

    with {:ok, ratings} <- get_historical_ratings(organization, period),
         {:ok, risks} <- get_historical_risk(organization, period),
         {:ok, incidents} <- get_historical_incidents(organization, period) do

      trends = %{
        rating_trend: analyze_rating_trend(ratings),
        risk_evolution: analyze_risk_evolution(risks),
        incident_frequency: analyze_incident_frequency(incidents),
        improvement_areas: identify_improvements(ratings, risks),
        degradation_areas: identify_degradations(ratings, risks),
        predictions: generate_predictions(ratings, risks, incidents),
        benchmarks: get_industry_benchmarks(organization)
      }

      {:ok, trends}
    end
  end

  # Private helper functions

  defp format_rating(%{grade: grade, score: score, percentile: percentile}) do
    %{
      grade: grade,
      score: score,
      percentile: percentile,
      color: rating_color(grade),
      interpretation: interpret_rating(grade)
    }
  end

  defp format_risk(%{score: score, level: level, factors: factors}) do
    %{
      score: Float.round(score, 2),
      level: level,
      percentage: Float.round(score * 100, 1),
      main_contributors: Enum.take(factors, 3),
      color: risk_color(level)
    }
  end

  defp format_compliance(assessment) do
    overall = calculate_overall_compliance(assessment)

    %{
      score: overall,
      status: compliance_status(overall),
      frameworks: Enum.map(assessment, &format_framework/1),
      critical_gaps: count_critical_gaps(assessment)
    }
  end

  defp format_surface(surface) do
    %{
      total_assets: count_assets(surface),
      exposed_services: count_exposed_services(surface),
      critical_vulnerabilities: count_critical_vulns(surface),
      change_rate: calculate_change_rate(surface)
    }
  end

  defp rating_color(:A), do: :green
  defp rating_color(:B), do: :blue
  defp rating_color(:C), do: :yellow
  defp rating_color(:D), do: :orange
  defp rating_color(:F), do: :red

  defp risk_color(:critical), do: :red
  defp risk_color(:high), do: :orange
  defp risk_color(:medium), do: :yellow
  defp risk_color(:low), do: :green
  defp risk_color(:minimal), do: :blue

  defp interpret_rating(:A), do: "Excellent security posture"
  defp interpret_rating(:B), do: "Good security with minor improvements needed"
  defp interpret_rating(:C), do: "Adequate security, several areas need attention"
  defp interpret_rating(:D), do: "Significant security concerns require immediate action"
  defp interpret_rating(:F), do: "Critical security failures demand urgent remediation"

  defp compliance_status(score) when score >= 90, do: :compliant
  defp compliance_status(score) when score >= 70, do: :partial
  defp compliance_status(_), do: :non_compliant

  defp get_critical_findings(organization) do
    # Mock implementation - would fetch from database
    [
      %{
        type: :exposed_database,
        severity: :critical,
        discovered: ~D[2025-01-28],
        status: :open
      },
      %{
        type: :missing_mfa,
        severity: :high,
        discovered: ~D[2025-01-27],
        status: :mitigating
      }
    ]
  end

  defp calculate_trend(_organization) do
    # Mock implementation
    %{
      direction: :improving,
      change_percentage: 12.5,
      period: :last_30_days
    }
  end

  defp generate_recommendations(_rating, _risk, _compliance) do
    [
      %{
        priority: :critical,
        action: "Implement MFA for all administrative accounts",
        impact: :high,
        effort: :low
      },
      %{
        priority: :high,
        action: "Update TLS certificates nearing expiration",
        impact: :medium,
        effort: :low
      },
      %{
        priority: :medium,
        action: "Review and update incident response procedures",
        impact: :high,
        effort: :medium
      }
    ]
  end

  # Mock helper functions for remaining features

  defp get_historical_risk(_, _opts \\ []), do: {:ok, []}
  defp get_risk_categories(_), do: {:ok, %{}}
  defp calculate_risk_trend(_), do: %{direction: :stable, change: 0}
  defp get_top_risks(_, _), do: []
  defp calculate_distribution(_), do: %{}
  defp get_mitigation_status(_), do: %{in_progress: 3, completed: 7}
  defp project_future_risk(_, _), do: %{days_30: 0.35, days_60: 0.32, days_90: 0.30}
  defp calculate_overall_compliance(_), do: 85.5
  defp format_framework_status(_), do: []
  defp calculate_control_coverage(_), do: %{}
  defp identify_compliance_gaps(_), do: []
  defp generate_timeline(_), do: []
  defp get_regulatory_updates, do: []
  defp get_certifications(_), do: []
  defp format_framework(f), do: f
  defp count_critical_gaps(_), do: 2
  defp count_assets(_), do: 127
  defp count_exposed_services(_), do: 23
  defp count_critical_vulns(_), do: 3
  defp calculate_change_rate(_), do: 5.2
  defp get_threat_intelligence(_), do: {:ok, %{}}
  defp get_active_iocs(_), do: {:ok, []}
  defp get_threat_actors(_), do: {:ok, []}
  defp count_active_threats(_), do: 7
  defp determine_threat_level(_), do: :moderate
  defp summarize_iocs(_), do: %{}
  defp format_actors(_), do: []
  defp get_vulnerability_exposure(_), do: %{}
  defp get_dark_web_mentions(_), do: 0
  defp calculate_threat_trends(_), do: %{}
  defp get_historical_ratings(_, _), do: {:ok, []}
  defp get_historical_incidents(_, _), do: {:ok, []}
  defp analyze_rating_trend(_), do: %{}
  defp analyze_risk_evolution(_), do: %{}
  defp analyze_incident_frequency(_), do: %{}
  defp identify_improvements(_, _), do: []
  defp identify_degradations(_, _), do: []
  defp generate_predictions(_, _, _), do: %{}
  defp get_industry_benchmarks(_), do: %{}
end