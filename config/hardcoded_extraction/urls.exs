import Config

# Prismatic Platform - URL Configuration
# Extracted from hard-coded values throughout the codebase
#
# Usage: Application.get_env(:prismatic, :urls)[:key]
# Example: Application.get_env(:prismatic, :urls)[:base_url]

config :prismatic, :urls,
  # Base URLs for different environments
  base_url: "http://localhost:4000",
  web_base_url: "http://localhost:4000",

  # API Endpoints
  api_base: "/api",
  mcp_endpoint: "/api/mcp",
  mcp_base_url: "http://localhost:4000/api/mcp",

  # Application Routes
  osint_email_form: "/osint/email",
  osint_reports: "/osint/reports",
  osint_eu_providers: "/osint/eu/providers",
  societies_dashboard: "/societies",

  # External Services
  external_services: %{
    meilisearch: "http://localhost:7700",
    openai_api: "https://api.openai.com",
    github_api: "https://api.github.com",
    gitlab_api: "https://gitlab.com/api/v4"
  },

  # Health Check Endpoints
  health_endpoints: %{
    main: "/health",
    auth: "/auth/health",
    mcp: "/api/mcp/health",
    docs: "/docs/health"
  },

  # Administrative URLs
  admin: %{
    deploy: "/admin/deploy",
    metrics: "/metrics",
    observability: "/observability"
  },

  # Development/Testing URLs
  dev: %{
    test_port: 4001,
    test_base_url: "http://localhost:4001"
  }

# Environment-specific URL configurations
config :prismatic, :environment_urls,
  # Production URLs (will be overridden in prod.exs)
  production: %{
    base_url: System.get_env("BASE_URL") || "https://prismatic-prod.fly.dev",
    mcp_base_url: System.get_env("MCP_BASE_URL") || "https://prismatic-prod.fly.dev/api/mcp"
  },

  # Staging URLs
  staging: %{
    base_url: System.get_env("STAGING_BASE_URL") || "https://prismatic-staging.fly.dev",
    mcp_base_url: System.get_env("STAGING_MCP_BASE_URL") || "https://prismatic-staging.fly.dev/api/mcp"
  }

# CORS and Security URLs
config :prismatic, :security_urls,
  allowed_origins: [
    "http://localhost:4000",
    "http://localhost:4001",
    System.get_env("ALLOWED_ORIGIN_1"),
    System.get_env("ALLOWED_ORIGIN_2")
  ] |> Enum.reject(&is_nil/1)

# Helper function to get environment-specific URL
config :prismatic, :url_helpers,
  get_base_url: fn ->
    case Mix.env() do
      :prod -> Application.get_env(:prismatic, :environment_urls)[:production][:base_url]
      :test -> Application.get_env(:prismatic, :urls)[:dev][:test_base_url]
      _ -> Application.get_env(:prismatic, :urls)[:base_url]
    end
  end