import Config

# config/runtime.exs is executed for all environments, including
# during releases. It is executed after compilation and before the
# system starts, so it is typically used to load production configuration
# and secrets from environment variables or elsewhere. Do not define
# any compile-time configuration in here, as it won't be applied.
# The block below contains prod specific runtime configuration.

# ## Using releases
#
# If you use `mix release`, you need to explicitly enable the server
# by passing the PHX_SERVER=true when you start it:
#
#     PHX_SERVER=true bin/sparkline start
#
# Alternatively, you can use `mix phx.gen.release` to generate a `bin/server`
# script that automatically sets the env var above.
if System.get_env("PHX_SERVER") do
  config :sparkline, SparklineWeb.Endpoint, server: true
end

config :sparkline, SparklineWeb.Endpoint,
  http: [port: String.to_integer(System.get_env("PORT", "4002"))]

# Vision Analysis Configuration for ALL environments (not just prod)
# This ensures API keys are properly loaded in development mode
config :sparkline,
  anthropic_api_key: System.get_env("ANTHROPIC_API_KEY"),
  openai_api_key: System.get_env("OPENAI_API_KEY"),
  # Comparison tie guard feature flag (v1.6.2)
  # ENABLED BY DEFAULT IN PRODUCTION (epistemic caution preference)
  # When enabled, prevents overconfident messaging in near-tie comparisons
  comparison_tie_guard:
    System.get_env(
      "COMPARISON_TIE_GUARD",
      if(config_env() == :prod, do: "true", else: "false")
    ) == "true"

config :sparkline, Sparkline.Vision,
  enabled: System.get_env("VISION_ANALYSIS_ENABLED", "true") == "true",
  # Provider selection: defaults to Anthropic if key present
  # nil defaults to auto-detect
  default_provider: System.get_env("VISION_PROVIDER"),
  fallback_enabled: System.get_env("VISION_FALLBACK_ENABLED") == "true",
  max_cost_per_analysis: System.get_env("VISION_MAX_COST", "0.30") |> Decimal.new(),

  # Anthropic Configuration (DEFAULT PROVIDER)
  anthropic_api_key: System.get_env("ANTHROPIC_API_KEY"),
  anthropic_model: System.get_env("ANTHROPIC_VISION_MODEL", "claude-3-haiku-20240307"),
  anthropic_max_tokens: String.to_integer(System.get_env("ANTHROPIC_MAX_TOKENS", "1024")),

  # OpenAI Configuration (FALLBACK ONLY)
  openai_api_key: System.get_env("OPENAI_API_KEY"),
  openai_model: System.get_env("OPENAI_VISION_MODEL", "gpt-4-vision-preview"),
  openai_max_tokens: String.to_integer(System.get_env("OPENAI_MAX_TOKENS", "500")),

  # OCR Configuration
  tesseract_path: System.get_env("TESSERACT_PATH", "/usr/bin/tesseract"),
  tesseract_lang: System.get_env("TESSERACT_LANG", "eng"),

  # Safety Thresholds
  ocr_confidence_threshold: String.to_float(System.get_env("OCR_CONFIDENCE_THRESHOLD", "0.70")),
  truth_laundering_critical_gap:
    String.to_float(System.get_env("TRUTH_LAUNDERING_THRESHOLD", "0.50")),

  # Rate Limiting
  max_analyses_per_hour: String.to_integer(System.get_env("VISION_RATE_LIMIT", "100")),
  max_concurrent_analyses: String.to_integer(System.get_env("VISION_MAX_CONCURRENT", "5")),

  # Cost Control
  daily_cost_limit: System.get_env("VISION_DAILY_COST_LIMIT", "100.00") |> Decimal.new(),
  alert_at_cost_percentage:
    String.to_float(System.get_env("VISION_COST_ALERT_PERCENTAGE", "0.80"))

