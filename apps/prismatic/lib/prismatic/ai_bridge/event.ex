defmodule Prismatic.AIBridge.Event do
  @moduledoc """
  An append-only mission lifecycle event.

  Every significant state transition or action emits an event. Events carry
  correlation and causation identifiers so lineage can be reconstructed. Events
  are immutable; the store only ever appends.
  """

  alias Prismatic.AIBridge.ID

  @schema_version "1.0.0"

  @type t :: %__MODULE__{
          event_id: ID.t(),
          mission_id: ID.t() | nil,
          event_type: atom(),
          actor: String.t() | nil,
          sequence: non_neg_integer(),
          correlation_id: ID.t() | nil,
          causation_id: ID.t() | nil,
          payload: map(),
          schema_version: String.t()
        }

  @enforce_keys [:event_id, :event_type]
  defstruct event_id: nil,
            mission_id: nil,
            event_type: nil,
            actor: nil,
            sequence: 0,
            correlation_id: nil,
            causation_id: nil,
            payload: %{},
            schema_version: @schema_version

  @doc """
  Build an event of `event_type`.

  ## Examples

      iex> e = Prismatic.AIBridge.Event.new(:mission_created, payload: %{title: "x"})
      iex> e.event_type
      :mission_created
  """
  @spec new(atom(), keyword() | map()) :: t()
  def new(event_type, attrs \\ []) when is_atom(event_type) do
    attrs = Map.new(attrs)

    %__MODULE__{
      event_id: Map.get(attrs, :event_id, ID.generate()),
      mission_id: Map.get(attrs, :mission_id),
      event_type: event_type,
      actor: Map.get(attrs, :actor),
      sequence: Map.get(attrs, :sequence, 0),
      correlation_id: Map.get(attrs, :correlation_id),
      causation_id: Map.get(attrs, :causation_id),
      payload: Map.get(attrs, :payload, %{}),
      schema_version: @schema_version
    }
  end
end
