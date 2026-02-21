defmodule PrismaticStorageKuzudb.Seeds.CzechSeedValidator do
  @moduledoc """
  Validation engine for Czech seed JSONL files.

  Performs comprehensive pre-flight validation:
  - JSON parsing and structure validation
  - Required field presence checks
  - Data type and format validation
  - Cross-reference validation (edges → entities)
  - Business rule validation
  """

  @type validation_result :: %{
    valid: non_neg_integer(),
    invalid: non_neg_integer(),
    errors: [validation_error()]
  }

  @type validation_error :: %{
    line: non_neg_integer(),
    file: String.t(),
    error_type: atom(),
    field: String.t() | nil,
    message: String.t(),
    raw_data: String.t()
  }

  @entity_required_fields ~w[id type canonical_name normalized_name visibility_scope created_at evidence_ref]
  @edge_required_fields ~w[type from to confidence visibility_scope created_at evidence_ref]
  @valid_entity_types ~w[jurisdiction person company org]
  @valid_edge_types ~w[ADVISES ASSOCIATED_WITH BOARD_OF INVOLVED_IN LOCATED_IN OWNS WORKS_AT]
  @valid_visibility_scopes ~w[public]

  @doc """
  Validate entities JSONL file for dataset version.
  """
  @spec validate_entities_file(atom(), atom()) :: {:ok, validation_result()} | {:error, term()}
  def validate_entities_file(dataset, version) do
    with {:ok, file_path} <- get_entities_file_path(dataset, version) do
      validate_jsonl_file(file_path, :entity)
    end
  end

  @doc """
  Validate edges JSONL file for dataset version.
  """
  @spec validate_edges_file(atom(), atom()) :: {:ok, validation_result()} | {:error, term()}
  def validate_edges_file(dataset, version) do
    with {:ok, file_path} <- get_edges_file_path(dataset, version) do
      validate_jsonl_file(file_path, :edge)
    end
  end

  @doc """
  Validate cross-references between edges and entities.

  Ensures all edge.from and edge.to references point to valid entity IDs.
  """
  @spec validate_cross_references(atom(), atom()) :: {:ok, map()} | {:error, term()}
  def validate_cross_references(dataset, version) do
    with {:ok, entities_path} <- get_entities_file_path(dataset, version),
         {:ok, edges_path} <- get_edges_file_path(dataset, version),
         {:ok, entity_ids} <- extract_entity_ids(entities_path),
         {:ok, edge_refs} <- extract_edge_references(edges_path) do

      missing_refs =
        edge_refs
        |> Enum.reject(fn {_line, from_id, to_id} ->
          MapSet.member?(entity_ids, from_id) and MapSet.member?(entity_ids, to_id)
        end)

      result = %{
        total_references: length(edge_refs),
        missing_references: length(missing_refs),
        missing_details: missing_refs
      }

      if length(missing_refs) > 0 do
        {:error, {:cross_reference_validation_failed, result}}
      else
        {:ok, result}
      end
    end
  end

  @doc """
  Validate individual JSONL record.
  """
  @spec validate_record(map(), :entity | :edge) :: :ok | {:error, validation_error()}
  def validate_record(record, record_type) do
    case record_type do
      :entity -> validate_entity_record(record)
      :edge -> validate_edge_record(record)
    end
  end

  # Private validation helpers

  defp validate_jsonl_file(file_path, record_type) do
    result = %{valid: 0, invalid: 0, errors: []}

    final_result =
      file_path
      |> File.stream!()
      |> Stream.with_index(1)
      |> Enum.reduce(result, fn {line, line_num}, acc ->
        case parse_and_validate_line(line, line_num, file_path, record_type) do
          :ok ->
            %{acc | valid: acc.valid + 1}

          {:error, error} ->
            %{acc | invalid: acc.invalid + 1, errors: [error | acc.errors]}
        end
      end)

    # Reverse errors to maintain line order
    final_result = %{final_result | errors: Enum.reverse(final_result.errors)}

    {:ok, final_result}
  rescue
    exception ->
      {:error, {:file_processing_failed, file_path, exception}}
  end

  defp parse_and_validate_line(line, line_num, file_path, record_type) do
    filename = Path.basename(file_path)

    with {:ok, record} <- parse_json_line(line, line_num, filename),
         :ok <- validate_record(record, record_type) do
      :ok
    end
  end

  defp parse_json_line(line, line_num, filename) do
    case Jason.decode(String.trim(line)) do
      {:ok, record} when is_map(record) ->
        {:ok, record}

      {:ok, _not_map} ->
        {:error, %{
          line: line_num,
          file: filename,
          error_type: :invalid_json_structure,
          field: nil,
          message: "JSON must be an object",
          raw_data: String.trim(line)
        }}

      {:error, %Jason.DecodeError{} = decode_error} ->
        {:error, %{
          line: line_num,
          file: filename,
          error_type: :json_parse_error,
          field: nil,
          message: "JSON parse error: #{Exception.message(decode_error)}",
          raw_data: String.trim(line)
        }}
    end
  end

  defp validate_entity_record(record) do
    with :ok <- validate_required_fields(record, @entity_required_fields),
         :ok <- validate_entity_type(record),
         :ok <- validate_visibility_scope(record),
         :ok <- validate_evidence_ref(record),
         :ok <- validate_datetime_format(record["created_at"]) do
      :ok
    end
  end

  defp validate_edge_record(record) do
    with :ok <- validate_required_fields(record, @edge_required_fields),
         :ok <- validate_edge_type(record),
         :ok <- validate_visibility_scope(record),
         :ok <- validate_confidence_score(record),
         :ok <- validate_evidence_ref(record),
         :ok <- validate_datetime_format(record["created_at"]) do
      :ok
    end
  end

  defp validate_required_fields(record, required_fields) do
    missing_fields =
      required_fields
      |> Enum.reject(&Map.has_key?(record, &1))

    case missing_fields do
      [] ->
        :ok

      [field | _] ->
        {:error, %{
          error_type: :missing_required_field,
          field: field,
          message: "Missing required field: #{field}",
          raw_data: Jason.encode!(record)
        }}
    end
  end

  defp validate_entity_type(record) do
    entity_type = record["type"]

    if entity_type in @valid_entity_types do
      :ok
    else
      {:error, %{
        error_type: :invalid_entity_type,
        field: "type",
        message: "Invalid entity type: #{entity_type}. Must be one of: #{Enum.join(@valid_entity_types, ", ")}",
        raw_data: Jason.encode!(record)
      }}
    end
  end

  defp validate_edge_type(record) do
    edge_type = record["type"]

    if edge_type in @valid_edge_types do
      :ok
    else
      {:error, %{
        error_type: :invalid_edge_type,
        field: "type",
        message: "Invalid edge type: #{edge_type}. Must be one of: #{Enum.join(@valid_edge_types, ", ")}",
        raw_data: Jason.encode!(record)
      }}
    end
  end

  defp validate_visibility_scope(record) do
    scope = record["visibility_scope"]

    if scope in @valid_visibility_scopes do
      :ok
    else
      {:error, %{
        error_type: :invalid_visibility_scope,
        field: "visibility_scope",
        message: "Invalid visibility scope: #{scope}. Must be: public",
        raw_data: Jason.encode!(record)
      }}
    end
  end

  defp validate_confidence_score(record) do
    confidence = record["confidence"]

    cond do
      not is_number(confidence) ->
        {:error, %{
          error_type: :invalid_confidence_type,
          field: "confidence",
          message: "Confidence must be a number",
          raw_data: Jason.encode!(record)
        }}

      confidence < 0.0 or confidence > 1.0 ->
        {:error, %{
          error_type: :invalid_confidence_range,
          field: "confidence",
          message: "Confidence must be between 0.0 and 1.0, got: #{confidence}",
          raw_data: Jason.encode!(record)
        }}

      true ->
        :ok
    end
  end

  defp validate_evidence_ref(record) do
    evidence_ref = record["evidence_ref"]

    cond do
      not is_map(evidence_ref) ->
        {:error, %{
          error_type: :invalid_evidence_ref_type,
          field: "evidence_ref",
          message: "evidence_ref must be an object",
          raw_data: Jason.encode!(record)
        }}

      not Map.has_key?(evidence_ref, "source_kind") ->
        {:error, %{
          error_type: :missing_evidence_source_kind,
          field: "evidence_ref.source_kind",
          message: "evidence_ref must have source_kind field",
          raw_data: Jason.encode!(record)
        }}

      not is_number(Map.get(evidence_ref, "confidence", 1.0)) ->
        {:error, %{
          error_type: :invalid_evidence_confidence,
          field: "evidence_ref.confidence",
          message: "evidence_ref.confidence must be a number if present",
          raw_data: Jason.encode!(record)
        }}

      true ->
        :ok
    end
  end

  defp validate_datetime_format(datetime_str) when is_binary(datetime_str) do
    case DateTime.from_iso8601(datetime_str) do
      {:ok, _datetime, _offset} ->
        :ok

      {:error, reason} ->
        {:error, %{
          error_type: :invalid_datetime_format,
          field: "created_at",
          message: "Invalid datetime format: #{reason}",
          raw_data: datetime_str
        }}
    end
  end

  defp validate_datetime_format(_not_string) do
    {:error, %{
      error_type: :invalid_datetime_type,
      field: "created_at",
      message: "created_at must be a string",
      raw_data: "not a string"
    }}
  end

  # Cross-reference validation helpers

  defp extract_entity_ids(entities_file_path) do
    entity_ids =
      entities_file_path
      |> File.stream!()
      |> Stream.map(&String.trim/1)
      |> Stream.map(&Jason.decode!/1)
      |> Stream.map(& &1["id"])
      |> MapSet.new()

    {:ok, entity_ids}
  rescue
    exception ->
      {:error, {:entity_id_extraction_failed, exception}}
  end

  defp extract_edge_references(edges_file_path) do
    edge_refs =
      edges_file_path
      |> File.stream!()
      |> Stream.with_index(1)
      |> Stream.map(fn {line, line_num} ->
        record = Jason.decode!(String.trim(line))
        {line_num, record["from"], record["to"]}
      end)
      |> Enum.to_list()

    {:ok, edge_refs}
  rescue
    exception ->
      {:error, {:edge_reference_extraction_failed, exception}}
  end

  # File path helpers

  defp get_entities_file_path(dataset, version) do
    get_file_path(dataset, version, "entities.jsonl")
  end

  defp get_edges_file_path(dataset, version) do
    get_file_path(dataset, version, "edges.jsonl")
  end

  defp get_file_path(dataset, version, filename) do
    dataset_str = Atom.to_string(dataset)
    version_str = Atom.to_string(version)

    case :code.priv_dir(:prismatic_storage_kuzudb) do
      {:error, :bad_name} ->
        app_dir = Application.app_dir(:prismatic_storage_kuzudb, "priv")
        path = Path.join([app_dir, "seeds", dataset_str, version_str, filename])
        {:ok, path}

      priv_dir ->
        path = Path.join([to_string(priv_dir), "seeds", dataset_str, version_str, filename])
        {:ok, path}
    end
  end
end