# Feature Flags Configuration (All Environments)
config :sparkline, :feature_flags, %{
  vision_processing: %{
    enabled: System.get_env("FF_VISION_ENABLED", "false") == "true",
    rollout_percentage: String.to_integer(System.get_env("FF_VISION_ROLLOUT", "0")),
    allowed_users: System.get_env("FF_VISION_USERS", "") |> String.split(",", trim: true),
    allowed_workspaces:
      System.get_env("FF_VISION_WORKSPACES", "") |> String.split(",", trim: true),
    description: "Vision processing with Vix/libvips backend"
  },
  image_preflight: %{
    enabled: System.get_env("FF_PREFLIGHT_ENABLED", "false") == "true",
    rollout_percentage: String.to_integer(System.get_env("FF_PREFLIGHT_ROLLOUT", "0")),
    allowed_users: System.get_env("FF_PREFLIGHT_USERS", "") |> String.split(",", trim: true),
    allowed_workspaces:
      System.get_env("FF_PREFLIGHT_WORKSPACES", "") |> String.split(",", trim: true),
    description: "Image preflight validation"
  },
  anthropic_vision: %{
    enabled: System.get_env("FF_ANTHROPIC_ENABLED", "true") == "true",
    rollout_percentage: String.to_integer(System.get_env("FF_ANTHROPIC_ROLLOUT", "100")),
    allowed_users: [],
    allowed_workspaces: [],
    description: "Anthropic Claude vision API"
  }
}

# Monitoring Configuration
config :sparkline, :telemetry,
  # 1 minute
  reporting_interval: String.to_integer(System.get_env("TELEMETRY_INTERVAL", "60000")),
  # 50% triggers rollback
  error_threshold: String.to_float(System.get_env("ERROR_THRESHOLD", "0.5")),
  # 75% triggers rollback
  preflight_threshold: String.to_float(System.get_env("PREFLIGHT_THRESHOLD", "0.75"))

# Health Check Configuration
config :sparkline, :health,
  memory_limit_mb: String.to_integer(System.get_env("MEMORY_LIMIT_MB", "2048")),
  disk_space_min_mb: String.to_integer(System.get_env("DISK_SPACE_MIN_MB", "100"))

# Rollback Configuration
config :sparkline, :rollback,
  auto_rollback: System.get_env("AUTO_ROLLBACK", "true") == "true",
  # 5 minutes
  rollback_timeout: String.to_integer(System.get_env("ROLLBACK_TIMEOUT", "300000"))

# Cloudinary Gateway Configuration
config :sparkline, :cloudinary,
  cloud_name: System.get_env("CLOUDINARY_CLOUD_NAME"),
  gateway_enabled: System.get_env("CLOUDINARY_GATEWAY_ENABLED", "false") == "true",
  secure: System.get_env("CLOUDINARY_SECURE", "true") != "false",
  transformations: System.get_env("CLOUDINARY_TRANSFORMATIONS", "w_2048,f_auto,q_auto")

# External Services
config :sparkline, :external_services,
  datadog_api_key: System.get_env("DATADOG_API_KEY"),
  pagerduty_key: System.get_env("PAGERDUTY_KEY"),
  slack_webhook_url: System.get_env("SLACK_WEBHOOK_URL")

# Dodo Payments Configuration (Runtime)
# Environment determines API and checkout domain selection:
# production -> api.dodopayments.com + checkout.dodopayments.com
# sandbox -> sandbox-api.dodopayments.com + sandbox.checkout.dodopayments.com
# test -> test-api.dodopayments.com + test.checkout.dodopayments.com
dodo_environment =
  case System.get_env("DODO_ENVIRONMENT") do
    "production" -> :production
    "sandbox" -> :sandbox
    "test" -> :test
    nil -> if(config_env() == :prod, do: :production, else: :test)
    # Safe default for development/test
    _ -> :test
  end

config :sparkline, :dodo,
  api_key: System.get_env("DODO_API_KEY"),
  webhook_secret: System.get_env("DODO_WEBHOOK_SECRET"),
  environment: dodo_environment

# Provider Product Mapping Configuration
# These env vars are used to seed the database with product mappings
# Set these in Fly.io secrets for production
config :sparkline, :product_mappings,
  dodo_starter_product_id: System.get_env("DODO_STARTER_PRODUCT_ID"),
  dodo_pro_product_id: System.get_env("DODO_PRO_PRODUCT_ID"),
  dodo_enterprise_product_id: System.get_env("DODO_ENTERPRISE_PRODUCT_ID"),
  auto_seed: System.get_env("AUTO_SEED_PRODUCT_MAPPINGS", "true") == "true"

# Billing provider name for product mapping
config :sparkline, :billing_provider_name, System.get_env("BILLING_PROVIDER", "dodo")

# Redis Configuration (if used)
if redis_url = System.get_env("REDIS_URL") do
  config :sparkline, :redis_url, redis_url
end

# Frontend URL Configuration
# This is used for generating email links (password reset, confirmation, etc.)
# Set FRONTEND_URL env var to override (e.g., https://viral.expert for staging)
config :sparkline, :frontend_url, System.get_env("FRONTEND_URL")

