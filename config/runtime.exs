import Config

if config_env() == :prod do
  # Database configuration - REQUIRED for production
  database_url = System.fetch_env!("DATABASE_URL")

  # ============================================================================
  # EMAIL CONFIGURATION
  # ============================================================================
  # Mailgun configuration for production email delivery
  mailgun_api_key = System.get_env("MAILGUN_API_KEY")
  mailgun_domain = System.get_env("MAILGUN_DOMAIN") || "prismatic.app"

  # ARCHER SUPREME: Redis configuration from REDIS_URL
  redis_url = System.get_env("REDIS_URL")

  config :prismatic, Prismatic.Repo,
    url: database_url,
    pool_size: String.to_integer(System.get_env("DB_POOL_SIZE") || "15")

  if redis_url && System.get_env("PRISMATIC_DISABLE_REDIS") != "true" do
    redis_uri = URI.parse(redis_url)

    config :prismatic_web, :redis,
      host: redis_uri.host || "localhost",
      port: redis_uri.port || 6379,
      password: redis_uri.userinfo && redis_uri.userinfo |> String.split(":") |> List.last(),
      database: (redis_uri.path && redis_uri.path |> String.trim_leading("/") |> String.to_integer()) || 0,
      pool_size: String.to_integer(System.get_env("REDIS_POOL_SIZE") || "10"),
      timeout: 5000,
      socket_opts: [:inet6],
      sync_connect: false,
      exit_on_disconnection: false
  end

  # MCP Token - REQUIRED for Model Context Protocol authentication
  config :prismatic, :mcp,
    enabled: true,
    token: System.fetch_env!("MCP_TOKEN"),
    require_auth: true,
    rate_limit: %{
      window_ms: 60_000,
      max: 100
    }

  # Production configuration from environment variables
  config :prismatic_audio,
    deepgram_api_key: System.get_env("DEEPGRAM_API_KEY"),
    assemblyai_api_key: System.get_env("ASSEMBLYAI_API_KEY")

  # Configuration for PrismaticClaude Runtime.Adapter
  config :prismatic_claude,
    ollama_base_url: System.get_env("OLLAMA_BASE_URL", "http://localhost:11434"),
    lmstudio_base_url: System.get_env("LMSTUDIO_BASE_URL", "http://localhost:1234"),
    anthropic_api_key: System.get_env("ANTHROPIC_API_KEY")

  # ============================================================================
  # SECURITY: PRODUCTION SECRETS - MUST BE SET VIA ENVIRONMENT VARIABLES
  # ============================================================================
  # These secrets MUST be configured via environment variables in production.
  # No fallbacks are provided - the application will fail to start if missing.

  # JWT Secret - REQUIRED for authentication
  config :prismatic_core, :jwt,
    algorithm: :hs256,
    secret_key: System.fetch_env!("JWT_SECRET"),
    expiration_hours: 24,
    refresh_hours: 168

  # Session Secret - REQUIRED for web sessions
  config :prismatic_web, PrismaticWeb.Endpoint, secret_key_base: System.fetch_env!("SECRET_KEY_BASE")

  config :prismatic_web, PrismaticWeb.Repo,
    url: database_url,
    pool_size: String.to_integer(System.get_env("DB_POOL_SIZE") || "15")

  # ============================================================================
  # LLM PROVIDER CONFIGURATION
  # ============================================================================
  # Configuration for LLM providers used by ProviderManager
  config :prismatic_web, :llm,
    providers: %{
      "openai" => %{
        api_key: System.get_env("OPENAI_API_KEY"),
        timeout: 60_000
      },
      "anthropic" => %{
        api_key: System.get_env("ANTHROPIC_API_KEY"),
        timeout: 60_000
      },
      "ollama" => %{
        base_url: System.get_env("OLLAMA_BASE_URL", "http://localhost:11434"),
        timeout: 120_000
      },
      "lmstudio" => %{
        base_url: System.get_env("LMSTUDIO_BASE_URL", "http://localhost:1234/v1"),
        api_key: System.get_env("LMSTUDIO_API_KEY"),
        timeout: 120_000
      }
    },
    health_check_interval: 30_000

  # Rate limiting configuration for production
  config :prismatic_web, :rate_limiting,
    enabled: true,
    requests_per_minute: 100,
    burst_allowance: 50

  if mailgun_api_key do
    config :prismatic, Prismatic.Mailer,
      adapter: Swoosh.Adapters.Mailgun,
      api_key: mailgun_api_key,
      domain: mailgun_domain
  else
    # Fallback to local adapter if Mailgun not configured
    config :prismatic, Prismatic.Mailer, adapter: Swoosh.Adapters.Local
  end

  # ============================================================================
  # REDIS CONFIGURATION (PLAT-2040)
  # ============================================================================
  # Redis for caching, session storage, and distributed state
  config :prismatic_web, :redis,
    host: System.get_env("REDIS_HOST") || "localhost",
    port: String.to_integer(System.get_env("REDIS_PORT") || "6379"),
    password: System.get_env("REDIS_PASSWORD"),
    database: String.to_integer(System.get_env("REDIS_DATABASE") || "0"),
    pool_size: String.to_integer(System.get_env("REDIS_POOL_SIZE") || "10"),
    timeout: String.to_integer(System.get_env("REDIS_TIMEOUT") || "5000"),
    # Connection options
    socket_opts: [:inet6],
    sync_connect: false,
    exit_on_disconnection: false

  # ============================================================================
  # SECURITY CONFIGURATION
  # ============================================================================
  config :prismatic_web, :security,
    force_ssl: true,
    hsts_max_age: 31_536_000,
    csp_enabled: true,
    rate_limiting_enabled: true
end
