defmodule Prismatic.Repo.Migrations.CreateCommandExecutionRecords do
  @moduledoc """
  Migration to create command_execution_records table for unified audit trail.

  This table supports comprehensive command execution auditing across all
  platform entry points with compliance, integrity, and performance tracking.
  """

  use Ecto.Migration

  def up do
    # Create enum types
    execute("CREATE TYPE initiator_type AS ENUM ('mix_task', 'rest_api', 'aiad', 'liveview', 'mcp', 'internal')")
    execute("CREATE TYPE execution_phase AS ENUM ('start', 'progress', 'complete', 'error')")

    create table(:command_execution_records, primary_key: false) do
      add :id, :binary_id, primary_key: true, null: false

      # Core execution fields
      add :execution_id, :string, null: false, size: 36  # UUID
      add :session_id, :string, size: 200
      add :user_id, :string, size: 200
      add :initiator, :initiator_type, null: false
      add :command, :string, null: false, size: 500
      add :phase, :execution_phase, null: false
      add :parent_execution_id, :string, size: 36  # UUID

      # Event and metadata (JSONB for efficient querying)
      add :event_data, :map
      add :metadata, :map

      # Audit integrity fields
      add :record_hash, :string, size: 64  # SHA-256 hex
      add :signature, :text  # HMAC-SHA256 base64

      # Compliance fields
      add :compliance_frameworks, {:array, :string}
      add :retention_date, :date, null: false
      add :sanitized, :boolean, default: false, null: false

      # Performance tracking
      add :duration_ms, :integer
      add :memory_usage_mb, :float
      add :cpu_usage_percent, :float

      # Standard timestamps with microsecond precision
      timestamps(type: :utc_datetime_usec, null: false)
    end

    # Primary indexes for performance
    create index(:command_execution_records, [:execution_id])
    create index(:command_execution_records, [:session_id])
    create index(:command_execution_records, [:user_id])
    create index(:command_execution_records, [:initiator])
    create index(:command_execution_records, [:command])
    create index(:command_execution_records, [:phase])
    create index(:command_execution_records, [:parent_execution_id])

    # Composite indexes for common query patterns
    create index(:command_execution_records, [:execution_id, :phase, :inserted_at])
    create index(:command_execution_records, [:session_id, :inserted_at])
    create index(:command_execution_records, [:user_id, :inserted_at])
    create index(:command_execution_records, [:initiator, :phase, :inserted_at])
    create index(:command_execution_records, [:inserted_at, :phase])

    # Performance analysis indexes
    create index(:command_execution_records, [:duration_ms], where: "duration_ms IS NOT NULL")
    create index(:command_execution_records, [:memory_usage_mb], where: "memory_usage_mb IS NOT NULL")

    # Compliance indexes
    create index(:command_execution_records, [:retention_date])
    create index(:command_execution_records, [:compliance_frameworks], using: :gin)

    # JSONB indexes for metadata queries (GIN indexes for JSONB)
    create index(:command_execution_records, [:event_data], using: :gin)
    create index(:command_execution_records, [:metadata], using: :gin)

    # Partial indexes for active executions (performance optimization)
    create index(:command_execution_records, [:execution_id],
      name: :active_executions_idx,
      where: "phase = 'start'"
    )

    create index(:command_execution_records, [:execution_id],
      name: :completed_executions_idx,
      where: "phase IN ('complete', 'error')"
    )

    # Text search index for command names (if PostgreSQL supports it)
    if postgres?() do
      execute("CREATE INDEX command_text_search_idx ON command_execution_records USING gin(to_tsvector('english', command))")
    end

    # Add comments for documentation
    execute("COMMENT ON TABLE command_execution_records IS 'Unified command execution audit trail for all platform operations'")
    execute("COMMENT ON COLUMN command_execution_records.execution_id IS 'Unique identifier for command execution instance'")
    execute("COMMENT ON COLUMN command_execution_records.session_id IS 'User session identifier for correlation'")
    execute("COMMENT ON COLUMN command_execution_records.user_id IS 'User identifier for authorization tracking'")
    execute("COMMENT ON COLUMN command_execution_records.initiator IS 'Entry point where command originated'")
    execute("COMMENT ON COLUMN command_execution_records.command IS 'Command name or endpoint being executed'")
    execute("COMMENT ON COLUMN command_execution_records.phase IS 'Execution phase: start, progress, complete, error'")
    execute("COMMENT ON COLUMN command_execution_records.parent_execution_id IS 'Parent execution for nested operations'")
    execute("COMMENT ON COLUMN command_execution_records.event_data IS 'Phase-specific event data (JSONB)'")
    execute("COMMENT ON COLUMN command_execution_records.metadata IS 'Additional context and correlation data (JSONB)'")
    execute("COMMENT ON COLUMN command_execution_records.record_hash IS 'SHA-256 hash of record for integrity verification'")
    execute("COMMENT ON COLUMN command_execution_records.signature IS 'HMAC-SHA256 signature for tamper detection'")
    execute("COMMENT ON COLUMN command_execution_records.compliance_frameworks IS 'Applicable compliance frameworks (GDPR, SOX, etc.)'")
    execute("COMMENT ON COLUMN command_execution_records.retention_date IS 'Data retention deadline per compliance requirements'")
    execute("COMMENT ON COLUMN command_execution_records.sanitized IS 'Whether PII has been sanitized from record'")
    execute("COMMENT ON COLUMN command_execution_records.duration_ms IS 'Execution duration in milliseconds'")
    execute("COMMENT ON COLUMN command_execution_records.memory_usage_mb IS 'Peak memory usage during execution'")
    execute("COMMENT ON COLUMN command_execution_records.cpu_usage_percent IS 'CPU utilization during execution'")
  end

  def down do
    drop table(:command_execution_records)
    execute("DROP TYPE IF EXISTS execution_phase")
    execute("DROP TYPE IF EXISTS initiator_type")
  end

  # Helper to check if we're running on PostgreSQL
  defp postgres? do
    case Application.get_env(:prismatic, Prismatic.Repo)[:adapter] do
      Ecto.Adapters.Postgres -> true
      _ -> false
    end
  end
end