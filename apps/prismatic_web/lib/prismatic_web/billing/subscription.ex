defmodule PrismaticWeb.Billing.Subscription do
  @moduledoc """
  Subscription schema for managing user subscriptions and billing.

  Tracks Stripe subscription information, trial periods, feature limits,
  and subscription lifecycle states.
  """

  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "subscriptions" do
    belongs_to(:tenant, PrismaticWeb.Tenants.Tenant)
    belongs_to(:user, PrismaticWeb.Accounts.User)
    belongs_to(:customer, PrismaticWeb.Billing.Customer)

    # Stripe references
    field(:stripe_customer_id, :string)
    field(:stripe_subscription_id, :string)
    field(:stripe_price_id, :string)
    field(:stripe_invoice_id, :string)

    # Subscription configuration
    field(:tier, :string)
    field(:status, :string)
    field(:billing_interval, :string)

    # Trial management
    field(:trial_start, :utc_datetime)
    field(:trial_end, :utc_datetime)
    field(:trial_extended_days, :integer)
    field(:current_period_start, :utc_datetime)
    field(:current_period_end, :utc_datetime)
    field(:billing_cycle_anchor, :utc_datetime)

    # Cancellation management
    field(:cancel_at_period_end, :boolean)
    field(:canceled_at, :utc_datetime)
    field(:cancellation_reason, :string)
    field(:cancellation_feedback, :map)

    # Payment methods
    field(:default_payment_method_id, :string)
    field(:payment_method_type, :string)

    # Feature limits (denormalized for fast access)
    field(:max_users, :integer)
    field(:max_investigations, :integer)
    field(:max_storage_bytes, :integer)
    field(:api_rate_limit_per_hour, :integer)

    # Current usage tracking
    field(:current_users, :integer)
    field(:current_investigations, :integer)
    field(:current_storage_bytes, :integer)
    field(:current_api_calls_today, :integer)

    # Metered billing
    field(:metered_users_total, :integer)
    field(:metered_storage_gb_months, :decimal)
    field(:metered_api_calls_total, :integer)
    field(:last_metered_at, :utc_datetime)

    # Pricing
    field(:amount_cents, :integer)
    field(:currency, :string)
    field(:discount_percent, :decimal)
    field(:discount_code, :string)
    field(:tax_percent, :decimal)
    field(:total_amount_cents, :integer)

    # Additional metadata
    field(:metadata, :map)
    field(:settings, :map)

    # Audit fields
    field(:created_by_id, :binary_id)
    field(:updated_by_id, :binary_id)

    timestamps()
  end

  @type t :: %__MODULE__{
          id: binary() | nil,
          tenant_id: binary() | nil,
          user_id: binary() | nil,
          customer_id: binary() | nil,
          stripe_customer_id: String.t() | nil,
          stripe_subscription_id: String.t() | nil,
          stripe_price_id: String.t() | nil,
          stripe_invoice_id: String.t() | nil,
          tier: String.t() | nil,
          status: String.t() | nil,
          billing_interval: String.t() | nil,
          trial_start: DateTime.t() | nil,
          trial_end: DateTime.t() | nil,
          trial_extended_days: integer() | nil,
          current_period_start: DateTime.t() | nil,
          current_period_end: DateTime.t() | nil,
          billing_cycle_anchor: DateTime.t() | nil,
          cancel_at_period_end: boolean() | nil,
          canceled_at: DateTime.t() | nil,
          cancellation_reason: String.t() | nil,
          cancellation_feedback: map() | nil,
          default_payment_method_id: String.t() | nil,
          payment_method_type: String.t() | nil,
          max_users: integer() | nil,
          max_investigations: integer() | nil,
          max_storage_bytes: integer() | nil,
          api_rate_limit_per_hour: integer() | nil,
          current_users: integer() | nil,
          current_investigations: integer() | nil,
          current_storage_bytes: integer() | nil,
          current_api_calls_today: integer() | nil,
          metered_users_total: integer() | nil,
          metered_storage_gb_months: Decimal.t() | nil,
          metered_api_calls_total: integer() | nil,
          last_metered_at: DateTime.t() | nil,
          amount_cents: integer() | nil,
          currency: String.t() | nil,
          discount_percent: Decimal.t() | nil,
          discount_code: String.t() | nil,
          tax_percent: Decimal.t() | nil,
          total_amount_cents: integer() | nil,
          metadata: map() | nil,
          settings: map() | nil,
          created_by_id: binary() | nil,
          updated_by_id: binary() | nil,
          tenant: term(),
          user: term(),
          customer: term(),
          inserted_at: NaiveDateTime.t() | nil,
          updated_at: NaiveDateTime.t() | nil
        }

  @tiers ["starter", "professional", "enterprise"]
  @statuses ["trialing", "active", "past_due", "canceled", "unpaid", "incomplete", "incomplete_expired"]
  @intervals ["monthly", "annual"]

  @doc """
  Creates a changeset for a new subscription.
  """
  @spec create_changeset(term(), term()) :: {:ok, term()} | {:error, term()}
  def create_changeset(subscription, attrs) do
    changeset(subscription, attrs)
  end

  @doc """
  Updates a changeset for an existing subscription.
  """
  @spec update_changeset(term(), term()) :: {:ok, term()} | {:error, term()}
  def update_changeset(subscription, attrs) do
    changeset(subscription, attrs)
  end

  @doc """
  Creates a changeset for a new subscription.
  """
  @spec changeset(term(), term()) :: term()
  def changeset(subscription, attrs) do
    subscription
    |> cast(attrs, [
      :tenant_id,
      :user_id,
      :customer_id,
      :stripe_customer_id,
      :stripe_subscription_id,
      :stripe_price_id,
      :stripe_invoice_id,
      :tier,
      :status,
      :billing_interval,
      :trial_start,
      :trial_end,
      :trial_extended_days,
      :current_period_start,
      :current_period_end,
      :billing_cycle_anchor,
      :cancel_at_period_end,
      :canceled_at,
      :cancellation_reason,
      :cancellation_feedback,
      :default_payment_method_id,
      :payment_method_type,
      :max_users,
      :max_investigations,
      :max_storage_bytes,
      :api_rate_limit_per_hour,
      :current_users,
      :current_investigations,
      :current_storage_bytes,
      :current_api_calls_today,
      :metered_users_total,
      :metered_storage_gb_months,
      :metered_api_calls_total,
      :last_metered_at,
      :amount_cents,
      :currency,
      :discount_percent,
      :discount_code,
      :tax_percent,
      :total_amount_cents,
      :metadata,
      :settings,
      :created_by_id,
      :updated_by_id
    ])
    |> validate_required([
      :stripe_customer_id,
      :stripe_subscription_id,
      :stripe_price_id,
      :tier,
      :status,
      :billing_interval,
      :current_period_start,
      :current_period_end,
      :max_users,
      :max_investigations,
      :max_storage_bytes,
      :api_rate_limit_per_hour,
      :amount_cents,
      :currency
    ])
    |> validate_inclusion(:tier, @tiers)
    |> validate_inclusion(:status, @statuses)
    |> validate_inclusion(:billing_interval, @intervals)
    |> validate_number(:max_investigations, greater_than_or_equal_to: 0)
    |> validate_number(:max_users, greater_than_or_equal_to: 1)
    |> validate_number(:api_rate_limit_per_hour, greater_than_or_equal_to: 0)
    |> validate_number(:amount_cents, greater_than_or_equal_to: 0)
    |> unique_constraint(:tenant_id, name: :subscriptions_tenant_id_unique)
    |> unique_constraint(:stripe_customer_id, name: :subscriptions_stripe_customer_id_unique)
    |> unique_constraint(:stripe_subscription_id, name: :subscriptions_stripe_subscription_id_unique)
    |> foreign_key_constraint(:tenant_id)
    |> foreign_key_constraint(:user_id)
    |> foreign_key_constraint(:customer_id)
    |> check_constraint(:max_users, name: :positive_quotas)
    |> apply_tier_limits()
  end

  @doc """
  Returns feature limits for a given tier.
  """
  @spec tier_limits(term()) :: term()
  def tier_limits("starter") do
    %{
      investigations: 50,
      users: 1,
      api: false,
      # Set to 1 to satisfy positive_quotas constraint (DB requires > 0)
      api_calls_per_day: 1
    }
  end

  @spec tier_limits(term()) :: term()
  def tier_limits("professional") do
    %{
      investigations: 500,
      users: 5,
      api: true,
      api_calls_per_day: 1000
    }
  end

  @spec tier_limits(term()) :: term()
  def tier_limits("enterprise") do
    %{
      investigations: :unlimited,
      users: :unlimited,
      api: true,
      api_calls_per_day: :unlimited
    }
  end

  @spec tier_limits(term()) :: term()
  def tier_limits(_invalid_tier) do
    # Default to starter tier for invalid tiers
    tier_limits("starter")
  end

  @doc """
  Returns comprehensive tier configuration including pricing, features, and limits.
  """
  @spec tier_config(term()) :: term()
  def tier_config("starter") do
    %{
      name: "Starter",
      # $29/month
      price_cents: 2900,
      features: %{
        investigations: 50,
        users: 1,
        api_access: false,
        api_calls_per_day: 0,
        advanced_reports: false,
        multi_user: false,
        support: "Community"
      },
      display_price: "$29",
      billing_interval: "monthly"
    }
  end

  @spec tier_config(term()) :: term()
  def tier_config("professional") do
    %{
      name: "Professional",
      # $99/month
      price_cents: 9900,
      features: %{
        investigations: 500,
        users: 5,
        api_access: true,
        api_calls_per_day: 1000,
        advanced_reports: true,
        multi_user: true,
        support: "Email + Priority"
      },
      display_price: "$99",
      billing_interval: "monthly"
    }
  end

  @spec tier_config(term()) :: term()
  def tier_config("enterprise") do
    %{
      name: "Enterprise",
      # $299/month
      price_cents: 29_900,
      features: %{
        investigations: :unlimited,
        users: :unlimited,
        api_access: true,
        api_calls_per_day: :unlimited,
        advanced_reports: true,
        multi_user: true,
        support: "Phone + Dedicated Success Manager"
      },
      display_price: "$299",
      billing_interval: "monthly"
    }
  end

  def tier_config(_), do: tier_config("starter")

  @doc """
  Checks if a subscription is active (trialing or active status).
  """
  def active?(%__MODULE__{status: status}) when status in ["trialing", "active"], do: true
  def active?(_), do: false

  @doc """
  Checks if a subscription is in trial period.
  """
  def in_trial?(%__MODULE__{status: "trialing"}), do: true
  def in_trial?(_), do: false

  @doc """
  Checks if a subscription has expired.
  """
  def expired?(%__MODULE__{status: status}) when status in ["canceled", "unpaid", "incomplete_expired"], do: true
  def expired?(_), do: false

  @doc """
  Checks if a subscription requires payment attention.
  """
  def needs_payment_attention?(%__MODULE__{status: status}) when status in ["past_due", "incomplete"], do: true
  def needs_payment_attention?(_), do: false

  @doc """
  Returns the number of days remaining in trial.
  Returns 0 if not in trial or trial has expired.
  """
  @spec trial_days_remaining(t()) :: integer()
  def trial_days_remaining(%__MODULE__{status: "trialing", trial_end: trial_end}) when not is_nil(trial_end) do
    now = DateTime.truncate(DateTime.utc_now(), :second)

    case DateTime.compare(trial_end, now) do
      :gt ->
        DateTime.diff(trial_end, now, :day)

      _ ->
        0
    end
  end

  def trial_days_remaining(_), do: 0

  # Private functions

  defp apply_tier_limits(changeset) do
    case get_change(changeset, :tier) do
      nil ->
        changeset

      tier ->
        limits = tier_limits(tier)

        changeset
        |> put_change(:max_investigations, normalize_limit(limits.investigations))
        |> put_change(:max_users, normalize_limit(limits.users))
        |> put_change(:api_rate_limit_per_hour, convert_daily_to_hourly(limits.api_calls_per_day))
    end
  end

  defp convert_daily_to_hourly(:unlimited), do: 999_999
  # Minimum 1 to satisfy positive_quotas constraint
  defp convert_daily_to_hourly(daily_limit) when is_integer(daily_limit) and daily_limit > 0 do
    max(1, div(daily_limit, 24))
  end

  defp normalize_limit(:unlimited), do: 999_999
  defp normalize_limit(value) when is_integer(value), do: value
end
