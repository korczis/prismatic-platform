defmodule PrismaticWeb.Repo.Migrations.CreateInvestigations do
  @moduledoc false
  use Ecto.Migration

  def change do
    create_if_not_exists table(:investigations, primary_key: false) do
      add(:id, :binary_id, primary_key: true)

      # Core investigation fields
      add(:investigation_id, :string, null: false)
      add(:target, :string, null: false)
      add(:type, :string, null: false)
      add(:subject, :map)
      add(:description, :text)

      # Status and progress tracking
      add(:status, :string, null: false, default: "active")
      add(:verification_status, :string, null: false, default: "pending")
      add(:progress, :integer, null: false, default: 0)
      add(:priority, :string, null: false, default: "normal")

      # Investigation configuration
      add(:operation_profile, :string)
      add(:selected_modules, {:array, :string})
      add(:providers_used, {:array, :string})

      # Results and findings
      add(:results, :map)
      add(:findings, :map)
      add(:summary, :map)
      add(:recommendations, :map)
      add(:risk_assessment, :map)
      add(:confidence_score, :float)
      add(:quality_score, :integer)

      # Specific investigation type results
      add(:company_data, :map)
      add(:financial_analysis, :map)
      add(:market_analysis, :map)
      add(:strategic_recommendation, :map)

      # Email investigation specific fields
      add(:social_profiles, :map)
      add(:breach_records, :map)
      add(:domain_info, :map)
      add(:corporate_links, :map)
      add(:geolocation, :map)
      add(:reputation_score, :map)

      # Metadata and tracking
      add(:metadata, :map)
      add(:investigation_metadata, :map)
      add(:sources, :map)
      add(:raw_data, :map)
      add(:notes, :text)
      add(:tags, {:array, :string})

      # Timing and execution
      add(:started_at, :utc_datetime)
      add(:completed_at, :utc_datetime)
      add(:duration_seconds, :integer)
      add(:deadline, :utc_datetime)

      # Audit and versioning
      add(:version, :integer, null: false, default: 1)
      add(:created_by, :string)
      add(:modified_by, :string)
      add(:deleted_at, :utc_datetime)
      add(:archived_at, :utc_datetime)

      # Analysis session tracking (for compatibility with existing code)
      add(:analysis_id, :string)

      timestamps(type: :utc_datetime)
    end

    # Create indexes for performance
    create_if_not_exists(unique_index(:investigations, [:investigation_id]))
    create_if_not_exists(unique_index(:investigations, [:analysis_id], where: "analysis_id IS NOT NULL"))
    create_if_not_exists(index(:investigations, [:target]))
    create_if_not_exists(index(:investigations, [:type]))
    create_if_not_exists(index(:investigations, [:status]))
    create_if_not_exists(index(:investigations, [:verification_status]))
    create_if_not_exists(index(:investigations, [:priority]))
    create_if_not_exists(index(:investigations, [:created_by]))
    create_if_not_exists(index(:investigations, [:started_at]))
    create_if_not_exists(index(:investigations, [:completed_at]))
    create_if_not_exists(index(:investigations, [:deleted_at]))
    create_if_not_exists(index(:investigations, [:archived_at]))

    # Composite indexes for common queries
    create_if_not_exists(index(:investigations, [:status, :type]))
    create_if_not_exists(index(:investigations, [:status, :priority]))
    create_if_not_exists(index(:investigations, [:type, :target]))
    create_if_not_exists(index(:investigations, [:created_by, :status]))

    # Index for soft delete queries (exclude deleted records)
    create(
      index(:investigations, [:status], where: "deleted_at IS NULL", name: "investigations_status_soft_delete_index")
    )

    # Index for active investigations
    create_if_not_exists(index(:investigations, [:status, :started_at], where: "status IN ('active', 'running')"))
  end
end
