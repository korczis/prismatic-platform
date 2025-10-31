defmodule Prismatic.Modalities.Schema.ModalityEvent do
  @moduledoc """
  Ecto schema for modality change events (audit log).

  Records all changes to entity modality values for:
  - Audit trail and compliance
  - Temporal analysis and pattern detection
  - Replay and debugging
  - Causal inference (what caused state changes)

  ## Event Types

  - **update** - Value updated by external stimulus
  - **decay** - Value changed by automatic decay
  - **resonance** - Value changed by resonance from another modality
  - **reset** - Value reset to default
  - **spike** - Sudden significant change detected
  - **threshold** - Value crossed a significant threshold

  ## Causality Tracking

  Events track causality through:
  - `cause` - What caused the change (stimulus, decay, resonance, reset)
  - `actor` - Who/what triggered the change (user_id, system, agent_id)
  - `trigger_event_id` - Link to another event that triggered this one
  - `correlation_id` - Group related events together

  ## Fields

  - `entity_type` - Type of entity (:agent or :society)
  - `entity_id` - UUID of the entity
  - `modality_id` - UUID of the modality
  - `event_type` - Type of event (:update, :decay, :resonance, etc.)
  - `old_value` - Value before change
  - `new_value` - Value after change
  - `delta` - Calculated change (for scalar/vector types)
  - `cause` - Description of what caused the change
  - `actor` - Who/what triggered the change
  - `trigger_event_id` - ID of triggering event (for causality chains)
  - `correlation_id` - ID linking related events
  - `metadata` - Additional event metadata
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
          event_type: event_type(),
          old_value: map() | nil,
          new_value: map(),
          delta: map() | nil,
          cause: String.t() | nil,
          actor: String.t() | nil,
          trigger_event_id: binary() | nil,
          correlation_id: String.t() | nil,
          metadata: map(),
          inserted_at: DateTime.t()
        }

  @type entity_type :: :agent | :society
  @type event_type :: :update | :decay | :resonance | :reset | :spike | :threshold

  @entity_types [:agent, :society]
  @event_types [:update, :decay, :resonance, :reset, :spike, :threshold]

  schema "modality_events" do
    field :entity_type, Ecto.Enum, values: @entity_types
    field :entity_id, :binary_id
    field :modality_id, :binary_id
    field :event_type, Ecto.Enum, values: @event_types
    field :old_value, :map
    field :new_value, :map
    field :delta, :map
    field :cause, :string
    field :actor, :string
    field :trigger_event_id, :binary_id
    field :correlation_id, :string
    field :metadata, :map, default: %{}

    # No updated_at - events are immutable once created
    timestamps(type: :utc_datetime, updated_at: false)
  end

  @doc """
  Changeset for creating modality events.

  Events are immutable once created (no updates allowed).

  ## Required Fields
  - entity_type
  - entity_id
  - modality_id
  - event_type
  - new_value

  ## Validations
  - entity_type: :agent or :society
  - event_type: one of #{inspect(@event_types)}
  - new_value: must be a map
  - delta: auto-calculated for scalar/vector types
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(event, attrs) do
    event
    |> cast(attrs, [
      :entity_type,
      :entity_id,
      :modality_id,
      :event_type,
      :old_value,
      :new_value,
      :delta,
      :cause,
      :actor,
      :trigger_event_id,
      :correlation_id,
      :metadata
    ])
    |> validate_required([:entity_type, :entity_id, :modality_id, :event_type, :new_value])
    |> validate_inclusion(:entity_type, @entity_types)
    |> validate_inclusion(:event_type, @event_types)
    |> validate_value_maps()
    |> calculate_delta()
  end

  @doc """
  Validates old_value and new_value are maps.
  """
  @spec validate_value_maps(Ecto.Changeset.t()) :: Ecto.Changeset.t()
  def validate_value_maps(changeset) do
    changeset =
      case get_field(changeset, :new_value) do
        value when is_map(value) -> changeset
        _ -> add_error(changeset, :new_value, "must be a map")
      end

    case get_field(changeset, :old_value) do
      nil -> changeset
      value when is_map(value) -> changeset
      _ -> add_error(changeset, :old_value, "must be a map")
    end
  end

  @doc """
  Calculates delta between old_value and new_value.

  For scalar values: delta = new - old
  For vector values: delta = [new[i] - old[i] for each dimension]
  For enum/boolean/complex: delta = %{changed: true/false}
  """
  @spec calculate_delta(Ecto.Changeset.t()) :: Ecto.Changeset.t()
  def calculate_delta(changeset) do
    old_value = get_field(changeset, :old_value)
    new_value = get_field(changeset, :new_value)

    delta =
      cond do
        is_nil(old_value) ->
          %{type: :initial, value: nil}

        is_scalar_value?(old_value) and is_scalar_value?(new_value) ->
          old_scalar = Map.get(old_value, "value") || Map.get(old_value, :value) || 0
          new_scalar = Map.get(new_value, "value") || Map.get(new_value, :value) || 0
          %{type: :scalar, delta: new_scalar - old_scalar}

        is_vector_value?(old_value) and is_vector_value?(new_value) ->
          old_vec = Map.get(old_value, "value") || Map.get(old_value, :value) || []
          new_vec = Map.get(new_value, "value") || Map.get(new_value, :value) || []

          if length(old_vec) == length(new_vec) do
            delta_vec =
              Enum.zip(new_vec, old_vec)
              |> Enum.map(fn {new_v, old_v} -> new_v - old_v end)

            %{type: :vector, delta: delta_vec}
          else
            %{type: :vector, delta: nil, error: "dimension mismatch"}
          end

        true ->
          old_val = Map.get(old_value, "value") || Map.get(old_value, :value)
          new_val = Map.get(new_value, "value") || Map.get(new_value, :value)
          %{type: :discrete, changed: old_val != new_val}
      end

    put_change(changeset, :delta, delta)
  end

  defp is_scalar_value?(value) when is_map(value) do
    val = Map.get(value, "value") || Map.get(value, :value)
    is_number(val)
  end

  defp is_scalar_value?(_), do: false

  defp is_vector_value?(value) when is_map(value) do
    val = Map.get(value, "value") || Map.get(value, :value)
    is_list(val) and Enum.all?(val, &is_number/1)
  end

  defp is_vector_value?(_), do: false

  @doc """
  Returns all available entity types.
  """
  @spec entity_types() :: [entity_type()]
  def entity_types, do: @entity_types

  @doc """
  Returns all available event types.
  """
  @spec event_types() :: [event_type()]
  def event_types, do: @event_types
end
