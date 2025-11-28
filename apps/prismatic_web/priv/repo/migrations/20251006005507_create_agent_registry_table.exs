defmodule PrismaticWeb.Repo.Migrations.CreateAgentRegistryTable do
  @moduledoc """
  Creates agent registry table.

  NOTE: This migration is designed to be idempotent and safe to run
  against a database that may already have the agent_registry table
  with a different schema.
  """
  use Ecto.Migration

  def change do
    create_if_not_exists table(:agent_registry, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:agent_key, :string, null: false)
      add(:name, :string, null: false)
      add(:type, :string, null: false)
      add(:status, :string, default: "active")
      add(:version, :string)
      add(:capabilities, :map)
      add(:configuration, :map)
      add(:metadata, :map)
      add(:parent_agent_id, :binary_id)
      add(:hierarchy_level, :integer, default: 0)
      add(:specialization_domain, :string)
      add(:total_executions, :integer, default: 0)
      add(:successful_executions, :integer, default: 0)
      add(:failed_executions, :integer, default: 0)
      add(:avg_execution_time_ms, :float)
      add(:last_health_check_at, :utc_datetime_usec)
      add(:last_execution_at, :utc_datetime_usec)
      add(:health_score, :float, default: 1.0)

      timestamps(type: :utc_datetime_usec)
    end

    execute(
      "DO $$ BEGIN CREATE UNIQUE INDEX IF NOT EXISTS agent_registry_agent_key_index ON agent_registry (agent_key); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS agent_registry_type_index ON agent_registry (type); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS agent_registry_status_index ON agent_registry (status); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS agent_registry_specialization_domain_index ON agent_registry (specialization_domain); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS agent_registry_parent_agent_id_index ON agent_registry (parent_agent_id); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS agent_registry_health_score_index ON agent_registry (health_score); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS agent_registry_last_health_check_at_index ON agent_registry (last_health_check_at); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )
  end
end
