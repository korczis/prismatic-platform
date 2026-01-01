defmodule PrismaticPrisc.Schema.Event do
  @moduledoc """
  Ecto schema for persistent audit events.

  All events are hash-chained for tamper-proof integrity.
  Supports deterministic replay from any point in time.

  ## Event Types

  - `:initialized` - System startup
  - `:state_transition` - State changes
  - `:heartbeat_received` - Proof-of-life signals
  - `:guardian_pause` - Guardian pause requests
  - `:guardian_vote` - Guardian voting actions
  - `:guardian_action` - Executed guardian actions
  - `:decision_input` - Life/death determination inputs
  - `:grand_finale_triggered` - Execution initiation
  - `:grand_finale_phase` - Grand Finale phase execution
  - `:pause_expired` - Pause timeout
  - `:notification_sent` - Notification delivery

  """

  use Ecto.Schema
  import Ecto.Changeset

  @type t :: %__MODULE__{}

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @event_types [
    :initialized,
    :state_transition,
    :heartbeat_received,
    :guardian_pause,
    :guardian_vote,
    :guardian_action,
    :decision_input,
    :grand_finale_triggered,
    :grand_finale_phase,
    :pause_expired,
    :notification_sent
  ]

  schema "prisc_events" do
    field(:type, Ecto.Enum, values: @event_types)
    field(:data, :map, default: %{})
    field(:timestamp, :utc_datetime_usec)

    # Hash chain for integrity
    field(:hash, :string)
    field(:previous_hash, :string)
    field(:sequence, :integer)

    # Actor tracking
    field(:actor_type, Ecto.Enum, values: [:system, :author, :guardian])
    field(:actor_id, :string)

    timestamps(type: :utc_datetime_usec)
  end

  @required_fields [:type, :timestamp]
  @optional_fields [
    :data,
    :hash,
    :previous_hash,
    :sequence,
    :actor_type,
    :actor_id
  ]

  @doc """
  Creates a changeset for a new event.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(event, attrs) do
    event
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:type, @event_types)
  end

  @doc """
  Creates a new event with hash chain.
  """
  @spec new_event(atom(), map(), String.t() | nil, non_neg_integer()) :: Ecto.Changeset.t()
  def new_event(type, data, previous_hash, sequence) do
    now = DateTime.utc_now()
    hash = compute_hash(type, data, previous_hash, now)

    changeset(%__MODULE__{}, %{
      type: type,
      data: data,
      timestamp: now,
      hash: hash,
      previous_hash: previous_hash,
      sequence: sequence
    })
  end

  @doc """
  Creates a state transition event.
  """
  @spec state_transition(atom(), atom(), map(), String.t(), non_neg_integer()) ::
          Ecto.Changeset.t()
  def state_transition(from_state, to_state, metadata, previous_hash, sequence) do
    data = %{
      from: from_state,
      to: to_state,
      metadata: metadata
    }

    new_event(:state_transition, data, previous_hash, sequence)
    |> put_change(:actor_type, :system)
  end

  @doc """
  Creates a heartbeat event.
  """
  @spec heartbeat_event(atom(), float(), map(), String.t(), non_neg_integer()) ::
          Ecto.Changeset.t()
  def heartbeat_event(heartbeat_type, weight, metadata, previous_hash, sequence) do
    data = %{
      heartbeat_type: heartbeat_type,
      weight: weight,
      metadata: metadata
    }

    new_event(:heartbeat_received, data, previous_hash, sequence)
    |> put_change(:actor_type, :author)
  end

  @doc """
  Creates a guardian action event.
  """
  @spec guardian_event(atom(), atom(), atom(), map(), String.t(), non_neg_integer()) ::
          Ecto.Changeset.t()
  def guardian_event(event_type, guardian, action, metadata, previous_hash, sequence) do
    data = %{
      guardian: guardian,
      action: action,
      metadata: metadata
    }

    new_event(event_type, data, previous_hash, sequence)
    |> put_change(:actor_type, :guardian)
    |> put_change(:actor_id, Atom.to_string(guardian))
  end

  @doc """
  Verifies hash integrity of an event.
  """
  @spec verify_hash(t()) :: boolean()
  def verify_hash(event) do
    computed = compute_hash(event.type, event.data, event.previous_hash, event.timestamp)
    computed == event.hash
  end

  @doc """
  Verifies hash chain integrity between two events.
  """
  @spec verify_chain(t(), t()) :: boolean()
  def verify_chain(event, previous_event) do
    event.previous_hash == previous_event.hash and
      event.sequence == previous_event.sequence + 1
  end

  # Private functions

  defp compute_hash(type, data, previous_hash, timestamp) do
    payload = "#{type}:#{Jason.encode!(data)}:#{previous_hash}:#{DateTime.to_iso8601(timestamp)}"
    :crypto.hash(:sha256, payload) |> Base.encode16(case: :lower)
  end
end
