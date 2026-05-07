# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticPerimeterWeb.Risk.ScoringEngine do
  @moduledoc """
  Evidence-Based Risk Scoring Engine for Prismatic Perimeter MVP.

  Calculates A-F security grades based on multiple risk factors with
  full explainability for each score component. Implements temporal
  analysis for trend detection and provides actionable recommendations.

  ## Scoring Methodology

  The scoring engine evaluates 7 risk domains with weighted contributions:

  | Domain | Weight | Description |
  |--------|--------|-------------|
  | Vulnerability Severity | 25% | CVE CVSS scores, patch availability |
  | Exposure Level | 20% | Open ports, exposed services |
  | Network Security | 15% | Critical port exposure, protocols |
  | DNS/Email Security | 10% | SPF, DKIM, DMARC, DNSSEC |
  | Compliance Gaps | 10% | NIS2/ZKB control failures |
  | Threat Intelligence | 10% | IOC matches, reputation |
  | Historical Context | 10% | Breach history, attack history |

  ## Grade Scale

  | Grade | Score Range | Risk Level | Description |
  |-------|-------------|------------|-------------|
  | A | 850-900 | Minimal | Excellent security posture |
  | B | 750-849 | Low | Good security with minor gaps |
  | C | 600-749 | Medium | Adequate, improvements needed |
  | D | 450-599 | High | Significant concerns |
  | F | 300-449 | Critical | Serious security failures |

  ## Features

  - **Evidence-Based**: Every score backed by concrete findings
  - **Explainable**: Full breakdown of score components
  - **Temporal Trends**: Historical comparison and trend analysis
  - **Property-Based Testing**: Consistent scoring guarantees
  - **CVSS Integration**: Uses industry-standard severity metrics

  ## Usage

      # Calculate risk score for a domain
      {:ok, score} = ScoringEngine.calculate("example.com", assessment_data) # REAL:DOCTEST_OK - documentation/test example

      # Get detailed breakdown
      {:ok, breakdown} = ScoringEngine.explain_score(score)

      # Compare scores over time
      {:ok, trend} = ScoringEngine.calculate_trend(historical_scores)
  """

  require Logger

  @type grade :: :A | :B | :C | :D | :F
  @type risk_level :: :minimal | :low | :medium | :high | :critical

  @type score_result :: %{
          domain: String.t(),
          calculated_at: DateTime.t(),
          grade: grade(),
          numeric_score: non_neg_integer(),
          risk_level: risk_level(),
          factors: [factor_score()],
          evidence_summary: map(),
          recommendations: [String.t()],
          trend: trend_direction(),
          confidence: float()
        }

  @type factor_score :: %{
          name: atom(),
          weight: float(),
          raw_score: float(),
          weighted_score: float(),
          findings_count: non_neg_integer(),
          evidence: [map()],
          explanation: String.t()
        }

  @type trend_direction :: :improving | :stable | :degrading

  @type assessment_data :: %{
          optional(:vulnerabilities) => [map()],
          optional(:services) => [map()],
          optional(:dns) => map(),
          optional(:compliance_gaps) => [map()],
          optional(:threat_intel) => map(),
          optional(:breach_history) => [map()],
          optional(:risk_indicators) => [map()]
        }

  # Factor weights (must sum to 1.0)
  @factor_weights %{
    vulnerability_severity: 0.25,
    exposure_level: 0.20,
    network_security: 0.15,
    dns_email_security: 0.10,
    compliance_gaps: 0.10,
    threat_intelligence: 0.10,
    historical_context: 0.10
  }

  # Grade thresholds (score 0-1000)
  @grade_thresholds [
    {850, :A, :minimal},
    {750, :B, :low},
    {600, :C, :medium},
    {450, :D, :high},
    {0, :F, :critical}
  ]

  # High-risk ports
  @critical_ports [22, 23, 3389, 445, 135, 139]
  @high_risk_ports [21, 5432, 3306, 27_017, 6379, 11_211, 9200]
  @moderate_risk_ports [8080, 8443, 5900, 5901]

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Calculates risk score for a domain based on assessment data.

  ## Parameters

  - `domain` - The domain being assessed
  - `assessment_data` - Map containing vulnerability, exposure, and compliance data

  ## Returns

  `{:ok, score_result}` with full breakdown and recommendations

  ## Examples

      {:ok, score} = ScoringEngine.calculate("example.com", %{ # REAL:DOCTEST_OK - documentation/test example
        vulnerabilities: [%{cve: "CVE-2024-1234", cvss: 9.8}],
        services: [%{port: 22, state: :open}],
        dns: %{dnssec_enabled: false, spf_valid: true}
      })
  """
  @spec calculate(String.t(), assessment_data()) :: {:ok, score_result()} | {:error, term()}
  def calculate(domain, assessment_data) when is_binary(domain) and is_map(assessment_data) do
    Logger.debug("[ScoringEngine] Calculating score for #{domain}")

    # Calculate each factor score
    factors = [
      calculate_vulnerability_factor(assessment_data),
      calculate_exposure_factor(assessment_data),
      calculate_network_security_factor(assessment_data),
      calculate_dns_email_factor(assessment_data),
      calculate_compliance_factor(assessment_data),
      calculate_threat_intel_factor(assessment_data),
      calculate_historical_factor(assessment_data)
    ]

    # Calculate total weighted score (0-1000 scale)
    total_weighted = Enum.reduce(factors, 0.0, fn f, acc -> acc + f.weighted_score end)
    numeric_score = round(total_weighted * 1000)

    # Determine grade and risk level
    {grade, risk_level} = score_to_grade(numeric_score)

    # Calculate confidence based on evidence quantity
    confidence = calculate_confidence(factors)

    # Generate recommendations
    recommendations = generate_recommendations(factors)

    # Build evidence summary
    evidence_summary = build_evidence_summary(factors)

    result = %{
      domain: domain,
      calculated_at: DateTime.utc_now() |> DateTime.truncate(:second),
      grade: grade,
      numeric_score: numeric_score,
      risk_level: risk_level,
      factors: factors,
      evidence_summary: evidence_summary,
      recommendations: recommendations,
      trend: :stable,
      confidence: confidence
    }

    Logger.info(
      "[ScoringEngine] Score calculated for #{domain}: " <>
        "Grade #{grade} (#{numeric_score}/1000), Risk Level: #{risk_level}"
    )

    {:ok, result}
  end

  def calculate(_domain, _data), do: {:error, :invalid_input}

  @doc """
  Provides detailed explanation for a score result.
  """
  @spec explain_score(score_result()) :: {:ok, map()}
  def explain_score(score_result) do
    explanation = %{
      summary: build_summary_explanation(score_result),
      grade_explanation: explain_grade(score_result.grade, score_result.numeric_score),
      factor_explanations:
        Enum.map(score_result.factors, fn f ->
          %{
            factor: f.name,
            contribution: "#{round(f.weighted_score * 100)}%",
            explanation: f.explanation,
            evidence_count: f.findings_count
          }
        end),
      top_risk_factors: identify_top_risk_factors(score_result.factors),
      improvement_potential: calculate_improvement_potential(score_result)
    }

    {:ok, explanation}
  end

  @doc """
  Calculates trend from historical scores.
  """
  @spec calculate_trend([score_result()]) :: {:ok, map()}
  def calculate_trend([]), do: {:ok, %{direction: :stable, change: 0, confidence: 0.0}}
  def calculate_trend([_single]), do: {:ok, %{direction: :stable, change: 0, confidence: 0.3}}

  def calculate_trend(scores) when is_list(scores) do
    sorted = Enum.sort_by(scores, & &1.calculated_at, DateTime)

    [oldest | _rest] = sorted
    latest = List.last(sorted)

    change = latest.numeric_score - oldest.numeric_score

    direction =
      cond do
        change > 50 -> :improving
        change < -50 -> :degrading
        true -> :stable
      end

    confidence = min(1.0, length(scores) * 0.15)

    {:ok,
     %{
       direction: direction,
       change: change,
       oldest_score: oldest.numeric_score,
       latest_score: latest.numeric_score,
       period_days: DateTime.diff(latest.calculated_at, oldest.calculated_at, :day),
       confidence: Float.round(confidence, 2)
     }}
  end

  @doc """
  Calculates score from discovered assets and risk indicators.

  This is a convenience function that builds assessment_data from
  the output of AssetDiscovery and other perimeter modules.
  """
  @spec calculate_from_discovery(String.t(), map()) :: {:ok, score_result()} | {:error, term()}
  def calculate_from_discovery(domain, discovery_result) do
    assessment_data = %{
      vulnerabilities: Map.get(discovery_result, :vulnerabilities, []),
      services: extract_services_from_discovery(discovery_result),
      dns: Map.get(discovery_result, :dns, %{}),
      risk_indicators: Map.get(discovery_result, :risk_indicators, []),
      threat_intel: Map.get(discovery_result, :threat_intel, %{}),
      compliance_gaps: Map.get(discovery_result, :compliance_gaps, [])
    }

    calculate(domain, assessment_data)
  end

  # ============================================================================
  # Factor Calculations
  # ============================================================================

  @spec calculate_vulnerability_factor(assessment_data()) :: factor_score()
  defp calculate_vulnerability_factor(data) do
    vulns = Map.get(data, :vulnerabilities, [])
    weight = @factor_weights.vulnerability_severity

    if Enum.empty?(vulns) do
      build_factor(:vulnerability_severity, weight, 1.0, 0, [], "No vulnerabilities detected")
    else
      # Score based on CVSS severity distribution
      critical_count = count_by_severity(vulns, :critical)
      high_count = count_by_severity(vulns, :high)
      medium_count = count_by_severity(vulns, :medium)
      low_count = count_by_severity(vulns, :low)

      # Penalty calculation (more severe = lower score)
      penalty =
        critical_count * 0.15 +
          high_count * 0.08 +
          medium_count * 0.03 +
          low_count * 0.01

      raw_score = max(0.0, 1.0 - min(penalty, 1.0))

      evidence =
        Enum.map(vulns, fn v ->
          %{
            cve: Map.get(v, :id) || Map.get(v, :cve),
            severity: Map.get(v, :severity, :unknown),
            cvss: Map.get(v, :cvss)
          }
        end)

      explanation =
        "#{length(vulns)} vulnerabilities: " <>
          "#{critical_count} critical, #{high_count} high, #{medium_count} medium, #{low_count} low"

      build_factor(:vulnerability_severity, weight, raw_score, length(vulns), evidence, explanation)
    end
  end

  @spec calculate_exposure_factor(assessment_data()) :: factor_score()
  defp calculate_exposure_factor(data) do
    services = Map.get(data, :services, [])
    weight = @factor_weights.exposure_level

    if Enum.empty?(services) do
      build_factor(:exposure_level, weight, 1.0, 0, [], "No exposed services detected")
    else
      open_services = Enum.filter(services, fn s -> Map.get(s, :state) == :open end)
      open_count = length(open_services)

      # More open ports = more exposure = lower score
      exposure_penalty = min(1.0, open_count * 0.05)
      raw_score = max(0.0, 1.0 - exposure_penalty)

      evidence =
        Enum.take(open_services, 10)
        |> Enum.map(fn s ->
          %{
            port: Map.get(s, :port),
            service: Map.get(s, :service),
            protocol: Map.get(s, :protocol, "tcp")
          }
        end)

      explanation = "#{open_count} open ports/services detected"

      build_factor(:exposure_level, weight, raw_score, open_count, evidence, explanation)
    end
  end

  @spec calculate_network_security_factor(assessment_data()) :: factor_score()
  defp calculate_network_security_factor(data) do
    services = Map.get(data, :services, [])
    risk_indicators = Map.get(data, :risk_indicators, [])
    weight = @factor_weights.network_security

    open_ports =
      services
      |> Enum.filter(fn s -> Map.get(s, :state) == :open end)
      |> Enum.map(fn s -> Map.get(s, :port) end)
      |> Enum.filter(&is_integer/1)

    # Check for critical/high-risk port exposure
    critical_exposed = Enum.count(open_ports, &(&1 in @critical_ports))
    high_risk_exposed = Enum.count(open_ports, &(&1 in @high_risk_ports))
    moderate_exposed = Enum.count(open_ports, &(&1 in @moderate_risk_ports))

    # Network-related risk indicators
    network_risks =
      Enum.filter(risk_indicators, fn r ->
        Map.get(r, :type) in [:zone_transfer_vulnerable, :exposed_critical_service]
      end)

    penalty =
      critical_exposed * 0.20 +
        high_risk_exposed * 0.10 +
        moderate_exposed * 0.05 +
        length(network_risks) * 0.15

    raw_score = max(0.0, 1.0 - min(penalty, 1.0))

    findings_count = critical_exposed + high_risk_exposed + moderate_exposed + length(network_risks)

    evidence =
      build_network_evidence(open_ports, network_risks)

    explanation =
      "#{critical_exposed} critical ports, #{high_risk_exposed} high-risk ports, " <>
        "#{length(network_risks)} network security issues"

    build_factor(:network_security, weight, raw_score, findings_count, evidence, explanation)
  end

  @spec calculate_dns_email_factor(assessment_data()) :: factor_score()
  defp calculate_dns_email_factor(data) do
    dns = Map.get(data, :dns, %{})
    risk_indicators = Map.get(data, :risk_indicators, [])
    weight = @factor_weights.dns_email_security

    # Check DNS/email security controls
    dnssec_enabled = Map.get(dns, :dnssec_enabled, false)
    zone_transfer_vuln = Map.get(dns, :zone_transfer_vulnerable, false)

    # Check for SPF, DKIM, DMARC in TXT records
    txt_records = Map.get(dns, :txt_records, [])
    has_spf = Enum.any?(txt_records, &String.contains?(String.downcase(&1), "v=spf1"))
    has_dmarc = Enum.any?(txt_records, &String.contains?(String.downcase(&1), "v=dmarc"))

    # DNS-related risk indicators
    dns_risks =
      Enum.filter(risk_indicators, fn r ->
        Map.get(r, :type) in [:dnssec_not_enabled, :missing_spf, :missing_dmarc, :zone_transfer_vulnerable]
      end)

    # Calculate score (1.0 = all controls in place)
    controls_present =
      [dnssec_enabled, not zone_transfer_vuln, has_spf, has_dmarc]
      |> Enum.count(& &1)

    raw_score = controls_present / 4.0

    evidence = [
      %{control: :dnssec, present: dnssec_enabled},
      %{control: :spf, present: has_spf},
      %{control: :dmarc, present: has_dmarc},
      %{control: :zone_transfer_protected, present: not zone_transfer_vuln}
    ]

    missing_controls =
      evidence
      |> Enum.reject(& &1.present)
      |> Enum.map(& &1.control)
      |> Enum.join(", ")

    explanation =
      if missing_controls == "" do
        "All DNS/email security controls in place"
      else
        "Missing controls: #{missing_controls}"
      end

    findings_count = 4 - controls_present + length(dns_risks)

    build_factor(:dns_email_security, weight, raw_score, findings_count, evidence, explanation)
  end

  @spec calculate_compliance_factor(assessment_data()) :: factor_score()
  defp calculate_compliance_factor(data) do
    gaps = Map.get(data, :compliance_gaps, [])
    weight = @factor_weights.compliance_gaps

    if Enum.empty?(gaps) do
      build_factor(:compliance_gaps, weight, 1.0, 0, [], "No compliance gaps identified")
    else
      # Score based on gap severity
      critical_gaps = count_compliance_gaps(gaps, :critical)
      high_gaps = count_compliance_gaps(gaps, :high)
      medium_gaps = count_compliance_gaps(gaps, :medium)

      penalty = critical_gaps * 0.20 + high_gaps * 0.10 + medium_gaps * 0.05
      raw_score = max(0.0, 1.0 - min(penalty, 1.0))

      evidence =
        Enum.take(gaps, 10)
        |> Enum.map(fn g ->
          %{
            framework: Map.get(g, :framework),
            requirement: Map.get(g, :name) || Map.get(g, :id),
            severity: Map.get(g, :severity, :medium)
          }
        end)

      explanation =
        "#{length(gaps)} compliance gaps: #{critical_gaps} critical, #{high_gaps} high, #{medium_gaps} medium"

      build_factor(:compliance_gaps, weight, raw_score, length(gaps), evidence, explanation)
    end
  end

  @spec calculate_threat_intel_factor(assessment_data()) :: factor_score()
  defp calculate_threat_intel_factor(data) do
    threat_intel = Map.get(data, :threat_intel, %{})
    weight = @factor_weights.threat_intelligence

    iocs = Map.get(threat_intel, :iocs, [])
    reputation = Map.get(threat_intel, :reputation, %{})

    if Enum.empty?(iocs) and map_size(reputation) == 0 do
      build_factor(:threat_intelligence, weight, 1.0, 0, [], "No threat intelligence matches")
    else
      # Score based on IOC severity and count
      critical_iocs = Enum.count(iocs, fn i -> Map.get(i, :severity) == :critical end)
      high_iocs = Enum.count(iocs, fn i -> Map.get(i, :severity) == :high end)

      # Reputation score impact
      rep_score = Map.get(reputation, :combined_score, 0)
      rep_penalty = rep_score / 100.0 * 0.5

      ioc_penalty = critical_iocs * 0.15 + high_iocs * 0.08
      total_penalty = ioc_penalty + rep_penalty

      raw_score = max(0.0, 1.0 - min(total_penalty, 1.0))

      evidence =
        Enum.take(iocs, 5)
        |> Enum.map(fn i ->
          %{
            type: Map.get(i, :type),
            severity: Map.get(i, :severity),
            sources: Map.get(i, :sources, [])
          }
        end)

      explanation =
        "#{length(iocs)} IOC matches (#{critical_iocs} critical, #{high_iocs} high), " <>
          "reputation score: #{rep_score}"

      build_factor(:threat_intelligence, weight, raw_score, length(iocs), evidence, explanation)
    end
  end

  @spec calculate_historical_factor(assessment_data()) :: factor_score()
  defp calculate_historical_factor(data) do
    breach_history = Map.get(data, :breach_history, [])
    weight = @factor_weights.historical_context

    if Enum.empty?(breach_history) do
      build_factor(:historical_context, weight, 1.0, 0, [], "No breach history found")
    else
      # Recent breaches impact more
      now = DateTime.utc_now()

      recent_breaches =
        Enum.count(breach_history, fn b ->
          case Map.get(b, :date) do
            %DateTime{} = date -> DateTime.diff(now, date, :day) < 365
            _ -> false
          end
        end)

      older_breaches = length(breach_history) - recent_breaches

      penalty = recent_breaches * 0.20 + older_breaches * 0.05
      raw_score = max(0.0, 1.0 - min(penalty, 1.0))

      evidence =
        Enum.take(breach_history, 5)
        |> Enum.map(fn b ->
          %{
            date: Map.get(b, :date),
            type: Map.get(b, :type),
            records_affected: Map.get(b, :records_affected)
          }
        end)

      explanation = "#{length(breach_history)} breaches in history (#{recent_breaches} in last year)"

      build_factor(:historical_context, weight, raw_score, length(breach_history), evidence, explanation)
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  @spec build_factor(atom(), float(), float(), non_neg_integer(), [map()], String.t()) ::
          factor_score()
  defp build_factor(name, weight, raw_score, findings_count, evidence, explanation) do
    %{
      name: name,
      weight: weight,
      raw_score: Float.round(raw_score, 3),
      weighted_score: Float.round(raw_score * weight, 4),
      findings_count: findings_count,
      evidence: evidence,
      explanation: explanation
    }
  end

  @spec count_by_severity([map()], atom()) :: non_neg_integer()
  defp count_by_severity(items, severity) do
    Enum.count(items, fn item ->
      item_severity = Map.get(item, :severity, :unknown)
      item_severity == severity
    end)
  end

  @spec count_compliance_gaps([map()], atom()) :: non_neg_integer()
  defp count_compliance_gaps(gaps, severity) do
    Enum.count(gaps, fn gap ->
      gap_severity = Map.get(gap, :severity, :medium)
      gap_severity == severity
    end)
  end

  @spec build_network_evidence([integer()], [map()]) :: [map()]
  defp build_network_evidence(open_ports, network_risks) do
    port_evidence =
      open_ports
      |> Enum.filter(&(&1 in (@critical_ports ++ @high_risk_ports)))
      |> Enum.take(5)
      |> Enum.map(fn port ->
        risk_level = if port in @critical_ports, do: :critical, else: :high

        %{
          type: :exposed_port,
          port: port,
          risk_level: risk_level
        }
      end)

    risk_evidence =
      Enum.map(network_risks, fn r ->
        %{
          type: Map.get(r, :type),
          severity: Map.get(r, :severity),
          description: Map.get(r, :description)
        }
      end)

    port_evidence ++ risk_evidence
  end

  @spec extract_services_from_discovery(map()) :: [map()]
  defp extract_services_from_discovery(discovery_result) do
    # Handle different discovery result formats
    cond do
      Map.has_key?(discovery_result, :assets) and Map.has_key?(discovery_result.assets, :services) ->
        discovery_result.assets.services
        |> Enum.map(fn s ->
          %{
            port: Map.get(s, :port) || get_in(s, [:metadata, :port]),
            service: Map.get(s, :service) || get_in(s, [:metadata, :product]),
            state: :open
          }
        end)

      Map.has_key?(discovery_result, :services) ->
        discovery_result.services

      Map.has_key?(discovery_result, :ports) ->
        Map.get(discovery_result.ports, :open_ports, [])
        |> Enum.map(fn p ->
          %{
            port: Map.get(p, :port),
            service: Map.get(p, :service),
            state: Map.get(p, :state, :open)
          }
        end)

      true ->
        []
    end
  end

  @spec score_to_grade(non_neg_integer()) :: {grade(), risk_level()}
  defp score_to_grade(numeric_score) do
    @grade_thresholds
    |> Enum.find(fn {threshold, _grade, _level} ->
      numeric_score >= threshold
    end)
    |> case do
      {_threshold, grade, level} -> {grade, level}
      nil -> {:F, :critical}
    end
  end

  @spec calculate_confidence([factor_score()]) :: float()
  defp calculate_confidence(factors) do
    total_findings = Enum.reduce(factors, 0, fn f, acc -> acc + f.findings_count end)

    # More findings = higher confidence (up to 1.0)
    base_confidence = 0.5
    finding_bonus = min(0.5, total_findings * 0.02)

    Float.round(base_confidence + finding_bonus, 2)
  end

  @spec generate_recommendations([factor_score()]) :: [String.t()]
  defp generate_recommendations(factors) do
    factors
    |> Enum.filter(fn f -> f.raw_score < 0.7 end)
    |> Enum.sort_by(fn f -> f.raw_score end)
    |> Enum.take(5)
    |> Enum.map(&factor_to_recommendation/1)
  end

  @spec factor_to_recommendation(factor_score()) :: String.t()
  defp factor_to_recommendation(%{name: :vulnerability_severity, raw_score: score}) when score < 0.5 do
    "CRITICAL: Address critical and high-severity vulnerabilities immediately. Implement patch management."
  end

  defp factor_to_recommendation(%{name: :vulnerability_severity}) do
    "Review and remediate identified vulnerabilities. Prioritize by CVSS score."
  end

  defp factor_to_recommendation(%{name: :exposure_level, raw_score: score}) when score < 0.5 do
    "HIGH: Reduce attack surface by closing unnecessary ports and services."
  end

  defp factor_to_recommendation(%{name: :exposure_level}) do
    "Review exposed services and restrict access where possible."
  end

  defp factor_to_recommendation(%{name: :network_security, raw_score: score}) when score < 0.5 do
    "CRITICAL: Critical ports exposed. Implement firewall rules and network segmentation."
  end

  defp factor_to_recommendation(%{name: :network_security}) do
    "Review network security configuration. Consider restricting SSH, RDP, and database access."
  end

  defp factor_to_recommendation(%{name: :dns_email_security}) do
    "Implement missing DNS/email security controls (DNSSEC, SPF, DKIM, DMARC)."
  end

  defp factor_to_recommendation(%{name: :compliance_gaps, raw_score: score}) when score < 0.5 do
    "HIGH: Address critical compliance gaps. Review NIS2/ZKB requirements."
  end

  defp factor_to_recommendation(%{name: :compliance_gaps}) do
    "Address identified compliance gaps to meet regulatory requirements."
  end

  defp factor_to_recommendation(%{name: :threat_intelligence}) do
    "Investigate IOC matches. Block known malicious indicators at perimeter."
  end

  defp factor_to_recommendation(%{name: :historical_context}) do
    "Review breach history and ensure previous vulnerabilities have been fully remediated."
  end

  defp factor_to_recommendation(_factor) do
    "Review and address identified security issues."
  end

  @spec build_evidence_summary([factor_score()]) :: map()
  defp build_evidence_summary(factors) do
    total_findings = Enum.reduce(factors, 0, fn f, acc -> acc + f.findings_count end)

    critical_factors =
      factors
      |> Enum.filter(fn f -> f.raw_score < 0.5 end)
      |> Enum.map(& &1.name)

    %{
      total_findings: total_findings,
      factors_assessed: length(factors),
      critical_factors: critical_factors,
      strongest_factor: Enum.max_by(factors, & &1.raw_score).name,
      weakest_factor: Enum.min_by(factors, & &1.raw_score).name
    }
  end

  @spec build_summary_explanation(score_result()) :: String.t()
  defp build_summary_explanation(score_result) do
    "#{score_result.domain} received a #{score_result.grade} grade (#{score_result.numeric_score}/1000) " <>
      "with #{score_result.risk_level} risk level. " <>
      "Assessment based on #{score_result.evidence_summary.total_findings} findings across " <>
      "#{score_result.evidence_summary.factors_assessed} security domains."
  end

  @spec explain_grade(grade(), non_neg_integer()) :: String.t()
  defp explain_grade(:A, score),
    do: "Grade A (#{score}): Excellent security posture with minimal risk."

  defp explain_grade(:B, score),
    do: "Grade B (#{score}): Good security with minor improvements needed."

  defp explain_grade(:C, score),
    do: "Grade C (#{score}): Adequate security but significant improvements recommended."

  defp explain_grade(:D, score),
    do: "Grade D (#{score}): Below average security with high risk exposure."

  defp explain_grade(:F, score),
    do: "Grade F (#{score}): Critical security failures requiring immediate attention."

  @spec identify_top_risk_factors([factor_score()]) :: [map()]
  defp identify_top_risk_factors(factors) do
    factors
    |> Enum.sort_by(& &1.raw_score)
    |> Enum.take(3)
    |> Enum.map(fn f ->
      %{
        factor: f.name,
        score: f.raw_score,
        impact: calculate_impact(f),
        priority: prioritize_factor(f)
      }
    end)
  end

  @spec calculate_impact(factor_score()) :: atom()
  defp calculate_impact(%{raw_score: score}) when score < 0.3, do: :critical
  defp calculate_impact(%{raw_score: score}) when score < 0.5, do: :high
  defp calculate_impact(%{raw_score: score}) when score < 0.7, do: :medium
  defp calculate_impact(_), do: :low

  @spec prioritize_factor(factor_score()) :: integer()
  defp prioritize_factor(%{name: :vulnerability_severity, raw_score: s}) when s < 0.5, do: 1
  defp prioritize_factor(%{name: :network_security, raw_score: s}) when s < 0.5, do: 2
  defp prioritize_factor(%{name: :exposure_level, raw_score: s}) when s < 0.5, do: 3
  defp prioritize_factor(%{raw_score: s}) when s < 0.5, do: 4
  defp prioritize_factor(_), do: 5

  @spec calculate_improvement_potential(score_result()) :: map()
  defp calculate_improvement_potential(score_result) do
    # Calculate potential score if worst factors were improved
    improvable_factors =
      score_result.factors
      |> Enum.filter(fn f -> f.raw_score < 0.8 end)
      |> Enum.sort_by(fn f -> f.weighted_score end)

    potential_improvement =
      improvable_factors
      |> Enum.take(3)
      |> Enum.reduce(0.0, fn f, acc ->
        improvement = (0.9 - f.raw_score) * f.weight
        acc + improvement
      end)

    potential_new_score = score_result.numeric_score + round(potential_improvement * 1000)
    {potential_grade, _} = score_to_grade(potential_new_score)

    # Ensure potential_score >= current_score (edge case: current > 900 but cap is 900)
    capped_potential = min(900, potential_new_score)
    final_potential = max(score_result.numeric_score, capped_potential)

    %{
      current_score: score_result.numeric_score,
      potential_score: final_potential,
      potential_grade: potential_grade,
      improvement_actions: length(improvable_factors),
      estimated_effort: estimate_effort(improvable_factors)
    }
  end

  @spec estimate_effort([factor_score()]) :: atom()
  defp estimate_effort([]), do: :none

  defp estimate_effort(factors) do
    avg_score = Enum.reduce(factors, 0.0, fn f, acc -> acc + f.raw_score end) / length(factors)

    cond do
      avg_score < 0.3 -> :high
      avg_score < 0.5 -> :medium
      true -> :low
    end
  end
end
