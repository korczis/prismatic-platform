defmodule PrismaticWeb.Repo.Migrations.EnhanceOpsSystemFor90Operations do
  @moduledoc """
  Enhances ops system for 90 operations.

  NOTE: This migration is designed to be idempotent and safe to run
  against a database that may already have these tables or columns.
  """
  use Ecto.Migration

  def up do
    # Enhance existing ops_operations table with new fields (idempotent)
    execute(
      "DO $$ BEGIN ALTER TABLE ops_operations ADD COLUMN IF NOT EXISTS operation_type VARCHAR(255); EXCEPTION WHEN OTHERS THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN ALTER TABLE ops_operations ADD COLUMN IF NOT EXISTS execution_context JSONB DEFAULT '{}'; EXCEPTION WHEN OTHERS THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN ALTER TABLE ops_operations ADD COLUMN IF NOT EXISTS dependency_graph JSONB DEFAULT '{}'; EXCEPTION WHEN OTHERS THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN ALTER TABLE ops_operations ADD COLUMN IF NOT EXISTS success_criteria JSONB DEFAULT '{}'; EXCEPTION WHEN OTHERS THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN ALTER TABLE ops_operations ADD COLUMN IF NOT EXISTS approval_required BOOLEAN DEFAULT false; EXCEPTION WHEN OTHERS THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN ALTER TABLE ops_operations ADD COLUMN IF NOT EXISTS multi_signature_required BOOLEAN DEFAULT false; EXCEPTION WHEN OTHERS THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN ALTER TABLE ops_operations ADD COLUMN IF NOT EXISTS legal_review_required BOOLEAN DEFAULT false; EXCEPTION WHEN OTHERS THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN ALTER TABLE ops_operations ADD COLUMN IF NOT EXISTS oversight_board_approval JSONB DEFAULT '{}'; EXCEPTION WHEN OTHERS THEN NULL; END $$;",
      "SELECT 1"
    )

    # Operations Navigation configurations
    create_if_not_exists table(:ops_navigation_configs, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:user_id, references(:users, type: :binary_id, on_delete: :delete_all), null: false)
      add(:config_type, :string, null: false)
      add(:config_data, :map, null: false)
      add(:classification_level, :string, null: false, default: "internal")

      timestamps(type: :utc_datetime_usec)
    end

    # Operations Dashboard metrics
    create_if_not_exists table(:ops_dashboard_metrics, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:dashboard_type, :string, null: false)
      add(:metric_key, :string, null: false)
      add(:metric_value, :map, null: false)
      add(:classification_level, :string, null: false, default: "internal")
      add(:user_id, references(:users, type: :binary_id, on_delete: :nilify_all))
      add(:recorded_at, :utc_datetime_usec, null: false, default: fragment("now()"))
      add(:expires_at, :utc_datetime_usec)

      timestamps(type: :utc_datetime_usec)
    end

    # Black Ops authorizations
    create_if_not_exists table(:ops_black_ops_authorizations, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:operation_id, references(:ops_operations, type: :binary_id, on_delete: :delete_all), null: false)
      add(:authorization_type, :string, null: false)
      add(:authorized_by, references(:users, type: :binary_id, on_delete: :nilify_all), null: false)
      add(:authorization_signature, :text, null: false)
      add(:authorization_metadata, :map, default: %{})
      add(:authorized_at, :utc_datetime_usec, null: false)
      add(:expires_at, :utc_datetime_usec)
      add(:revoked_at, :utc_datetime_usec)
      add(:revoked_by, references(:users, type: :binary_id, on_delete: :nilify_all))

      timestamps(type: :utc_datetime_usec)
    end

    # Evidence vault
    create_if_not_exists table(:ops_evidence_vault, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:operation_id, references(:ops_operations, type: :binary_id, on_delete: :delete_all), null: false)
      add(:evidence_type, :string, null: false)
      add(:evidence_hash, :string, null: false)
      add(:evidence_location, :string, null: false)
      add(:chain_of_custody, {:array, :map}, default: [])
      add(:classification_level, :string, null: false, default: "secret")
      add(:created_by, references(:users, type: :binary_id, on_delete: :nilify_all), null: false)
      add(:access_log, {:array, :map}, default: [])
      add(:retention_until, :utc_datetime_usec, null: false)

      timestamps(type: :utc_datetime_usec)
    end

    # Incident response tracking
    create_if_not_exists table(:ops_incidents, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:incident_id, :string, null: false)
      add(:severity, :string, null: false)
      add(:status, :string, null: false, default: "open")
      add(:classification_level, :string, null: false, default: "internal")
      add(:title, :string, null: false)
      add(:description, :text)
      add(:affected_systems, {:array, :string}, default: [])
      add(:timeline, {:array, :map}, default: [])
      add(:response_team, {:array, :string}, default: [])
      add(:commander_id, references(:users, type: :binary_id, on_delete: :nilify_all))
      add(:created_by, references(:users, type: :binary_id, on_delete: :nilify_all), null: false)
      add(:detected_at, :utc_datetime_usec, null: false)
      add(:contained_at, :utc_datetime_usec)
      add(:resolved_at, :utc_datetime_usec)
      add(:lessons_learned, :text)

      timestamps(type: :utc_datetime_usec)
    end

    # Oversight board decisions
    create_if_not_exists table(:ops_oversight_decisions, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:operation_id, references(:ops_operations, type: :binary_id, on_delete: :delete_all), null: false)
      add(:decision_type, :string, null: false)
      add(:decision_rationale, :text, null: false)
      add(:constraints, :map, default: %{})
      add(:monitoring_requirements, :map, default: %{})
      add(:review_board_members, {:array, :string}, null: false)
      add(:decision_signatures, :map, null: false)
      add(:decision_date, :utc_datetime_usec, null: false)
      add(:next_review_date, :utc_datetime_usec)

      timestamps(type: :utc_datetime_usec)
    end

    # Create indexes (idempotent)
    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS ops_operations_operation_type_index ON ops_operations (operation_type); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS ops_navigation_configs_user_id_index ON ops_navigation_configs (user_id); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS ops_dashboard_metrics_dashboard_type_index ON ops_dashboard_metrics (dashboard_type); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS ops_black_ops_authorizations_operation_id_index ON ops_black_ops_authorizations (operation_id); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS ops_evidence_vault_operation_id_index ON ops_evidence_vault (operation_id); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE UNIQUE INDEX IF NOT EXISTS ops_incidents_incident_id_index ON ops_incidents (incident_id); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS ops_oversight_decisions_operation_id_index ON ops_oversight_decisions (operation_id); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    # NOTE: Test user insertion removed - not appropriate for production migrations
  end

  def down do
    drop(table(:ops_oversight_decisions))
    drop(table(:ops_incidents))
    drop(table(:ops_evidence_vault))
    drop(table(:ops_black_ops_authorizations))
    drop(table(:ops_dashboard_metrics))
    drop(table(:ops_navigation_configs))

    alter table(:ops_operations) do
      remove(:operation_type)
      remove(:execution_context)
      remove(:dependency_graph)
      remove(:success_criteria)
      remove(:approval_required)
      remove(:multi_signature_required)
      remove(:legal_review_required)
      remove(:oversight_board_approval)
    end
  end
end
