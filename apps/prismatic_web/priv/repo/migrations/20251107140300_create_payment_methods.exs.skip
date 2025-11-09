defmodule PrismaticWeb.Repo.Migrations.CreatePaymentMethods do
  use Ecto.Migration

  def change do
    create table(:payment_methods, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :tenant_id, references(:tenants, type: :binary_id, on_delete: :delete_all), null: false

      # Stripe integration
      add :stripe_payment_method_id, :string, null: false
      add :stripe_customer_id, :string

      # Payment method type
      add :type, :string, null: false
      add :is_default, :boolean, default: false

      # Card details
      add :card_brand, :string
      add :card_last4, :string
      add :card_exp_month, :integer
      add :card_exp_year, :integer
      add :card_fingerprint, :string
      add :card_country, :string

      # Bank account details
      add :bank_account_last4, :string
      add :bank_name, :string
      add :bank_account_type, :string
      add :bank_routing_number, :string

      # Verification status
      add :verified, :boolean, default: false
      add :verification_method, :string
      add :verification_attempts, :integer, default: 0
      add :verified_at, :utc_datetime

      # Billing details
      add :billing_name, :string
      add :billing_email, :string
      add :billing_phone, :string
      add :billing_address_line1, :string
      add :billing_address_line2, :string
      add :billing_address_city, :string
      add :billing_address_state, :string
      add :billing_address_postal_code, :string
      add :billing_address_country, :string

      # Status tracking
      add :active, :boolean, default: true
      add :detached_at, :utc_datetime
      add :detachment_reason, :string

      # Expiration alerts
      add :expiration_alert_sent, :boolean, default: false
      add :expiration_alert_sent_at, :utc_datetime

      # Metadata
      add :metadata, :map, default: "{}"

      timestamps(type: :utc_datetime)
    end

    # Indexes for performance
    create unique_index(:payment_methods, [:stripe_payment_method_id])
    create index(:payment_methods, [:tenant_id])
    create index(:payment_methods, [:stripe_customer_id])
    create index(:payment_methods, [:type])
    create index(:payment_methods, [:is_default])
    create index(:payment_methods, [:active])
    create index(:payment_methods, [:card_exp_year, :card_exp_month])
    create index(:payment_methods, [:expiration_alert_sent])
  end
end
