defmodule Sparkline.Billing.Plan do
  @moduledoc """
  Plan entity struct for billing tiers.

  Represents available subscription plans with analysis quotas.
  Plans are designed around simple pay-per-use model.

  ## Fields

  - `:id` - Unique identifier for the plan
  - `:name` - Display name for the plan
  - `:tier` - Plan tier (`:basic`, `:standard`)
  - `:analysis_quota` - Number of analyses allowed per period
  - `:period` - Billing period (`:monthly`, `:yearly`)
  - `:price_cents` - Price in cents (integer for precision)
  - `:currency` - ISO 4217 currency code
  - `:features` - Map of feature flags and limits
  - `:status` - Plan availability status (`:active`, `:legacy`, `:discontinued`)

  ## Tier Structure

  - `:basic` - 6 analyses/month for $10
  - `:standard` - 25 analyses/month for $30

  ## Examples

      iex> plan = %Sparkline.Billing.Plan{
      ...>   id: "plan_basic",
      ...>   name: "Basic Plan",
      ...>   tier: :basic,
      ...>   analysis_quota: 6,
      ...>   period: :monthly,
      ...>   price_cents: 1000,
      ...>   currency: "USD"
      ...> }
      iex> plan.analysis_quota
      6
  """

  @type tier :: :basic | :standard
  @type period :: :monthly | :yearly
  @type status :: :active | :legacy | :discontinued

  @type t :: %__MODULE__{
          id: String.t() | nil,
          name: String.t() | nil,
          tier: tier(),
          analysis_quota: integer() | :unlimited,
          period: period(),
          price_cents: integer(),
          currency: String.t(),
          features: map(),
          status: status()
        }

  @enforce_keys []
  defstruct [
    :id,
    :name,
    tier: :basic,
    analysis_quota: 6,
    period: :monthly,
    price_cents: 1000,
    currency: "USD",
    features: %{},
    status: :active
  ]

  @doc """
  Creates a new Plan struct with the given attributes.

  ## Examples

      iex> Sparkline.Billing.Plan.new(%{name: "Pro Plan", tier: :professional})
      %Sparkline.Billing.Plan{name: "Pro Plan", tier: :professional, analysis_quota: 10}
  """
  def new(attrs \\ %{}) do
    struct(__MODULE__, attrs)
  end

  @doc """
  Returns the default plans for the system.

  ## Examples

      iex> plans = Sparkline.Billing.Plan.default_plans()
      iex> Enum.count(plans)
      2
  """
  def default_plans do
    [
      %__MODULE__{
        id: "plan_basic",
        name: "Basic Plan",
        tier: :basic,
        analysis_quota: 6,
        period: :monthly,
        price_cents: 1000,
        currency: "USD",
        features: %{
          "api_access" => true,
          "export" => true,
          "priority_support" => false
        }
      },
      %__MODULE__{
        id: "plan_standard",
        name: "Standard Plan",
        tier: :standard,
        analysis_quota: 25,
        period: :monthly,
        price_cents: 3000,
        currency: "USD",
        features: %{
          "api_access" => true,
          "export" => true,
          "priority_support" => true
        }
      }
    ]
  end

  @doc """
  Checks if the plan is free.

  ## Examples

      iex> plan = %Sparkline.Billing.Plan{tier: :basic}
      iex> Sparkline.Billing.Plan.free?(plan)
      false
  """
  def free?(%__MODULE__{}), do: false

  @doc """
  Checks if the plan has unlimited quota.

  ## Examples

      iex> plan = %Sparkline.Billing.Plan{analysis_quota: :unlimited}
      iex> Sparkline.Billing.Plan.unlimited?(plan)
      true
  """
  def unlimited?(%__MODULE__{analysis_quota: :unlimited}), do: true
  def unlimited?(%__MODULE__{}), do: false

  @doc """
  Calculates the yearly price for a monthly plan.

  ## Examples

      iex> plan = %Sparkline.Billing.Plan{price_cents: 999, period: :monthly}
      iex> Sparkline.Billing.Plan.yearly_price(plan)
      11988
  """
  def yearly_price(%__MODULE__{period: :yearly, price_cents: price}), do: price
  def yearly_price(%__MODULE__{period: :monthly, price_cents: price}), do: price * 12

  @doc """
  Checks if a feature is enabled for the plan.

  ## Examples

      iex> plan = %Sparkline.Billing.Plan{features: %{"api_access" => true}}
      iex> Sparkline.Billing.Plan.has_feature?(plan, "api_access")
      true
  """
  def has_feature?(%__MODULE__{features: features}, feature_name) do
    Map.get(features, feature_name, false) == true
  end
end
