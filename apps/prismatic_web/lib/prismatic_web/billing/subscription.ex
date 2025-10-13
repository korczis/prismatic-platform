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
    belongs_to(:user, PrismaticWeb.Accounts.User)

    # Stripe references
    field(:stripe_customer_id, :string)
    field(:stripe_subscription_id, :string)
    field(:stripe_price_id, :string)

    # Subscription configuration
    field(:tier, :string)
    field(:status, :string)
    field(:billing_interval, :string)

    # Trial and billing periods
    field(:trial_end, :utc_datetime)
    field(:current_period_start, :utc_datetime)
    field(:current_period_end, :utc_datetime)

    # Feature limits (denormalized for fast access)
    field(:investigations_limit, :integer)
    field(:users_limit, :integer)
    field(:api_enabled, :boolean)
    field(:api_calls_per_day, :integer)

    # Additional metadata
    field(:metadata, :map)

    timestamps()
  end

  @tiers ["starter", "professional", "enterprise"]
  @statuses ["trialing", "active", "past_due", "canceled", "unpaid", "incomplete", "incomplete_expired"]
  @intervals ["monthly", "annual"]

  @doc """
  Creates a changeset for a new subscription.
  """
  def changeset(subscription, attrs) do
    subscription
    |> cast(attrs, [
      :user_id,
      :stripe_customer_id,
      :stripe_subscription_id,
      :stripe_price_id,
      :tier,
      :status,
      :billing_interval,
      :trial_end,
      :current_period_start,
      :current_period_end,
      :investigations_limit,
      :users_limit,
      :api_enabled,
      :api_calls_per_day,
      :metadata
    ])
    |> validate_required([
      :user_id,
      :stripe_customer_id,
      :stripe_subscription_id,
      :stripe_price_id,
      :tier,
      :status,
      :billing_interval,
      :current_period_start,
      :current_period_end
    ])
    |> validate_inclusion(:tier, @tiers)
    |> validate_inclusion(:status, @statuses)
    |> validate_inclusion(:billing_interval, @intervals)
    |> validate_number(:investigations_limit, greater_than_or_equal_to: 0)
    |> validate_number(:users_limit, greater_than_or_equal_to: 1)
    |> validate_number(:api_calls_per_day, greater_than_or_equal_to: 0)
    |> unique_constraint(:user_id)
    |> unique_constraint(:stripe_customer_id)
    |> unique_constraint(:stripe_subscription_id)
    |> apply_tier_limits()
  end

  @doc """
  Returns feature limits for a given tier.
  """
  def tier_limits("starter") do
    %{
      investigations: 50,
      users: 1,
      api: false,
      api_calls_per_day: 0
    }
  end

  def tier_limits("professional") do
    %{
      investigations: 500,
      users: 5,
      api: true,
      api_calls_per_day: 1000
    }
  end

  def tier_limits("enterprise") do
    %{
      investigations: :unlimited,
      users: :unlimited,
      api: true,
      api_calls_per_day: :unlimited
    }
  end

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
  def trial_days_remaining(%__MODULE__{status: "trialing", trial_end: trial_end}) when not is_nil(trial_end) do
    now = DateTime.utc_now()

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
        |> put_change(:investigations_limit, normalize_limit(limits.investigations))
        |> put_change(:users_limit, normalize_limit(limits.users))
        |> put_change(:api_enabled, limits.api)
        |> put_change(:api_calls_per_day, normalize_limit(limits.api_calls_per_day))
    end
  end

  defp normalize_limit(:unlimited), do: -1
  defp normalize_limit(value) when is_integer(value), do: value
end
