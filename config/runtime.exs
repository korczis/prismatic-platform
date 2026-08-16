import Config

alias Geolix.Adapter.MMDB2

# Safely get config environment (works in both mix and release contexts)
is_prod =
  try do
    Config.config_env() == :prod
  rescue
    # Default to prod for releases
    _ -> true
  end

# Environment configuration (replaces Mix.env() for production compatibility)
# Memory Safety: Use bounded allowlist instead of unbounded String.to_atom/1
#
# The MIX_ENV OS env var is only actually set when a release's deploy
# environment (systemd unit, container, etc.) explicitly exports it as a
# runtime override — e.g. one release artifact built with MIX_ENV=prod reused
# across staging by setting MIX_ENV=staging at deploy time. When it is NOT
# set (the overwhelmingly common case for `mix test`/`mix run`/`mix phx.server`,
# where nothing exports it as an OS env var), this used to silently default to
# :prod, clobbering the correct `config :prismatic, :env, :test` set by
# config/test.exs moments earlier and starting env-gated (non-test) children
# — including the Prompt Library's cache GenServers and the legacy
# PromptQueue/PromptExecutor workers — during test runs. Falling back to
# `Config.config_env()` (already used for `is_prod` above, and always correct
# for both mix tasks and compiled releases, since it reflects the env the
# release was actually built/configured for) fixes this while preserving the
# explicit-override behavior releases rely on.
env_value =
  case System.get_env("MIX_ENV") do
    "prod" ->
      :prod

    "dev" ->
      :dev

    "test" ->
      :test

    "staging" ->
      :staging

    nil ->
      # Config.config_env() can raise in some release/boot contexts (see the
      # is_prod try/rescue above) — guard it the same way instead of letting
      # an unset MIX_ENV var turn into a hard boot crash. Defaults to :prod on
      # rescue, matching is_prod's own "default to prod for releases" choice.
      try do
        Config.config_env()
      rescue
        _ -> :prod
      end

    _other ->
      :prod
  end

# High-level cache configuration with automatic JSON serialization
config :prismatic, Prismatic.Cache,
  default_ttl: to_timeout(hour: 1),
  namespace_separator: ":",
  serializer: Jason,
  enable_fallback: true

# Prismatic app Redis configuration (legacy - being phased out)
config :prismatic, Prismatic.Cache.Redis,
  url: System.get_env("REDIS_URL") || "redis://localhost:6379/0",
  host: System.get_env("REDIS_HOST") || "localhost",
  port: String.to_integer(System.get_env("REDIS_PORT") || "6379"),
  password: System.get_env("REDIS_PASSWORD"),
  database: String.to_integer(System.get_env("REDIS_DATABASE") || "0"),
  pool_size: String.to_integer(System.get_env("REDIS_POOL_SIZE") || "10"),
  timeout: String.to_integer(System.get_env("REDIS_TIMEOUT") || "5000"),
  name: :redis,
  # Connection options for reliability
  socket_opts: [],
  sync_connect: false,
  exit_on_disconnection: false

config :prismatic, env: env_value

# OSINT Core circuit breaker Redis configuration
config :prismatic_osint_core, :circuit_breaker,
  failure_threshold: String.to_integer(System.get_env("CIRCUIT_BREAKER_FAILURE_THRESHOLD") || "5"),
  recovery_timeout: String.to_integer(System.get_env("CIRCUIT_BREAKER_RECOVERY_TIMEOUT") || "30000"),
  success_threshold: String.to_integer(System.get_env("CIRCUIT_BREAKER_SUCCESS_THRESHOLD") || "3"),
  redis_enabled: System.get_env("CIRCUIT_BREAKER_REDIS_ENABLED", "true") == "true",
  ets_cache_ttl: String.to_integer(System.get_env("CIRCUIT_BREAKER_ETS_CACHE_TTL") || "5000")

# PrismaticStorageRedis adapter configuration for distributed storage
config :prismatic_storage_redis, PrismaticStorageRedis,
  host: System.get_env("REDIS_HOST") || "localhost",
  port: String.to_integer(System.get_env("REDIS_PORT") || "6379"),
  password: System.get_env("REDIS_PASSWORD"),
  database: String.to_integer(System.get_env("REDIS_STORAGE_DATABASE") || "1"),
  pool_size: String.to_integer(System.get_env("REDIS_POOL_SIZE") || "10"),
  timeout: String.to_integer(System.get_env("REDIS_TIMEOUT") || "5000"),
  max_connections: 50,
  ssl: System.get_env("REDIS_SSL") == "true",
  reconnect_interval: 1_000

# ============================================================================
# REDIS CONFIGURATION (PLAT-2040) - ALL ENVIRONMENTS
# ============================================================================
# Redis for distributed caching, session storage, and agent state management
# Provides 10-100× performance improvement for LLM responses, sessions, and lookups

# PrismaticWeb Redis configuration for session storage and caching
config :prismatic_web, :redis,
  host: System.get_env("REDIS_HOST") || "localhost",
  port: String.to_integer(System.get_env("REDIS_PORT") || "6379"),
  password: System.get_env("REDIS_PASSWORD"),
  database: String.to_integer(System.get_env("REDIS_DATABASE") || "0"),
  pool_size: String.to_integer(System.get_env("REDIS_POOL_SIZE") || "10"),
  timeout: String.to_integer(System.get_env("REDIS_TIMEOUT") || "5000"),
  socket_opts: [],
  sync_connect: false,
  # ============================================================================
  # Database configuration - Optional for staging, required for production
  # DATABASE CONFIGURATION (PRODUCTION)
  # ============================================================================
  # Support both DATABASE_URL and explicit DB_* environment variables
  # Explicit config is needed for IPv6 addresses on Fly.io private networking

  exit_on_disconnection: false

# Prismatic Web environment configuration (fixes Mix.env() production crashes)
config :prismatic_web, mix_env: env_value

