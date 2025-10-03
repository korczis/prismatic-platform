defmodule Prismatic.Repo.Migrations.CreateAgentRegistry do
  use Ecto.Migration

  def up do
    # 1. Enable required extensions
    execute "CREATE EXTENSION IF NOT EXISTS \"uuid-ossp\""
    # For fuzzy text search
    execute "CREATE EXTENSION IF NOT EXISTS \"pg_trgm\""

    # 2. Create agent types enum
    execute """
    CREATE TYPE agent_type AS ENUM (
      'supreme_coordinator',
      'strategic_command',
      'tactical_command',
      'domain_specialist',
      'elite_commando',
      'tactical_squad',
      'intelligence_unit'
    )
    """

    # 3. Create agent status enum
    execute """
    CREATE TYPE agent_status AS ENUM (
      'active',
      'idle',
      'busy',
      'failed',
      'maintenance',
      'deprecated'
    )
    """

    # 4. Create agent_registry table
    create table(:agent_registry, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("uuid_generate_v4()")
      # Unique identifier like "prismatic_supreme_commander"
      add :agent_key, :string, null: false
      add :name, :string, null: false
      add :type, :agent_type, null: false
      add :status, :agent_status, null: false, default: "idle"
      add :version, :string, null: false, default: "1.0.0"

      # Capabilities and configuration
      add :capabilities, :jsonb, null: false, default: "{}"
      add :configuration, :jsonb, null: false, default: "{}"
      add :metadata, :jsonb, null: false, default: "{}"

      # Hierarchy and relationships
      add :parent_agent_id, references(:agent_registry, type: :uuid, on_delete: :nilify_all)
      add :hierarchy_level, :integer, null: false, default: 0
      # e.g., "storage", "web", "analytics"
      add :specialization_domain, :string

      # Performance tracking
      add :total_executions, :bigint, null: false, default: 0
      add :successful_executions, :bigint, null: false, default: 0
      add :failed_executions, :bigint, null: false, default: 0
      add :avg_execution_time_ms, :float

      # Health and monitoring
      add :last_health_check_at, :utc_datetime_usec
      add :last_execution_at, :utc_datetime_usec
      # 0.0 to 1.0
      add :health_score, :float

      timestamps(type: :utc_datetime_usec)
    end

    # 5. Create indexes for agent_registry
    create unique_index(:agent_registry, [:agent_key])
    create index(:agent_registry, [:type, :status])
    create index(:agent_registry, [:specialization_domain])
    create index(:agent_registry, [:parent_agent_id])
    create index(:agent_registry, [:hierarchy_level])

    # GIN indexes for JSONB searches
    create index(:agent_registry, [:capabilities], using: :gin)
    create index(:agent_registry, [:configuration], using: :gin)

    # Full-text search on name and agent_key (trigram indexes)
    execute "CREATE INDEX agent_registry_name_trgm_idx ON agent_registry USING GIN (name gin_trgm_ops)"

    execute "CREATE INDEX agent_registry_key_trgm_idx ON agent_registry USING GIN (agent_key gin_trgm_ops)"

    # 6. Create agent_relationships table for complex relationships
    create table(:agent_relationships, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("uuid_generate_v4()")

      add :source_agent_id, references(:agent_registry, type: :uuid, on_delete: :delete_all),
        null: false

      add :target_agent_id, references(:agent_registry, type: :uuid, on_delete: :delete_all),
        null: false

      # "coordinates", "supervises", "depends_on", etc.
      add :relationship_type, :string, null: false
      add :metadata, :jsonb, default: "{}"

      timestamps(type: :utc_datetime_usec)
    end

    create index(:agent_relationships, [:source_agent_id])
    create index(:agent_relationships, [:target_agent_id])
    create index(:agent_relationships, [:relationship_type])

    create unique_index(
             :agent_relationships,
             [:source_agent_id, :target_agent_id, :relationship_type],
             name: :agent_relationships_unique_idx
           )

    # 7. Create agent_executions table for execution history
    create table(:agent_executions, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("uuid_generate_v4()")
      add :agent_id, references(:agent_registry, type: :uuid, on_delete: :delete_all), null: false
      # For tracking related executions
      add :execution_id, :uuid, null: false

      # Execution details
      add :task_type, :string, null: false
      add :task_description, :text
      add :input_params, :jsonb, default: "{}"
      add :output_result, :jsonb

      # Performance metrics
      add :started_at, :utc_datetime_usec, null: false
      add :completed_at, :utc_datetime_usec
      add :duration_ms, :integer

      # Status and error handling
      # "running", "completed", "failed", "timeout"
      add :status, :string, null: false
      add :error_message, :text
      add :error_stacktrace, :text

      # Context
      add :user_id, :uuid
      add :session_id, :uuid
      add :context, :jsonb, default: "{}"

      timestamps(type: :utc_datetime_usec, updated_at: false)
    end

    create index(:agent_executions, [:agent_id, :started_at])
    create index(:agent_executions, [:execution_id])
    create index(:agent_executions, [:status])
    create index(:agent_executions, [:task_type])
    create index(:agent_executions, [:started_at])

    # 8. Create agent_coordination_state for coordinating multi-agent operations
    create table(:agent_coordination_state, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("uuid_generate_v4()")
      add :coordination_id, :uuid, null: false

      add :coordinator_agent_id, references(:agent_registry, type: :uuid, on_delete: :delete_all),
        null: false

      # Coordination details
      add :objective, :text, null: false
      # "parallel", "sequential", "adaptive"
      add :strategy, :string
      # "planning", "executing", "completed", "failed"
      add :status, :string, null: false, default: "planning"

      # Participating agents
      # [{agent_id, role, status, result}]
      add :agent_assignments, :jsonb, null: false, default: "[]"

      # Progress tracking
      add :total_steps, :integer
      add :completed_steps, :integer, default: 0
      add :failed_steps, :integer, default: 0

      # Timing
      add :started_at, :utc_datetime_usec
      add :completed_at, :utc_datetime_usec

      # Results and context
      add :results, :jsonb
      add :metadata, :jsonb, default: "{}"

      timestamps(type: :utc_datetime_usec)
    end

    create index(:agent_coordination_state, [:coordination_id])
    create index(:agent_coordination_state, [:coordinator_agent_id])
    create index(:agent_coordination_state, [:status])
    create index(:agent_coordination_state, [:started_at])

    # 9. Add constraints
    execute """
    ALTER TABLE agent_registry
    ADD CONSTRAINT valid_hierarchy_level
    CHECK (hierarchy_level >= 0 AND hierarchy_level <= 10)
    """

    execute """
    ALTER TABLE agent_registry
    ADD CONSTRAINT valid_health_score
    CHECK (health_score IS NULL OR (health_score >= 0.0 AND health_score <= 1.0))
    """

    execute """
    ALTER TABLE agent_executions
    ADD CONSTRAINT valid_execution_duration
    CHECK (duration_ms IS NULL OR duration_ms >= 0)
    """
  end

  def down do
    # Drop indexes first
    execute "DROP INDEX IF EXISTS agent_registry_name_trgm_idx"
    execute "DROP INDEX IF EXISTS agent_registry_key_trgm_idx"

    # Drop tables
    drop table(:agent_coordination_state)
    drop table(:agent_executions)
    drop table(:agent_relationships)
    drop table(:agent_registry)

    # Drop types
    execute "DROP TYPE IF EXISTS agent_status"
    execute "DROP TYPE IF EXISTS agent_type"
  end
end
