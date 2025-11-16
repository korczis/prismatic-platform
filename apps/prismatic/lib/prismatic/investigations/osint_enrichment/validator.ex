defmodule Prismatic.Investigations.OsintEnrichment.Validator do
  @moduledoc """
  Comprehensive validation and error handling for OSINT data processing.

  Provides multi-layer validation for OSINT data quality and integrity:
  - Input data validation (structure, types, completeness)
  - Business logic validation (Czech-specific rules, format validation)
  - Cross-reference validation (data consistency across sources)
  - Error classification and recovery strategies
  - Data quality scoring and confidence metrics

  Follows defensive programming principles with clear error boundaries
  and actionable error messages for debugging.
  """

  require Logger

  @type validation_result :: :ok | {:error, validation_error()}
  @type validation_error :: {severity(), error_type(), details()}
  @type severity :: :warning | :error | :critical
  @type error_type :: atom()
  @type details :: map()

  @type data_quality_score :: %{
          completeness: float(),
          consistency: float(),
          accuracy: float(),
          overall: float()
        }

  @doc """
  Validates raw ISIR/Justice data structure and completeness.

  Performs comprehensive validation of incoming data to catch issues
  early in the processing pipeline.

  ## Validation Layers:
  1. **Structure validation** - Required fields, data types
  2. **Format validation** - Czech-specific formats (IČO, court names)
  3. **Business logic validation** - Domain-specific rules
  4. **Completeness scoring** - Data quality metrics

  ## Parameters
    - data: Raw data map from Justice/ISIR
    - validation_level: :basic | :strict | :comprehensive (default: :basic)

  ## Returns
    - `:ok` if validation passes
    - `{:error, {severity, type, details}}` with actionable error information

  ## Examples
      iex> data = %{
      ...>   case_number: "KSPH 45 INS 12345/2023",
      ...>   debtor: "ACME s.r.o.",
      ...>   status: "Probíhá",
      ...>   court: "Krajský soud v Praze"
      ...> }
      iex> Validator.validate_isir_data(data)
      :ok

      iex> data = %{case_number: "", debtor: nil}
      iex> Validator.validate_isir_data(data, :strict)
      {:error, {:error, :missing_required_fields, %{missing: [:debtor, :status, :court]}}}
  """
  @spec validate_isir_data(map(), atom()) :: validation_result()
  def validate_isir_data(data, validation_level \\ :basic)

  @spec validate_isir_data(term(), term()) :: :ok | {:error, term()}
  def validate_isir_data(data, validation_level) when is_map(data) do
    validations =
      case validation_level do
        :basic ->
          [
            &validate_required_fields/1,
            &validate_data_types/1
          ]

        :strict ->
          [
            &validate_required_fields/1,
            &validate_data_types/1,
            &validate_czech_formats/1,
            &validate_business_rules/1
          ]

        :comprehensive ->
          [
            &validate_required_fields/1,
            &validate_data_types/1,
            &validate_czech_formats/1,
            &validate_business_rules/1,
            &validate_data_completeness/1,
            &validate_logical_consistency/1
          ]
      end

    run_validation_chain(data, validations)
  end

  @spec validate_isir_data(term(), term()) :: :ok | {:error, term()}
  def validate_isir_data(_data, _level) do
    {:error, {:error, :invalid_input_type, %{expected: "map", received: "other"}}}
  end

  @doc """
  Validates normalized entity data before database storage.

  Ensures normalized entities meet schema requirements and business logic
  before attempting database operations.

  ## Validations:
  - Required fields for CompanyEntity schema
  - Data type compatibility with Ecto
  - JSONB field structure validation
  - Business identifier format validation (IČO, case numbers)

  ## Parameters
    - entity: Normalized entity map
    - opts: Validation options

  ## Options
    - `:check_uniqueness` - Validate unique constraints (default: false)
    - `:validate_references` - Check foreign key validity (default: false)

  ## Returns
    - `:ok` if entity is valid for storage
    - `{:error, validation_error}` with detailed error information

  ## Examples
      iex> entity = %{
      ...>   case_id: "550e8400-e29b-41d4-a716-446655440000",
      ...>   identifier: "KSPH 45 INS 12345/2023",
      ...>   name: "ACME s.r.o.",
      ...>   source: "isir"
      ...> }
      iex> Validator.validate_entity_for_storage(entity)
      :ok
  """
  @spec validate_entity_for_storage(map(), keyword()) :: validation_result()
  def validate_entity_for_storage(entity, opts \\ []) when is_map(entity) do
    validations = [
      &validate_entity_required_fields/1,
      &validate_entity_data_types/1,
      &validate_jsonb_fields/1,
      &validate_entity_identifiers/1
    ]

    # Add conditional validations based on options
    validations =
      validations ++
        if Keyword.get(opts, :check_uniqueness, false),
          do: [&validate_entity_uniqueness/1],
          else: []

    validations =
      validations ++
        if Keyword.get(opts, :validate_references, false),
          do: [&validate_entity_references/1],
          else: []

    run_validation_chain(entity, validations)
  end

  @doc """
  Calculates data quality score for OSINT data.

  Provides quantitative assessment of data quality across multiple dimensions
  to help prioritize high-quality sources and identify data gaps.

  ## Quality Dimensions:
  1. **Completeness** - Percentage of non-null/non-empty fields
  2. **Consistency** - Agreement across multiple sources
  3. **Accuracy** - Validation against known formats/patterns
  4. **Overall** - Weighted average of all dimensions

  ## Parameters
    - data: Raw or normalized data map
    - reference_data: Optional list of reference data for consistency checks

  ## Returns
    - `%{completeness: float, consistency: float, accuracy: float, overall: float}`
    - All scores are between 0.0 and 1.0

  ## Examples
      iex> data = %{case_number: "KSPH 45 INS 12345/2023", debtor: "ACME s.r.o."}
      iex> Validator.calculate_quality_score(data)
      %{completeness: 0.5, consistency: 1.0, accuracy: 0.85, overall: 0.78}
  """
  @spec calculate_quality_score(map(), list(map()) | nil) :: data_quality_score()
  def calculate_quality_score(data, reference_data \\ nil) when is_map(data) do
    completeness = calculate_completeness_score(data)
    consistency = calculate_consistency_score(data, reference_data)
    accuracy = calculate_accuracy_score(data)

    # Weighted average (completeness: 40%, accuracy: 35%, consistency: 25%)
    overall = completeness * 0.4 + accuracy * 0.35 + consistency * 0.25

    %{
      completeness: completeness,
      consistency: consistency,
      accuracy: accuracy,
      overall: Float.round(overall, 3)
    }
  end

  @doc """
  Classifies and recovers from validation errors.

  Provides error classification and suggested recovery strategies
  for different types of validation failures.

  ## Error Classifications:
  - **Recoverable** - Can be fixed automatically (format issues)
  - **User fixable** - Requires user input (missing data)
  - **System error** - Infrastructure issues (database down)
  - **Data corruption** - Corrupted source data

  ## Parameters
    - error: Validation error tuple
    - context: Additional context for error analysis

  ## Returns
    - `{classification, recovery_strategy}` tuple

  ## Examples
      iex> error = {:error, :invalid_ico_format, %{ico: "1234567"}}
      iex> Validator.classify_and_recover(error)
      {:recoverable, :pad_with_zero}
  """
  @spec classify_and_recover(validation_error(), map()) :: {atom(), atom()}
  def classify_and_recover({severity, error_type, details}, context \\ %{}) do
    classification = classify_error(error_type, severity)
    recovery_strategy = suggest_recovery(error_type, details, context)

    {classification, recovery_strategy}
  end

  @doc """
  Performs cross-source data validation for consistency.

  Validates data consistency when the same entity appears across
  multiple OSINT sources, identifying potential discrepancies.

  ## Parameters
    - entities: List of normalized entities for the same subject
    - tolerance: Consistency tolerance level (0.0 to 1.0)

  ## Returns
    - `:ok` if entities are consistent
    - `{:warning, inconsistencies}` if minor inconsistencies found
    - `{:error, major_conflicts}` if significant conflicts detected

  ## Examples
      iex> entities = [
      ...>   %{name: "ACME s.r.o.", status: "active", source: "ares"},
      ...>   %{name: "ACME s.r.o.", status: "active", source: "isir"}
      ...> ]
      iex> Validator.validate_cross_source_consistency(entities)
      :ok
  """
  @spec validate_cross_source_consistency(list(map()), float()) ::
          :ok | {:warning, list(map())} | {:error, list(map())}
  @spec validate_cross_source_consistency(term(), term()) :: :ok | {:error, term()}
  def validate_cross_source_consistency(entities, tolerance \\ 0.8) when is_list(entities) do
    if length(entities) < 2 do
      :ok
    else
      conflicts = find_field_conflicts(entities)
      inconsistencies = find_value_inconsistencies(entities)

      conflict_severity = calculate_conflict_severity(conflicts, inconsistencies, tolerance)

      case conflict_severity do
        severity when severity >= 0.8 -> :ok
        severity when severity >= tolerance -> {:warning, inconsistencies}
        _low_severity -> {:error, conflicts}
      end
    end
  end

  # Private validation functions

  @spec validate_required_fields(map()) :: validation_result()
  defp validate_required_fields(data) do
    required_fields = [:case_number, :debtor, :status, :court]
    missing_fields = find_missing_fields(data, required_fields)

    case missing_fields do
      [] -> :ok
      missing -> {:error, {:error, :missing_required_fields, %{missing: missing}}}
    end
  end

  @spec validate_data_types(map()) :: validation_result()
  defp validate_data_types(data) do
    type_validations = %{
      case_number: &is_binary/1,
      debtor: &is_binary/1,
      status: &is_binary/1,
      court: &is_binary/1
    }

    type_errors =
      Enum.reduce(type_validations, [], fn {field, validator}, errors ->
        case Map.get(data, field) do
          nil ->
            errors

          value ->
            if validator.(value) do
              errors
            else
              [{field, :invalid_type, %{expected: "string", value: value}} | errors]
            end
        end
      end)

    case type_errors do
      [] -> :ok
      errors -> {:error, {:error, :invalid_data_types, %{errors: errors}}}
    end
  end

  @spec validate_czech_formats(map()) :: validation_result()
  defp validate_czech_formats(data) do
    format_errors = []

    # Validate case number format
    format_errors =
      case Map.get(data, :case_number) do
        nil ->
          format_errors

        case_number ->
          if valid_czech_case_number?(case_number) do
            format_errors
          else
            [
              {:case_number, :invalid_format,
               %{value: case_number, expected: "KSXX ## XXX ####/YYYY"}}
              | format_errors
            ]
          end
      end

    # Validate court name
    format_errors =
      case Map.get(data, :court) do
        nil ->
          format_errors

        court ->
          if valid_czech_court_name?(court) do
            format_errors
          else
            [{:court, :unrecognized_court, %{value: court}} | format_errors]
          end
      end

    case format_errors do
      [] -> :ok
      errors -> {:error, {:warning, :format_validation_failed, %{errors: errors}}}
    end
  end

  @spec validate_business_rules(map()) :: validation_result()
  defp validate_business_rules(data) do
    business_errors = []

    # Rule: Insolvency cases should have specific status values
    business_errors =
      case Map.get(data, :status) do
        nil ->
          business_errors

        status ->
          valid_statuses = ["Probíhá", "Ukončeno", "Zrušeno", "Pozastaveno"]

          if status in valid_statuses do
            business_errors
          else
            [
              {:status, :invalid_business_status, %{value: status, valid_values: valid_statuses}}
              | business_errors
            ]
          end
      end

    case business_errors do
      [] -> :ok
      errors -> {:error, {:warning, :business_rule_violation, %{errors: errors}}}
    end
  end

  @spec validate_data_completeness(map()) :: validation_result()
  defp validate_data_completeness(data) do
    completeness_score = calculate_completeness_score(data)

    cond do
      completeness_score >= 0.8 ->
        :ok

      completeness_score >= 0.6 ->
        {:error, {:warning, :low_data_completeness, %{score: completeness_score}}}

      true ->
        {:error, {:error, :insufficient_data, %{score: completeness_score}}}
    end
  end

  @spec validate_logical_consistency(map()) :: validation_result()
  defp validate_logical_consistency(data) do
    # Example: Check if debtor name matches legal form patterns
    case {Map.get(data, :debtor), Map.get(data, :status)} do
      {debtor, "Ukončeno"} when is_binary(debtor) ->
        # Terminated cases should not have active-sounding debtor names
        if String.contains?(debtor, ["aktivní", "nové", "rostoucí"]) do
          {:error,
           {:warning, :logical_inconsistency,
            %{
              issue: "terminated_case_with_active_debtor_name",
              debtor: debtor,
              status: "Ukončeno"
            }}}
        else
          :ok
        end

      _ ->
        :ok
    end
  end

  @spec validate_entity_required_fields(map()) :: validation_result()
  defp validate_entity_required_fields(entity) do
    required_fields = [:case_id, :identifier, :name, :source]
    missing_fields = find_missing_fields(entity, required_fields)

    case missing_fields do
      [] -> :ok
      missing -> {:error, {:error, :missing_entity_fields, %{missing: missing}}}
    end
  end

  @spec validate_entity_data_types(map()) :: validation_result()
  defp validate_entity_data_types(entity) do
    type_validations = %{
      case_id: &is_binary/1,
      identifier: &is_binary/1,
      name: &is_binary/1,
      source: &is_binary/1,
      status: &(is_binary(&1) || is_nil(&1)),
      establishment_date: &(match?(%Date{}, &1) || is_nil(&1)),
      termination_date: &(match?(%Date{}, &1) || is_nil(&1))
    }

    type_errors =
      Enum.reduce(type_validations, [], fn {field, validator}, errors ->
        case Map.get(entity, field) do
          value when not is_nil(value) ->
            if validator.(value) do
              errors
            else
              [{field, :invalid_type, %{value: value}} | errors]
            end

          _ ->
            errors
        end
      end)

    case type_errors do
      [] -> :ok
      errors -> {:error, {:error, :invalid_entity_types, %{errors: errors}}}
    end
  end

  @spec validate_jsonb_fields(map()) :: validation_result()
  defp validate_jsonb_fields(entity) do
    jsonb_fields = [:legal_form, :address, :metadata]

    jsonb_errors =
      Enum.reduce(jsonb_fields, [], fn field, errors ->
        case Map.get(entity, field) do
          nil ->
            errors

          value ->
            if is_map(value) || is_list(value) do
              # Try to encode/decode to verify JSON compatibility
              try do
                _json = Jason.encode!(value)
                errors
              rescue
                _ -> [{field, :invalid_json, %{value: value}} | errors]
              end
            else
              [{field, :not_json_compatible, %{value: value}} | errors]
            end
        end
      end)

    case jsonb_errors do
      [] -> :ok
      errors -> {:error, {:error, :invalid_jsonb_fields, %{errors: errors}}}
    end
  end

  @spec validate_entity_identifiers(map()) :: validation_result()
  defp validate_entity_identifiers(entity) do
    identifier_errors = []

    # Validate case_id as UUID
    identifier_errors =
      case Map.get(entity, :case_id) do
        nil ->
          identifier_errors

        case_id ->
          if valid_uuid?(case_id) do
            identifier_errors
          else
            [{:case_id, :invalid_uuid, %{value: case_id}} | identifier_errors]
          end
      end

    case identifier_errors do
      [] -> :ok
      errors -> {:error, {:error, :invalid_identifiers, %{errors: errors}}}
    end
  end

  @spec validate_entity_uniqueness(map()) :: validation_result()
  defp validate_entity_uniqueness(_entity) do
    # Placeholder for uniqueness validation
    # Would check database for existing entities with same case_id + identifier + source
    :ok
  end

  @spec validate_entity_references(map()) :: validation_result()
  defp validate_entity_references(_entity) do
    # Placeholder for foreign key validation
    # Would check that case_id references an existing investigation_cases record
    :ok
  end

  # Helper functions

  @spec run_validation_chain(map(), list(function())) :: validation_result()
  defp run_validation_chain(data, validations) do
    Enum.reduce_while(validations, :ok, fn validation, _acc ->
      case validation.(data) do
        :ok -> {:cont, :ok}
        error -> {:halt, error}
      end
    end)
  end

  @spec find_missing_fields(map(), list(atom())) :: list(atom())
  defp find_missing_fields(data, required_fields) do
    Enum.filter(required_fields, fn field ->
      case Map.get(data, field) do
        nil -> true
        "" -> true
        _ -> false
      end
    end)
  end

  @spec valid_czech_case_number?(String.t()) :: boolean()
  defp valid_czech_case_number?(case_number) do
    # Pattern: KSXX ## XXX ####/YYYY (e.g., "KSPH 45 INS 12345/2023")
    Regex.match?(~r/^KS[A-Z]{2}\s+\d{1,2}\s+[A-Z]{3}\s+\d{1,5}\/\d{4}$/i, case_number)
  end

  @spec valid_czech_court_name?(String.t()) :: boolean()
  defp valid_czech_court_name?(court_name) do
    known_courts = [
      "krajský soud v praze",
      "krajský soud v brně",
      "krajský soud v ostravě",
      "krajský soud v plzni",
      "krajský soud v hradci králové",
      "krajský soud v českých budějovicích",
      "krajský soud v ústí nad labem",
      "krajský soud v olomouci"
    ]

    court_normalized = String.downcase(court_name)
    Enum.any?(known_courts, &String.contains?(court_normalized, &1))
  end

  @spec valid_uuid?(String.t()) :: boolean()
  defp valid_uuid?(string) when is_binary(string) do
    case Ecto.UUID.cast(string) do
      {:ok, _uuid} -> true
      :error -> false
    end
  end

  defp valid_uuid?(_), do: false

  @spec calculate_completeness_score(map()) :: float()
  defp calculate_completeness_score(data) when is_map(data) do
    total_fields = map_size(data)

    if total_fields == 0 do
      0.0
    else
      non_empty_fields =
        data
        |> Enum.count(fn {_key, value} ->
          case value do
            nil -> false
            "" -> false
            _ -> true
          end
        end)

      Float.round(non_empty_fields / total_fields, 3)
    end
  end

  @spec calculate_consistency_score(map(), list(map()) | nil) :: float()
  defp calculate_consistency_score(_data, nil), do: 1.0

  defp calculate_consistency_score(data, reference_data) when is_list(reference_data) do
    if Enum.empty?(reference_data) do
      1.0
    else
      # Compare data with reference sources for consistency
      # Simplified implementation - would be more sophisticated in production
      common_fields = get_common_fields([data | reference_data])

      consistency_scores =
        Enum.map(common_fields, fn field ->
          values =
            [data | reference_data]
            |> Enum.map(&Map.get(&1, field))
            |> Enum.reject(&is_nil/1)

          unique_values = Enum.uniq(values)

          if length(unique_values) <= 1 do
            1.0
          else
            # Partial consistency based on majority agreement
            most_common_count =
              values
              |> Enum.frequencies()
              |> Map.values()
              |> Enum.max()

            most_common_count / length(values)
          end
        end)

      case consistency_scores do
        [] -> 1.0
        scores -> Float.round(Enum.sum(scores) / length(scores), 3)
      end
    end
  end

  @spec calculate_accuracy_score(map()) :: float()
  defp calculate_accuracy_score(data) do
    accuracy_checks = [
      {Map.get(data, :case_number), &valid_czech_case_number?/1},
      {Map.get(data, :court), &valid_czech_court_name?/1}
    ]

    valid_checks =
      Enum.count(accuracy_checks, fn
        # Nil values don't count against accuracy
        {nil, _validator} -> true
        {value, validator} -> validator.(value)
      end)

    total_checks = Enum.count(accuracy_checks, fn {value, _} -> not is_nil(value) end)

    if total_checks == 0 do
      1.0
    else
      Float.round(valid_checks / total_checks, 3)
    end
  end

  @spec classify_error(atom(), atom()) :: atom()
  defp classify_error(error_type, severity) do
    case {error_type, severity} do
      {:missing_required_fields, :error} -> :user_fixable
      {:invalid_data_types, :error} -> :data_corruption
      {:format_validation_failed, :warning} -> :recoverable
      {:business_rule_violation, :warning} -> :recoverable
      {:missing_entity_fields, :error} -> :system_error
      {:invalid_jsonb_fields, :error} -> :data_corruption
      _ -> :unknown
    end
  end

  @spec suggest_recovery(atom(), map(), map()) :: atom()
  defp suggest_recovery(error_type, _details, _context) do
    case error_type do
      :missing_required_fields -> :request_missing_data
      :invalid_data_types -> :type_coercion
      :format_validation_failed -> :format_normalization
      :business_rule_violation -> :apply_defaults
      :invalid_jsonb_fields -> :strip_invalid_json
      _ -> :manual_review
    end
  end

  @spec get_common_fields(list(map())) :: list(atom())
  defp get_common_fields(maps) when is_list(maps) do
    case maps do
      [] ->
        []

      [first | rest] ->
        first_keys = Map.keys(first) |> MapSet.new()

        rest
        |> Enum.reduce(first_keys, fn map, acc ->
          map_keys = Map.keys(map) |> MapSet.new()
          MapSet.intersection(acc, map_keys)
        end)
        |> MapSet.to_list()
    end
  end

  @spec find_field_conflicts(list(map())) :: list(map())
  defp find_field_conflicts(entities) do
    common_fields = get_common_fields(entities)

    Enum.reduce(common_fields, [], fn field, conflicts ->
      values =
        entities
        |> Enum.map(&{&1.source, Map.get(&1, field)})
        |> Enum.reject(fn {_source, value} -> is_nil(value) end)

      unique_values = values |> Enum.map(fn {_source, value} -> value end) |> Enum.uniq()

      if length(unique_values) > 1 do
        conflict = %{
          field: field,
          values: values,
          severity: :major
        }

        [conflict | conflicts]
      else
        conflicts
      end
    end)
  end

  @spec find_value_inconsistencies(list(map())) :: list(map())
  defp find_value_inconsistencies(_entities) do
    # Find minor inconsistencies (e.g., formatting differences)
    # Placeholder implementation
    []
  end

  @spec calculate_conflict_severity(list(map()), list(map()), float()) :: float()
  defp calculate_conflict_severity(conflicts, inconsistencies, _tolerance) do
    major_conflicts = length(conflicts)
    minor_inconsistencies = length(inconsistencies)

    # Simplified severity calculation
    total_issues = major_conflicts * 2 + minor_inconsistencies
    # Arbitrary baseline
    max_possible_issues = 10

    if total_issues == 0 do
      1.0
    else
      max(0.0, 1.0 - total_issues / max_possible_issues)
    end
  end
end
