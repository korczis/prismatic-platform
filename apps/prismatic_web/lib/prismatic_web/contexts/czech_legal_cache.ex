defmodule PrismaticWeb.Contexts.CzechLegalCache do
  @moduledoc """
  Context module for Czech Legal cached entities management.

  Provides high-level operations for:
  - Cache CRUD operations
  - Full-text search across cached entities
  - Cache priority management and eviction
  - Quality-based filtering
  - Access tracking and statistics
  """

  import Ecto.Query

  alias PrismaticWeb.CzechLegal.Schema.CachedEntity
  alias PrismaticWeb.Repo

  ## CREATE

  @doc """
  Creates a new cached entity.

  ## Examples

      iex> create_cached_entity(%{cache_key: "company:12345678", data: %{}})
      {:ok, %CachedEntity{}}

      iex> create_cached_entity(%{cache_key: "", data: %{}})
      {:error, %Ecto.Changeset{}}

  """
  @spec create_cached_entity(term()) :: {:ok, term()} | {:error, term()}
  def create_cached_entity(attrs) do
    %CachedEntity{}
    |> CachedEntity.create_changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Creates a cached entity or updates if it already exists (upsert).

  Returns `{:ok, entity}` on success or `{:error, changeset}` on failure.
  """
  @spec upsert_cached_entity(term()) :: term()
  def upsert_cached_entity(attrs) do
    changeset = CachedEntity.create_changeset(%CachedEntity{}, attrs)

    Repo.insert(changeset,
      on_conflict: {:replace_all_except, [:id, :inserted_at]},
      conflict_target: :cache_key
    )
  end

  ## READ

  @doc """
  Gets a cached entity by ID.

  Returns `nil` if not found.

  ## Examples

      iex> get_cached_entity(id)
      %CachedEntity{}

      iex> get_cached_entity(invalid_id)
      nil

  """
  @spec get_cached_entity(term()) :: {:ok, term()} | {:error, term()}
  def get_cached_entity(id) do
    Repo.get(CachedEntity, id)
  end

  @doc """
  Gets a cached entity by cache_key.

  Automatically tracks access (increments access_count, updates last_accessed).

  Returns `nil` if not found.
  """
  @spec get_by_cache_key(term(), term()) :: {:ok, term()} | {:error, term()}
  def get_by_cache_key(cache_key, track_access \\ true) do
    entity = Repo.get_by(CachedEntity, cache_key: cache_key)

    if entity && track_access do
      {:ok, updated} = track_access(entity)
      updated
    else
      entity
    end
  end

  @doc """
  Gets a cached entity by entity_id and entity_type.

  Automatically tracks access.
  """
  @spec get_by_entity(term(), term(), term()) :: {:ok, term()} | {:error, term()}
  def get_by_entity(entity_id, entity_type, track_access \\ true) do
    entity =
      CachedEntity
      |> where([e], e.entity_id == ^entity_id and e.entity_type == ^entity_type)
      |> Repo.one()

    if entity && track_access do
      {:ok, updated} = track_access(entity)
      updated
    else
      entity
    end
  end

  @doc """
  Lists all cached entities with optional filtering and pagination.

  ## Options

  - `:limit` - Maximum number of results (default: 100)
  - `:offset` - Number of results to skip (default: 0)
  - `:priority` - Filter by priority level
  - `:entity_type` - Filter by entity type
  - `:min_quality` - Minimum data_completeness score (0.0-1.0)
  - `:order_by` - Order by field (default: :inserted_at)
  - `:order` - Order direction :asc or :desc (default: :desc)

  ## Examples

      iex> list_cached_entities(priority: "hot", limit: 10)
      [%CachedEntity{}, ...]

  """
  @spec list_cached_entities(term()) :: list()
  def list_cached_entities(opts \\ []) do
    CachedEntity
    |> apply_list_filters(opts)
    |> apply_list_ordering(opts)
    |> apply_list_pagination(opts)
    |> Repo.all()
  end

  @doc """
  Counts cached entities with optional filtering.

  Accepts same filter options as `list_cached_entities/1`.
  """
  @spec count_cached_entities(term()) :: non_neg_integer()
  def count_cached_entities(opts \\ []) do
    CachedEntity
    |> apply_list_filters(opts)
    |> Repo.aggregate(:count)
  end

  ## UPDATE

  @doc """
  Updates a cached entity.

  ## Examples

      iex> update_cached_entity(entity, %{priority: "hot"})
      {:ok, %CachedEntity{}}

      iex> update_cached_entity(entity, %{priority: "invalid"})
      {:error, %Ecto.Changeset{}}

  """
  @spec update_cached_entity(term(), term()) :: {:ok, term()} | {:error, term()}
  def update_cached_entity(%CachedEntity{} = entity, attrs) do
    entity
    |> CachedEntity.update_changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Tracks access to a cached entity (increments access_count, updates last_accessed).

  May automatically promote priority based on access patterns.
  """
  @spec track_access(term()) :: term()
  def track_access(%CachedEntity{} = entity) do
    entity
    |> CachedEntity.access_changeset(%{
      access_count: (entity.access_count || 0) + 1,
      last_accessed: DateTime.truncate(DateTime.utc_now(), :second)
    })
    |> Repo.update()
  end

  @doc """
  Promotes cache priority for an entity.
  """
  @spec promote_priority(term(), term()) :: term()
  def promote_priority(%CachedEntity{} = entity, new_priority) do
    entity
    |> CachedEntity.promote_priority_changeset(new_priority)
    |> Repo.update()
  end

  @doc """
  Refreshes cached entity data (updates data and quality metrics).
  """
  @spec refresh_cache(term(), term(), term()) :: term()
  def refresh_cache(%CachedEntity{} = entity, new_data, opts \\ []) do
    attrs =
      %{
        data: new_data,
        data_completeness: Keyword.get(opts, :data_completeness),
        source_count: Keyword.get(opts, :source_count),
        verification_score: Keyword.get(opts, :verification_score),
        expires_at: Keyword.get(opts, :expires_at)
      }
      |> Enum.reject(fn {_k, v} -> is_nil(v) end)
      |> Map.new()

    update_cached_entity(entity, attrs)
  end

  ## DELETE

  @doc """
  Deletes a cached entity.

  ## Examples

      iex> delete_cached_entity(entity)
      {:ok, %CachedEntity{}}

      iex> delete_cached_entity(entity)
      {:error, %Ecto.Changeset{}}

  """
  @spec delete_cached_entity(term()) :: :ok | {:error, term()}
  def delete_cached_entity(%CachedEntity{} = entity) do
    Repo.delete(entity)
  end

  @doc """
  Deletes cached entities by cache_key pattern.

  Uses PostgreSQL LIKE pattern matching.

  ## Examples

      iex> delete_by_pattern("company:%")
      {5, nil}

  """
  @spec delete_by_pattern(term()) :: :ok | {:error, term()}
  def delete_by_pattern(cache_key_pattern) do
    Repo.delete_all(from(e in CachedEntity, where: like(e.cache_key, ^cache_key_pattern)))
  end

  ## SEARCH

  @doc """
  Performs full-text search across cached entities.

  Uses PostgreSQL's tsvector and tsquery for efficient full-text search.

  ## Examples

      iex> search("Test Company")
      [%CachedEntity{}, ...]

      iex> search("John Doe", limit: 5)
      [%CachedEntity{}, ...]

  """
  @spec search(term(), term()) :: term()
  def search(query_text, opts \\ []) do
    limit = Keyword.get(opts, :limit, 100)
    offset = Keyword.get(opts, :offset, 0)

    # Convert query to tsquery format
    tsquery = query_text |> String.split() |> Enum.join(" & ")

    Repo.all(
      from(e in CachedEntity,
        where: fragment("search_vector @@ to_tsquery('simple', ?)", ^tsquery),
        limit: ^limit,
        offset: ^offset,
        order_by: [desc: :last_accessed]
      )
    )
  end

  @doc """
  Searches entities by JSONB data field values.

  ## Examples

      iex> search_by_data_field("ares_data.ico", "12345678")
      [%CachedEntity{}, ...]

  """
  @spec search_by_data_field(term(), term(), term()) :: term()
  def search_by_data_field(json_path, value, opts \\ []) do
    limit = Keyword.get(opts, :limit, 100)

    # Parse JSON path (e.g., "ares_data.ico" -> ["ares_data", "ico"])
    path_parts = String.split(json_path, ".")

    # Build dynamic JSONB query
    query = build_jsonb_query(path_parts, value)

    Repo.all(from(e in CachedEntity, where: ^query, limit: ^limit))
  end

  ## CACHE MANAGEMENT

  @doc """
  Evicts expired cache entries.

  Returns `{count, nil}` where count is the number of deleted entries.
  """
  @spec evict_expired() :: term()
  def evict_expired do
    now = DateTime.truncate(DateTime.utc_now(), :second)

    Repo.delete_all(from(e in CachedEntity, where: not is_nil(e.expires_at) and e.expires_at < ^now))
  end

  @doc """
  Evicts cold cache entries that haven't been accessed recently.

  ## Options

  - `:days` - Number of days of inactivity (default: 30)
  - `:priority` - Only evict entries with this priority (default: "cold")
  - `:limit` - Maximum number of entries to evict (default: 1000)

  """
  @spec evict_stale(term()) :: term()
  def evict_stale(opts \\ []) do
    days = Keyword.get(opts, :days, 30)
    priority = Keyword.get(opts, :priority, "cold")
    limit = Keyword.get(opts, :limit, 1000)

    cutoff_date = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-days * 24 * 60 * 60, :second)

    # First, select IDs to delete (with limit)
    ids_to_delete =
      Repo.all(
        from(e in CachedEntity,
          where: e.priority == ^priority,
          where: is_nil(e.last_accessed) or e.last_accessed < ^cutoff_date,
          select: e.id,
          limit: ^limit
        )
      )

    # Then delete those specific records
    Repo.delete_all(from(e in CachedEntity, where: e.id in ^ids_to_delete))
  end

  @doc """
  Promotes frequently accessed cold/warm entries to higher priority.

  Returns number of promoted entries.
  """
  @spec auto_promote_hot_entries() :: term()
  def auto_promote_hot_entries do
    # Promote cold to warm (>= 10 accesses)
    warm_count =
      from(e in CachedEntity,
        where: e.priority == "cold" and e.access_count >= 10
      )
      |> Repo.update_all(set: [priority: "warm"])
      |> elem(0)

    # Promote warm to hot (>= 100 accesses)
    hot_count =
      from(e in CachedEntity,
        where: e.priority == "warm" and e.access_count >= 100
      )
      |> Repo.update_all(set: [priority: "hot"])
      |> elem(0)

    warm_count + hot_count
  end

  ## STATISTICS

  @doc """
  Gets cache statistics.

  Returns a map with:
  - `total_entries`
  - `hot_entries`
  - `warm_entries`
  - `cold_entries`
  - `avg_access_count`
  - `avg_data_completeness`
  - `total_sources`

  """
  @spec get_statistics() :: {:ok, term()} | {:error, term()}
  def get_statistics do
    stats =
      Repo.one(
        from(e in CachedEntity,
          select: %{
            total: count(e.id),
            hot: fragment("COUNT(CASE WHEN ? = 'hot' THEN 1 END)", e.priority),
            warm: fragment("COUNT(CASE WHEN ? = 'warm' THEN 1 END)", e.priority),
            cold: fragment("COUNT(CASE WHEN ? = 'cold' THEN 1 END)", e.priority),
            avg_access_count: avg(e.access_count),
            avg_completeness: avg(e.data_completeness),
            total_sources: sum(e.source_count)
          }
        )
      )

    %{
      total_entries: stats.total || 0,
      hot_entries: stats.hot || 0,
      warm_entries: stats.warm || 0,
      cold_entries: stats.cold || 0,
      avg_access_count: (stats.avg_access_count && Decimal.to_float(stats.avg_access_count)) || 0.0,
      avg_data_completeness: (stats.avg_completeness && Decimal.to_float(stats.avg_completeness)) || 0.0,
      total_sources: stats.total_sources || 0
    }
  end

  @doc """
  Gets top accessed entities.

  Returns list of most frequently accessed cached entities.
  """
  @spec get_top_accessed(term()) :: {:ok, term()} | {:error, term()}
  def get_top_accessed(limit \\ 10) do
    Repo.all(from(e in CachedEntity, order_by: [desc: :access_count], limit: ^limit))
  end

  @doc """
  Gets recently accessed entities.
  """
  @spec get_recently_accessed(term()) :: {:ok, term()} | {:error, term()}
  def get_recently_accessed(limit \\ 10) do
    Repo.all(
      from(e in CachedEntity, where: not is_nil(e.last_accessed), order_by: [desc: :last_accessed], limit: ^limit)
    )
  end

  # Private helper functions

  defp apply_list_filters(query, opts) do
    query
    |> filter_by_priority(Map.get(opts, :priority))
    |> filter_by_entity_type(Map.get(opts, :entity_type))
    |> filter_by_min_quality(Map.get(opts, :min_quality))
    |> filter_by_investigation(Map.get(opts, :investigation_id))
  end

  defp filter_by_priority(query, nil), do: query
  defp filter_by_priority(query, priority), do: where(query, [e], e.priority == ^priority)

  defp filter_by_entity_type(query, nil), do: query
  defp filter_by_entity_type(query, type), do: where(query, [e], e.entity_type == ^type)

  defp filter_by_min_quality(query, nil), do: query

  defp filter_by_min_quality(query, min_quality) do
    where(query, [e], e.data_completeness >= ^min_quality)
  end

  defp filter_by_investigation(query, nil), do: query
  defp filter_by_investigation(query, inv_id), do: where(query, [e], e.investigation_id == ^inv_id)

  defp apply_list_ordering(query, opts) do
    order_by = Keyword.get(opts, :order_by, :inserted_at)
    order = Keyword.get(opts, :order, :desc)

    order_by(query, [e], [{^order, field(e, ^order_by)}])
  end

  defp apply_list_pagination(query, opts) do
    limit = Keyword.get(opts, :limit, 100)
    offset = Keyword.get(opts, :offset, 0)

    query
    |> limit(^limit)
    |> offset(^offset)
  end

  defp build_jsonb_query(path_parts, value) do
    # Simplified JSONB query building
    # In production, this would be more robust
    case path_parts do
      [field] ->
        dynamic([e], fragment("data->>? = ?", ^field, ^value))

      [field, subfield] ->
        dynamic([e], fragment("data->?->>? = ?", ^field, ^subfield, ^value))

      [field, subfield, subsubfield] ->
        dynamic([e], fragment("data->?->?->>? = ?", ^field, ^subfield, ^subsubfield, ^value))

      _ ->
        dynamic([e], fragment("1=0"))
    end
  end
end
