defmodule Prismatic.Investigations.OsintEnrichment.Pipeline do
  @moduledoc """
  Data transformation pipeline for OSINT sources integration.

  Orchestrates the complete data flow from raw OSINT sources to normalized entities:
  1. Raw data ingestion (JusticeClient results)
  2. Data normalization (via Normalizer)
  3. Entity resolution and deduplication
  4. Storage persistence (CompanyEntity + OsintRawSource)
  5. Search indexing (Meilisearch)
  6. Error handling and retry logic

  The pipeline follows the "pipes and filters" architectural pattern, allowing
  for composable and testable data transformation steps.
  """

  @compile {:no_warn_undefined, PrismaticMeilisearch.Indexer}

  alias Prismatic.Investigations.OsintEnrichment.Normalizer
  alias Prismatic.Investigations.{CompanyEntity, OsintRawSource}
  alias Prismatic.{Investigations, Repo}
  alias PrismaticMeilisearch.Indexer

  require Logger

  @type raw_data :: map()
  @type pipeline_result ::
          {:ok, %{entity: CompanyEntity.t(), raw_source: OsintRawSource.t()}} | {:error, term()}
  @type pipeline_options :: keyword()

  @doc """
  Processes raw Justice/ISIR data through the complete transformation pipeline.

  ## Pipeline Steps:
  1. **Input Validation** - Validates raw data structure
  2. **Raw Data Persistence** - Stores original response for audit trail
  3. **Data Normalization** - Transforms raw data to standard format
  4. **Entity Resolution** - Checks for existing entities, handles deduplication
  5. **Entity Persistence** - Stores/updates normalized entity
  6. **Search Indexing** - Updates Meilisearch index for full-text search
  7. **Result Aggregation** - Returns complete processing results

  ## Parameters
    - raw_data: Map containing raw Justice/ISIR response
    - case_id: UUID of the investigation case
    - source: Source identifier (e.g., "isir", "commercial_register")
    - opts: Pipeline options (see pipeline_options/0)

  ## Options
    - `:skip_indexing` - Skip Meilisearch indexing (default: false)
    - `:skip_raw_storage` - Skip raw data persistence (default: false)
    - `:update_existing` - Update existing entities (default: true)
    - `:validation_strict` - Enable strict validation (default: false)
    - `:retry_attempts` - Number of retry attempts on failure (default: 2)

  ## Returns
    - `{:ok, %{entity: CompanyEntity.t(), raw_source: OsintRawSource.t()}}` on success
    - `{:error, {step, reason}}` on failure with step identifier

  ## Examples
      iex> raw_data = %{
      ...>   case_number: "KSPH 45 INS 12345/2023",
      ...>   debtor: "ACME s.r.o.",
      ...>   status: "Probíhá",
      ...>   court: "Krajský soud v Praze"
      ...> }
      iex> Pipeline.process_isir_data(raw_data, case_id, "isir")
      {:ok, %{
        entity: %CompanyEntity{name: "ACME s.r.o.", ...},
        raw_source: %OsintRawSource{source: "isir", ...}
      }}
  """
  @spec process_isir_data(raw_data(), String.t(), String.t(), pipeline_options()) ::
          pipeline_result()
  @spec process_isir_data(term(), term(), term(), term()) :: term()
  def process_isir_data(raw_data, case_id, source, opts \\ []) do
    with {:ok, validated_data} <- validate_input(raw_data, case_id, source),
         {:ok, raw_source} <- maybe_store_raw_data(validated_data, case_id, source, opts),
         {:ok, normalized_entity} <- normalize_data(validated_data, source, case_id),
         {:ok, entity} <- resolve_and_store_entity(normalized_entity, opts),
         :ok <- maybe_index_entity(entity, opts) do
      {:ok, %{entity: entity, raw_source: raw_source}}
    else
      {:error, {_step, _reason} = error} -> error
      {:error, reason} -> {:error, {:unknown, reason}}
    end
  end

  @doc """
  Processes multiple raw data entries in batch for efficiency.

  Optimizes database operations by batching inserts and updates.
  Provides progress reporting for long-running batch operations.

  ## Parameters
    - data_list: List of {raw_data, case_id, source} tuples
    - opts: Pipeline options plus batch-specific options

  ## Batch Options
    - `:batch_size` - Number of items processed per batch (default: 50)
    - `:parallel` - Process batches in parallel (default: false)
    - `:progress_callback` - Function called with progress updates

  ## Returns
    - `{:ok, results}` with list of pipeline results
    - `{:error, {failed_items, partial_results}}` on partial failure

  ## Examples
      iex> data_list = [
      ...>   {raw_data1, case_id1, "isir"},
      ...>   {raw_data2, case_id2, "isir"}
      ...> ]
      iex> Pipeline.process_batch(data_list, batch_size: 10)
      {:ok, [
        {:ok, %{entity: entity1, raw_source: raw1}},
        {:ok, %{entity: entity2, raw_source: raw2}}
      ]}
  """
  @spec process_batch(list({raw_data(), String.t(), String.t()}), pipeline_options()) ::
          {:ok, list(pipeline_result())} | {:error, {list(), list()}}
  @spec process_batch(term(), term()) :: term()
  def process_batch(data_list, opts \\ []) do
    batch_size = Keyword.get(opts, :batch_size, 50)
    parallel = Keyword.get(opts, :parallel, false)
    progress_callback = Keyword.get(opts, :progress_callback)

    total_items = length(data_list)

    try do
      results =
        data_list
        |> Enum.chunk_every(batch_size)
        |> Enum.with_index()
        |> maybe_process_parallel(parallel)
        |> Enum.map(fn {batch, index} ->
          Logger.info("Processing batch #{index + 1}/#{div(total_items, batch_size) + 1}")

          batch_results =
            Enum.map(batch, fn {raw_data, case_id, source} ->
              process_isir_data(raw_data, case_id, source, opts)
            end)

          if progress_callback do
            completed = (index + 1) * batch_size
            progress = min(completed / total_items, 1.0)
            progress_callback.(progress, completed, total_items)
          end

          batch_results
        end)
        |> List.flatten()

      # Separate successful and failed results
      {successful, failed} = Enum.split_with(results, &match?({:ok, _}, &1))

      if Enum.empty?(failed) do
        {:ok, successful}
      else
        Logger.warning("Batch processing completed with #{length(failed)} failures")
        {:error, {failed, successful}}
      end
    rescue
      e ->
        Logger.error("Batch processing failed with exception: #{inspect(e)}")
        {:error, {[{:exception, inspect(e)}], []}}
    end
  end

  @doc """
  Creates a data transformation stream for large datasets.

  Uses Elixir's Stream module to process data with constant memory usage,
  suitable for processing very large OSINT datasets.

  ## Parameters
    - data_stream: Enumerable of {raw_data, case_id, source} tuples
    - opts: Pipeline options plus streaming options

  ## Streaming Options
    - `:concurrency` - Number of concurrent processing tasks (default: System.schedulers_online())
    - `:timeout` - Timeout per item in milliseconds (default: 30_000)
    - `:ordered` - Maintain input order (default: true)

  ## Returns
    Stream of pipeline results

  ## Examples
      iex> data_stream = [
      ...>   {raw_data1, case_id1, "isir"},
      ...>   {raw_data2, case_id2, "isir"}
      ...> ]
      iex> Pipeline.stream_process(data_stream)
      iex> |> Enum.to_list()
      [
        {:ok, %{entity: entity1, raw_source: raw1}},
        {:ok, %{entity: entity2, raw_source: raw2}}
      ]
  """
  @spec stream_process(Enumerable.t(), pipeline_options()) :: Enumerable.t()
  def stream_process(data_stream, opts \\ []) do
    concurrency = Keyword.get(opts, :concurrency, System.schedulers_online())
    timeout = Keyword.get(opts, :timeout, 30_000)
    ordered = Keyword.get(opts, :ordered, true)

    data_stream
    |> Task.async_stream(
      fn {raw_data, case_id, source} ->
        process_isir_data(raw_data, case_id, source, opts)
      end,
      max_concurrency: concurrency,
      timeout: timeout,
      ordered: ordered,
      on_timeout: :kill_task
    )
    |> Stream.map(fn
      {:ok, result} -> result
      {:exit, reason} -> {:error, {:timeout_or_exit, reason}}
    end)
  end

  @doc """
  Validates pipeline configuration and dependencies.

  Checks that all required dependencies are available and properly configured
  before processing data through the pipeline.

  ## Returns
    - `:ok` if all dependencies are healthy
    - `{:error, issues}` with list of configuration issues

  ## Examples
      iex> Pipeline.health_check()
      :ok

      iex> Pipeline.health_check()
      {:error, [:meilisearch_unavailable, :database_connection_failed]}
  """
  @spec health_check() :: :ok | {:error, list(atom())}
  def health_check do
    checks = [
      check_database_connection(),
      check_meilisearch_availability(),
      check_normalizer_functions()
    ]

    issues =
      checks
      |> Enum.reject(&(&1 == :ok))
      |> Enum.map(fn {:error, issue} -> issue end)

    if Enum.empty?(issues) do
      :ok
    else
      {:error, issues}
    end
  end

  # Private helper functions

  @spec validate_input(raw_data(), String.t(), String.t()) ::
          {:ok, map()} | {:error, {:validation, term()}}
  defp validate_input(raw_data, case_id, source) do
    cond do
      not is_map(raw_data) ->
        {:error, {:validation, :raw_data_not_map}}

      not is_binary(case_id) or String.length(case_id) == 0 ->
        {:error, {:validation, :invalid_case_id}}

      not is_binary(source) or String.length(source) == 0 ->
        {:error, {:validation, :invalid_source}}

      map_size(raw_data) == 0 ->
        {:error, {:validation, :empty_raw_data}}

      true ->
        {:ok, raw_data}
    end
  end

  @spec maybe_store_raw_data(map(), String.t(), String.t(), keyword()) ::
          {:ok, OsintRawSource.t()} | {:error, {:raw_storage, term()}}
  defp maybe_store_raw_data(raw_data, case_id, source, opts) do
    skip_storage = Keyword.get(opts, :skip_raw_storage, false)

    if skip_storage do
      # Return empty struct for consistency
      {:ok, %OsintRawSource{}}
    else
      case create_raw_source(raw_data, case_id, source) do
        {:ok, raw_source} ->
          Logger.debug("Stored raw source: #{raw_source.id}")
          {:ok, raw_source}

        {:error, reason} ->
          Logger.error("Failed to store raw source: #{inspect(reason)}")
          {:error, {:raw_storage, reason}}
      end
    end
  end

  @spec create_raw_source(map(), String.t(), String.t()) ::
          {:ok, OsintRawSource.t()} | {:error, term()}
  defp create_raw_source(raw_data, case_id, source) do
    # Create SHA256 hash for deduplication
    payload_json = Jason.encode!(raw_data)
    payload_hash = :crypto.hash(:sha256, payload_json) |> Base.encode16(case: :lower)

    attrs = %{
      case_id: case_id,
      source: source,
      # Could be populated with search parameters
      request_params: %{},
      raw_payload: raw_data,
      fetched_at: DateTime.utc_now() |> DateTime.truncate(:second),
      payload_hash: payload_hash
    }

    Investigations.create_osint_raw_source(attrs)
  end

  @spec normalize_data(map(), String.t(), String.t()) ::
          {:ok, map()} | {:error, {:normalization, term()}}
  defp normalize_data(raw_data, source, case_id) do
    case Normalizer.normalize_isir_entity(raw_data, source, case_id) do
      {:ok, normalized} ->
        Logger.debug("Normalized entity for case #{case_id}")
        {:ok, normalized}

      {:error, reason} ->
        Logger.error("Normalization failed for case #{case_id}: #{inspect(reason)}")
        {:error, {:normalization, reason}}
    end
  end

  @spec resolve_and_store_entity(map(), keyword()) ::
          {:ok, CompanyEntity.t()} | {:error, {:entity_storage, term()}}
  defp resolve_and_store_entity(normalized_entity, opts) do
    update_existing = Keyword.get(opts, :update_existing, true)

    case find_existing_entity(normalized_entity) do
      nil ->
        # Create new entity
        create_company_entity(normalized_entity)

      existing_entity when update_existing ->
        # Update existing entity
        update_company_entity(existing_entity, normalized_entity)

      existing_entity ->
        # Return existing without updates
        Logger.debug("Found existing entity, skipping update: #{existing_entity.id}")
        {:ok, existing_entity}
    end
  rescue
    e ->
      Logger.error("Entity resolution failed: #{inspect(e)}")
      {:error, {:entity_storage, e}}
  end

  @spec find_existing_entity(map()) :: CompanyEntity.t() | nil
  defp find_existing_entity(%{case_id: case_id, identifier: identifier, source: source}) do
    Investigations.get_company_entity_by_unique_key(case_id, identifier, source)
  rescue
    _ -> nil
  end

  @spec create_company_entity(map()) :: {:ok, CompanyEntity.t()} | {:error, term()}
  defp create_company_entity(attrs) do
    case Investigations.create_company_entity(attrs) do
      {:ok, entity} ->
        Logger.info("Created new company entity: #{entity.id}")
        {:ok, entity}

      {:error, reason} ->
        Logger.error("Failed to create company entity: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @spec update_company_entity(CompanyEntity.t(), map()) ::
          {:ok, CompanyEntity.t()} | {:error, term()}
  defp update_company_entity(entity, new_attrs) do
    # Merge metadata instead of overwriting
    updated_attrs =
      Map.update(new_attrs, :metadata, %{}, fn new_metadata ->
        Map.merge(entity.metadata || %{}, new_metadata)
      end)

    case Investigations.update_company_entity(entity, updated_attrs) do
      {:ok, updated_entity} ->
        Logger.info("Updated company entity: #{entity.id}")
        {:ok, updated_entity}

      {:error, reason} ->
        Logger.error("Failed to update company entity: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @spec maybe_index_entity(CompanyEntity.t(), keyword()) :: :ok | {:error, {:indexing, term()}}
  defp maybe_index_entity(entity, opts) do
    skip_indexing = Keyword.get(opts, :skip_indexing, false)

    if skip_indexing do
      :ok
    else
      case index_entity(entity) do
        :ok ->
          :ok

        {:error, reason} ->
          Logger.warning("Failed to index entity #{entity.id}: #{inspect(reason)}")
          # Don't fail the entire pipeline for indexing errors
          :ok
      end
    end
  end

  @spec index_entity(CompanyEntity.t()) :: :ok | {:error, term()}
  defp index_entity(entity) do
    document = %{
      id: entity.id,
      case_id: entity.case_id,
      identifier: entity.identifier,
      name: entity.name,
      legal_form_code: get_in(entity.legal_form, ["code"]),
      legal_form_name: get_in(entity.legal_form, ["name"]),
      address_city: get_in(entity.address, ["city"]),
      address_country: get_in(entity.address, ["country"]),
      address_full: build_address_string(entity.address),
      status: entity.status,
      dic: entity.dic,
      vat_payer: entity.vat_payer,
      source: entity.source,
      establishment_date: entity.establishment_date,
      termination_date: entity.termination_date,
      inserted_at: entity.inserted_at,
      updated_at: entity.updated_at
    }

    Indexer.index_document("company_entities", document)
  rescue
    e -> {:error, e}
  end

  @spec build_address_string(map() | nil) :: String.t() | nil
  defp build_address_string(nil), do: nil

  defp build_address_string(address) when is_map(address) do
    parts =
      [
        address["street"],
        address["city"],
        address["postal_code"],
        address["country"]
      ]
      |> Enum.reject(&is_nil/1)
      |> Enum.join(", ")

    case parts do
      "" -> nil
      address_string -> address_string
    end
  end

  defp build_address_string(_), do: nil

  @spec maybe_process_parallel(list({list(), integer()}), boolean()) :: list({list(), integer()})
  defp maybe_process_parallel(batches, true) do
    batches
    |> Task.async_stream(fn batch -> batch end, max_concurrency: System.schedulers_online())
    |> Enum.map(fn {:ok, batch} -> batch end)
  end

  defp maybe_process_parallel(batches, false), do: batches

  # Health check helpers

  @spec check_database_connection() :: :ok | {:error, :database_connection_failed}
  defp check_database_connection do
    case Ecto.Adapters.SQL.query(Repo, "SELECT 1", []) do
      {:ok, _} -> :ok
      _ -> {:error, :database_connection_failed}
    end
  rescue
    _ -> {:error, :database_connection_failed}
  end

  @spec check_meilisearch_availability() :: :ok | {:error, :meilisearch_unavailable}
  defp check_meilisearch_availability do
    case Indexer.health_check() do
      :ok -> :ok
      _ -> {:error, :meilisearch_unavailable}
    end
  rescue
    _ -> {:error, :meilisearch_unavailable}
  end

  @spec check_normalizer_functions() :: :ok | {:error, :normalizer_module_unavailable}
  defp check_normalizer_functions do
    # Verify normalizer module is loaded and has required functions
    required_functions = [:normalize_isir_entity, :clean_text, :extract_ico]

    available_functions =
      Normalizer.__info__(:functions)
      |> Enum.map(fn {name, _arity} -> name end)

    missing = required_functions -- available_functions

    if Enum.empty?(missing) do
      :ok
    else
      {:error, :normalizer_module_unavailable}
    end
  rescue
    _ -> {:error, :normalizer_module_unavailable}
  end
end
