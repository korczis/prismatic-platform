import Config

# Base URL Configuration Module
# Mycelial Node: URLs > Base
#
# This module provides base URL configurations for different environments.
# It serves as the foundation for all other URL-dependent configurations.

config :prismatic, :urls_base,
  # Metadata for mycelial network
  __metadata__: %{
    id: :urls_base,
    category: :urls,
    subcategory: :base,
    version: "2.0.0",
    dependencies: [],
    dependents: [:urls_api, :urls_health, :urls_security],
    tags: [:critical, :environment_specific],
    load_strategy: :eager,
    description: "Base URL configurations for all environments"
  },

  # Environment configuration per environment (overridden in env-specific configs)
  prod: %{
    base_url: System.get_env("BASE_URL") || "https://prismatic-prod.fly.dev",
    ws_base_url: "wss://prismatic-prod.fly.dev",
    api_base_url: "#{System.get_env("BASE_URL") || "https://prismatic-prod.fly.dev"}/api",
    admin_base_url: "#{System.get_env("BASE_URL") || "https://prismatic-prod.fly.dev"}/admin"
  },

  staging: %{
    base_url: System.get_env("BASE_URL") || "https://prismatic-staging.fly.dev",
    ws_base_url: "wss://prismatic-staging.fly.dev",
    api_base_url: "#{System.get_env("BASE_URL") || "https://prismatic-staging.fly.dev"}/api",
    admin_base_url: "#{System.get_env("BASE_URL") || "https://prismatic-staging.fly.dev"}/admin"
  },

  dev: %{
    base_url: "http://localhost:4000",
    ws_base_url: "ws://localhost:4000",
    api_base_url: "http://localhost:4000/api",
    admin_base_url: "http://localhost:4000/admin"
  },

  test: %{
    base_url: "http://localhost:4001",
    ws_base_url: "ws://localhost:4001",
    api_base_url: "http://localhost:4001/api",
    admin_base_url: "http://localhost:4001/admin"
  }

# Validation rules (implemented in runtime validator module)
config :prismatic, :urls_base_validation,
  rules: [
    :validate_url_format,
    :validate_https_in_prod,
    :validate_ws_protocol
  ]
