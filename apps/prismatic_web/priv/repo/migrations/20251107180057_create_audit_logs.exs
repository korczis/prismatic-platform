defmodule PrismaticWeb.Repo.Migrations.CreateAuditLogs do
  use Ecto.Migration

  def change do
    create table(:audit_logs, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :tenant_id, references(:tenants, on_delete: :delete_all, type: :binary_id)
      add :subscription_id, references(:subscriptions, on_delete: :delete_all, type: :binary_id)
      add :customer_id, references(:billing_customers, on_delete: :delete_all, type: :binary_id)

      # Event identification
      add :event_id, :string
      add :event_type, :string, null: false
      add :stripe_event_type, :string

      # Processing status
      add :status, :string, null: false
      add :severity, :string, null: false

      # Actor information
      add :actor, :string
      add :actor_type, :string
      add :remote_ip, :string
      add :user_agent, :string

      # Event details
      add :action, :string
      add :description, :text
      add :raw_data, :map, default: %{}
      add :metadata, :map, default: %{}

      # Error tracking
      add :error_message, :text
      add :error_stack_trace, :text

      # Timestamps
      add :event_timestamp, :utc_datetime, null: false
      add :processed_at, :utc_datetime

      timestamps(type: :utc_datetime)
    end

    # Indexes for efficient querying
    create unique_index(:audit_logs, [:event_id])
    create index(:audit_logs, [:tenant_id])
    create index(:audit_logs, [:subscription_id])
    create index(:audit_logs, [:customer_id])
    create index(:audit_logs, [:event_type])
    create index(:audit_logs, [:stripe_event_type])
    create index(:audit_logs, [:status])
    create index(:audit_logs, [:severity])
    create index(:audit_logs, [:event_timestamp])
    create index(:audit_logs, [:processed_at])
    create index(:audit_logs, [:actor])

    # Composite indexes for common queries
    create index(:audit_logs, [:event_type, :event_timestamp])
    create index(:audit_logs, [:tenant_id, :event_timestamp])
    create index(:audit_logs, [:subscription_id, :event_timestamp])
    create index(:audit_logs, [:customer_id, :event_timestamp])
    create index(:audit_logs, [:status, :event_timestamp])
  end
end
