defmodule PrismaticAudit.Version do
  @moduledoc """
  Version schema for storing audit trail entries.

  ## Absorption Origin

  Absorbed from paper_trail Version schema. Each version captures:
  - The event type (insert/update/delete)
  - The model type and ID being tracked
  - The changes made (item_changes)
  - Who made the change (originator)
  - Additional metadata

  ## Schema

      versions table:
        - id: uuid primary key
        - event: string (insert/update/delete/restore)
        - item_type: string (schema module name)
        - item_id: uuid (record primary key)
        - item_changes: jsonb (changed attributes)
        - originator_id: uuid (foreign key to user)
        - origin: string (source of change)
        - meta: jsonb (additional metadata)
        - inserted_at: utc_datetime

  """

  use Ecto.Schema
  import Ecto.Query
  import Ecto.Changeset

  @type t :: %__MODULE__{}

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "audit_versions" do
    field :event, :string
    field :item_type, :string
    field :item_id, :binary_id
    field :item_changes, :map, default: %{}
    field :originator_id, :binary_id
    field :origin, :string
    field :meta, :map, default: %{}

    timestamps(type: :utc_datetime, updated_at: false)
  end

  @required_fields ~w(event item_type item_id)a
  @optional_fields ~w(item_changes originator_id origin meta)a

  @doc """
  Create a changeset for a new version.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  @doc """
  Executes changeset.

iex> PrismaticAudit.Version.changeset(arg_1, %{})
    result

iex> PrismaticAudit.Version.changeset(arg_2, %{})
    result

iex> PrismaticAudit.Version.changeset(arg_3, %{})
    result
  """
  def changeset(version, attrs) do
    version
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:event, ~w(insert update delete restore))
  end

  @doc """
  Build a version struct from a model changeset.
  """
  @spec build(Ecto.Changeset.t(), String.t(), keyword()) :: map()
  @doc """
  Executes build.

iex> PrismaticAudit.Version.build(changeset, arg_1, arg_1)
    result

iex> PrismaticAudit.Version.build(changeset, arg_2, arg_2)
    result

iex> PrismaticAudit.Version.build(changeset, arg_3, arg_3)
    result
  """
  def build(changeset, event, opts \\ []) do
    model = changeset.data
    schema = model.__struct__

    %{
      event: event,
      item_type: to_string(schema),
      item_id: get_item_id(model),
      item_changes: get_changes(changeset, event),
      originator_id: get_originator_id(opts),
      origin: Keyword.get(opts, :origin),
      meta: Keyword.get(opts, :meta, %{})
    }
  end

  @doc """
  Build a version struct for a delete operation.
  """
  @spec build_delete(Ecto.Schema.t(), keyword()) :: map()
  @doc """
  Builds delete given model.

iex> PrismaticAudit.Version.build_delete(arg_1, arg_1)
    %{...}

iex> PrismaticAudit.Version.build_delete(arg_2, arg_2)
    %{...}

iex> PrismaticAudit.Version.build_delete(arg_3, arg_3)
    %{...}
  """
  def build_delete(model, opts \\ []) do
    schema = model.__struct__

    %{
      event: "delete",
      item_type: to_string(schema),
      item_id: get_item_id(model),
      item_changes: serialize_model(model),
      originator_id: get_originator_id(opts),
      origin: Keyword.get(opts, :origin),
      meta: Keyword.get(opts, :meta, %{})
    }
  end

  # ============================================================================
  # Query Functions
  # ============================================================================

  @doc """
  Get all versions for a model instance.
  """
  @spec get_versions(Ecto.Schema.t()) :: [t()]
  @doc """
  Gets versions given model.

iex> PrismaticAudit.Version.get_versions(arg_1)
    {:ok, result}

iex> PrismaticAudit.Version.get_versions(arg_2)
    {:ok, result}

