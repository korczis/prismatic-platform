defmodule PrismaticWeb.Repo.Migrations.CreateLabsFrameworkTables do
  @moduledoc false
  use Ecto.Migration

  def up do
    # Labs sessions with comprehensive state management
    create_if_not_exists table(:labs_sessions, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:user_id, references(:users, on_delete: :delete_all, type: :binary_id), null: false)
      add(:lab_type, :string, null: false)
      add(:classification_level, :string, null: false, default: "public")
      add(:status, :string, null: false, default: "active")
      add(:config, :map, null: false, default: %{})
      add(:state, :map, null: false, default: %{})
      add(:resource_usage, :map, null: false, default: %{})
      add(:started_at, :utc_datetime_usec, null: false, default: fragment("NOW()"))
      add(:last_activity_at, :utc_datetime_usec, null: false, default: fragment("NOW()"))
      add(:expires_at, :utc_datetime_usec)

      timestamps(type: :utc_datetime_usec)
    end

    # Individual execution records with detailed tracking
    create_if_not_exists table(:labs_executions, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:session_id, references(:labs_sessions, on_delete: :delete_all, type: :binary_id), null: false)
      add(:execution_type, :string, null: false)
      add(:input_data, :map, null: false)
      add(:output_data, :map)
      add(:status, :string, null: false, default: "pending")
      add(:error_message, :text)
      add(:execution_time_ms, :integer)
      add(:resource_usage, :map, default: %{})
      add(:started_at, :utc_datetime_usec, null: false, default: fragment("NOW()"))
      add(:completed_at, :utc_datetime_usec)

      timestamps(type: :utc_datetime_usec, updated_at: false)
    end

    # Resource quotas with flexible assignment
    create_if_not_exists table(:labs_quotas, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:user_id, references(:users, on_delete: :delete_all, type: :binary_id))
      add(:role_name, :string)
      add(:lab_type, :string)
      add(:max_concurrent_sessions, :integer, null: false, default: 1)
      add(:max_memory_mb, :integer, null: false, default: 512)
      add(:max_cpu_percent, :integer, null: false, default: 50)
      add(:max_execution_time_ms, :integer, null: false, default: 30_000)
      add(:max_daily_executions, :integer, null: false, default: 100)

      timestamps(type: :utc_datetime_usec)
    end

    # Comprehensive audit trail
    create_if_not_exists table(:labs_audit, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:session_id, references(:labs_sessions, on_delete: :nilify_all, type: :binary_id))
      add(:user_id, references(:users, on_delete: :delete_all, type: :binary_id), null: false)
      add(:action, :string, null: false)
      add(:resource_type, :string)
      add(:resource_id, :binary_id)
      add(:metadata, :map, null: false, default: %{})
      add(:ip_address, :inet)
      add(:user_agent, :text)
      add(:classification_level, :string)

      timestamps(type: :utc_datetime_usec, updated_at: false)
    end

    # Add constraints
    create(
      constraint(:labs_sessions, :valid_lab_type, check: "lab_type IN ('playbook', 'blackboard', 'lean4', 'smalltalk')")
    )

    create(
      constraint(:labs_sessions, :valid_classification_level,
        check: "classification_level IN ('public', 'internal', 'confidential', 'secret', 'top_secret')"
      )
    )

    create(
      constraint(:labs_sessions, :valid_status,
        check: "status IN ('active', 'paused', 'completed', 'expired', 'terminated')"
      )
    )

    create(
      constraint(:labs_executions, :valid_status,
        check: "status IN ('pending', 'running', 'completed', 'failed', 'timeout')"
      )
    )

    create(
      constraint(:labs_quotas, :quota_target_check,
        check: "(user_id IS NOT NULL AND role_name IS NULL) OR (user_id IS NULL AND role_name IS NOT NULL)"
      )
    )

    create(
      constraint(:labs_quotas, :positive_limits,
        check:
          "max_concurrent_sessions > 0 AND max_memory_mb > 0 AND max_cpu_percent > 0 AND max_execution_time_ms > 0 AND max_daily_executions > 0"
      )
    )

    # Performance indexes
    create_if_not_exists(index(:labs_sessions, [:user_id, :status]))
    create_if_not_exists(index(:labs_sessions, [:lab_type, :status]))
    create_if_not_exists(index(:labs_sessions, [:expires_at], where: "expires_at IS NOT NULL"))
    create_if_not_exists(index(:labs_sessions, [:last_activity_at]))

    create_if_not_exists(index(:labs_executions, [:session_id, :status]))
    create_if_not_exists(index(:labs_executions, [:execution_type, :inserted_at]))
    create_if_not_exists(index(:labs_executions, [:status, :inserted_at]))

    create_if_not_exists(index(:labs_quotas, [:user_id, :lab_type], where: "user_id IS NOT NULL"))
    create_if_not_exists(index(:labs_quotas, [:role_name, :lab_type], where: "role_name IS NOT NULL"))

    create_if_not_exists(index(:labs_audit, [:user_id, :inserted_at]))
    create_if_not_exists(index(:labs_audit, [:session_id, :action]))
    create_if_not_exists(index(:labs_audit, [:classification_level]))
    create_if_not_exists(index(:labs_audit, [:action, :inserted_at]))
  end

  def down do
    drop(table(:labs_audit))
    drop(table(:labs_quotas))
    drop(table(:labs_executions))
    drop(table(:labs_sessions))
  end
end
