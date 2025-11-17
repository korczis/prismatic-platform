defmodule PrismaticIrPvm.Repo.Migrations.CreateSessionMetadata do
  @moduledoc """
  Migration to create session_metadata table for session context compression levels.

  This table tracks session context files across 4 compression levels:
  - Level 1: Full markdown (.claude/session-context/)
  - Level 2: Compressed summaries (.claude/session-context/compressed/)
  - Level 3: IR JSON (.claude/session-context/ir/)
  - Level 4: PVM bytecode (.claude/session-context/pvm/)

  Implements PLAT-103: Storage Infrastructure Setup (Phase 1)
  """
  use Ecto.Migration

  def up do
    create table(:session_metadata, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :session_date, :date, null: false
      add :original_file_path, :string, null: false
      add :compressed_file_path, :string
      add :ir_file_path, :string
      add :pvm_file_path, :string
      add :compression_level, :integer, null: false, default: 1
      add :compression_ratio, :float
      add :tags, {:array, :string}, default: []
      add :quality_score, :integer
      add :metadata, :map, default: %{}

      timestamps(type: :utc_datetime_usec)
    end

    # Indexes for efficient queries
    create index(:session_metadata, [:session_date])
    create index(:session_metadata, [:compression_level])
    create index(:session_metadata, [:tags], using: :gin)
    create unique_index(:session_metadata, [:original_file_path])

    # Check constraint for compression_level (1-4)
    create constraint(:session_metadata, :valid_compression_level,
             check: "compression_level >= 1 AND compression_level <= 4"
           )

    # Check constraint for quality_score (0-100)
    create constraint(:session_metadata, :valid_quality_score,
             check: "quality_score IS NULL OR (quality_score >= 0 AND quality_score <= 100)"
           )

    # Check constraint for compression_ratio (must be positive)
    create constraint(:session_metadata, :valid_compression_ratio,
             check: "compression_ratio IS NULL OR compression_ratio > 0"
           )
  end

  def down do
    drop table(:session_metadata)
  end
end
