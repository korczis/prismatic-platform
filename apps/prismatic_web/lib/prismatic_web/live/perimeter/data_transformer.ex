defmodule PrismaticWeb.Perimeter.DataTransformer do
  @moduledoc """
  Pure-function module that transforms PrismaticPerimeter backend results
  into the exact map shapes the LiveView templates expect.

  Each function handles both `{:ok, data}` and `{:error, _}` inputs,
  returning safe defaults on error. This ensures dashboards render
  gracefully even when backend services are unavailable.

  ## Design

  - Pure functions only (no side effects, no process state)
  - {:ok, data} | {:error, _} input pattern everywhere
  - Safe defaults via default_for/1 on any error
  - Map shapes match existing LiveView template expectations exactly
  """

  @doc """
  Transforms Monitor.get_current/1 or Monitor.discover/2 results into
  attack surface summary map for EASM dashboard.
  """
  @spec transform_attack_surface({:ok, map()} | {:error, term()} | map()) :: map()
  def transform_attack_surface({:ok, surface}) when is_map(surface) do
    assets = Map.get(surface, :assets, %{})
    domains = Map.get(assets, :domains, [])
    subdomains = Map.get(assets, :subdomains, [])
    ip_addresses = Map.get(assets, :ip_addresses, [])
    certificates = Map.get(assets, :certificates, [])
    services = Map.get(assets, :services, [])
    cloud_resources = Map.get(assets, :cloud_resources, [])

    total =
      length(domains) + length(subdomains) + length(ip_addresses) +
        length(certificates) + length(services) + length(cloud_resources)

    %{
      total_assets: total,
      monitored_assets: total,
      new_assets_24h: Map.get(surface, :new_assets_24h, 0),
      changes_detected: Map.get(surface, :changes_detected, 0),
      scan_coverage: Map.get(surface, :scan_coverage, 0.0),
      last_scan: Map.get(surface, :last_scan, DateTime.utc_now())
    }
  end

  def transform_attack_surface({:error, _reason}), do: default_for(:attack_surface)
  def transform_attack_surface(_), do: default_for(:attack_surface)

  @doc """
  Transforms UnifiedScorer.assess/2 results into risk score map.
  """
  @spec transform_risk_score({:ok, map()} | {:error, term()} | map()) :: map()
  def transform_risk_score({:ok, assessment}) when is_map(assessment) do
    factors = Map.get(assessment, :factors, [])

    components =
      Enum.reduce(factors, %{}, fn factor, acc ->
        name = Map.get(factor, :name)
        score = Map.get(factor, :score, 0.0)

        if name do
          Map.put(acc, name, score)
        else
          acc
        end
      end)

    %{
      overall_score: Map.get(assessment, :score, 0.0),
      level: Map.get(assessment, :level, :unknown),
      trend: Map.get(assessment, :trend, :stable),
      change_24h: calculate_change_24h(Map.get(assessment, :trend_data, [])),
      components: components
    }
  end

  def transform_risk_score({:error, _reason}), do: default_for(:risk_score)
  def transform_risk_score(_), do: default_for(:risk_score)

  @doc """
  Transforms SecurityRating.calculate/2 results into security rating map.
  """
  @spec transform_security_rating({:ok, map()} | {:error, term()} | map()) :: map()
  def transform_security_rating({:ok, rating}) when is_map(rating) do
    %{
      grade: Map.get(rating, :grade, :C),
      score: Map.get(rating, :score, 0),
      industry_percentile: Map.get(rating, :industry_percentile),
      peer_comparison: peer_comparison_from_percentile(Map.get(rating, :industry_percentile)),
      trend: Map.get(rating, :trend, :stable),
      previous_grade: nil,
      grade_change_date: nil
    }
  end

  def transform_security_rating({:error, _reason}), do: default_for(:security_rating)
  def transform_security_rating(_), do: default_for(:security_rating)

  @doc """
  Transforms UnifiedScorer.assess/2 results into findings list.

  Extracts evidence entries and maps them to the finding structure
  expected by the EASM dashboard template.
  """
  @spec transform_findings({:ok, map()} | {:error, term()} | map()) :: list(map())
  def transform_findings({:ok, assessment}) when is_map(assessment) do
    evidence = Map.get(assessment, :evidence, [])

    evidence
    |> Enum.map(fn e ->
      %{
        id: Map.get(e, :id, "f-#{:erlang.unique_integer([:positive])}"),
        severity: Map.get(e, :severity, :info),
        title: Map.get(e, :finding, "Unknown Finding"),
        description: Map.get(e, :finding, ""),
        asset: e |> Map.get(:source, "unknown") |> to_string(),
        discovered_at: Map.get(e, :timestamp, DateTime.utc_now()),
        status: :open,
        evidence_chain: e |> Map.get(:corroborating_sources, []) |> Enum.map(&to_string/1)
      }
    end)
    |> Enum.sort_by(& &1.discovered_at, {:desc, DateTime})
  end

  def transform_findings({:error, _reason}), do: default_for(:findings)
  def transform_findings(_), do: default_for(:findings)

  @doc """
  Transforms Assessor.assess/3 results into compliance status map.
  """
  @spec transform_compliance({:ok, map()} | {:error, term()} | map()) :: map()
  def transform_compliance({:ok, assessment}) when is_map(assessment) do
    frameworks = Map.get(assessment, :frameworks, [])

    nis2 = find_framework(frameworks, :nis2)
    zkb = find_framework(frameworks, :zkb_264_2025)

    %{
      nis2: transform_framework_assessment(nis2),
      zkb_264_2025: transform_framework_assessment(zkb)
    }
  end

  def transform_compliance({:error, _reason}), do: default_for(:compliance)
  def transform_compliance(_), do: default_for(:compliance)

  @doc """
  Transforms Monitor.get_current/1 results into assets summary map.
  """
  @spec transform_assets_summary({:ok, map()} | {:error, term()} | map()) :: map()
  def transform_assets_summary({:ok, surface}) when is_map(surface) do
    assets = Map.get(surface, :assets, %{})

    %{
      domains: length(Map.get(assets, :domains, [])),
      subdomains: length(Map.get(assets, :subdomains, [])),
      ip_addresses: length(Map.get(assets, :ip_addresses, [])),
      ssl_certificates: length(Map.get(assets, :certificates, [])),
      cloud_resources: length(Map.get(assets, :cloud_resources, [])),
      exposed_services: length(Map.get(assets, :services, []))
    }
  end

  def transform_assets_summary({:error, _reason}), do: default_for(:assets_summary)
  def transform_assets_summary(_), do: default_for(:assets_summary)

  @doc """
  Transforms Aggregator.query/2 results into active threats list.
  """
  @spec transform_active_threats({:ok, map()} | {:error, term()} | map()) :: list(map())
  def transform_active_threats({:ok, result}) when is_map(result) do
    correlations = Map.get(result, :correlations, [])

    correlations
    |> Enum.map(fn c ->
      %{
        id: Map.get(c, :id, "t-#{:erlang.unique_integer([:positive])}"),
        type: Map.get(c, :type, :unknown),
        severity: Map.get(c, :severity, :info),
        description: Map.get(c, :description, "Threat correlation detected"),
        source: c |> Map.get(:source, "threat_intel") |> to_string(),
        detected_at: Map.get(c, :timestamp, DateTime.utc_now()),
        blocked: Map.get(c, :blocked, false)
      }
    end)
    |> Enum.sort_by(& &1.detected_at, {:desc, DateTime})
  end

  def transform_active_threats({:error, _reason}), do: default_for(:active_threats)
  def transform_active_threats(_), do: default_for(:active_threats)

  @doc """
  Transforms compliance assessment data into the detailed compliance format
  expected by ComplianceLive.
  """
  @spec transform_compliance_details({:ok, map()} | {:error, term()} | map()) :: map()
  def transform_compliance_details({:ok, assessment}) when is_map(assessment) do
    frameworks = Map.get(assessment, :frameworks, [])

    nis2 = find_framework(frameworks, :nis2)
    zkb = find_framework(frameworks, :zkb_264_2025)

    %{
      nis2: transform_detailed_framework(nis2, "NIS2 Directive", "EU 2022/2555"),
      zkb_264_2025: transform_detailed_framework(zkb, "ZKB 264/2025 Sb.", "Czech Cybersecurity Act")
    }
  end

  def transform_compliance_details({:error, _reason}), do: default_for(:compliance_details)
  def transform_compliance_details(_), do: default_for(:compliance_details)

  @doc """
  Transforms dashboard_metrics/1 results for the overview dashboard.
  Returns nil on error to signal that the fallback should not be used.
  """
  @spec transform_dashboard_metrics({:ok, map()} | {:error, term()}) :: map() | nil
  def transform_dashboard_metrics({:ok, metrics}) when is_map(metrics), do: metrics
  def transform_dashboard_metrics({:error, _reason}), do: nil
  def transform_dashboard_metrics(_), do: nil

  @doc """
  Transforms risk trend data from UnifiedScorer.history/2.
  """
  @spec transform_risk_trend({:ok, list()} | {:error, term()}) :: list(map())
  def transform_risk_trend({:ok, history}) when is_list(history) do
    history
    |> Enum.map(fn entry ->
      %{
        date: entry |> Map.get(:assessed_at, DateTime.utc_now()) |> DateTime.to_date(),
        score: Map.get(entry, :score, 0.0)
      }
    end)
    |> Enum.sort_by(& &1.date, Date)
  end

  def transform_risk_trend({:error, _reason}), do: default_for(:risk_trend)
  def transform_risk_trend(_), do: default_for(:risk_trend)

  @doc """
  Transforms recent discoveries from Monitor change detection.
  """
  @spec transform_recent_discoveries({:ok, map()} | {:error, term()}) :: list(map())
  def transform_recent_discoveries({:ok, surface}) when is_map(surface) do
    changes = Map.get(surface, :recent_changes, [])

    changes
    |> Enum.map(fn change ->
      %{
        id: Map.get(change, :id, "d-#{:erlang.unique_integer([:positive])}"),
        type: Map.get(change, :asset_type, :unknown),
        value: Map.get(change, :value, ""),
        discovered_at: Map.get(change, :detected_at, DateTime.utc_now()),
        risk_level: Map.get(change, :risk_level, :low)
      }
    end)
    |> Enum.sort_by(& &1.discovered_at, {:desc, DateTime})
    |> Enum.take(10)
  end

  def transform_recent_discoveries({:error, _reason}), do: default_for(:recent_discoveries)
  def transform_recent_discoveries(_), do: default_for(:recent_discoveries)

  @doc """
  Returns safe empty defaults by key atom.
  Used as fallback when backend calls fail.
  """
  @spec default_for(atom()) :: map() | list()
  def default_for(:attack_surface) do
    %{
      total_assets: 0,
      monitored_assets: 0,
      new_assets_24h: 0,
      changes_detected: 0,
      scan_coverage: 0.0,
      last_scan: DateTime.utc_now()
    }
  end

  def default_for(:risk_score) do
    %{
      overall_score: 0.0,
      level: :unknown,
      trend: :stable,
      change_24h: 0.0,
      components: %{}
    }
  end

  def default_for(:security_rating) do
    %{
      grade: :C,
      score: 0,
      industry_percentile: nil,
      peer_comparison: :unknown,
      trend: :stable,
      previous_grade: nil,
      grade_change_date: nil
    }
  end

  def default_for(:findings), do: []

  def default_for(:compliance) do
    %{
      nis2: %{
        compliant: false,
        score: 0,
        requirements_met: 0,
        requirements_total: 0,
        critical_gaps: 0,
        next_review: nil
      },
      zkb_264_2025: %{
        compliant: false,
        score: 0,
        requirements_met: 0,
        requirements_total: 0,
        critical_gaps: 0,
        next_review: nil
      }
    }
  end

  def default_for(:assets_summary) do
    %{
      domains: 0,
      subdomains: 0,
      ip_addresses: 0,
      ssl_certificates: 0,
      cloud_resources: 0,
      exposed_services: 0
    }
  end

  def default_for(:active_threats), do: []

  def default_for(:compliance_details) do
    %{
      nis2: %{
        framework_name: "NIS2 Directive",
        framework_id: "EU 2022/2555",
        compliant: false,
        score: 0,
        requirements: [],
        critical_gaps: [],
        recommendations: []
      },
      zkb_264_2025: %{
        framework_name: "ZKB 264/2025 Sb.",
        framework_id: "Czech Cybersecurity Act",
        compliant: false,
        score: 0,
        requirements: [],
        critical_gaps: [],
        recommendations: []
      }
    }
  end

  def default_for(:risk_trend), do: []

  def default_for(:recent_discoveries), do: []

  def default_for(_), do: %{}

  # ============================================================================
  # Private Helpers
  # ============================================================================

  defp calculate_change_24h([]), do: 0.0

  defp calculate_change_24h(trend_data) when is_list(trend_data) do
    case trend_data do
      [latest | rest] when rest != [] ->
        previous = List.last(rest)
        latest_score = Map.get(latest, :score, 0.0)
        previous_score = Map.get(previous, :score, 0.0)
        Float.round(latest_score - previous_score, 4)

      _ ->
        0.0
    end
  end

  defp peer_comparison_from_percentile(nil), do: :unknown

  defp peer_comparison_from_percentile(percentile) when is_number(percentile) do
    cond do
      percentile >= 75 -> :above_average
      percentile >= 50 -> :average
      percentile >= 25 -> :below_average
      true -> :poor
    end
  end

  defp find_framework(frameworks, framework_id) when is_list(frameworks) do
    Enum.find(frameworks, fn fw ->
      Map.get(fw, :framework_id) == framework_id
    end)
  end

  defp find_framework(_, _), do: nil

  defp transform_framework_assessment(nil) do
    %{compliant: false, score: 0, requirements_met: 0, requirements_total: 0, critical_gaps: 0}
  end

  defp transform_framework_assessment(fw) do
    requirements = Map.get(fw, :requirements, [])
    met = Enum.count(requirements, fn r -> Map.get(r, :status) == :compliant end)
    total = length(requirements)
    critical_gaps = length(Map.get(fw, :critical_gaps, []))

    %{
      compliant: Map.get(fw, :status) == :compliant,
      score: round(Map.get(fw, :score, 0.0) * 100),
      requirements_met: met,
      requirements_total: total,
      critical_gaps: critical_gaps
    }
  end

  defp transform_detailed_framework(nil, name, id) do
    %{
      framework_name: name,
      framework_id: id,
      compliant: false,
      score: 0,
      requirements: [],
      critical_gaps: [],
      recommendations: []
    }
  end

  defp transform_detailed_framework(fw, name, id) do
    requirements =
      fw
      |> Map.get(:requirements, [])
      |> Enum.map(fn r ->
        %{
          id: Map.get(r, :id, ""),
          name: Map.get(r, :name, ""),
          category: Map.get(r, :category, ""),
          status: Map.get(r, :status, :not_assessed),
          score: round(Map.get(r, :score, 0.0) * 100),
          controls_passed: Map.get(r, :controls_passed, 0),
          controls_total: Map.get(r, :controls_total, 0)
        }
      end)

    %{
      framework_name: name,
      framework_id: id,
      compliant: Map.get(fw, :status) == :compliant,
      score: round(Map.get(fw, :score, 0.0) * 100),
      requirements: requirements,
      critical_gaps: Map.get(fw, :critical_gaps, []),
      recommendations: Map.get(fw, :recommendations, [])
    }
  end
end
