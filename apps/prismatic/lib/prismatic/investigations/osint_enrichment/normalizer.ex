defmodule Prismatic.Investigations.OsintEnrichment.Normalizer do
  @moduledoc """
  Data normalization for OSINT sources, specifically Czech Justice/ISIR responses.

  Transforms raw HTML parsing results from Justice/ISIR into structured data
  compatible with the investigations domain.

  Features:
  - Insolvency case normalization from ISIR HTML
  - Commercial register data normalization (future)
  - Court decisions data normalization (future)
  - Data validation and cleansing
  - Error handling for malformed input
  """

  require Logger

  @type raw_isir_result :: map()
  @type normalized_entity :: map()
  @type normalization_result ::
          {:ok, normalized_entity()}
          | {:error, :invalid_input | :missing_required_fields | :normalization_failed}

  @doc """
  Normalizes raw ISIR insolvency search results into structured company entities.

  Takes raw HTML parsing results from JusticeClient and transforms them into
  normalized data suitable for CompanyEntity schema.

  ## Parameters
    - raw_data: Map containing parsed ISIR HTML results
    - source: Source identifier (e.g., "isir", "commercial_register")
    - case_id: UUID of the investigation case

  ## Returns
    - {:ok, normalized_entity} on success
    - {:error, reason} on validation or normalization failure

  ## Examples
      iex> raw_data = %{
      ...>   case_number: "KSPH 45 INS 12345/2023",
      ...>   debtor: "Jan Novák",
      ...>   status: "Probíhá",
      ...>   court: "Krajský soud v Praze"
      ...> }
      iex> Normalizer.normalize_isir_entity(raw_data, "isir", case_id)
      {:ok, %{
        identifier: "KSPH 45 INS 12345/2023",
        name: "Jan Novák",
        legal_form: nil,
        address: nil,
        status: "active",
        source: "isir",
        metadata: %{
          court: "Krajský soud v Praze",
          original_status: "Probíhá",
          case_type: "insolvency"
        }
      }}
  """
  @spec normalize_isir_entity(raw_isir_result(), String.t(), String.t()) :: normalization_result()
  def normalize_isir_entity(raw_data, source, case_id) when is_map(raw_data) do
    with {:ok, validated_data} <- validate_isir_input(raw_data),
         {:ok, normalized} <- transform_isir_data(validated_data, source, case_id) do
      {:ok, normalized}
    else
      {:error, reason} ->
        Logger.warning(
          "ISIR normalization failed: #{inspect(reason)} for data: #{inspect(raw_data)}"
        )

        {:error, reason}
    end
  end

  @spec normalize_isir_entity(term(), term(), term()) :: term()
  def normalize_isir_entity(_raw_data, _source, _case_id) do
    {:error, :invalid_input}
  end

  @doc """
  Normalizes commercial register data (future implementation).

  Placeholder for commercial register data normalization.
  """
  @spec normalize_commercial_entity(map(), String.t(), String.t()) :: normalization_result()
  def normalize_commercial_entity(_raw_data, _source, _case_id) do
    {:error,
     {:feature_disabled, :commercial_entity_normalizer,
      "Commercial entity normalization requires source-specific implementation."}}
  end

  @doc """
  Validates multiple normalized entities for consistency and completeness.

  Performs cross-validation between multiple entities from different sources
  to detect inconsistencies and improve data quality.

  ## Parameters
    - entities: List of normalized entities
    - validation_rules: Keyword list of validation options

  ## Returns
    - {:ok, validated_entities} with consistency scores
    - {:error, :validation_failed} with details

  ## Examples
      iex> entities = [entity1, entity2]
      iex> Normalizer.validate_entities(entities, strict: true)
      {:ok, [%{entity1 | consistency_score: 0.95}, %{entity2 | consistency_score: 0.87}]}
  """
  @spec validate_entities(list(normalized_entity()), keyword()) ::
          {:ok, list(normalized_entity())} | {:error, :validation_failed, map()}
  @spec validate_entities(term(), term()) :: :ok | {:error, term()}
  def validate_entities(entities, opts \\ []) when is_list(entities) do
    strict_mode = Keyword.get(opts, :strict, false)
    min_confidence = Keyword.get(opts, :min_confidence, 0.7)

    try do
      validated =
        entities
        |> Enum.map(&add_consistency_score(&1, entities))
        |> Enum.filter(&(&1.consistency_score >= min_confidence))

      validated_count = Enum.count(validated)
      entities_count = Enum.count(entities)

      if strict_mode and validated_count < entities_count do
        rejected_count = entities_count - validated_count

        {:error, :validation_failed,
         %{rejected_entities: rejected_count, min_confidence: min_confidence}}
      else
        {:ok, validated}
      end
    rescue
      e ->
        Logger.error("Entity validation failed: #{inspect(e)}")
        {:error, :validation_failed, %{error: inspect(e)}}
    end
  end

  @doc """
  Cleans and normalizes text data from HTML sources.

  Removes HTML artifacts, normalizes whitespace, and handles encoding issues
  common in Czech Justice system responses.

  ## Examples
      iex> Normalizer.clean_text("  Jan Novák\\t\\n  ")
      "Jan Novák"

      iex> Normalizer.clean_text("&nbsp;ACME&nbsp;s.r.o.&nbsp;")
      "ACME s.r.o."
  """
  @spec clean_text(String.t() | nil) :: String.t() | nil
  def clean_text(nil), do: nil

  @spec clean_text(term()) :: term()
  def clean_text(text) when is_binary(text) do
    text
    |> String.replace("&nbsp;", " ")
    |> String.replace("&amp;", "&")
    |> String.replace("&lt;", "<")
    |> String.replace("&gt;", ">")
    |> String.replace(~r/\s+/, " ")
    |> String.trim()
    |> case do
      "" -> nil
      cleaned -> cleaned
    end
  end

  def clean_text(_), do: nil

  @doc """
  Extracts and normalizes Czech IČO (Business ID) from various formats.

  Handles IČO extraction from company names, formatted strings, and direct IČO values.
  Validates IČO format and checksum according to Czech standards.

  ## Examples
      iex> Normalizer.extract_ico("ACME s.r.o. (IČO: 12345678)")
      {:ok, "12345678"}

      iex> Normalizer.extract_ico("12345678")
      {:ok, "12345678"}

      iex> Normalizer.extract_ico("invalid")
      {:error, :invalid_ico}
  """
  @spec extract_ico(String.t() | nil) :: {:ok, String.t()} | {:error, :invalid_ico}
  def extract_ico(nil), do: {:error, :invalid_ico}

  @spec extract_ico(term()) :: term()
  def extract_ico(text) when is_binary(text) do
    # Extract all potential IČO numbers from text
    ico_pattern = ~r/\b(\d{8})\b/

    # Find all matches
    matches = Regex.scan(ico_pattern, text) |> Enum.map(fn [_full, ico] -> ico end)

    case matches do
      [] ->
        # No 8-digit numbers found
        {:error, :invalid_ico}

      candidates ->
        # Try each candidate until we find one with valid checksum
        Enum.find_value(candidates, {:error, :invalid_ico}, fn ico ->
          case validate_ico_checksum(ico) do
            {:ok, _} = result -> result
            {:error, _} -> false
          end
        end)
    end
  end

  def extract_ico(_), do: {:error, :invalid_ico}

  # Private helper functions

  @spec validate_isir_input(map()) :: {:ok, map()} | {:error, :missing_required_fields}
  defp validate_isir_input(data) do
    required_fields = [:case_number, :debtor, :status, :court]

    # Check for missing keys AND nil values (empty strings are OK, will be cleaned)
    missing_or_nil_fields =
      required_fields
      |> Enum.reject(fn field ->
        Map.has_key?(data, field) and not is_nil(data[field])
      end)

    if Enum.empty?(missing_or_nil_fields) do
      {:ok, data}
    else
      Logger.warning(
        "Missing required fields for ISIR normalization: #{inspect(missing_or_nil_fields)}"
      )

      {:error, :missing_required_fields}
    end
  end

  @spec transform_isir_data(map(), String.t(), String.t()) ::
          {:ok, map()} | {:error, :normalization_failed}
  defp transform_isir_data(data, source, case_id) do
    try do
      normalized = %{
        case_id: case_id,
        identifier: clean_text(data.case_number),
        name: clean_text(data.debtor),
        legal_form: extract_legal_form(data.debtor),
        address: extract_address(data),
        # Not available in ISIR search results
        establishment_date: nil,
        # Not available in ISIR search results
        termination_date: nil,
        status: normalize_status(data.status),
        # Not available in ISIR search results
        dic: nil,
        # Default to false, can be updated later
        vat_payer: false,
        source: source,
        metadata: %{
          court: clean_text(data.court),
          original_status: clean_text(data.status),
          case_type: "insolvency",
          normalized_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }
      }

      {:ok, normalized}
    rescue
      e ->
        Logger.error("ISIR data transformation failed: #{inspect(e)}")
        {:error, :normalization_failed}
    end
  end

  @spec extract_legal_form(String.t()) :: map() | nil
  defp extract_legal_form(debtor_name) when is_binary(debtor_name) do
    # Common Czech legal forms
    legal_forms = %{
      "s.r.o." => %{code: "sro", name: "Společnost s ručením omezeným"},
      "a.s." => %{code: "as", name: "Akciová společnost"},
      "v.o.s." => %{code: "vos", name: "Veřejná obchodní společnost"},
      "k.s." => %{code: "ks", name: "Komanditní společnost"},
      "o.p.s." => %{code: "ops", name: "Obecně prospěšná společnost"},
      "družstvo" => %{code: "druzstvo", name: "Družstvo"}
    }

    # Find legal form in debtor name
    Enum.find_value(legal_forms, fn {pattern, form} ->
      if String.contains?(String.downcase(debtor_name), String.downcase(pattern)) do
        form
      end
    end)
  end

  defp extract_legal_form(_), do: nil

  @spec extract_address(map()) :: map() | nil
  defp extract_address(_data) do
    # Address extraction not available in ISIR search results
    # Would be implemented for detail view parsing
    nil
  end

  @spec normalize_status(String.t()) :: String.t()
  defp normalize_status(status) when is_binary(status) do
    case String.downcase(String.trim(status)) do
      "probíhá" -> "active"
      "ukončeno" -> "terminated"
      "zrušeno" -> "cancelled"
      "pozastaveno" -> "suspended"
      _ -> "unknown"
    end
  end

  defp normalize_status(_), do: "unknown"

  @spec add_consistency_score(normalized_entity(), list(normalized_entity())) ::
          normalized_entity()
  defp add_consistency_score(entity, all_entities) do
    # Simple consistency scoring based on field agreement with other entities
    # In production, this would be more sophisticated
    all_entities_count = Enum.count(all_entities)

    score =
      if all_entities_count == 1 do
        # Single entity, assume consistent
        1.0
      else
        # Check for name/identifier consistency across entities
        same_name_count = Enum.count(all_entities, &(&1.name == entity.name))
        name_consistency = same_name_count / all_entities_count

        # Could add more sophisticated consistency checks here
        name_consistency
      end

    Map.put(entity, :consistency_score, score)
  end

  @spec validate_ico_checksum(String.t()) :: {:ok, String.t()} | {:error, :invalid_ico}
  defp validate_ico_checksum(ico) when byte_size(ico) == 8 do
    # Czech IČO checksum validation
    # IČO format: 8 digits, last digit is checksum

    digits =
      ico
      |> String.graphemes()
      |> Enum.map(&String.to_integer/1)

    [d1, d2, d3, d4, d5, d6, d7, checksum] = digits

    # Calculate checksum: (8*d1 + 7*d2 + 6*d3 + 5*d4 + 4*d5 + 3*d6 + 2*d7) mod 11
    calculated = rem(8 * d1 + 7 * d2 + 6 * d3 + 5 * d4 + 4 * d5 + 3 * d6 + 2 * d7, 11)

    expected_checksum =
      case calculated do
        0 -> 1
        1 -> 0
        n -> 11 - n
      end

    if expected_checksum == checksum do
      {:ok, ico}
    else
      {:error, :invalid_ico}
    end
  rescue
    _ -> {:error, :invalid_ico}
  end

  defp validate_ico_checksum(_), do: {:error, :invalid_ico}
end
