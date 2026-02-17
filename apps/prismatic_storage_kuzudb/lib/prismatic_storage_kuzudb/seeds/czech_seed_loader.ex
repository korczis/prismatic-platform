defmodule PrismaticStorageKuzudb.Seeds.CzechSeedLoader do
  @moduledoc """
  Core JSONL-to-KuzuDB loading engine for Czech seed datasets.

  Handles streaming data loading with:
  - Batch processing for performance
  - Error handling and recovery
  - Progress tracking via telemetry
  - Memory-efficient streaming
  - Transaction safety per batch
  """

  @type load_result :: %{
    loaded: non_neg_integer(),
    errors: [load_error()],
    duration_ms: non_neg_integer(),
    batches_processed: non_neg_integer(),
    batches_failed: non_neg_integer()
  }

  @type load_error :: %{
    batch: non_neg_integer() | nil,
    line: non_neg_integer() | nil,
    error_type: atom(),
    message: String.t(),
    raw_data: String.t() | nil
  }

  @default_batch_size 100
  @max_retries 1

  # Entity type to KuzuDB table mapping
  @entity_table_mapping %{
    "jurisdiction" => "Jurisdiction",
    "person" => "Person",
    "company" => "Company",
    "org" => "Organization"
  }

  # Edge type to KuzuDB relationship table mapping
  # Maps (edge_type, from_type, to_type) -> table_name
  @edge_table_mapping %{
    {"ADVISES", "person", "company"} => "ADVISES_PC",
    {"ADVISES", "person", "org"} => "ADVISES_PO",
    {"ASSOCIATED_WITH", "person", "person"} => "ASSOCIATED_WITH_PP",
    {"ASSOCIATED_WITH", "person", "company"} => "ASSOCIATED_WITH_PC",
    {"ASSOCIATED_WITH", "company", "company"} => "ASSOCIATED_WITH_CC",
    {"ASSOCIATED_WITH", "company", "org"} => "ASSOCIATED_WITH_CO",
    {"BOARD_OF", "person", "company"} => "BOARD_OF_PC",
    {"BOARD_OF", "person", "org"} => "BOARD_OF_PO",
    {"INVOLVED_IN", "person", "company"} => "INVOLVED_IN_PC",
    {"INVOLVED_IN", "person", "org"} => "INVOLVED_IN_PO",
    {"LOCATED_IN", "company", "jurisdiction"} => "LOCATED_IN_CJ",
    {"LOCATED_IN", "org", "jurisdiction"} => "LOCATED_IN_OJ",
    {"LOCATED_IN", "person", "jurisdiction"} => "LOCATED_IN_PJ",
    {"OWNS", "person", "company"} => "OWNS_PC",
    {"OWNS", "company", "company"} => "OWNS_CC",
    {"WORKS_AT", "person", "company"} => "WORKS_AT_PC",
    {"WORKS_AT", "person", "org"} => "WORKS_AT_PO"
  }

  @doc """
  Load entities from JSONL file into KuzuDB.

  Streams entities in batches, converts to Cypher MERGE statements,
  and executes via KuzuDB adapter.
  """
  @spec load_entities(PrismaticStorageKuzudb.t(), atom(), atom(), keyword()) ::
    {:ok, load_result()} | {:error, term()}
  def load_entities(adapter, dataset, version, opts \\ []) do
    batch_size = Keyword.get(opts, :batch_size, @default_batch_size)
    verbose = Keyword.get(opts, :verbose, false)

    with {:ok, file_path} <- get_entities_file_path(dataset, version) do
      load_jsonl_file(adapter, file_path, :entity, batch_size, verbose)
    end
  end

  @doc """
  Load edges from JSONL file into KuzuDB.

  Must be called after entities are loaded, as edges reference entity IDs.
  """
  @spec load_edges(PrismaticStorageKuzudb.t(), atom(), atom(), keyword()) ::
    {:ok, load_result()} | {:error, term()}
  def load_edges(adapter, dataset, version, opts \\ []) do
    batch_size = Keyword.get(opts, :batch_size, @default_batch_size)
    verbose = Keyword.get(opts, :verbose, false)

    with {:ok, file_path} <- get_edges_file_path(dataset, version) do
      load_jsonl_file(adapter, file_path, :edge, batch_size, verbose)
    end
  end

  # Private loading implementation

  defp load_jsonl_file(adapter, file_path, record_type, batch_size, verbose) do
    start_time = System.monotonic_time(:millisecond)
    filename = Path.basename(file_path)

    result = %{
      loaded: 0,
      errors: [],
      duration_ms: 0,
      batches_processed: 0,
      batches_failed: 0
    }

    if verbose, do: IO.puts("[#{filename}] Starting #{record_type} loading...")

    final_result =
      file_path
      |> File.stream!()
      |> Stream.map(&String.trim/1)
      |> Stream.with_index(1)
      |> Stream.chunk_every(batch_size)
      |> Stream.with_index(1)
      |> Enum.reduce(result, fn {batch_lines, batch_num}, acc ->
        process_batch(adapter, batch_lines, batch_num, record_type, acc, verbose)
      end)

    duration_ms = System.monotonic_time(:millisecond) - start_time
    final_result = %{final_result | duration_ms: duration_ms}

    if verbose do
      IO.puts("[#{filename}] Completed: #{final_result.loaded} loaded, #{length(final_result.errors)} errors, #{duration_ms}ms")
    end

    {:ok, final_result}
  rescue
    exception ->
      {:error, {:file_loading_failed, Path.basename(file_path), exception}}
  end

  defp process_batch(adapter, batch_lines, batch_num, record_type, acc, verbose) do
    :telemetry.execute(
      [:prismatic_storage_kuzudb, :seed, :batch, :start],
      %{batch_size: length(batch_lines)},
      %{batch_number: batch_num, record_type: record_type}
    )

    start_time = System.monotonic_time(:millisecond)

    case load_batch_with_retry(adapter, batch_lines, batch_num, record_type) do
      {:ok, loaded_count} ->
        duration = System.monotonic_time(:millisecond) - start_time

        :telemetry.execute(
          [:prismatic_storage_kuzudb, :seed, :batch, :stop],
          %{duration: duration * 1_000_000, loaded_count: loaded_count},
          %{batch_number: batch_num, record_type: record_type}
        )

        if verbose, do: IO.write(".")

        %{acc |
          loaded: acc.loaded + loaded_count,
          batches_processed: acc.batches_processed + 1
        }

      {:error, batch_errors} ->
        duration = System.monotonic_time(:millisecond) - start_time

        :telemetry.execute(
          [:prismatic_storage_kuzudb, :seed, :batch, :error],
          %{duration: duration * 1_000_000, error_count: length(batch_errors)},
          %{batch_number: batch_num, record_type: record_type}
        )

        if verbose, do: IO.write("E")

        %{acc |
          errors: acc.errors ++ batch_errors,
          batches_failed: acc.batches_failed + 1
        }
    end
  end

  defp load_batch_with_retry(adapter, batch_lines, batch_num, record_type) do
    case load_batch(adapter, batch_lines, batch_num, record_type) do
      {:ok, _loaded_count} = success ->
        success

      {:error, _reason} ->
        # Retry once with individual record processing
        load_batch_individually(adapter, batch_lines, batch_num, record_type)
    end
  end

  defp load_batch(adapter, batch_lines, batch_num, record_type) do
    # Parse all records in batch
    case parse_batch_records(batch_lines, batch_num) do
      {:ok, records} ->
        execute_batch_cypher(adapter, records, record_type)

      {:error, errors} ->
        {:error, errors}
    end
  end

  defp load_batch_individually(adapter, batch_lines, batch_num, record_type) do
    {loaded, errors} =
      batch_lines
      |> Enum.reduce({0, []}, fn {line, line_num}, {loaded_acc, error_acc} ->
        case parse_and_load_single_record(adapter, line, line_num, record_type) do
          :ok ->
            {loaded_acc + 1, error_acc}

          {:error, error} ->
            error_with_batch = Map.put(error, :batch, batch_num)
            {loaded_acc, [error_with_batch | error_acc]}
        end
      end)

    if length(errors) == length(batch_lines) do
      {:error, Enum.reverse(errors)}
    else
      {:ok, loaded}
    end
  end

  defp parse_batch_records(batch_lines, batch_num) do
    {records, errors} =
      batch_lines
      |> Enum.reduce({[], []}, fn {line, line_num}, {records_acc, errors_acc} ->
        case Jason.decode(line) do
          {:ok, record} ->
            {[record | records_acc], errors_acc}

          {:error, decode_error} ->
            error = %{
              batch: batch_num,
              line: line_num,
              error_type: :json_parse_error,
              message: Exception.message(decode_error),
              raw_data: line
            }
            {records_acc, [error | errors_acc]}
        end
      end)

    if length(errors) > 0 do
      {:error, Enum.reverse(errors)}
    else
      {:ok, Enum.reverse(records)}
    end
  end

  defp parse_and_load_single_record(adapter, line, line_num, record_type) do
    with {:ok, record} <- Jason.decode(line),
         {:ok, cypher} <- generate_single_record_cypher(record, record_type),
         {:ok, _result} <- PrismaticStorageKuzudb.query(adapter, cypher) do
      :ok
    else
      {:error, %Jason.DecodeError{} = decode_error} ->
        {:error, %{
          line: line_num,
          error_type: :json_parse_error,
          message: Exception.message(decode_error),
          raw_data: line
        }}

      {:error, reason} ->
        {:error, %{
          line: line_num,
          error_type: :cypher_execution_error,
          message: inspect(reason),
          raw_data: line
        }}
    end
  end

  defp execute_batch_cypher(adapter, records, record_type) do
    case generate_batch_cypher(records, record_type) do
      {:ok, cypher_statements} ->
        # Execute in single transaction for atomicity
        transaction_cypher = Enum.join(cypher_statements, "\n")

        case PrismaticStorageKuzudb.query(adapter, transaction_cypher) do
          {:ok, _result} ->
            {:ok, length(records)}

          {:error, reason} ->
            {:error, [{:cypher_execution_error, inspect(reason), transaction_cypher}]}
        end

      {:error, errors} ->
        {:error, errors}
    end
  end

  defp generate_batch_cypher(records, :entity) do
    cypher_statements =
      records
      |> Enum.map(&entity_to_cypher/1)
      |> Enum.reject(&is_nil/1)

    {:ok, cypher_statements}
  end

  defp generate_batch_cypher(records, :edge) do
    cypher_statements =
      records
      |> Enum.map(&edge_to_cypher/1)
      |> Enum.reject(&is_nil/1)

    {:ok, cypher_statements}
  end

  defp generate_single_record_cypher(record, :entity) do
    case entity_to_cypher(record) do
      nil -> {:error, :unsupported_entity_type}
      cypher -> {:ok, cypher}
    end
  end

  defp generate_single_record_cypher(record, :edge) do
    case edge_to_cypher(record) do
      nil -> {:error, :unsupported_edge_type}
      cypher -> {:ok, cypher}
    end
  end

  defp entity_to_cypher(record) do
    entity_type = record["type"]
    table_name = Map.get(@entity_table_mapping, entity_type)

    if table_name do
      """
      MERGE (n:#{table_name} {id: '#{escape_string(record["id"])}'})
      SET n.canonical_name = '#{escape_string(record["canonical_name"])}',
          n.normalized_name = '#{escape_string(record["normalized_name"])}',
          n.external = '#{escape_json(record["external"])}',
          n.visibility_scope = '#{escape_string(record["visibility_scope"])}',
          n.created_at = '#{escape_string(record["created_at"])}',
          n.evidence_ref = '#{escape_json(record["evidence_ref"])}';
      """
    else
      nil
    end
  end

  defp edge_to_cypher(record) do
    edge_type = record["type"]
    from_id = record["from"]
    to_id = record["to"]

    # We need to determine entity types from IDs to find correct rel table
    # For now, use a simplified mapping - in production, this would query
    # the entity table or use ID prefixes to determine types

    # Simplified: assume person/company/jurisdiction based on ID patterns
    from_type = guess_entity_type_from_id(from_id)
    to_type = guess_entity_type_from_id(to_id)

    table_key = {edge_type, from_type, to_type}
    rel_table = Map.get(@edge_table_mapping, table_key)

    if rel_table do
      from_table = Map.get(@entity_table_mapping, from_type)
      to_table = Map.get(@entity_table_mapping, to_type)

      """
      MATCH (from_node:#{from_table} {id: '#{escape_string(from_id)}'}),
            (to_node:#{to_table} {id: '#{escape_string(to_id)}'})
      MERGE (from_node)-[r:#{rel_table}]->(to_node)
      SET r.confidence = #{record["confidence"]},
          r.visibility_scope = '#{escape_string(record["visibility_scope"])}',
          r.created_at = '#{escape_string(record["created_at"])}',
          r.evidence_ref = '#{escape_json(record["evidence_ref"])}';
      """
    else
      nil
    end
  end

  # Utility functions

  defp guess_entity_type_from_id(id) do
    cond do
      String.contains?(id, "jurisdiction") -> "jurisdiction"
      String.contains?(id, "person") -> "person"
      String.contains?(id, "company") -> "company"
      String.contains?(id, "org") -> "org"
      true -> "company" # default fallback
    end
  end

  defp escape_string(str) when is_binary(str) do
    str
    |> String.replace("'", "\\'")
    |> String.replace("\\", "\\\\")
  end

  defp escape_string(other), do: to_string(other)

  defp escape_json(data) do
    data
    |> Jason.encode!()
    |> escape_string()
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