if is_prod do
  db_host = System.get_env("DB_HOST")
  db_port = System.get_env("DB_PORT")
  db_user = System.get_env("DB_USER")
  db_pass = System.get_env("DB_PASSWORD")
  db_name = System.get_env("DB_NAME")
  database_url = System.get_env("DATABASE_URL")

  db_config =
    if db_host do
      # Use explicit configuration for IPv6 support
      [
        hostname: db_host,
        port: String.to_integer(db_port || "5432"),
        username: db_user || "postgres",
        password: db_pass,
        database: db_name || "prismatic_prod",
        pool_size: String.to_integer(System.get_env("DB_POOL_SIZE") || "20"),
        # IPv6 socket options for Fly.io private networking
        socket_options: [:inet6],
        # Performance-critical connection options
        queue_target: 50,
        queue_interval: 1000,
        timeout: 15_000,
        # Prepared statement caching for 20-40% faster queries
        prepare: :named,
        # Disable stacktraces in production for performance
        stacktrace: false,
        log: false,
        # TCP keepalives for dead connection detection
        parameters: [
          application_name: "prismatic_prod",
          tcp_keepalives_idle: "300",
          tcp_keepalives_interval: "15",
          tcp_keepalives_count: "3",
          # Statement timeout: kill runaway queries at PG level (15s production safety net)
          # Matches the connection timeout: 15_000 above
          statement_timeout: "15000"
        ]
      ]
    else
      # Fall back to URL-based config (works for IPv4 and hostnames)
      [
        url: database_url || "ecto://postgres:postgres@localhost/prismatic_staging",
        pool_size: String.to_integer(System.get_env("DB_POOL_SIZE") || "20"),
        # IPv6 socket options for Fly.io private networking (ECTO_IPV6=true)
        socket_options: if(System.get_env("ECTO_IPV6") in ~w(true 1), do: [:inet6], else: []),
        queue_target: 50,
        queue_interval: 1000,
        timeout: 15_000,
        prepare: :named,
        stacktrace: false,
        log: false,
        # Statement timeout: kill runaway queries at PG level
        parameters: [
          application_name: "prismatic_prod",
          statement_timeout: "15000"
        ]
      ]
    end

  # ============================================================================
  # EMAIL CONFIGURATION
  # ============================================================================
  # Mailgun configuration for production email delivery
  mailgun_api_key = System.get_env("MAILGUN_API_KEY")
  mailgun_domain = System.get_env("MAILGUN_DOMAIN") || "prismatic.app"

  # Session Secret - Optional for staging, required for production
  # HTTP binding configuration for Fly.io (required to listen on 0.0.0.0:8080)
  port = String.to_integer(System.get_env("PORT") || "8080")
  host = System.get_env("PHX_HOST") || "prismatic-platform.com"

  # Use PHX_SERVER env var to enable/disable the server
  # This is the standard Phoenix way for releases
  server = System.get_env("PHX_SERVER") in ["true", "1"]

  # ============================================================================
  # SECURITY: PRODUCTION SECRETS - MUST BE SET VIA ENVIRONMENT VARIABLES
  # ============================================================================
  # These secrets MUST be configured via environment variables in production.
  # No fallbacks are provided - the application will fail to start if missing.

  # JWT Secret - REQUIRED in production, no fallbacks provided
  jwt_secret = System.get_env("JWT_SECRET")

  # MCP Token - REQUIRED in true production, nil-fallback only for :staging
  # Staging keeps require_auth: false so a nil token does not lock out tooling;
  # any future tightening should set require_auth: true and demand MCP_TOKEN
  # everywhere. Production MUST fail loud at boot if the env var is missing
  # rather than silently substitute a known shared secret (#1502, SEAL pillar).
  mcp_token = System.get_env("MCP_TOKEN")

  mcp_token =
    cond do
      is_binary(mcp_token) and byte_size(mcp_token) > 0 ->
        mcp_token

      env_value == :staging ->
        require Logger

        Logger.warning("MCP_TOKEN not set in staging; MCP endpoint will reject all authenticated requests")

        nil

      true ->
        raise """
        MCP_TOKEN environment variable is required in production.
        Generate a secure token with: mix phx.gen.secret 48
        Set via: fly secrets set MCP_TOKEN=your_generated_token
        """
    end

  config :prismatic, Prismatic.Embeddings.Providers.Ollama,
    base_url: System.get_env("OLLAMA_BASE_URL", "http://localhost:11434"),
    model: System.get_env("OLLAMA_EMBEDDINGS_MODEL", "nomic-embed-text"),
    dimensions: 768,
    timeout: 30_000

  # ============================================================================
  # OLLAMA LOCAL LLM CONFIGURATION
  # ============================================================================
  # Production deployment: prismatic-ollama.internal:11434 (Fly.io internal network)
  # Development: localhost:11434
  # Deploy script: ./scripts/deploy-ollama.sh
  config :prismatic, Prismatic.LLM.Adapters.OllamaAdapter,
    base_url: System.get_env("OLLAMA_BASE_URL", "http://localhost:11434"),
    default_model: System.get_env("OLLAMA_DEFAULT_MODEL", "qwen3:8b"),
    timeout: String.to_integer(System.get_env("OLLAMA_TIMEOUT", "120000"))

  config :prismatic, Prismatic.Repo, db_config

  # Admin tier: migrations, maintenance, and operational queries
  config :prismatic, :db_pool_admin,
    pool_size: String.to_integer(System.get_env("DB_ADMIN_POOL_SIZE") || "5"),
    # ============================================================================
    # TIERED CONNECTION POOL ARCHITECTURE (2026-03-11)
    # ============================================================================
    queue_target: 1000,
    queue_interval: 10_000,
    # Admin ops may run longer (migrations, VACUUM)
    # Four production tiers, each with dedicated connection budget.
    # Configure these env vars in fly.toml [env] or via: fly secrets set
    #
    # Tier 1 - Web pool (critical path): DB_POOL_SIZE=20
    timeout: 600_000,
    parameters: [
      application_name: "prismatic_admin",
      # No statement timeout for admin ops (migrations must complete)
      #   Serves LiveView connections, HTTP request handlers, and synchronous API calls.
      #   Already configured above via db_config using DB_POOL_SIZE env var.
      #
      # Tier 2 - Background pool (Oban jobs): DB_BACKGROUND_POOL_SIZE=15
      #   Serves 26 Oban workers across 3 instances (prismatic=8, czech_courts=11, web=7).
      statement_timeout: "0",
      maintenance_work_mem: "256MB"
    ]

  # Analytics tier: reporting and aggregation queries
  #   Connections are held only during active query execution (typically <100ms),
  #   so 15 connections comfortably serve 26 concurrent workers.
  #
  # Tier 3 - Analytics pool (reporting): DB_ANALYTICS_POOL_SIZE=10
  #   Serves long-running reporting queries, dashboards, and aggregations.
  config :prismatic, :db_pool_analytics,
    pool_size: String.to_integer(System.get_env("DB_ANALYTICS_POOL_SIZE") || "10"),
    queue_target: 500,
    queue_interval: 5000,
    # Analytics queries may run longer - 5 minute timeout
    #   Isolated to prevent analytics workloads from blocking web request handling.
    #
    # Tier 4 - Admin pool (migrations, maintenance): DB_ADMIN_POOL_SIZE=5
    #   Serves migration runs, VACUUM operations, and administrative queries.
    #   Small pool prevents maintenance ops from consuming web capacity.
    timeout: 300_000,
    parameters: [
      application_name: "prismatic_analytics",
      statement_timeout: "300000",
      # Analytics reads can afford higher work_mem for complex aggregations
      #
      # Total connection budget: 20 + 15 + 10 + 5 = 50 connections per node.
      # PostgreSQL max_connections should be set to at least 60 (50 + 10 reserved).
      # Background tier: Oban job processing pool
      # All three Oban instances (prismatic, czech_courts, prismatic_web) use Prismatic.Repo.
      # The 26-worker limit (from oban.exs + performance_optimizations.exs) ensures
      # background jobs cannot exceed the 15-connection budget during peak contention.
      work_mem: "64MB"
    ]

  config :prismatic, :db_pool_background,
    pool_size: String.to_integer(System.get_env("DB_BACKGROUND_POOL_SIZE") || "15"),
    queue_target: 200,
    queue_interval: 2000,
    timeout: 30_000,
    parameters: [
      application_name: "prismatic_background",
      statement_timeout: "30000",
      # Async commit acceptable for background jobs (2-5x write throughput)
      synchronous_commit: "off"
    ]

  config :prismatic, :mcp,
    enabled: true,
    token: mcp_token,
    # Disabled for staging
    require_auth: false,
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

  if is_nil(jwt_secret) do
    raise """
    JWT_SECRET environment variable is required in production.
    Generate a secure JWT secret with: mix phx.gen.secret 64
    Set via: fly secrets set JWT_SECRET=your_generated_secret
    """
  end

  # SECRET_KEY_BASE - REQUIRED in production, no fallbacks provided
  secret_key_base = System.get_env("SECRET_KEY_BASE")

  # SECURITY/RELIABILITY (P0): every `use Joken.Config` module in the
  # umbrella (PrismaticPerimeter(Web).Security.Token — PrismaticWeb.Auth.JWT
  # was a third consumer but has since been removed as dead code, see
  # jwt_removal_regression_test.exs) generates its sign/verify functions to
  # dispatch to `Joken.Signer.parse_config(:default_signer)`, which reads
  # the module-agnostic `config :joken, default_signer` namespace. That key
  # was previously configured ONLY in config/test.exs, so JWT
  # generation/verification were failing closed (Joken.Error
  # :no_default_signer) in dev/prod. Wire the already-validated jwt_secret
  # through so the real signing path is both functional and non-hardcoded.
  config :joken, default_signer: jwt_secret

  config :prismatic_core, :jwt,
    algorithm: :hs256,
    secret_key: jwt_secret,
    expiration_hours: 24,
    refresh_hours: 168

  if is_nil(secret_key_base) do
    raise """
    SECRET_KEY_BASE environment variable is required in production.
    Generate a secure secret with: mix phx.gen.secret
    Set via: fly secrets set SECRET_KEY_BASE=your_generated_secret
    """
  end

  # GDPR_TOKEN_SECRET - REQUIRED in production, no fallbacks provided.
  #
  # SECURITY (P0): signs/verifies GDPR erasure and data-export authorization
  # tokens (PrismaticVisitorIntelligence.GDPR.TokenSecret). A missing or
  # hardcoded secret here means erasure/export tokens are forgeable — any
  # holder of a valid-looking token could trigger deletion or exfiltrate
  # another data subject's export. Fail closed rather than default.
  gdpr_token_secret = System.get_env("GDPR_TOKEN_SECRET")

  # Mirrors TokenSecret.fetch!/0's own minimum-length check so a too-short
  # secret fails the boot-time raise here, not the first GDPR erasure/export
  # request served in production.
  if is_nil(gdpr_token_secret) or byte_size(gdpr_token_secret) < 32 do
    raise """
    GDPR_TOKEN_SECRET environment variable is required in production and
    must be at least 32 bytes.
    It signs GDPR erasure/export authorization tokens — without a real
    secret those tokens are forgeable.
    Generate a secure secret with: mix phx.gen.secret 64
    Set via: fly secrets set GDPR_TOKEN_SECRET=your_generated_secret
    """
  end

  # Get LiveView signing salt - REQUIRED for WebSocket connections
  live_view_signing_salt =
    System.get_env("LIVE_VIEW_SIGNING_SALT") ||
      raise """
      LIVE_VIEW_SIGNING_SALT environment variable is required in production.
      Generate with: mix phx.gen.secret 32
      Set via: fly secrets set LIVE_VIEW_SIGNING_SALT=your_generated_salt
      """

  # AI_DRIFT_AUDIT_SIGNING_KEY - warn-only if unset, in every environment
  # including true :prod.
  #
  # SECURITY (P0): signs AiDrift.HrDecisionMonitor.AuditTrail HR decision
  # audit records. This was originally a boot-time `raise` in true :prod
  # (nil-fallback only for :staging, mirroring MCP_TOKEN above), but an
  # AI-review round correctly flagged that as a fresh, unverified outage
  # risk: this is a brand-new required var, nothing in this diff confirms
  # it is actually provisioned on the live deployment, and a missing value
  # would crash the ENTIRE app at boot — not just the HR-audit feature —
  # on the very next deploy. Downgraded to warn-only everywhere. The real
  # fail-closed guarantee still holds: AuditTrail.get_audit_signing_key/0
  # itself raises outside :dev/:test the first time an HR decision is
  # actually recorded with no key configured (its own dev/test-vs-raise
  # logic), so a missing key fails one feature at first use, not the boot.
  audit_signing_key =
    case System.get_env("AI_DRIFT_AUDIT_SIGNING_KEY") do
      key when is_binary(key) and byte_size(key) > 0 ->
        key

      _ ->
        require Logger

        Logger.warning(
          "AI_DRIFT_AUDIT_SIGNING_KEY not set; HR decision audit-trail writes will raise " <>
            "on first use outside :dev/:test. Generate with: mix phx.gen.secret 64. " <>
            "Set via: fly secrets set AI_DRIFT_AUDIT_SIGNING_KEY=your_generated_secret"
        )

        nil
    end

  # CER_WEBHOOK_HMAC_SECRET - warn-only if unset, in every environment
  # including true :prod. Same rationale and history as
  # AI_DRIFT_AUDIT_SIGNING_KEY above: downgraded from a boot-time raise to
  # avoid an unverified outage risk on the next deploy. The real
  # fail-closed guarantee still holds via WebhookDelivery.hmac_secret/0,
  # which raises outside :dev/:test the first time an outbound CER/NIS2
  # webhook is actually delivered with no secret configured.
  cer_webhook_hmac_secret =
    case System.get_env("CER_WEBHOOK_HMAC_SECRET") do
      secret when is_binary(secret) and byte_size(secret) > 0 ->
        secret

      _ ->
        require Logger

        Logger.warning(
          "CER_WEBHOOK_HMAC_SECRET not set; outbound CER/NIS2 webhook deliveries will " <>
            "raise on first attempt outside :dev/:test. Generate with: " <>
            "mix phx.gen.secret 64. Set via: fly secrets set CER_WEBHOOK_HMAC_SECRET=your_generated_secret"
        )

        nil
    end

  config :ai_drift, :audit_signing_key, audit_signing_key

  config :prismatic_cer, :webhook_hmac_secret, cer_webhook_hmac_secret

  config :prismatic_visitor_intelligence, :gdpr_token_secret, gdpr_token_secret

  # SECURITY (P0): Endpoint session signing salts SHOULD be supplied via env
  # in production. The endpoint modules embed @session_signing_salt at
  # compile-time (System.get_env/2 module attribute), so this validates that
  # the release was built with these env vars set. If a release was compiled
  # with the dev fallback baked in, hardcoded salts are in the release
  # tarball — anyone with the artifact can forge cookies.
  #
  # This is warn-only, not raise, for all six vars including the two brand
  # -new ones (APP_IDE_SESSION_SIGNING_SALT, IR_PVM_WEB_SESSION_SIGNING_SALT)
  # this commit introduces. An earlier version of this fix had those two
  # `raise` at boot in true :prod, on the theory that both endpoints are
  # unconditionally started so a missing salt should refuse to boot rather
  # than silently run with the dev fallback. An AI-review round correctly
  # flagged that as an unverified outage risk: nothing in this diff confirms
  # either var is actually provisioned on the live deployment, and a missing
  # value would crash the ENTIRE app at boot on the next deploy — not just
  # forge-cookie exposure for one feature. Downgraded to warn-only,
  # consistent with the four pre-existing vars below.
  #
  # This is a real, currently-unclosed gap either way: a warn-only check
  # running at BOOT of an already-compiled release cannot un-bake a literal
  # that was already embedded at compile time — it can only tell an
  # operator after the fact. `PrismaticWeb.Endpoint` uses a stronger
  # runtime-resolved MFA (`PrismaticWeb.SessionSalt.fetch!/0`) that survives
  # `init_mode: :compile` in :prod specifically to close this gap, but that
  # module's own config wiring is currently incomplete (`:prismatic_web,
  # :session_signing_salt` is never populated in ANY env, including this
  # very block — see PrismaticWeb.SessionSaltRegressionTest, 2 of 7 tests
  # failing as of this commit), so adopting the same MFA pattern here would
  # propagate a demonstrably broken mechanism rather than a proven one.
  # Fixing that wiring, and then properly closing this gap for app_ide/
  # ir_pvm_web/hawkeye/perimeter-legacy, is tracked separately (#1925) and
  # out of scope for this fix.
  for {var, app} <- [
        {"PRISMATIC_SESSION_SIGNING_SALT", :prismatic_web},
        {"SPARKLINE_SESSION_SIGNING_SALT", :sparkline},
        {"PERIMETER_SESSION_SIGNING_SALT", :prismatic_perimeter_web},
        {"APP_IDE_SESSION_SIGNING_SALT", :app_ide},
        {"IR_PVM_WEB_SESSION_SIGNING_SALT", :prismatic_ir_pvm_web},
        {"HAWKEYE_SESSION_SIGNING_SALT", :prismatic_hawkeye_web}
      ] do
    if is_nil(System.get_env(var)) and
         Application.spec(app, :vsn) != nil do
      IO.warn("""
      #{var} is not set at runtime. The #{app} endpoint will use the
      dev-fallback signing salt embedded at compile time. This is acceptable
      only for dev/test. For production, rebuild the release with the env
      var set so the salt is unique per deployment.

      Generate with: mix phx.gen.secret 32
      Set via: fly secrets set #{var}=<generated_salt>
      """)
    end
  end

  # Build secure check_origin patterns without hardcoded app names
  build_check_origin_patterns = fn host ->
    base_patterns = [
      "https://#{host}",
      "https://www.#{host}",
      "wss://#{host}",
      "wss://www.#{host}"
    ]

    fly_patterns =
      case System.get_env("FLY_APP_NAME") do
        nil ->
          []

        app ->
          [
            "https://#{app}.fly.dev",
            "wss://#{app}.fly.dev"
          ]
      end

    base_patterns ++ fly_patterns
  end

  config :prismatic_web, PrismaticWeb.Endpoint,
    url: [host: host, port: 443, scheme: "https"],
    http: [
      ip: {0, 0, 0, 0},
      port: port
    ],
    server: server,
    secret_key_base: secret_key_base,
    live_view: [signing_salt: live_view_signing_salt],
    check_origin: build_check_origin_patterns.(host)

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
        # Production: http://prismatic-ollama.internal:11434
        # Development: http://localhost:11434
        base_url: System.get_env("OLLAMA_BASE_URL", "http://localhost:11434"),
        timeout: 120_000,
        max_retries: 3,
        retry_delay: 1_000,
        # Preferred models for different tasks
        models: %{
          code: System.get_env("OLLAMA_CODE_MODEL", "qwen3:8b"),
          analysis: System.get_env("OLLAMA_ANALYSIS_MODEL", "qwen3:8b"),
          embeddings: System.get_env("OLLAMA_EMBEDDINGS_MODEL", "nomic-embed-text")
        },
        # Health check configuration
        health_endpoint: "/api/tags",
        health_timeout: 5_000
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
  # M3 OSINT INFRASTRUCTURE CONFIGURATION
  # ============================================================================
  # Import M3 production configuration if available
  # Includes: WebFetch, MicroCrawler, HtmlExtract, Meilisearch, WebDocument, SearchQuery
  _m3_config_path = Path.join(__DIR__, "m3_production.exs")
  maxmind_license_key = System.get_env("MAXMIND_LICENSE_KEY")

  geolix_databases =
    if maxmind_license_key do
      # Auto-download from MaxMind API using license key
      [
        %{
          id: :city,
          adapter: MMDB2,
          source:
            "https://download.maxmind.com/app/geoip_download?edition_id=GeoLite2-City&license_key=#{maxmind_license_key}&suffix=tar.gz"
        },
        %{
          id: :asn,
          adapter: MMDB2,
          source:
            "https://download.maxmind.com/app/geoip_download?edition_id=GeoLite2-ASN&license_key=#{maxmind_license_key}&suffix=tar.gz"
        }
      ]
    else
      # Fallback to local files if no license key
      [
        %{
          id: :city,
          adapter: MMDB2,
          source: Path.join(:code.priv_dir(:prismatic), "maxmind/GeoLite2-City.mmdb")
        },
        %{
          id: :asn,
          adapter: MMDB2,
          source: Path.join(:code.priv_dir(:prismatic), "maxmind/GeoLite2-ASN.mmdb")
        }
      ]
    end

  # ============================================================================
  # AI DRIFT REPO CONFIGURATION
  # ============================================================================
  # AI Drift shares the main database with separate migration tracking table.
  # Only configure if AI_DRIFT_DATABASE_URL is set or db_host is available.
  ai_drift_db_config =
    cond do
      db_host ->
        [
          hostname: db_host,
          port: String.to_integer(db_port || "5432"),
          username: db_user || "postgres",
          password: db_pass,
          database: System.get_env("AI_DRIFT_DB_NAME", db_name || "prismatic_prod"),
          pool_size: String.to_integer(System.get_env("AI_DRIFT_DB_POOL_SIZE") || "10"),
          socket_options: [:inet6],
          migration_source: "ai_drift_schema_migrations"
        ]

      System.get_env("AI_DRIFT_DATABASE_URL") ->
        [
          url: System.get_env("AI_DRIFT_DATABASE_URL"),
          pool_size: String.to_integer(System.get_env("AI_DRIFT_DB_POOL_SIZE") || "10"),
          migration_source: "ai_drift_schema_migrations"
        ]

      true ->
        # No dedicated AI Drift DB - Repo won't be started
        [
          url: "ecto://localhost/prismatic_prod",
          pool_size: 1,
          migration_source: "ai_drift_schema_migrations"
        ]
    end

  # ============================================================================
  # HAWKEYE REPO CONFIGURATION
  # ============================================================================
  # Hawkeye uses dedicated database for hard isolation
  hawkeye_db_config =
    if db_host do
      # Use explicit configuration for IPv6 support (same as main repos but different DB)
      [
        hostname: db_host,
        port: String.to_integer(db_port || "5432"),
        username: db_user || "postgres",
        password: db_pass,
        database: System.get_env("HAWKEYE_DB_NAME", "hawkeye_prod"),
        pool_size: String.to_integer(System.get_env("HAWKEYE_DB_POOL_SIZE") || "10"),
        # IPv6 socket options for Fly.io private networking
        socket_options: [:inet6]
      ]
    else
      if System.get_env("HAWKEYE_DATABASE_URL") do
        [
          url: System.get_env("HAWKEYE_DATABASE_URL"),
          pool_size: String.to_integer(System.get_env("HAWKEYE_DB_POOL_SIZE") || "10")
        ]
      else
        # No dedicated Hawkeye DB - Repo won't be started
        [
          url: "ecto://localhost/hawkeye_prod",
          pool_size: 1
        ]
      end
    end

  # ============================================================================
  # SPARKLINE REPO CONFIGURATION
  # ============================================================================
  # Sparkline uses dedicated database for content analysis platform.
  # Only configure if SPARKLINE_DATABASE_URL is explicitly set or db_host
  # is provided. Without its own database, Sparkline runs without Repo.
  sparkline_db_config =
    cond do
      db_host ->
        [
          hostname: db_host,
          port: String.to_integer(db_port || "5432"),
          username: db_user || "postgres",
          password: db_pass,
          database: System.get_env("SPARKLINE_DB_NAME", "sparkline_prod"),
          pool_size: String.to_integer(System.get_env("SPARKLINE_DB_POOL_SIZE") || "10"),
          socket_options: [:inet6]
        ]

      System.get_env("SPARKLINE_DATABASE_URL") ->
        [
          url: System.get_env("SPARKLINE_DATABASE_URL"),
          pool_size: String.to_integer(System.get_env("SPARKLINE_DB_POOL_SIZE") || "10")
        ]

      true ->
        # No Sparkline-specific DB configured - Repo won't be started
        [
          url: "ecto://localhost/sparkline_prod",
          pool_size: 1
        ]
    end

  # Sparkline Web Endpoint Configuration
  sparkline_port = String.to_integer(System.get_env("SPARKLINE_PORT") || "4002")
  sparkline_host = System.get_env("SPARKLINE_HOST") || host

  meilisearch_host =
    System.get_env("MEILISEARCH_HOST") ||
      System.get_env("MEILISEARCH_URL") ||
      "http://localhost:7700"

  meilisearch_api_key =
    System.get_env("MEILISEARCH_API_KEY") ||
      System.get_env("MEILISEARCH_MASTER_KEY")

  config :ai_drift, AiDrift.Repo, ai_drift_db_config

  # Configure AI Drift with ecto_repos for migrations
  config :ai_drift,
    ecto_repos: [AiDrift.Repo],
    enable_hr_monitoring: true,
    enable_production: true

  config :geolix, databases: geolix_databases

  # NOTE: import_config is not allowed in runtime.exs
  # if File.exists?(m3_config_path) do
  #   import_config "m3_production.exs"
  # end

  # Issues system configuration
  config :prismatic, Prismatic.Issues,
    auto_start: true,
    extraction_mode: :hybrid,
    default_external_system: :gitlab,
    auto_sync_on_completion: System.get_env("GITLAB_AUTO_SYNC_ON_COMPLETION", "true") == "true",
    external_systems: [
      gitlab: [
        enabled: System.get_env("GITLAB_ENABLED", "true") == "true",
        project_id: System.get_env("GITLAB_PROJECT_ID") || "korczis/prismatic-platform",
        token: System.get_env("GITLAB_TOKEN")
      ]
    ],
    webhooks: [
      enabled: System.get_env("ISSUES_WEBHOOKS_ENABLED", "false") == "true",
      url: System.get_env("ISSUES_WEBHOOK_URL")
    ],
    telemetry: [enabled: true]

  # ============================================================================
  # GITLAB ISSUE TRACKING CONFIGURATION (ARCHER SUPREME - 2025-12-11)
  # ============================================================================
  # Bidirectional issue synchronization with GitLab
  # Provides: Create, Update, Close, Comment sync, Label mapping, MR linking
  config :prismatic, Prismatic.Issues.Adapters.GitLab,
    enabled: System.get_env("GITLAB_ENABLED", "true") == "true",
    token: System.get_env("GITLAB_TOKEN"),
    project_id: System.get_env("GITLAB_PROJECT_ID") || "korczis/prismatic-platform",
    api_base: System.get_env("GITLAB_API_BASE") || "https://gitlab.com/api/v4",
    auto_sync: System.get_env("GITLAB_AUTO_SYNC", "true") == "true",
    sync_interval_ms: String.to_integer(System.get_env("GITLAB_SYNC_INTERVAL") || "300000"),
    label_mapping: %{
      architecture: "type::architecture",
      implementation: "type::implementation",
      testing: "type::testing",
      documentation: "type::documentation",
      bug: "type::bug",
      enhancement: "type::enhancement",
      osint: "domain::osint",
      compliance: "domain::compliance",
      quality: "domain::quality"
    }

  # GlossaryIndexer Meilisearch config (prismatic app)
  config :prismatic, :meilisearch,
    host: meilisearch_host,
    api_key: meilisearch_api_key

  config :prismatic_dd, :scheduler,
    enabled: System.get_env("DD_SCHEDULER_ENABLED", "true") == "true",
    intervals: %{
      forbes: 168,
      parliament: 24,
      senate: 24,
      local_gov: 168,
      sanctions: 24,
      pep: 24,
      top_firms: 24,
      ares_sweep: 24,
      isir: 24,
      isds: 168,
      court_parties: 24
    }

  # ============================================================================
  # DUE DILIGENCE (DD) CONFIGURATION
  # ============================================================================
  # DD stores entities, cases, and graph relationships as JSON files on disk.
  # In production, use the persistent volume mount (/app/data) so data survives
  # deploys. The release directory is read-only.
  config :prismatic_dd,
    data_dir: System.get_env("DD_DATA_DIR") || "/app/data/dd",
    persist_to_postgres: System.get_env("DD_PERSIST_TO_POSTGRES", "true") == "true",
    # ============================================================================
    # MEILISEARCH CONFIGURATION
    repo: Prismatic.Repo

  # ============================================================================
  # ============================================================================
  # PRISMATIC IR/PVM REPO CONFIGURATION
  # Meilisearch for full-text search with instant results and typo tolerance
  # ============================================================================
  # Env var fallback chain: MEILISEARCH_HOST (Fly secret) > MEILISEARCH_URL (fly.toml) > localhost
  # PrismaticIrPvm shares the same database as the main repos
  config :prismatic_hawkeye, PrismaticHawkeye.Repo, hawkeye_db_config

  config :prismatic_ir_pvm, PrismaticIrPvm.Repo, db_config

  # ============================================================================
  # API key: MEILISEARCH_API_KEY (Fly secret) > MEILISEARCH_MASTER_KEY (legacy)

  # OSINT SOURCES API KEYS CONFIGURATION
  # ============================================================================
  # Hlídač státu (Czech State Watchdog) - Public contracts and transparency data
  config :prismatic_osint_sources,
    hlidac_statu_api_key: System.get_env("HLIDAC_STATU_API_KEY")

  # ============================================================================
  # DUCKDB CONFIGURATION (PRODUCTION)
  # ============================================================================
  # Use in-memory database in production since knowledge base file is not deployed
  # This allows the app to start without the .claude/prismatic-knowledge.duckdb file
  config :prismatic_storage_duckdb, :use_memory_db, true

  # PrismaticStorageMeilisearch adapter config
  config :prismatic_storage_meilisearch,
    host: meilisearch_host,
    api_key: meilisearch_api_key,
    index_name: System.get_env("MEILISEARCH_INDEX") || "prismatic_production",
    timeout: String.to_integer(System.get_env("MEILISEARCH_TIMEOUT") || "10000"),
    max_results: String.to_integer(System.get_env("MEILISEARCH_MAX_RESULTS") || "1000"),
    primary_key: "id"

  if System.get_env("API_SERVICE_ENABLED") == "true" do
    api_port = String.to_integer(System.get_env("API_PORT") || "4004")
    api_host = System.get_env("API_HOST", "localhost")

    # SECURITY (P0): check_origin MUST validate request origin in production.
    # Previously `check_origin: false` accepted any Origin header, enabling
    # cross-site WebSocket hijacking. We now reuse build_check_origin_patterns/1
    # (HTTPS + WSS on API_HOST, plus Fly.dev fallbacks) — the same pattern
    # `prismatic_web` uses on line 361.
    #
    # Override via API_CHECK_ORIGIN_OVERRIDE (comma-separated list) for advanced
    # deployments needing custom allowlists.
    api_check_origin =
      case System.get_env("API_CHECK_ORIGIN_OVERRIDE") do
        nil ->
          build_check_origin_patterns.(api_host)

        override ->
          override |> String.split(",") |> Enum.map(&String.trim/1)
      end

    # SECURITY (P0): CORS must NOT default to wildcard "*". A wildcard with
    # credentials/auth headers is the canonical CORS misconfiguration that
    # enables credential theft from any origin. Default is now empty (no
    # cross-origin requests permitted) — operators MUST explicitly set
    # API_CORS_ORIGINS to a comma-separated list of trusted origins.
    api_cors_origins =
      case System.get_env("API_CORS_ORIGINS") do
        nil ->
          []

        "" ->
          []

        "*" ->
          # Explicit wildcard requires opt-in via API_CORS_ALLOW_WILDCARD=true
          # to prevent accidental wide-open deployments.
          if System.get_env("API_CORS_ALLOW_WILDCARD") == "true" do
            ["*"]
          else
            raise """
            API_CORS_ORIGINS=* is forbidden in production unless
            API_CORS_ALLOW_WILDCARD=true is explicitly set. Use a
            comma-separated list of trusted origins instead, e.g.:
              API_CORS_ORIGINS=https://app.example.com,https://admin.example.com
            """
          end

        value ->
          value |> String.split(",") |> Enum.map(&String.trim/1) |> Enum.reject(&(&1 == ""))
      end

    config :prismatic_api, PrismaticApi.Endpoint,
      url: [host: api_host, port: 443, scheme: "https"],
      http: [port: api_port, ip: {0, 0, 0, 0}],
      secret_key_base: secret_key_base,
      check_origin: api_check_origin,
      server: true

    config :prismatic_api,
      auto_scan_on_start: System.get_env("AUTO_SCAN_ON_START", "true") == "true",
      rescan_interval_ms: String.to_integer(System.get_env("RESCAN_INTERVAL_MS") || "300000"),
      swagger_ui_enabled: System.get_env("SWAGGER_UI_ENABLED", "true") == "true",
      api_cors_origins: api_cors_origins,
      api_rate_limit: String.to_integer(System.get_env("API_RATE_LIMIT") || "1000"),
      dispatch_timeout: String.to_integer(System.get_env("API_DISPATCH_TIMEOUT") || "30000"),
      cache_ttl: String.to_integer(System.get_env("API_CACHE_TTL") || "300")
  end

  # Multi-layer caching configuration for visitor intelligence
  config :prismatic_visitor_intelligence, :cache,
    redis: [
      host: System.get_env("REDIS_HOST") || "localhost",
      port: String.to_integer(System.get_env("REDIS_PORT") || "6379"),
      password: System.get_env("REDIS_PASSWORD"),
      database: String.to_integer(System.get_env("VISITOR_REDIS_DB") || "2")
    ],
    # 1 hour
    ets_ttl: String.to_integer(System.get_env("VISITOR_ETS_TTL") || "3600000"),
    # 24 hours
    redis_ttl: String.to_integer(System.get_env("VISITOR_REDIS_TTL") || "86400000")

  # Cost tracking and budget monitoring configuration
  config :prismatic_visitor_intelligence, :cost_tracking,
    # Enable cost tracking
    enabled: System.get_env("COST_TRACKING_ENABLED", "true") == "true",
    # Budget limits in USD
    daily_budget: String.to_float(System.get_env("DAILY_BUDGET_USD") || "10.00"),
    monthly_budget: String.to_float(System.get_env("MONTHLY_BUDGET_USD") || "200.00"),
    # Alert thresholds (percentages)
    alert_thresholds: [0.50, 0.75, 0.90],
    # Per-workspace limits
    per_workspace_limit:
      (case System.get_env("PER_WORKSPACE_LIMIT_USD") do
         nil -> nil
         value -> String.to_float(value)
       end),
    # Cost tracking retention (days)
    retention_days: String.to_integer(System.get_env("COST_RETENTION_DAYS") || "30")

  # IP-API.com configuration for geolocation (FREE + PRO tiers)
  config :prismatic_visitor_intelligence, :ip_api,
    # PRO API key from subscription (***REMOVED***)
    api_key: System.get_env("IP_API_KEY"),
    # 1 hour cache (IP locations don't change often)
    cache_ttl: String.to_integer(System.get_env("IP_API_CACHE_TTL") || "3600000"),
    # FREE: 45/min, PRO: unlimited
    rate_limit: String.to_integer(System.get_env("IP_API_RATE_LIMIT") || "1000"),
    timeout: String.to_integer(System.get_env("IP_API_TIMEOUT") || "5000"),
    # Enable real enrichment (vs mocked)
    enabled: System.get_env("IP_API_ENABLED", "true") == "true"

  # ============================================================================
  # VISITOR INTELLIGENCE CONFIGURATION (PLAT-170, PLAT-171)
  # ============================================================================
  # IPinfo.io API for IP geolocation and company identification
  config :prismatic_visitor_intelligence, :ipinfo,
    api_key: System.get_env("IPINFO_API_KEY"),

    # ============================================================================
    # 24 hours
    # MAXMIND GEOIP2 / GEOLITE2 CONFIGURATION
    # ============================================================================
    cache_ttl: String.to_integer(System.get_env("IPINFO_CACHE_TTL") || "86400000"),
    # Monthly limit
    # MaxMind MMDB databases for HAWKEYE visitor intelligence enrichment
    # FREE with GeoLite2 databases: https://dev.maxmind.com/geoip/geolite2-free-geolocation-data
    #
    # Set environment variable: MAXMIND_LICENSE_KEY=your_license_key_here
    # Databases auto-download from MaxMind API if license key provided
    rate_limit: String.to_integer(System.get_env("IPINFO_RATE_LIMIT") || "50000"),
    timeout: String.to_integer(System.get_env("IPINFO_TIMEOUT") || "5000")

  # ============================================================================
  # Otherwise, manually place .mmdb files in: apps/prismatic/priv/maxmind/

  # SECURITY CONFIGURATION
  # ============================================================================
  config :prismatic_web, :security,
    force_ssl: true,
    hsts_max_age: 31_536_000,
    csp_enabled: true,
    rate_limiting_enabled: true

  config :prismatic_web,
    stripe_api_key: System.get_env("STRIPE_SECRET_KEY"),
    stripe_publishable_key: System.get_env("STRIPE_PUBLISHABLE_KEY"),
    stripe_webhook_secret: System.get_env("STRIPE_WEBHOOK_SECRET"),
    # Use real Stripe client in production
    stripe_client: PrismaticWeb.Billing.StripeClient,
    # Stripe Price IDs for subscription tiers
    stripe: [
      price_ids: %{
        starter_monthly: System.get_env("STRIPE_PRICE_STARTER_MONTHLY"),
        starter_annual: System.get_env("STRIPE_PRICE_STARTER_ANNUAL"),
        professional_monthly: System.get_env("STRIPE_PRICE_PROFESSIONAL_MONTHLY"),
        professional_annual: System.get_env("STRIPE_PRICE_PROFESSIONAL_ANNUAL"),
        enterprise_monthly: System.get_env("STRIPE_PRICE_ENTERPRISE_MONTHLY"),
        enterprise_annual: System.get_env("STRIPE_PRICE_ENTERPRISE_ANNUAL")
      }
    ]

  config :sparkline, Sparkline.Repo, sparkline_db_config

  config :sparkline, SparklineWeb.Endpoint,
    adapter: Bandit.PhoenixAdapter,
    url: [host: sparkline_host, port: 443, scheme: "https"],
    http: [
      ip: {0, 0, 0, 0},
      # ============================================================================
      # STRIPE BILLING CONFIGURATION
      # ============================================================================
      # ============================================================================
      # HUNTER.IO ENRICHMENT CONFIGURATION
      # Stripe integration for subscription billing and payment processing
      # ============================================================================
      # Add PrismaticDark endpoint configuration if needed
      # [DELETED] Hunter.io configuration removed - orphaned code deleted in Issue #1190
      port: sparkline_port
    ],
    server: server,
    secret_key_base: System.get_env("SPARKLINE_SECRET_KEY_BASE") || secret_key_base

  config :stripity_stripe,
    api_key: System.get_env("STRIPE_SECRET_KEY")
