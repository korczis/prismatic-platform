defmodule PrismaticWeb.Repo.Migrations.CreateBillingEvents do
  use Ecto.Migration

  def change do
    create table(:billing_events, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :tenant_id, references(:tenants, type: :binary_id, on_delete: :delete_all)
      add :subscription_id, references(:subscriptions, type: :binary_id, on_delete: :nilify_all)

      # Event identification
      add :stripe_event_id, :string, null: false
      add :event_type, :string, null: false
      add :stripe_event_type, :string, null: false

      # Event data
      add :event_data, :map, null: false
      add :stripe_api_version, :string

      # Processing status
      add :processed, :boolean, default: false
      add :processed_at, :utc_datetime
      add :processing_error, :text
      add :processing_attempts, :integer, default: 0
      add :max_processing_attempts, :integer, default: 3

      # Metadata
      add :metadata, :map, default: "{}"

      timestamps(type: :utc_datetime)
    end

    # Indexes for performance
    create unique_index(:billing_events, [:stripe_event_id])
    create index(:billing_events, [:tenant_id])
    create index(:billing_events, [:subscription_id])
    create index(:billing_events, [:event_type])
    create index(:billing_events, [:stripe_event_type])
    create index(:billing_events, [:processed])
    create index(:billing_events, [:inserted_at])
  end
end
