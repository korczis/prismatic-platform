defmodule PrismaticWeb.Repo.Migrations.CreateInvestigationsTable do
  use Ecto.Migration

  def change do
    create table(:investigations, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :template_id, :string
      add :target_data, :map
      add :client_data, :map
      add :config, :map
      add :status, :string, default: "queued"
      add :priority, :integer, default: 0
      add :progress_percentage, :integer, default: 0
      add :current_stage, :string
      add :workflow_state, :map
      add :findings, :map
      add :report_data, :map
      add :report_generated_at, :utc_datetime_usec
      add :price, :decimal, precision: 10, scale: 2
      add :currency, :string, default: "USD"
      add :payment_status, :string, default: "pending"
      add :paid_at, :utc_datetime_usec
      add :metadata, :map
      add :assigned_to, :string
      add :due_at, :utc_datetime_usec
      add :completed_at, :utc_datetime_usec

      timestamps(type: :utc_datetime_usec)
    end

    create index(:investigations, [:status])
    create index(:investigations, [:priority])
    create index(:investigations, [:assigned_to])
    create index(:investigations, [:inserted_at])
    create index(:investigations, [:completed_at])
  end
end
