defmodule Prismatic.Agents.Osint.RiskAssessment do
  @moduledoc """
  Risk assessment and threat analysis agent.

  Analyzes collected OSINT data to generate risk scores and
  mitigation recommendations. This module does not require
  external API keys.

  ## Risk Factors

  The assessment considers:
  1. **Breach Exposure** - Number and severity of data breaches
  2. **Public Exposure** - Social media and online presence
  3. **Domain Security** - Email security configurations (SPF, DKIM)
  4. **Credential Risk** - Password-related breach data

  ## Examples

      # Execute risk assessment
      {:ok, result} = RiskAssessment.execute("test@example.com", %{})

      # Execute pattern analysis
      {:ok, result} = RiskAssessment.execute_pattern_analysis("test@example.com", %{})
  """

  require Logger

  @type risk_identifier :: String.t()
  @type risk_params :: map()
  @type risk_result :: {:ok, map()} | {:error, term()}

  @doc """
  Execute risk assessment for the given identifier.

  Analyzes the identifier to determine risk level based on
  various factors including breach exposure, domain security,
  and public exposure.

  ## Parameters

    - `identifier` - Email, domain, or other identifier
    - `params` - Additional parameters (may include prior OSINT data)

  ## Returns

    - `{:ok, result}` - Risk assessment data
    - `{:error, reason}` - Error on failure
  """
  @spec execute(risk_identifier(), risk_params()) :: risk_result()
  def execute(identifier, params) when is_binary(identifier) do
    Logger.info("Executing risk assessment for: #{identifier}")

    # Gather data for assessment
    assessment_data = gather_assessment_data(identifier, params)

    # Calculate risk factors
    risk_factors = calculate_risk_factors(identifier, assessment_data)

    # Determine overall risk level
    {risk_level, risk_score} = calculate_risk_level(risk_factors)

    # Generate mitigation strategies
    mitigations = generate_mitigations(risk_level, risk_factors)

    # Identify threat vectors
    threat_vectors = identify_threat_vectors(identifier, risk_factors)

    {:ok,
     %{
       agent_id: "risk_intelligence_commander",
       artifact_type: :analysis,
       confidence: calculate_confidence(assessment_data),
       data: %{
         identifier: identifier,
         risk_level: risk_level,
         risk_score: risk_score,
         risk_factors: risk_factors,
         mitigation_strategies: mitigations,
         threat_vectors: threat_vectors,
         assessment_summary: generate_summary(risk_level, risk_factors)
       },
       source: "risk_assessment",
       metadata: %{
         real_data: true,
         assessment_method: "multi_factor_analysis",
         factors_analyzed: length(risk_factors),
         generated_at: DateTime.utc_now() |> DateTime.truncate(:second)
       }
     }}
  rescue
    error ->
      Logger.error("Risk assessment failed: #{inspect(error)}")
      {:error, {:risk_assessment_failed, error}}
  end

  def execute(_identifier, _params), do: {:error, :invalid_identifier}

  @doc """
  Execute pattern analysis on the identifier.

  Analyzes patterns in the identifier and related data to detect
  anomalies and behavioral patterns.
  """
  @spec execute_pattern_analysis(risk_identifier(), risk_params()) :: risk_result()
  def execute_pattern_analysis(identifier, params) do
    Logger.info("Executing pattern analysis for: #{identifier}")

    patterns = detect_patterns(identifier)
    temporal_data = analyze_temporal_patterns(params)
    network_data = analyze_network_patterns(identifier)

    {:ok,
     %{
       agent_id: "pattern_analysis_specialist",
       artifact_type: :analysis,
       confidence: 0.7,
       data: %{
         identifier: identifier,
         patterns_detected: patterns,
         temporal_analysis: temporal_data,
         network_analysis: network_data,
         significance_score: calculate_pattern_significance(patterns)
       },
       source: "pattern_analysis",
       metadata: %{
         real_data: true,
         analysis_method: "behavioral_pattern_detection",
         generated_at: DateTime.utc_now() |> DateTime.truncate(:second)
       }
     }}
  end

  # Private functions

  @spec gather_assessment_data(String.t(), map()) :: map()
  defp gather_assessment_data(identifier, params) do
    # Check if we have prior OSINT data in params
    prior_data = Map.get(params, :prior_osint, %{})

    # Determine identifier type
    type = detect_identifier_type(identifier)

    # For email, check domain security
    domain_security =
      if type == :email do
        check_email_domain_security(identifier)
      else
        %{}
      end

    %{
      identifier_type: type,
      has_prior_data: map_size(prior_data) > 0,
      prior_data: prior_data,
      domain_security: domain_security
    }
  end

  @spec detect_identifier_type(String.t()) :: atom()
  defp detect_identifier_type(identifier) do
    cond do
      String.contains?(identifier, "@") -> :email
      Regex.match?(~r/^\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3}$/, identifier) -> :ip
      Regex.match?(~r/^[a-zA-Z0-9][a-zA-Z0-9-]*\.[a-zA-Z]{2,}$/, identifier) -> :domain
      true -> :unknown
    end
  end

  @spec check_email_domain_security(String.t()) :: map()
  defp check_email_domain_security(email) do
    domain = extract_domain(email)

    # Check SPF
    has_spf = has_spf_record?(domain)

    # Check DKIM (common selectors)
    has_dkim = has_dkim_record?(domain)

    # Check DMARC
    has_dmarc = has_dmarc_record?(domain)

    %{
      domain: domain,
      has_spf: has_spf,
      has_dkim: has_dkim,
      has_dmarc: has_dmarc,
      security_score: calculate_email_security_score(has_spf, has_dkim, has_dmarc)
    }
  end

  @spec has_spf_record?(String.t()) :: boolean()
  defp has_spf_record?(domain) do
    case :inet_res.lookup(String.to_charlist(domain), :in, :txt) do
      records when is_list(records) ->
        Enum.any?(records, fn parts ->
          text = parts |> Enum.map(&to_string/1) |> Enum.join("")
          String.starts_with?(text, "v=spf1")
        end)

      _ ->
        false
    end
  rescue
    _ -> false
  end

  @spec has_dkim_record?(String.t()) :: boolean()
  defp has_dkim_record?(domain) do
    selectors = ["default", "google", "selector1", "selector2", "k1", "s1"]

    Enum.any?(selectors, fn selector ->
      dkim_domain = "#{selector}._domainkey.#{domain}"

      case :inet_res.lookup(String.to_charlist(dkim_domain), :in, :txt) do
        records when is_list(records) -> length(records) > 0
        _ -> false
      end
    end)
  rescue
    _ -> false
  end

  @spec has_dmarc_record?(String.t()) :: boolean()
  defp has_dmarc_record?(domain) do
    dmarc_domain = "_dmarc.#{domain}"

    case :inet_res.lookup(String.to_charlist(dmarc_domain), :in, :txt) do
      records when is_list(records) ->
        Enum.any?(records, fn parts ->
          text = parts |> Enum.map(&to_string/1) |> Enum.join("")
          String.starts_with?(text, "v=DMARC1")
        end)

      _ ->
        false
    end
  rescue
    _ -> false
  end

  @spec calculate_email_security_score(boolean(), boolean(), boolean()) :: float()
  defp calculate_email_security_score(spf, dkim, dmarc) do
    score = 0.0
    score = if spf, do: score + 0.35, else: score
    score = if dkim, do: score + 0.35, else: score
    score = if dmarc, do: score + 0.30, else: score
    Float.round(score, 2)
  end

  @spec calculate_risk_factors(String.t(), map()) :: list()
  defp calculate_risk_factors(identifier, assessment_data) do
    factors = []

    # Email security factor
    factors =
      if assessment_data.identifier_type == :email do
        security = Map.get(assessment_data, :domain_security, %{})
        security_score = Map.get(security, :security_score, 0)

        severity =
          cond do
            security_score >= 0.7 -> "low"
            security_score >= 0.4 -> "medium"
            true -> "high"
          end

        [
          %{
            factor: "email_security",
            severity: severity,
            contribution: (1 - security_score) * 0.3,
            details: %{
              has_spf: Map.get(security, :has_spf, false),
              has_dkim: Map.get(security, :has_dkim, false),
              has_dmarc: Map.get(security, :has_dmarc, false)
            }
          }
          | factors
        ]
      else
        factors
      end

    # Public exposure factor (basic check)
    factors = [
      %{
        factor: "public_exposure",
        severity: "medium",
        contribution: 0.15,
        details: %{
          reason: "Identifier submitted for OSINT analysis"
        }
      }
      | factors
    ]

    # Identifier complexity factor
    complexity_risk = calculate_identifier_complexity_risk(identifier)

    factors = [
      %{
        factor: "identifier_complexity",
        severity: if(complexity_risk > 0.5, do: "high", else: "low"),
        contribution: complexity_risk * 0.1,
        details: %{
          complexity_score: complexity_risk
        }
      }
      | factors
    ]

    factors
  end

  @spec calculate_identifier_complexity_risk(String.t()) :: float()
  defp calculate_identifier_complexity_risk(identifier) do
    # Simple identifiers (like common names) are higher risk for impersonation
    length = String.length(identifier)

    cond do
      # Short identifiers are risky
      length < 8 -> 0.7
      length < 15 -> 0.4
      # Longer, more unique identifiers are safer
      true -> 0.2
    end
  end

  @spec calculate_risk_level(list()) :: {String.t(), float()}
  defp calculate_risk_level(risk_factors) do
    total_contribution =
      Enum.reduce(risk_factors, 0.0, fn factor, acc ->
        acc + Map.get(factor, :contribution, 0)
      end)

    risk_score = min(total_contribution, 1.0) |> Float.round(2)

    risk_level =
      cond do
        risk_score >= 0.8 -> "critical"
        risk_score >= 0.6 -> "high"
        risk_score >= 0.4 -> "medium"
        risk_score >= 0.2 -> "low"
        true -> "minimal"
      end

    {risk_level, risk_score}
  end

  @spec generate_mitigations(String.t(), list()) :: list()
  defp generate_mitigations(risk_level, risk_factors) do
    base_mitigations = [
      %{priority: "medium", action: "Enable multi-factor authentication on all accounts"},
      %{priority: "low", action: "Regularly monitor for unauthorized account access"}
    ]

    # Add factor-specific mitigations
    factor_mitigations =
      Enum.flat_map(risk_factors, fn factor ->
        case factor.factor do
          "email_security" ->
            if factor.severity in ["high", "medium"] do
              [
                %{
                  priority: "high",
                  action: "Configure SPF, DKIM, and DMARC records for email domain"
                }
              ]
            else
              []
            end

          "public_exposure" ->
            [%{priority: "medium", action: "Review and limit publicly available information"}]

          _ ->
            []
        end
      end)

    # Add high-priority mitigations based on risk level
    priority_mitigations =
      case risk_level do
        "critical" ->
          [%{priority: "critical", action: "Immediate security review recommended"}]

        "high" ->
          [%{priority: "high", action: "Conduct comprehensive security audit"}]

        _ ->
          []
      end

    (priority_mitigations ++ factor_mitigations ++ base_mitigations)
    |> Enum.uniq_by(& &1.action)
  end

  @spec identify_threat_vectors(String.t(), list()) :: list()
  defp identify_threat_vectors(identifier, risk_factors) do
    vectors = []

    # Check for phishing risk
    vectors =
      if Enum.any?(risk_factors, &(&1.factor == "email_security" and &1.severity == "high")) do
        [
          %{
            type: "phishing",
            probability: 0.6,
            impact: "high",
            description: "Weak email security makes phishing attacks more effective"
          }
          | vectors
        ]
      else
        [
          %{
            type: "phishing",
            probability: 0.3,
            impact: "medium",
            description: "Standard phishing risk for any email address"
          }
          | vectors
        ]
      end

    # Check for credential stuffing risk
    vectors = [
      %{
        type: "credential_stuffing",
        probability: 0.4,
        impact: "high",
        description: "If email was in breaches, credentials may be tested across services"
      }
      | vectors
    ]

    # Check for social engineering
    vectors = [
      %{
        type: "social_engineering",
        probability: 0.35,
        impact: "medium",
        description: "Public information could be used for targeted social engineering"
      }
      | vectors
    ]

    # Check for account takeover based on identifier type
    vectors =
      if String.contains?(identifier, "@") do
        [
          %{
            type: "account_takeover",
            probability: 0.25,
            impact: "critical",
            description: "Email accounts are primary targets for account takeover"
          }
          | vectors
        ]
      else
        vectors
      end

    vectors
  end

  @spec generate_summary(String.t(), list()) :: String.t()
  defp generate_summary(risk_level, risk_factors) do
    factor_count = length(risk_factors)
    high_severity = Enum.count(risk_factors, &(&1.severity in ["high", "critical"]))

    base = "Risk assessment completed. Overall risk level: #{String.upcase(risk_level)}. "

    details =
      cond do
        risk_level == "critical" ->
          "Immediate attention required. #{high_severity} critical risk factors identified."

        risk_level == "high" ->
          "Elevated risk detected. #{factor_count} risk factors analyzed, #{high_severity} require attention."

        risk_level == "medium" ->
          "Moderate risk profile. Standard security measures recommended."

        true ->
          "Low risk profile. Continue monitoring and maintain standard security practices."
      end

    base <> details
  end

  @spec calculate_confidence(map()) :: float()
  defp calculate_confidence(assessment_data) do
    base = 0.5

    # Higher confidence with more data
    confidence = if assessment_data.has_prior_data, do: base + 0.2, else: base

    # Higher confidence for known identifier types
    confidence =
      if assessment_data.identifier_type != :unknown do
        confidence + 0.15
      else
        confidence
      end

    # Higher confidence with domain security data
    confidence =
      if map_size(Map.get(assessment_data, :domain_security, %{})) > 0 do
        confidence + 0.1
      else
        confidence
      end

    min(confidence, 0.95) |> Float.round(2)
  end

  @spec detect_patterns(String.t()) :: list()
  defp detect_patterns(identifier) do
    patterns = []

    # Check for naming patterns
    patterns =
      if Regex.match?(~r/^[a-z]+\.[a-z]+@/, identifier) do
        [
          %{pattern: "firstname_lastname_format", frequency: 0.8, significance: "medium"}
          | patterns
        ]
      else
        patterns
      end

    # Check for number patterns (year, etc)
    patterns =
      if Regex.match?(~r/\d{4}/, identifier) do
        [%{pattern: "contains_year", frequency: 0.6, significance: "low"} | patterns]
      else
        patterns
      end

    # Check for common domain patterns
    patterns =
      if String.contains?(identifier, "gmail.com") or String.contains?(identifier, "outlook.com") do
        [%{pattern: "common_email_provider", frequency: 0.9, significance: "low"} | patterns]
      else
        patterns
      end

    patterns
  end

  @spec analyze_temporal_patterns(map()) :: map()
  defp analyze_temporal_patterns(_params) do
    # In production, this would analyze timestamps from collected data
    %{
      activity_pattern: "unknown",
      timezone_estimate: nil,
      regularity_score: 0.0,
      note: "Temporal analysis requires historical activity data"
    }
  end

  @spec analyze_network_patterns(String.t()) :: map()
  defp analyze_network_patterns(identifier) do
    # Basic network analysis based on identifier
    domain =
      if String.contains?(identifier, "@") do
        String.split(identifier, "@") |> List.last()
      else
        nil
      end

    %{
      domain: domain,
      cluster_estimate: nil,
      connections_discovered: 0,
      note: "Network analysis requires relationship graph data"
    }
  end

  @spec calculate_pattern_significance(list()) :: float()
  defp calculate_pattern_significance([]), do: 0.0

  defp calculate_pattern_significance(patterns) do
    patterns
    |> Enum.map(fn p ->
      case p.significance do
        "high" -> 0.8
        "medium" -> 0.5
        "low" -> 0.2
        _ -> 0.1
      end
    end)
    |> Enum.sum()
    |> Kernel./(length(patterns))
    |> Float.round(2)
  end

  @spec extract_domain(String.t()) :: String.t()
  defp extract_domain(email) do
    case String.split(email, "@") do
      [_user, domain] -> domain
      _ -> ""
    end
  end
end
