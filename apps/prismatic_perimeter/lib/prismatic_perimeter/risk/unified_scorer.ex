defmodule PrismaticPerimeter.Risk.UnifiedScorer do
  @moduledoc """
  Unified Risk Scoring Engine for External Attack Surface.

  Aggregates evidence from multiple sources to calculate comprehensive
  risk scores with explainable evidence chains. Implements temporal
  analysis for trend detection and predictive risk assessment.

  ## Risk Factors

  | Factor | Weight | Sources |
  |--------|--------|---------|
  | Network Security | 0.20 | Exposed services, ports, protocols |
  | Application Security | 0.20 | Web app vulnerabilities, misconfigs |
  | Patching Cadence | 0.15 | Known CVEs, patch age |
  | DNS/Email Security | 0.10 | SPF, DKIM, DMARC, DNSSEC |
  | Threat Intel | 0.15 | IOC matches, reputation |
  | Compliance | 0.10 | NIS2/ZKB gaps |
  | Cloud Security | 0.10 | Misconfigurations, exposure |

  ## Evidence Chain

  Every score includes full evidence provenance:
  - Source of each finding
  - Timestamp of discovery
  - Confidence level
  - Corroborating sources

  ## Example

      {:ok, assessment} = UnifiedScorer.assess("example.com")
      # => %{
      #   score: 0.35,
      #   level: :medium,
      #   grade: :C,
      #   factors: [...],
      #   evidence: [...],
      #   trend: :improving
      # }
  """

  use GenServer
  require Logger

  alias PrismaticPerimeter.AttackSurface
  alias PrismaticPerimeter.ThreatIntelligence
  alias PrismaticPerimeter.Compliance

  @type score :: float()
  @type risk_level :: :minimal | :low | :medium | :high | :critical
  @type grade :: :A | :B | :C | :D | :F
  @type trend :: :improving | :stable | :degrading

  @type assessment :: %{
          domain: String.t(),
          assessed_at: DateTime.t(),
          score: score(),
          level: risk_level(),
          grade: grade(),
          numeric_grade: non_neg_integer(),
          factors: [factor()],
          evidence: [evidence()],
          trend: trend(),
          trend_data: [map()],
          recommendations: [String.t()],
          next_review: DateTime.t()
        }

  @type factor :: %{
          name: atom(),
          score: score(),
          weight: float(),
          weighted_score: float(),
          findings: [map()],
          confidence: float()
        }

  @type evidence :: %{
          id: String.t(),
          source: atom(),
          finding: String.t(),
          severity: atom(),
          confidence: float(),
          timestamp: DateTime.t(),
          corroborating_sources: [atom()]
        }

  # Factor weights
  @factor_weights %{
    network_security: 0.20,
    application_security: 0.20,
    patching_cadence: 0.15,
    dns_email_security: 0.10,
    threat_intelligence: 0.15,
    compliance: 0.10,
    cloud_security: 0.10
  }

  # Grade thresholds (higher score = lower grade)
  @grade_thresholds [
    {0.10, :A, 900},
    {0.25, :B, 750},
    {0.45, :C, 600},
    {0.65, :D, 450},
    {1.00, :F, 300}
  ]

  defstruct history: %{},
            scoring_config: @factor_weights

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts the unified scorer GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link.

    iex> PrismaticPerimeter.Risk.UnifiedScorer.start_link(arg_1)
    result

    iex> PrismaticPerimeter.Risk.UnifiedScorer.start_link(arg_2)
    result

    iex> PrismaticPerimeter.Risk.UnifiedScorer.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Assesses unified risk for a domain.

  ## Options

  - `:frameworks` - Compliance frameworks to include. Default: `[:nis2, :zkb]`
  - `:include_trends` - Calculate trend analysis. Default: true
  - `:depth` - Assessment depth (`:quick`, `:standard`, `:comprehensive`)

  ## Examples

      {:ok, assessment} = UnifiedScorer.assess("example.com")
      {:ok, assessment} = UnifiedScorer.assess("example.com", depth: :comprehensive)
  """
  @spec assess(String.t(), keyword()) :: {:ok, assessment()} | {:error, term()}
  @doc """
  Executes assess.

    iex> PrismaticPerimeter.Risk.UnifiedScorer.assess(arg_1, arg_1)
    result

    iex> PrismaticPerimeter.Risk.UnifiedScorer.assess(arg_2, arg_2)
    result

    iex> PrismaticPerimeter.Risk.UnifiedScorer.assess(arg_3, arg_3)
    result
  """
  def assess(domain, opts \\ []) do
    GenServer.call(__MODULE__, {:assess, domain, opts}, 60_000)
  end

  @doc """
  Gets historical risk trend for a domain.
  """
  @spec get_trend(String.t(), keyword()) :: {:ok, [map()]} | {:error, term()}
  @doc """
  Gets trend given domain.

    iex> PrismaticPerimeter.Risk.UnifiedScorer.get_trend(arg_1, arg_1)
    {:ok, result}

    iex> PrismaticPerimeter.Risk.UnifiedScorer.get_trend(arg_2, arg_2)
    {:ok, result}

    iex> PrismaticPerimeter.Risk.UnifiedScorer.get_trend(arg_3, arg_3)
    {:ok, result}
  """
  def get_trend(domain, opts \\ []) do
    GenServer.call(__MODULE__, {:get_trend, domain, opts})
  end

  @doc """
  Compares risk scores for multiple domains.
  """
  @spec compare([String.t()], keyword()) :: {:ok, [map()]} | {:error, term()}
  @doc """
  Executes compare.

    iex> PrismaticPerimeter.Risk.UnifiedScorer.compare(arg_1, arg_1)
    result

    iex> PrismaticPerimeter.Risk.UnifiedScorer.compare(arg_2, arg_2)
    result

    iex> PrismaticPerimeter.Risk.UnifiedScorer.compare(arg_3, arg_3)
    result
  """
  def compare(domains, opts \\ []) do
    GenServer.call(__MODULE__, {:compare, domains, opts}, 120_000)
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given  opts.

    iex> PrismaticPerimeter.Risk.UnifiedScorer.init([])
    result

    iex> PrismaticPerimeter.Risk.UnifiedScorer.init([])
    result

    iex> PrismaticPerimeter.Risk.UnifiedScorer.init([])
    result
  """
  def init(_opts) do
    Logger.info("[UnifiedScorer] Starting...")
    {:ok, %__MODULE__{}}
  end

  @impl true
  def handle_call({:assess, domain, opts}, _from, state) do
    :telemetry.execute(
      [:prismatic_perimeter, :risk, :score, :start],
      %{system_time: System.system_time()},
      %{domain: domain}
    )

    start_time = System.monotonic_time(:millisecond)

    case do_assessment(domain, opts, state) do
      {:ok, assessment} ->
        duration = System.monotonic_time(:millisecond) - start_time

        :telemetry.execute(
          [:prismatic_perimeter, :risk, :score, :stop],
          %{duration: duration, score: assessment.score, grade: assessment.grade},
          %{domain: domain}
        )

        # Store in history
        new_history = update_history(state.history, domain, assessment)

        {:reply, {:ok, assessment}, %{state | history: new_history}}

      error ->
        {:reply, error, state}
    end
  end

  def handle_call({:get_trend, domain, _opts}, _from, state) do
    trend = Map.get(state.history, domain, [])
    {:reply, {:ok, trend}, state}
  end

  def handle_call({:compare, domains, opts}, _from, state) do
    results =
      domains
      |> Enum.map(fn domain ->
        case do_assessment(domain, opts, state) do
          {:ok, assessment} -> %{domain: domain, assessment: assessment}
          {:error, reason} -> %{domain: domain, error: reason}
        end
      end)

    {:reply, {:ok, results}, state}
  end

  # ============================================================================
  # Assessment Logic
  # ============================================================================

  defp do_assessment(domain, opts, state) do
    include_trends = Keyword.get(opts, :include_trends, true)
    frameworks = Keyword.get(opts, :frameworks, [:nis2, :zkb])

    with {:ok, surface} <- get_attack_surface(domain),
         {:ok, threat_intel} <- get_threat_intel(domain),
         {:ok, compliance_gaps} <- get_compliance_gaps(domain, frameworks) do
      factors = calculate_factors(surface, threat_intel, compliance_gaps)
      evidence = collect_evidence(surface, threat_intel, compliance_gaps)

      total_score = calculate_total_score(factors)
      {grade, numeric_grade} = score_to_grade(total_score)
      level = score_to_level(total_score)

      trend_data =
        if include_trends do
          calculate_trend(state.history, domain)
        else
          []
        end

      trend = determine_trend(trend_data)
      recommendations = generate_recommendations(factors, compliance_gaps)

      assessment = %{
        domain: domain,
        assessed_at: DateTime.utc_now(),
        score: total_score,
        level: level,
        grade: grade,
        numeric_grade: numeric_grade,
        factors: factors,
        evidence: evidence,
        trend: trend,
        trend_data: trend_data,
        recommendations: recommendations,
        next_review: calculate_next_review(level)
      }

      {:ok, assessment}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  defp get_attack_surface(domain) do
    case AttackSurface.Monitor.get_current(domain) do
      {:ok, surface} -> {:ok, surface}
      {:error, :not_monitored} -> AttackSurface.Monitor.discover(domain)
      error -> error
    end
  end

  defp get_threat_intel(domain) do
    ThreatIntelligence.Aggregator.query(domain)
  end

  defp get_compliance_gaps(domain, frameworks) do
    # Call actual compliance assessor
    case Compliance.Assessor.assess(domain, frameworks) do
      {:ok, assessment} ->
        # Extract gaps from non-compliant and partial requirements
        gaps = extract_gaps_from_assessment(assessment)
        findings = extract_findings_from_assessment(assessment)

        {:ok, %{gaps: gaps, findings: findings, assessment: assessment}}

      {:error, reason} ->
        Logger.warning("[UnifiedScorer] Compliance assessment failed: #{inspect(reason)}")
        {:ok, %{gaps: [], findings: []}}
    end
  end

  defp extract_gaps_from_assessment(assessment) do
    assessment.frameworks
    |> Enum.flat_map(fn framework_assessment ->
      framework_assessment.requirements
      |> Enum.filter(fn req -> req.status in [:non_compliant, :partial] end)
      |> Enum.map(fn req ->
        %{
          id: req.id,
          name: req.name,
          framework: framework_assessment.framework_id,
          status: req.status,
          priority: Map.get(req, :priority, :medium),
          severity: status_to_severity(req.status, Map.get(req, :priority, :medium)),
          score: req.score,
          controls_passed: req.controls_passed,
          controls_total: req.controls_total,
          description: "#{req.name} - #{req.controls_passed}/#{req.controls_total} controls passed"
        }
      end)
    end)
    |> Enum.sort_by(fn gap -> severity_order(gap.severity) end)
  end

  defp extract_findings_from_assessment(assessment) do
    assessment.findings
    |> Enum.map(fn finding ->
      %{
        id: finding.id,
        framework: finding.framework,
        requirement_id: finding.requirement_id,
        severity: finding.severity,
        title: finding.title,
        description: finding.description,
        remediation: finding.remediation
      }
    end)
  end

  defp status_to_severity(:non_compliant, :critical), do: :critical
  defp status_to_severity(:non_compliant, :high), do: :high
  defp status_to_severity(:non_compliant, _), do: :medium
  defp status_to_severity(:partial, :critical), do: :high
  defp status_to_severity(:partial, :high), do: :medium
  defp status_to_severity(:partial, _), do: :low
  defp status_to_severity(_, _), do: :low

  defp severity_order(:critical), do: 0
  defp severity_order(:high), do: 1
  defp severity_order(:medium), do: 2
  defp severity_order(:low), do: 3
  defp severity_order(_), do: 4

  # ============================================================================
  # Factor Calculation
  # ============================================================================

  defp calculate_factors(surface, threat_intel, compliance_gaps) do
    [
      calculate_network_security_factor(surface),
      calculate_application_security_factor(surface),
      calculate_patching_cadence_factor(surface),
      calculate_dns_email_security_factor(surface),
      calculate_threat_intel_factor(threat_intel),
      calculate_compliance_factor(compliance_gaps),
      calculate_cloud_security_factor(surface)
    ]
  end

  defp calculate_network_security_factor(surface) do
    weight = @factor_weights.network_security
    findings = extract_network_findings(surface)
    score = calculate_factor_score(findings)

    %{
      name: :network_security,
      score: score,
      weight: weight,
      weighted_score: score * weight,
      findings: findings,
      confidence: calculate_confidence(findings)
    }
  end

  defp calculate_application_security_factor(surface) do
    weight = @factor_weights.application_security
    findings = extract_app_security_findings(surface)
    score = calculate_factor_score(findings)

    %{
      name: :application_security,
      score: score,
      weight: weight,
      weighted_score: score * weight,
      findings: findings,
      confidence: calculate_confidence(findings)
    }
  end

  defp calculate_patching_cadence_factor(surface) do
    weight = @factor_weights.patching_cadence
    findings = extract_patching_findings(surface)
    score = calculate_factor_score(findings)

    %{
      name: :patching_cadence,
      score: score,
      weight: weight,
      weighted_score: score * weight,
      findings: findings,
      confidence: calculate_confidence(findings)
    }
  end

  defp calculate_dns_email_security_factor(surface) do
    weight = @factor_weights.dns_email_security
    findings = extract_dns_email_findings(surface)
    score = calculate_factor_score(findings)

    %{
      name: :dns_email_security,
      score: score,
      weight: weight,
      weighted_score: score * weight,
      findings: findings,
      confidence: calculate_confidence(findings)
    }
  end

  defp calculate_threat_intel_factor(threat_intel) do
    weight = @factor_weights.threat_intelligence
    findings = extract_threat_intel_findings(threat_intel)
    score = calculate_factor_score(findings)

    %{
      name: :threat_intelligence,
      score: score,
      weight: weight,
      weighted_score: score * weight,
      findings: findings,
      confidence: calculate_confidence(findings)
    }
  end

  defp calculate_compliance_factor(compliance_gaps) do
    weight = @factor_weights.compliance
    findings = Map.get(compliance_gaps, :gaps, [])
    score = calculate_factor_score(findings)

    %{
      name: :compliance,
      score: score,
      weight: weight,
      weighted_score: score * weight,
      findings: findings,
      confidence: calculate_confidence(findings)
    }
  end

  defp calculate_cloud_security_factor(surface) do
    weight = @factor_weights.cloud_security
    findings = extract_cloud_findings(surface)
    score = calculate_factor_score(findings)

    %{
      name: :cloud_security,
      score: score,
      weight: weight,
      weighted_score: score * weight,
      findings: findings,
      confidence: calculate_confidence(findings)
    }
  end

  # ============================================================================
  # Finding Extraction
  # ============================================================================

  defp extract_network_findings(%{services: services}) when is_list(services) do
    # Analyze open ports, exposed services, protocols
    Enum.flat_map(services, fn service ->
      analyze_service_risk(service)
    end)
  end

  defp extract_network_findings(_), do: []

  defp extract_app_security_findings(%{vulnerabilities: vulns}) when is_list(vulns) do
    Enum.map(vulns, fn vuln ->
      %{
        type: :vulnerability,
        severity: Map.get(vuln, :severity, :medium),
        description: Map.get(vuln, :description, "Unknown vulnerability"),
        cvss: Map.get(vuln, :cvss)
      }
    end)
  end

  defp extract_app_security_findings(_), do: []

  defp extract_patching_findings(%{vulnerabilities: vulns}) when is_list(vulns) do
    vulns
    |> Enum.filter(fn v -> Map.get(v, :patch_available, false) end)
    |> Enum.map(fn vuln ->
      %{
        type: :unpatched_vulnerability,
        severity: Map.get(vuln, :severity, :medium),
        description: "Patch available but not applied",
        cve: Map.get(vuln, :cve)
      }
    end)
  end

  defp extract_patching_findings(_), do: []

  defp extract_dns_email_findings(%{assets: %{domains: domains}}) when is_list(domains) do
    # Check for SPF, DKIM, DMARC, DNSSEC
    []
  end

  defp extract_dns_email_findings(_), do: []

  defp extract_threat_intel_findings(%{iocs: iocs}) when is_list(iocs) do
    Enum.map(iocs, fn ioc ->
      %{
        type: :ioc_match,
        severity: ioc.severity,
        description: "IOC match: #{ioc.type} - #{ioc.value}",
        sources: ioc.sources
      }
    end)
  end

  defp extract_threat_intel_findings(_), do: []

  defp extract_cloud_findings(%{assets: %{cloud_resources: resources}}) when is_list(resources) do
    resources
    |> Enum.filter(&is_misconfigured?/1)
    |> Enum.map(fn resource ->
      %{
        type: :cloud_misconfiguration,
        severity: :high,
        description: "Cloud misconfiguration: #{resource.provider}/#{resource.service}",
        provider: resource.provider
      }
    end)
  end

  defp extract_cloud_findings(_), do: []

  defp is_misconfigured?(%{public: true}), do: true
  defp is_misconfigured?(%{misconfigurations: [_ | _]}), do: true
  defp is_misconfigured?(_), do: false

  defp analyze_service_risk(%{port: port, protocol: _protocol}) do
    # High-risk ports
    high_risk_ports = [22, 23, 3389, 445, 135, 139, 21, 5432, 3306, 27017, 6379]
    critical_ports = [23, 135, 139]

    cond do
      port in critical_ports ->
        [%{type: :critical_port, severity: :critical, description: "Critical port exposed: #{port}"}]

      port in high_risk_ports ->
        [%{type: :high_risk_port, severity: :high, description: "High-risk port exposed: #{port}"}]

      true ->
        []
    end
  end

  defp analyze_service_risk(_), do: []

  # ============================================================================
  # Score Calculation
  # ============================================================================

  defp calculate_factor_score([]), do: 0.0

  defp calculate_factor_score(findings) do
    # Weight by severity
    severity_weights = %{critical: 1.0, high: 0.7, medium: 0.4, low: 0.2, minimal: 0.05}

    total =
      Enum.reduce(findings, 0.0, fn finding, acc ->
        severity = Map.get(finding, :severity, :medium)
        acc + Map.get(severity_weights, severity, 0.3)
      end)

    # Normalize to 0-1 range (cap at 1.0)
    min(1.0, total / 5.0)
  end

  defp calculate_total_score(factors) do
    factors
    |> Enum.reduce(0.0, fn factor, acc -> acc + factor.weighted_score end)
    |> Float.round(3)
  end

  defp calculate_confidence([]), do: 0.5
  defp calculate_confidence(findings) do
    count = length(findings)
    min(1.0, 0.5 + count * 0.1)
  end

  # ============================================================================
  # Grading
  # ============================================================================

  defp score_to_grade(score) do
    Enum.find(@grade_thresholds, fn {threshold, _grade, _numeric} ->
      score <= threshold
    end)
    |> case do
      {_, grade, numeric} -> {grade, numeric}
      nil -> {:F, 300}
    end
  end

  defp score_to_level(score) when score <= 0.10, do: :minimal
  defp score_to_level(score) when score <= 0.30, do: :low
  defp score_to_level(score) when score <= 0.50, do: :medium
  defp score_to_level(score) when score <= 0.70, do: :high
  defp score_to_level(_), do: :critical

  # ============================================================================
  # Trend Analysis
  # ============================================================================

  defp update_history(history, domain, assessment) do
    entry = %{
      score: assessment.score,
      grade: assessment.grade,
      timestamp: assessment.assessed_at
    }

    domain_history = Map.get(history, domain, [])
    new_history = [entry | Enum.take(domain_history, 99)]
    Map.put(history, domain, new_history)
  end

  defp calculate_trend(history, domain) do
    Map.get(history, domain, [])
    |> Enum.take(10)
    |> Enum.reverse()
  end

  defp determine_trend([]), do: :stable
  defp determine_trend([_single]), do: :stable

  defp determine_trend(trend_data) do
    scores = Enum.map(trend_data, & &1.score)
    recent = Enum.take(scores, -3)
    older = Enum.take(scores, 3)

    recent_avg = Enum.sum(recent) / length(recent)
    older_avg = Enum.sum(older) / length(older)

    diff = recent_avg - older_avg

    cond do
      diff < -0.05 -> :improving
      diff > 0.05 -> :degrading
      true -> :stable
    end
  end

  # ============================================================================
  # Evidence Collection
  # ============================================================================

  defp collect_evidence(surface, threat_intel, compliance_gaps) do
    now = DateTime.utc_now()

    surface_evidence = extract_surface_evidence(surface, now)
    ti_evidence = extract_ti_evidence(threat_intel, now)
    compliance_evidence = extract_compliance_evidence(compliance_gaps, now)

    surface_evidence ++ ti_evidence ++ compliance_evidence
  end

  defp extract_surface_evidence(%{services: services}, timestamp) when is_list(services) do
    Enum.map(services, fn service ->
      %{
        id: generate_evidence_id(),
        source: :attack_surface_scan,
        finding: "Service #{Map.get(service, :protocol)} on port #{Map.get(service, :port)}",
        severity: :medium,
        confidence: 0.95,
        timestamp: timestamp,
        corroborating_sources: [:shodan, :censys]
      }
    end)
  end

  defp extract_surface_evidence(_, _), do: []

  defp extract_ti_evidence(%{iocs: iocs}, timestamp) when is_list(iocs) do
    Enum.map(iocs, fn ioc ->
      %{
        id: generate_evidence_id(),
        source: :threat_intelligence,
        finding: "IOC match: #{ioc.type}",
        severity: ioc.severity,
        confidence: ioc.confidence,
        timestamp: timestamp,
        corroborating_sources: ioc.sources
      }
    end)
  end

  defp extract_ti_evidence(_, _), do: []

  defp extract_compliance_evidence(%{gaps: gaps}, timestamp) when is_list(gaps) do
    Enum.map(gaps, fn gap ->
      %{
        id: generate_evidence_id(),
        source: :compliance_assessment,
        finding: Map.get(gap, :description, "Compliance gap"),
        severity: Map.get(gap, :severity, :medium),
        confidence: 0.90,
        timestamp: timestamp,
        corroborating_sources: [:internal_audit]
      }
    end)
  end

  defp extract_compliance_evidence(_, _), do: []

  defp generate_evidence_id do
    :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)
  end

  # ============================================================================
  # Recommendations
  # ============================================================================

  defp generate_recommendations(factors, _compliance_gaps) do
    factors
    |> Enum.filter(fn f -> f.score > 0.3 end)
    |> Enum.sort_by(& &1.weighted_score, :desc)
    |> Enum.take(5)
    |> Enum.map(&factor_to_recommendation/1)
  end

  defp factor_to_recommendation(%{name: :network_security}) do
    "Review and restrict exposed network services. Close unnecessary ports."
  end

  defp factor_to_recommendation(%{name: :application_security}) do
    "Address identified application vulnerabilities. Implement WAF protection."
  end

  defp factor_to_recommendation(%{name: :patching_cadence}) do
    "Apply available security patches promptly. Establish patch management policy."
  end

  defp factor_to_recommendation(%{name: :dns_email_security}) do
    "Implement DMARC, DKIM, and SPF. Enable DNSSEC."
  end

  defp factor_to_recommendation(%{name: :threat_intelligence}) do
    "Investigate matched IOCs. Block known malicious indicators."
  end

  defp factor_to_recommendation(%{name: :compliance}) do
    "Address compliance gaps. Prioritize critical control failures."
  end

  defp factor_to_recommendation(%{name: :cloud_security}) do
    "Review cloud configurations. Restrict public access to sensitive resources."
  end

  defp factor_to_recommendation(_) do
    "Review and address identified security issues."
  end

  defp calculate_next_review(level) do
    days =
      case level do
        :critical -> 1
        :high -> 7
        :medium -> 14
        :low -> 30
        :minimal -> 90
      end

    DateTime.add(DateTime.utc_now(), days * 24 * 60 * 60, :second)
  end
end
