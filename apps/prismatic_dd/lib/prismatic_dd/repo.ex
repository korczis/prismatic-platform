defmodule PrismaticDd.Repo do
  @moduledoc """
  DD-specific repository operations wrapping Prismatic.Repo.

  Provides upsert, diff detection, and batch operations for the
  DD fortress tables. PostgreSQL is the single source of truth.
  """

  import Ecto.Query

  alias PrismaticDd.Schemas.{EntityAttribute, EntityRecord, FetchRecord, LoadRun, RelationshipRecord}

  @doc """
  Returns the underlying Ecto repo module.
  """
  @spec repo() :: module()
  def repo do
    Application.get_env(:prismatic_dd, :repo, Prismatic.Repo)
  end

  # -------------------------------------------------------
  # Entity Operations
  # -------------------------------------------------------

  @doc """
  Upserts an entity by source_group + source_id.

  If an entity with the same source_group + source_id exists:
  - Compares content_hash to detect changes
  - Updates only if content has changed
  - Returns `{:ok, entity, :inserted | :updated | :unchanged}`
  """
  @spec upsert_entity(map()) :: {:ok, EntityRecord.t(), :inserted | :updated | :unchanged} | {:error, term()}
  def upsert_entity(attrs) do
    r = repo()
    source_group = Map.get(attrs, :source_group) || Map.get(attrs, "source_group")
    source_id = Map.get(attrs, :source_id) || Map.get(attrs, "source_id")
    content_hash = Map.get(attrs, :content_hash) || Map.get(attrs, "content_hash")

    case find_entity_by_source(source_group, source_id) do
      nil ->
        changeset = EntityRecord.changeset(%EntityRecord{}, attrs)

        case r.insert(changeset) do
          {:ok, entity} -> {:ok, entity, :inserted}
          {:error, changeset} -> {:error, changeset}
        end

      existing ->
        if existing.content_hash == content_hash do
          {:ok, existing, :unchanged}
        else
          changeset = EntityRecord.changeset(existing, attrs)

          case r.update(changeset) do
            {:ok, entity} -> {:ok, entity, :updated}
            {:error, changeset} -> {:error, changeset}
          end
        end
    end
  end

  @doc """
  Finds an entity by source_group and source_id.
  """
  @spec find_entity_by_source(String.t(), String.t() | nil) :: EntityRecord.t() | nil
  def find_entity_by_source(_source_group, nil), do: nil

  def find_entity_by_source(source_group, source_id) do
    repo()
    |> apply(:one, [
      from(e in EntityRecord,
        where: e.source_group == ^source_group and e.source_id == ^source_id
      )
    ])
  end

  @doc """
  Lists entities by source group with optional filters.
  """
  @spec entities_by_group(String.t(), keyword()) :: [EntityRecord.t()]
  def entities_by_group(source_group, opts \\ []) do
    limit = Keyword.get(opts, :limit, 100)
    offset = Keyword.get(opts, :offset, 0)
    status = Keyword.get(opts, :status)

    query =
      from(e in EntityRecord,
        where: e.source_group == ^source_group,
        order_by: [asc: e.name],
        limit: ^limit,
        offset: ^offset
      )

    query =
      if status do
        from(e in query, where: e.status == ^status)
      else
        query
      end

    repo().all(query)
  end

  @doc """
  Counts entities by source group.
  """
  @spec count_entities_by_group(String.t()) :: non_neg_integer()
  def count_entities_by_group(source_group) do
    repo().one(
      from(e in EntityRecord,
        where: e.source_group == ^source_group,
        select: count(e.id)
      )
    )
  end

  @doc """
  Returns entity counts grouped by source_group.
  """
  @spec entity_counts() :: [%{source_group: String.t(), count: non_neg_integer()}]
  def entity_counts do
    repo().all(
      from(e in EntityRecord,
        group_by: e.source_group,
        select: %{source_group: e.source_group, count: count(e.id)},
        order_by: [desc: count(e.id)]
      )
    )
  end

  @doc """
  Gets an entity by ID with preloaded relationships.
  """
  @spec get_entity(Ecto.UUID.t()) :: EntityRecord.t() | nil
  def get_entity(id) do
    repo().one(
      from(e in EntityRecord,
        where: e.id == ^id,
        preload: [:outgoing_relationships, :incoming_relationships, :entity_attributes]
      )
    )
  end

  # -------------------------------------------------------
  # Relationship Operations
  # -------------------------------------------------------

  @doc """
  Upserts a relationship by from_entity_id + to_entity_id + type.
  """
  @spec upsert_relationship(map()) :: {:ok, RelationshipRecord.t(), :inserted | :updated} | {:error, term()}
  def upsert_relationship(attrs) do
    r = repo()
    from_id = Map.get(attrs, :from_entity_id) || Map.get(attrs, "from_entity_id")
    to_id = Map.get(attrs, :to_entity_id) || Map.get(attrs, "to_entity_id")
    type = Map.get(attrs, :type) || Map.get(attrs, "type")

    existing =
      r.one(
        from(rel in RelationshipRecord,
          where:
            rel.from_entity_id == ^from_id and
              rel.to_entity_id == ^to_id and
              rel.type == ^type
        )
      )

    case existing do
      nil ->
        changeset = RelationshipRecord.changeset(%RelationshipRecord{}, attrs)

        case r.insert(changeset) do
          {:ok, rel} -> {:ok, rel, :inserted}
          {:error, changeset} -> {:error, changeset}
        end

      existing_rel ->
        changeset = RelationshipRecord.changeset(existing_rel, attrs)

        case r.update(changeset) do
          {:ok, rel} -> {:ok, rel, :updated}
          {:error, changeset} -> {:error, changeset}
        end
    end
  end

  @doc """
  Lists relationships for an entity (both directions).
  """
  @spec relationships_for_entity(Ecto.UUID.t(), keyword()) :: [RelationshipRecord.t()]
  def relationships_for_entity(entity_id, opts \\ []) do
    limit = Keyword.get(opts, :limit, 1000)

    repo().all(
      from(r in RelationshipRecord,
        where: r.from_entity_id == ^entity_id or r.to_entity_id == ^entity_id,
        preload: [:from_entity, :to_entity],
        limit: ^limit
      )
    )
  end

  # -------------------------------------------------------
  # Fetch Record Operations
  # -------------------------------------------------------

  @doc """
  Bulk inserts fetch records. Skips conflicts on (source_group, source_id, fetch_version).
  """
  @spec bulk_insert_fetch_records([map()]) :: {non_neg_integer(), nil}
  def bulk_insert_fetch_records(records) when is_list(records) do
    now = DateTime.utc_now()

    entries =
      Enum.map(records, fn record ->
        record
        |> Map.put_new(:inserted_at, now)
        |> Map.put_new(:updated_at, now)
        |> Map.put_new(:id, Ecto.UUID.generate())
      end)

    repo().insert_all(FetchRecord, entries,
      on_conflict: :nothing,
      conflict_target: {:unsafe_fragment, "(source_group, source_id, fetch_version)"}
    )
  end

  @doc """
  Lists pending fetch records for a source group.
  """
  @spec pending_fetch_records(String.t(), keyword()) :: [FetchRecord.t()]
  def pending_fetch_records(source_group, opts \\ []) do
    limit = Keyword.get(opts, :limit, 1000)

    repo().all(
      from(f in FetchRecord,
        where: f.source_group == ^source_group and f.status == "pending",
        order_by: [asc: f.fetched_at],
        limit: ^limit
      )
    )
  end

  @doc """
  Updates fetch record status.
  """
  @spec update_fetch_record_status(Ecto.UUID.t(), String.t()) :: {:ok, FetchRecord.t()} | {:error, term()}
  def update_fetch_record_status(id, status) do
    case repo().get(FetchRecord, id) do
      nil -> {:error, :not_found}
      record -> repo().update(FetchRecord.changeset(record, %{status: status}))
    end
  end

  # -------------------------------------------------------
  # Load Run Operations
  # -------------------------------------------------------

  @doc """
  Creates a new load run.
  """
  @spec create_load_run(map()) :: {:ok, LoadRun.t()} | {:error, term()}
  def create_load_run(attrs) do
    %LoadRun{}
    |> LoadRun.changeset(attrs)
    |> repo().insert()
  end

  @doc """
  Updates a load run.
  """
  @spec update_load_run(LoadRun.t(), map()) :: {:ok, LoadRun.t()} | {:error, term()}
  def update_load_run(%LoadRun{} = run, attrs) do
    run
    |> LoadRun.changeset(attrs)
    |> repo().update()
  end

  @doc """
  Gets the latest load run for a source group.
  """
  @spec latest_load_run(String.t()) :: LoadRun.t() | nil
  def latest_load_run(source_group) do
    repo().one(
      from(r in LoadRun,
        where: r.source_group == ^source_group,
        order_by: [desc: r.inserted_at],
        limit: 1
      )
    )
  end

  @doc """
  Lists load runs with optional filters.
  """
  @spec list_load_runs(keyword()) :: [LoadRun.t()]
  def list_load_runs(opts \\ []) do
    source_group = Keyword.get(opts, :source_group)
    limit = Keyword.get(opts, :limit, 50)

    query =
      from(r in LoadRun,
        order_by: [desc: r.inserted_at],
        limit: ^limit
      )

    query =
      if source_group do
        from(r in query, where: r.source_group == ^source_group)
      else
        query
      end

    repo().all(query)
  end

  # -------------------------------------------------------
  # Diff Operations
  # -------------------------------------------------------

  @doc """
  Compares fetch records against existing entities to detect changes.

  Returns a map of source_id => :new | :changed | :unchanged.
  """
  @spec diff_fetch_records(String.t()) :: %{String.t() => :new | :changed | :unchanged}
  def diff_fetch_records(source_group) do
    fetch_records = pending_fetch_records(source_group, limit: 10_000)

    existing_hashes =
      repo().all(
        from(e in EntityRecord,
          where: e.source_group == ^source_group and not is_nil(e.source_id),
          select: {e.source_id, e.content_hash}
        )
      )
      |> Map.new()

    Map.new(fetch_records, fn record ->
      case Map.get(existing_hashes, record.source_id) do
        nil -> {record.source_id, :new}
        hash when hash == record.content_hash -> {record.source_id, :unchanged}
        _different_hash -> {record.source_id, :changed}
      end
    end)
  end

  # -------------------------------------------------------
  # Entity Attribute Operations
  # -------------------------------------------------------

  @doc """
  Upserts an entity attribute by entity_id + key + source.
  """
  @spec upsert_attribute(map()) :: {:ok, EntityAttribute.t()} | {:error, term()}
  def upsert_attribute(attrs) do
    r = repo()
    entity_id = Map.get(attrs, :entity_id) || Map.get(attrs, "entity_id")
    key = Map.get(attrs, :key) || Map.get(attrs, "key")
    source = Map.get(attrs, :source) || Map.get(attrs, "source")

    existing =
      r.one(
        from(a in EntityAttribute,
          where:
            a.entity_id == ^entity_id and
              a.key == ^key and
              a.source == ^source
        )
      )

    case existing do
      nil ->
        %EntityAttribute{}
        |> EntityAttribute.changeset(attrs)
        |> r.insert()

      existing_attr ->
        existing_attr
        |> EntityAttribute.changeset(attrs)
        |> r.update()
    end
  end
end
