defmodule Prismatic.Agents.Schema.EntityTrait do
  @moduledoc """
  Ecto schema for entity-trait attachments.

  Represents the relationship between an entity (agent or society) and a trait,
  including the strength of the trait for that specific entity and confidence
  in the trait assessment.

  ## Fields

  - `entity_type` - Type of entity (:agent or :society)
  - `entity_id` - UUID of the entity
  - `trait_id` - UUID of the trait
  - `strength` - Trait strength (0.0-1.0)
  - `confidence` - Confidence in trait assessment (0.0-1.0)
  - `params` - Additional parameters (e.g., learning rate, decay)
  - `source` - Source of trait assignment (user, system, inference)
  - `metadata` - Additional metadata (observations, evidence, etc.)
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @type entity_type :: :agent | :society
  @type t :: %__MODULE__{
          id: binary(),
          entity_type: entity_type(),
          entity_id: binary(),
          trait_id: binary(),
          strength: float(),
          confidence: float(),
          params: map(),
          source: String.t() | nil,
          metadata: map(),
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @entity_types [:agent, :society]

  schema "entity_traits" do
    field :entity_type, Ecto.Enum, values: @entity_types
    field :entity_id, :binary_id
    field :strength, :float
    field :confidence, :float, default: 1.0
    field :params, :map, default: %{}
    field :source, :string
    field :metadata, :map, default: %{}

    belongs_to :trait, Prismatic.Agents.Schema.Trait

    timestamps(type: :utc_datetime)
  end

  @doc """
  Changeset for creating or updating entity-trait attachments.

  ## Required Fields
  - entity_type
  - entity_id
  - trait_id
  - strength

  ## Validations
  - entity_type: :agent or :society
  - strength: 0.0 <= value <= 1.0
  - confidence: 0.0 <= value <= 1.0
  - Unique combination of (entity_type, entity_id, trait_id)
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(entity_trait, attrs) do
    entity_trait
    |> cast(attrs, [
      :entity_type,
      :entity_id,
      :trait_id,
      :strength,
      :confidence,
      :params,
      :source,
      :metadata
    ])
    |> validate_required([:entity_type, :entity_id, :trait_id, :strength])
    |> validate_inclusion(:entity_type, @entity_types)
    |> validate_number(:strength, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_number(:confidence, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> foreign_key_constraint(:trait_id)
    |> unique_constraint([:entity_type, :entity_id, :trait_id],
      name: :entity_traits_entity_type_entity_id_trait_id_index
    )
  end

  @doc """
  Returns all available entity types.
  """
  @spec entity_types() :: [entity_type()]
  def entity_types, do: @entity_types
end
