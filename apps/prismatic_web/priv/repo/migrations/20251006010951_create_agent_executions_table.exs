defmodule PrismaticWeb.Repo.Migrations.CreateAgentExecutionsTable do
  @moduledoc """
  Creates agent executions table.

  NOTE: This migration is designed to be idempotent and safe to run
  against a database that may already have the agent_executions table
  with a different schema.
  """
  use Ecto.Migration

  def change do
    create_if_not_exists table(:agent_executions, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:execution_id, :string, null: false)
      add(:agent_id, references(:agent_registry, type: :binary_id, on_delete: :delete_all), null: false)
      add(:task_type, :string, null: false)
      add(:status, :string, null: false)
      add(:duration_ms, :integer)
      add(:started_at, :utc_datetime_usec, null: false)
      add(:completed_at, :utc_datetime_usec)
      add(:error_message, :text)

      timestamps(type: :utc_datetime_usec)
    end

    execute(
      "DO $$ BEGIN CREATE UNIQUE INDEX IF NOT EXISTS agent_executions_execution_id_index ON agent_executions (execution_id); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS agent_executions_agent_id_index ON agent_executions (agent_id); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS agent_executions_status_index ON agent_executions (status); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS agent_executions_started_at_index ON agent_executions (started_at); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS agent_executions_task_type_index ON agent_executions (task_type); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )
  end
end
