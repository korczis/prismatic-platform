defmodule PrismaticCzechAutocrawler.L1Pattern.QualityAssessor do
  @moduledoc """
  L1 Data Quality Assessment for Czech Registry Autocrawler.

  Implements comprehensive quality scoring algorithms for extracted Czech registry data.
  Evaluates completeness, accuracy, consistency, freshness, and reliability of entity data.

  ## Quality Dimensions

  - **Completeness**: Percentage of required fields populated
  - **Accuracy**: Validation of field formats and check digits
  - **Consistency**: Cross-field validation and logical coherence
  - **Freshness**: Recency of data and last update timestamps
  - **Reliability**: Source credibility and extraction confidence

  ## Usage

      quality_score = QualityAssessor.assess_quality(entity_data, thresholds)
      # Returns: 0.0 - 1.0 (higher is better)

      detailed = QualityAssessor.detailed_assessment(entity_data)
      # Returns: %{completeness: 0.95, accuracy: 0.88, ...}

  """

  alias PrismaticCzechAutocrawler.L1Pattern.CzechValidators

  @type quality_score :: float()
  @type quality_dimensions :: %{
          completeness: float(),
          accuracy: float(),
          consistency: float(),
          freshness: float(),
          reliability: float()
        }

  @type quality_thresholds :: %{
          completeness_threshold: float(),
          accuracy_threshold: float(),
          freshness_threshold: float(),
          consistency_threshold: float()
        }

  @type entity_data :: map()

  @required_fields [:ico, :name, :legal_form, :address]
  @optional_fields [:dic, :phone, :email, :website, :registration_date, :activities]
  @all_fields @required_fields ++ @optional_fields

  ## Public API

  @spec assess_quality(entity_data()) :: {:ok, quality_score()} | {:error, term()}
  def assess_quality(entity_data) when is_map(entity_data) do
    default_thresholds = %{
      completeness_threshold: 0.8,
      accuracy_threshold: 0.9,
      freshness_threshold: 0.7,
      consistency_threshold: 0.85
    }

    assess_quality(entity_data, default_thresholds)
  end

  @spec assess_quality(entity_data(), quality_thresholds()) ::
          {:ok, quality_score()} | {:error, term()}
  def assess_quality(entity_data, thresholds) when is_map(entity_data) and is_map(thresholds) do
    try do
      dimensions = calculate_quality_dimensions(entity_data)
      overall_score = calculate_overall_score(dimensions, thresholds)

      {:ok, overall_score}
    rescue
      error ->
        {:error, {:quality_assessment_failed, error}}
    end
  end

  def assess_quality(_, _), do: {:error, :invalid_input}

  @spec detailed_assessment(entity_data()) :: {:ok, quality_dimensions()} | {:error, term()}
  def detailed_assessment(entity_data) when is_map(entity_data) do
    try do
      dimensions = calculate_quality_dimensions(entity_data)
      {:ok, dimensions}
    rescue
      error ->
        {:error, {:detailed_assessment_failed, error}}
    end
  end

  def detailed_assessment(_), do: {:error, :invalid_input}

  @spec assess_field_quality(entity_data(), atom()) :: {:ok, quality_score()} | {:error, term()}
  def assess_field_quality(entity_data, field_name)
      when is_map(entity_data) and is_atom(field_name) do
    case Map.get(entity_data, field_name) do
      nil ->
        {:ok, 0.0}

      value ->
        score = assess_single_field(field_name, value)
        {:ok, score}
    end
  end

  def assess_field_quality(_, _), do: {:error, :invalid_input}

  @spec generate_quality_report(entity_data()) :: {:ok, map()} | {:error, term()}
  def generate_quality_report(entity_data) when is_map(entity_data) do
    try do
      dimensions = calculate_quality_dimensions(entity_data)
      field_scores = calculate_field_scores(entity_data)
      issues = identify_quality_issues(entity_data, dimensions)

      report = %{
        overall_score: calculate_overall_score(dimensions, default_thresholds()),
        dimensions: dimensions,
        field_scores: field_scores,
        issues: issues,
        recommendations: generate_recommendations(issues),
        assessed_at: DateTime.utc_now()
      }

      {:ok, report}
    rescue
      error ->
        {:error, {:report_generation_failed, error}}
    end
  end

  ## Private Functions

  @spec calculate_quality_dimensions(entity_data()) :: quality_dimensions()
  defp calculate_quality_dimensions(entity_data) do
    %{
      completeness: calculate_completeness(entity_data),
      accuracy: calculate_accuracy(entity_data),
      consistency: calculate_consistency(entity_data),
      freshness: calculate_freshness(entity_data),
      reliability: calculate_reliability(entity_data)
    }
  end

  @spec calculate_completeness(entity_data()) :: float()
  defp calculate_completeness(entity_data) do
    populated_fields =
      Enum.count(@all_fields, fn field ->
        value = Map.get(entity_data, field)
        not is_nil(value) and value != "" and value != []
      end)

    # Weight required fields more heavily
    required_populated =
      Enum.count(@required_fields, fn field ->
        value = Map.get(entity_data, field)
        not is_nil(value) and value != "" and value != []
      end)

    # 70% weight for required fields, 30% for optional
    required_ratio = required_populated / length(@required_fields)
    optional_ratio = (populated_fields - required_populated) / length(@optional_fields)

    0.7 * required_ratio + 0.3 * optional_ratio
  end

  @spec calculate_accuracy(entity_data()) :: float()
  defp calculate_accuracy(entity_data) do
    # IČO accuracy
    ico_score =
      case Map.get(entity_data, :ico) do
        nil ->
          nil

        ico ->
          case CzechValidators.validate_ico(ico) do
            {:ok, true} -> 1.0
            {:ok, false} -> 0.0
            {:error, _} -> 0.3
          end
      end

    # DIČ accuracy
    dic_score =
      case Map.get(entity_data, :dic) do
        nil ->
          nil

        dic ->
          case CzechValidators.validate_dic(dic) do
            {:ok, true} -> 1.0
            {:ok, false} -> 0.0
            {:error, _} -> 0.3
          end
      end

    # Phone accuracy
    phone_score =
      case Map.get(entity_data, :phone) do
        nil ->
          nil

        phone ->
          case CzechValidators.validate_phone_number(phone) do
            {:ok, true} -> 1.0
            {:ok, false} -> 0.0
            {:error, _} -> 0.3
          end
      end

    # Legal form accuracy
    legal_form_score =
      case Map.get(entity_data, :legal_form) do
        nil ->
          nil

        legal_form ->
          case CzechValidators.validate_legal_form(legal_form) do
            {:ok, true} -> 1.0
            # May be valid but non-standard
            {:ok, false} -> 0.5
            {:error, _} -> 0.0
          end
      end

    # Calculate average of non-nil scores
    valid_scores =
      [ico_score, dic_score, phone_score, legal_form_score]
      |> Enum.filter(&(!is_nil(&1)))

    case valid_scores do
      [_ | _] = scores -> Enum.sum(scores) / length(scores)
      # No fields to validate = perfect accuracy
      [] -> 1.0
    end
  end

  @spec calculate_consistency(entity_data()) :: float()
  defp calculate_consistency(entity_data) do
    consistency_checks = []

    # IČO-DIČ consistency
    ico_dic_consistent =
      check_ico_dic_consistency(
        Map.get(entity_data, :ico),
        Map.get(entity_data, :dic)
      )

    consistency_checks = [ico_dic_consistent | consistency_checks]

    # Name-legal form consistency
    name_legal_form_consistent =
      check_name_legal_form_consistency(
        Map.get(entity_data, :name),
        Map.get(entity_data, :legal_form)
      )

    consistency_checks = [name_legal_form_consistent | consistency_checks]

    # Address format consistency
    address_consistent = check_address_consistency(Map.get(entity_data, :address))
    consistency_checks = [address_consistent | consistency_checks]

    # Calculate average consistency
    valid_checks = Enum.filter(consistency_checks, &(!is_nil(&1)))

    case valid_checks do
      [_ | _] = checks -> Enum.sum(checks) / length(checks)
      [] -> 1.0
    end
  end

  @spec calculate_freshness(entity_data()) :: float()
  defp calculate_freshness(entity_data) do
    current_time = DateTime.utc_now()

    # Check for timestamp fields
    freshness_indicators = [
      Map.get(entity_data, :updated_at),
      Map.get(entity_data, :crawled_at),
      Map.get(entity_data, :last_seen)
    ]

    valid_timestamps = Enum.filter(freshness_indicators, &(!is_nil(&1)))

    case valid_timestamps do
      [_ | _] ->
        # Calculate average age and convert to freshness score
        ages =
          Enum.map(valid_timestamps, fn timestamp ->
            case DateTime.from_iso8601(to_string(timestamp)) do
              {:ok, dt, _offset} ->
                DateTime.diff(current_time, dt, :day)

              {:error, _} ->
                # Assume very old if unparseable
                365
            end
          end)

        avg_age_days = Enum.sum(ages) / length(ages)

        # Convert age to freshness score (exponential decay)
        # Fresh within 7 days = 1.0, degrades to 0.1 over 365 days
        :math.exp(-avg_age_days / 100)

      [] ->
        # No timestamp information - assume moderately fresh
        0.5
    end
  end

  @spec calculate_reliability(entity_data()) :: float()
  defp calculate_reliability(entity_data) do
    reliability_factors = []

    # Source reliability
    source_score =
      case Map.get(entity_data, :source) do
        # Official government registry
        :ares -> 1.0
        # Official court registry
        :justice -> 0.95
        # Official cadastral registry
        :cuzk -> 0.9
        # Web scraping less reliable
        :web_scraping -> 0.6
        # Manual entry prone to errors
        :manual -> 0.4
        # Unknown source, moderate trust
        _ -> 0.7
      end

    reliability_factors = [source_score | reliability_factors]

    # Extraction confidence
    confidence_score =
      case Map.get(entity_data, :extraction_confidence) do
        confidence when is_float(confidence) -> confidence
        # Default confidence
        _ -> 0.8
      end

    reliability_factors = [confidence_score | reliability_factors]

    # Data structure completeness (more complete = more reliable)
    structure_score = calculate_completeness(entity_data) * 0.5 + 0.5
    reliability_factors = [structure_score | reliability_factors]

    # Calculate weighted average
    Enum.sum(reliability_factors) / length(reliability_factors)
  end

  @spec calculate_overall_score(quality_dimensions(), quality_thresholds()) :: float()
  defp calculate_overall_score(dimensions, thresholds) do
    # Weighted average with penalties for below-threshold scores
    weights = %{
      completeness: 0.3,
      accuracy: 0.3,
      consistency: 0.2,
      freshness: 0.1,
      reliability: 0.1
    }

    weighted_sum =
      Enum.reduce(dimensions, 0.0, fn {dimension, score}, acc ->
        weight = Map.get(weights, dimension, 0.0)
        threshold = Map.get(thresholds, :"#{dimension}_threshold", 0.5)

        # Apply penalty if below threshold
        adjusted_score =
          if score < threshold do
            # 50% penalty for below-threshold scores
            score * 0.5
          else
            score
          end

        acc + weight * adjusted_score
      end)

    # Ensure score is between 0.0 and 1.0
    max(0.0, min(1.0, weighted_sum))
  end

  @spec assess_single_field(atom(), any()) :: float()
  defp assess_single_field(field_name, value) do
    case field_name do
      :ico ->
        case CzechValidators.validate_ico(to_string(value)) do
          {:ok, true} -> 1.0
          {:ok, false} -> 0.0
          {:error, _} -> 0.2
        end

      :dic ->
        case CzechValidators.validate_dic(to_string(value)) do
          {:ok, true} -> 1.0
          {:ok, false} -> 0.0
          {:error, _} -> 0.2
        end

      :phone ->
        case CzechValidators.validate_phone_number(to_string(value)) do
          {:ok, true} -> 1.0
          {:ok, false} -> 0.0
          {:error, _} -> 0.2
        end

      :legal_form ->
        case CzechValidators.validate_legal_form(to_string(value)) do
          {:ok, true} -> 1.0
          {:ok, false} -> 0.5
          {:error, _} -> 0.0
        end

      :name ->
        # Simple name quality: non-empty, reasonable length
        name_str = to_string(value)

        cond do
          String.length(name_str) == 0 -> 0.0
          String.length(name_str) < 3 -> 0.3
          String.length(name_str) > 200 -> 0.7
          true -> 1.0
        end

      _ ->
        # Default field assessment: non-empty = good
        if is_nil(value) or value == "" or value == [] do
          0.0
        else
          0.8
        end
    end
  end

  @spec calculate_field_scores(entity_data()) :: map()
  defp calculate_field_scores(entity_data) do
    @all_fields
    |> Enum.into(%{}, fn field ->
      value = Map.get(entity_data, field)
      score = assess_single_field(field, value)
      {field, score}
    end)
  end

  @spec identify_quality_issues(entity_data(), quality_dimensions()) :: [map()]
  defp identify_quality_issues(entity_data, dimensions) do
    issues = []

    # Low completeness issues
    issues =
      if dimensions.completeness < 0.8 do
        missing_required =
          Enum.filter(@required_fields, fn field ->
            value = Map.get(entity_data, field)
            is_nil(value) or value == ""
          end)

        case missing_required do
          [_ | _] ->
            [
              %{
                type: :completeness,
                severity: :high,
                description: "Missing required fields: #{Enum.join(missing_required, ", ")}",
                fields: missing_required
              }
              | issues
            ]

          [] ->
            issues
        end
      else
        issues
      end

    # Low accuracy issues
    issues =
      if dimensions.accuracy < 0.9 do
        [
          %{
            type: :accuracy,
            severity: :medium,
            description: "One or more fields failed validation",
            recommendation: "Verify IČO, DIČ, phone number, and legal form formats"
          }
          | issues
        ]
      else
        issues
      end

    # Consistency issues
    issues =
      if dimensions.consistency < 0.85 do
        [
          %{
            type: :consistency,
            severity: :medium,
            description: "Data inconsistencies detected",
            recommendation: "Check IČO-DIČ relationship and name-legal form alignment"
          }
          | issues
        ]
      else
        issues
      end

    issues
  end

  @spec generate_recommendations([map()]) :: [String.t()]
  defp generate_recommendations(issues) do
    issues
    |> Enum.flat_map(fn issue ->
      case issue.type do
        :completeness ->
          ["Complete missing required fields: #{Enum.join(issue.fields || [], ", ")}"]

        :accuracy ->
          ["Verify field formats using Czech validation standards"]

        :consistency ->
          ["Review data relationships and cross-field dependencies"]

        _ ->
          ["Address data quality issue: #{issue.description}"]
      end
    end)
    |> Enum.uniq()
  end

  ## Consistency Check Helpers

  defp check_ico_dic_consistency(nil, _dic), do: nil
  defp check_ico_dic_consistency(_ico, nil), do: nil

  defp check_ico_dic_consistency(ico, dic) do
    # DIČ should contain IČO for legal entities
    if String.starts_with?(dic, "CZ") and String.length(dic) == 10 do
      dic_ico_part = String.slice(dic, 2, 8)
      if ico == dic_ico_part, do: 1.0, else: 0.0
    else
      # Other DIČ formats may be valid
      0.8
    end
  end

  defp check_name_legal_form_consistency(nil, _legal_form), do: nil
  defp check_name_legal_form_consistency(_name, nil), do: nil

  defp check_name_legal_form_consistency(name, legal_form) do
    name_lower = String.downcase(name)
    legal_form_lower = String.downcase(legal_form)

    # Check if legal form appears in company name
    if String.contains?(name_lower, legal_form_lower) do
      1.0
    else
      # Check for alternative forms
      alternatives = get_legal_form_alternatives(legal_form_lower)

      if Enum.any?(alternatives, &String.contains?(name_lower, &1)) do
        0.8
      else
        # May be valid but inconsistent
        0.4
      end
    end
  end

  defp check_address_consistency(nil), do: nil

  defp check_address_consistency(address) do
    address_str = to_string(address)

    # Basic address format checks
    has_numbers = Regex.match?(~r/\d/, address_str)
    has_comma_or_space = String.contains?(address_str, [", ", " "])
    reasonable_length = String.length(address_str) > 5 and String.length(address_str) < 200

    case {has_numbers, has_comma_or_space, reasonable_length} do
      {true, true, true} -> 1.0
      {true, _, true} -> 0.8
      {_, true, true} -> 0.7
      {_, _, true} -> 0.5
      _ -> 0.2
    end
  end

  defp get_legal_form_alternatives(legal_form) do
    case legal_form do
      "s.r.o." -> ["s. r. o.", "spol. s r.o.", "společnost s ručením omezeným"]
      "a.s." -> ["a. s.", "akciová společnost"]
      "v.o.s." -> ["v. o. s.", "veřejná obchodní společnost"]
      "k.s." -> ["k. s.", "komanditní společnost"]
      "o.p.s." -> ["o. p. s.", "obecně prospěšná společnost"]
      _ -> []
    end
  end

  defp default_thresholds do
    %{
      completeness_threshold: 0.8,
      accuracy_threshold: 0.9,
      freshness_threshold: 0.7,
      consistency_threshold: 0.85
    }
  end
end
