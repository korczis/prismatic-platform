import Config

# Reference Data Configuration
# Configuration for the korczis/data submodule integration

config :prismatic, Prismatic.ReferenceData,
  # Data source configuration
  submodule_path: "data/reference",

  # Loading strategy
  preload_on_startup: true,
  preload_datasets: [:country_info],

  # Cache configuration
  ets_cache_size_mb: 100,
  ets_ttl_seconds: 3600,

  # Refresh configuration
  auto_refresh_enabled: false,
  refresh_interval_hours: 24

# Environment-specific overrides

if config_env() == :dev do
  config :prismatic, Prismatic.ReferenceData,
    # Faster dev startup - manual preload
    preload_on_startup: false,
    # Disable auto-refresh in dev
    auto_refresh_enabled: false
end

if config_env() == :test do
  config :prismatic, Prismatic.ReferenceData,
    # Use test fixtures if available
    submodule_path: "data/reference",
    # Don't preload in tests unless specifically needed
    preload_on_startup: false,
    # Disable refresh in tests
    auto_refresh_enabled: false
end

if config_env() == :prod do
  config :prismatic, Prismatic.ReferenceData,
    # Always preload in production
    preload_on_startup: true,
    # Enable automatic refresh
    auto_refresh_enabled: true,
    # Daily refresh from submodule
    refresh_interval_hours: 24
end
