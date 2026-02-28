defmodule Prismatic.Social.Trait do
  @moduledoc """
  Ecto schema for personality traits stored in PostgreSQL.

  Traits are loaded from `Prismatic.Social.TraitsRegistry` and persisted to database
  for runtime editability, search indexing, and version tracking.

  ## Fields

  - `code_id` - Stable identifier from registry (e.g., "attention_span")
  - `name` - Human-readable name
  - `category` - Category (cognitive, emotional, social, etc.)
  - `description` - Detailed description
  - `specification` - JSONB map with range, scale, impact_score, etc.
  - `interactions` - Array of related trait code_ids
  - `use_cases` - Array of use case strings
  - `metadata` - Extensible JSONB metadata
  - `version` - Monotonic version counter (increments on changes)
  - `changed_by` - User/system who made last change
  - `change_reason` - Why the change was made
  - `search_vector` - PostgreSQL tsvector for full-text search (GENERATED column)

  ## Example

      iex> trait = %Trait{
      ...>   code_id: "attention_span",
      ...>   name: "Attention Span",
      ...>   category: "cognitive",
      ...>   description: "Ability to maintain focus",
      ...>   specification: %{range: "short|medium|long", scale: 1..10},
      ...>   use_cases: ["ADHD detection", "Learning optimization"]
      ...> }

  """
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "traits" do
    field :code_id, :string
    field :version, :integer, default: 1
    field :name, :string
    field :category, :string
    field :description, :string
    field :specification, :map, default: %{}
    field :interactions, {:array, :string}, default: []
    field :use_cases, {:array, :string}, default: []
    field :metadata, :map, default: %{}
    field :changed_by, :string
    field :change_reason, :string
    # search_vector is GENERATED, readonly
    field :search_vector, :string, virtual: true

    timestamps(type: :utc_datetime)
  end

  @doc """
  Changeset for creating a new trait from registry data.

  ## Required fields
  - code_id
  - name
  - category
  - description

  ## Example

      iex> attrs = %{
      ...>   code_id: "empathy",
      ...>   name: "Empathy",
      ...>   category: "emotional",
      ...>   description: "Ability to understand others' emotions"
      ...> }
      iex> changeset = Trait.create_changeset(%Trait{}, attrs)
      iex> changeset.valid?
      true

  """
  @spec create_changeset(term(), term()) :: {:ok, term()} | {:error, term()}
  def create_changeset(trait, attrs) do
    trait
    |> cast(attrs, [
      :code_id,
      :name,
      :category,
      :description,
      :specification,
      :interactions,
      :use_cases,
      :metadata,
      :version,
      :changed_by,
      :change_reason
    ])
    |> validate_required([:code_id, :name, :category, :description])
    |> validate_length(:code_id, min: 1, max: 255)
    |> validate_length(:name, min: 1, max: 255)
    |> validate_length(:category, min: 1, max: 100)
    |> validate_length(:description, min: 1, max: 10_000)
    |> validate_number(:version, greater_than_or_equal_to: 1)
    |> unique_constraint([:code_id, :version], name: :traits_code_id_version_unique)
    |> unique_constraint(:code_id, name: :traits_code_id_index)
  end

  @doc """
  Changeset for updating an existing trait (increments version).

  This is used for runtime edits via the admin UI. The version is automatically
  incremented to maintain audit trail.

  ## Example

      iex> trait = %Trait{code_id: "empathy", version: 1, name: "Empathy"}
      iex> attrs = %{description: "Updated description", changed_by: "admin@example.com"}
      iex> changeset = Trait.update_changeset(trait, attrs)
      iex> changeset.changes.version
      2

  """
  @spec update_changeset(term(), term()) :: {:ok, term()} | {:error, term()}
  def update_changeset(trait, attrs) do
    trait
    |> cast(attrs, [
      :name,
      :category,
      :description,
      :specification,
      :interactions,
      :use_cases,
      :metadata,
      :changed_by,
      :change_reason
    ])
    |> validate_length(:name, min: 1, max: 255)
    |> validate_length(:category, min: 1, max: 100)
    |> validate_length(:description, min: 1, max: 10_000)
    |> validate_required([:changed_by])
    |> put_change(:version, (trait.version || 1) + 1)
  end

  @doc """
  Changeset for upserting a trait from registry (idempotent loader).

  Uses `code_id` as stable identifier. If trait with same `code_id` exists,
  checks for content differences. Only increments version if content changed.

  ## Example

      iex> attrs = %{code_id: "empathy", name: "Empathy", category: "emotional", ...}
      iex> changeset = Trait.upsert_changeset(%Trait{}, attrs, existing_trait)

  """
  @spec upsert_changeset(term(), term(), term()) :: term()
  def upsert_changeset(trait, attrs, existing_trait \\ nil) do
    changeset = create_changeset(trait, attrs)

    if existing_trait && content_changed?(existing_trait, attrs) do
      changeset
      |> put_change(:version, existing_trait.version + 1)
      |> put_change(:changed_by, Map.get(attrs, :changed_by) || "registry")
    else
      changeset
      |> put_change(:changed_by, Map.get(attrs, :changed_by) || "registry")
    end
  end

  # Private helper to detect content changes (excludes version, timestamps)
  defp content_changed?(existing, attrs) do
    fields_to_compare = [
      :name,
      :category,
      :description,
      :specification,
      :interactions,
      :use_cases
    ]

    Enum.any?(fields_to_compare, fn field ->
      Map.get(attrs, field) != Map.get(existing, field)
    end)
  end
end
