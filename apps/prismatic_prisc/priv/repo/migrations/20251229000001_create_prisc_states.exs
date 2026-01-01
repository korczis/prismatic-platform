defmodule PrismaticPrisc.Repo.Migrations.CreatePriscStates do
  @moduledoc """
  Creates the prisc_states table for state machine persistence.

  Stores the current and historical states of the PriSC system
  including pause information and metadata.
  """

  use Ecto.Migration

  def change do
    create table(:prisc_states, primary_key: false) do
      add :id, :binary_id, primary_key: true

      # State machine state
      add :state, :string, null: false, default: "alive"
      add :entered_at, :utc_datetime_usec, null: false
      add :last_heartbeat_at, :utc_datetime_usec
      add :death_probability, :float, default: 0.0

      # Pause information
      add :paused, :boolean, default: false
      add :pause_guardian, :string
      add :pause_reason, :string
      add :pause_expires_at, :utc_datetime_usec

      # Metadata and integrity
      add :metadata, :map, default: %{}
      add :hash_chain, :string

      # Current state marker (only one can be current)
      add :is_current, :boolean, default: true

      timestamps(type: :utc_datetime_usec)
    end

    # Ensure only one current state
    create unique_index(:prisc_states, [:is_current], where: "is_current = true", name: :prisc_states_single_current)

    # Index for state queries
    create index(:prisc_states, [:state])
    create index(:prisc_states, [:entered_at])
    create index(:prisc_states, [:paused])

    # Constraint for valid states
    create constraint(:prisc_states, :valid_state,
      check: "state IN ('alive', 'pending', 'finalizing', 'executed')"
    )

    # Constraint for valid guardians
    create constraint(:prisc_states, :valid_pause_guardian,
      check: "pause_guardian IS NULL OR pause_guardian IN ('linh', 'klob', 'zadr')"
    )
  end
end
