defmodule Sparkline.Repo.Migrations.CreateBillingTables do
  use Ecto.Migration

  def change do
    # Subscriptions table
    create table(:subscriptions, primary_key: false) do
      add :id, :binary_id, primary_key: true

      add :workspace_id, references(:workspaces, type: :binary_id, on_delete: :delete_all),
        null: false

      # Provider's subscription ID
      add :external_id, :string
      add :plan_id, :string, null: false
      add :status, :string, null: false
      add :trial_ends_at, :utc_datetime
      add :current_period_start, :utc_datetime
      add :current_period_end, :utc_datetime
      add :canceled_at, :utc_datetime
      add :cancel_at_period_end, :boolean, default: false
      add :amount, :decimal
      add :currency, :string, default: "USD"
      add :interval, :string
      add :interval_count, :integer, default: 1
      add :metadata, :map, default: %{}

      timestamps(type: :utc_datetime_usec)
    end

    create index(:subscriptions, [:workspace_id])
    create index(:subscriptions, [:external_id])
    create index(:subscriptions, [:status])
    create index(:subscriptions, [:current_period_end])

    # Usage events table
    create table(:usage_events, primary_key: false) do
      add :id, :binary_id, primary_key: true

      add :workspace_id, references(:workspaces, type: :binary_id, on_delete: :delete_all),
        null: false

      add :subscription_id, references(:subscriptions, type: :binary_id, on_delete: :nilify_all)
      add :event_type, :string, null: false
      add :quantity, :integer, default: 1, null: false
      add :unit_cost, :decimal
      add :timestamp, :utc_datetime, null: false
      add :metadata, :map, default: %{}

      # Tracking information
      add :user_id, :binary_id
      add :api_key_id, :binary_id
      add :ip_address, :string
      add :user_agent, :text
      add :request_id, :string

      timestamps(type: :utc_datetime_usec, updated_at: false)
    end

    create index(:usage_events, [:workspace_id, :timestamp])
    create index(:usage_events, [:workspace_id, :event_type, :timestamp])
    create index(:usage_events, [:subscription_id])
    create index(:usage_events, [:timestamp])

    # Payment methods table
    create table(:payment_methods, primary_key: false) do
      add :id, :binary_id, primary_key: true

      add :workspace_id, references(:workspaces, type: :binary_id, on_delete: :delete_all),
        null: false

      # Provider's payment method ID
      add :external_id, :string
      # card, bank_account, etc.
      add :type, :string, null: false
      add :is_default, :boolean, default: false
      # active, requires_action, processing, canceled
      add :status, :string, null: false

      # Card details (masked)
      add :card_brand, :string
      add :card_last4, :string
      add :card_exp_month, :integer
      add :card_exp_year, :integer
      add :card_fingerprint, :string

      # Bank account details (masked)
      add :bank_name, :string
      add :bank_last4, :string
      add :bank_routing_number, :string

      # Billing address
      add :billing_name, :string
      add :billing_email, :string
      add :billing_phone, :string
      add :billing_address, :map, default: %{}

      add :metadata, :map, default: %{}

      timestamps(type: :utc_datetime_usec)
    end

    create index(:payment_methods, [:workspace_id])
    create index(:payment_methods, [:external_id])

    create unique_index(:payment_methods, [:workspace_id, :is_default],
             where: "is_default = true"
           )

    # Invoices table
    create table(:invoices, primary_key: false) do
      add :id, :binary_id, primary_key: true

      add :workspace_id, references(:workspaces, type: :binary_id, on_delete: :delete_all),
        null: false

      add :subscription_id, references(:subscriptions, type: :binary_id, on_delete: :nilify_all)
      # Provider's invoice ID
      add :external_id, :string
      add :invoice_number, :string
      # draft, open, paid, void, uncollectible
      add :status, :string, null: false
      add :amount_due, :decimal, null: false
      add :amount_paid, :decimal
      add :amount_remaining, :decimal
      add :currency, :string, default: "USD", null: false

      # Dates
      add :period_start, :utc_datetime
      add :period_end, :utc_datetime
      add :due_date, :utc_datetime
      add :paid_at, :utc_datetime
      add :voided_at, :utc_datetime

      # Payment details
      add :payment_intent_id, :string
      add :charge_id, :string
      add :payment_method_id, :binary_id

      # Line items stored as JSON
      add :line_items, {:array, :map}, default: []
      add :tax_amounts, {:array, :map}, default: []
      add :discounts, {:array, :map}, default: []

      # PDF and receipt
      add :pdf_url, :text
      add :receipt_url, :text
      add :hosted_invoice_url, :text

      add :metadata, :map, default: %{}

      timestamps(type: :utc_datetime_usec)
    end

    create index(:invoices, [:workspace_id])
    create index(:invoices, [:subscription_id])
    create index(:invoices, [:external_id])
    create index(:invoices, [:status])
    create index(:invoices, [:due_date])
    create unique_index(:invoices, [:invoice_number])

    # Billing audit trail table
    create table(:billing_audits, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :workspace_id, references(:workspaces, type: :binary_id, on_delete: :delete_all)
      add :event_type, :string, null: false
      add :timestamp, :utc_datetime, null: false
      add :details, :map, default: %{}
      add :metadata, :map, default: %{}

      # Actor information
      add :user_id, :binary_id
      add :api_key_id, :binary_id
      add :system_initiated, :boolean, default: false

      timestamps(type: :utc_datetime_usec, updated_at: false)
    end

    create index(:billing_audits, [:workspace_id, :timestamp])
    create index(:billing_audits, [:event_type, :timestamp])
    create index(:billing_audits, [:timestamp])
  end
end
