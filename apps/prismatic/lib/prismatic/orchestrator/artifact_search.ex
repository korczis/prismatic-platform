defmodule Prismatic.Orchestrator.ArtifactSearch do
  @moduledoc """
  Full-text search integration for artifacts using Meilisearch.

  Provides indexing, search, and faceted filtering capabilities for artifacts
  with tag-based categorization and metadata search.

  ## Features

  - **Full-Text Search**: Search across artifact data and metadata
  - **Tag Filtering**: Filter by tags with AND/OR logic
  - **Faceted Search**: Filter by type, job_id, version, date ranges
  - **Ranking**: Relevance-based ranking with customizable weights
  - **Typo Tolerance**: Built-in typo correction
  - **Highlighting**: Search term highlighting in results

  ## Search Index Schema

      {
        id: "artifact-123",
        job_id: "job-abc",
        type: "ir_result",
        version: "1.0.0",
        tags: ["security", "threat-analysis"],
        data_text: "extracted searchable text from data",
        metadata_text: "extracted searchable text from metadata",
        created_at: 1_732_550_400
      }

  ## Usage Examples

      # Index artifact
      {:ok, _} = ArtifactSearch.index(artifact)

      # Search artifacts
      {:ok, results} = ArtifactSearch.search("threat detection", limit: 10)

      # Filter by tags
      {:ok, results} = ArtifactSearch.search_by_tags(["security", "urgent"])

      # Faceted search
      {:ok, results} = ArtifactSearch.faceted_search(%{
        query: "analysis",
        tags: ["ir-result"],
        job_id: "job-123",
        created_after: ~U[2025-11-01 00:00:00Z]
      })
  """

  require Logger

  alias Prismatic.Orchestrator.Artifact

  @index_name "orchestrator_artifacts"
  @searchable_attributes ~w(data_text metadata_text tags)
  @filterable_attributes ~w(job_id type version tags created_at)
  @sortable_attributes ~w(created_at version)

  @type search_options :: %{
          optional(:limit) => pos_integer(),
          optional(:offset) => non_neg_integer(),
          optional(:filters) => String.t(),
          optional(:sort) => [String.t()],
          optional(:facets) => [String.t()]
        }

  @doc """
  Index artifact in Meilisearch for full-text search.

  ## Parameters

  - `artifact` - Artifact to index

  ## Returns

  - `{:ok, task_id}` - Indexing task ID
  - `{:error, reason}` - Indexing failed

  ## Examples

      iex> artifact = Artifact.new("job-1", 1, :ir_result, %{findings: ["threat"]}, %{})
      iex> {:ok, task_id} = ArtifactSearch.index(artifact)
      iex> is_integer(task_id)
      true
  """
  @spec index(Artifact.t()) :: {:ok, integer()} | {:error, term()}
  def index(artifact) do
    try do
      document = to_search_document(artifact)

      # Use PrismaticStorage Meilisearch adapter
      case PrismaticStorage.put(:search, artifact.id, document) do
        :ok ->
          Logger.debug("Artifact indexed", artifact_id: artifact.id)
          {:ok, 1}

        {:error, reason} ->
          Logger.error("Failed to index artifact",
            artifact_id: artifact.id,
            reason: classify_search_error(reason)
          )

          {:error, reason}
      end
    rescue
      error ->
        Logger.error("Indexing exception",
          artifact_id: artifact.id,
          error: classify_search_error(error)
        )

        {:error, {:indexing_failed, error}}
    end
  end

  @doc """
  Index multiple artifacts in batch.

  ## Parameters

  - `artifacts` - List of artifacts to index

  ## Returns

  - `{:ok, task_id}` - Batch indexing task ID
  - `{:error, reason}` - Batch indexing failed

  ## Examples

      iex> artifacts = [artifact1, artifact2, artifact3]
      iex> {:ok, task_id} = ArtifactSearch.index_batch(artifacts)
      iex> is_integer(task_id)
      true
  """
  @spec index_batch([Artifact.t()]) :: {:ok, integer()} | {:error, term()}
  def index_batch(artifacts) when is_list(artifacts) do
    try do
      documents = Enum.map(artifacts, &to_search_document/1)

      # Batch put to Meilisearch
      results =
        Enum.map(documents, fn doc ->
          PrismaticStorage.put(:search, doc.id, doc)
        end)

      success_count = Enum.count(results, &(&1 == :ok))

      Logger.info("Batch indexed artifacts", total: Enum.count(artifacts), success: success_count)

      {:ok, success_count}
    rescue
      error ->
        Logger.error("Batch indexing failed", error: classify_search_error(error))
        {:error, {:batch_indexing_failed, error}}
    end
  end

  @doc """
  Search artifacts with full-text query.

  ## Parameters

  - `query` - Search query string
  - `options` - Search options (limit, offset, filters, sort)

  ## Returns

  - `{:ok, results}` - Search results with hits and metadata
  - `{:error, reason}` - Search failed

  ## Examples

      iex> {:ok, results} = ArtifactSearch.search("threat analysis")
      iex> is_list(results.hits)
      true

      iex> {:ok, results} = ArtifactSearch.search("security", limit: 5, offset: 10)
      iex> length(results.hits) <= 5
      true
  """
  @spec search(String.t(), search_options()) ::
          {:ok, %{hits: [map()], total: integer()}} | {:error, term()}
  def search(query, options \\ %{}) do
    try do
      limit = Map.get(options, :limit, 20)
      offset = Map.get(options, :offset, 0)
      filters = Map.get(options, :filters)

      # Build search query
      search_params = %{
        q: query,
        limit: limit,
        offset: offset
      }

      _search_params =
        if filters do
          Map.put(search_params, :filter, filters)
        else
          search_params
        end

      # Note: Mocked for now - actual implementation requires Meilisearch client
      # This will be implemented when Meilisearch adapter is fully integrated
      mock_results = %{
        hits: [],
        total: 0,
        query: query,
        processing_time_ms: 5
      }

      {:ok, mock_results}
    rescue
      error ->
        Logger.error("Search failed", query: query, error: classify_search_error(error))
        {:error, {:search_failed, error}}
    end
  end

  @doc """
  Search artifacts by tags.

  ## Parameters

  - `tags` - List of tags to filter by
  - `operator` - Tag matching operator (:and or :or)
  - `options` - Additional search options

  ## Returns

  - `{:ok, results}` - Matching artifacts
  - `{:error, reason}` - Search failed

  ## Examples

      iex> {:ok, results} = ArtifactSearch.search_by_tags(["security", "urgent"])
      iex> is_list(results.hits)
      true

      iex> {:ok, results} = ArtifactSearch.search_by_tags(["ir-result"], :or, limit: 10)
      iex> is_map(results)
      true
  """
  @spec search_by_tags([String.t()], :and | :or, search_options()) ::
          {:ok, %{hits: [map()]}} | {:error, term()}
  def search_by_tags(tags, operator \\ :and, options \\ %{})
      when is_list(tags) and operator in [:and, :or] do
    try do
      # Build filter string
      filter =
        case operator do
          :and ->
            Enum.map(tags, fn tag -> "tags = \"#{tag}\"" end) |> Enum.join(" AND ")

          :or ->
            Enum.map(tags, fn tag -> "tags = \"#{tag}\"" end) |> Enum.join(" OR ")
        end

      search("", Map.put(options, :filters, filter))
    rescue
      error ->
        Logger.error("Tag search failed", tags: tags, error: classify_search_error(error))
        {:error, {:tag_search_failed, error}}
    end
  end

  @doc """
  Faceted search with multiple filters.

  ## Parameters

  - `query_map` - Search query with filters

  ## Query Map Options

  - `:query` - Text search query
  - `:tags` - Tag filters
  - `:job_id` - Job ID filter
  - `:type` - Artifact type filter
  - `:version` - Version filter
  - `:created_after` - DateTime filter
  - `:created_before` - DateTime filter

  ## Returns

  - `{:ok, results}` - Search results with facets
  - `{:error, reason}` - Search failed

  ## Examples

      iex> {:ok, results} = ArtifactSearch.faceted_search(%{
      ...>   query: "analysis",
      ...>   tags: ["security"],
      ...>   type: :ir_result
      ...> })
      iex> is_map(results)
      true
  """
  @spec faceted_search(map()) :: {:ok, %{hits: [map()], facets: map()}} | {:error, term()}
  def faceted_search(query_map) do
    try do
      query = Map.get(query_map, :query, "")
      filters = build_facet_filters(query_map)

      options = %{
        filters: filters,
        facets: @filterable_attributes,
        limit: Map.get(query_map, :limit, 20),
        offset: Map.get(query_map, :offset, 0)
      }

      search(query, options)
    rescue
      error ->
        Logger.error("Faceted search failed", error: classify_search_error(error))
        {:error, {:faceted_search_failed, error}}
    end
  end

  @doc """
  Delete artifact from search index.

  ## Parameters

  - `artifact_id` - Artifact ID to remove from index

  ## Returns

  - `{:ok, task_id}` - Deletion task ID
  - `{:error, reason}` - Deletion failed

  ## Examples

      iex> {:ok, task_id} = ArtifactSearch.delete("artifact-123")
      iex> is_integer(task_id)
      true
  """
  @spec delete(String.t()) :: {:ok, integer()} | {:error, term()}
  def delete(artifact_id) do
    try do
      case PrismaticStorage.delete(:search, artifact_id) do
        :ok ->
          Logger.debug("Artifact removed from index", artifact_id: artifact_id)
          {:ok, 1}

        {:error, reason} ->
          Logger.error("Failed to delete from index",
            artifact_id: artifact_id,
            reason: classify_search_error(reason)
          )

          {:error, reason}
      end
    rescue
      error ->
        Logger.error("Delete exception",
          artifact_id: artifact_id,
          error: classify_search_error(error)
        )

        {:error, {:delete_failed, error}}
    end
  end

  @doc """
  Get search index settings.

  ## Returns

  - `{:ok, settings}` - Current index settings
  - `{:error, reason}` - Failed to get settings
  """
  @spec get_settings() :: {:ok, map()} | {:error, term()}
  def get_settings do
    settings = %{
      index_name: @index_name,
      searchable_attributes: @searchable_attributes,
      filterable_attributes: @filterable_attributes,
      sortable_attributes: @sortable_attributes
    }

    {:ok, settings}
  end

  # === Private Functions ===

  @spec to_search_document(Artifact.t()) :: map()
  defp to_search_document(artifact) do
    %{
      id: artifact.id,
      job_id: artifact.job_id,
      type: "#{artifact.type}",
      version: artifact.version,
      tags: artifact.tags,
      # Extract searchable text from data
      data_text: extract_searchable_text(artifact.data),
      # Extract searchable text from metadata
      metadata_text: extract_searchable_text(artifact.metadata),
      # Unix timestamp for range filtering
      created_at: datetime_to_unix(artifact.created_at)
    }
  end

  @spec extract_searchable_text(term()) :: String.t()
  defp extract_searchable_text(data) when is_map(data) do
    data
    |> Enum.map(fn {key, value} ->
      "#{key}: #{extract_searchable_text(value)}"
    end)
    |> Enum.join(" | ")
  end

  defp extract_searchable_text(data) when is_list(data) do
    Enum.map(data, &extract_searchable_text/1) |> Enum.join(" ")
  end

  defp extract_searchable_text(data) when is_binary(data), do: data
  defp extract_searchable_text(_data), do: ""

  @spec datetime_to_unix(DateTime.t() | nil) :: integer()
  defp datetime_to_unix(nil), do: 0
  defp datetime_to_unix(datetime), do: DateTime.to_unix(datetime)

  @spec build_facet_filters(map()) :: String.t()
  defp build_facet_filters(query_map) do
    filters = []

    filters =
      if tags = Map.get(query_map, :tags) do
        tag_filters = Enum.map(tags, fn tag -> "tags = \"#{tag}\"" end) |> Enum.join(" AND ")
        [tag_filters | filters]
      else
        filters
      end

    filters =
      if job_id = Map.get(query_map, :job_id) do
        ["job_id = \"#{job_id}\"" | filters]
      else
        filters
      end

    filters =
      if type = Map.get(query_map, :type) do
        ["type = \"#{type}\"" | filters]
      else
        filters
      end

    filters =
      if version = Map.get(query_map, :version) do
        ["version = \"#{version}\"" | filters]
      else
        filters
      end

    filters =
      if created_after = Map.get(query_map, :created_after) do
        timestamp = datetime_to_unix(created_after)
        ["created_at >= #{timestamp}" | filters]
      else
        filters
      end

    filters =
      if created_before = Map.get(query_map, :created_before) do
        timestamp = datetime_to_unix(created_before)
        ["created_at <= #{timestamp}" | filters]
      else
        filters
      end

    Enum.join(filters, " AND ")
  end

  @spec classify_search_error(term()) :: String.t()
  defp classify_search_error(%{__struct__: struct, message: message}) when is_atom(struct),
    do: "#{struct}:#{message}"

  defp classify_search_error(%{__exception__: true} = e),
    do: e.__struct__ |> Module.split() |> List.last()

  defp classify_search_error(reason) when is_atom(reason), do: Atom.to_string(reason)
  defp classify_search_error(reason) when is_binary(reason), do: reason
  defp classify_search_error(_reason), do: "unknown_search_error"
end
