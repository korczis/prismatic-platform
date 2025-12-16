import Config

# Broadway Pipeline Configuration
config :prismatic_visitor_intelligence, :broadway,
  producer_concurrency: 4,
  processor_concurrency: 10,
  batch_size: 100,
  batch_timeout: 1000

# GenStage Configuration
config :prismatic_visitor_intelligence, :genstage,
  producer_count: 4,
  consumer_count: 8,
  max_demand: 500

# Cache Configuration
config :prismatic_visitor_intelligence, :cache,
  default_ttl: :timer.hours(24),
  max_entries: 10_000,
  gc_interval: :timer.minutes(15)

# Enrichment Configuration
config :prismatic_visitor_intelligence, :enrichment,
  providers: [:ip_intelligence, :domain_intelligence, :company_lookup],
  timeout: 5_000,
  parallel: true

# Scoring Configuration
config :prismatic_visitor_intelligence, :scoring,
  high_value_threshold: 0.7,
  engagement_weights: %{
    page_views: 0.3,
    time_on_site: 0.3,
    repeat_visits: 0.2,
    conversion_actions: 0.2
  }

# Role Inference Configuration
config :prismatic_visitor_intelligence, :role_inference,
  confidence_threshold: 0.6,
  min_data_points: 3,
  behavior_patterns: %{
    developer: ["/docs", "/api", "/developers", "/github"],
    executive: ["/pricing", "/roi", "/case-studies", "/enterprise"],
    marketing: ["/analytics", "/campaigns", "/integrations"],
    sales: ["/demo", "/contact", "/solutions"]
  }

# Slack Notification Configuration
config :prismatic_visitor_intelligence, :slack,
  webhook_url: System.get_env("SLACK_WEBHOOK_URL"),
  enabled: System.get_env("SLACK_NOTIFICATIONS_ENABLED", "true") == "true",
  channel: System.get_env("SLACK_CHANNEL", "#visitor-intelligence"),
  username: "Visitor Intelligence Bot",
  icon_emoji: ":chart_with_upwards_trend:",
  notification_rules: [
    high_value_threshold: 0.7,
    company_size_threshold: 50,
    role_heuristic_score_threshold: 0.8,
    engagement_milestone: 100
  ]

# IPInfo Configuration
config :prismatic_visitor_intelligence, :ipinfo,
  api_key: System.get_env("IPINFO_API_KEY"),
  timeout: 3_000,
  cache_ttl: :timer.hours(24)

# Hunter.io API Configuration
config :prismatic_visitor_intelligence, :hunter_io,
  base_url: "https://api.hunter.io/v2",
  api_key: System.get_env("HUNTER_API_KEY"),
  cache_ttl: :timer.hours(72),
  timeout: 10_000,
  rate_limit_per_minute: 100,
  rate_limit_per_month: 1000,
  enabled: System.get_env("HUNTER_ENABLED", "true") == "true"

# PeopleDataLabs API Configuration
config :prismatic_visitor_intelligence, :people_data_labs,
  base_url: "https://api.peopledatalabs.com/v5",
  api_key: System.get_env("PEOPLE_DATA_LABS_API_KEY"),
  cache_ttl: :timer.hours(48),
  timeout: 10_000,
  rate_limit_per_minute: 600,
  rate_limit_per_hour: 10_000,
  enabled: System.get_env("PDL_ENABLED", "true") == "true"

# Lusha API Configuration
config :prismatic_visitor_intelligence, :lusha,
  base_url: "https://api.lusha.com",
  api_key: System.get_env("LUSHA_API_KEY"),
  cache_ttl: :timer.hours(48),
  timeout: 8_000,
  rate_limit_per_minute: 60,
  rate_limit_per_hour: 1000,
  enabled: System.get_env("LUSHA_ENABLED", "true") == "true"

# Candidate Scoring Configuration
config :prismatic_visitor_intelligence, :candidate_scoring,
  role_match_weight: 0.40,
  experience_weight: 0.25,
  company_fit_weight: 0.20,
  contact_quality_weight: 0.10,
  social_presence_weight: 0.05,
  min_confidence_threshold: 0.50,
  high_confidence_threshold: 0.80,
  batch_size: 100,
  batch_timeout: 5_000

# Compliance Configuration
config :prismatic_visitor_intelligence, :compliance,
  gdpr_enabled: true,
  ccpa_enabled: true,
  default_consent: :limited,
  retention_days: 90

# Telemetry Configuration
config :prismatic_visitor_intelligence, :telemetry,
  reporters: [:console, :prometheus],
  metrics_interval: 60_000

# Import environment specific config
import_config "#{config_env()}.exs"