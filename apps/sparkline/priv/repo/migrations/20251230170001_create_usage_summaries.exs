defmodule Sparkline.Repo.Migrations.CreateUsageSummaries do
  use Ecto.Migration

  def change do
    # Create usage_summaries table for aggregated billing data
    create table(:usage_summaries, primary_key: false) do
      add :id, :binary_id, primary_key: true

      add :workspace_id, references(:workspaces, type: :binary_id, on_delete: :delete_all),
        null: false

      add :billing_period, :date, null: false
      add :event_type, :string, null: false
      add :total_quantity, :decimal, default: 0, null: false
      add :total_cost, :decimal, default: 0, null: false
      add :event_count, :integer, default: 0, null: false
      add :first_event_at, :utc_datetime
      add :last_event_at, :utc_datetime

      timestamps(type: :utc_datetime_usec)
    end

    # Indexes for efficient querying
    create index(:usage_summaries, [:workspace_id])
    create index(:usage_summaries, [:billing_period])
    create index(:usage_summaries, [:event_type])

    # Unique constraint to prevent duplicate summaries
    create unique_index(:usage_summaries, [:workspace_id, :billing_period, :event_type])
  end
end
