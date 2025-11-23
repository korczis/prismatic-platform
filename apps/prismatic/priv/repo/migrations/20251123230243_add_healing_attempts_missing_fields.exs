defmodule Prismatic.Repo.Migrations.AddHealingAttemptsMissingFields do
  use Ecto.Migration

  @moduledoc """
  Add missing fields to healing_attempts table for PLAT-STEROID6-005.

  Fields added:
  - correlation_id - For distributed tracing and linking related healing attempts
  - actions_taken - JSONB array of actions performed during healing
  - error_message - Text field for error details when healing fails
  """

  def up do
    alter table(:healing_attempts) do
      add :correlation_id, :string
      add :actions_taken, :jsonb, default: "[]"
      add :error_message, :text
    end

    # Add indexes for common queries
    create index(:healing_attempts, [:correlation_id])

    # Composite index for correlation-based tracing
    create index(:healing_attempts, [:correlation_id, :started_at])
  end

  def down do
    drop index(:healing_attempts, [:correlation_id, :started_at])
    drop index(:healing_attempts, [:correlation_id])

    alter table(:healing_attempts) do
      remove :error_message
      remove :actions_taken
      remove :correlation_id
    end
  end
end
