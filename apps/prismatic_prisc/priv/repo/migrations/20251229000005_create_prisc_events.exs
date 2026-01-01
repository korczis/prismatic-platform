defmodule PrismaticPrisc.Repo.Migrations.CreatePriscEvents do
  @moduledoc """
  Creates the prisc_events table for persistent audit trail.

  All events are hash-chained for tamper-proof integrity.
  Supports deterministic replay from any point in time.
  """

  use Ecto.Migration

  def change do
    create table(:prisc_events, primary_key: false) do
      add :id, :binary_id, primary_key: true

      # Event data
      add :type, :string, null: false
      add :data, :map, default: %{}
      add :timestamp, :utc_datetime_usec, null: false

      # Hash chain for integrity
      add :hash, :string, null: false
      add :previous_hash, :string
      add :sequence, :integer, null: false

      # Actor tracking
      add :actor_type, :string
      add :actor_id, :string

      timestamps(type: :utc_datetime_usec)
    end

    # Index for timestamp queries (audit trail navigation)
    create index(:prisc_events, [:timestamp])
    create index(:prisc_events, [:type])
    create index(:prisc_events, [:sequence])

    # Unique constraint on sequence for chain integrity
    create unique_index(:prisc_events, [:sequence], name: :prisc_events_unique_sequence)

    # Unique constraint on hash for integrity verification
    create unique_index(:prisc_events, [:hash], name: :prisc_events_unique_hash)

    # Constraint for valid event types
    create constraint(:prisc_events, :valid_event_type,
      check: "type IN ('initialized', 'state_transition', 'heartbeat_received', 'guardian_pause', 'guardian_vote', 'guardian_action', 'decision_input', 'grand_finale_triggered', 'grand_finale_phase', 'pause_expired', 'notification_sent')"
    )

    # Constraint for valid actor types
    create constraint(:prisc_events, :valid_actor_type,
      check: "actor_type IS NULL OR actor_type IN ('system', 'author', 'guardian')"
    )
  end
end
