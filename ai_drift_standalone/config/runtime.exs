import Config

# config/runtime.exs is executed for all environments, including
# during releases. It is executed after compilation and before the
# system starts, so it is typically used to load production configuration
# and secrets from environment variables or elsewhere.

if config_env() == :prod do
  database_url =
    System.get_env("DATABASE_URL") ||
      raise """
      environment variable DATABASE_URL is missing.
      For example: ecto://USER:PASS@HOST/DATABASE
      """

  maybe_ipv6 = if System.get_env("ECTO_IPV6") in ~w(true 1), do: [:inet6], else: []

  config :ai_drift_standalone, AiDriftStandalone.Repo,
    url: database_url,
    pool_size: String.to_integer(System.get_env("POOL_SIZE") || "10"),
    socket_options: maybe_ipv6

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

  host = System.get_env("PHX_HOST") || "ai-drift.fly.dev"
  port = String.to_integer(System.get_env("PORT") || "4000")

  config :ai_drift_standalone, AiDriftStandalone.Endpoint,
    url: [host: host, port: 443, scheme: "https"],
    http: [
      # Enable IPv6 and bind on all interfaces.
      # Set it to {0, 0, 0, 0, 0, 0, 0, 1} for local network only access.
      ip: {0, 0, 0, 0, 0, 0, 0, 0},
      port: port
    ],
    secret_key_base: secret_key_base,
    server: true

  # Configure AI Drift specific settings from environment
  config :ai_drift_standalone, AiDrift,
    event_retention_days: String.to_integer(System.get_env("AI_DRIFT_EVENT_RETENTION_DAYS") || "90"),
    baseline_interval_minutes: String.to_integer(System.get_env("AI_DRIFT_BASELINE_INTERVAL") || "60"),
    drift_sensitivity: String.to_float(System.get_env("AI_DRIFT_SENSITIVITY") || "0.75"),
    alert_config: %{
      enabled: System.get_env("AI_DRIFT_ALERTS_ENABLED") != "false",
      rate_limit: String.to_integer(System.get_env("AI_DRIFT_ALERT_RATE_LIMIT") || "100"),
      cooldown_minutes: String.to_integer(System.get_env("AI_DRIFT_ALERT_COOLDOWN") || "15")
    }

  # Configure multi-tenancy
  config :ai_drift_standalone, :multi_tenant,
    enabled: System.get_env("MULTI_TENANT_ENABLED") != "false",
    default_organization_id: System.get_env("DEFAULT_ORGANIZATION_ID") || "00000000-0000-0000-0000-000000000000"
end