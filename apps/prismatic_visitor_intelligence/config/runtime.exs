import Config

# Runtime configuration for production deployments

if config_env() == :prod do
  # Slack webhook configuration from environment
  config :prismatic_visitor_intelligence, :slack,
    webhook_url: System.get_env("SLACK_WEBHOOK_URL"),
    enabled: System.get_env("SLACK_NOTIFICATIONS_ENABLED", "true") == "true",
    channel: System.get_env("SLACK_CHANNEL", "#visitor-intelligence")

  # IPInfo API configuration
  config :prismatic_visitor_intelligence, :ipinfo,
    api_key: System.fetch_env!("IPINFO_API_KEY")

  # Broadway concurrency based on available resources
  config :prismatic_visitor_intelligence, :broadway,
    producer_concurrency:
      System.get_env("BROADWAY_PRODUCER_CONCURRENCY", "4") |> String.to_integer(),
    processor_concurrency:
      System.get_env("BROADWAY_PROCESSOR_CONCURRENCY", "10") |> String.to_integer()

  # Cache configuration
  config :prismatic_visitor_intelligence, :cache,
    max_entries: System.get_env("CACHE_MAX_ENTRIES", "10000") |> String.to_integer(),
    default_ttl:
      System.get_env("CACHE_TTL_HOURS", "24") |> String.to_integer() |> :timer.hours()
end