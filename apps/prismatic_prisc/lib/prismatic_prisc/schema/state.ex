defmodule PrismaticPrisc.Schema.State do
  @moduledoc """
  Ecto schema for PriSC state persistence.

  Stores the current state machine state with full metadata
  for recovery and audit purposes.

  ## Fields

  - `state` - Current state (:alive, :pending, :finalizing, :executed)
  - `entered_at` - When this state was entered
  - `last_heartbeat_at` - Most recent heartbeat timestamp
  - `death_probability` - Current calculated probability
  - `paused` - Whether state transitions are paused
  - `pause_guardian` - Guardian who requested pause
  - `pause_reason` - Reason for pause
  - `pause_expires_at` - When pause expires
  - `metadata` - Additional state metadata (JSON)
  - `hash_chain` - Current hash for integrity verification

  """

  use Ecto.Schema
  import Ecto.Changeset

  @type t :: %__MODULE__{}

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "prisc_states" do
    field(:state, Ecto.Enum, values: [:alive, :pending, :finalizing, :executed], default: :alive)
    field(:entered_at, :utc_datetime_usec)
    field(:last_heartbeat_at, :utc_datetime_usec)
    field(:death_probability, :float, default: 0.0)

    # Pause info
    field(:paused, :boolean, default: false)
    field(:pause_guardian, Ecto.Enum, values: [:linh, :klob, :zadr])
    field(:pause_reason, :string)
    field(:pause_expires_at, :utc_datetime_usec)

    # Integrity
    field(:metadata, :map, default: %{})
    field(:hash_chain, :string)

    # Tracking
    field(:is_current, :boolean, default: true)

    timestamps(type: :utc_datetime_usec)
  end

  @required_fields [:state, :entered_at]
  @optional_fields [
    :last_heartbeat_at,
    :death_probability,
    :paused,
    :pause_guardian,
    :pause_reason,
    :pause_expires_at,
    :metadata,
    :hash_chain,
    :is_current
  ]

  @doc """
  Creates a changeset for a new state record.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(state, attrs) do
    state
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:state, [:alive, :pending, :finalizing, :executed])
    |> validate_number(:death_probability,
      greater_than_or_equal_to: 0.0,
      less_than_or_equal_to: 1.0
    )
    |> validate_pause_consistency()
  end

  @doc """
  Creates a changeset for state transition.
  """
  @spec transition_changeset(t(), atom(), map()) :: Ecto.Changeset.t()
  def transition_changeset(state, new_state, attrs \\ %{}) do
    now = DateTime.utc_now()

    attrs =
      attrs
      |> Map.put(:state, new_state)
      |> Map.put(:entered_at, now)

    changeset(state, attrs)
  end

  @doc """
  Creates a changeset for pause.
  """
  @spec pause_changeset(t(), atom(), String.t(), DateTime.t()) :: Ecto.Changeset.t()
  def pause_changeset(state, guardian, reason, expires_at) do
    changeset(state, %{
      paused: true,
      pause_guardian: guardian,
      pause_reason: reason,
      pause_expires_at: expires_at
    })
  end

  @doc """
  Creates a changeset to clear pause.
  """
  @spec unpause_changeset(t()) :: Ecto.Changeset.t()
  def unpause_changeset(state) do
    changeset(state, %{
      paused: false,
      pause_guardian: nil,
      pause_reason: nil,
      pause_expires_at: nil
    })
  end

  @doc """
  Creates a changeset for heartbeat update.
  """
  @spec heartbeat_changeset(t(), DateTime.t()) :: Ecto.Changeset.t()
  def heartbeat_changeset(state, heartbeat_at) do
    changeset(state, %{
      last_heartbeat_at: heartbeat_at,
      state: :alive
    })
  end

  # Private validation

  defp validate_pause_consistency(changeset) do
    paused = get_field(changeset, :paused)
    guardian = get_field(changeset, :pause_guardian)

    if paused && is_nil(guardian) do
      add_error(changeset, :pause_guardian, "must be set when paused")
    else
      changeset
    end
  end
end
