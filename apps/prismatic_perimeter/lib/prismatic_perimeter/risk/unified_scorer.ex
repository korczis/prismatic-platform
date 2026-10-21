# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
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

      {:ok, assessment} = UnifiedScorer.assess("example.com") # REAL:DOCTEST_OK - documentation/test example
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

  alias PrismaticPerimeter.Risk.EvidenceChain
  alias PrismaticPerimeter.Risk.UnifiedScorer.Sources

  require Logger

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

  # Evidence confidence for the checks the scorer derives from the DNS record
  # itself (direct observations); risk indicators from DNS discovery's own
  # analysis get 0.85.
  @dns_record_check_confidence %{dnssec_disabled: 0.95, zone_transfer_enabled: 0.95}

  # Grade thresholds (higher score = lower grade)
  @grade_thresholds [
    {0.10, :A, 900},
    {0.25, :B, 750},
    {0.45, :C, 600},
    {0.65, :D, 450},
    {1.00, :F, 300}
  ]

  defstruct history: %{},
            scoring_config: @factor_weights,
            sources: Sources

  @type t :: %__MODULE__{
          history: map(),
          scoring_config: map(),
          sources: module()
        }

  # ============================================================================
  # Input Validation
  # ============================================================================

  @doc false
  # Validates domain input to prevent injection attacks and malformed data.
  #
  # Ensures domain:
  # - Is a string
  # - Has valid domain format
  # - Is not excessively long (DoS protection)
  # - Contains only valid domain characters
  @spec validate_domain(term()) :: {:ok, String.t()} | {:error, :invalid_domain}
  defp validate_domain(domain) when is_binary(domain) do
    # Basic length check - domains max 253 chars per RFC
    if String.length(domain) > 253 do
      {:error, :invalid_domain}
    else
      # Basic domain format validation
      if String.match?(domain, ~r/^[a-zA-Z0-9][a-zA-Z0-9\-\.]*[a-zA-Z0-9]$/) and
           not String.contains?(domain, "..") do
        {:ok, String.downcase(String.trim(domain))}
      else
        {:error, :invalid_domain}
      end
    end
  end

  defp validate_domain(_), do: {:error, :invalid_domain}

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts the unified scorer GenServer.

  ## Options

  - `:name` - Registered name. Default: `#{inspect(__MODULE__)}`
  - `:sources` - Module implementing `#{inspect(Sources)}`, which supplies the
    attack surface, threat intelligence and compliance assessment. Default:
    `#{inspect(Sources)}` (the production data sources)

  Every client function accepts `:server` to address an instance started under
  another name.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    {name, opts} = Keyword.pop(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Assesses unified risk for a domain.

  ## Options

  - `:frameworks` - Compliance frameworks to include. Default: `[:nis2, :zkb]`
  - `:include_trends` - Calculate trend analysis. Default: true
  - `:depth` - Assessment depth (`:quick`, `:standard`, `:comprehensive`)
  - `:server` - Scorer instance to call. Default: `#{inspect(__MODULE__)}`

  Returns `{:error, {:compliance_assessment_failed, reason}}` when the
  compliance source fails, assesses no framework, or reports a requested
  framework as `:not_assessed` (`reason` is then `:no_framework_assessed` or
  `{:frameworks_not_assessed, ids}`): an unread assessment is not zero
  compliance gaps.

  ## Examples

      {:ok, assessment} = UnifiedScorer.assess("example.com") # REAL:DOCTEST_OK - documentation/test example
      {:ok, assessment} = UnifiedScorer.assess("example.com", depth: :comprehensive) # REAL:DOCTEST_OK - documentation/test example
  """
  @spec assess(String.t(), keyword()) :: {:ok, assessment()} | {:error, term()}
  def assess(domain, opts \\ []) do
    {server, opts} = pop_server(opts)
    GenServer.call(server, {:assess, domain, opts}, 60_000)
  end

  @doc """
  Gets historical risk trend for a domain.

  ## Options

  - `:limit` - Maximum number of historical entries. Default: 10
  - `:period` - Time period for trend calculation. Default: :all
  - `:server` - Scorer instance to call. Default: `#{inspect(__MODULE__)}`

  ## Examples

      {:ok, trend} = UnifiedScorer.get_trend("example.com") # REAL:DOCTEST_OK - documentation/test example
      {:ok, trend} = UnifiedScorer.get_trend("example.com", limit: 5) # REAL:DOCTEST_OK - documentation/test example
  """
  @spec get_trend(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def get_trend(domain, opts \\ []) do
    {server, opts} = pop_server(opts)
    GenServer.call(server, {:get_trend, domain, opts}, 5_000)
  end

  @doc """
  Calculates unified risk score for a domain.

  This is the primary API for risk calculation, providing a simplified
  interface that returns score, grade, and level with full evidence chain.

  ## Options

  - `:frameworks` - Compliance frameworks to include. Default: `[:nis2, :zkb]`
  - `:include_evidence` - Include full evidence chain. Default: true
  - `:include_recommendations` - Include recommendations. Default: true
  - `:server` - Scorer instance to call. Default: `#{inspect(__MODULE__)}`

  ## Returns

  Returns a map with:
  - `:score` - Normalized risk score (0.0 to 1.0, higher = more risk)
  - `:grade` - Letter grade (A-F)
  - `:level` - Risk level atom
  - `:factors` - Individual factor scores
  - `:evidence_chain` - Full evidence chain (if requested)
  - `:trend` - Trend compared to historical data

  Returns `{:error, {:compliance_assessment_failed, reason}}` in the same cases
  as `assess/2`.

  ## Examples

      {:ok, result} = UnifiedScorer.calculate_risk("example.com") # REAL:DOCTEST_OK - documentation/test example
      # => %{score: 0.35, grade: :C, level: :medium, ...}

      {:ok, result} = UnifiedScorer.calculate_risk("example.com", include_evidence: false) # REAL:DOCTEST_OK - documentation/test example
  """
  @spec calculate_risk(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def calculate_risk(domain, opts \\ []) do
    {server, opts} = pop_server(opts)
    GenServer.call(server, {:calculate_risk, domain, opts}, 60_000)
  end

  @doc """
  Compares risk scores for multiple domains.

  Returns one entry per domain, in order: `%{domain: d, assessment: a}` or
  `%{domain: d, error: reason}`. Accepts the `assess/2` options, including
  `:server`.
  """
  @spec compare([String.t()], keyword()) :: {:ok, [map()]} | {:error, term()}
  def compare(domains, opts \\ []) do
    {server, opts} = pop_server(opts)
    GenServer.call(server, {:compare, domains, opts}, 120_000)
  end

  @doc false
  # Exposes the score-to-grade mapping so its boundaries can be tested exactly.
  # It adds no scoring rule: it reads the same @grade_thresholds as assess/2.
  @spec grade_for_score(score()) :: grade()
  # DECISION:SCORE_OK - test seam over score_to_grade/1, no new decision
  def grade_for_score(score) when is_number(score) do
    {grade, _numeric} = score_to_grade(score)
    grade
  end

  @spec pop_server(keyword()) :: {GenServer.server(), keyword()}
  defp pop_server(opts), do: Keyword.pop(opts, :server, __MODULE__)

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl true
  @spec init(keyword()) :: {:ok, t()} | {:stop, {:invalid_sources, term()}}
  def init(opts) do
    sources = Keyword.get(opts, :sources, Sources)

    if valid_sources?(sources) do
      Logger.info("[UnifiedScorer] Starting with sources #{inspect(sources)}")
      {:ok, %__MODULE__{sources: sources}}
    else
      {:stop, {:invalid_sources, sources}}
    end
  end

  @spec valid_sources?(term()) :: boolean()
  defp valid_sources?(module) when is_atom(module) do
    Code.ensure_loaded?(module) and
      function_exported?(module, :attack_surface, 1) and
      function_exported?(module, :threat_intel, 1) and
      function_exported?(module, :compliance, 2)
  end

  defp valid_sources?(_), do: false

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

  def handle_call({:get_trend, domain, opts}, _from, state) do
    limit = Keyword.get(opts, :limit, 10)
    history = Map.get(state.history, domain, [])

    # History is stored newest first; determine_trend/1 expects chronological
    # order, as do_assessment/3 and do_calculate_risk/3 pass it.
    trend_data = Enum.take(history, limit)
    trend_direction = determine_trend(Enum.reverse(trend_data))

    result = %{
      domain: domain,
      trend: trend_direction,
      data_points: trend_data,
      data_count: length(trend_data),
      period_start: List.last(trend_data)[:timestamp],
      period_end: List.first(trend_data)[:timestamp],
      analysis: analyze_trend(trend_data)
    }

    {:reply, {:ok, result}, state}
  end

  @impl true
  def handle_call({:calculate_risk, domain, opts}, _from, state) do
    :telemetry.execute(
      [:prismatic_perimeter, :risk, :calculate, :start],
      %{system_time: System.system_time()},
      %{domain: domain}
    )

    start_time = System.monotonic_time(:millisecond)

    case do_calculate_risk(domain, opts, state) do
      {:ok, result} ->
        duration = System.monotonic_time(:millisecond) - start_time

        :telemetry.execute(
          [:prismatic_perimeter, :risk, :calculate, :stop],
          %{duration: duration, score: result.score, grade: result.grade},
          %{domain: domain}
        )

        # Store in history
        history_entry = %{
          score: result.score,
          grade: result.grade,
          level: result.level,
          timestamp: DateTime.utc_now()
        }

        new_history =
          update_history(state.history, domain, %{
            score: result.score,
            grade: result.grade,
            assessed_at: DateTime.utc_now()
          })

        {:reply, {:ok, Map.put(result, :history_entry, history_entry)}, %{state | history: new_history}}

      error ->
        {:reply, error, state}
    end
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
  # Risk Calculation Logic
  # ============================================================================

  @spec do_calculate_risk(String.t(), keyword(), map()) :: {:ok, map()} | {:error, term()}
  defp do_calculate_risk(domain, opts, state) do
    include_evidence = Keyword.get(opts, :include_evidence, true)
    include_recommendations = Keyword.get(opts, :include_recommendations, true)
    frameworks = Keyword.get(opts, :frameworks, [:nis2, :zkb])

    with {:ok, surface} <- state.sources.attack_surface(domain),
         {:ok, threat_intel} <- state.sources.threat_intel(domain),
         {:ok, compliance_gaps} <- get_compliance_gaps(state.sources, domain, frameworks) do
      # Build evidence chain
      evidence_chain = build_evidence_chain(domain, surface, threat_intel, compliance_gaps)

      # Calculate factors with evidence
      factors =
        calculate_factors_with_evidence(surface, threat_intel, compliance_gaps, evidence_chain)

      # Calculate total score
      total_score = calculate_total_score(factors)
      {grade, numeric_grade} = score_to_grade(total_score)
      level = score_to_level(total_score)

      # Get trend from history
      trend_data = calculate_trend(state.history, domain)
      trend = determine_trend(trend_data)

      # Generate recommendations if requested
      recommendations =
        if include_recommendations do
          generate_recommendations(factors, compliance_gaps)
        else
          []
        end

      result = %{
        domain: domain,
        assessed_at: DateTime.utc_now(),
        score: total_score,
        grade: grade,
        numeric_grade: numeric_grade,
        level: level,
        factors:
          Enum.map(factors, fn f ->
            %{
              name: f.name,
              score: Float.round(f.score, 3),
              weight: f.weight,
              weighted_score: Float.round(f.weighted_score, 3),
              confidence: Float.round(f.confidence, 3),
              finding_count: length(f.findings)
            }
          end),
        trend: trend,
        trend_data: trend_data,
        recommendations: recommendations,
        next_review: calculate_next_review(level)
      }

      # Add evidence chain if requested
      result =
        if include_evidence do
          {:ok, chain_explanation} = EvidenceChain.explain_all(evidence_chain)
          {:ok, chain_stats} = EvidenceChain.stats(evidence_chain)

          Map.merge(result, %{
            evidence_chain: EvidenceChain.to_map(evidence_chain),
            evidence_summary: chain_stats,
            factor_explanations: chain_explanation
          })
        else
          result
        end

      {:ok, result}
    end
  end

  @spec build_evidence_chain(String.t(), map(), map(), map()) :: EvidenceChain.chain()
  defp build_evidence_chain(domain, surface, threat_intel, compliance_gaps) do
    chain = EvidenceChain.new(domain)

    # Add network security evidence
    chain = add_network_evidence_to_chain(chain, surface)

    # Add application security evidence
    chain = add_app_security_evidence_to_chain(chain, surface)

    # Add patching evidence
    chain = add_patching_evidence_to_chain(chain, surface)

    # Add DNS/email evidence
    chain = add_dns_email_evidence_to_chain(chain, surface)

    # Add threat intelligence evidence
    chain = add_threat_intel_evidence_to_chain(chain, threat_intel)

    # Add compliance evidence
    chain = add_compliance_evidence_to_chain(chain, compliance_gaps)

    # Add cloud security evidence
    chain = add_cloud_evidence_to_chain(chain, surface)

    EvidenceChain.calculate_hash(chain)
  end

  # The evidence path derives its items from the same finding rules as
  # calculate_factors/3 (analyze_service_risk/1, extract_dns_email_findings/1),
  # so calculate_risk/2 and assess/2 score the same input identically.
  @spec add_network_evidence_to_chain(EvidenceChain.chain(), map()) :: EvidenceChain.chain()
  defp add_network_evidence_to_chain(chain, %{services: services}) when is_list(services) do
    evidence_items =
      Enum.flat_map(services, fn service ->
        service
        |> analyze_service_risk()
        |> Enum.map(&service_finding_to_evidence(&1, service))
      end)

    EvidenceChain.add_evidence_batch(chain, :network_security, evidence_items)
  end

  defp add_network_evidence_to_chain(chain, _), do: chain

  @spec service_finding_to_evidence(map(), map()) :: map()
  defp service_finding_to_evidence(finding, service) do
    %{
      source: :service_scan,
      description: service_evidence_description(finding, service),
      severity: finding.severity,
      confidence: if(finding.severity == :critical, do: 0.95, else: 0.90),
      raw_data: service
    }
  end

  # The protocol is named only when the surface recorded one.
  @spec service_evidence_description(map(), map()) :: String.t()
  defp service_evidence_description(finding, %{protocol: protocol}) when not is_nil(protocol),
    do: "#{finding.description} (#{protocol})"

  defp service_evidence_description(finding, _service), do: finding.description

  @spec add_app_security_evidence_to_chain(EvidenceChain.chain(), map()) :: EvidenceChain.chain()
  defp add_app_security_evidence_to_chain(chain, %{vulnerabilities: vulns}) when is_list(vulns) do
    evidence_items =
      vulns
      |> Enum.map(fn vuln ->
        %{
          source: :vulnerability_scan,
          description: Map.get(vuln, :description, "Application vulnerability detected"),
          severity: Map.get(vuln, :severity, :medium),
          confidence: 0.85,
          raw_data: vuln
        }
      end)

    EvidenceChain.add_evidence_batch(chain, :application_security, evidence_items)
  end

  defp add_app_security_evidence_to_chain(chain, _), do: chain

  @spec add_patching_evidence_to_chain(EvidenceChain.chain(), map()) :: EvidenceChain.chain()
  defp add_patching_evidence_to_chain(chain, %{vulnerabilities: vulns}) when is_list(vulns) do
    evidence_items =
      vulns
      |> Enum.filter(fn v -> Map.get(v, :patch_available, false) end)
      |> Enum.map(fn vuln ->
        %{
          source: :patch_analysis,
          description: "Unpatched vulnerability: #{Map.get(vuln, :cve, "Unknown CVE")}",
          severity: Map.get(vuln, :severity, :medium),
          confidence: 0.90,
          raw_data: vuln
        }
      end)

    EvidenceChain.add_evidence_batch(chain, :patching_cadence, evidence_items)
  end

  defp add_patching_evidence_to_chain(chain, _), do: chain

  @spec add_dns_email_evidence_to_chain(EvidenceChain.chain(), map()) :: EvidenceChain.chain()
  defp add_dns_email_evidence_to_chain(chain, surface) do
    evidence_items =
      surface
      |> extract_dns_email_findings()
      |> Enum.map(fn finding ->
        %{
          source: :dns_analysis,
          description: finding.description,
          severity: finding.severity,
          confidence: Map.get(@dns_record_check_confidence, finding.type, 0.85),
          raw_data: finding
        }
      end)

    EvidenceChain.add_evidence_batch(chain, :dns_email_security, evidence_items)
  end

  @spec add_threat_intel_evidence_to_chain(EvidenceChain.chain(), map()) :: EvidenceChain.chain()
  defp add_threat_intel_evidence_to_chain(chain, %{iocs: iocs}) when is_list(iocs) do
    evidence_items =
      Enum.map(iocs, fn ioc ->
        %{
          source: :threat_intelligence,
          description: "IOC match: #{ioc.type} - #{ioc.value}",
          severity: ioc.severity,
          confidence: ioc.confidence,
          corroborating_sources: ioc.sources,
          raw_data: ioc
        }
      end)

    EvidenceChain.add_evidence_batch(chain, :threat_intelligence, evidence_items)
  end

  defp add_threat_intel_evidence_to_chain(chain, _), do: chain

  @spec add_compliance_evidence_to_chain(EvidenceChain.chain(), map()) :: EvidenceChain.chain()
  defp add_compliance_evidence_to_chain(chain, %{gaps: gaps}) when is_list(gaps) do
    evidence_items =
      Enum.map(gaps, fn gap ->
        %{
          source: :compliance_assessment,
          description: Map.get(gap, :description, "Compliance gap identified"),
          severity: Map.get(gap, :severity, :medium),
          confidence: 0.90,
          raw_data: gap
        }
      end)

    EvidenceChain.add_evidence_batch(chain, :compliance, evidence_items)
  end

  defp add_compliance_evidence_to_chain(chain, _), do: chain

  @spec add_cloud_evidence_to_chain(EvidenceChain.chain(), map()) :: EvidenceChain.chain()
  defp add_cloud_evidence_to_chain(chain, %{assets: %{cloud_resources: resources}}) when is_list(resources) do
    evidence_items =
      resources
      |> Enum.filter(&misconfigured?/1)
      |> Enum.map(fn resource ->
        %{
          source: :cloud_security_scan,
          description: "Cloud misconfiguration: #{resource.provider}/#{resource.service}",
          severity: :high,
          confidence: 0.85,
          raw_data: resource
        }
      end)

    EvidenceChain.add_evidence_batch(chain, :cloud_security, evidence_items)
  end

  defp add_cloud_evidence_to_chain(chain, _), do: chain

  @spec calculate_factors_with_evidence(map(), map(), map(), EvidenceChain.chain()) :: [factor()]
  defp calculate_factors_with_evidence(surface, threat_intel, compliance_gaps, evidence_chain) do
    [
      calculate_factor_with_evidence(:network_security, surface, evidence_chain),
      calculate_factor_with_evidence(:application_security, surface, evidence_chain),
      calculate_factor_with_evidence(:patching_cadence, surface, evidence_chain),
      calculate_factor_with_evidence(:dns_email_security, surface, evidence_chain),
      calculate_factor_with_evidence(:threat_intelligence, threat_intel, evidence_chain),
      calculate_factor_with_evidence(:compliance, compliance_gaps, evidence_chain),
      calculate_factor_with_evidence(:cloud_security, surface, evidence_chain)
    ]
  end

  @spec calculate_factor_with_evidence(atom(), map(), EvidenceChain.chain()) :: factor()
  defp calculate_factor_with_evidence(factor_name, _data, evidence_chain) do
    weight = Map.get(@factor_weights, factor_name, 0.1)

    {:ok, evidence_items} = EvidenceChain.get_factor_evidence(evidence_chain, factor_name)

    findings =
      Enum.map(evidence_items, fn item ->
        %{
          type: item.source,
          severity: item.severity,
          description: item.description,
          confidence: item.confidence
        }
      end)

    score = calculate_factor_score(findings)
    confidence = calculate_confidence(findings)

    %{
      name: factor_name,
      score: score,
      weight: weight,
      weighted_score: score * weight,
      findings: findings,
      confidence: confidence
    }
  end

  @spec analyze_trend([map()]) :: map()
  defp analyze_trend([]), do: %{direction: :unknown, change: 0.0, confidence: 0.0}

  defp analyze_trend([_single]) do
    %{direction: :stable, change: 0.0, confidence: 0.3}
  end

  defp analyze_trend(trend_data) when length(trend_data) >= 2 do
    scores = Enum.map(trend_data, & &1.score)
    [latest | rest] = scores

    oldest =
      case rest do
        [] -> latest
        list -> List.last(list)
      end

    change = latest - oldest

    direction =
      cond do
        change < -0.05 -> :improving
        change > 0.05 -> :degrading
        true -> :stable
      end

    # Higher confidence with more data points
    confidence = min(1.0, length(trend_data) * 0.15)

    %{
      direction: direction,
      change: Float.round(change, 3),
      confidence: Float.round(confidence, 2),
      latest_score: latest,
      oldest_score: oldest,
      data_points: length(trend_data)
    }
  end

  # ============================================================================
  # Assessment Logic
  # ============================================================================

  defp do_assessment(domain, opts, state) do
    include_trends = Keyword.get(opts, :include_trends, true)
    frameworks = Keyword.get(opts, :frameworks, [:nis2, :zkb])

    with {:ok, validated_domain} <- validate_domain(domain),
         {:ok, surface} <- state.sources.attack_surface(validated_domain),
         {:ok, threat_intel} <- state.sources.threat_intel(validated_domain),
         {:ok, compliance_gaps} <-
           get_compliance_gaps(state.sources, validated_domain, frameworks) do
      factors = calculate_factors(surface, threat_intel, compliance_gaps)
      evidence = collect_evidence(surface, threat_intel, compliance_gaps)

      total_score = calculate_total_score(factors)
      {grade, numeric_grade} = score_to_grade(total_score)
      level = score_to_level(total_score)

      trend_data =
        if include_trends do
          calculate_trend(state.history, validated_domain)
        else
          []
        end

      trend = determine_trend(trend_data)
      recommendations = generate_recommendations(factors, compliance_gaps)

      assessment = %{
        domain: validated_domain,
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
    end
  end

  # A failed assessment is not zero gaps: it propagates, so the caller never
  # reads an unread compliance posture as perfect compliance. The same holds
  # for an assessment that assessed no framework, or reports a framework as
  # :not_assessed (Compliance.Assessor does so for an unsupported framework):
  # it has no requirements, so it would otherwise yield zero gaps.
  @spec get_compliance_gaps(module(), String.t(), [atom()]) ::
          {:ok, map()} | {:error, {:compliance_assessment_failed, term()}}
  defp get_compliance_gaps(sources, domain, frameworks) do
    with {:ok, assessment} <- sources.compliance(domain, frameworks),
         :ok <- check_frameworks_assessed(assessment) do
      # Extract gaps from non-compliant and partial requirements
      gaps = extract_gaps_from_assessment(assessment)
      findings = extract_findings_from_assessment(assessment)

      {:ok, %{gaps: gaps, findings: findings, assessment: assessment}}
    else
      {:error, reason} ->
        Logger.warning("[UnifiedScorer] Compliance assessment failed: #{inspect(reason)}")
        {:error, {:compliance_assessment_failed, reason}}
    end
  end

  @spec check_frameworks_assessed(map()) :: :ok | {:error, term()}
  defp check_frameworks_assessed(%{frameworks: []}), do: {:error, :no_framework_assessed}

  defp check_frameworks_assessed(%{frameworks: framework_assessments}) when is_list(framework_assessments) do
    case Enum.filter(framework_assessments, &(Map.get(&1, :status) == :not_assessed)) do
      [] ->
        :ok

      unassessed ->
        {:error, {:frameworks_not_assessed, Enum.map(unassessed, &Map.get(&1, :framework_id))}}
    end
  end

  # A Sources implementation may return another shape; reading it as zero gaps
  # would be the same false negative as a failed assessment.
  defp check_frameworks_assessed(_assessment), do: {:error, :malformed_assessment}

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

  defp extract_dns_email_findings(%{dns: dns_data, risk_indicators: risk_indicators}) when is_map(dns_data) do
    findings = []

    # Use risk indicators from DNS discovery
    findings =
      case risk_indicators do
        indicators when is_list(indicators) ->
          Enum.map(indicators, fn indicator ->
            %{
              type: Map.get(indicator, :type, :dns_issue),
              severity: Map.get(indicator, :severity, :medium),
              description: Map.get(indicator, :description, "DNS configuration issue"),
              recommendation: Map.get(indicator, :recommendation)
            }
          end)

        _ ->
          findings
      end

    # Additional DNSSEC check if not in risk_indicators
    findings =
      if not Map.get(dns_data, :dnssec_enabled, false) and
           not Enum.any?(findings, fn f -> f.type == :dnssec_not_enabled end) do
        [
          %{
            type: :dnssec_disabled,
            severity: :medium,
            description: "DNSSEC is not enabled for domain"
          }
          | findings
        ]
      else
        findings
      end

    # Zone transfer vulnerability
    findings =
      if Map.get(dns_data, :zone_transfer_vulnerable, false) and
           not Enum.any?(findings, fn f -> f.type == :zone_transfer_vulnerable end) do
        [
          %{
            type: :zone_transfer_enabled,
            severity: :critical,
            description: "Zone transfer (AXFR) is enabled"
          }
          | findings
        ]
      else
        findings
      end

    findings
  end

  defp extract_dns_email_findings(%{assets: %{domains: _domains}}) do
    # Legacy format without dns data - return empty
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
    |> Enum.filter(&misconfigured?/1)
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

  defp misconfigured?(%{public: true}), do: true
  defp misconfigured?(%{misconfigurations: [_ | _]}), do: true
  defp misconfigured?(_), do: false

  # A service is rated by its port. The protocol is optional: services from
  # AttackSurface.Monitor carry host, port, service and version but no
  # :protocol, and requiring it rated every production service as no risk.
  defp analyze_service_risk(%{port: port}) do
    # High-risk ports
    high_risk_ports = [22, 23, 3389, 445, 135, 139, 21, 5432, 3306, 27_017, 6379]
    critical_ports = [23, 135, 139]

    cond do
      port in critical_ports ->
        [
          %{
            type: :critical_port,
            severity: :critical,
            description: "Critical port exposed: #{port}"
          }
        ]

      port in high_risk_ports ->
        [
          %{
            type: :high_risk_port,
            severity: :high,
            description: "High-risk port exposed: #{port}"
          }
        ]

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
