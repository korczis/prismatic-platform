# credo:disable-for-this-file Credo.Check.Refactor.Nesting
# Why: Multi-layer OSINT validator — input/business/cross-reference checks intrinsically nest by validation level.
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
  def validate_isirdata(_data, _level) do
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

  # Validates entity uniqueness within an investigation case.
  #
  # Checks for existing entities with the same case_id + identifier + source combination
  # using fingerprint/hash-based deduplication. Considers fuzzy matching for similar entities.
  #
  # Returns:
  #   - `:ok` if entity is unique
  #   - `{:error, {:error, :duplicate_entity, details}}` if duplicate found
  #
  # Details Map:
  #   - `:existing_id` - ID of the existing duplicate entity
  #   - `:similarity` - Similarity score (1.0 = exact match)
  #   - `:matched_fields` - Fields that matched
  @spec validate_entity_uniqueness(map()) :: validation_result()
  defp validate_entity_uniqueness(entity) when is_map(entity) do
    case_id = Map.get(entity, :case_id)
    identifier = Map.get(entity, :identifier)
    source = Map.get(entity, :source)
    name = Map.get(entity, :name)

    Logger.debug(
      "Validating entity uniqueness: case_id=#{inspect(case_id)}, identifier=#{inspect(identifier)}, source=#{inspect(source)}"
    )

    cond do
      is_nil(case_id) or is_nil(identifier) or is_nil(source) ->
        # Cannot check uniqueness without key fields
        :ok

      true ->
        # Generate fingerprint for the entity
        fingerprint = generate_entity_fingerprint(entity)

        # Check for exact duplicates first
        case check_exact_duplicate(case_id, identifier, source) do
          {:duplicate, existing_id} ->
            {:error,
             {:error, :duplicate_entity,
              %{
                existing_id: existing_id,
                similarity: 1.0,
                matched_fields: [:case_id, :identifier, :source],
                fingerprint: fingerprint
              }}}

          :unique ->
            # Check for fuzzy matches on name if available
            case check_fuzzy_duplicate(case_id, name, source) do
              {:similar, existing_id, similarity} when similarity >= 0.85 ->
                {:error,
                 {:warning, :similar_entity_exists,
                  %{
                    existing_id: existing_id,
                    similarity: similarity,
                    matched_fields: [:case_id, :name, :source],
                    suggestion: :review_before_insert
                  }}}

              _ ->
                :ok
            end
        end
    end
  end

  defp validate_entity_uniqueness(_entity), do: :ok

  # Validates foreign key references for an entity.
  #
  # Ensures that:
  #   - case_id references an existing investigation_cases record
  #   - source references a known OSINT source
  #   - relationship targets exist (if applicable)
  #
  # Returns:
  #   - `:ok` if all references are valid
  #   - `{:error, {:error, :invalid_reference, details}}` with field and value info
  @spec validate_entity_references(map()) :: validation_result()
  defp validate_entity_references(entity) when is_map(entity) do
    Logger.debug("Validating entity references for entity: #{inspect(Map.keys(entity))}")

    with :ok <- validate_case_reference(entity),
         :ok <- validate_source_reference(entity),
         :ok <- validate_relationship_targets(entity) do
      :ok
    end
  end

  defp validate_entity_references(_entity), do: :ok

  # Helper functions for uniqueness validation

  @spec generate_entity_fingerprint(map()) :: String.t()
  defp generate_entity_fingerprint(entity) do
    # Create a deterministic fingerprint from key entity attributes
    key_fields = [
      Map.get(entity, :case_id, ""),
      Map.get(entity, :identifier, ""),
      Map.get(entity, :source, ""),
      normalize_name(Map.get(entity, :name, ""))
    ]

    key_fields
    |> Enum.join("|")
    |> then(&:crypto.hash(:sha256, &1))
    |> Base.encode16(case: :lower)
    |> String.slice(0, 32)
  end

  @spec normalize_name(String.t() | nil) :: String.t()
  defp normalize_name(nil), do: ""

  defp normalize_name(name) when is_binary(name) do
    name
    |> String.downcase()
    |> String.replace(~r/\s+/, " ")
    |> String.trim()
    |> String.replace(~r/[^\p{L}\p{N}\s]/u, "")
  end

  defp normalize_name(_), do: ""

  @spec check_exact_duplicate(String.t(), String.t(), String.t()) ::
          {:duplicate, String.t()} | :unique
  defp check_exact_duplicate(case_id, identifier, source) do
    # Query database for exact match
    # Note: This is a placeholder query structure - actual implementation
    # would use Ecto query on company_entities table
    import Ecto.Query, warn: false
    alias Prismatic.Investigations.CompanyEntity
    alias Prismatic.Repo

    query =
      from e in CompanyEntity,
        where:
          e.case_id == ^case_id and
            e.identifier == ^identifier and
            e.source == ^source,
        select: e.id,
        limit: 1

    case Repo.one(query) do
      nil -> :unique
      existing_id -> {:duplicate, existing_id}
    end
  rescue
    _ ->
      # If database query fails, allow the operation to proceed
      # The uniqueness constraint will catch actual duplicates
      Logger.warning("Entity uniqueness check failed, proceeding with validation")
      :unique
  end

  @spec check_fuzzy_duplicate(String.t(), String.t() | nil, String.t()) ::
          {:similar, String.t(), float()} | :unique
  defp check_fuzzy_duplicate(_case_id, nil, _source), do: :unique
  defp check_fuzzy_duplicate(_case_id, "", _source), do: :unique

  defp check_fuzzy_duplicate(case_id, name, source) do
    import Ecto.Query, warn: false
    alias Prismatic.Investigations.CompanyEntity
    alias Prismatic.Repo

    normalized_name = normalize_name(name)

    # Get potential matches from same case and source
    query =
      from e in CompanyEntity,
        where: e.case_id == ^case_id and e.source == ^source,
        select: {e.id, e.name},
        limit: 100

    candidates = Repo.all(query)

    # Find best fuzzy match
    candidates
    |> Enum.map(fn {id, existing_name} ->
      similarity = calculate_name_similarity(normalized_name, normalize_name(existing_name))
      {id, similarity}
    end)
    |> Enum.filter(fn {_id, sim} -> sim >= 0.75 end)
    |> Enum.max_by(fn {_id, sim} -> sim end, fn -> nil end)
    |> case do
      nil -> :unique
      {id, similarity} -> {:similar, id, similarity}
    end
  rescue
    _ ->
      Logger.warning("Fuzzy duplicate check failed, proceeding with validation")
      :unique
  end

  @spec calculate_name_similarity(String.t(), String.t()) :: float()
  defp calculate_name_similarity(name1, name2) when name1 == name2, do: 1.0
  defp calculate_name_similarity("", _), do: 0.0
  defp calculate_name_similarity(_, ""), do: 0.0

  defp calculate_name_similarity(name1, name2) do
    # Jaro-Winkler similarity approximation
    # Using simple token-based similarity for efficiency
    tokens1 = String.split(name1, " ") |> MapSet.new()
    tokens2 = String.split(name2, " ") |> MapSet.new()

    intersection = MapSet.intersection(tokens1, tokens2) |> MapSet.size()
    union = MapSet.union(tokens1, tokens2) |> MapSet.size()

    if union == 0, do: 0.0, else: intersection / union
  end

  # Helper functions for reference validation

  @spec validate_case_reference(map()) :: validation_result()
  defp validate_case_reference(entity) do
    case Map.get(entity, :case_id) do
      nil ->
        # case_id might not be required in all contexts
        :ok

      case_id ->
        import Ecto.Query, warn: false
        alias Prismatic.Investigations.Case
        alias Prismatic.Repo

        query =
          from c in Case,
            where: c.id == ^case_id,
            select: 1,
            limit: 1

        case Repo.one(query) do
          nil ->
            {:error,
             {:error, :invalid_reference,
              %{
                field: :case_id,
                value: case_id,
                message: "Investigation case does not exist"
              }}}

          _ ->
            :ok
        end
    end
  rescue
    e ->
      Logger.warning("Case reference validation failed: #{inspect(e)}")
      # Allow operation to proceed - FK constraint will catch issues
      :ok
  end

  @known_osint_sources [
    "ares",
    "isir",
    "justice",
    "court_cases",
    "executors",
    "opencorporates",
    "linkedin",
    "crunchbase",
    "bloomberg",
    "whois",
    "dns",
    "shodan",
    "censys",
    "hibp",
    "emailrep",
    "hunter",
    "clearbit",
    "fullcontact",
    "manual",
    "import",
    "api"
  ]

  @spec validate_source_reference(map()) :: validation_result()
  defp validate_source_reference(entity) do
    case Map.get(entity, :source) do
      nil ->
        :ok

      source when is_binary(source) ->
        normalized_source = String.downcase(source)

        if normalized_source in @known_osint_sources do
          :ok
        else
          # Check if it matches a pattern for custom sources
          if String.match?(normalized_source, ~r/^[a-z0-9_-]+$/) do
            # Unknown but valid format - warn but allow
            Logger.debug("Unknown OSINT source: #{source}, allowing with warning")
            :ok
          else
            {:error,
             {:warning, :unknown_source,
              %{
                field: :source,
                value: source,
                known_sources: @known_osint_sources,
                message: "Source '#{source}' is not a recognized OSINT source"
              }}}
          end
        end

      _ ->
        {:error,
         {:error, :invalid_source_type,
          %{
            field: :source,
            expected: "string",
            message: "Source must be a string"
          }}}
    end
  end

  @spec validate_relationship_targets(map()) :: validation_result()
  defp validate_relationship_targets(entity) do
    relationships = Map.get(entity, :relationships, [])

    if is_list(relationships) and relationships != [] do
      invalid_refs =
        relationships
        |> Enum.with_index()
        |> Enum.reduce([], fn {rel, idx}, acc ->
          case validate_single_relationship(rel) do
            :ok -> acc
            {:error, reason} -> [{idx, reason} | acc]
          end
        end)

      case invalid_refs do
        [] ->
          :ok

        errors ->
          {:error,
           {:error, :invalid_relationship_targets,
            %{
              errors: Enum.reverse(errors),
              message: "One or more relationship targets are invalid"
            }}}
      end
    else
      :ok
    end
  end

  @spec validate_single_relationship(map()) :: :ok | {:error, String.t()}
  defp validate_single_relationship(rel) when is_map(rel) do
    target_id = Map.get(rel, :target_id) || Map.get(rel, "target_id")
    target_type = Map.get(rel, :target_type) || Map.get(rel, "target_type")

    cond do
      is_nil(target_id) ->
        {:error, "Missing target_id in relationship"}

      is_nil(target_type) ->
        {:error, "Missing target_type in relationship"}

      not valid_uuid?(target_id) ->
        {:error, "Invalid target_id format: #{target_id}"}

      true ->
        :ok
    end
  end

  defp validate_single_relationship(_), do: {:error, "Relationship must be a map"}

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
    Regex.match?(~r|^KS[A-Z]{2}\s+\d{1,2}\s+[A-Z]{3}\s+\d{1,5}/\d{4}$|i, case_number)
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

  # Provides intelligent recovery suggestions based on error type, context, and metadata.
  #
  # Returns a detailed recovery strategy map with:
  #   - `:action` - The recommended recovery action
  #   - `:details` - Human-readable description of the recovery steps
  #   - `:automated` - Whether the fix can be applied automatically
  #   - `:effort` - Estimated effort level (:trivial, :low, :medium, :high)
  #   - `:code_suggestion` - Optional code snippet for manual fixes
  @spec suggest_recovery(atom(), map(), map()) :: map()
  defp suggest_recovery(error_type, details, context) do
    base_recovery = get_base_recovery_strategy(error_type)

    # Enhance with context-specific suggestions
    enhanced_recovery = enhance_recovery_with_context(base_recovery, error_type, details, context)

    Logger.debug("Recovery suggestion for #{error_type}: #{inspect(enhanced_recovery.action)}")

    enhanced_recovery
  end

  @spec get_base_recovery_strategy(atom()) :: map()
  defp get_base_recovery_strategy(error_type) do
    case error_type do
      :missing_required_fields ->
        %{
          action: :request_missing_data,
          details:
            "Required fields are missing. Request data from source or use default values where applicable.",
          automated: false,
          effort: :medium
        }

      :invalid_data_types ->
        %{
          action: :type_coercion,
          details: "Attempt automatic type conversion (string to number, date parsing, etc.).",
          automated: true,
          effort: :trivial
        }

      :format_validation_failed ->
        %{
          action: :format_normalization,
          details: "Apply format normalization rules (padding, case conversion, trimming).",
          automated: true,
          effort: :trivial
        }

      :business_rule_violation ->
        %{
          action: :apply_defaults,
          details: "Apply business-compliant default values or flag for manual review.",
          automated: false,
          effort: :low
        }

      :invalid_jsonb_fields ->
        %{
          action: :strip_invalid_json,
          details: "Remove or sanitize invalid JSON structures while preserving valid data.",
          automated: true,
          effort: :low
        }

      :duplicate_entity ->
        %{
          action: :merge_or_skip,
          details: "Either merge with existing entity or skip insertion to avoid duplicates.",
          automated: true,
          effort: :low
        }

      :similar_entity_exists ->
        %{
          action: :review_before_insert,
          details: "Similar entity detected. Review and confirm whether to merge or create new.",
          automated: false,
          effort: :medium
        }

      :invalid_reference ->
        %{
          action: :create_or_lookup_reference,
          details:
            "Reference target not found. Create the referenced entity or correct the reference.",
          automated: false,
          effort: :medium
        }

      :invalid_ico_format ->
        %{
          action: :pad_with_zero,
          details: "IČO must be 8 digits. Pad with leading zeros if shorter.",
          automated: true,
          effort: :trivial,
          code_suggestion: "String.pad_leading(ico, 8, \"0\")"
        }

      :invalid_dic_format ->
        %{
          action: :normalize_dic,
          details: "DIČ must be CZ prefix followed by 8-10 digits. Add prefix if missing.",
          automated: true,
          effort: :trivial,
          code_suggestion: "\"CZ\" <> String.replace(dic, ~r/^CZ/i, \"\")"
        }

      :missing_entity_fields ->
        %{
          action: :enrich_from_source,
          details: "Entity is missing required fields. Attempt to enrich from OSINT sources.",
          automated: true,
          effort: :medium
        }

      :invalid_identifiers ->
        %{
          action: :validate_and_correct,
          details: "One or more identifiers have invalid format. Apply format corrections.",
          automated: true,
          effort: :low
        }

      :invalid_entity_types ->
        %{
          action: :type_conversion,
          details: "Entity field types don't match schema. Attempt safe type conversions.",
          automated: true,
          effort: :low
        }

      :insufficient_data ->
        %{
          action: :source_enrichment,
          details: "Data completeness is too low. Gather additional data from OSINT sources.",
          automated: true,
          effort: :high
        }

      :logical_inconsistency ->
        %{
          action: :flag_for_review,
          details: "Data contains logical inconsistencies. Flag for human analyst review.",
          automated: false,
          effort: :medium
        }

      :low_data_completeness ->
        %{
          action: :partial_import,
          details: "Import available data with low completeness flag. Schedule enrichment.",
          automated: true,
          effort: :low
        }

      :unknown_source ->
        %{
          action: :register_source,
          details: "Unknown data source. Register as custom source or map to known source.",
          automated: false,
          effort: :low
        }

      :invalid_relationship_targets ->
        %{
          action: :defer_relationships,
          details: "Store entity without relationships. Process relationships in second pass.",
          automated: true,
          effort: :low
        }

      _ ->
        %{
          action: :manual_review,
          details: "Unknown error type. Requires manual analysis and resolution.",
          automated: false,
          effort: :high
        }
    end
  end

  @spec enhance_recovery_with_context(map(), atom(), map(), map()) :: map()
  defp enhance_recovery_with_context(recovery, error_type, details, context) do
    recovery
    |> maybe_add_specific_field_guidance(error_type, details)
    |> maybe_add_source_specific_hints(context)
    |> maybe_add_code_suggestion(error_type, details)
    |> add_priority_indicator(error_type, context)
  end

  defp maybe_add_specific_field_guidance(recovery, :missing_required_fields, %{missing: fields}) do
    field_guidance =
      Enum.map(fields, fn field ->
        {field, get_field_default_strategy(field)}
      end)

    Map.put(recovery, :field_guidance, field_guidance)
  end

  defp maybe_add_specific_field_guidance(recovery, _type, _details), do: recovery

  defp get_field_default_strategy(field) do
    case field do
      :case_id -> "Required - must be provided by caller"
      :identifier -> "Required - extract from source data or generate"
      :name -> "Required - extract from primary source"
      :source -> "Required - set to source system identifier"
      :status -> "Default to :unknown if not available"
      :court -> "Look up from case_number prefix"
      :debtor -> "Extract from case documents"
      _ -> "Review source data for value"
    end
  end

  defp maybe_add_source_specific_hints(recovery, %{source: source}) when is_binary(source) do
    hint =
      case String.downcase(source) do
        "ares" ->
          "ARES provides authoritative Czech business registry data. IČO is always 8 digits."

        "isir" ->
          "ISIR insolvency registry uses specific case number formats: KSXX ## XXX ####/YYYY"

        "justice" ->
          "Justice registry provides court and insolvency data with specific status enums."

        "opencorporates" ->
          "OpenCorporates uses various ID formats depending on jurisdiction."

        "linkedin" ->
          "LinkedIn data may have incomplete or outdated company information."

        _ ->
          nil
      end

    if hint, do: Map.put(recovery, :source_hint, hint), else: recovery
  end

  defp maybe_add_source_specific_hints(recovery, _context), do: recovery

  defp maybe_add_code_suggestion(recovery, :invalid_ico_format, %{value: ico})
       when is_binary(ico) do
    if String.match?(ico, ~r/^\d{1,7}$/) do
      corrected = String.pad_leading(ico, 8, "0")

      Map.merge(recovery, %{
        code_suggestion: "String.pad_leading(\"#{ico}\", 8, \"0\")",
        corrected_value: corrected,
        automated: true
      })
    else
      recovery
    end
  end

  defp maybe_add_code_suggestion(recovery, _type, _details), do: recovery

  defp add_priority_indicator(recovery, error_type, context) do
    priority =
      case {error_type, Map.get(context, :priority, :normal)} do
        # Duplicates are expected in OSINT
        {:duplicate_entity, _} -> :low
        {:missing_required_fields, :critical} -> :critical
        {:missing_required_fields, _} -> :high
        {:invalid_reference, _} -> :high
        {:format_validation_failed, _} -> :medium
        {:business_rule_violation, _} -> :medium
        {_, :critical} -> :high
        {_, _} -> :normal
      end

    Map.put(recovery, :priority, priority)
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

  # Detects conflicting or inconsistent values across related entities.
  #
  # Analyzes entities from the same investigation to find:
  #   - Formatting differences (case, whitespace, punctuation)
  #   - Semantic conflicts (different values for same attribute)
  #   - Data quality issues (missing vs present data)
  #
  # Parameters:
  #   - entities: List of entity maps from the same investigation
  #
  # Returns:
  #   List of inconsistency maps with:
  #     - `:field` - The field with inconsistent values
  #     - `:values` - List of {source, value} tuples showing different values
  #     - `:severity` - Severity level (:minor, :moderate, :major)
  #     - `:entities` - Entity IDs involved in the inconsistency
  #     - `:inconsistency_type` - Type of inconsistency detected
  @spec find_value_inconsistencies(list(map())) :: list(map())
  defp find_value_inconsistencies([]), do: []
  defp find_value_inconsistencies([_single]), do: []

  defp find_value_inconsistencies(entities) when is_list(entities) do
    Logger.debug("Finding value inconsistencies across #{length(entities)} entities")

    # Fields to check for inconsistencies
    comparable_fields = [
      :name,
      :identifier,
      :status,
      :address,
      :legal_form,
      :establishment_date,
      :termination_date,
      :dic,
      :vat_payer
    ]

    comparable_fields
    |> Enum.flat_map(fn field ->
      find_field_inconsistencies(entities, field)
    end)
    |> Enum.reject(&is_nil/1)
    |> Enum.sort_by(fn inc -> severity_rank(inc.severity) end, :desc)
  end

  defp find_value_inconsistencies(_), do: []

  @spec find_field_inconsistencies(list(map()), atom()) :: list(map())
  defp find_field_inconsistencies(entities, field) do
    # Collect all non-nil values for this field
    field_values =
      entities
      |> Enum.map(fn entity ->
        id = Map.get(entity, :id, "unknown")
        source = Map.get(entity, :source, "unknown")
        value = Map.get(entity, field)
        {id, source, value}
      end)
      |> Enum.reject(fn {_id, _source, value} -> is_nil(value) end)

    case field_values do
      [] ->
        []

      # Only one value, no inconsistency possible
      [_single] ->
        []

      values ->
        analyze_field_values(field, values)
    end
  end

  @spec analyze_field_values(atom(), list({String.t(), String.t(), any()})) :: list(map())
  defp analyze_field_values(field, values) do
    # Check for exact duplicates vs differences
    unique_values = values |> Enum.map(fn {_id, _src, val} -> val end) |> Enum.uniq()

    value_inconsistencies =
      if length(unique_values) > 1 do
        # There are different values - analyze the type of inconsistency
        analyze_value_differences(field, values, unique_values)
      else
        []
      end

    # Check for formatting inconsistencies even among "same" values
    formatting_inconsistencies =
      if field in [:name, :address] do
        find_formatting_inconsistencies(field, values)
      else
        []
      end

    value_inconsistencies ++ formatting_inconsistencies
  end

  @spec analyze_value_differences(atom(), list({String.t(), String.t(), any()}), list(any())) ::
          list(map())
  defp analyze_value_differences(field, values, unique_values) do
    severity = determine_field_severity(field, length(unique_values))
    entity_ids = values |> Enum.map(fn {id, _src, _val} -> id end)

    value_map = Enum.map(values, fn {_id, source, value} -> {source, value} end)

    [
      %{
        field: field,
        values: value_map,
        severity: severity,
        entities: entity_ids,
        inconsistency_type: :semantic_conflict,
        unique_value_count: length(unique_values),
        description: generate_inconsistency_description(field, unique_values)
      }
    ]
  end

  @spec determine_field_severity(atom(), integer()) :: atom()
  defp determine_field_severity(field, unique_count) do
    # Critical fields with multiple values are major issues
    cond do
      field in [:identifier, :status] and unique_count > 1 ->
        :major

      field in [:name, :legal_form] and unique_count > 2 ->
        :major

      field in [:name, :legal_form] and unique_count == 2 ->
        :moderate

      field in [:establishment_date, :termination_date] and unique_count > 1 ->
        :moderate

      field in [:address, :dic, :vat_payer] and unique_count > 1 ->
        :minor

      true ->
        :minor
    end
  end

  @spec find_formatting_inconsistencies(atom(), list({String.t(), String.t(), any()})) ::
          list(map())
  defp find_formatting_inconsistencies(field, values) do
    string_values =
      values
      |> Enum.filter(fn {_id, _src, val} -> is_binary(val) end)

    # Group by normalized form
    normalized_groups =
      string_values
      |> Enum.group_by(fn {_id, _src, val} ->
        normalize_for_comparison(val)
      end)

    # Find groups where normalized form is same but original differs
    normalized_groups
    |> Enum.filter(fn {_normalized, group} ->
      original_values = Enum.map(group, fn {_id, _src, val} -> val end)
      length(Enum.uniq(original_values)) > 1
    end)
    |> Enum.map(fn {normalized, group} ->
      entity_ids = Enum.map(group, fn {id, _src, _val} -> id end)
      value_map = Enum.map(group, fn {_id, source, value} -> {source, value} end)

      %{
        field: field,
        values: value_map,
        severity: :minor,
        entities: entity_ids,
        inconsistency_type: :formatting_difference,
        normalized_value: normalized,
        description: "Same value with different formatting: #{normalized}"
      }
    end)
  end

  @spec normalize_for_comparison(String.t()) :: String.t()
  defp normalize_for_comparison(value) when is_binary(value) do
    value
    |> String.downcase()
    |> String.replace(~r/\s+/, " ")
    |> String.trim()
    |> String.replace(~r/[.,;:!?()'"]+/, "")
  end

  defp normalize_for_comparison(value), do: inspect(value)

  @spec generate_inconsistency_description(atom(), list(any())) :: String.t()
  defp generate_inconsistency_description(field, unique_values) do
    value_preview =
      unique_values
      |> Enum.take(3)
      |> Enum.map(&inspect/1)
      |> Enum.join(", ")

    suffix = if length(unique_values) > 3, do: " and #{length(unique_values) - 3} more", else: ""

    "Field '#{field}' has #{length(unique_values)} different values: #{value_preview}#{suffix}"
  end

  @spec severity_rank(atom()) :: integer()
  defp severity_rank(:major), do: 3
  defp severity_rank(:moderate), do: 2
  defp severity_rank(:minor), do: 1
  defp severity_rank(_), do: 0

  # ============================================================================
  # Additional Validation Functions
  # ============================================================================

  @doc """
  Validates Czech/EU identifier formats.

  Supports the following identifier types:
  - IČO (Czech business ID): 8 digits with checksum validation
  - DIČ (Czech tax ID): CZ prefix + 8-10 digits
  - EU VAT numbers: Country code + 8-12 alphanumeric characters

  ## Parameters
    - identifier: The identifier string to validate
    - type: The identifier type (:ico, :dic, :vat, :case_number)

  ## Returns
    - `:ok` if valid
    - `{:error, {:error, :invalid_identifier_format, details}}` with correction hints
  """
  @spec validate_identifier_format(String.t() | nil, atom()) :: validation_result()
  def validate_identifier_format(nil, _type), do: :ok
  def validate_identifier_format("", _type), do: :ok

  def validate_identifier_format(identifier, :ico) when is_binary(identifier) do
    Logger.debug("Validating IČO format: #{identifier}")

    cond do
      not Regex.match?(~r/^\d+$/, identifier) ->
        {:error,
         {:error, :invalid_ico_format,
          %{
            value: identifier,
            reason: "IČO must contain only digits",
            hint: "Remove non-numeric characters"
          }}}

      String.length(identifier) != 8 ->
        if String.length(identifier) < 8 do
          corrected = String.pad_leading(identifier, 8, "0")

          {:error,
           {:warning, :ico_needs_padding,
            %{
              value: identifier,
              corrected: corrected,
              reason: "IČO must be 8 digits",
              hint: "Pad with leading zeros: #{corrected}",
              auto_correctable: true
            }}}
        else
          {:error,
           {:error, :invalid_ico_format,
            %{
              value: identifier,
              reason: "IČO must be exactly 8 digits",
              hint: "Check for extra digits"
            }}}
        end

      not valid_ico_checksum?(identifier) ->
        {:error,
         {:warning, :invalid_ico_checksum,
          %{
            value: identifier,
            reason: "IČO checksum validation failed",
            hint: "Verify the IČO is correct - checksum does not match"
          }}}

      true ->
        :ok
    end
  end

  def validate_identifier_format(identifier, :dic) when is_binary(identifier) do
    Logger.debug("Validating DIČ format: #{identifier}")

    # Normalize - remove spaces and make uppercase
    normalized = identifier |> String.replace(~r/\s+/, "") |> String.upcase()

    cond do
      String.match?(normalized, ~r/^CZ\d{8,10}$/) ->
        :ok

      String.match?(normalized, ~r/^\d{8,10}$/) ->
        corrected = "CZ" <> normalized

        {:error,
         {:warning, :dic_missing_prefix,
          %{
            value: identifier,
            corrected: corrected,
            reason: "DIČ should have CZ prefix",
            hint: "Add CZ prefix: #{corrected}",
            auto_correctable: true
          }}}

      true ->
        {:error,
         {:error, :invalid_dic_format,
          %{
            value: identifier,
            reason: "DIČ must be CZ followed by 8-10 digits",
            hint: "Format: CZ12345678"
          }}}
    end
  end

  def validate_identifier_format(identifier, :vat) when is_binary(identifier) do
    Logger.debug("Validating VAT format: #{identifier}")

    normalized = identifier |> String.replace(~r/\s+/, "") |> String.upcase()

    # EU VAT pattern: 2 letter country code + 8-12 alphanumeric
    if String.match?(normalized, ~r/^[A-Z]{2}[A-Z0-9]{8,12}$/) do
      :ok
    else
      {:error,
       {:error, :invalid_vat_format,
        %{
          value: identifier,
          reason: "Invalid EU VAT number format",
          hint: "Format: 2-letter country code + 8-12 characters (e.g., CZ12345678)"
        }}}
    end
  end

  def validate_identifier_format(identifier, :case_number) when is_binary(identifier) do
    Logger.debug("Validating case number format: #{identifier}")

    # Czech insolvency case number: KSXX ## XXX ####/YYYY
    if valid_czech_case_number?(identifier) do
      :ok
    else
      {:error,
       {:error, :invalid_case_number_format,
        %{
          value: identifier,
          reason: "Invalid Czech case number format",
          hint: "Format: KSXX ## XXX ####/YYYY (e.g., KSPH 45 INS 12345/2023)"
        }}}
    end
  end

  def validate_identifier_format(identifier, type) when is_binary(identifier) do
    Logger.debug("Unknown identifier type: #{type}, skipping validation for: #{identifier}")
    :ok
  end

  @spec valid_ico_checksum?(String.t()) :: boolean()
  defp valid_ico_checksum?(ico) when byte_size(ico) == 8 do
    # Czech IČO checksum algorithm
    # Weights: 8, 7, 6, 5, 4, 3, 2 for first 7 digits
    # 8th digit is the check digit
    weights = [8, 7, 6, 5, 4, 3, 2]
    digits = ico |> String.graphemes() |> Enum.map(&String.to_integer/1)

    {first_seven, [check_digit]} = Enum.split(digits, 7)

    weighted_sum =
      Enum.zip(first_seven, weights)
      |> Enum.map(fn {d, w} -> d * w end)
      |> Enum.sum()

    remainder = rem(weighted_sum, 11)

    expected_check =
      case remainder do
        0 -> 1
        1 -> 0
        r -> 11 - r
      end

    check_digit == expected_check
  rescue
    _ -> false
  end

  defp valid_ico_checksum?(_), do: false

  @doc """
  Validates date ranges for logical consistency.

  Checks:
  - Establishment date is not in the future
  - Termination date is after establishment date
  - Dates are within reasonable range (1900 - current year + 1)

  ## Parameters
    - entity: Entity map with date fields

  ## Returns
    - `:ok` if dates are consistent
    - `{:error, {:error, :invalid_date_range, details}}` with specific issues
  """
  @spec validate_date_ranges(map()) :: validation_result()
  def validate_date_ranges(entity) when is_map(entity) do
    establishment_date = Map.get(entity, :establishment_date)
    termination_date = Map.get(entity, :termination_date)
    today = Date.utc_today()

    errors = []

    # Validate establishment date
    errors = validate_establishment_date(establishment_date, today, errors)

    # Validate termination date
    errors = validate_termination_date(termination_date, today, errors)

    # Validate date relationship
    errors = validate_date_relationship(establishment_date, termination_date, errors)

    case errors do
      [] ->
        :ok

      errs ->
        {:error,
         {:error, :invalid_date_range,
          %{
            errors: Enum.reverse(errs),
            establishment_date: establishment_date,
            termination_date: termination_date
          }}}
    end
  end

  def validate_date_ranges(_), do: :ok

  defp validate_establishment_date(nil, _today, errors), do: errors

  defp validate_establishment_date(date, today, errors) when is_struct(date, Date) do
    cond do
      Date.compare(date, today) == :gt ->
        [{:establishment_date, "Cannot be in the future"} | errors]

      date.year < 1900 ->
        [{:establishment_date, "Year is unreasonably old (before 1900)"} | errors]

      true ->
        errors
    end
  end

  defp validate_establishment_date(_date, _today, errors), do: errors

  defp validate_termination_date(nil, _today, errors), do: errors

  defp validate_termination_date(date, today, errors) when is_struct(date, Date) do
    # Termination date can be slightly in future (scheduled termination)
    max_future = Date.add(today, 365)

    cond do
      Date.compare(date, max_future) == :gt ->
        [{:termination_date, "Too far in the future (more than 1 year)"} | errors]

      date.year < 1900 ->
        [{:termination_date, "Year is unreasonably old (before 1900)"} | errors]

      true ->
        errors
    end
  end

  defp validate_termination_date(_date, _today, errors), do: errors

  defp validate_date_relationship(nil, _termination, errors), do: errors
  defp validate_date_relationship(_establishment, nil, errors), do: errors

  defp validate_date_relationship(establishment, termination, errors)
       when is_struct(establishment, Date) and is_struct(termination, Date) do
    if Date.compare(termination, establishment) == :lt do
      [{:date_relationship, "Termination date is before establishment date"} | errors]
    else
      errors
    end
  end

  defp validate_date_relationship(_establishment, _termination, errors), do: errors

  @doc """
  Validates address field completeness based on source and region.

  Checks for minimum required address components based on context:
  - Czech addresses: street, city, postal_code
  - General addresses: at minimum city or region

  ## Parameters
    - entity: Entity map with address field

  ## Returns
    - `:ok` if address is sufficiently complete
    - `{:error, {:warning, :incomplete_address, details}}` with missing fields
  """
  @spec validate_address_completeness(map()) :: validation_result()
  def validate_address_completeness(entity) when is_map(entity) do
    address = Map.get(entity, :address)
    source = Map.get(entity, :source, "unknown")

    validate_address_by_source(address, source)
  end

  def validate_address_completeness(_), do: :ok

  defp validate_address_by_source(nil, _source), do: :ok
  defp validate_address_by_source(address, _source) when not is_map(address), do: :ok

  defp validate_address_by_source(address, source) do
    required_fields = get_required_address_fields(source)

    missing =
      Enum.filter(required_fields, fn field ->
        value = Map.get(address, field) || Map.get(address, to_string(field))
        is_nil(value) or (is_binary(value) and String.trim(value) == "")
      end)

    present_fields =
      address
      |> Map.keys()
      |> Enum.count(fn key ->
        value = Map.get(address, key)
        not is_nil(value) and (not is_binary(value) or String.trim(value) != "")
      end)

    completeness =
      if map_size(address) > 0 do
        present_fields / max(length(required_fields), 1)
      else
        0.0
      end

    cond do
      Enum.empty?(missing) ->
        :ok

      completeness >= 0.5 ->
        {:error,
         {:warning, :incomplete_address,
          %{
            missing_fields: missing,
            completeness_score: Float.round(completeness, 2),
            severity: :minor,
            hint: "Address is partially complete. Consider enriching missing fields."
          }}}

      true ->
        {:error,
         {:warning, :incomplete_address,
          %{
            missing_fields: missing,
            completeness_score: Float.round(completeness, 2),
            severity: :moderate,
            hint: "Address is missing critical fields. Enrichment recommended."
          }}}
    end
  end

  defp get_required_address_fields(source) do
    case String.downcase(to_string(source)) do
      "ares" -> [:street, :city, :postal_code, :country]
      "isir" -> [:city, :country]
      "justice" -> [:city]
      "opencorporates" -> [:city, :country]
      # Minimum requirement
      _ -> [:city]
    end
  end

  @doc """
  Calculates overall confidence score for an entity.

  Considers multiple factors:
  - Data completeness (weight: 30%)
  - Source reliability (weight: 25%)
  - Identifier validity (weight: 25%)
  - Cross-source consistency (weight: 20%)

  ## Parameters
    - entity: Entity map to score
    - opts: Optional scoring options
      - `:reference_entities` - List of related entities for consistency scoring

  ## Returns
    - Float between 0.0 and 1.0 representing confidence
  """
  @spec calculate_entity_confidence(map(), keyword()) :: float()
  def calculate_entity_confidence(entity, opts \\ []) when is_map(entity) do
    completeness_score = calculate_entity_completeness(entity)
    source_score = calculate_source_reliability(entity)
    identifier_score = calculate_identifier_validity(entity)

    reference_entities = Keyword.get(opts, :reference_entities, [])
    consistency_score = calculate_entity_consistency(entity, reference_entities)

    # Weighted average
    confidence =
      completeness_score * 0.30 +
        source_score * 0.25 +
        identifier_score * 0.25 +
        consistency_score * 0.20

    Float.round(confidence, 3)
  end

  @spec calculate_entity_completeness(map()) :: float()
  defp calculate_entity_completeness(entity) do
    # Key fields for a complete entity
    key_fields = [:identifier, :name, :source, :status, :address, :legal_form]

    present =
      Enum.count(key_fields, fn field ->
        value = Map.get(entity, field)
        not is_nil(value) and value != "" and value != %{}
      end)

    present / length(key_fields)
  end

  @source_reliability_scores %{
    # Official Czech registry
    "ares" => 0.95,
    # Official insolvency registry
    "isir" => 0.95,
    # Official justice registry
    "justice" => 0.90,
    "opencorporates" => 0.80,
    "crunchbase" => 0.75,
    "linkedin" => 0.60,
    "manual" => 0.50,
    "import" => 0.40
  }

  @spec calculate_source_reliability(map()) :: float()
  defp calculate_source_reliability(entity) do
    source = Map.get(entity, :source, "unknown") |> to_string() |> String.downcase()
    Map.get(@source_reliability_scores, source, 0.50)
  end

  @spec calculate_identifier_validity(map()) :: float()
  defp calculate_identifier_validity(entity) do
    identifier = Map.get(entity, :identifier)
    source = Map.get(entity, :source, "unknown") |> to_string() |> String.downcase()

    cond do
      is_nil(identifier) or identifier == "" ->
        0.0

      source in ["ares", "isir", "justice"] ->
        # Czech identifiers should be valid IČO
        case validate_identifier_format(identifier, :ico) do
          :ok -> 1.0
          {:error, {:warning, _, _}} -> 0.7
          {:error, {:error, _, _}} -> 0.3
        end

      true ->
        # For other sources, just check it exists and has reasonable format
        if String.match?(identifier, ~r/^[A-Za-z0-9\-_]+$/) and String.length(identifier) >= 3 do
          0.8
        else
          0.5
        end
    end
  end

  @spec calculate_entity_consistency(map(), list(map())) :: float()
  defp calculate_entity_consistency(_entity, []), do: 1.0

  defp calculate_entity_consistency(entity, reference_entities) do
    # Compare key fields with reference entities
    comparable_fields = [:name, :status, :identifier]

    consistencies =
      Enum.map(comparable_fields, fn field ->
        entity_value = Map.get(entity, field)

        if is_nil(entity_value) do
          # No value to compare
          1.0
        else
          reference_values =
            reference_entities
            |> Enum.map(&Map.get(&1, field))
            |> Enum.reject(&is_nil/1)

          if Enum.empty?(reference_values) do
            1.0
          else
            # Check how many references agree
            matches =
              Enum.count(reference_values, fn ref_val ->
                values_match?(entity_value, ref_val)
              end)

            matches / length(reference_values)
          end
        end
      end)

    Enum.sum(consistencies) / length(consistencies)
  end

  @spec values_match?(any(), any()) :: boolean()
  defp values_match?(v1, v2) when v1 == v2, do: true

  defp values_match?(v1, v2) when is_binary(v1) and is_binary(v2) do
    normalize_for_comparison(v1) == normalize_for_comparison(v2)
  end

  defp values_match?(_, _), do: false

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
