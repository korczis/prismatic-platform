defmodule Prismatic.Prompts.Storage.PrismaticAdapter do
  @moduledoc """
  Prismatic Storage adapter for the Prompt Library.

  Integrates the Prompt Library with the existing Prismatic Storage trait system,
  providing high-performance, distributed storage with the full benefits of the
  unified storage architecture.

  ## Features

  - **Trait-based storage** - Leverages Prismatic Storage trait system
  - **Multi-backend support** - Store prompts across ETS, Ecto, Meilisearch, KuzuDB
  - **Automatic indexing** - Full-text search via Meilisearch integration
  - **Graph relationships** - Prompt relationships via KuzuDB
  - **Performance optimization** - ETS caching with database persistence
  - **Migration support** - Safe prompt migration between storage backends

  ## Configuration

      config :prismatic, Prismatic.Prompts.Storage.PrismaticAdapter,
        storage_adapters: [
          cache: :ets_cache,
          database: :ecto_db,
          search: :meilisearch,
          graph: :kuzudb
        ],
        default_adapter: :cache,
        write_targets: [:cache, :database, :search],
        search_enabled: true

  ## Storage Strategy

  - **Prompts**: Cache + Database + Search index
  - **Fragments**: Cache + Database
  - **Versions**: Database only (immutable history)
  - **Relationships**: Graph database for dependency mapping

  """

  @behaviour Prismatic.Prompts.Storage.Adapter

  alias Prismatic.Prompts.Core.Types
  alias Prismatic.Prompts.Storage.Adapter
  alias PrismaticStorage

  require Logger

  # Type definitions
  @type prompt_id :: String.t()
  @type fragment_id :: String.t()
  @type version_string :: String.t()
  @type opts :: keyword()
  @type prompt :: Types.Prompt.t()
  @type fragment :: Types.Fragment.t()
  @type version_record :: Types.Version.t()
  @type filter :: map()
  @type stats_result :: map()
  @type diff_result :: %{
          added: [String.t()],
          removed: [String.t()],
          changed: [map()]
        }

  @default_config [
    storage_adapters: [
      cache: :ets_cache,
      database: :ecto_db,
      search: :meilisearch,
      graph: :kuzudb
    ],
    default_adapter: :cache,
    write_targets: [:cache, :database],
    search_enabled: true,
    graph_enabled: true
  ]

  @prompt_namespace "prompts"
  @fragment_namespace "fragments"
  @version_namespace "versions"

  @doc """
  Gets the current configuration.
  """
  @spec config() :: keyword()
  def config do
    Application.get_env(:prismatic, __MODULE__, @default_config)
  end

  @doc """
  Gets a prompt by ID from the Prismatic Storage backend.
  """
  @spec get(prompt_id(), opts()) :: {:ok, prompt()} | {:error, term()}
  @impl Adapter
  @spec get(term(), term()) :: term()
  def get(id, opts \\ []) do
    version = Keyword.get(opts, :version, :latest)
    include_metadata = Keyword.get(opts, :include_metadata, true)

    key = build_prompt_key(id, version)

    # Try cache first, then database
    case multi_get([storage_adapter(:cache), storage_adapter(:database)], key) do
      {:ok, data} ->
        prompt = deserialize_prompt(data)

        if include_metadata do
          {:ok, enrich_prompt_metadata(prompt)}
        else
          {:ok, prompt}
        end

      {:error, :not_found} ->
        {:error, :not_found}

      error ->
        Logger.error("Failed to get prompt #{id}: #{inspect(error)}")
        error
    end
  end

  @doc """
  Saves a prompt to all configured write targets.
  """
  @spec put(prompt(), opts()) :: {:ok, prompt()} | {:error, term()}
  @impl Adapter
  @spec put(term(), term()) :: term()
  def put(prompt, opts \\ []) do
    validate_prompt = Keyword.get(opts, :validate, true)

    # Validate prompt if requested
    with {:ok, validated_prompt} <- maybe_validate(prompt, validate_prompt),
         prompt_data <- serialize_prompt(validated_prompt),
         key <- build_prompt_key(validated_prompt.id),
         :ok <- multi_put(write_targets(), key, prompt_data),
         :ok <- maybe_index_prompt(validated_prompt),
         :ok <- maybe_store_relationships(validated_prompt) do
      emit_telemetry(:put, %{id: validated_prompt.id, status: validated_prompt.status})
      {:ok, validated_prompt}
    else
      error ->
        Logger.error("Failed to put prompt #{prompt.id}: #{inspect(error)}")
        error
    end
  end

  @doc """
  Lists prompts with optional filtering and pagination.
  """
  @spec list(opts()) :: {:ok, [prompt()]} | {:error, term()}
  @impl Adapter
  @spec list(term()) :: term()
  def list(opts \\ []) do
    filter = Keyword.get(opts, :filter, %{})
    limit = Keyword.get(opts, :limit, 100)
    offset = Keyword.get(opts, :offset, 0)

    # Use search index if available and search criteria provided
    if config()[:search_enabled] and has_search_criteria?(filter) do
      list_via_search(filter, limit, offset)
    else
      list_via_storage(filter, limit, offset)
    end
  end

  @doc """
  Gets all versions of a prompt.
  """
  @spec versions(prompt_id(), opts()) :: {:ok, [version_record()]} | {:error, term()}
  @impl Adapter
  @spec versions(term(), term()) :: term()
  def versions(id, _opts \\ []) do
    pattern = build_version_pattern(id)

    case PrismaticStorage.query(storage_adapter(:database), {:prefix_scan, pattern}) do
      {:ok, results} ->
        versions =
          results
          |> Enum.map(&deserialize_version/1)
          |> Enum.sort_by(& &1.created_at, {:desc, DateTime})

        {:ok, versions}

      error ->
        Logger.error("Failed to get versions for prompt #{id}: #{inspect(error)}")
        error
    end
  end

  @doc """
  Publishes a specific version of a prompt.
  """
  @spec publish(prompt_id(), version_string(), opts()) ::
          {:ok, version_record()} | {:error, term()}
  @impl Adapter
  @spec publish(term(), term(), term()) :: term()
  def publish(id, version, opts \\ []) do
    author = Keyword.get(opts, :author, "system")
    message = Keyword.get(opts, :message, "Published version #{version}")

    with {:ok, prompt} <- get(id),
         version_record <- create_version_record(prompt, version, author, message),
         version_data <- serialize_version(version_record),
         version_key <- build_version_key(id, version),
         :ok <- PrismaticStorage.put(storage_adapter(:database), version_key, version_data),
         updated_prompt <- %{
           prompt
           | status: :published,
             updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
         },
         {:ok, _} <- put(updated_prompt) do
      emit_telemetry(:publish, %{id: id, version: version})
      {:ok, version_record}
    else
      error ->
        Logger.error("Failed to publish prompt #{id} version #{version}: #{inspect(error)}")
        error
    end
  end

  @doc """
  Rolls back a prompt to a specific version.
  """
  @spec rollback(prompt_id(), version_string(), opts()) :: {:ok, prompt()} | {:error, term()}
  @impl Adapter
  @spec rollback(term(), term(), term()) :: term()
  def rollback(id, version, _opts \\ []) do
    with {:ok, version_record} <- get_version_record(id, version),
         rollback_prompt <- deserialize_prompt_from_version(version_record),
         {:ok, restored_prompt} <- put(rollback_prompt) do
      emit_telemetry(:rollback, %{id: id, version: version})
      {:ok, restored_prompt}
    else
      error ->
        Logger.error("Failed to rollback prompt #{id} to version #{version}: #{inspect(error)}")
        error
    end
  end

  @doc """
  Computes the difference between two prompt versions.
  """
  @spec diff(prompt_id(), version_string(), version_string(), opts()) ::
          {:ok, diff_result()} | {:error, term()}
  @impl Adapter
  @spec diff(term(), term(), term(), term()) :: term()
  def diff(id, from_version, to_version, _opts \\ []) do
    with {:ok, from_record} <- get_version_record(id, from_version),
         {:ok, to_record} <- get_version_record(id, to_version) do
      diff_result = compute_diff(from_record.content, to_record.content)
      {:ok, diff_result}
    else
      error ->
        Logger.error("Failed to compute diff for prompt #{id}: #{inspect(error)}")
        error
    end
  end

  @doc """
  Deletes a prompt (soft or hard delete based on options).
  """
  @spec delete(prompt_id(), opts()) :: :ok | {:error, term()}
  @impl Adapter
  @spec delete(term(), term()) :: term()
  def delete(id, opts \\ []) do
    soft_delete = Keyword.get(opts, :soft_delete, false)

    if soft_delete do
      # Update prompt status to archived
      with {:ok, prompt} <- get(id),
           archived_prompt <- %{
             prompt
             | status: :archived,
               metadata: Map.put(prompt.metadata, :deleted, true)
           },
           {:ok, _} <- put(archived_prompt) do
        :ok
      end
    else
      # Hard delete from all storage backends
      key = build_prompt_key(id)

      with :ok <- multi_delete(all_adapters(), key),
           :ok <- delete_all_versions(id),
           :ok <- maybe_remove_from_search(id),
           :ok <- maybe_remove_relationships(id) do
        emit_telemetry(:delete, %{id: id, soft: false})
        :ok
      else
        error ->
          Logger.error("Failed to delete prompt #{id}: #{inspect(error)}")
          error
      end
    end
  end

  @doc """
  Gets a fragment by ID.
  """
  @spec get_fragment(fragment_id(), opts()) :: {:ok, fragment()} | {:error, term()}
  @impl Adapter
  @spec get_fragment(term(), term()) :: {:ok, term()} | {:error, term()}
  def get_fragment(id, _opts \\ []) do
    key = build_fragment_key(id)

    case multi_get([storage_adapter(:cache), storage_adapter(:database)], key) do
      {:ok, data} ->
        fragment = deserialize_fragment(data)
        {:ok, fragment}

      error ->
        Logger.error("Failed to get fragment #{id}: #{inspect(error)}")
        error
    end
  end

  @doc """
  Saves a fragment to all configured write targets.
  """
  @spec put_fragment(fragment(), opts()) :: {:ok, fragment()} | {:error, term()}
  @impl Adapter
  @spec put_fragment(term(), term()) :: term()
  def put_fragment(fragment, _opts \\ []) do
    fragment_data = serialize_fragment(fragment)
    key = build_fragment_key(fragment.id)

    case multi_put(write_targets(), key, fragment_data) do
      :ok ->
        emit_telemetry(:put_fragment, %{id: fragment.id})
        {:ok, fragment}

      error ->
        Logger.error("Failed to put fragment #{fragment.id}: #{inspect(error)}")
        error
    end
  end

  @doc """
  Lists all fragments.
  """
  @spec list_fragments(opts()) :: {:ok, [fragment()]} | {:error, term()}
  @impl Adapter
  @spec list_fragments(term()) :: list()
  def list_fragments(_opts \\ []) do
    pattern = build_fragment_pattern()

    case PrismaticStorage.query(storage_adapter(:database), {:prefix_scan, pattern}) do
      {:ok, results} ->
        fragments = Enum.map(results, &deserialize_fragment/1)
        {:ok, fragments}

      error ->
        Logger.error("Failed to list fragments: #{inspect(error)}")
        error
    end
  end

  @doc """
  Deletes a fragment from all storage backends.
  """
  @spec delete_fragment(fragment_id(), opts()) :: :ok | {:error, term()}
  @impl Adapter
  @spec delete_fragment(term(), term()) :: :ok | {:error, term()}
  def delete_fragment(id, _opts \\ []) do
    key = build_fragment_key(id)

    case multi_delete(all_adapters(), key) do
      :ok ->
        emit_telemetry(:delete_fragment, %{id: id})
        :ok

      error ->
        Logger.error("Failed to delete fragment #{id}: #{inspect(error)}")
        error
    end
  end

  @doc """
  Checks the health of all configured storage adapters.
  """
  @spec health_check(opts()) :: :ok | {:error, term()}
  @impl Adapter
  @spec health_check(term()) :: term()
  def health_check(_opts \\ []) do
    # Check all configured storage adapters
    adapters = all_adapters()

    health_results =
      Enum.map(adapters, fn adapter ->
        case PrismaticStorage.health_check(adapter) do
          :ok -> {adapter, :healthy}
          error -> {adapter, {:unhealthy, error}}
        end
      end)

    unhealthy = Enum.filter(health_results, fn {_, status} -> status != :healthy end)

    if Enum.empty?(unhealthy) do
      :ok
    else
      {:error, {:adapters_unhealthy, unhealthy}}
    end
  end

  @doc """
  Returns statistics about stored prompts and fragments.
  """
  @spec stats(opts()) :: {:ok, stats_result()} | {:error, term()}
  @impl Adapter
  @spec stats(term()) :: term()
  def stats(_opts \\ []) do
    with {:ok, prompts} <- list(),
         {:ok, fragments} <- list_fragments(),
         {:ok, adapter_stats} <- get_adapter_stats() do
      {:ok,
       %{
         total_prompts: length(prompts),
         total_fragments: length(fragments),
         prompts_by_status: count_by_status(prompts),
         last_updated: get_last_updated(prompts),
         storage_stats: adapter_stats
       }}
    end
  end

  # Private implementation functions

  defp storage_adapter(type) do
    config()[:storage_adapters][type]
  end

  defp write_targets do
    Enum.map(config()[:write_targets], &storage_adapter/1)
  end

  defp all_adapters do
    config()[:storage_adapters] |> Keyword.values()
  end

  defp build_prompt_key(id, version \\ :latest) do
    case version do
      :latest -> "#{@prompt_namespace}:#{id}"
      v -> "#{@prompt_namespace}:#{id}:#{v}"
    end
  end

  defp build_fragment_key(id) do
    "#{@fragment_namespace}:#{id}"
  end

  defp build_version_key(prompt_id, version) do
    "#{@version_namespace}:#{prompt_id}:#{version}"
  end

  defp build_version_pattern(prompt_id) do
    "#{@version_namespace}:#{prompt_id}:*"
  end

  defp build_fragment_pattern do
    "#{@fragment_namespace}:*"
  end

  defp serialize_prompt(prompt) do
    prompt
    |> Map.from_struct()
    |> Jason.encode!()
  end

  defp deserialize_prompt(data) when is_binary(data) do
    data
    |> Jason.decode!(keys: :atoms)
    |> then(&struct(Types.Prompt, &1))
  end

  defp serialize_fragment(fragment) do
    fragment
    |> Map.from_struct()
    |> Jason.encode!()
  end

  defp deserialize_fragment(data) when is_binary(data) do
    data
    |> Jason.decode!(keys: :atoms)
    |> then(&struct(Types.Fragment, &1))
  end

  defp serialize_version(version) do
    version
    |> Map.from_struct()
    |> Jason.encode!()
  end

  defp deserialize_version(data) when is_binary(data) do
    data
    |> Jason.decode!(keys: :atoms)
    |> then(&struct(Types.Version, &1))
  end

  defp multi_get(adapters, key) do
    Enum.reduce_while(adapters, {:error, :not_found}, fn adapter, _acc ->
      case PrismaticStorage.get(adapter, key) do
        {:ok, value} -> {:halt, {:ok, value}}
        {:error, :not_found} -> {:cont, {:error, :not_found}}
        error -> {:halt, error}
      end
    end)
  end

  defp multi_put(adapters, key, value) do
    results = Enum.map(adapters, &PrismaticStorage.put(&1, key, value))

    case Enum.find(results, &match?({:error, _}, &1)) do
      nil -> :ok
      error -> error
    end
  end

  defp multi_delete(adapters, key) do
    results = Enum.map(adapters, &PrismaticStorage.delete(&1, key))

    case Enum.find(results, &match?({:error, _}, &1)) do
      nil -> :ok
      error -> error
    end
  end

  defp maybe_validate(prompt, false), do: {:ok, prompt}
  defp maybe_validate(prompt, true), do: Types.Prompt.validate(prompt)

  defp maybe_index_prompt(prompt) do
    if config()[:search_enabled] and storage_adapter(:search) do
      search_doc = build_search_document(prompt)
      PrismaticStorage.put(storage_adapter(:search), prompt.id, search_doc)
    else
      :ok
    end
  end

  defp maybe_store_relationships(prompt) do
    if config()[:graph_enabled] and storage_adapter(:graph) do
      # Store prompt relationships in graph database
      relationships = extract_relationships(prompt)

      Enum.each(relationships, fn rel ->
        PrismaticStorage.put(storage_adapter(:graph), rel.id, rel)
      end)

      :ok
    else
      :ok
    end
  end

  defp build_search_document(prompt) do
    %{
      id: prompt.id,
      title: prompt.title,
      description: prompt.description,
      content: prompt.content,
      tags: prompt.tags,
      audience: prompt.audience,
      status: prompt.status,
      created_at: prompt.created_at,
      updated_at: prompt.updated_at
    }
  end

  defp extract_relationships(prompt) do
    # Extract fragment dependencies and other relationships
    fragment_deps =
      Enum.map(prompt.fragments, fn frag_ref ->
        %{
          id: "#{prompt.id}->#{frag_ref.id}",
          type: :uses_fragment,
          from: prompt.id,
          to: frag_ref.id,
          metadata: %{order: frag_ref.order, params: frag_ref.params}
        }
      end)

    overlay_deps =
      Enum.map(prompt.overlays, fn overlay ->
        %{
          id: "#{prompt.id}->#{overlay.id}",
          type: :uses_overlay,
          from: prompt.id,
          to: overlay.id,
          metadata: %{weight: overlay.weight, type: overlay.type}
        }
      end)

    fragment_deps ++ overlay_deps
  end

  defp has_search_criteria?(filter) do
    Map.has_key?(filter, :search) or
      Map.has_key?(filter, :tags) or
      Map.has_key?(filter, :audience)
  end

  defp list_via_search(filter, limit, offset) do
    search_query = build_search_query(filter)

    case PrismaticStorage.query(storage_adapter(:search), search_query) do
      {:ok, results} ->
        prompts =
          results
          |> Enum.drop(offset)
          |> Enum.take(limit)
          |> Enum.map(&get_prompt_from_search_result/1)
          |> Enum.filter(&match?({:ok, _}, &1))
          |> Enum.map(fn {:ok, prompt} -> prompt end)

        {:ok, prompts}

      error ->
        error
    end
  end

  defp list_via_storage(filter, limit, offset) do
    pattern = "#{@prompt_namespace}:*"

    case PrismaticStorage.query(storage_adapter(:database), {:prefix_scan, pattern}) do
      {:ok, results} ->
        prompts =
          results
          |> Enum.map(&deserialize_prompt/1)
          |> apply_filter(filter)
          |> Enum.drop(offset)
          |> Enum.take(limit)

        {:ok, prompts}

      error ->
        error
    end
  end

  defp build_search_query(filter) do
    # Build Meilisearch query from filter criteria
    %{
      q: Map.get(filter, :search, ""),
      filter: build_search_filters(filter),
      # Will be limited later in list_via_search
      limit: 1000
    }
  end

  defp build_search_filters(filter) do
    filters = []

    filters =
      if tags = Map.get(filter, :tags) do
        tag_filter = Enum.map_join(tags, " OR ", &"tags = #{&1}")
        ["(#{tag_filter})" | filters]
      else
        filters
      end

    filters =
      if statuses = Map.get(filter, :status) do
        status_filter = Enum.map_join(statuses, " OR ", &"status = #{&1}")
        ["(#{status_filter})" | filters]
      else
        filters
      end

    filters =
      if audiences = Map.get(filter, :audience) do
        audience_filter = Enum.map_join(audiences, " OR ", &"audience = #{&1}")
        ["(#{audience_filter})" | filters]
      else
        filters
      end

    Enum.join(filters, " AND ")
  end

  defp get_prompt_from_search_result(result) do
    get(result.id)
  end

  defp apply_filter(prompts, filter) do
    prompts
    |> filter_by_tags(Map.get(filter, :tags))
    |> filter_by_status(Map.get(filter, :status))
    |> filter_by_audience(Map.get(filter, :audience))
    |> filter_by_search(Map.get(filter, :search))
  end

  defp filter_by_tags(prompts, nil), do: prompts

  defp filter_by_tags(prompts, tags) do
    Enum.filter(prompts, fn prompt ->
      Enum.any?(tags, &(&1 in prompt.tags))
    end)
  end

  defp filter_by_status(prompts, nil), do: prompts

  defp filter_by_status(prompts, statuses) do
    Enum.filter(prompts, &(&1.status in statuses))
  end

  defp filter_by_audience(prompts, nil), do: prompts

  defp filter_by_audience(prompts, audiences) do
    Enum.filter(prompts, fn prompt ->
      Enum.any?(audiences, &(&1 in prompt.audience))
    end)
  end

  defp filter_by_search(prompts, nil), do: prompts

  defp filter_by_search(prompts, search_term) do
    search_term = String.downcase(search_term)

    Enum.filter(prompts, fn prompt ->
      String.contains?(String.downcase(prompt.title), search_term) or
        String.contains?(String.downcase(prompt.description || ""), search_term) or
        String.contains?(String.downcase(prompt.content), search_term)
    end)
  end

  defp create_version_record(prompt, version, author, message) do
    %Types.Version{
      prompt_id: prompt.id,
      version: version,
      checksum: Types.Version.generate_checksum(prompt.content),
      author: author,
      message: message,
      content: prompt.content,
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: %{prompt_metadata: prompt.metadata}
    }
  end

  defp get_version_record(prompt_id, version) do
    key = build_version_key(prompt_id, version)

    case PrismaticStorage.get(storage_adapter(:database), key) do
      {:ok, data} -> {:ok, deserialize_version(data)}
      error -> error
    end
  end

  defp deserialize_prompt_from_version(version_record) do
    # Reconstruct prompt from version record
    %Types.Prompt{
      id: version_record.prompt_id,
      title: "Restored from version #{version_record.version}",
      content: version_record.content,
      status: :draft,
      created_at: version_record.created_at,
      updated_at: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: Map.get(version_record.metadata, :prompt_metadata, %{})
    }
  end

  defp compute_diff(from_content, to_content) do
    # Simple line-based diff implementation
    from_lines = String.split(from_content, "\n")
    to_lines = String.split(to_content, "\n")

    %{
      added: to_lines -- from_lines,
      removed: from_lines -- to_lines,
      # Simplified - would implement proper diff algorithm
      changed: []
    }
  end

  defp delete_all_versions(prompt_id) do
    pattern = build_version_pattern(prompt_id)

    case PrismaticStorage.query(storage_adapter(:database), {:prefix_scan, pattern}) do
      {:ok, version_keys} ->
        Enum.each(version_keys, fn key ->
          PrismaticStorage.delete(storage_adapter(:database), key)
        end)

        :ok

      error ->
        error
    end
  end

  defp maybe_remove_from_search(id) do
    if config()[:search_enabled] and storage_adapter(:search) do
      PrismaticStorage.delete(storage_adapter(:search), id)
    else
      :ok
    end
  end

  defp maybe_remove_relationships(_id) do
    if config()[:graph_enabled] and storage_adapter(:graph) do
      # Remove all relationships involving this prompt
      # Implementation would depend on graph database structure
      :ok
    else
      :ok
    end
  end

  defp enrich_prompt_metadata(prompt) do
    # Add computed metadata like relationship counts, usage stats, etc.
    metadata =
      Map.merge(prompt.metadata, %{
        fragment_count: length(prompt.fragments),
        overlay_count: length(prompt.overlays),
        last_accessed: DateTime.utc_now() |> DateTime.truncate(:second)
      })

    %{prompt | metadata: metadata}
  end

  defp count_by_status(prompts) do
    Enum.group_by(prompts, & &1.status)
    |> Enum.map(fn {status, prompts} -> {status, length(prompts)} end)
    |> Enum.into(%{})
  end

  defp get_last_updated(prompts) do
    prompts
    |> Enum.map(& &1.updated_at)
    |> Enum.filter(& &1)
    |> Enum.max(DateTime, fn -> nil end)
  end

  defp get_adapter_stats do
    adapters = all_adapters()

    stats =
      Enum.map(adapters, fn adapter ->
        case PrismaticStorage.Health.check_adapter(adapter) do
          {:ok, adapter_stats} -> {adapter, adapter_stats}
          _ -> {adapter, %{}}
        end
      end)

    {:ok, Enum.into(stats, %{})}
  end

  defp emit_telemetry(action, metadata) do
    :telemetry.execute([:prismatic, :prompts, :storage, action], %{count: 1}, metadata)
  end
end