iex> PrismaticAudit.Version.get_versions(arg_3)
    {:ok, result}
  """
  def get_versions(model) do
    repo = get_repo()
    schema = model.__struct__
    item_id = get_item_id(model)

    from(v in __MODULE__,
      where: v.item_type == ^to_string(schema) and v.item_id == ^item_id,
      order_by: [desc: v.inserted_at]
    )
    |> repo.all()
  end

  @doc """
  Get a specific version by ID.
  """
  @spec get_version(String.t() | integer()) :: t() | nil
  def get_version(id) do
    get_repo().get(__MODULE__, id)
  end

  @doc """
  Get the first version of a model.
  """
  @spec first_version(Ecto.Schema.t()) :: t() | nil
  @doc """
  Executes first version.

iex> PrismaticAudit.Version.first_version(arg_1)
    result

iex> PrismaticAudit.Version.first_version(arg_2)
    result

iex> PrismaticAudit.Version.first_version(arg_3)
    result
  """
  def first_version(model) do
    repo = get_repo()
    schema = model.__struct__
    item_id = get_item_id(model)

    from(v in __MODULE__,
      where: v.item_type == ^to_string(schema) and v.item_id == ^item_id,
      where: v.event == "insert",
      order_by: [asc: v.inserted_at],
      limit: 1
    )
    |> repo.one()
  end

  @doc """
  Get the most recent version of a model.
  """
  @spec current_version(Ecto.Schema.t()) :: t() | nil
  @doc """
  Executes current version.

iex> PrismaticAudit.Version.current_version(arg_1)
    result

iex> PrismaticAudit.Version.current_version(arg_2)
    result

iex> PrismaticAudit.Version.current_version(arg_3)
    result
  """
  def current_version(model) do
    repo = get_repo()
    schema = model.__struct__
    item_id = get_item_id(model)

    from(v in __MODULE__,
      where: v.item_type == ^to_string(schema) and v.item_id == ^item_id,
      order_by: [desc: v.inserted_at],
      limit: 1
    )
    |> repo.one()
  end

  @doc """
  Get the version at a specific point in time.
  """
  @spec version_at(Ecto.Schema.t(), DateTime.t()) :: t() | nil
  @doc """
  Executes version at.

iex> PrismaticAudit.Version.version_at(arg_1, ~D[2024-01-01])
    result

iex> PrismaticAudit.Version.version_at(arg_2, ~D[2024-01-02])
    result

iex> PrismaticAudit.Version.version_at(arg_3, ~D[2024-01-03])
    result
  """
  def version_at(model, datetime) do
    repo = get_repo()
    schema = model.__struct__
    item_id = get_item_id(model)

    from(v in __MODULE__,
      where: v.item_type == ^to_string(schema) and v.item_id == ^item_id,
      where: v.inserted_at <= ^datetime,
      order_by: [desc: v.inserted_at],
      limit: 1
    )
    |> repo.one()
  end

  @doc """
  Query versions with filters.
  """
  @spec query_versions(module(), keyword()) :: [t()]
  @doc """
  Executes query versions.

iex> PrismaticAudit.Version.query_versions(arg_1, arg_1)
    result

iex> PrismaticAudit.Version.query_versions(arg_2, arg_2)
    result

iex> PrismaticAudit.Version.query_versions(arg_3, arg_3)
    result
  """
  def query_versions(schema, opts \\ []) do
    repo = get_repo()

    query = from(v in __MODULE__, where: v.item_type == ^to_string(schema))

    query =
      Enum.reduce(opts, query, fn
        {:event, event}, q -> where(q, [v], v.event == ^to_string(event))
        {:originator_id, id}, q -> where(q, [v], v.originator_id == ^id)
        {:origin, origin}, q -> where(q, [v], v.origin == ^origin)
        {:since, dt}, q -> where(q, [v], v.inserted_at >= ^dt)
        {:until, dt}, q -> where(q, [v], v.inserted_at <= ^dt)
        {:limit, n}, q -> limit(q, ^n)
        _, q -> q
      end)

    query
    |> order_by([v], desc: v.inserted_at)
    |> repo.all()
  end

  @doc """
  Get audit trail for a specific originator.
  """
  @spec audit_trail(map(), keyword()) :: [t()]
  @doc """
  Executes audit trail.

