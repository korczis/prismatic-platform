defmodule Sparkline.Billing.Plan do
  @moduledoc """
  Plan entity struct for billing tiers.

  Represents available subscription plans with analysis quotas.
  Plans are designed around the 10/50 analysis tier model.

  ## Fields

  - `:id` - Unique identifier for the plan
  - `:name` - Display name for the plan
  - `:tier` - Plan tier (`:free`, `:starter`, `:professional`, `:enterprise`)
  - `:analysis_quota` - Number of analyses allowed per period
  - `:period` - Billing period (`:monthly`, `:yearly`)
  - `:price_cents` - Price in cents (integer for precision)
  - `:currency` - ISO 4217 currency code
  - `:features` - Map of feature flags and limits
  - `:status` - Plan availability status (`:active`, `:legacy`, `:discontinued`)

  ## Tier Structure

  - `:free` - 10 analyses/month
  - `:starter` - 50 analyses/month
  - `:professional` - 500 analyses/month
  - `:enterprise` - Unlimited analyses

  ## Examples

      iex> plan = %Sparkline.Billing.Plan{
      ...>   id: "plan_starter",
      ...>   name: "Starter Plan",
      ...>   tier: :starter,
      ...>   analysis_quota: 50,
      ...>   period: :monthly,
      ...>   price_cents: 999,
      ...>   currency: "USD"
      ...> }
      iex> plan.analysis_quota
      50
  """

  @type tier :: :free | :starter | :professional | :enterprise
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
    tier: :free,
    analysis_quota: 10,
    period: :monthly,
    price_cents: 0,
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
      4
  """
  def default_plans do
    [
      %__MODULE__{
        id: "plan_free",
        name: "Free Plan",
        tier: :free,
        analysis_quota: 10,
        period: :monthly,
        price_cents: 0,
        currency: "USD",
        features: %{
          "api_access" => false,
          "export" => false,
          "priority_support" => false
        }
      },
      %__MODULE__{
        id: "plan_starter",
        name: "Starter Plan",
        tier: :starter,
        analysis_quota: 50,
        period: :monthly,
        price_cents: 999,
        currency: "USD",
        features: %{
          "api_access" => true,
          "export" => true,
          "priority_support" => false
        }
      },
      %__MODULE__{
        id: "plan_professional",
        name: "Professional Plan",
        tier: :professional,
        analysis_quota: 500,
        period: :monthly,
        price_cents: 4999,
        currency: "USD",
        features: %{
          "api_access" => true,
          "export" => true,
          "priority_support" => true,
          "custom_models" => true
        }
      },
      %__MODULE__{
        id: "plan_enterprise",
        name: "Enterprise Plan",
        tier: :enterprise,
        analysis_quota: :unlimited,
        period: :yearly,
        price_cents: 999_900,
        currency: "USD",
        features: %{
          "api_access" => true,
          "export" => true,
          "priority_support" => true,
          "custom_models" => true,
          "sla" => true,
          "dedicated_support" => true
        }
      }
    ]
  end

  @doc """
  Checks if the plan is free.

  ## Examples

      iex> plan = %Sparkline.Billing.Plan{tier: :free}
      iex> Sparkline.Billing.Plan.free?(plan)
      true
  """
  def free?(%__MODULE__{tier: :free}), do: true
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
