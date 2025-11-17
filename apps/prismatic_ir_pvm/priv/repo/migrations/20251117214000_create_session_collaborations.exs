defmodule PrismaticIrPvm.Repo.Migrations.CreateSessionCollaborations do
  use Ecto.Migration

  def change do
    create table(:session_collaborations, primary_key: false) do
      add :id, :uuid, primary_key: true
      add :session_id, references(:session_metadata, type: :uuid, on_delete: :delete_all), null: false
      add :status, :string, null: false, default: "active"
      add :participants, {:array, :string}, null: false
      add :coordinator_id, :string

      # Real-time collaboration data
      add :edit_events, {:array, :jsonb}, default: []
      add :cursor_positions, {:array, :jsonb}, default: []
      add :decisions, {:array, :jsonb}, default: []
      add :annotations, {:array, :jsonb}, default: []
      add :section_locks, {:array, :jsonb}, default: []
      add :conflicts, {:array, :jsonb}, default: []

      # Merged session content
      add :merged_content, :jsonb, default: "{}"

      # Configuration and metadata
      add :configuration, :jsonb, default: "{}"
      add :metadata, :jsonb, default: "{}"

      # Performance metrics
      add :edit_count, :integer, null: false, default: 0
      add :decision_count, :integer, null: false, default: 0
      add :conflict_count, :integer, null: false, default: 0
      add :consensus_score, :decimal
      add :sync_version, :integer, null: false, default: 1

      # Timing
      add :started_at, :utc_datetime_usec, null: false
      add :ended_at, :utc_datetime_usec
      add :last_activity_at, :utc_datetime_usec

      timestamps(type: :utc_datetime_usec)
    end

    # Indexes for performance
    create index(:session_collaborations, [:session_id])
    create index(:session_collaborations, [:status])
    create index(:session_collaborations, [:started_at])
    create index(:session_collaborations, [:last_activity_at])
    create index(:session_collaborations, [:sync_version])

    # GIN index for participants array
    create index(:session_collaborations, [:participants], using: "GIN")

    # Check constraints
    create constraint(:session_collaborations, :participants_not_empty,
             check: "array_length(participants, 1) > 0"
           )

    create constraint(:session_collaborations, :valid_status,
             check: "status IN ('active', 'paused', 'completed', 'conflict', 'cancelled')"
           )

    create constraint(:session_collaborations, :valid_consensus_score,
             check: "consensus_score IS NULL OR (consensus_score >= 0 AND consensus_score <= 1)"
           )

    create constraint(:session_collaborations, :valid_metrics,
             check: "edit_count >= 0 AND decision_count >= 0 AND conflict_count >= 0 AND sync_version > 0"
           )

    create constraint(:session_collaborations, :valid_timing,
             check: "ended_at IS NULL OR ended_at >= started_at"
           )
  end
end
