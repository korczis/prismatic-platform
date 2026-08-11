defmodule Prismatic.Repo.Migrations.CreateSessionSnapshots do
  @moduledoc """
  Create session_snapshots table for holographic session context restoration.

  Supports:
  - Delta-based incremental snapshots (full + deltas)
  - :zstd compression (10:1 ratio)
  - Hash-based fidelity verification
  - <100ms restoration target

  Performance indexes:
  - session_id + sequence (composite, for range queries)
  - session_id + snapshot_type (for finding latest full snapshot)
  - inserted_at (for TTL-based cleanup)
  """

  use Ecto.Migration

  def up do
    create table(:session_snapshots, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:session_id, :string, null: false)
      add(:sequence, :integer, null: false)
      add(:snapshot_type, :string, null: false)
      add(:state_hash, :string, null: false)
      add(:compressed_data, :binary, null: false)
      add(:compression_ratio, :float)
      add(:uncompressed_size, :integer)
      add(:compressed_size, :integer)
      add(:metadata, :map, default: %{})

      timestamps(type: :utc_datetime_usec)
    end

    # Unique constraint on session_id + sequence (also serves as index for range queries)
    create(unique_index(:session_snapshots, [:session_id, :sequence]))

    # Index for finding latest full snapshot
    create(index(:session_snapshots, [:session_id, :snapshot_type]))

    # Index for TTL-based cleanup
    create(index(:session_snapshots, [:inserted_at]))

    # Check constraint for valid snapshot types
    create(
      constraint(:session_snapshots, :valid_snapshot_type,
        check: "snapshot_type IN ('full', 'delta')"
      )
    )

    # Check constraint for positive sequence numbers
    create(constraint(:session_snapshots, :positive_sequence, check: "sequence >= 0"))

    # Check constraint for positive compression ratio
    create(
      constraint(:session_snapshots, :positive_compression_ratio,
        check: "compression_ratio IS NULL OR compression_ratio > 0"
      )
    )
  end

  def down do
    drop(table(:session_snapshots))
  end
end
