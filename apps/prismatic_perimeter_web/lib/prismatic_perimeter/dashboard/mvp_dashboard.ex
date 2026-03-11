defmodule PrismaticPerimeterWeb.Dashboard.MVPDashboard do
  @moduledoc """
  Unified dashboard showing all MVP capabilities for Prismatic Perimeter.
  Provides a comprehensive view of attack surface, risks, compliance, and threats.

  Issue #1275 - Unified dashboard showing all MVP capabilities
  """

  # PrismaticPerimeter is defined in prismatic_perimeter app which compiles after this app.
  # Use @perimeter_mod + apply/3 to avoid compile-time dependency.
  @perimeter_mod PrismaticPerimeter

  @type dashboard_data :: %{
    summary: summary(),
    attack_surface: attack_surface(),
    risk_assessment: risk_assessment(),
    security_rating: security_rating(),
    threat_intelligence: threat_intelligence(),
    compliance: compliance(),
    monitoring: monitoring(),
    recent_changes: list(change()),
    recommendations: list(recommendation())
  }

  @type summary :: %{
    total_assets: non_neg_integer(),
    critical_risks: non_neg_integer(),
    security_grade: :A | :B | :C | :D | :F,
    compliance_score: float(),
    active_threats: non_neg_integer(),
    monitored_domains: non_neg_integer()
  }

  @type attack_surface :: %{
    domains: list(String.t()),
    ip_addresses: list(String.t()),
    open_ports: list(port_info()),
    certificates: list(cert_info()),
    cloud_assets: list(cloud_asset()),
    exposed_services: list(service())
  }

  @type risk_assessment :: %{
    overall_score: float(),
    risk_level: :minimal | :low | :medium | :high | :critical,
    trend: :improving | :stable | :worsening,
    top_risks: list(risk_item()),
    risk_distribution: map()
  }

  @type security_rating :: %{
    grade: :A | :B | :C | :D | :F,
    score: non_neg_integer(),
    industry_percentile: non_neg_integer(),
    category_scores: map(),
    benchmark_comparison: map()
  }

  @type threat_intelligence :: %{
    total_iocs: non_neg_integer(),
    active_threats: list(threat()),
    threat_actors: list(actor()),
    vulnerabilities: list(vulnerability()),
    data_leaks: list(leak())
  }

  @type compliance :: %{
    nis2: compliance_status(),
    zkb_264_2025: compliance_status(),
    overall_compliance: float(),
    critical_gaps: list(gap())
  }

  @type monitoring :: %{
    active_monitors: non_neg_integer(),
    domains_monitored: list(String.t()),
    last_scan: DateTime.t(),
    next_scan: DateTime.t(),
    alerts_24h: non_neg_integer()
  }

  @type change :: %{
    type: :asset_added | :asset_removed | :risk_changed | :compliance_changed,
    description: String.t(),
    timestamp: DateTime.t(),
    severity: :info | :warning | :critical
  }

  @type recommendation :: %{
    priority: :critical | :high | :medium | :low,
    category: :security | :compliance | :operational,
    title: String.t(),
    description: String.t(),
    impact: String.t(),
    effort: :minimal | :low | :medium | :high
  }

  @type port_info :: %{port: non_neg_integer(), service: String.t(), risk: atom()}
  @type cert_info :: %{subject: String.t(), issuer: String.t(), expires: DateTime.t()}
  @type cloud_asset :: %{provider: String.t(), type: String.t(), region: String.t()}
  @type service :: %{name: String.t(), version: String.t(), vulnerabilities: non_neg_integer()}
  @type risk_item :: %{title: String.t(), score: float(), category: atom()}
  @type threat :: %{type: atom(), severity: atom(), description: String.t()}
  @type actor :: %{name: String.t(), sophistication: atom(), targets: list(String.t())}
  @type vulnerability :: %{cve: String.t(), cvss: float(), exploitable: boolean()}
  @type leak :: %{source: String.t(), records: non_neg_integer(), date: Date.t()}
  @type compliance_status :: %{compliant: boolean(), score: float(), gaps: non_neg_integer()}
  @type gap :: %{requirement: String.t(), status: atom(), remediation: String.t()}

  @doc """
  Generates comprehensive dashboard data for a domain or organization.
  """
  @spec generate_dashboard(String.t(), Keyword.t()) :: {:ok, dashboard_data()} | {:error, term()}
  def generate_dashboard(domain, opts \\ []) do
    with {:ok, surface} <- fetch_attack_surface(domain, opts),
         {:ok, risk} <- fetch_risk_assessment(domain),
         {:ok, rating} <- fetch_security_rating(domain),
         {:ok, intel} <- fetch_threat_intelligence(domain),
         {:ok, compliance} <- fetch_compliance(domain),
         {:ok, monitoring} <- fetch_monitoring_status(domain),
         {:ok, changes} <- fetch_recent_changes(domain),
         {:ok, recommendations} <- generate_recommendations(domain, surface, risk, compliance) do

      dashboard = %{
        summary: build_summary(surface, risk, rating, intel, compliance, monitoring),
        attack_surface: format_attack_surface(surface),
        risk_assessment: format_risk_assessment(risk),
        security_rating: format_security_rating(rating),
        threat_intelligence: format_threat_intelligence(intel),
        compliance: format_compliance(compliance),
        monitoring: format_monitoring(monitoring),
        recent_changes: changes,
        recommendations: recommendations
      }

      {:ok, dashboard}
    end
  end

  @doc """
  Generates a real-time dashboard snapshot with live data.
  """
  @spec real_time_snapshot(String.t()) :: {:ok, map()} | {:error, term()}
  def real_time_snapshot(domain) do
    tasks = [
      Task.async(fn -> fetch_attack_surface(domain, depth: :shallow) end),
      Task.async(fn -> fetch_risk_assessment(domain) end),
      Task.async(fn -> fetch_security_rating(domain) end),
      Task.async(fn -> fetch_active_threats(domain) end),
      Task.async(fn -> fetch_monitoring_alerts(domain) end)
    ]

    results = Task.await_many(tasks, 5_000)

    case Enum.all?(results, &match?({:ok, _}, &1)) do
      true ->
        [surface, risk, rating, threats, alerts] = Enum.map(results, fn {:ok, data} -> data end)

        snapshot = %{
          timestamp: DateTime.utc_now(),
          critical_metrics: %{
            assets_at_risk: count_risky_assets(surface),
            current_grade: rating.grade,
            risk_score: risk.score,
            active_threats: length(threats),
            recent_alerts: length(alerts)
          },
          requires_attention: build_attention_items(surface, risk, threats, alerts)
        }

        {:ok, snapshot}

      false ->
        {:error, :snapshot_generation_failed}
    end
  end

  @doc """
  Exports dashboard data in various formats.
  """
  @spec export_dashboard(dashboard_data(), :json | :pdf | :csv) :: {:ok, binary()} | {:error, term()}
  def export_dashboard(dashboard, :json) do
    {:ok, Jason.encode!(dashboard, pretty: true)}
  end

  def export_dashboard(dashboard, :pdf) do
    # Generate PDF report
    html = build_dashboard_html(dashboard)
    PrismaticPerimeterWeb.Reporting.PDFGenerator.generate(html, title: "Dashboard Report")
  end

  def export_dashboard(dashboard, :csv) do
    # Generate CSV with key metrics
    csv_data = build_csv_export(dashboard)
    {:ok, csv_data}
  end

  # Private functions

  defp fetch_attack_surface(domain, opts) do
    depth = Keyword.get(opts, :depth, :standard)
    apply(@perimeter_mod, :discover, [domain, [depth: depth]])
  end

  defp fetch_risk_assessment(domain) do
    # Use regular assess_risk and add evidence chain
    case apply(@perimeter_mod, :assess_risk, [domain]) do
      {:ok, risk} ->
        # Enhance with evidence chain if not present
        enhanced_risk = Map.put_new(risk, :evidence_chain, [])
        {:ok, enhanced_risk}
      error ->
        error
    end
  end

  defp fetch_security_rating(domain) do
    apply(@perimeter_mod, :security_rating, [domain])
  end

  defp fetch_threat_intelligence(domain) do
    apply(@perimeter_mod, :threat_intelligence, [domain])
  end

  defp fetch_compliance(domain) do
    apply(@perimeter_mod, :assess_compliance, [domain, [:nis2, :zkb_264_2025]])
  end

  defp fetch_monitoring_status(_domain) do
    # Return default monitoring status for MVP
    {:ok, %{
      active_monitors: 0,
      domains_monitored: [],
      last_scan: DateTime.utc_now(),
      next_scan: DateTime.add(DateTime.utc_now(), 3600),
      alerts_24h: 0
    }}
  end

  defp fetch_recent_changes(_domain) do
    # Return empty changes for MVP
    {:ok, []}
  end

  defp fetch_active_threats(domain) do
    case apply(@perimeter_mod, :threat_intelligence, [domain]) do
      {:ok, intel} -> {:ok, intel.active_threats || []}
      error -> error
    end
  end

  defp fetch_monitoring_alerts(_domain) do
    # Return empty alerts for MVP
    {:ok, []}
  end

  defp generate_recommendations(_domain, surface, risk, compliance) do
    recommendations = []

    # Critical security recommendations
    recommendations = recommendations ++ generate_security_recommendations(surface, risk)

    # Compliance recommendations
    recommendations = recommendations ++ generate_compliance_recommendations(compliance)

    # Operational recommendations
    recommendations = recommendations ++ generate_operational_recommendations(surface)

    # Sort by priority
    sorted = Enum.sort_by(recommendations, &priority_score(&1.priority), :desc)

    {:ok, Enum.take(sorted, 10)}
  end

  defp build_summary(surface, risk, rating, intel, compliance, monitoring) do
    %{
      total_assets: count_total_assets(surface),
      critical_risks: count_critical_risks(risk),
      security_grade: rating.grade,
      compliance_score: calculate_compliance_score(compliance),
      active_threats: count_active_threats(intel),
      monitored_domains: length(monitoring[:domains_monitored] || [])
    }
  end

  defp format_attack_surface(surface) do
    %{
      domains: surface[:domains] || [],
      ip_addresses: surface[:ip_addresses] || [],
      open_ports: surface[:open_ports] || [],
      certificates: surface[:certificates] || [],
      cloud_assets: surface[:cloud_assets] || [],
      exposed_services: surface[:exposed_services] || []
    }
  end

  defp format_risk_assessment(risk) do
    %{
      overall_score: risk.score,
      risk_level: risk.level,
      trend: Map.get(risk, :trend, :stable),
      top_risks: extract_top_risks(risk),
      risk_distribution: calculate_risk_distribution(risk)
    }
  end

  defp format_security_rating(rating) do
    %{
      grade: rating.grade,
      score: rating.score,
      industry_percentile: Map.get(rating, :industry_percentile, 50),
      category_scores: Map.get(rating, :category_scores, %{}),
      benchmark_comparison: Map.get(rating, :benchmark_comparison, %{})
    }
  end

  defp format_threat_intelligence(intel) do
    %{
      total_iocs: length(intel[:iocs] || []),
      active_threats: intel[:active_threats] || [],
      threat_actors: intel[:threat_actors] || [],
      vulnerabilities: intel[:vulnerabilities] || [],
      data_leaks: intel[:data_leaks] || []
    }
  end

  defp format_compliance(compliance) do
    %{
      nis2: format_compliance_status(Map.get(compliance, :nis2)),
      zkb_264_2025: format_compliance_status(Map.get(compliance, :zkb_264_2025)),
      overall_compliance: calculate_overall_compliance(compliance),
      critical_gaps: extract_critical_gaps(compliance)
    }
  end

  defp format_compliance_status(nil), do: %{compliant: false, score: 0.0, gaps: 0}
  defp format_compliance_status(status) do
    %{
      compliant: Map.get(status, :compliant, false),
      score: Map.get(status, :score, 0.0),
      gaps: length(status[:gaps] || [])
    }
  end

  defp format_monitoring(monitoring) do
    %{
      active_monitors: Map.get(monitoring, :active_monitors, 0),
      domains_monitored: monitoring[:domains_monitored] || [],
      last_scan: monitoring[:last_scan] || DateTime.utc_now(),
      next_scan: monitoring[:next_scan] || DateTime.add(DateTime.utc_now(), 3600),
      alerts_24h: monitoring[:alerts_24h] || 0
    }
  end

  # defp format_changes(changes) when is_list(changes) do
  #   Enum.map(changes, fn change ->
  #     %{
  #       type: Map.get(change, :type, :unknown),
  #       description: Map.get(change, :description, ""),
  #       timestamp: Map.get(change, :timestamp, DateTime.utc_now()),
  #       severity: determine_change_severity(change)
  #     }
  #   end)
  # end
  # defp format_changes(_), do: []

  defp count_total_assets(surface) do
    length(surface[:domains] || []) +
    length(surface[:ip_addresses] || []) +
    length(surface[:cloud_assets] || [])
  end

  defp count_critical_risks(risk) do
    (risk[:evidence_chain] || [])
    |> Enum.filter(&(Map.get(&1, :impact) == :critical))
    |> length()
  end

  defp count_active_threats(intel) do
    length(intel[:active_threats] || [])
  end

  defp count_risky_assets(surface) do
    # Count assets with vulnerabilities or exposures
    (surface[:exposed_services] || [])
    |> Enum.filter(&(Map.get(&1, :vulnerabilities, 0) > 0))
    |> length()
  end

  defp calculate_compliance_score(compliance) do
    scores = [
      compliance[:nis2][:score] || 0,
      compliance[:zkb_264_2025][:score] || 0
    ]

    case scores do
      [_ | _] -> Enum.sum(scores) / length(scores)
      _ -> 0.0
    end
  end

  defp calculate_overall_compliance(compliance) do
    calculate_compliance_score(compliance)
  end

  defp extract_top_risks(risk) do
    (risk[:evidence_chain] || [])
    |> Enum.sort_by(&(Map.get(&1, :impact, :low)), :desc)
    |> Enum.take(5)
    |> Enum.map(fn evidence ->
      %{
        title: Map.get(evidence, :description, "Unknown risk"),
        score: Map.get(evidence, :confidence, 0.5),
        category: Map.get(evidence, :type, :unknown)
      }
    end)
  end

  defp calculate_risk_distribution(risk) do
    (risk[:evidence_chain] || [])
    |> Enum.group_by(&(Map.get(&1, :impact, :unknown)))
    |> Enum.map(fn {impact, items} -> {impact, length(items)} end)
    |> Map.new()
  end

  defp extract_critical_gaps(compliance) do
    all_gaps = (compliance[:nis2][:gaps] || []) ++ (compliance[:zkb_264_2025][:gaps] || [])

    all_gaps
    |> Enum.filter(&(&1[:priority] == :critical))
    |> Enum.take(5)
  end

  defp build_attention_items(_surface, risk, threats, alerts) do
    items = []

    # Add critical risks
    items = if risk.level in [:high, :critical] do
      items ++ [{:risk, "Critical risk level detected: #{risk.level}"}]
    else
      items
    end

    # Add active threats
    threat_count = length(threats)

    items =
      if threat_count > 0 do
        items ++ [{:threat, "#{threat_count} active threats detected"}]
      else
        items
      end

    # Add recent alerts
    alert_count = length(alerts)

    items =
      if alert_count > 10 do
        items ++ [{:alert, "High alert volume: #{alert_count} in 24h"}]
      else
        items
      end

    items
  end

  defp generate_security_recommendations(surface, risk) do
    recs = []

    # Check for exposed services
    recs = if length(surface[:exposed_services] || []) > 5 do
      recs ++ [
        %{
          priority: :high,
          category: :security,
          title: "Reduce Attack Surface",
          description: "#{length(surface[:exposed_services])} services are exposed. Consider reducing external exposure.",
          impact: "Significant risk reduction",
          effort: :medium
        }
      ]
    else
      recs
    end

    # Check for critical risks
    recs = if risk.level in [:high, :critical] do
      recs ++ [
        %{
          priority: :critical,
          category: :security,
          title: "Address Critical Risks",
          description: "Critical risk level detected. Immediate remediation required.",
          impact: "Major security improvement",
          effort: :high
        }
      ]
    else
      recs
    end

    recs
  end

  defp generate_compliance_recommendations(compliance) do
    recs = []

    # NIS2 compliance
    recs = if not compliance[:nis2][:compliant] do
      recs ++ [
        %{
          priority: :high,
          category: :compliance,
          title: "NIS2 Compliance Gap",
          description: "Organization is not NIS2 compliant. #{compliance[:nis2][:gaps]} gaps identified.",
          impact: "Regulatory compliance",
          effort: :high
        }
      ]
    else
      recs
    end

    # ZKB compliance
    recs = if not compliance[:zkb_264_2025][:compliant] do
      recs ++ [
        %{
          priority: :high,
          category: :compliance,
          title: "ZKB 264/2025 Compliance Gap",
          description: "Czech cybersecurity act compliance gaps. #{compliance[:zkb_264_2025][:gaps]} requirements not met.",
          impact: "Legal compliance",
          effort: :high
        }
      ]
    else
      recs
    end

    recs
  end

  defp generate_operational_recommendations(surface) do
    recs = []

    # Certificate expiry
    expiring_certs = (surface[:certificates] || [])
      |> Enum.filter(fn cert ->
        DateTime.diff(cert.expires, DateTime.utc_now(), :day) < 30
      end)

    cert_count = length(expiring_certs)

    recs = if cert_count > 0 do
      recs ++ [
        %{
          priority: :medium,
          category: :operational,
          title: "Certificate Renewal Required",
          description: "#{cert_count} certificates expiring within 30 days.",
          impact: "Service availability",
          effort: :low
        }
      ]
    else
      recs
    end

    recs
  end

  # defp determine_change_severity(change) do
  #   type = Map.get(change, :type, :unknown)
  #   direction = Map.get(change, :direction, :neutral)

  #   case {type, direction} do
  #     {:asset_removed, _} -> :warning
  #     {:risk_changed, :worse} -> :critical
  #     {:compliance_changed, :worse} -> :warning
  #     _ -> :info
  #   end
  # end

  defp priority_score(:critical), do: 4
  defp priority_score(:high), do: 3
  defp priority_score(:medium), do: 2
  defp priority_score(:low), do: 1

  defp build_csv_export(dashboard) do
    headers = "Metric,Value\n"

    rows = [
      "Total Assets,#{dashboard.summary.total_assets}",
      "Critical Risks,#{dashboard.summary.critical_risks}",
      "Security Grade,#{dashboard.summary.security_grade}",
      "Compliance Score,#{dashboard.summary.compliance_score}",
      "Active Threats,#{dashboard.summary.active_threats}",
      "Monitored Domains,#{dashboard.summary.monitored_domains}",
      "Risk Score,#{dashboard.risk_assessment.overall_score}",
      "Risk Level,#{dashboard.risk_assessment.risk_level}",
      "NIS2 Compliant,#{dashboard.compliance.nis2.compliant}",
      "ZKB Compliant,#{dashboard.compliance.zkb_264_2025.compliant}"
    ]

    headers <> Enum.join(rows, "\n")
  end

  defp build_dashboard_html(dashboard) do
    """
    <!DOCTYPE html>
    <html>
    <head>
      <title>Prismatic Perimeter Dashboard</title>
      <style>
        body { font-family: Arial, sans-serif; margin: 40px; }
        h1 { color: #333; }
        .metric { margin: 10px 0; }
        .label { font-weight: bold; }
        table { border-collapse: collapse; width: 100%; margin: 20px 0; }
        th, td { border: 1px solid #ddd; padding: 8px; text-align: left; }
        th { background-color: #f2f2f2; }
      </style>
    </head>
    <body>
      <h1>Security Dashboard Report</h1>

      <h2>Summary</h2>
      <div class="metric">
        <span class="label">Security Grade:</span> #{dashboard.summary.security_grade}
      </div>
      <div class="metric">
        <span class="label">Total Assets:</span> #{dashboard.summary.total_assets}
      </div>
      <div class="metric">
        <span class="label">Critical Risks:</span> #{dashboard.summary.critical_risks}
      </div>
      <div class="metric">
        <span class="label">Compliance Score:</span> #{Float.round(dashboard.summary.compliance_score, 1)}%
      </div>

      <h2>Risk Assessment</h2>
      <div class="metric">
        <span class="label">Risk Level:</span> #{dashboard.risk_assessment.risk_level}
      </div>
      <div class="metric">
        <span class="label">Risk Score:</span> #{Float.round(dashboard.risk_assessment.overall_score, 2)}
      </div>

      <h2>Compliance Status</h2>
      <table>
        <tr>
          <th>Framework</th>
          <th>Compliant</th>
          <th>Score</th>
          <th>Gaps</th>
        </tr>
        <tr>
          <td>NIS2 Directive</td>
          <td>#{dashboard.compliance.nis2.compliant}</td>
          <td>#{Float.round(dashboard.compliance.nis2.score, 1)}%</td>
          <td>#{dashboard.compliance.nis2.gaps}</td>
        </tr>
        <tr>
          <td>ZKB 264/2025</td>
          <td>#{dashboard.compliance.zkb_264_2025.compliant}</td>
          <td>#{Float.round(dashboard.compliance.zkb_264_2025.score, 1)}%</td>
          <td>#{dashboard.compliance.zkb_264_2025.gaps}</td>
        </tr>
      </table>

      <p>Generated: #{DateTime.to_string(DateTime.utc_now())}</p>
    </body>
    </html>
    """
  end
end
