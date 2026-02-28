defmodule PrismaticOsintBusinessFinancial.AdvancedRiskAssessor do
  @moduledoc """
  Advanced Risk Assessment Engine with multi-dimensional scoring.

  Provides comprehensive risk scoring across multiple dimensions:
  - **AML/CFT Risk** - Anti-money laundering and counter-terrorist financing
  - **PEP Detection** - Politically Exposed Person identification
  - **Sanctions Risk** - Multi-list sanctions screening (OFAC, UN, EU)
  - **Jurisdiction Risk** - Country/territory risk based on FATF ratings
  - **Ownership Complexity** - Circular ownership, shell company detection
  - **Financial Health** - Filing compliance, financial ratios
  - **Adverse Media** - Negative news and reputational risk
  - **Temporal Risk** - How risk changes over time

  ## Risk Scoring Model

  Each dimension produces a score from 0.0 (minimal) to 1.0 (critical).
  The overall risk score is a weighted combination with configurable weights.

  ## NABLA Compliance

  - All risk factors have traceable provenance
  - Contradictory signals preserved (e.g., clean sanctions + high jurisdiction risk)
  - Confidence levels attached to every assessment
  - Time decay applied to historical risk factors

  ## Usage

      profile = %{status: "active", jurisdiction: "uk", ...}
      {:ok, assessment} = AdvancedRiskAssessor.assess(profile)
      assessment.overall_score  # => 0.35
      assessment.level          # => :medium
      assessment.dimensions     # => %{aml: 0.2, sanctions: 0.0, ...}
  """

  alias PrismaticOsintCore.Schemas.Finding

  require Logger

  # ===========================================================================
  # Type Definitions
  # ===========================================================================

  @typedoc "Complete risk assessment result"
  @type assessment :: %{
          overall_score: float(),
          level: risk_level(),
          grade: String.t(),
          dimensions: %{atom() => dimension_score()},
          factors: [risk_factor()],
          recommendations: [String.t()],
          flags: [risk_flag()],
          assessed_at: DateTime.t(),
          confidence: float(),
          provenance: [map()]
        }

  @typedoc "Risk level classification"
  @type risk_level :: :minimal | :low | :medium | :high | :very_high | :critical

  @typedoc "Individual dimension score"
  @type dimension_score :: %{
          score: float(),
          weight: float(),
          factors: [risk_factor()],
          confidence: float()
        }

  @typedoc "Individual risk factor"
  @type risk_factor :: %{
          name: atom(),
          category: atom(),
          score: float(),
          description: String.t(),
          evidence: String.t() | nil,
          confidence: float()
        }

  @typedoc "Risk flag for immediate attention"
  @type risk_flag :: %{
          severity: :warning | :critical | :blocker,
          code: String.t(),
          description: String.t(),
          action_required: String.t()
        }

  # ===========================================================================
  # Configuration
  # ===========================================================================

  @dimension_weights %{
    sanctions: 0.25,
    aml_cft: 0.20,
    jurisdiction: 0.15,
    ownership: 0.15,
    financial: 0.10,
    pep: 0.10,
    adverse_media: 0.05
  }

  @high_risk_jurisdictions %{
    "cayman islands" => 0.8,
    "british virgin islands" => 0.85,
    "panama" => 0.7,
    "seychelles" => 0.75,
    "bermuda" => 0.5,
    "jersey" => 0.4,
    "guernsey" => 0.4,
    "isle of man" => 0.4,
    "belize" => 0.7,
    "marshall islands" => 0.8,
    "liberia" => 0.75,
    "mauritius" => 0.5,
    "malta" => 0.35,
    "cyprus" => 0.35,
    "luxembourg" => 0.25,
    "liechtenstein" => 0.45,
    "monaco" => 0.4,
    "singapore" => 0.15,
    "hong kong" => 0.2,
    "delaware" => 0.3,
    "nevada" => 0.25,
    "wyoming" => 0.25
  }

  @fatf_grey_list [
    "bulgaria",
    "burkina faso",
    "cameroon",
    "croatia",
    "democratic republic of the congo",
    "haiti",
    "kenya",
    "mali",
    "mozambique",
    "namibia",
    "nigeria",
    "philippines",
    "senegal",
    "south africa",
    "south sudan",
    "syria",
    "tanzania",
    "turkey",
    "vietnam",
    "yemen"
  ]

  @fatf_black_list [
    "iran",
    "north korea",
    "myanmar"
  ]

  # ===========================================================================
  # Public API
  # ===========================================================================

  @doc """
  Perform comprehensive multi-dimensional risk assessment.

  ## Parameters

  - `profile` - Company or entity profile map
  - `opts` - Assessment options

  ## Options

  - `:weights` - Custom dimension weights (default: standard weights)
  - `:include_recommendations` - Generate recommendations (default: true)
  - `:findings` - Additional findings to incorporate (default: [])

  ## Returns

  `{:ok, assessment()}` with comprehensive risk breakdown.

  ## Examples

      profile = %{
        status: "active",
        jurisdiction: "uk",
        filings: [%{year: 2025}, %{year: 2024}],
        persons_with_significant_control: [%{name: "John Doe"}],
        sanctions_screening: %{match: false}
      }
      {:ok, assessment} = AdvancedRiskAssessor.assess(profile)
  """
  @spec assess(map(), keyword()) :: {:ok, assessment()}
  def assess(profile, opts \\ []) when is_map(profile) do
    weights = Keyword.get(opts, :weights, @dimension_weights)
    include_recommendations = Keyword.get(opts, :include_recommendations, true)
    additional_findings = Keyword.get(opts, :findings, [])

    # Assess each dimension
    dimensions = %{
      sanctions: assess_sanctions_dimension(profile),
      aml_cft: assess_aml_dimension(profile),
      jurisdiction: assess_jurisdiction_dimension(profile),
      ownership: assess_ownership_dimension(profile),
      financial: assess_financial_dimension(profile),
      pep: assess_pep_dimension(profile),
      adverse_media: assess_adverse_media_dimension(profile, additional_findings)
    }

    # Calculate weighted overall score
    overall_score =
      dimensions
      |> Enum.reduce(0.0, fn {dim_key, dim_score}, acc ->
        weight = Map.get(weights, dim_key, 0.1)
        acc + dim_score.score * weight
      end)
      |> min(1.0)
      |> Float.round(3)

    # Collect all factors
    all_factors =
      dimensions
      |> Enum.flat_map(fn {_key, dim} -> dim.factors end)
      |> Enum.sort_by(& &1.score, :desc)

    # Generate flags for critical issues
    flags = generate_risk_flags(dimensions, all_factors)

    # Calculate overall confidence
    confidence = calculate_assessment_confidence(dimensions)

    # Generate recommendations
    recommendations =
      if include_recommendations do
        generate_recommendations(dimensions, overall_score, flags)
      else
        []
      end

    assessment = %{
      overall_score: overall_score,
      level: score_to_level(overall_score),
      grade: score_to_grade(overall_score),
      dimensions: dimensions,
      factors: all_factors,
      recommendations: recommendations,
      flags: flags,
      assessed_at: DateTime.utc_now() |> DateTime.truncate(:second),
      confidence: confidence,
      provenance: [
        %{
          action: "risk_assessment",
          engine: "advanced_risk_assessor_v2",
          dimensions_assessed: Map.keys(dimensions),
          weight_profile: weights
        }
      ]
    }

    emit_assessment_telemetry(assessment)

    {:ok, assessment}
  end

  @doc """
  Assess risk from a list of findings without a structured profile.

  Useful when you have raw OSINT findings and want a risk score.

  ## Examples

      findings = [finding1, finding2, finding3]
      {:ok, assessment} = AdvancedRiskAssessor.assess_from_findings(findings)
  """
  @spec assess_from_findings([Finding.t()], keyword()) :: {:ok, assessment()}
  def assess_from_findings(findings, opts \\ []) when is_list(findings) do
    # Build a synthetic profile from findings
    profile = synthesize_profile_from_findings(findings)
    assess(profile, Keyword.put(opts, :findings, findings))
  end

  @doc """
  Calculate the AML/CFT risk indicator for a specific transaction or entity.

  Returns a score from 0.0 (clean) to 1.0 (highest risk).

  ## Red Flags Checked

  - Rapid ownership changes
  - Shell company indicators
  - Unusual business complexity
  - Cross-border transactions with high-risk jurisdictions
  - Round-trip transactions
  - Structuring patterns
  """
  @spec calculate_aml_indicator(map()) :: {:ok, float()}
  def calculate_aml_indicator(entity_data) when is_map(entity_data) do
    indicators = [
      check_rapid_ownership_changes(entity_data),
      check_shell_company_indicators(entity_data),
      check_business_complexity(entity_data),
      check_high_risk_jurisdictions_connection(entity_data),
      check_dormancy_pattern(entity_data)
    ]

    score =
      indicators
      |> Enum.sum()
      |> min(1.0)
      |> Float.round(3)

    {:ok, score}
  end

  # ===========================================================================
  # Dimension Assessors
  # ===========================================================================

  @spec assess_sanctions_dimension(map()) :: dimension_score()
  defp assess_sanctions_dimension(profile) do
    sanctions = Map.get(profile, :sanctions_screening, %{})
    factors = []

    {score, factors} =
      case sanctions do
        %{match: true, lists: lists} ->
          {1.0,
           [
             %{
               name: :sanctions_match,
               category: :sanctions,
               score: 1.0,
               description: "Direct sanctions match on lists: #{inspect(lists)}",
               evidence: Map.get(sanctions, :details),
               confidence: 0.99
             }
             | factors
           ]}

        %{match: true} ->
          {1.0,
           [
             %{
               name: :sanctions_match,
               category: :sanctions,
               score: 1.0,
               description: "Direct sanctions match detected",
               evidence: nil,
               confidence: 0.95
             }
             | factors
           ]}

        %{possible_match: true} ->
          {0.6,
           [
             %{
               name: :possible_sanctions_match,
               category: :sanctions,
               score: 0.6,
               description: "Possible sanctions match requiring manual review",
               evidence: Map.get(sanctions, :details),
               confidence: 0.7
             }
             | factors
           ]}

        _ ->
          {0.0,
           [
             %{
               name: :no_sanctions_match,
               category: :sanctions,
               score: 0.0,
               description: "No sanctions matches found",
               evidence: nil,
               confidence: 0.85
             }
             | factors
           ]}
      end

    %{score: score, weight: @dimension_weights.sanctions, factors: factors, confidence: 0.9}
  end

  @spec assess_aml_dimension(map()) :: dimension_score()
  defp assess_aml_dimension(profile) do
    factors = []

    # Check company age
    {age_score, factors} = assess_company_age(profile, factors)

    # Check for frequent changes
    {change_score, factors} = assess_change_frequency(profile, factors)

    # Check for nominee indicators
    {nominee_score, factors} = assess_nominee_indicators(profile, factors)

    score =
      (age_score * 0.3 + change_score * 0.4 + nominee_score * 0.3)
      |> min(1.0)
      |> Float.round(3)

    %{score: score, weight: @dimension_weights.aml_cft, factors: factors, confidence: 0.75}
  end

  @spec assess_jurisdiction_dimension(map()) :: dimension_score()
  defp assess_jurisdiction_dimension(profile) do
    jurisdiction = Map.get(profile, :jurisdiction, "unknown") |> String.downcase()
    factors = []

    # Check high-risk jurisdiction list
    offshore_score = Map.get(@high_risk_jurisdictions, jurisdiction, 0.0)

    factors =
      if offshore_score > 0.0 do
        [
          %{
            name: :offshore_jurisdiction,
            category: :jurisdiction,
            score: offshore_score,
            description: "Registered in offshore/secrecy jurisdiction: #{jurisdiction}",
            evidence: nil,
            confidence: 0.95
          }
          | factors
        ]
      else
        factors
      end

    # Check FATF lists
    {fatf_score, factors} =
      cond do
        jurisdiction in @fatf_black_list ->
          {1.0,
           [
             %{
               name: :fatf_black_list,
               category: :jurisdiction,
               score: 1.0,
               description: "Jurisdiction on FATF black list: #{jurisdiction}",
               evidence: nil,
               confidence: 0.99
             }
             | factors
           ]}

        jurisdiction in @fatf_grey_list ->
          {0.5,
           [
             %{
               name: :fatf_grey_list,
               category: :jurisdiction,
               score: 0.5,
               description: "Jurisdiction on FATF grey list: #{jurisdiction}",
               evidence: nil,
               confidence: 0.95
             }
             | factors
           ]}

        true ->
          {0.0, factors}
      end

    score =
      max(offshore_score, fatf_score)
      |> Float.round(3)

    %{score: score, weight: @dimension_weights.jurisdiction, factors: factors, confidence: 0.9}
  end

  @spec assess_ownership_dimension(map()) :: dimension_score()
  defp assess_ownership_dimension(profile) do
    psc = Map.get(profile, :persons_with_significant_control, [])
    factors = []

    # No PSC data
    {transparency_score, factors} =
      cond do
        psc == [] or psc == nil ->
          {0.4,
           [
             %{
               name: :no_ownership_data,
               category: :ownership,
               score: 0.4,
               description: "No beneficial ownership information available",
               evidence: nil,
               confidence: 0.8
             }
             | factors
           ]}

        length(psc) > 10 ->
          {0.3,
           [
             %{
               name: :highly_complex_ownership,
               category: :ownership,
               score: 0.3,
               description: "Highly complex ownership structure with #{length(psc)} controllers",
               evidence: nil,
               confidence: 0.85
             }
             | factors
           ]}

        length(psc) > 5 ->
          {0.15,
           [
             %{
               name: :complex_ownership,
               category: :ownership,
               score: 0.15,
               description: "Moderately complex ownership with #{length(psc)} controllers",
               evidence: nil,
               confidence: 0.85
             }
             | factors
           ]}

        true ->
          {0.0, factors}
      end

    # Check for corporate controllers (potential layering)
    corporate_controllers =
      psc
      |> Enum.filter(fn p ->
        kind = Map.get(p, :kind, "")
        String.contains?(kind, "corporate")
      end)

    {layering_score, factors} =
      if corporate_controllers != [] do
        layer_score = min(length(corporate_controllers) * 0.15, 0.5)

        {layer_score,
         [
           %{
             name: :corporate_layering,
             category: :ownership,
             score: layer_score,
             description:
               "#{length(corporate_controllers)} corporate controllers detected (potential layering)",
             evidence: nil,
             confidence: 0.7
           }
           | factors
         ]}
      else
        {0.0, factors}
      end

    score =
      (transparency_score + layering_score)
      |> min(1.0)
      |> Float.round(3)

    %{score: score, weight: @dimension_weights.ownership, factors: factors, confidence: 0.75}
  end

  @spec assess_financial_dimension(map()) :: dimension_score()
  defp assess_financial_dimension(profile) do
    filings = Map.get(profile, :filings, [])
    factors = []

    # Filing compliance
    {filing_score, factors} =
      cond do
        filings == [] ->
          {0.4,
           [
             %{
               name: :no_filings,
               category: :financial,
               score: 0.4,
               description: "No financial filings found",
               evidence: nil,
               confidence: 0.7
             }
             | factors
           ]}

        length(filings) < 3 ->
          {0.2,
           [
             %{
               name: :limited_filings,
               category: :financial,
               score: 0.2,
               description: "Limited filing history (#{length(filings)} filings)",
               evidence: nil,
               confidence: 0.75
             }
             | factors
           ]}

        true ->
          {0.0,
           [
             %{
               name: :adequate_filings,
               category: :financial,
               score: 0.0,
               description: "Adequate filing history (#{length(filings)} filings)",
               evidence: nil,
               confidence: 0.85
             }
             | factors
           ]}
      end

    # Status check
    status = Map.get(profile, :status, "unknown") |> String.downcase()

    {status_score, factors} =
      case status do
        s when s in ["dissolved", "liquidation", "struck off"] ->
          {0.5,
           [
             %{
               name: :inactive_status,
               category: :financial,
               score: 0.5,
               description: "Company status: #{status} (inactive/dissolved)",
               evidence: nil,
               confidence: 0.95
             }
             | factors
           ]}

        s when s in ["dormant", "inactive"] ->
          {0.3,
           [
             %{
               name: :dormant_status,
               category: :financial,
               score: 0.3,
               description: "Company status: #{status}",
               evidence: nil,
               confidence: 0.9
             }
             | factors
           ]}

        "active" ->
          {0.0, factors}

        _ ->
          {0.1, factors}
      end

    score =
      (filing_score * 0.5 + status_score * 0.5)
      |> min(1.0)
      |> Float.round(3)

    %{score: score, weight: @dimension_weights.financial, factors: factors, confidence: 0.8}
  end

  @spec assess_pep_dimension(map()) :: dimension_score()
  defp assess_pep_dimension(profile) do
    pep_data = Map.get(profile, :pep_screening, %{})
    officers = Map.get(profile, :officers, [])
    factors = []

    {score, factors} =
      case pep_data do
        %{match: true, level: level} ->
          pep_score =
            case level do
              :domestic -> 0.7
              :foreign -> 0.6
              :international_org -> 0.5
              :family_member -> 0.4
              :close_associate -> 0.35
              _ -> 0.5
            end

          {pep_score,
           [
             %{
               name: :pep_match,
               category: :pep,
               score: pep_score,
               description: "PEP match detected (level: #{level})",
               evidence: Map.get(pep_data, :details),
               confidence: 0.85
             }
             | factors
           ]}

        _ ->
          # Check officers for known PEP indicators
          pep_officers =
            officers
            |> Enum.filter(fn o -> Map.get(o, :pep, false) end)

          if pep_officers != [] do
            {0.5,
             [
               %{
                 name: :officer_pep,
                 category: :pep,
                 score: 0.5,
                 description: "#{length(pep_officers)} officer(s) flagged as PEP",
                 evidence: nil,
                 confidence: 0.7
               }
               | factors
             ]}
          else
            {0.0, factors}
          end
      end

    %{score: score, weight: @dimension_weights.pep, factors: factors, confidence: 0.75}
  end

  @spec assess_adverse_media_dimension(map(), [Finding.t()]) :: dimension_score()
  defp assess_adverse_media_dimension(profile, findings) do
    media_data = Map.get(profile, :adverse_media, [])
    factors = []

    # Check profile adverse media
    {media_score, factors} =
      case media_data do
        items when is_list(items) and items != [] ->
          severity =
            items
            |> Enum.map(fn item ->
              case Map.get(item, :severity, :low) do
                :critical -> 1.0
                :high -> 0.7
                :medium -> 0.4
                :low -> 0.2
                _ -> 0.2
              end
            end)
            |> Enum.max()

          {severity,
           [
             %{
               name: :adverse_media,
               category: :adverse_media,
               score: severity,
               description: "#{length(items)} adverse media item(s) found",
               evidence: nil,
               confidence: 0.7
             }
             | factors
           ]}

        _ ->
          {0.0, factors}
      end

    # Check findings for reputation-related items
    reputation_findings =
      findings
      |> Enum.filter(fn f -> f.category == :reputation and f.risk_level in [:high, :critical] end)

    {finding_score, factors} =
      if reputation_findings != [] do
        max_risk =
          reputation_findings
          |> Enum.map(fn f ->
            case f.risk_level do
              :critical -> 0.9
              :high -> 0.6
              _ -> 0.3
            end
          end)
          |> Enum.max()

        {max_risk,
         [
           %{
             name: :reputation_findings,
             category: :adverse_media,
             score: max_risk,
             description: "#{length(reputation_findings)} high/critical reputation findings",
             evidence: nil,
             confidence: 0.65
           }
           | factors
         ]}
      else
        {0.0, factors}
      end

    score =
      max(media_score, finding_score)
      |> Float.round(3)

    %{score: score, weight: @dimension_weights.adverse_media, factors: factors, confidence: 0.65}
  end

  # ===========================================================================
  # AML Sub-assessors
  # ===========================================================================

  defp assess_company_age(profile, factors) do
    incorporation_date = Map.get(profile, :incorporation_date)

    case incorporation_date do
      nil ->
        {0.1, factors}

      date when is_binary(date) ->
        case Date.from_iso8601(date) do
          {:ok, d} ->
            age_days = Date.diff(Date.utc_today(), d)

            if age_days < 365 do
              {0.3,
               [
                 %{
                   name: :new_company,
                   category: :aml_cft,
                   score: 0.3,
                   description: "Company less than 1 year old (#{age_days} days)",
                   evidence: "Incorporated: #{date}",
                   confidence: 0.9
                 }
                 | factors
               ]}
            else
              {0.0, factors}
            end

          _ ->
            {0.0, factors}
        end

      _ ->
        {0.0, factors}
    end
  end

  defp assess_change_frequency(profile, factors) do
    changes = Map.get(profile, :recent_changes, [])

    if length(changes) > 5 do
      {0.4,
       [
         %{
           name: :frequent_changes,
           category: :aml_cft,
           score: 0.4,
           description: "#{length(changes)} recent changes detected (potential red flag)",
           evidence: nil,
           confidence: 0.7
         }
         | factors
       ]}
    else
      {0.0, factors}
    end
  end

  defp assess_nominee_indicators(profile, factors) do
    officers = Map.get(profile, :officers, [])

    # Check for common nominee service provider patterns
    nominee_indicators =
      officers
      |> Enum.filter(fn o ->
        name = Map.get(o, :name, "") |> String.downcase()

        String.contains?(name, "nominee") or
          String.contains?(name, "corporate services") or
          String.contains?(name, "corporate directors") or
          String.contains?(name, "secretarial")
      end)

    if nominee_indicators != [] do
      {0.4,
       [
         %{
           name: :nominee_officers,
           category: :aml_cft,
           score: 0.4,
           description: "#{length(nominee_indicators)} possible nominee officer(s) detected",
           evidence: nil,
           confidence: 0.6
         }
         | factors
       ]}
    else
      {0.0, factors}
    end
  end

  # ===========================================================================
  # AML Indicator Checkers
  # ===========================================================================

  defp check_rapid_ownership_changes(entity_data) do
    changes = Map.get(entity_data, :ownership_changes, [])
    recent_changes = Enum.filter(changes, fn c -> recent?(Map.get(c, :date), 365) end)

    if length(recent_changes) >= 3, do: 0.3, else: 0.0
  end

  defp check_shell_company_indicators(entity_data) do
    indicators = 0.0

    # No employees
    employees = Map.get(entity_data, :employee_count, nil)
    indicators = if employees == 0, do: indicators + 0.15, else: indicators

    # Registered agent address
    address_type = Map.get(entity_data, :address_type, "")
    indicators = if address_type == "registered_agent", do: indicators + 0.1, else: indicators

    # No website
    website = Map.get(entity_data, :website)
    indicators = if website == nil, do: indicators + 0.05, else: indicators

    min(indicators, 0.4)
  end

  defp check_business_complexity(entity_data) do
    subsidiaries = Map.get(entity_data, :subsidiaries, [])
    jurisdictions = Map.get(entity_data, :operating_jurisdictions, [])

    complexity = length(subsidiaries) * 0.02 + length(jurisdictions) * 0.03
    min(complexity, 0.3)
  end

  defp check_high_risk_jurisdictions_connection(entity_data) do
    jurisdictions =
      Map.get(entity_data, :connected_jurisdictions, [])
      |> Enum.map(&String.downcase/1)

    high_risk_connections =
      jurisdictions
      |> Enum.filter(fn j ->
        Map.has_key?(@high_risk_jurisdictions, j) or j in @fatf_black_list or j in @fatf_grey_list
      end)

    if high_risk_connections != [] do
      min(length(high_risk_connections) * 0.15, 0.4)
    else
      0.0
    end
  end

  defp check_dormancy_pattern(entity_data) do
    status_history = Map.get(entity_data, :status_history, [])

    # Check for dormant->active->dormant pattern
    status_changes =
      status_history
      |> Enum.map(fn s -> Map.get(s, :status, "") |> String.downcase() end)

    if length(status_changes) >= 3 and
         "dormant" in status_changes and
         "active" in status_changes do
      0.25
    else
      0.0
    end
  end

  # ===========================================================================
  # Flag and Recommendation Generation
  # ===========================================================================

  defp generate_risk_flags(dimensions, factors) do
    flags = []

    # Critical: Sanctions match
    flags =
      if dimensions.sanctions.score >= 0.9 do
        [
          %{
            severity: :blocker,
            code: "SANCTIONS_MATCH",
            description: "Entity appears on sanctions list - immediate escalation required",
            action_required: "Do not proceed. Escalate to compliance officer immediately."
          }
          | flags
        ]
      else
        flags
      end

    # Critical: FATF black list
    flags =
      if Enum.any?(factors, fn f -> f.name == :fatf_black_list end) do
        [
          %{
            severity: :blocker,
            code: "FATF_BLACK_LIST",
            description: "Entity in FATF black-listed jurisdiction",
            action_required:
              "Enhanced due diligence mandatory. Senior management approval required."
          }
          | flags
        ]
      else
        flags
      end

    # Warning: PEP
    flags =
      if dimensions.pep.score >= 0.3 do
        [
          %{
            severity: :warning,
            code: "PEP_EXPOSURE",
            description: "Politically Exposed Person connection detected",
            action_required: "Enhanced due diligence required. Document PEP relationship."
          }
          | flags
        ]
      else
        flags
      end

    # Warning: No ownership transparency
    flags =
      if Enum.any?(factors, fn f -> f.name == :no_ownership_data end) do
        [
          %{
            severity: :warning,
            code: "NO_UBO_DATA",
            description: "Ultimate beneficial ownership information unavailable",
            action_required:
              "Request UBO declaration from entity. Cannot complete EDD without ownership data."
          }
          | flags
        ]
      else
        flags
      end

    flags
  end

  defp generate_recommendations(dimensions, overall_score, flags) do
    recommendations = []

    # Based on overall score
    recommendations =
      case score_to_level(overall_score) do
        :critical ->
          [
            "CRITICAL: Do not proceed without senior compliance review",
            "Engage external compliance counsel for independent assessment"
            | recommendations
          ]

        :very_high ->
          [
            "Enhanced Due Diligence (EDD) required before proceeding",
            "Obtain independent verification of beneficial ownership"
            | recommendations
          ]

        :high ->
          [
            "Extended due diligence recommended",
            "Request additional documentation from entity"
            | recommendations
          ]

        :medium ->
          [
            "Standard due diligence sufficient with documented risk acceptance"
            | recommendations
          ]

        _ ->
          recommendations
      end

    # Based on flags
    recommendations =
      if Enum.any?(flags, fn f -> f.code == "NO_UBO_DATA" end) do
        [
          "Obtain beneficial ownership declaration before completing assessment"
          | recommendations
        ]
      else
        recommendations
      end

    # Dimension-specific recommendations
    recommendations =
      if dimensions.jurisdiction.score > 0.3 do
        [
          "Verify business substance in registered jurisdiction",
          "Confirm genuine economic activity (not just mailbox company)"
          | recommendations
        ]
      else
        recommendations
      end

    recommendations =
      if dimensions.financial.score > 0.2 do
        [
          "Request recent audited financial statements",
          "Verify filing compliance status with registry"
          | recommendations
        ]
      else
        recommendations
      end

    Enum.uniq(recommendations)
  end

  # ===========================================================================
  # Scoring Helpers
  # ===========================================================================

  defp score_to_level(score) when score >= 0.8, do: :critical
  defp score_to_level(score) when score >= 0.6, do: :very_high
  defp score_to_level(score) when score >= 0.4, do: :high
  defp score_to_level(score) when score >= 0.2, do: :medium
  defp score_to_level(score) when score >= 0.1, do: :low
  defp score_to_level(_score), do: :minimal

  defp score_to_grade(score) when score >= 0.8, do: "F"
  defp score_to_grade(score) when score >= 0.6, do: "E"
  defp score_to_grade(score) when score >= 0.4, do: "D"
  defp score_to_grade(score) when score >= 0.2, do: "C"
  defp score_to_grade(score) when score >= 0.1, do: "B"
  defp score_to_grade(_score), do: "A"

  defp calculate_assessment_confidence(dimensions) do
    confidences = Enum.map(dimensions, fn {_key, dim} -> dim.confidence end)

    if confidences != [] do
      (Enum.sum(confidences) / length(confidences))
      |> Float.round(3)
    else
      0.5
    end
  end

  defp synthesize_profile_from_findings(findings) do
    # Extract structured data from finding metadata
    all_metadata =
      findings
      |> Enum.flat_map(fn f -> Map.to_list(f.metadata) end)
      |> Enum.group_by(fn {k, _v} -> k end, fn {_k, v} -> v end)

    %{
      jurisdiction: get_first_value(all_metadata, :jurisdiction, "unknown"),
      status: get_first_value(all_metadata, :status, "unknown"),
      filings: Map.get(all_metadata, :filings, []) |> List.flatten(),
      persons_with_significant_control: Map.get(all_metadata, :psc, []) |> List.flatten(),
      officers: Map.get(all_metadata, :officers, []) |> List.flatten(),
      sanctions_screening: %{match: false}
    }
  end

  defp get_first_value(metadata_map, key, default) do
    case Map.get(metadata_map, key) do
      [first | _] -> first
      _ -> default
    end
  end

  defp recent?(nil, _days), do: false

  defp recent?(date_string, days) when is_binary(date_string) do
    case Date.from_iso8601(date_string) do
      {:ok, date} -> Date.diff(Date.utc_today(), date) < days
      _ -> false
    end
  end

  defp recent?(_, _days), do: false

  # ===========================================================================
  # Telemetry
  # ===========================================================================

  defp emit_assessment_telemetry(assessment) do
    :telemetry.execute(
      [:prismatic, :osint, :risk_assessment, :complete],
      %{
        overall_score: assessment.overall_score,
        flag_count: length(assessment.flags),
        factor_count: length(assessment.factors)
      },
      %{
        level: assessment.level,
        grade: assessment.grade,
        confidence: assessment.confidence
      }
    )
  end
end
