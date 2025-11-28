defmodule PrismaticWeb.Repo.Migrations.CreateSubscriptions do
  @moduledoc false
  use Ecto.Migration

  def change do
    create_if_not_exists table(:subscriptions, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:user_id, references(:users, type: :binary_id, on_delete: :delete_all), null: false)

      # Stripe references
      add(:stripe_customer_id, :string, null: false)
      add(:stripe_subscription_id, :string, null: false)
      add(:stripe_price_id, :string, null: false)

      # Subscription details
      # "starter", "professional", "enterprise"
      add(:tier, :string, null: false)
      # "trialing", "active", "past_due", "canceled", "unpaid"
      add(:status, :string, null: false)
      # "monthly", "annual"
      add(:billing_interval, :string, null: false)

      # Trial management
      add(:trial_end, :utc_datetime)
      add(:current_period_start, :utc_datetime, null: false)
      add(:current_period_end, :utc_datetime, null: false)

      # Feature limits (denormalized for performance)
      add(:investigations_limit, :integer)
      add(:users_limit, :integer)
      add(:api_enabled, :boolean, default: false)
      add(:api_calls_per_day, :integer, default: 0)

      # Metadata for additional information
      add(:metadata, :map, default: %{})

      timestamps()
    end

    # Performance indexes
    create_if_not_exists(unique_index(:subscriptions, [:user_id]))
    create_if_not_exists(unique_index(:subscriptions, [:stripe_customer_id]))
    create_if_not_exists(unique_index(:subscriptions, [:stripe_subscription_id]))
    create_if_not_exists(index(:subscriptions, [:status]))
    create_if_not_exists(index(:subscriptions, [:tier]))
    create_if_not_exists(index(:subscriptions, [:current_period_end]))
    create_if_not_exists(index(:subscriptions, [:trial_end]))
  end
end
