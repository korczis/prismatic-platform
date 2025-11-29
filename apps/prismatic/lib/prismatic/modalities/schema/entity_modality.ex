defmodule Prismatic.Modalities.Schema.EntityModality do
  @moduledoc """
  Ecto schema for entity modality state.

  Represents the current state of a modality for a specific entity (agent or society).
  Unlike EntityTrait (which is relatively stable), EntityModality values change
  frequently and represent dynamic state.

  ## State Management

  - **value** - Current modality value (structure depends on dtype)
  - **last_update** - Timestamp of last value update
  - **last_stimulus** - Timestamp of last external stimulus
  - **decay_state** - Internal decay calculation state
  - **metadata** - Additional state metadata (history, source, confidence)

  ## Decay Tracking

  The decay_state field tracks internal state needed for decay calculations:
  - `last_decay_tick` - Last time decay was applied
  - `accumulated_decay` - Total decay since last stimulus
  - `decay_velocity` - Current rate of decay (for adaptive models)

  ## Value Structure by Data Type

  ### Scalar
  ```elixir
  %{value: 0.75}
  ```

  ### Vector
  ```elixir
  %{value: [0.5, 0.3, 0.8]}
  ```

  ### Enum
  ```elixir
  %{value: "happy"}
  ```

  ### Boolean
  ```elixir
  %{value: true}
  ```

  ### Complex
  ```elixir
  %{value: %{x: 10, y: 20, heading: 45}}
  ```

  ## Fields

  - `entity_type` - Type of entity (:agent or :society)
  - `entity_id` - UUID of the entity
  - `modality_id` - UUID of the modality definition
  - `value` - Current value (structure depends on modality dtype)
  - `last_update` - Timestamp of last value update
  - `last_stimulus` - Timestamp of last external stimulus affecting this modality
  - `decay_state` - Internal decay calculation state
  - `metadata` - Additional metadata (history snapshots, confidence, source)
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @type t :: %__MODULE__{
          id: binary(),
          entity_type: entity_type(),
          entity_id: binary(),
          modality_id: binary(),
          value: map(),
          last_update: DateTime.t(),
          last_stimulus: DateTime.t() | nil,
          decay_state: map(),
          metadata: map(),
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @type entity_type :: :agent | :society

  @entity_types [:agent, :society]

  schema "entity_modalities" do
    field :entity_type, Ecto.Enum, values: @entity_types
    field :entity_id, :binary_id
    field :value, :map
    field :last_update, :utc_datetime
    field :last_stimulus, :utc_datetime
    field :decay_state, :map, default: %{}
    field :metadata, :map, default: %{}

    belongs_to :modality, Prismatic.Modalities.Schema.Modality

    timestamps(type: :utc_datetime)
  end

  @doc """
  Changeset for creating or updating entity modality state.

  ## Required Fields
  - entity_type
  - entity_id
  - modality_id
  - value

  ## Validations
  - entity_type: :agent or :society
  - value: must be a map (structure validated separately based on modality dtype)
  - Unique combination of (entity_type, entity_id, modality_id)
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(entity_modality, attrs) do
    entity_modality
    |> cast(attrs, [
      :entity_type,
      :entity_id,
      :modality_id,
      :value,
      :last_update,
      :last_stimulus,
      :decay_state,
      :metadata
    ])
    |> validate_required([:entity_type, :entity_id, :modality_id, :value])
    |> validate_inclusion(:entity_type, @entity_types)
    |> validate_value_structure()
    |> validate_decay_state_structure()
    |> set_last_update()
    |> foreign_key_constraint(:modality_id)
    |> unique_constraint([:entity_type, :entity_id, :modality_id],
      name: :entity_modalities_entity_type_entity_id_modality_id_index
    )
  end

  @doc """
  Validates value field structure is a map.

  Detailed dtype-specific validation is done by the engine at runtime
  when the modality definition is loaded.
  """
  @spec validate_value_structure(Ecto.Changeset.t()) :: Ecto.Changeset.t()
  def validate_value_structure(changeset) do
    case get_field(changeset, :value) do
      value when is_map(value) ->
        changeset

      _ ->
        add_error(changeset, :value, "must be a map")
    end
  end

  @doc """
  Validates decay_state structure.

  Expected fields:
  - last_decay_tick: DateTime (optional)
  - accumulated_decay: number (optional)
  - decay_velocity: number (optional)
  """
  @spec validate_decay_state_structure(Ecto.Changeset.t()) :: Ecto.Changeset.t()
  def validate_decay_state_structure(changeset) do
    decay_state = get_field(changeset, :decay_state) || %{}

    if is_map(decay_state) do
      changeset
    else
      put_change(changeset, :decay_state, %{})
    end
  end

  @doc """
  Sets last_update to current time if not explicitly provided.
  """
  @spec set_last_update(Ecto.Changeset.t()) :: Ecto.Changeset.t()
  def set_last_update(changeset) do
    if get_change(changeset, :last_update) do
      changeset
    else
      put_change(changeset, :last_update, DateTime.utc_now() |> DateTime.truncate(:second))
    end
  end

  @doc """
  Returns all available entity types.
  """
  @spec entity_types() :: [entity_type()]
  def entity_types, do: @entity_types
end
