defmodule Prismatic.Repo.Migrations.CreateInvestigationsTable do
  use Ecto.Migration

  def change do
    create table(:investigations, primary_key: false) do
      add(:id, :binary_id, primary_key: true)

      add(
        :template_id,
        references(:investigation_templates, type: :binary_id, on_delete: :restrict),
        null: true
      )

      # Target and client information
      add(:target_data, :map, null: false)
      add(:client_data, :map)

      # Investigation configuration
      add(:config, :map, default: "{}")

      # Status and progress
      add(:status, :string, default: "pending", null: false)
      add(:priority, :string, default: "normal", null: false)
      add(:progress_percentage, :integer, default: 0, null: false)

      # Workflow tracking
      add(:current_stage, :string)
      add(:workflow_state, :map, default: "{}")

      # Results and deliverables
      add(:findings, :map, default: "{}")
      add(:report_data, :map, default: "{}")
      add(:report_generated_at, :utc_datetime)

      # Pricing and payment
      add(:price, :decimal, precision: 10, scale: 2)
      add(:currency, :string)
      add(:payment_status, :string, default: "pending")
      add(:paid_at, :utc_datetime)

      # Metadata and assignment
      add(:metadata, :map, default: "{}")
      add(:assigned_to, :string)
      add(:due_at, :utc_datetime)
      add(:completed_at, :utc_datetime)

      timestamps()
    end

    create(index(:investigations, [:template_id]))
    create(index(:investigations, [:status]))
    create(index(:investigations, [:priority]))
    create(index(:investigations, [:assigned_to]))
    create(index(:investigations, [:payment_status]))
    create(index(:investigations, [:inserted_at]))
  end
end
