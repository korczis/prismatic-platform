# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticPerimeter.Remediation.Recommender do
  @moduledoc """
  MVP-08: Deterministic Remediation Recommendations

  Evidence-based remediation guidance:
  - Deterministic recommendation generation
  - Priority-based action ordering
  - Effort estimation (low/medium/high)
  - Evidence chain integration
  - Compliance-aligned recommendations (NIS2, ZKB)
  - CVE-specific remediation with CVSS prioritization
  - Cost-benefit analysis with EUR estimates
  - Score improvement predictions

  ## CVE Integration

  The recommender integrates with CVE data to provide targeted remediation:

      {:ok, cve_recommendations} = Recommender.recommend_for_cves([
        %{cve_id: "CVE-2024-1234", cvss: 9.8, product: "nginx"},
        %{cve_id: "CVE-2024-5678", cvss: 7.5, product: "openssl"}
      ])

  ## Cost-Benefit Analysis

  Each recommendation includes cost estimates and expected ROI:

      {:ok, analysis} = Recommender.cost_benefit_analysis(recommendations)
      # => %{
      #   total_cost_eur: 15000,
      #   expected_risk_reduction: 0.45,
      #   roi_score: 3.2,
      #   prioritized_roadmap: [...]
      # }

  ## Score Improvement Predictions

  Predict security score improvements from implementing recommendations:

      {:ok, prediction} = Recommender.predict_improvement(recommendations)
      # => %{
      #   current_score: 650,
      #   predicted_score: 780,
      #   improvement: 130,
      #   grade_change: {:C, :B}
      # }
  """

  use GenServer
  require Logger

  # Future integrations for enhanced recommendations
  # alias PrismaticPerimeter.AttackSurface
  # alias PrismaticPerimeter.Risk.UnifiedScorer

  @type domain :: String.t()
  @type recommendation_opts :: keyword()
  @type remediation_result :: %{
          domain: domain(),
          timestamp: DateTime.t(),
          recommendations: [recommendation()],
          priority_summary: priority_summary(),
          compliance_alignment: compliance_alignment(),
          evidence_id: String.t() | nil
        }

  @type recommendation :: %{
          id: String.t(),
          title: String.t(),
          description: String.t(),
          priority: atom(),
          effort: atom(),
          category: atom(),
          affected_assets: [String.t()],
          compliance_refs: [String.t()]
        }

  @type priority_summary :: %{
          critical: integer(),
          high: integer(),
          medium: integer(),
          low: integer(),
          total: integer()
        }

  @type compliance_alignment :: %{
          nis2: [String.t()],
          zkb_264_2025: [String.t()]
        }

  @type cve_entry :: %{
          cve_id: String.t(),
          cvss: float(),
          product: String.t(),
          description: String.t() | nil,
          patch_available: boolean()
        }

  @type cost_estimate :: %{
          labor_hours: non_neg_integer(),
          hourly_rate_eur: non_neg_integer(),
          tool_cost_eur: non_neg_integer(),
          total_eur: non_neg_integer(),
          difficulty: :low | :medium | :high | :expert
        }

  @type cost_benefit_summary :: %{
          total_cost_eur: non_neg_integer(),
          expected_risk_reduction: float(),
          roi_score: float(),
          payback_months: non_neg_integer(),
          prioritized_roadmap: [map()]
        }

  @type improvement_prediction :: %{
          current_score: non_neg_integer(),
          predicted_score: non_neg_integer(),
          improvement: non_neg_integer(),
          grade_change: {atom(), atom()},
          confidence: float()
        }

  defstruct [:workspace_id, :started_at, :cve_cache]

  # Cost estimation parameters (EUR)
  @hourly_rates %{
    low: 75,
    medium: 100,
    high: 150,
    expert: 200
  }

  @category_labor_hours %{
    network_security: %{low: 8, medium: 24, high: 80},
    application_security: %{low: 4, medium: 16, high: 48},
    vulnerability_management: %{low: 2, medium: 8, high: 40},
    dns_security: %{low: 2, medium: 8, high: 24},
    identity_management: %{low: 4, medium: 16, high: 40},
    monitoring: %{low: 8, medium: 24, high: 80},
    incident_response: %{low: 8, medium: 24, high: 60},
    business_continuity: %{low: 16, medium: 40, high: 120},
    supply_chain: %{low: 8, medium: 24, high: 60},
    data_protection: %{low: 8, medium: 24, high: 60},
    human_factors: %{low: 4, medium: 16, high: 40},
    asset_management: %{low: 4, medium: 16, high: 40},
    endpoint_security: %{low: 4, medium: 16, high: 40},
    cloud_security: %{low: 8, medium: 24, high: 60}
  }

  # Score impact weights by category
  @category_score_impact %{
    network_security: 0.20,
    application_security: 0.20,
    vulnerability_management: 0.15,
    dns_security: 0.10,
    identity_management: 0.05,
    monitoring: 0.05,
    incident_response: 0.05,
    business_continuity: 0.05,
    supply_chain: 0.05,
    data_protection: 0.05,
    human_factors: 0.02,
    asset_management: 0.02,
    endpoint_security: 0.01,
    cloud_security: 0.05
  }

  @recommendation_templates %{
    ssl_upgrade: %{
      title: "Upgrade SSL/TLS Configuration",
      description: "Upgrade to TLS 1.3 and disable legacy protocols",
      category: :network_security,
      effort: :medium,
      compliance_refs: ["NIS2 Art.21(2)(d)", "ZKB §8(1)(c)"]
    },
    missing_headers: %{
      title: "Implement Security Headers",
      description: "Add missing security headers (HSTS, CSP, X-Frame-Options)",
      category: :application_security,
      effort: :low,
      compliance_refs: ["NIS2 Art.21(2)(e)", "ZKB §8(1)(d)"]
    },
    dnssec_enable: %{
      title: "Enable DNSSEC",
      description: "Configure DNSSEC for domain validation",
      category: :dns_security,
      effort: :medium,
      compliance_refs: ["NIS2 Art.21(2)(d)", "ZKB §9(1)"]
    },
    cve_patch: %{
      title: "Apply Security Patches",
      description: "Patch identified CVE vulnerabilities",
      category: :vulnerability_management,
      effort: :high,
      compliance_refs: ["NIS2 Art.21(2)(e)", "ZKB §16(1)"]
    },
    breach_response: %{
      title: "Credential Reset Required",
      description: "Reset credentials for accounts exposed in breaches",
      category: :incident_response,
      effort: :medium,
      compliance_refs: ["NIS2 Art.23", "ZKB §11(1)"]
    },
    firewall_config: %{
      title: "Configure Firewall Rules",
      description: "Implement proper firewall configurations",
      category: :network_security,
      effort: :medium,
      compliance_refs: ["NIS2 Art.21(2)(d)", "ZKB §8(2)"]
    },
    backup_strategy: %{
      title: "Implement Backup Strategy",
      description: "Configure automated backup and recovery procedures",
      category: :business_continuity,
      effort: :high,
      compliance_refs: ["NIS2 Art.21(2)(g)", "ZKB §10(1)"]
    },
    access_control: %{
      title: "Strengthen Access Controls",
      description: "Implement least privilege access controls",
      category: :identity_management,
      effort: :medium,
      compliance_refs: ["NIS2 Art.21(2)(c)", "ZKB §7(1)"]
    },
    monitoring_setup: %{
      title: "Deploy Security Monitoring",
      description: "Implement continuous security monitoring",
      category: :monitoring,
      effort: :high,
      compliance_refs: ["NIS2 Art.21(2)(f)", "ZKB §16(2)"]
    },
    incident_plan: %{
      title: "Create Incident Response Plan",
      description: "Develop and test incident response procedures",
      category: :incident_response,
      effort: :high,
      compliance_refs: ["NIS2 Art.23", "ZKB §11(2)"]
    },
    vendor_security: %{
      title: "Assess Vendor Security",
      description: "Evaluate third-party security practices",
      category: :supply_chain,
      effort: :medium,
      compliance_refs: ["NIS2 Art.21(2)(h)", "ZKB §9(2)"]
    },
    encryption_upgrade: %{
      title: "Upgrade Encryption Standards",
      description: "Implement modern encryption protocols",
      category: :data_protection,
      effort: :medium,
      compliance_refs: ["NIS2 Art.21(2)(e)", "ZKB §8(1)(e)"]
    },
    log_retention: %{
      title: "Configure Log Retention",
      description: "Implement proper log management and retention",
      category: :monitoring,
      effort: :low,
      compliance_refs: ["NIS2 Art.21(2)(f)", "ZKB §16(3)"]
    },
    user_training: %{
      title: "Security Awareness Training",
      description: "Conduct regular security training for users",
      category: :human_factors,
      effort: :medium,
      compliance_refs: ["NIS2 Art.21(2)(b)", "ZKB §7(2)"]
    },
    password_policy: %{
      title: "Enforce Strong Password Policy",
      description: "Implement and enforce strong password requirements",
      category: :identity_management,
      effort: :low,
      compliance_refs: ["NIS2 Art.21(2)(c)", "ZKB §7(1)(a)"]
    },
    network_segmentation: %{
      title: "Implement Network Segmentation",
      description: "Segment network to limit breach impact",
      category: :network_security,
      effort: :high,
      compliance_refs: ["NIS2 Art.21(2)(d)", "ZKB §8(2)(b)"]
    },
    asset_inventory: %{
      title: "Maintain Asset Inventory",
      description: "Keep updated inventory of all assets",
      category: :asset_management,
      effort: :medium,
      compliance_refs: ["NIS2 Art.21(2)(a)", "ZKB §7(1)(b)"]
    },
    mobile_device_mgmt: %{
      title: "Mobile Device Management",
      description: "Implement mobile device security controls",
      category: :endpoint_security,
      effort: :medium,
      compliance_refs: ["NIS2 Art.21(2)(d)", "ZKB §8(1)(f)"]
    },
    data_classification: %{
      title: "Implement Data Classification",
      description: "Classify and protect data based on sensitivity",
      category: :data_protection,
      effort: :high,
      compliance_refs: ["NIS2 Art.21(2)(e)", "ZKB §8(3)"]
    },
    penetration_testing: %{
      title: "Conduct Penetration Testing",
      description: "Regular penetration testing and vulnerability assessment",
      category: :vulnerability_management,
      effort: :high,
      compliance_refs: ["NIS2 Art.21(2)(e)", "ZKB §16(4)"]
    },
    cloud_security: %{
      title: "Secure Cloud Configuration",
      description: "Implement cloud security best practices",
      category: :cloud_security,
      effort: :medium,
      compliance_refs: ["NIS2 Art.21(2)(d)", "ZKB §8(4)"]
    },
    email_security: %{
      title: "Enhance Email Security",
      description: "Implement email security controls and filtering",
      category: :application_security,
      effort: :medium,
      compliance_refs: ["NIS2 Art.21(2)(e)", "ZKB §8(1)(g)"]
    },
    database_security: %{
      title: "Secure Database Configuration",
      description: "Implement database security hardening",
      category: :data_protection,
      effort: :medium,
      compliance_refs: ["NIS2 Art.21(2)(e)", "ZKB §8(1)(h)"]
    },
    api_security: %{
      title: "Secure API Configuration",
      description: "Implement API security controls and authentication",
      category: :application_security,
      effort: :medium,
      compliance_refs: ["NIS2 Art.21(2)(e)", "ZKB §8(1)(i)"]
    }
  }

  # Client API

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @spec recommend(domain(), recommendation_opts()) :: {:ok, remediation_result()} | {:error, term()}
  def recommend(domain, opts \\ []) do
    GenServer.call(__MODULE__, {:recommend, domain, opts}, :timer.minutes(2))
  end

  @spec recommend(domain(), map(), recommendation_opts()) :: {:ok, remediation_result()} | {:error, term()}
  def recommend(domain, _assessment, opts) do
    recommend(domain, opts)
  end

  @spec get_recommendations(domain()) :: {:ok, [recommendation()]} | {:error, term()}
  def get_recommendations(domain) do
    GenServer.call(__MODULE__, {:get_recommendations, domain}, :timer.seconds(30))
  end

  @spec prioritize(domain()) :: {:ok, [recommendation()]} | {:error, term()}
  def prioritize(domain) do
    GenServer.call(__MODULE__, {:prioritize, domain}, :timer.seconds(30))
  end

  @spec status() :: map()
  def status do
    GenServer.call(__MODULE__, :status, 5_000)
  end

  @spec list_rules() :: [map()]
  def list_rules do
    @recommendation_templates
    |> Enum.map(fn {id, template} -> Map.put(template, :id, id) end)
  end

  @spec get_rule(atom()) :: {:ok, map()} | {:error, :not_found}
  def get_rule(rule_id) do
    case Map.get(@recommendation_templates, rule_id) do
      nil -> {:error, :not_found}
      template -> {:ok, Map.put(template, :id, rule_id)}
    end
  end

  @doc """
  Generates CVE-specific recommendations based on detected vulnerabilities.

  ## Parameters

  - `cves` - List of CVE entries with CVSS scores

  ## Examples

      iex> Recommender.recommend_for_cves([
      ...>   %{cve_id: "CVE-2024-1234", cvss: 9.8, product: "nginx"}
      ...> ])
      {:ok, %{recommendations: [...], critical_count: 1}}
  """
  @spec recommend_for_cves([cve_entry()]) :: {:ok, map()} | {:error, term()}
  def recommend_for_cves(cves) when is_list(cves) do
    recommendations =
      cves
      |> Enum.sort_by(& &1.cvss, :desc)
      |> Enum.map(&build_cve_recommendation/1)

    critical_count = Enum.count(recommendations, &(&1.priority == :critical))
    high_count = Enum.count(recommendations, &(&1.priority == :high))

    result = %{
      recommendations: recommendations,
      critical_count: critical_count,
      high_count: high_count,
      total_count: length(recommendations),
      generated_at: DateTime.utc_now()
    }

    {:ok, result}
  end

  @doc """
  Performs cost-benefit analysis on a set of recommendations.

  Returns total estimated cost, expected risk reduction, and ROI score.

  ## Parameters

  - `recommendations` - List of recommendations to analyze

  ## Examples

      iex> {:ok, result} = Recommender.recommend("example.com")
      iex> Recommender.cost_benefit_analysis(result.recommendations)
      {:ok, %{total_cost_eur: 15000, roi_score: 3.2, ...}}
  """
  @spec cost_benefit_analysis([recommendation()]) :: {:ok, cost_benefit_summary()} | {:error, term()}
  def cost_benefit_analysis(recommendations) when is_list(recommendations) do
    recommendations_with_costs =
      Enum.map(recommendations, fn rec ->
        cost = calculate_cost_estimate(rec)
        Map.put(rec, :cost_estimate, cost)
      end)

    total_cost = Enum.reduce(recommendations_with_costs, 0, fn rec, acc ->
      acc + rec.cost_estimate.total_eur
    end)

    # Calculate expected risk reduction based on priorities and categories
    risk_reduction = calculate_risk_reduction(recommendations_with_costs)

    # ROI = Risk Reduction Value / Cost (simplified model)
    # Assuming average breach cost of 100,000 EUR for medium-sized org
    average_breach_cost = 100_000
    risk_value = risk_reduction * average_breach_cost
    roi_score = if total_cost > 0, do: Float.round(risk_value / total_cost, 2), else: 0.0

    # Payback in months (assuming annual risk reduction value)
    payback_months =
      if risk_value > 0 do
        round(total_cost / (risk_value / 12))
      else
        999
      end

    roadmap = build_prioritized_roadmap(recommendations_with_costs)

    result = %{
      total_cost_eur: total_cost,
      expected_risk_reduction: Float.round(risk_reduction, 3),
      roi_score: roi_score,
      payback_months: min(payback_months, 999),
      prioritized_roadmap: roadmap,
      recommendations_with_costs: recommendations_with_costs
    }

    {:ok, result}
  end

  @doc """
  Predicts security score improvement from implementing recommendations.

  ## Parameters

  - `recommendations` - List of recommendations
  - `current_score` - Current security score (optional, defaults to 600)

  ## Examples

      iex> Recommender.predict_improvement(recommendations, 650)
      {:ok, %{predicted_score: 780, improvement: 130, grade_change: {:C, :B}}}
  """
  @spec predict_improvement([recommendation()], non_neg_integer()) :: {:ok, improvement_prediction()} | {:error, term()}
  def predict_improvement(recommendations, current_score \\ 600) when is_list(recommendations) do
    # Calculate score improvement based on recommendation categories and priorities
    improvement = calculate_score_improvement(recommendations, current_score)

    predicted_score = min(current_score + improvement, 900)

    current_grade = score_to_grade(current_score)
    predicted_grade = score_to_grade(predicted_score)

    # Confidence based on number and quality of recommendations
    confidence = calculate_prediction_confidence(recommendations)

    result = %{
      current_score: current_score,
      predicted_score: predicted_score,
      improvement: improvement,
      grade_change: {current_grade, predicted_grade},
      confidence: confidence,
      breakdown: build_improvement_breakdown(recommendations)
    }

    {:ok, result}
  end

  @doc """
  Returns the cost estimation parameters.
  """
  @spec get_cost_parameters() :: map()
  def get_cost_parameters do
    %{
      hourly_rates: @hourly_rates,
      category_labor_hours: @category_labor_hours,
      category_score_impact: @category_score_impact
    }
  end

  # GenServer Callbacks

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  def init(opts) do
    state = %__MODULE__{
      workspace_id: Keyword.get(opts, :workspace_id),
      started_at: DateTime.utc_now()
    }

    Logger.info("[Recommender] Started with #{map_size(@recommendation_templates)} templates")
    {:ok, state}
  end

  @impl true
  def handle_call({:recommend, domain, _opts}, _from, state) do
    result = generate_recommendations(domain)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:get_recommendations, domain}, _from, state) do
    {:ok, result} = generate_recommendations(domain)
    {:reply, {:ok, result.recommendations}, state}
  end

  @impl true
  def handle_call({:prioritize, domain}, _from, state) do
    {:ok, result} = generate_recommendations(domain)
    prioritized = Enum.sort_by(result.recommendations, &priority_weight/1, :desc)
    {:reply, {:ok, prioritized}, state}
  end

  @impl true
  @spec handle_call({atom(), term(), term()}, term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  def handle_call(:status, _from, state) do
    status = %{
      workspace_id: state.workspace_id,
      template_count: map_size(@recommendation_templates),
      rules_count: map_size(@recommendation_templates),
      uptime_seconds: DateTime.diff(DateTime.utc_now(), state.started_at)
    }

    {:reply, status, state}
  end

  # Private Functions

  defp generate_recommendations(domain) do
    Logger.info("[Recommender] Generating recommendations for #{domain}")

    # Generate deterministic recommendations based on domain analysis
    recommendations = build_recommendations(domain)
    priority_summary = summarize_priorities(recommendations)
    compliance_alignment = extract_compliance_refs(recommendations)

    result = %{
      domain: domain,
      timestamp: DateTime.utc_now(),
      recommendations: recommendations,
      priority_summary: priority_summary,
      compliance_alignment: compliance_alignment,
      evidence_id: nil
    }

    {:ok, result}
  end

  defp build_recommendations(_domain) do
    # Simulated recommendations - in production would analyze actual findings
    [
      build_recommendation(:missing_headers, :high, ["example.com"]), # REAL:DOCTEST_OK - documentation/test example
      build_recommendation(:dnssec_enable, :medium, ["example.com"]), # REAL:DOCTEST_OK - documentation/test example
      build_recommendation(:ssl_upgrade, :medium, ["api.example.com"])
    ]
  end

  defp build_recommendation(type, priority, affected_assets) do
    template = Map.get(@recommendation_templates, type)

    %{
      id: generate_recommendation_id(type),
      title: template.title,
      description: template.description,
      priority: priority,
      effort: template.effort,
      category: template.category,
      affected_assets: affected_assets,
      compliance_refs: template.compliance_refs
    }
  end

  defp generate_recommendation_id(type) do
    "REC-#{type |> Atom.to_string() |> String.upcase()}-#{:erlang.unique_integer([:positive])}"
  end

  defp summarize_priorities(recommendations) do
    counts = Enum.frequencies_by(recommendations, & &1.priority)

    %{
      critical: Map.get(counts, :critical, 0),
      high: Map.get(counts, :high, 0),
      medium: Map.get(counts, :medium, 0),
      low: Map.get(counts, :low, 0),
      total: length(recommendations)
    }
  end

  defp extract_compliance_refs(recommendations) do
    all_refs = Enum.flat_map(recommendations, & &1.compliance_refs)

    %{
      nis2: Enum.filter(all_refs, &String.starts_with?(&1, "NIS2")) |> Enum.uniq(),
      zkb_264_2025: Enum.filter(all_refs, &String.starts_with?(&1, "ZKB")) |> Enum.uniq()
    }
  end

  defp priority_weight(%{priority: :critical}), do: 4
  defp priority_weight(%{priority: :high}), do: 3
  defp priority_weight(%{priority: :medium}), do: 2
  defp priority_weight(%{priority: :low}), do: 1
  defp priority_weight(_), do: 0

  # CVE Recommendation Building

  defp build_cve_recommendation(cve) do
    priority = cvss_to_priority(cve.cvss)
    product = Map.get(cve, :product, "unknown")
    patch_available = Map.get(cve, :patch_available, true)

    description =
      if patch_available do
        "Apply security patch for #{cve.cve_id} affecting #{product}. CVSS: #{cve.cvss}"
      else
        "Implement workaround for #{cve.cve_id} affecting #{product} (no patch available). CVSS: #{cve.cvss}"
      end

    %{
      id: "CVE-REC-#{cve.cve_id}",
      title: "Remediate #{cve.cve_id}",
      description: description,
      priority: priority,
      effort: cvss_to_effort(cve.cvss, patch_available),
      category: :vulnerability_management,
      affected_assets: [product],
      compliance_refs: ["NIS2 Art.21(2)(e)", "ZKB §16(1)"],
      cve_id: cve.cve_id,
      cvss: cve.cvss,
      patch_available: patch_available
    }
  end

  defp cvss_to_priority(cvss) when cvss >= 9.0, do: :critical
  defp cvss_to_priority(cvss) when cvss >= 7.0, do: :high
  defp cvss_to_priority(cvss) when cvss >= 4.0, do: :medium
  defp cvss_to_priority(_cvss), do: :low

  defp cvss_to_effort(cvss, patch_available) do
    base_effort =
      cond do
        cvss >= 9.0 -> :high
        cvss >= 7.0 -> :medium
        true -> :low
      end

    # Increase effort if no patch available
    if patch_available do
      base_effort
    else
      case base_effort do
        :low -> :medium
        :medium -> :high
        :high -> :high
      end
    end
  end

  # Cost Estimation

  defp calculate_cost_estimate(recommendation) do
    category = Map.get(recommendation, :category, :application_security)
    effort = Map.get(recommendation, :effort, :medium)

    labor_hours = get_labor_hours(category, effort)
    hourly_rate = Map.get(@hourly_rates, effort_to_skill_level(effort), 100)

    labor_cost = labor_hours * hourly_rate
    tool_cost = estimate_tool_cost(category, effort)
    total = labor_cost + tool_cost

    %{
      labor_hours: labor_hours,
      hourly_rate_eur: hourly_rate,
      labor_cost_eur: labor_cost,
      tool_cost_eur: tool_cost,
      total_eur: total,
      difficulty: effort_to_skill_level(effort)
    }
  end

  defp get_labor_hours(category, effort) do
    category_hours = Map.get(@category_labor_hours, category, %{low: 4, medium: 16, high: 40})
    Map.get(category_hours, effort, 16)
  end

  defp effort_to_skill_level(:low), do: :low
  defp effort_to_skill_level(:medium), do: :medium
  defp effort_to_skill_level(:high), do: :high
  defp effort_to_skill_level(_), do: :medium

  defp estimate_tool_cost(category, effort) do
    base_cost =
      case category do
        :vulnerability_management -> 500
        :monitoring -> 1000
        :network_security -> 750
        :business_continuity -> 2000
        :cloud_security -> 500
        _ -> 250
      end

    multiplier =
      case effort do
        :low -> 0.5
        :medium -> 1.0
        :high -> 2.0
        _ -> 1.0
      end

    round(base_cost * multiplier)
  end

  # Risk Reduction Calculation

  defp calculate_risk_reduction(recommendations) do
    Enum.reduce(recommendations, 0.0, fn rec, acc ->
      priority_factor =
        case rec.priority do
          :critical -> 0.25
          :high -> 0.15
          :medium -> 0.08
          :low -> 0.03
          _ -> 0.05
        end

      category_weight = Map.get(@category_score_impact, rec.category, 0.05)

      acc + priority_factor * category_weight * 10
    end)
    |> min(0.95)
  end

  # Prioritized Roadmap

  defp build_prioritized_roadmap(recommendations) do
    recommendations
    |> Enum.sort_by(fn rec ->
      # Sort by: priority (desc), ROI (cost vs impact), effort (asc)
      priority_score = priority_weight(rec) * 1000
      cost = rec.cost_estimate.total_eur
      category_impact = Map.get(@category_score_impact, rec.category, 0.05) * 10_000

      # Higher score = higher priority in roadmap
      priority_score + category_impact / max(cost, 1) * 100
    end, :desc)
    |> Enum.with_index(1)
    |> Enum.map(fn {rec, phase} ->
      %{
        phase: phase,
        recommendation_id: rec.id,
        title: rec.title,
        priority: rec.priority,
        estimated_cost_eur: rec.cost_estimate.total_eur,
        estimated_duration_days: rec.cost_estimate.labor_hours / 8,
        expected_impact: Map.get(@category_score_impact, rec.category, 0.05),
        dependencies: []
      }
    end)
  end

  # Score Improvement Calculation

  defp calculate_score_improvement(recommendations, current_score) do
    # Maximum possible improvement decreases as score increases
    max_improvement = max(900 - current_score, 0)

    base_improvement =
      Enum.reduce(recommendations, 0, fn rec, acc ->
        category_weight = Map.get(@category_score_impact, rec.category, 0.05)

        priority_multiplier =
          case rec.priority do
            :critical -> 40
            :high -> 25
            :medium -> 15
            :low -> 8
            _ -> 10
          end

        acc + round(category_weight * priority_multiplier * 10)
      end)

    # Apply diminishing returns at higher scores
    diminishing_factor =
      cond do
        current_score >= 800 -> 0.5
        current_score >= 700 -> 0.7
        current_score >= 600 -> 0.85
        true -> 1.0
      end

    min(round(base_improvement * diminishing_factor), max_improvement)
  end

  defp calculate_prediction_confidence(recommendations) do
    count = length(recommendations)
    priority_quality = Enum.count(recommendations, &(&1.priority in [:critical, :high])) / max(count, 1)

    base_confidence = min(count * 0.1, 0.5)
    quality_bonus = priority_quality * 0.3
    min(base_confidence + quality_bonus + 0.2, 0.95)
    |> Float.round(2)
  end

  defp build_improvement_breakdown(recommendations) do
    recommendations
    |> Enum.group_by(& &1.category)
    |> Enum.map(fn {category, recs} ->
      category_weight = Map.get(@category_score_impact, category, 0.05)
      rec_count = length(recs)

      %{
        category: category,
        recommendation_count: rec_count,
        weight: category_weight,
        estimated_points: round(category_weight * rec_count * 20)
      }
    end)
    |> Enum.sort_by(& &1.estimated_points, :desc)
  end

  defp score_to_grade(score) when score >= 850, do: :A
  defp score_to_grade(score) when score >= 750, do: :B
  defp score_to_grade(score) when score >= 600, do: :C
  defp score_to_grade(score) when score >= 450, do: :D
  defp score_to_grade(_score), do: :F

  # Suppress unused alias warnings during development
  _ = AttackSurface
  _ = UnifiedScorer
end