# Staging-specific configuration (before prod block)
if System.get_env("MIX_ENV") == "staging" || System.get_env("ENVIRONMENT") == "staging" do
  # Configure Mailgun for staging with viral.expert domain
  # Uses staging wrapper for safety controls
  config :sparkline, Sparkline.Mailer,
    adapter: Swoosh.Adapters.Mailgun,
    api_key: System.get_env("MAILGUN_API_KEY"),
    domain: "viral.expert",
    base_url: System.get_env("MAILGUN_BASE_URL", "https://api.eu.mailgun.net/v3")

  # Configure Swoosh API client for staging
  config :swoosh, :api_client, Swoosh.ApiClient.Req

  # Enable staging email wrapper for safety controls
  config :sparkline, :email_wrapper, Sparkline.Email.StagingWrapper

  # Staging email configuration
  config :sparkline, :staging_email,
    enabled: System.get_env("STAGING_EMAIL_ENABLED", "false") == "true",
    allowlist: System.get_env("STAGING_EMAIL_ALLOWLIST", ""),
    suppress_non_allowlisted: true,
    log_suppressed: true,
    mailgun_api_key: System.get_env("MAILGUN_API_KEY"),
    mailgun_domain: "viral.expert"
end

if config_env() == :prod do
  # Security: Disable dev API bypass in production
  config :sparkline, :dev_api_bypass, false

  # Sparkline uses its own dedicated database via SPARKLINE_DATABASE_URL
  database_url = System.get_env("SPARKLINE_DATABASE_URL") || "ecto://localhost/sparkline_prod"

  # Force IPv6 for Fly.io networking
  maybe_ipv6 = [:inet6]

  # Only configure Repo if SPARKLINE_DATABASE_URL is explicitly set
  if System.get_env("SPARKLINE_DATABASE_URL") do
    # Check if this is a staging environment (Fly internal postgres)
    is_staging =
      System.get_env("ENVIRONMENT") == "staging" ||
        String.contains?(database_url, "sparkline-staging-db.flycast") ||
        System.get_env("FLY_APP_NAME") == "sparkline-staging"

    # Set staging flag in application config for DecisionLayerV2
    config :sparkline, :is_staging, is_staging

    # Different SSL config for staging vs production
    ssl_config =
      if is_staging do
        # Staging uses internal Fly network, no SSL needed
        [ssl: false]
      else
        # Production uses MPG with SSL
        [
          ssl: true,
          ssl_opts: [
            verify: :verify_none,
            versions: [:"tlsv1.2", :"tlsv1.3"]
          ]
        ]
      end

    base_config = [
      # Use DATABASE_URL directly for MPG compatibility
      url: database_url,
      pool_size: String.to_integer(System.get_env("POOL_SIZE") || "5"),
      # Connection pool configuration for pgbouncer
      queue_target: 5000,
      queue_interval: 10_000,
      socket_options: maybe_ipv6
    ]

    config :sparkline, Sparkline.Repo, Keyword.merge(base_config, ssl_config)
  else
    # No DATABASE_URL set - Repo won't be started (see application.ex)
    # Configure minimal settings so compilation doesn't fail
    config :sparkline, Sparkline.Repo,
      url: "ecto://localhost/sparkline_prod",
      pool_size: 1
  end

  # The secret key base is used to sign/encrypt cookies and other secrets.
  # A default value is used in config/dev.exs and config/test.exs but you
  # want to use a different value for prod and you most likely don't want
  # to check this value into version control, so we use an environment
  # variable instead.
  secret_key_base =
    System.get_env("SECRET_KEY_BASE") ||
      raise """
      environment variable SECRET_KEY_BASE is missing.
      You can generate one by calling: mix phx.gen.secret
      """

  host = System.get_env("PHX_HOST") || "example.com"

  config :sparkline, :dns_cluster_query, System.get_env("DNS_CLUSTER_QUERY")

  config :sparkline, SparklineWeb.Endpoint,
    url: [host: host, port: 443, scheme: "https"],
    http: [
      # Enable IPv6 and bind on all interfaces.
      # Set it to  {0, 0, 0, 0, 0, 0, 0, 1} for local network only access.
      # See the documentation on https://hexdocs.pm/bandit/Bandit.html#t:options/0
      # for details about using IPv6 vs IPv4 and loopback vs public addresses.
      ip: {0, 0, 0, 0, 0, 0, 0, 0},
      port: String.to_integer(System.get_env("PORT") || "8080")
    ],
    secret_key_base: secret_key_base

  # ## SSL Support
  #
  # To get SSL working, you will need to add the `https` key
  # to your endpoint configuration:
  #
  #     config :sparkline, SparklineWeb.Endpoint,
  #       https: [
  #         ...,
  #         port: 443,
  #         cipher_suite: :strong,
  #         keyfile: System.get_env("SOME_APP_SSL_KEY_PATH"),
  #         certfile: System.get_env("SOME_APP_SSL_CERT_PATH")
  #       ]
  #
  # The `cipher_suite` is set to `:strong` to support only the
  # latest and more secure SSL ciphers. This means old browsers
  # and clients may not be supported. You can set it to
  # `:compatible` for wider support.
  #
  # `:keyfile` and `:certfile` expect an absolute path to the key
  # and cert in disk or a relative path inside priv, for example
  # "priv/ssl/server.key". For all supported SSL configuration
  # options, see https://hexdocs.pm/plug/Plug.SSL.html#configure/1
  #
  # We also recommend setting `force_ssl` in your config/prod.exs,
  # ensuring no data is ever sent via http, always redirecting to https:
  #
  #     config :sparkline, SparklineWeb.Endpoint,
  #       force_ssl: [hsts: true]
  #
  # Check `Plug.SSL` for all available options in `force_ssl`.

  # ## Configuring the mailer
  #
  # Production email configuration with multiple provider options
  # Priority: 1. Mailgun (RECOMMENDED), 2. SendGrid, 3. Gmail SMTP

  # Configure API client for HTTP-based email providers
  config :swoosh, :api_client, Swoosh.ApiClient.Req

  # Determine which email provider to use based on environment variables
  cond do
    # Option 1: Mailgun (RECOMMENDED - Free tier: 1,000 emails/month)
    System.get_env("MAILGUN_API_KEY") && System.get_env("MAILGUN_DOMAIN") ->
      config :sparkline, Sparkline.Mailer,
        adapter: Swoosh.Adapters.Mailgun,
        api_key: System.get_env("MAILGUN_API_KEY"),
        domain: System.get_env("MAILGUN_DOMAIN"),
        base_url: System.get_env("MAILGUN_BASE_URL", "https://api.mailgun.net/v3")

    # Option 2: SendGrid (Alternative - Free tier: 100 emails/day)
    System.get_env("SENDGRID_API_KEY") ->
      config :sparkline, Sparkline.Mailer,
        adapter: Swoosh.Adapters.Sendgrid,
        api_key: System.get_env("SENDGRID_API_KEY")

    # Option 3: Gmail SMTP (Simple fallback - requires app password)
    System.get_env("GMAIL_USERNAME") && System.get_env("GMAIL_PASSWORD") ->
      config :sparkline, Sparkline.Mailer,
        adapter: Swoosh.Adapters.SMTP,
        relay: "smtp.gmail.com",
        username: System.get_env("GMAIL_USERNAME"),
        password: System.get_env("GMAIL_PASSWORD"),
        ssl: true,
        tls: :always,
        auth: :always,
        port: 465,
        retries: 2,
        no_mx_lookups: false

    # Option 4: Generic SMTP (for any SMTP provider)
    System.get_env("SMTP_SERVER") ->
      config :sparkline, Sparkline.Mailer,
        adapter: Swoosh.Adapters.SMTP,
        relay: System.get_env("SMTP_SERVER"),
        username: System.get_env("SMTP_USERNAME"),
        password: System.get_env("SMTP_PASSWORD"),
        ssl: System.get_env("SMTP_SSL", "true") == "true",
        tls:
          if(System.get_env("SMTP_TLS", "always") == "always", do: :always, else: :if_available),
        auth: :always,
        port: String.to_integer(System.get_env("SMTP_PORT", "465")),
        retries: 2,
        no_mx_lookups: false

    # Fallback: Keep local adapter with warning
    true ->
      IO.puts(
        "WARNING: No email provider configured. Using Local adapter (emails won't be sent)."
      )

      config :sparkline, Sparkline.Mailer, adapter: Swoosh.Adapters.Local
  end

  # Production email safety wrapper configuration
  # Enable staging wrapper for controlled production rollout
  if System.get_env("STAGING_EMAIL_ENABLED") == "true" do
    config :sparkline, :email_wrapper, Sparkline.Email.StagingWrapper

    config :sparkline, :staging_email,
      enabled: true,
      allowlist_domains: System.get_env("STAGING_EMAIL_ALLOWLIST_DOMAINS", "futuretics.com"),
      allowlist: System.get_env("STAGING_EMAIL_ALLOWLIST", ""),
      suppress_non_allowlisted: true,
      log_suppressed: true
  end
end
