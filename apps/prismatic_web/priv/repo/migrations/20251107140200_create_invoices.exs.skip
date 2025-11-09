defmodule PrismaticWeb.Repo.Migrations.CreateInvoices do
  use Ecto.Migration

  def change do
    create table(:invoices, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :tenant_id, references(:tenants, type: :binary_id, on_delete: :delete_all)
      add :subscription_id, references(:subscriptions, type: :binary_id, on_delete: :nilify_all)

      # Stripe integration
      add :stripe_invoice_id, :string, null: false
      add :stripe_customer_id, :string
      add :stripe_subscription_id, :string
      add :stripe_payment_intent_id, :string

      # Invoice details
      add :invoice_number, :string
      add :status, :string, null: false
      add :invoice_pdf_url, :text
      add :hosted_invoice_url, :text

      # Dates
      add :invoice_date, :utc_datetime, null: false
      add :due_date, :utc_datetime
      add :paid_at, :utc_datetime
      add :voided_at, :utc_datetime

      # Period covered
      add :period_start, :utc_datetime
      add :period_end, :utc_datetime

      # Amounts (in cents)
      add :subtotal_cents, :integer, default: 0
      add :tax_cents, :integer, default: 0
      add :discount_cents, :integer, default: 0
      add :total_cents, :integer, null: false
      add :amount_paid_cents, :integer, default: 0
      add :amount_due_cents, :integer
      add :amount_remaining_cents, :integer
      add :currency, :string, default: "USD"

      # Tax details
      add :tax_percent, :decimal, precision: 5, scale: 2
      add :tax_id, :string
      add :tax_exempt, :boolean, default: false

      # Discount details
      add :discount_code, :string
      add :discount_percent, :decimal, precision: 5, scale: 2

      # Line items (stored as JSON)
      add :line_items, :map, default: "{}"

      # Payment tracking
      add :payment_attempts, :integer, default: 0
      add :last_payment_attempt, :utc_datetime
      add :next_payment_attempt, :utc_datetime
      add :payment_error_message, :text

      # Dunning management
      add :dunning_level, :integer, default: 0
      add :dunning_emails_sent, :integer, default: 0
      add :last_dunning_email_sent_at, :utc_datetime

      # Metadata
      add :metadata, :map, default: "{}"
      add :notes, :text

      timestamps(type: :utc_datetime)
    end

    # Indexes for performance
    create unique_index(:invoices, [:stripe_invoice_id])
    create index(:invoices, [:tenant_id])
    create index(:invoices, [:subscription_id])
    create index(:invoices, [:stripe_customer_id])
    create index(:invoices, [:status])
    create index(:invoices, [:invoice_date])
    create index(:invoices, [:due_date])
    create index(:invoices, [:paid_at])
    create index(:invoices, [:period_start, :period_end])
    create index(:invoices, [:dunning_level])
  end
end
