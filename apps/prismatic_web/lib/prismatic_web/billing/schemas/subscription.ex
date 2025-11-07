defmodule PrismaticWeb.Billing.Schemas.Subscription do
  @moduledoc """
  Enhanced subscription schema for production billing system.

  Tracks:
  - Stripe subscription integration
  - Trial management
  - Usage-based metering
  - Financial tracking
  - Subscription lifecycle

  Annual-only pricing model supporting $18M-$36M ARR scaling.
  """

  use Ecto.Schema

  import Ecto.Changeset

  # TODO(PLAT-3001): Uncomment associations when schemas are created [priority:high, billing]
  # alias PrismaticWeb.Billing.Schemas.{BillingEvent, Invoice, PaymentMethod, UsageRecord}
  alias PrismaticWeb.Tenants.Tenant

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @tiers [:starter, :professional, :enterprise]
  @statuses [
    :trialing,
    :active,
    :past_due,
    :unpaid,
    :canceled,
    :incomplete,
    :incomplete_expired,
    :paused
  ]
  @billing_intervals [:annual]

  schema "subscriptions" do
    belongs_to(:tenant, Tenant)

    # Stripe integration
    field(:stripe_customer_id, :string)
    field(:stripe_subscription_id, :string)
    field(:stripe_price_id, :string)
    field(:stripe_invoice_id, :string)

    # Subscription configuration
    field(:tier, Ecto.Enum, values: @tiers)
    field(:billing_interval, Ecto.Enum, values: @billing_intervals, default: :annual)
    field(:status, Ecto.Enum, values: @statuses, default: :trialing)

    # Trial management
    field(:trial_start, :utc_datetime)
    field(:trial_end, :utc_datetime)
    field(:trial_extended_days, :integer, default: 0)

    # Billing periods
    field(:current_period_start, :utc_datetime)
    field(:current_period_end, :utc_datetime)
    field(:billing_cycle_anchor, :utc_datetime)

    # Cancellation management
    field(:cancel_at_period_end, :boolean, default: false)
    field(:canceled_at, :utc_datetime)
    field(:cancellation_reason, :string)
    field(:cancellation_feedback, :map)

    # Payment method
    field(:default_payment_method_id, :string)
    field(:payment_method_type, :string)

    # Feature limits (cached from tier)
    field(:max_users, :integer)
    field(:max_investigations, :integer)
    field(:max_storage_bytes, :integer)
    field(:api_rate_limit_per_hour, :integer)

    # Current usage (updated daily)
    field(:current_users, :integer, default: 0)
    field(:current_investigations, :integer, default: 0)
    field(:current_storage_bytes, :integer, default: 0)
    field(:current_api_calls_today, :integer, default: 0)

    # Usage metering (for overage billing)
    field(:metered_users_total, :integer, default: 0)
    field(:metered_storage_gb_months, :decimal, default: Decimal.new("0"))
    field(:metered_api_calls_total, :integer, default: 0)
    field(:last_metered_at, :utc_datetime)

    # Financial tracking
    field(:amount_cents, :integer)
    field(:currency, :string, default: "USD")
    field(:discount_percent, :decimal)
    field(:discount_code, :string)
    field(:tax_percent, :decimal)
    field(:total_amount_cents, :integer)

    # Metadata and settings
    field(:metadata, :map, default: %{})
    field(:settings, :map, default: %{})

    # Audit fields
    field(:created_by_id, :binary_id)
    field(:updated_by_id, :binary_id)

    # TODO(PLAT-3001): Uncomment associations when schemas are created [priority:high, billing]
    # Associations
    # has_many(:billing_events, BillingEvent)
    # has_many(:usage_records, UsageRecord)
    # has_many(:invoices, Invoice)
    # has_many(:payment_methods, PaymentMethod)

    timestamps(type: :utc_datetime)
  end

  @doc """
  Tier quotas and pricing.

  Annual pricing model: Starter ($20K), Professional ($35K), Enterprise ($50K)
  """
  def tier_config(:starter) do
    %{
      annual_price_cents: 2_000_000,
      max_users: 5,
      max_investigations: 100,
      max_storage_bytes: 1 * 1024 * 1024 * 1024,
      api_rate_limit_per_hour: 1000,
      features: %{
        advanced_search: false,
        api_access: false,
        sso: false,
        custom_branding: false,
        webhooks: false,
        advanced_analytics: false,
        audit_logs: true
      }
    }
  end

  def tier_config(:professional) do
    %{
      annual_price_cents: 3_500_000,
      max_users: 25,
      max_investigations: 1000,
      max_storage_bytes: 10 * 1024 * 1024 * 1024,
      api_rate_limit_per_hour: 10_000,
      features: %{
        advanced_search: true,
        api_access: true,
        sso: false,
        custom_branding: true,
        webhooks: true,
        advanced_analytics: true,
        audit_logs: true
      }
    }
  end

  def tier_config(:enterprise) do
    %{
      annual_price_cents: 5_000_000,
      max_users: 999_999,
      max_investigations: 999_999,
      max_storage_bytes: 100 * 1024 * 1024 * 1024,
      api_rate_limit_per_hour: 100_000,
      features: %{
        advanced_search: true,
        api_access: true,
        sso: true,
        custom_branding: true,
        webhooks: true,
        advanced_analytics: true,
        audit_logs: true
      }
    }
  end

  @doc """
  Changeset for creating a new subscription.
  """
  def create_changeset(subscription, attrs) do
    subscription
    |> cast(attrs, [
      :tenant_id,
      :stripe_customer_id,
      :stripe_subscription_id,
      :stripe_price_id,
      :tier,
      :status,
      :trial_start,
      :trial_end,
      :current_period_start,
      :current_period_end,
      :billing_cycle_anchor,
      :amount_cents,
      :currency,
      :created_by_id
    ])
    |> validate_required([
      :tenant_id,
      :stripe_customer_id,
      :stripe_subscription_id,
      :stripe_price_id,
      :tier,
      :current_period_start,
      :current_period_end,
      :amount_cents
    ])
    |> validate_inclusion(:tier, @tiers)
    |> validate_inclusion(:status, @statuses)
    |> validate_number(:amount_cents, greater_than: 0)
    |> apply_tier_quotas()
    |> unique_constraint(:tenant_id)
    |> unique_constraint(:stripe_customer_id)
    |> unique_constraint(:stripe_subscription_id)
  end

  @doc """
  Changeset for updating subscription details.
  """
  def update_changeset(subscription, attrs) do
    subscription
    |> cast(attrs, [
      :status,
      :trial_end,
      :current_period_start,
      :current_period_end,
      :cancel_at_period_end,
      :canceled_at,
      :cancellation_reason,
      :cancellation_feedback,
      :default_payment_method_id,
      :payment_method_type,
      :discount_percent,
      :discount_code,
      :tax_percent,
      :total_amount_cents,
      :metadata,
      :settings,
      :updated_by_id
    ])
    |> validate_inclusion(:status, @statuses)
  end

  @doc """
  Changeset for usage tracking updates.
  """
  def usage_changeset(subscription, attrs) do
    subscription
    |> cast(attrs, [
      :current_users,
      :current_investigations,
      :current_storage_bytes,
      :current_api_calls_today,
      :metered_users_total,
      :metered_storage_gb_months,
      :metered_api_calls_total,
      :last_metered_at
    ])
    |> validate_number(:current_users, greater_than_or_equal_to: 0)
    |> validate_number(:current_investigations, greater_than_or_equal_to: 0)
    |> validate_number(:current_storage_bytes, greater_than_or_equal_to: 0)
  end

  @doc """
  Changeset for tier changes (upgrade/downgrade).
  """
  def tier_changeset(subscription, new_tier) when new_tier in @tiers do
    subscription
    |> change()
    |> put_change(:tier, new_tier)
    |> apply_tier_quotas()
  end

  @doc """
  Checks if subscription is active (can use platform).
  """
  def active?(%__MODULE__{status: status}) when status in [:trialing, :active], do: true
  def active?(_), do: false

  @doc """
  Checks if subscription is in trial period.
  """
  def in_trial?(%__MODULE__{status: :trialing}), do: true
  def in_trial?(_), do: false

  @doc """
  Checks if trial has expired.
  """
  def trial_expired?(%__MODULE__{status: :trialing, trial_end: trial_end}) when not is_nil(trial_end) do
    DateTime.after?(DateTime.utc_now(), trial_end)
  end

  def trial_expired?(_), do: false

  @doc """
  Days remaining in trial period.
  """
  def trial_days_remaining(%__MODULE__{status: :trialing, trial_end: trial_end}) when not is_nil(trial_end) do
    case DateTime.compare(trial_end, DateTime.utc_now()) do
      :gt -> DateTime.diff(trial_end, DateTime.utc_now(), :day)
      _ -> 0
    end
  end

  def trial_days_remaining(_), do: 0

  @doc """
  Checks if subscription needs payment attention.
  """
  def needs_payment_attention?(%__MODULE__{status: status}) when status in [:past_due, :incomplete], do: true

  def needs_payment_attention?(_), do: false

  @doc """
  Calculate overages for usage-based billing.

  Returns map of overage types and quantities.
  """
  def calculate_overages(%__MODULE__{} = subscription) do
    []
    |> maybe_add_user_overage(subscription)
    |> maybe_add_storage_overage(subscription)
    |> maybe_add_api_call_overage(subscription)
    |> Map.new()
  end

  defp maybe_add_user_overage(overages, subscription) do
    if subscription.current_users > subscription.max_users do
      [{:users, subscription.current_users - subscription.max_users} | overages]
    else
      overages
    end
  end

  defp maybe_add_storage_overage(overages, subscription) do
    storage_gb = subscription.current_storage_bytes / (1024 * 1024 * 1024)
    quota_gb = subscription.max_storage_bytes / (1024 * 1024 * 1024)

    if storage_gb > quota_gb do
      [{:storage_gb, storage_gb - quota_gb} | overages]
    else
      overages
    end
  end

  defp maybe_add_api_call_overage(overages, subscription) do
    api_quota_daily = subscription.api_rate_limit_per_hour * 24

    if subscription.current_api_calls_today > api_quota_daily do
      [{:api_calls, subscription.current_api_calls_today - api_quota_daily} | overages]
    else
      overages
    end
  end

  # Private functions

  defp apply_tier_quotas(changeset) do
    case get_field(changeset, :tier) do
      nil ->
        changeset

      tier ->
        config = tier_config(tier)

        changeset
        |> put_change(:max_users, config.max_users)
        |> put_change(:max_investigations, config.max_investigations)
        |> put_change(:max_storage_bytes, config.max_storage_bytes)
        |> put_change(:api_rate_limit_per_hour, config.api_rate_limit_per_hour)
        |> maybe_put_amount(config.annual_price_cents)
    end
  end

  defp maybe_put_amount(changeset, amount) do
    if get_change(changeset, :amount_cents) do
      changeset
    else
      put_change(changeset, :amount_cents, amount)
    end
  end
end
