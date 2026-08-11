defmodule Prismatic.Repo.Migrations.CreateHawkeyeWorkspaceSubscriptions do
  @moduledoc """
  Create hawkeye_workspace_subscriptions table for TASK F.3 - provider-agnostic subscription management.

  This table tracks subscriptions for HAWKEYE workspaces across multiple payment providers
  (Stripe, Dodo, etc.) without interfering with existing PrismaticWeb.Billing.Subscription.

  SAFETY RULES (TASK F.3):
  - Stripe subscriptions MUST remain untouched
  - Allows Stripe + Dodo coexistence
  - Dodo subscriptions govern Hawkeye entitlements only
  - All operations are idempotent
  """
  use Ecto.Migration

  def change do
    create table(:hawkeye_workspace_subscriptions, primary_key: false) do
      add(:id, :binary_id, primary_key: true)

      # Core identification
      add(:workspace_id, :binary_id, null: false)
      add(:provider, :string, size: 50, null: false)
      add(:plan, :string, size: 50, null: false)
      add(:status, :string, size: 50, null: false)

      # Provider-specific IDs (flexible)
      add(:provider_customer_id, :string, null: false)
      add(:provider_subscription_id, :string, null: false)
      add(:provider_price_id, :string)

      # Billing periods
      add(:current_period_start, :utc_datetime)
      add(:current_period_end, :utc_datetime)
      add(:trial_start, :utc_datetime)
      add(:trial_end, :utc_datetime)

      # Cancellation management (TASK F.4)
      add(:cancel_at_period_end, :boolean, default: false, null: false)
      add(:canceled_at, :utc_datetime)
      add(:cancellation_reason, :text)

      # Pricing info
      add(:amount_cents, :integer)
      add(:currency, :string, size: 3, default: "usd")

      # Provider-specific metadata (JSON for flexibility)
      add(:provider_data, :map)

      # Audit fields
      add(:created_via, :string, size: 50)
      add(:last_synced_at, :utc_datetime)

      timestamps(type: :utc_datetime)
    end

    # Unique constraints for TASK F.3 safety
    create(
      unique_index(:hawkeye_workspace_subscriptions, [:workspace_id, :provider],
        name: :hawkeye_workspace_subscriptions_workspace_provider_unique,
        comment: "Ensures workspace can have only one subscription per provider"
      )
    )

    create(
      unique_index(:hawkeye_workspace_subscriptions, [:provider_subscription_id],
        name: :hawkeye_workspace_subscriptions_provider_subscription_id_unique,
        comment: "Ensures provider subscription ID is globally unique"
      )
    )

    # Performance indexes
    create(index(:hawkeye_workspace_subscriptions, [:workspace_id]))
    create(index(:hawkeye_workspace_subscriptions, [:provider]))
    create(index(:hawkeye_workspace_subscriptions, [:status]))
    create(index(:hawkeye_workspace_subscriptions, [:plan]))

    # Composite index for active subscription lookup
    create(index(:hawkeye_workspace_subscriptions, [:workspace_id, :status]))
    create(index(:hawkeye_workspace_subscriptions, [:provider, :status]))

    # Check constraints for TASK F.3 validation
    create(
      constraint(:hawkeye_workspace_subscriptions, :valid_provider,
        check: "provider IN ('stripe', 'dodo')"
      )
    )

    create(
      constraint(:hawkeye_workspace_subscriptions, :valid_plan,
        check: "plan IN ('starter', 'pro', 'business', 'enterprise')"
      )
    )

    create(
      constraint(:hawkeye_workspace_subscriptions, :valid_status,
        check: "status IN ('active', 'canceled', 'past_due', 'trialing', 'incomplete', 'unpaid')"
      )
    )

    create(
      constraint(:hawkeye_workspace_subscriptions, :valid_created_via,
        check: "created_via IN ('webhook', 'success_callback', 'admin')"
      )
    )

    create(
      constraint(:hawkeye_workspace_subscriptions, :valid_amount,
        check: "amount_cents IS NULL OR amount_cents >= 0"
      )
    )

    # Period consistency constraints
    create(
      constraint(:hawkeye_workspace_subscriptions, :valid_period,
        check:
          "current_period_start IS NULL OR current_period_end IS NULL OR current_period_start < current_period_end"
      )
    )

    create(
      constraint(:hawkeye_workspace_subscriptions, :valid_trial,
        check: "trial_start IS NULL OR trial_end IS NULL OR trial_start < trial_end"
      )
    )
  end
end