end

# ============================================================================
# PRISMATIC PERIMETER SANDBOX CONFIGURATION
# ============================================================================
# Runtime configuration for sandbox resource limits based on environment
if is_prod do
  memory_limit_mb = String.to_integer(System.get_env("MEMORY_LIMIT_MB") || "4096")

  config :prismatic_perimeter,
    sandbox: [
      isolation_level: :standard,
      rate_limit: 100,
      rate_window_ms: 60_000,
      memory_limit_mb: memory_limit_mb,
      cpu_limit_percent: 80,
      max_operations: 1000
    ]
end

# ============================================================================
# PRISMATIC DEMO MODE CONFIGURATION
# ============================================================================
# When enabled, replaces all dangerous operations (OSINT, DD, agent execution)
# with safe simulations. Used for public demo at prismatic-platform.com.
# Enable via: PRISMATIC_DEMO_MODE=true
config :prismatic, :demo_mode, enabled: System.get_env("PRISMATIC_DEMO_MODE", "false") == "true"

# ============================================================================
# EXDOC DEVELOPER DOCUMENTATION PORTAL CONFIGURATION
# ============================================================================
# Serves ExDoc-generated HTML (built by `mix prismatic.docs.build`, a separate
# mission) at PRISMATIC_DOCS_PATH via PrismaticWeb.Plugs.ExDocStatic. Disabled
# by default (opt-in, secure by default); when enabled, defaults to requiring
# an authenticated (non-guest) session. See Prismatic.DocsPortal for the
# reader API and path-validation rules, and the ADR at
# .aiad/prompts/exdoc-docs-portal/ADR-2026-07-12-exdoc-docs-portal.md.
config :prismatic, :docs_portal,
  enabled: System.get_env("PRISMATIC_DOCS_ENABLED", "false") == "true",
  require_auth: System.get_env("PRISMATIC_DOCS_REQUIRE_AUTH", "true") == "true",
  path: System.get_env("PRISMATIC_DOCS_PATH", "/docs")

# =============================================================================
# ISDS (Czech Data Box) Authenticated SOAP Client
# =============================================================================
config :prismatic_isds,
  username: System.get_env("ISDS_USERNAME"),
  password: System.get_env("ISDS_PASSWORD"),
  databox_id: System.get_env("ISDS_DATABOX_ID"),
  environment: System.get_env("ISDS_ENVIRONMENT", "test"),
  auth_method: System.get_env("ISDS_AUTH_METHOD", "basic"),
  base_url: System.get_env("ISDS_BASE_URL"),
  timeout: String.to_integer(System.get_env("ISDS_TIMEOUT", "30000")),
  cert_path: System.get_env("ISDS_CERT_PATH"),
  cert_password: System.get_env("ISDS_CERT_PASSWORD")
