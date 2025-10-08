defmodule PrismaticWeb.CzechLegal.Schema.CachedEntity do
  @moduledoc """
  Database schema for L3 (cold) cache storage.

  Stores 150,000 Czech Legal OSINT entity records with:
  - Full entity data (JSONB for flexibility)
  - Cache priority management
  - Access frequency tracking
  - Full-text search optimization
  """

  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "czech_legal_cached_entities" do
    # Format: "czech_legal:type:id"
    field(:cache_key, :string)
    # IČO, name, or identifier
    field(:entity_id, :string)
    # company, person, property
    field(:entity_type, :string)

    # Source data (JSONB for 150 sources)
    field(:data, :map)

    # Consolidated profile
    field(:consolidated_profile, :map)

    # Cache management
    # hot, warm, cold
    field(:priority, :string)
    field(:access_count, :integer, default: 0)
    field(:last_accessed, :utc_datetime)

    # Data quality
    # 0.0 - 100.0
    field(:data_completeness, :float)
    # How many of 150 sources responded
    field(:source_count, :integer)
    # Cross-validation score
    field(:verification_score, :float)

    # Search optimization
    # PostgreSQL tsvector
    field(:search_vector, :string, virtual: true)

    # Metadata
    # Link to full investigation
    field(:investigation_id, :binary_id)
    field(:expires_at, :utc_datetime)

    timestamps()
  end

  @doc false
  def changeset(cached_entity, attrs) do
    cached_entity
    |> cast(attrs, [
      :cache_key,
      :entity_id,
      :entity_type,
      :data,
      :consolidated_profile,
      :priority,
      :access_count,
      :last_accessed,
      :data_completeness,
      :source_count,
      :verification_score,
      :investigation_id,
      :expires_at
    ])
    |> validate_required([:cache_key, :data])
    |> validate_inclusion(:entity_type, ["company", "person", "property", "unknown"])
    |> validate_inclusion(:priority, ["hot", "warm", "cold"])
    |> validate_number(:data_completeness, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 100.0)
    |> validate_number(:source_count, greater_than_or_equal_to: 0, less_than_or_equal_to: 150)
    |> unique_constraint(:cache_key)
    |> maybe_calculate_search_vector()
  end

  defp maybe_calculate_search_vector(changeset) do
    case get_change(changeset, :data) do
      nil ->
        changeset

      data ->
        # Extract searchable fields from data
        searchable_text =
          [
            get_in(data, [:ares_data, :company_name]),
            get_in(data, [:ares_data, :ico]),
            get_in(data, [:commercial_register, :name]),
            get_in(data, [:person, :first_name]),
            get_in(data, [:person, :last_name])
          ]
          |> Enum.filter(&(&1 != nil))
          |> Enum.join(" ")

        put_change(changeset, :search_vector, searchable_text)
    end
  end
end
