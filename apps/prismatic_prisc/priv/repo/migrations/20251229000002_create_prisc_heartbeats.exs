defmodule PrismaticPrisc.Repo.Migrations.CreatePriscHeartbeats do
  @moduledoc """
  Creates the prisc_heartbeats table for heartbeat persistence.

  Stores all received heartbeats with cryptographic signatures
  for audit and verification purposes.
  """

  use Ecto.Migration

  def change do
    create table(:prisc_heartbeats, primary_key: false) do
      add :id, :binary_id, primary_key: true

      # Heartbeat data
      add :type, :string, null: false
      add :timestamp, :utc_datetime_usec, null: false
      add :signature, :binary, null: false
      add :payload, :map, default: %{}
      add :weight, :float

      # Verification
      add :verified, :boolean, default: false
      add :verified_at, :utc_datetime_usec
      add :verified_by, {:array, :string}, default: []

      # Validation
      add :signature_valid, :boolean
      add :validation_errors, {:array, :string}, default: []

      timestamps(type: :utc_datetime_usec)
    end

    # Index for timestamp queries
    create index(:prisc_heartbeats, [:timestamp])
    create index(:prisc_heartbeats, [:type])
    create index(:prisc_heartbeats, [:verified])

    # Constraint for valid heartbeat types
    create constraint(:prisc_heartbeats, :valid_heartbeat_type,
      check: "type IN ('git_commit', 'pgp_email', 'mobile_ping', 'physical_presence', 'video_proof')"
    )
  end
end
