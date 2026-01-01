defmodule PrismaticPrisc.Repo.Migrations.CreatePriscGuardianVotes do
  @moduledoc """
  Creates the prisc_guardian_votes table for Guardian Council voting.

  Tracks all voting actions by Guardians including PAUSE requests
  and ACTION votes with quorum tracking.
  """

  use Ecto.Migration

  def change do
    create table(:prisc_guardian_votes, primary_key: false) do
      add :id, :binary_id, primary_key: true

      # Vote data
      add :guardian, :string, null: false
      add :vote_type, :string, null: false
      add :reason, :string
      add :voted_at, :utc_datetime_usec, null: false

      # Session tracking
      add :session_id, :binary_id
      add :session_date, :date

      # Execution tracking
      add :executed, :boolean, default: false
      add :executed_at, :utc_datetime_usec
      add :execution_result, :string

      # Signature for verification
      add :signature, :binary

      timestamps(type: :utc_datetime_usec)
    end

    # Index for guardian queries
    create index(:prisc_guardian_votes, [:guardian])
    create index(:prisc_guardian_votes, [:vote_type])
    create index(:prisc_guardian_votes, [:voted_at])
    create index(:prisc_guardian_votes, [:session_id])
    create index(:prisc_guardian_votes, [:session_date])

    # Prevent duplicate votes from same guardian for same action on same day
    create unique_index(:prisc_guardian_votes, [:guardian, :vote_type, :session_date],
      name: :prisc_guardian_votes_unique_daily_vote
    )

    # Constraint for valid guardians
    create constraint(:prisc_guardian_votes, :valid_guardian,
      check: "guardian IN ('linh', 'klob', 'zadr')"
    )

    # Constraint for valid vote types
    create constraint(:prisc_guardian_votes, :valid_vote_type,
      check: "vote_type IN ('pause', 'expedite', 'override_pause', 'emergency_execute')"
    )
  end
end
