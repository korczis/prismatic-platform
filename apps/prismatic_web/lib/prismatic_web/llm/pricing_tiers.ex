defmodule PrismaticWeb.LLM.PricingTiers do
  @moduledoc """
  LLM Service Pricing Tiers and Subscription Management.

  Defines three subscription tiers with different capabilities and limits:
  - **Basic** ($150/month): For individuals and small teams
  - **Standard** ($1,500/month): For growing businesses
  - **Premium** ($15,000/month): For enterprises

  ## Usage

      # Get tier configuration
      tier = PricingTiers.get(:standard)
      # => %{price_usd: 1500, max_requests_per_month: 100_000, ...}

      # Check if user can make request
      PricingTiers.can_request?(user, :openai, "gpt-4")
      # => {:ok, :allowed} | {:error, :quota_exceeded}

      # Record usage
      PricingTiers.record_usage(user, request_cost: 0.05, tokens: 2000)
  """

  @type tier_name :: :basic | :standard | :premium
  @type tier_config :: %{
          name: tier_name(),
          price_usd: pos_integer(),
          display_name: String.t(),
          description: String.t(),
          limits: map(),
          features: [String.t()],
          providers: [atom()],
          models: map()
        }

  @tiers %{
    basic: %{
      name: :basic,
      price_usd: 150,
      price_display: "$150",
      billing_period: "month",
      display_name: "Basic",
      description: "Pro jednotlivce a malé týmy",
      limits: %{
        max_requests_per_month: 10_000,
        max_tokens_per_request: 4_000,
        max_tokens_per_month: 1_000_000,
        max_concurrent_requests: 2,
        rate_limit_per_minute: 20,
        # $150 + $50 overage allowance
        max_cost_per_month_usd: 200
      },
      features: [
        "10,000 požadavků měsíčně",
        "1M tokenů měsíčně",
        "Základní modely (GPT-3.5, Claude Haiku)",
        "2 současné požadavky",
        "Email podpora (48h)",
        "API přístup",
        "Základní analytics"
      ],
      providers: [:openai, :anthropic, :ollama],
      models: %{
        openai: ["gpt-3.5-turbo", "gpt-4o-mini"],
        anthropic: ["claude-3-haiku-20240307"],
        # All local models allowed
        ollama: [:all]
      },
      overage: %{
        enabled: true,
        # $0.002 per 1K tokens over limit
        cost_per_1k_tokens: 0.002,
        max_overage_usd: 50
      },
      support: %{
        channels: [:email],
        sla_hours: 48,
        priority: :normal
      }
    },
    standard: %{
      name: :standard,
      price_usd: 1_500,
      price_display: "$1,500",
      billing_period: "month",
      display_name: "Standard",
      description: "Pro rostoucí firmy a týmy",
      limits: %{
        max_requests_per_month: 100_000,
        max_tokens_per_request: 8_000,
        max_tokens_per_month: 15_000_000,
        max_concurrent_requests: 10,
        rate_limit_per_minute: 100,
        # $1500 + $500 overage
        max_cost_per_month_usd: 2_000
      },
      features: [
        "100,000 požadavků měsíčně",
        "15M tokenů měsíčně",
        "Pokročilé modely (GPT-4, Claude Sonnet)",
        "10 současných požadavků",
        "Prioritní podpora (12h)",
        "Rozšířená API",
        "Pokročilé analytics",
        "Custom integrace",
        "Webhook notifikace",
        "Dedikovaná cache",
        "99.5% SLA"
      ],
      providers: [:openai, :anthropic, :ollama, :google],
      models: %{
        openai: ["gpt-3.5-turbo", "gpt-4o-mini", "gpt-4", "gpt-4-turbo", "gpt-4o"],
        anthropic: ["claude-3-haiku-20240307", "claude-3-sonnet-20240229"],
        google: ["gemini-pro", "gemini-1.5-flash"],
        ollama: [:all]
      },
      overage: %{
        enabled: true,
        # Better rate than basic
        cost_per_1k_tokens: 0.0015,
        max_overage_usd: 500
      },
      support: %{
        channels: [:email, :chat],
        sla_hours: 12,
        priority: :high,
        dedicated_manager: false
      },
      extras: %{
        custom_models: true,
        fine_tuning: false,
        on_premise: false
      }
    },
    premium: %{
      name: :premium,
      price_usd: 15_000,
      price_display: "$15,000",
      billing_period: "month",
      display_name: "Premium",
      description: "Enterprise řešení s neomezenými možnostmi",
      limits: %{
        max_requests_per_month: :unlimited,
        max_tokens_per_request: 128_000,
        max_tokens_per_month: :unlimited,
        max_concurrent_requests: 50,
        rate_limit_per_minute: 500,
        max_cost_per_month_usd: :unlimited
      },
      features: [
        "Neomezené požadavky",
        "Neomezené tokeny",
        "Všechny modely včetně GPT-4 Opus",
        "50 současných požadavků",
        "24/7 Premium podpora (2h SLA)",
        "Dedikovaný account manager",
        "White-label API",
        "Pokročilá analytics + BI dashboards",
        "Custom model fine-tuning",
        "On-premise deployment možnost",
        "Custom SLA (99.9%+)",
        "Dedikované resources",
        "Priority queue",
        "Advanced caching",
        "Custom integrace a vývoj",
        "Quarterly business reviews"
      ],
      providers: [:openai, :anthropic, :ollama, :google, :mistral, :cohere],
      models: %{
        # All models including latest
        openai: :all,
        anthropic: :all,
        google: :all,
        mistral: :all,
        cohere: :all,
        ollama: :all
      },
      overage: %{
        # No overage - unlimited
        enabled: false,
        # Best rate if custom billing needed
        cost_per_1k_tokens: 0.001,
        max_overage_usd: :unlimited
      },
      support: %{
        channels: [:email, :chat, :phone, :slack],
        sla_hours: 2,
        priority: :critical,
        dedicated_manager: true,
        on_call: true
      },
      extras: %{
        custom_models: true,
        fine_tuning: true,
        on_premise: true,
        custom_development: true,
        white_label: true,
        dedicated_infrastructure: true
      }
    }
  }

  @doc """
  Returns the configuration for the specified pricing tier.

  ## Examples

      iex> PricingTiers.get(:standard)
      {:ok, %{price_usd: 1500, ...}}
  """
  @spec get(tier_name()) :: {:ok, tier_config()} | {:error, :unknown_tier}
  def get(name) when name in [:basic, :standard, :premium] do
    {:ok, Map.get(@tiers, name)}
  end

  def get(_name), do: {:error, :unknown_tier}

  @doc """
  Returns the configuration for the specified tier, raising on error.
  """
  @spec get!(tier_name()) :: tier_config()
  def get!(name) do
    case get(name) do
      {:ok, config} -> config
      {:error, :unknown_tier} -> raise ArgumentError, "Unknown tier: #{inspect(name)}"
    end
  end

  @doc """
  Lists all available tiers.
  """
  @spec list() :: %{tier_name() => tier_config()}
  def list, do: @tiers

  @doc """
  Returns a list of tier names in order of price (lowest to highest).
  """
  @spec names() :: [tier_name()]
  def names, do: [:basic, :standard, :premium]

  @doc """
  Checks if a provider/model is available in the specified tier.

  ## Examples

      iex> PricingTiers.model_available?(:basic, :openai, "gpt-4")
      false

      iex> PricingTiers.model_available?(:standard, :openai, "gpt-4")
      true
  """
  @spec model_available?(tier_name(), atom(), String.t()) :: boolean()
  def model_available?(tier, provider, model) do
    case get(tier) do
      {:ok, config} ->
        provider_models = Map.get(config.models, provider)

        cond do
          provider_models == :all -> true
          is_list(provider_models) -> model in provider_models
          true -> false
        end

      {:error, _} ->
        false
    end
  end

  @doc """
  Checks if user can make a request based on their tier limits.

  ## Parameters

  - `user_usage` - Map with current usage stats
  - `tier` - User's current tier
  - `request_estimate` - Estimated cost/tokens for the request

  ## Returns

  - `{:ok, :allowed}` - Request is within limits
  - `{:error, :quota_exceeded, details}` - Specific limit exceeded
  """
  @spec can_request?(map(), tier_name(), map()) :: {:ok, :allowed} | {:error, atom(), String.t()}
  def can_request?(user_usage, tier, request_estimate \\ %{}) do
    case get(tier) do
      {:ok, config} ->
        limits = config.limits

        cond do
          # Unlimited tier
          limits.max_requests_per_month == :unlimited ->
            {:ok, :allowed}

          # Check monthly request limit
          user_usage.requests_this_month >= limits.max_requests_per_month ->
            {:error, :quota_exceeded, "Monthly request limit (#{limits.max_requests_per_month}) exceeded"}

          # Check monthly token limit
          limits.max_tokens_per_month != :unlimited and
              user_usage.tokens_this_month + Map.get(request_estimate, :tokens, 0) >
                limits.max_tokens_per_month ->
            {:error, :quota_exceeded, "Monthly token limit (#{limits.max_tokens_per_month}) exceeded"}

          # Check token per request limit
          Map.get(request_estimate, :tokens, 0) > limits.max_tokens_per_request ->
            {:error, :quota_exceeded, "Request token limit (#{limits.max_tokens_per_request}) exceeded"}

          # Check concurrent requests
          user_usage.concurrent_requests >= limits.max_concurrent_requests ->
            {:error, :rate_limit, "Concurrent request limit (#{limits.max_concurrent_requests}) reached"}

          # Check monthly cost limit (with overage)
          limits.max_cost_per_month_usd != :unlimited and
              user_usage.cost_this_month_usd >= limits.max_cost_per_month_usd ->
            {:error, :budget_exceeded, "Monthly cost limit ($#{limits.max_cost_per_month_usd}) exceeded"}

          true ->
            {:ok, :allowed}
        end

      {:error, :unknown_tier} ->
        {:error, :invalid_tier, "Unknown tier: #{inspect(tier)}"}
    end
  end

  @doc """
  Compares two tiers and returns the upgrade/downgrade relationship.

  ## Examples

      iex> PricingTiers.compare(:basic, :standard)
      {:upgrade, 1350}  # $1350 more expensive

      iex> PricingTiers.compare(:premium, :basic)
      {:downgrade, -14850}
  """
  @spec compare(tier_name(), tier_name()) :: {:upgrade | :downgrade | :same, integer()}
  def compare(from_tier, to_tier) do
    {:ok, from_config} = get(from_tier)
    {:ok, to_config} = get(to_tier)

    price_diff = to_config.price_usd - from_config.price_usd

    cond do
      price_diff > 0 -> {:upgrade, price_diff}
      price_diff < 0 -> {:downgrade, price_diff}
      true -> {:same, 0}
    end
  end

  @doc """
  Suggests appropriate tier based on usage patterns.

  ## Examples

      iex> PricingTiers.suggest_tier(%{requests_per_month: 50_000, tokens_per_month: 8_000_000})
      {:upgrade, :standard, "Your usage exceeds Basic tier limits"}
  """
  @spec suggest_tier(map()) :: {:ok, tier_name()} | {:upgrade, tier_name(), String.t()}
  def suggest_tier(usage) do
    requests = Map.get(usage, :requests_per_month, 0)
    tokens = Map.get(usage, :tokens_per_month, 0)

    cond do
      requests > 100_000 or tokens > 15_000_000 ->
        {:upgrade, :premium, "High usage - Enterprise tier recommended"}

      requests > 10_000 or tokens > 1_000_000 ->
        {:upgrade, :standard, "Usage exceeds Basic tier limits"}

      true ->
        {:ok, :basic}
    end
  end

  @doc """
  Calculates overage cost for usage beyond tier limits.

  ## Returns

  - `{:ok, 0}` - No overage
  - `{:ok, amount}` - Overage cost
  - `{:error, :overage_not_allowed}` - Tier doesn't allow overage
  - `{:error, :max_overage_exceeded}` - Over maximum overage allowed
  """
  @spec calculate_overage(tier_name(), map()) :: {:ok, float()} | {:error, atom()}
  def calculate_overage(tier, usage) do
    {:ok, config} = get(tier)
    overage_config = config.overage

    if overage_config.enabled do
      limits = config.limits
      tokens_over = max(0, usage.tokens_this_month - limits.max_tokens_per_month)

      overage_cost = tokens_over / 1000 * overage_config.cost_per_1k_tokens

      cond do
        overage_config.max_overage_usd == :unlimited ->
          {:ok, overage_cost}

        overage_cost <= overage_config.max_overage_usd ->
          {:ok, overage_cost}

        true ->
          {:error, :max_overage_exceeded}
      end
    else
      {:error, :overage_not_allowed}
    end
  end

  @doc """
  Returns pricing comparison table for all tiers.
  """
  @spec comparison_table() :: String.t()
  def comparison_table do
    """
    ╔═══════════════════════════════════════════════════════════════════╗
    ║                  PRISMATIC LLM PRICING TIERS                       ║
    ╠═══════════════════════════════════════════════════════════════════╣
    ║                                                                   ║
    ║  BASIC - $150/měsíc                                               ║
    ║  ├─ 10,000 requests/month                                         ║
    ║  ├─ 1M tokens/month                                               ║
    ║  ├─ GPT-3.5, Claude Haiku                                         ║
    ║  ├─ Email support (48h)                                           ║
    ║  └─ API access + Basic analytics                                  ║
    ║                                                                   ║
    ║  STANDARD - $1,500/měsíc                                          ║
    ║  ├─ 100,000 requests/month                                        ║
    ║  ├─ 15M tokens/month                                              ║
    ║  ├─ GPT-4, Claude Sonnet, Gemini                                  ║
    ║  ├─ Priority support (12h)                                        ║
    ║  ├─ Advanced API + Analytics                                      ║
    ║  ├─ Webhooks + Custom integrations                                ║
    ║  └─ 99.5% SLA                                                     ║
    ║                                                                   ║
    ║  PREMIUM - $15,000/měsíc                                          ║
    ║  ├─ UNLIMITED requests & tokens                                   ║
    ║  ├─ ALL models (GPT-4 Opus, Claude 3)                             ║
    ║  ├─ 24/7 Support (2h SLA)                                         ║
    ║  ├─ Dedicated account manager                                     ║
    ║  ├─ Custom model fine-tuning                                      ║
    ║  ├─ On-premise deployment option                                  ║
    ║  ├─ White-label API                                               ║
    ║  └─ 99.9% SLA + Dedicated infrastructure                          ║
    ║                                                                   ║
    ╚═══════════════════════════════════════════════════════════════════╝
    """
  end
end
