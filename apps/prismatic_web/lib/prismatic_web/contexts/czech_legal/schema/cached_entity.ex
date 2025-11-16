defmodule PrismaticWeb.CzechLegal.Schema.CachedEntity do
  @moduledoc """
  Ecto schema for cached legal entities.
  """

  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "cached_entities" do
    field(:cache_key, :string)
    field(:entity_type, :string)
    field(:entity_data, :map)
    field(:data, :map)
    field(:access_count, :integer, default: 0)
    field(:last_accessed, :utc_datetime)
    field(:ttl, :integer)
    field(:priority, :integer, default: 0)

    timestamps()
  end

  @doc """
  Default changeset for general-purpose updates.

  Delegates to create_changeset for consistency.
  """
  @spec changeset(term(), term()) :: term()
  def changeset(entity, attrs) do
    create_changeset(entity, attrs)
  end

  @doc false
  @spec create_changeset(term(), term()) :: {:ok, term()} | {:error, term()}
  def create_changeset(entity, attrs) do
    entity
    |> cast(attrs, [:cache_key, :entity_type, :entity_data, :data, :access_count, :last_accessed, :ttl, :priority])
    |> validate_required([:cache_key, :entity_type, :entity_data])
    |> unique_constraint(:cache_key)
  end

  @doc false
  @spec update_changeset(term(), term()) :: {:ok, term()} | {:error, term()}
  def update_changeset(entity, attrs) do
    entity
    |> cast(attrs, [:entity_data, :access_count, :last_accessed, :priority])
    |> validate_required([:entity_data])
  end

  @doc false
  @spec access_changeset(term(), term()) :: term()
  def access_changeset(entity, attrs) do
    entity
    |> cast(attrs, [:access_count, :last_accessed])
    |> validate_required([:access_count, :last_accessed])
  end

  @doc false
  @spec promote_priority_changeset(term(), term()) :: term()
  def promote_priority_changeset(entity, attrs) do
    entity
    |> cast(attrs, [:priority])
    |> validate_required([:priority])
  end
end