iex> PrismaticAudit.Version.audit_trail(arg_1, arg_1)
    result

iex> PrismaticAudit.Version.audit_trail(arg_2, arg_2)
    result

iex> PrismaticAudit.Version.audit_trail(arg_3, arg_3)
    result
  """
  def audit_trail(originator, opts \\ []) do
    repo = get_repo()
    originator_id = get_originator_id(originator: originator)
    limit = Keyword.get(opts, :limit, 100)

    from(v in __MODULE__,
      where: v.originator_id == ^originator_id,
      order_by: [desc: v.inserted_at],
      limit: ^limit
    )
    |> repo.all()
  end

  # ============================================================================
  # Diff Functions
  # ============================================================================

  @doc """
  Calculate diff between two versions.
  """
  @spec diff(t(), t()) :: map()
  @doc """
  Executes diff.

iex> PrismaticAudit.Version.diff(match_1, match_1)
    result

iex> PrismaticAudit.Version.diff(match_2, match_2)
    result

iex> PrismaticAudit.Version.diff(match_3, match_3)
    result
  """
  def diff(%__MODULE__{} = v1, %__MODULE__{} = v2) do
    changes1 = v1.item_changes || %{}
    changes2 = v2.item_changes || %{}

    all_keys = MapSet.union(
      MapSet.new(Map.keys(changes1)),
      MapSet.new(Map.keys(changes2))
    )

    Enum.reduce(all_keys, %{}, fn key, acc ->
      val1 = Map.get(changes1, key)
      val2 = Map.get(changes2, key)

      if val1 != val2 do
        Map.put(acc, key, {val1, val2})
      else
        acc
      end
    end)
  end

  @doc """
  Convert version to a plain map for export.
  """
  @spec to_map(t()) :: map()
  @doc """
  Converts to map.

iex> PrismaticAudit.Version.to_map(match_1)
    converted_value

iex> PrismaticAudit.Version.to_map(match_2)
    converted_value

iex> PrismaticAudit.Version.to_map(match_3)
    converted_value
  """
  def to_map(%__MODULE__{} = version) do
    %{
      id: version.id,
      event: version.event,
      item_type: version.item_type,
      item_id: version.item_id,
      item_changes: version.item_changes,
      originator_id: version.originator_id,
      origin: version.origin,
      meta: version.meta,
      inserted_at: version.inserted_at
    }
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp get_repo do
    Application.get_env(:prismatic_audit, :repo, Prismatic.Repo)
  end

  defp get_item_id(model) do
    case Map.get(model, :id) do
      nil -> nil
      id when is_binary(id) -> id
      id -> to_string(id)
    end
  end

  defp get_originator_id(opts) do
    case Keyword.get(opts, :originator) do
      nil -> nil
      %{id: id} when is_binary(id) -> id
      %{id: id} -> to_string(id)
      id when is_binary(id) -> id
      _ -> nil
    end
  end

  defp get_changes(changeset, "insert") do
    # For inserts, capture all non-nil fields
    changeset.changes
    |> Enum.reject(fn {_, v} -> is_nil(v) end)
    |> Enum.into(%{})
    |> stringify_keys()
  end

  defp get_changes(changeset, _event) do
    # For updates, capture only changed fields
    changeset.changes
    |> stringify_keys()
  end

  defp serialize_model(model) do
    # Serialize model fields for delete event
    model
    |> Map.from_struct()
    |> Map.drop([:__meta__, :__struct__])
    |> Enum.reject(fn
      {_, %Ecto.Association.NotLoaded{}} -> true
      {_, nil} -> true
      _ -> false
    end)
    |> Enum.into(%{})
    |> stringify_keys()
  end

  defp stringify_keys(map) do
    map
    |> Enum.map(fn {k, v} -> {to_string(k), v} end)
    |> Enum.into(%{})
  end
end
