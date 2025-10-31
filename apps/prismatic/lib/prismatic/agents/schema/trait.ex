defmodule Prismatic.Agents.Schema.Trait do
  @moduledoc """
  Ecto schema for behavioral traits.

  Traits represent static behavioral characteristics that define how entities
  (agents, societies) behave and interact. Unlike modalities, traits are
  relatively stable and represent inherent capabilities or tendencies.

  ## Trait Categories

  - **Cognitive** - Analytical, creative, logical, intuitive thinking patterns
  - **Social** - Collaborative, leadership, empathetic, assertive interaction styles
  - **Operational** - Persistent, efficient, adaptable, reliable execution patterns
  - **Risk** - Conservative, aggressive, cautious, bold decision-making styles

  ## Fields

  - `slug` - Unique identifier (e.g., "analytical_thinking")
  - `name` - Display name (e.g., "Analytical Thinking")
  - `category` - Trait category (:cognitive, :social, :operational, :risk)
  - `description` - Detailed description of the trait
  - `default_value` - Default strength value (0.0-1.0)
  - `constraints` - Value constraints (min, max, step)
  - `metadata` - Additional metadata (tags, related traits, etc.)
  - `version` - Trait definition version
  - `active` - Whether trait is active (soft delete)
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @type t :: %__MODULE__{
          id: binary(),
          slug: String.t(),
          name: String.t(),
          category: category(),
          description: String.t() | nil,
          default_value: float(),
          constraints: map(),
          metadata: map(),
          version: String.t(),
          active: boolean(),
          entity_traits:
            [Prismatic.Agents.Schema.EntityTrait.t()] | Ecto.Association.NotLoaded.t(),
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @type category :: :cognitive | :social | :operational | :risk | :meta
  @type constraints :: %{
          min: float(),
          max: float(),
          step: float() | nil,
          default: float()
        }

  @categories [:cognitive, :social, :operational, :risk, :meta]

  schema "traits" do
    field :slug, :string
    field :name, :string
    field :category, Ecto.Enum, values: @categories
    field :description, :string
    field :default_value, :float, default: 0.5
    field :constraints, :map
    field :metadata, :map, default: %{}
    field :version, :string, default: "1.0.0"
    field :active, :boolean, default: true

    has_many :entity_traits, Prismatic.Agents.Schema.EntityTrait, foreign_key: :trait_id

    timestamps(type: :utc_datetime)
  end

  @doc """
  Changeset for creating or updating traits.

  ## Required Fields
  - slug
  - name
  - category

  ## Validations
  - slug: unique, lowercase, underscore-separated
  - name: non-empty string
  - category: one of #{inspect(@categories)}
  - default_value: 0.0 <= value <= 1.0
  - constraints.min: <= constraints.max
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(trait, attrs) do
    trait
    |> cast(attrs, [
      :slug,
      :name,
      :category,
      :description,
      :default_value,
      :constraints,
      :metadata,
      :version,
      :active
    ])
    |> validate_required([:slug, :name, :category])
    |> validate_format(:slug, ~r/^[a-z][a-z0-9_]*$/,
      message: "must be lowercase with underscores"
    )
    |> validate_length(:name, min: 1, max: 100)
    |> validate_length(:description, max: 1000)
    |> validate_inclusion(:category, @categories)
    |> validate_number(:default_value, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_constraints()
    |> unique_constraint(:slug)
  end

  @doc """
  Validates trait constraints map structure.
  """
  @spec validate_constraints(Ecto.Changeset.t()) :: Ecto.Changeset.t()
  def validate_constraints(changeset) do
    case get_field(changeset, :constraints) do
      nil ->
        # Set default constraints
        put_change(changeset, :constraints, %{
          min: 0.0,
          max: 1.0,
          step: 0.05,
          default: 0.5
        })

      constraints when is_map(constraints) ->
        min = Map.get(constraints, "min") || Map.get(constraints, :min) || 0.0
        max = Map.get(constraints, "max") || Map.get(constraints, :max) || 1.0

        if min > max do
          add_error(changeset, :constraints, "min must be <= max")
        else
          changeset
        end

      _ ->
        add_error(changeset, :constraints, "must be a map")
    end
  end

  @doc """
  Returns all available trait categories.
  """
  @spec categories() :: [category()]
  def categories, do: @categories
end
