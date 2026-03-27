defmodule PrismaticDd.Persistence.WriteThrough do
  @moduledoc """
  Write-through persistence for DD entities, cases, and relationships.

  When enabled via `config :prismatic_dd, persist_to_postgres: true`,
  all save operations in Entity.Store, Case.Store, and Graph.Store
  will also write to PostgreSQL for durable persistence.

  This module provides:
  - Upsert operations for entities, relationships, and cases
  - Group-filtered queries for bulk seeding dashboard
  - Statistics for monitoring
  """

  require Logger

  alias PrismaticDd.Entity
  alias PrismaticDd.Graph.Relationship
  alias PrismaticDd.Schemas.{EntityRecord, RelationshipRecord, CaseRecord}

  @doc """
  Returns whether PostgreSQL persistence is enabled.
  """
  @spec enabled?() :: boolean()
  def enabled? do
    Application.get_env(:prismatic_dd, :persist_to_postgres, false)
  end

  @doc """
  Returns the Ecto repo module.
  """
  @spec repo() :: module()
  def repo do
    Application.get_env(:prismatic_dd, :repo, Prismatic.Repo)
  end

  @doc """
  Checks if the repo is available (started) during application startup.
  """
  @spec repo_available?() :: boolean()
  def repo_available? do
    try do
      # Try to check if the repo is in the registry
      case Ecto.Repo.Registry.lookup(repo()) do
        {_adapter_meta, _repo_meta, _started_at} -> true
        _ -> false
      end
    rescue
      e in [ArgumentError, RuntimeError, ErlangError] ->
        require Logger
        Logger.debug("DD WriteThrough repo check failed: #{inspect(e.__struct__)}")
        false
    end
  end

  @doc """
  Upserts an entity to PostgreSQL. No-op if persistence is disabled.
  """
  @spec upsert_entity(Entity.t(), String.t() | nil) :: {:ok, EntityRecord.t()} | {:error, term()} | :disabled
  def upsert_entity(%{__struct__: Entity} = entity, group \\ nil) do
    if enabled?() do
      do_upsert_entity(entity, group)
    else
      :disabled
    end
  end

  @doc """
  Upserts a relationship to PostgreSQL. No-op if persistence is disabled.
  """
  @spec upsert_relationship(Relationship.t()) :: {:ok, RelationshipRecord.t()} | {:error, term()} | :disabled
  def upsert_relationship(%{__struct__: Relationship} = rel) do
    if enabled?() do
      do_upsert_relationship(rel)
    else
      :disabled
    end
  end

  @doc """
  Upserts a case to PostgreSQL. No-op if persistence is disabled.
  """
  @spec upsert_case(PrismaticDd.Case.t()) :: {:ok, CaseRecord.t()} | {:error, term()} | :disabled
  def upsert_case(%{__struct__: PrismaticDd.Case} = case_data) do
    if enabled?() do
      do_upsert_case(case_data)
    else
      :disabled
    end
  end

  @doc """
  Deletes an entity from PostgreSQL by ID.
  """
  @spec delete_entity(String.t()) :: {:ok, EntityRecord.t()} | {:error, term()} | :disabled
  def delete_entity(id) when is_binary(id) do
    if enabled?() do
      case repo().get(EntityRecord, id) do
        nil -> {:error, :not_found}
        record -> repo().delete(record)
      end
    else
      :disabled
    end
  end

  @doc """
  Deletes a relationship from PostgreSQL by ID.
  """
  @spec delete_relationship(String.t()) :: {:ok, RelationshipRecord.t()} | {:error, term()} | :disabled
  def delete_relationship(id) when is_binary(id) do
    if enabled?() do
      case repo().get(RelationshipRecord, id) do
        nil -> {:error, :not_found}
        record -> repo().delete(record)
      end
    else
      :disabled
    end
  end

  @doc """
  Lists entities by group from PostgreSQL.
  """
  @spec list_entities_by_group(String.t(), keyword()) :: [EntityRecord.t()]
  def list_entities_by_group(group, opts \\ []) do
    import Ecto.Query

    limit = Keyword.get(opts, :limit, 100)
    offset = Keyword.get(opts, :offset, 0)

    EntityRecord
    |> where([e], e.group == ^group)
    |> order_by([e], [desc: e.inserted_at])
    |> limit(^limit)
    |> offset(^offset)
    |> repo().all()
  end

  @doc """
  Returns entity count per group.
  """
  @spec group_entity_counts() :: %{String.t() => non_neg_integer()}
  def group_entity_counts do
    import Ecto.Query

    EntityRecord
    |> where([e], not is_nil(e.group))
    |> group_by([e], e.group)
    |> select([e], {e.group, count(e.id)})
    |> repo().all()
    |> Map.new()
  end

  @doc """
  Returns total entity count.
  """
  @spec total_entity_count() :: non_neg_integer()
  def total_entity_count do
    import Ecto.Query

    EntityRecord
    |> select([e], count(e.id))
    |> repo().one() || 0
  end

  @doc """
  Returns total relationship count.
  """
  @spec total_relationship_count() :: non_neg_integer()
  def total_relationship_count do
    import Ecto.Query

    RelationshipRecord
    |> select([r], count(r.id))
    |> repo().one() || 0
  end

  @doc """
  Returns entity count by type.
  """
  @spec entity_type_counts() :: %{String.t() => non_neg_integer()}
  def entity_type_counts do
    import Ecto.Query

    EntityRecord
    |> group_by([e], e.type)
    |> select([e], {e.type, count(e.id)})
    |> repo().all()
    |> Map.new()
  end

  @doc """
  Loads all entities from PostgreSQL and returns as Entity structs.
  Used for populating ETS on startup when PostgreSQL is the source of truth.
  """
  @spec load_all_entities() :: [Entity.t()]
  def load_all_entities do
    # Check if repo is available during startup
    case repo_available?() do
      true ->
        import Ecto.Query

        EntityRecord
        |> order_by([e], [asc: e.inserted_at])
        |> repo().all()
        |> Enum.map(&EntityRecord.to_entity/1)

      false ->
        # Repo not started yet - raise error so EntityStore can retry
        raise RuntimeError, "Prismatic.Repo not available yet during startup"
    end
  end

  @doc """
  Loads all relationships from PostgreSQL.
  """
  @spec load_all_relationships() :: [Relationship.t()]
  def load_all_relationships do
    # Check if repo is available during startup
    case repo_available?() do
      true ->
        import Ecto.Query

        RelationshipRecord
        |> order_by([r], [asc: r.inserted_at])
        |> repo().all()
        |> Enum.map(&RelationshipRecord.to_relationship/1)

      false ->
        # Repo not started yet - raise error so GraphStore can retry
        raise RuntimeError, "Prismatic.Repo not available yet during startup"
    end
  end

  @doc """
  Loads all cases from PostgreSQL.
  """
  @spec load_all_cases() :: [PrismaticDd.Case.t()]
  def load_all_cases do
    # Check if repo is available during startup
    case repo_available?() do
      true ->
        import Ecto.Query

        CaseRecord
        |> order_by([c], [asc: c.inserted_at])
        |> repo().all()
        |> Enum.map(&case_record_to_case/1)

      false ->
        # Repo not started yet - raise error so CaseStore can retry
        raise RuntimeError, "Prismatic.Repo not available yet during startup"
    end
  end

  # Private implementation

  defp do_upsert_entity(entity, group) do
    changeset = EntityRecord.from_entity(entity, group)

    case repo().insert(changeset,
           on_conflict: {:replace_all_except, [:id, :inserted_at]},
           conflict_target: :id
         ) do
      {:ok, record} ->
        {:ok, record}

      {:error, changeset} ->
        Logger.warning("[WriteThrough] Failed to upsert entity #{entity.id}: #{inspect(changeset.errors)}")
        {:error, changeset.errors}
    end
  end

  defp do_upsert_relationship(rel) do
    changeset = RelationshipRecord.from_relationship(rel)

    case repo().insert(changeset,
           on_conflict: {:replace_all_except, [:id, :inserted_at]},
           conflict_target: :id
         ) do
      {:ok, record} ->
        {:ok, record}

      {:error, changeset} ->
        Logger.warning("[WriteThrough] Failed to upsert relationship #{rel.id}: #{inspect(changeset.errors)}")
        {:error, changeset.errors}
    end
  end

  defp do_upsert_case(case_data) do
    attrs = %{
      id: case_data.id,
      name: case_data.name,
      description: case_data.description,
      status: to_string(case_data.status),
      risk_level: to_string(case_data.risk_level),
      entity_ids: case_data.entity_ids || [],
      tags: case_data.tags || [],
      notes: case_data.notes,
      metadata: case_data.metadata || %{}
    }

    changeset = CaseRecord.changeset(struct(CaseRecord), attrs)

    case repo().insert(changeset,
           on_conflict: {:replace_all_except, [:id, :inserted_at]},
           conflict_target: :id
         ) do
      {:ok, record} ->
        {:ok, record}

      {:error, changeset} ->
        Logger.warning("[WriteThrough] Failed to upsert case #{case_data.id}: #{inspect(changeset.errors)}")
        {:error, changeset.errors}
    end
  end

  defp case_record_to_case(record) do
    struct!(PrismaticDd.Case,
      id: record.id,
      name: record.name,
      description: record.description,
      status: safe_to_atom(record.status, [:draft, :active, :review, :closed, :archived], :draft),
      risk_level: safe_to_atom(record.risk_level, [:unknown, :low, :medium, :high, :critical], :unknown),
      entity_ids: record.entity_ids || [],
      tags: record.tags || [],
      notes: record.notes,
      metadata: record.metadata || %{},
      created_at: record.inserted_at,
      updated_at: record.updated_at
    )
  end

  defp safe_to_atom(nil, _valid, default), do: default
  defp safe_to_atom(val, _valid, _default) when is_atom(val), do: val

  defp safe_to_atom(str, valid_atoms, default) when is_binary(str) do
    atom = String.to_existing_atom(str)
    if atom in valid_atoms, do: atom, else: default
  rescue
    ArgumentError -> default
  end
end
