defmodule PrismaticWeb.Repo.Migrations.CreateBillingTables do
  use Ecto.Migration

  def change do
    # Customers table - stores Stripe customer information
    create table(:billing_customers, primary_key: false) do
      add :id, :uuid, primary_key: true
      add :email, :string, null: false
      add :stripe_customer_id, :string, null: false
      add :name, :string
      add :phone, :string
      add :metadata, :map, default: %{}

      timestamps()
    end

    create unique_index(:billing_customers, [:email])
    create unique_index(:billing_customers, [:stripe_customer_id])

    # Subscriptions table - tracks active subscriptions
    create table(:billing_subscriptions, primary_key: false) do
      add :id, :uuid, primary_key: true
      add :customer_id, references(:billing_customers, type: :uuid, on_delete: :delete_all), null: false
      add :stripe_subscription_id, :string, null: false
      add :stripe_price_id, :string, null: false
      add :status, :string, null: false
      add :plan, :string, null: false
      add :current_period_start, :utc_datetime, null: false
      add :current_period_end, :utc_datetime, null: false
      add :cancel_at_period_end, :boolean, default: false
      add :canceled_at, :utc_datetime
      add :metadata, :map, default: %{}

      timestamps()
    end

    create unique_index(:billing_subscriptions, [:stripe_subscription_id])
    create index(:billing_subscriptions, [:customer_id])
    create index(:billing_subscriptions, [:status])

    # Payment events table - tracks payment transactions
    create table(:billing_payment_events, primary_key: false) do
      add :id, :uuid, primary_key: true
      add :customer_id, references(:billing_customers, type: :uuid, on_delete: :delete_all), null: false
      add :subscription_id, references(:billing_subscriptions, type: :uuid, on_delete: :nilify_all)
      add :stripe_payment_intent_id, :string
      add :stripe_invoice_id, :string
      add :amount, :integer, null: false
      add :currency, :string, null: false
      add :status, :string, null: false
      add :payment_method, :string
      add :description, :text
      add :metadata, :map, default: %{}

      timestamps()
    end

    create index(:billing_payment_events, [:customer_id])
    create index(:billing_payment_events, [:subscription_id])
    create index(:billing_payment_events, [:stripe_payment_intent_id])
    create index(:billing_payment_events, [:status])
    create index(:billing_payment_events, [:inserted_at])

    # Webhook events table - for idempotence tracking
    create table(:billing_webhook_events, primary_key: false) do
      add :id, :uuid, primary_key: true
      add :stripe_event_id, :string, null: false
      add :event_type, :string, null: false
      add :processed_at, :utc_datetime, null: false
      add :processing_duration_ms, :integer
      add :status, :string, null: false
      add :error_message, :text
      add :metadata, :map, default: %{}

      timestamps()
    end

    create unique_index(:billing_webhook_events, [:stripe_event_id])
    create index(:billing_webhook_events, [:event_type])
    create index(:billing_webhook_events, [:status])
    create index(:billing_webhook_events, [:processed_at])

    # Audit log table - for compliance (PCI-DSS, GDPR, SOX)
    create table(:billing_audit_logs, primary_key: false) do
      add :id, :uuid, primary_key: true
      add :customer_id, references(:billing_customers, type: :uuid, on_delete: :nilify_all)
      add :event_type, :string, null: false
      add :action, :string, null: false
      add :actor, :string
      add :ip_address, :string
      add :user_agent, :string
      add :details, :map, default: %{}
      add :severity, :string, null: false

      timestamps()
    end

    create index(:billing_audit_logs, [:customer_id])
    create index(:billing_audit_logs, [:event_type])
    create index(:billing_audit_logs, [:action])
    create index(:billing_audit_logs, [:inserted_at])
  end
end