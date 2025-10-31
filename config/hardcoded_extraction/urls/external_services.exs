import Config

# External Services URL Configuration Module
# Mycelial Node: URLs > External Services
#
# This module provides URLs for external third-party services.
# Independent of base URLs as these are external dependencies.

config :prismatic, :urls_external,
  # Metadata for mycelial network
  __metadata__: %{
    id: :urls_external,
    category: :urls,
    subcategory: :external,
    version: "2.0.0",
    dependencies: [],
    dependents: [:storage, :search, :ai],
    tags: [:external, :third_party],
    load_strategy: :lazy,
    description: "External service URLs and endpoints"
  },

  # Static URLs (environment-independent)
  openai_api: "https://api.openai.com",
  openai_chat: "https://api.openai.com/v1/chat/completions",
  openai_embeddings: "https://api.openai.com/v1/embeddings",

  # Anthropic API
  anthropic_api: "https://api.anthropic.com",
  anthropic_messages: "https://api.anthropic.com/v1/messages",

  # Czech Registry APIs
  ares_api: "https://ares.gov.cz/ekonomicke-subjekty-v-be/rest",
  justice_api: "https://or.justice.cz/ias/ui",
  cuzk_api: "https://nahlizenidokn.cuzk.cz",

  # OSINT Data Sources
  have_i_been_pwned: "https://haveibeenpwned.com/api/v3",
  shodan_api: "https://api.shodan.io",
  urlscan_api: "https://urlscan.io/api/v1",

  # Environment-specific service URLs
  prod: %{
    meilisearch: System.get_env("MEILISEARCH_URL") || "http://meilisearch:7700",
    kuzudb: System.get_env("KUZUDB_URL"),
    redis: System.get_env("REDIS_URL") || "redis://redis:6379",
    ollama: System.get_env("OLLAMA_URL"),
    lm_studio: nil
  },

  staging: %{
    meilisearch: System.get_env("MEILISEARCH_URL") || "http://meilisearch-staging:7700",
    kuzudb: System.get_env("KUZUDB_URL"),
    redis: System.get_env("REDIS_URL") || "redis://redis-staging:6379",
    ollama: nil,
    lm_studio: nil
  },

  dev: %{
    meilisearch: "http://localhost:7700",
    kuzudb: nil,
    redis: "redis://localhost:6379",
    ollama: "http://localhost:11434",
    lm_studio: "http://localhost:1234"
  },

  test: %{
    meilisearch: "http://localhost:7700",
    kuzudb: nil,
    redis: "redis://localhost:6379",
    ollama: nil,
    lm_studio: nil
  }

# Service health check endpoints
config :prismatic, :urls_external_health,
  meilisearch_health: "/health",
  redis_ping: "PING",
  openai_models: "/v1/models",
  anthropic_health: "/v1/health"

# API key environment variables (reference only, not actual keys)
config :prismatic, :urls_external_auth,
  openai_key_env: "OPENAI_API_KEY",
  anthropic_key_env: "ANTHROPIC_API_KEY",
  meilisearch_key_env: "MEILISEARCH_API_KEY",
  shodan_key_env: "SHODAN_API_KEY"
