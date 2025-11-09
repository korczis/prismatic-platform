defmodule PrismaticWeb.Repo.Migrations.CreateUsageRecords do
  use Ecto.Migration

  def change do
    create table(:usage_records, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :tenant_id, references(:tenants, type: :binary_id, on_delete: :delete_all), null: false
      add :subscription_id, references(:subscriptions, type: :binary_id, on_delete: :delete_all)

      # Usage identification
      add :usage_type, :string, null: false
      add :recorded_at, :utc_datetime, null: false
      add :period_start, :utc_datetime
      add :period_end, :utc_datetime

      # Usage metrics
      add :quantity, :integer, null: false
      add :unit_price_cents, :integer
      add :total_cost_cents, :integer
      add :currency, :string, default: "USD"

      # Stripe integration
      add :stripe_usage_record_id, :string
      add :stripe_subscription_item_id, :string
      add :reported_to_stripe, :boolean, default: false
      add :reported_at, :utc_datetime

      # Quota tracking
      add :quota_limit, :integer
      add :quota_exceeded, :boolean, default: false
      add :overage_quantity, :integer, default: 0

      # Metadata
      add :metadata, :map, default: "{}"

      timestamps(type: :utc_datetime)
    end

    # Indexes for performance and analytics
    create index(:usage_records, [:tenant_id])
    create index(:usage_records, [:subscription_id])
    create index(:usage_records, [:usage_type])
    create index(:usage_records, [:recorded_at])
    create index(:usage_records, [:period_start, :period_end])
    create index(:usage_records, [:reported_to_stripe])
    create index(:usage_records, [:quota_exceeded])
    create unique_index(:usage_records, [:stripe_usage_record_id], where: "stripe_usage_record_id IS NOT NULL")
  end
end
