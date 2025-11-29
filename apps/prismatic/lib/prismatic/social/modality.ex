defmodule Prismatic.Social.Modality do
  @moduledoc """
  Ecto schema for operational modalities stored in PostgreSQL.

  Modalities are loaded from `Prismatic.Social.ModalitiesRegistry` and persisted to database
  for runtime editability, search indexing, and version tracking.

  ## Fields

  - `code_id` - Stable identifier from registry (e.g., "deconstruct")
  - `name` - Human-readable name
  - `dimension` - Primary dimension (epistemic, communicative, relational, etc.)
  - `sub_dimension` - Optional sub-categorization
  - `description` - Detailed description
  - `use_cases` - Array of use case strings
  - `related_modalities` - Array of related modality code_ids
  - `metadata` - Extensible JSONB metadata
  - `version` - Monotonic version counter (increments on changes)
  - `changed_by` - User/system who made last change
  - `change_reason` - Why the change was made
  - `search_vector` - PostgreSQL tsvector for full-text search (GENERATED column)

  ## Example

      iex> modality = %Modality{
      ...>   code_id: "deconstruct",
      ...>   name: "Deconstruct",
      ...>   dimension: "epistemic",
      ...>   sub_dimension: "analytical",
      ...>   description: "Breaking down complex ideas into components",
      ...>   use_cases: ["Critical analysis", "Problem decomposition"]
      ...> }

  """
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "modalities" do
    field :code_id, :string
    field :version, :integer, default: 1
    field :name, :string
    field :dimension, :string
    field :sub_dimension, :string
    field :description, :string
    field :use_cases, {:array, :string}, default: []
    field :related_modalities, {:array, :string}, default: []
    field :metadata, :map, default: %{}
    field :changed_by, :string
    field :change_reason, :string
    # search_vector is GENERATED, readonly
    field :search_vector, :string, virtual: true

    timestamps(type: :utc_datetime)
  end

  @doc """
  Changeset for creating a new modality from registry data.

  ## Required fields
  - code_id
  - name
  - dimension
  - description

  ## Example

      iex> attrs = %{
      ...>   code_id: "reframe",
      ...>   name: "Reframe",
      ...>   dimension: "communicative",
      ...>   description: "Presenting information from alternative perspective"
      ...> }
      iex> changeset = Modality.create_changeset(%Modality{}, attrs)
      iex> changeset.valid?
      true

  """
  @spec create_changeset(term(), term()) :: {:ok, term()} | {:error, term()}
  def create_changeset(modality, attrs) do
    modality
    |> cast(attrs, [
      :code_id,
      :name,
      :dimension,
      :sub_dimension,
      :description,
      :use_cases,
      :related_modalities,
      :metadata,
      :version,
      :changed_by,
      :change_reason
    ])
    |> validate_required([:code_id, :name, :dimension, :description])
    |> validate_length(:code_id, min: 1, max: 255)
    |> validate_length(:name, min: 1, max: 255)
    |> validate_length(:dimension, min: 1, max: 100)
    |> validate_length(:description, min: 1, max: 10_000)
    |> validate_number(:version, greater_than_or_equal_to: 1)
    |> unique_constraint([:code_id, :version], name: :modalities_code_id_version_unique)
    |> unique_constraint(:code_id, name: :modalities_code_id_index)
  end

  @doc """
  Changeset for updating an existing modality (increments version).

  This is used for runtime edits via the admin UI. The version is automatically
  incremented to maintain audit trail.

  ## Example

      iex> modality = %Modality{code_id: "reframe", version: 1, name: "Reframe"}
      iex> attrs = %{description: "Updated description", changed_by: "admin@example.com"}
      iex> changeset = Modality.update_changeset(modality, attrs)
      iex> changeset.changes.version
      2

  """
  @spec update_changeset(term(), term()) :: {:ok, term()} | {:error, term()}
  def update_changeset(modality, attrs) do
    modality
    |> cast(attrs, [
      :name,
      :dimension,
      :sub_dimension,
      :description,
      :use_cases,
      :related_modalities,
      :metadata,
      :changed_by,
      :change_reason
    ])
    |> validate_length(:name, min: 1, max: 255)
    |> validate_length(:dimension, min: 1, max: 100)
    |> validate_length(:description, min: 1, max: 10_000)
    |> validate_required([:changed_by])
    |> put_change(:version, (modality.version || 1) + 1)
  end

  @doc """
  Changeset for upserting a modality from registry (idempotent loader).

  Uses `code_id` as stable identifier. If modality with same `code_id` exists,
  checks for content differences. Only increments version if content changed.

  ## Example

      iex> attrs = %{code_id: "reframe", name: "Reframe", dimension: "communicative", ...}
      iex> changeset = Modality.upsert_changeset(%Modality{}, attrs, existing_modality)

  """
  @spec upsert_changeset(term(), term(), term()) :: term()
  def upsert_changeset(modality, attrs, existing_modality \\ nil) do
    changeset = create_changeset(modality, attrs)

    if existing_modality && content_changed?(existing_modality, attrs) do
      changeset
      |> put_change(:version, existing_modality.version + 1)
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
      :dimension,
      :sub_dimension,
      :description,
      :use_cases,
      :related_modalities
    ]

    Enum.any?(fields_to_compare, fn field ->
      Map.get(attrs, field) != Map.get(existing, field)
    end)
  end
end
