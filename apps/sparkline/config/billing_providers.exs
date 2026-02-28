# Billing Provider Configuration
#
# This file configures the available payment providers for the Sparkline platform.
# Each provider can be configured with API keys and other settings.

import Config

# Provider Manager Configuration
config :sparkline, Sparkline.Billing.ProviderManager,
  default_provider: :stripe,
  providers: [
    stripe: Sparkline.Billing.Providers.Stripe,
    lemon_squeezy: Sparkline.Billing.Providers.LemonSqueezy,
    dodo: Sparkline.Billing.Providers.Dodo
  ]

# Stripe Configuration
config :sparkline, :stripe,
  api_key: System.get_env("STRIPE_API_KEY"),
  webhook_secret: System.get_env("STRIPE_WEBHOOK_SECRET"),
  publishable_key: System.get_env("STRIPE_PUBLISHABLE_KEY")

# Lemon Squeezy Configuration
config :sparkline, :lemon_squeezy,
  api_key: System.get_env("LEMONSQUEEZY_API_KEY"),
  store_id: System.get_env("LEMONSQUEEZY_STORE_ID"),
  webhook_secret: System.get_env("LEMONSQUEEZY_WEBHOOK_SECRET")

# Dodo Configuration
config :sparkline, :dodo,
  api_key: System.get_env("DODO_API_KEY"),
  webhook_secret: System.get_env("DODO_WEBHOOK_SECRET"),
  environment: if(config_env() == :prod, do: :production, else: :sandbox),
  products: %{
    test: %{
      "starter" => System.get_env("DODO_PRODUCT_TEST_STARTER", "pdt_0NVgfw3xekACXtEBDfnWf"),
      "pro" => System.get_env("DODO_PRODUCT_TEST_PRO", "pdt_0NW0UkePdYk623AZeRwpZ")
    },
    production: %{
      "starter" => System.get_env("DODO_PRODUCT_PROD_STARTER"),
      "pro" => System.get_env("DODO_PRODUCT_PROD_PRO")
    }
  }

# Provider Feature Flags
config :sparkline, :billing_features,
  multi_provider_enabled: true,
  # :workspace_preference | :region_based | :load_balanced
  provider_selection_strategy: :workspace_preference,
  fallback_provider: :stripe,
  webhook_retry_enabled: true,
  webhook_max_retries: 3
