import Config

# Why: when running as `mix mcp.stdio` (set by Mix.Tasks.Mcp.Stdio) each
# spawn would otherwise grab pool_size=5 connections × 6 repos = 30 slots,
# saturating PostgreSQL max_connections=100 within a few Claude Code sessions.
# In stdio mode the process only needs occasional read access for tool calls,
# so a single pooled connection is sufficient.
mcp_stdio_pool_size = if System.get_env("MCP_STDIO_MODE") == "1", do: 1, else: 5

# AI Drift database configuration - ENABLED for HR Decision Monitoring MVP
config :ai_drift, AiDrift.Repo,
  username: "postgres",
  password: "postgres",
  hostname: "localhost",
  database: "ai_drift_dev",
  stacktrace: true,
  show_sensitive_data_on_connection_error: true,
  log: false,
  pool_size: 2,
  queue_target: 500,
  queue_interval: 5000,
  timeout: 30_000,
  ownership_timeout: 60_000,
  prepare: :named,
  parameters: [
    application_name: "ai_drift_dev",
    tcp_keepalives_idle: "600",
    tcp_keepalives_interval: "30",
    # Logger console format/metadata are inherited from `config/config.exs`
    # via `Prismatic.Observability.Formatter` (mode :pretty in dev). ANSI
    # colors and metadata layout are the formatter's responsibility — do
    # Configure AI Drift with ecto_repos for migrations and HR monitoring features
    # Development logging - info level for cleaner CLI output (mix llm.chat)
    # NOT re-define `config :logger, :console, format: ...` here.
    tcp_keepalives_count: "3"
  ]

config :ai_drift,
  ecto_repos: [AiDrift.Repo],
  enable_hr_monitoring: true,
  enable_production: false

# SECURITY/RELIABILITY (P0 follow-up): the config/runtime.exs fix that wires
# `config :joken, default_signer` from the validated jwt_secret only runs
# inside its `if is_prod do` guard, so every `use Joken.Config` module (e.g.
# PrismaticPerimeter(Web).Security.Token) was still raising
# Joken.Error :no_default_signer in :dev — this key was simply never set
# outside :prod/:test. Reuse the same dev secret as :prismatic_core, :jwt
# below so both JWT config namespaces share one dev-only source of truth.
config :joken,
  default_signer:
    System.get_env("MCP_JWT_SECRET") ||
      "dev-jwt-secret-#{System.get_env("USER")}-#{:erlang.phash2(Node.self())}"

# Set to :debug for verbose debugging when needed.
# Truncation set to 8KB (was :infinity — causes memory issues with
# large log messages). Mirror in performance_optimizations.exs has been
# brought into alignment so last-write-wins no longer matters.
config :logger,
  level: :info,
  truncate: 8192,
  compile_time_purge_matching: [
    [level_lower_than: :debug]
  ]

# Hot reload optimizations
config :phoenix, :code_reloader,
  # Faster recompilation
  recompile_on_change: true,
  # Optimized file watching
  polling: false

# ARCHER SUPREME FIX: Explicitly configure LiveReloader to use Prismatic.PubSub
# This prevents "unknown registry: Prismatic.PubSub" errors during development
config :phoenix, :live_reloader_pubsub_server, Prismatic.PubSub

# HOTEL SQUAD: Optimized Phoenix configuration for <2s hot reload
# Initialize plugs at runtime for faster development compilation
config :phoenix, :plug_init_mode, :runtime

# Development-optimized stacktrace depth (reduced for performance)
config :phoenix, :stacktrace_depth, 15

# HOTEL SQUAD: Optimized LiveView configuration for <2s hot reload
config :phoenix_live_view,
  # Include debug annotations but optimized for performance
  debug_heex_annotations: true,
  debug_attributes: true,
  # Disable expensive runtime checks for faster development
  enable_expensive_runtime_checks: false,
  # Enterprise LiveView optimizations
  signing_salt: "prismatic_live_view_salt",
  # Optimize for real-time performance and hot reload
  live_socket_id: &"live_socket:#{&1}",
  # Development-optimized settings
  reload_timeout: 1000,
  # Faster LiveView reconnection
  reconnect_timeout: 500

# AutoCrawler dev bounds — prevent runaway frontier growth and unbounded
# crawl budgets during local development. Production overrides these via
# config/prod.exs or config/runtime.exs (e.g. queue 100k, budget 1M).
config :prismatic, Prismatic.AutoCrawler.Planner,
  # ============================================================================
  # EMAIL CONFIGURATION (DEVELOPMENT)
  # ============================================================================
  # Swoosh Local adapter for development email testing
  # Emails can be viewed at: http://localhost:4000/dev/mailbox
  max_queue_size: 1_000,
  max_urls_per_domain: 1_000,
  global_crawl_budget: 10_000,
  trap_detection_threshold: 100,
  pattern_similarity_threshold: 0.85

config :prismatic, Prismatic.Mailer, adapter: Swoosh.Adapters.Local

# OSINT Sources Initializer (CORE BUSINESS LOGIC - belongs in :prismatic app)
#
# The bootstrap diagnostic baseline is no longer set here — it's computed
# dynamically by `Prismatic.NCLB.PlatformTruth.compute_osint_source_files/0`
# from the actual count of `.md` files under `.claude/knowledge/06-osint/27k-sources/`.
# Sparse dev checkouts get a small baseline; full checkouts get ~27,332.
config :prismatic, Prismatic.OSINT.SourcesInitializer,
  # Automatically load sources at startup
  auto_load: true,
  # Skip reload if index already exists
  force_reload: false,
  # Index 100 documents per batch
  batch_size: 100,
  # Wait 2 seconds after app start before loading
  startup_delay: 2000

# Enterprise-optimized database configuration
config :prismatic, Prismatic.Repo,
  username: "postgres",
  password: "postgres",
  hostname: "localhost",
  database: "prismatic_dev",
  stacktrace: true,
  show_sensitive_data_on_connection_error: true,
  # Disabled Ecto SQL logging for cleaner CLI output (mix llm.chat)
  log: false,
  # Connection pool for development
  # Reduced to 5 to stay within PostgreSQL 100 max_connections (6 repos total)
  pool_size: mcp_stdio_pool_size,
  # 500ms queue target (10x increase from 50ms)
  queue_target: 500,
  # 5 second queue interval (5x increase from 1s)
  queue_interval: 5000,
  # 30 second timeout (2x increase from 15s)
  timeout: 30_000,
  # 60 second ownership timeout
  ownership_timeout: 60_000,
  # Enable prepared statements for better performance
  prepare: :named,
  # Connection parameters for better performance
  parameters: [
    application_name: "prismatic_dev",
    tcp_keepalives_idle: "600",
    tcp_keepalives_interval: "30",
    tcp_keepalives_count: "3"
  ]

config :prismatic, :chaos,
  # Enabled in development for testing
  enabled?: true,
  default_profile: :dev,

  # All layers permitted in development
  allow_layers: [
    :process_kill,
    :data_corrupt,
    :semantic_deform,
    :social_disguise,
    :ethical_dilemma
  ],

  # Higher budget for development testing
  entropy_budget_per_hour: 200,
  intensity: :medium,

  # Enable dry-run for safe testing
  dry_run?: false,

  # Detailed logging for development
  telemetry: [
    enabled: true,
    detailed_logging: true,
    metrics_window_seconds: 3600
  ],

  # More aggressive safety thresholds for dev
  safety_thresholds: [
    cpu_usage_max: 0.90,
    memory_usage_max: 0.90,
    error_rate_max: 0.10,
    latency_p95_max_ms: 1000,
    gc_pressure_max: 0.80
  ]

# MCP (Model Context Protocol) configuration for Claude Code integration
config :prismatic, :mcp,
  # Enable MCP endpoints in development
  enabled: System.get_env("MCP_ENABLED", "true") == "true",
  # Development token (use MCP_TOKEN env var to override)
  token: System.get_env("MCP_TOKEN") || "dev-mcp-token-change-in-production-48-bytes-minimum",
  # Require authentication for MCP endpoints
  require_auth: false,
  # Rate limiting configuration
  rate_limit: %{
    # 60 second window
    window_ms: 60_000,
    # 60 requests per minute per instance
    max: 60
  },
  # Maximum concurrent executions
  max_concurrent_executions: 4,
  # Default society and room for MCP instances
  default_society: System.get_env("MCP_DEFAULT_SOCIETY") || "osint",
  default_room: System.get_env("MCP_DEFAULT_ROOM") || "agents",
  # Heartbeat interval (10 seconds)
  heartbeat_interval_ms: 10_000

# Meilisearch configuration (CORE BUSINESS LOGIC - belongs in :prismatic app)
# Env var fallback: MEILISEARCH_HOST > MEILISEARCH_URL > localhost
# API key: MEILISEARCH_API_KEY > MEILISEARCH_MASTER_KEY (legacy)
config :prismatic, :meilisearch,
  host: System.get_env("MEILISEARCH_HOST") || System.get_env("MEILISEARCH_URL") || "http://localhost:7700",
  api_key: System.get_env("MEILISEARCH_API_KEY") || System.get_env("MEILISEARCH_MASTER_KEY")

# ============================================================================
# DEV-MINIMAL AUTO-START GATING
# ============================================================================
# In MIX_ENV=dev only PrismaticWeb and core deps start by default. Heavier
# subsystems (MCP, OSINT, crawler, intelligence/security transcendence,
# presales, visitor intelligence) are gated off — enable them explicitly
# with `START_<APP>=true` (per-process) or by setting `auto_start: true`
# below. Production keeps auto_start defaulting to true (the application
# defines `Application.get_env(:<app>, :auto_start, true)`).
config :prismatic_claude, :auto_start, false

# Configure PrismaticCore JWT authentication for development
config :prismatic_core, :jwt,
  # Use HS256 for simpler development (no key pairs needed)
  algorithm: :hs256,
  # Development secret key - uses environment variable or generates dynamic fallback
  secret_key:
    System.get_env("MCP_JWT_SECRET") ||
      "dev-jwt-secret-#{System.get_env("USER")}-#{:erlang.phash2(Node.self())}",
  # Shorter expiration for development testing
  expiration_hours: 8,
  # Longer refresh for development convenience
  refresh_hours: 72

# Configure PrismaticCore feature flags for development
# Master toggle for MCP infrastructure - enabled in development
config :prismatic_core, :mcp_enabled, true

# Configure PrismaticCore rate limiting for development
config :prismatic_core, :rate_limiter,
  # More lenient rate limiting for development
  # 1 minute window
  default_window_ms: 60_000,
  # 1000 requests per minute (very high for dev)
  default_max_requests: 1000,
  # Clean up every minute (faster in dev)
  cleanup_interval_ms: 60_000,
  enabled: true

config :prismatic_crawler, :auto_start, false

config :prismatic_hawkeye, PrismaticHawkeye.Repo,
  username: "postgres",
  password: "postgres",
  hostname: "localhost",
  database: "hawkeye_dev",
  stacktrace: true,
  show_sensitive_data_on_connection_error: true,
  # ============================================================================
  # HAWKEYE DATABASE CONFIGURATION (DEVELOPMENT)
  # Prismatic Customer Success: app deleted in commit 8bcd3a48c8 (chore(infra)
  # ============================================================================
  # cleanup deleted apps). Config block removed to silence "configured but not
  # available" boot warning. Re-add when/if PrismaticCustomerSuccess.Repo returns.
  log: false,
  pool_size: 3,
  queue_target: 500,
  queue_interval: 5000,
  timeout: 30_000,
  ownership_timeout: 60_000,
  prepare: :named,
  parameters: [
    application_name: "hawkeye_dev",
    tcp_keepalives_idle: "600",
    tcp_keepalives_interval: "30",
    tcp_keepalives_count: "3"
  ]

# ============================================================================
# HAWKEYE WEB ENDPOINT CONFIGURATION (DEVELOPMENT)
# ============================================================================
config :prismatic_hawkeye_web, PrismaticHawkeyeWeb.Endpoint,
  http: [
    ip: {127, 0, 0, 1},
    # NOTE: previously defaulted to "4001" but read the shared PORT env var,
    # which would collide with PrismaticWeb when PORT was set. The endpoint is
    # now RETIRED (server: false), so this binding is inert — kept only so
    # config-reading tooling (mix hawkeye.verify_config) still finds a map.
    port: String.to_integer(System.get_env("HAWKEYE_PORT") || "4001")
  ],
  check_origin: false,
  code_reloader: true,
  debug_errors: true,
  secret_key_base: "hawkeye_dev_secret_base_***REMOVED***",
  # RETIRED: standalone Hawkeye endpoint no longer serves. Its landing page is
  # served by the single PrismaticWeb endpoint at :hawkeye_landing_path.
  server: false,
  watchers: []

# IR/PVM database configuration
config :prismatic_ir_pvm, PrismaticIrPvm.Repo,
  username: "postgres",
  password: "postgres",
  hostname: "localhost",
  database: "prismatic_ir_pvm_dev",
  stacktrace: true,
  show_sensitive_data_on_connection_error: true,
  log: false,
  pool_size: 2,
  queue_target: 500,
  queue_interval: 5000,
  timeout: 30_000,
  ownership_timeout: 60_000,
  prepare: :named,
  parameters: [
    application_name: "prismatic_ir_pvm_dev",
    tcp_keepalives_idle: "600",
    tcp_keepalives_interval: "30",
    tcp_keepalives_count: "3"
  ]

config :prismatic_kernel,
  # Operating mode: :manual (default) or :auto (self-healing enabled)
  mode: :auto,

  # Enable automatic self-healing responses
  auto_fix_enabled: true,

  # Health check interval (milliseconds)
  # 30 seconds
  health_check_interval: 30_000,

  # Health score threshold for triggering self-healing (0-100)
  health_threshold: 80.0,

  # Enabled self-healing scenarios
  self_healing_scenarios: [
    :database_connection_loss,
    :storage_adapter_failure,
    :high_error_rate,
    :memory_pressure,
    :llm_api_failure
  ],

  # Self-healing strategy configuration
  healing_strategies: [
    database_connection_loss: [
      max_retries: 3,
      retry_delay_ms: 1000,
      exponential_backoff: true
    ],
    storage_adapter_failure: [
      enable_failover: true,
      fallback_adapters: [:ets, :ecto],
      recovery_timeout_ms: 5000
    ],
    high_error_rate: [
      threshold: 0.10,
      circuit_breaker_enabled: true,
      recovery_time_ms: 30_000
    ],
    memory_pressure: [
      gc_trigger_threshold: 0.85,
      process_hibernation_enabled: true,
      cache_eviction_enabled: true
    ],
    llm_api_failure: [
      enable_provider_fallback: true,
      fallback_providers: [:openai, :anthropic],
      timeout_ms: 10_000
    ]
  ],

  # Telemetry and monitoring
  telemetry: [
    enabled: true,
    log_level: :info,
    metrics_window_seconds: 600
  ]

config :prismatic_osint_core, :auto_start, false

config :prismatic_presales, :auto_start, false

config :prismatic_transcendence, :auto_start, false

config :prismatic_visitor_intelligence, :auto_start, false

# GDPR erasure/export token signing secret (Phoenix.Token). Dev-only value —
# production reads GDPR_TOKEN_SECRET via config/runtime.exs and refuses to
# start without it. See PrismaticVisitorIntelligence.GDPR.TokenSecret.
config :prismatic_visitor_intelligence,
       :gdpr_token_secret,
       "dev_only_gdpr_token_secret_not_valid_for_production_use_1234567890ab"

# IPInfo configuration for IP enrichment (Hawkeye/Visitor Intelligence)
config :prismatic_visitor_intelligence, :ipinfo,
  api_key: System.get_env("IPINFO_API_KEY"),
  # 1 hour cache in dev
  cache_ttl: 3600,

  # ============================================================================
  # Free tier limit
  # EPISTEMIC ASSERTIONS - DEVELOPMENT (STRICT MODE)

  rate_limit: 1000

# For development, we disable any cache and enable
# debugging and code reloading.
#
# The watchers configuration can be used to run external
# watchers to your application. For example, we can use it
# to bundle .js and .css sources.
config :prismatic_web, PrismaticWeb.Endpoint,
  # Bind to IPv4 loopback only. {0,0,0,0} was tried but caused Bandit WS
  # handshake failures when the browser resolved "localhost" to IPv6 ::1
  # (Bandit's IP socket is IPv4-only when ip is {0,0,0,0}; HTTP fell back
  # transparently but the WebSocket upgrade did not). For LAN/Playwright/
  # Docker access, set the PORT env var and use the host's actual IPv4.
  http: [
    ip: {127, 0, 0, 1},
    port: String.to_integer(System.get_env("PORT") || "4000")
  ],
  check_origin: false,
  code_reloader: true,
  debug_errors: true,
  secret_key_base: "***REMOVED***",
  # Optimized asset watchers with faster compilation
  watchers: [
    esbuild: {Esbuild, :install_and_run, [:prismatic_web, ~w(--sourcemap=inline --watch)]},
    tailwind: {Tailwind, :install_and_run, [:prismatic_web, ~w(--watch --poll)]}
  ],
  # Development server optimizations
  reloadable_compilers: [:gettext, :elixir, :app],
  # Faster recompilation with incremental mode
  reloadable_apps: [:prismatic_web, :prismatic]

config :prismatic_web, PrismaticWeb.Endpoint,
  live_reload: [
    # ## SSL Support
    # Development environment allows ALL chaos layers for full testing capabilities.
    web_console_logger: true,
    # Optimized patterns for faster file watching
    patterns: [
      #
      # Asset files with optimized regex
      # In order to use HTTPS in development, a self-signed
      # certificate can be generated by running the following
      ~r"priv/static/(?!uploads/).*\.(js|css|png|jpeg|jpg|gif|svg)$"i,
      # Gettext files
      # Mix task:
      #
      # ============================================================================
      # CHAOS ENGINEERING - DEVELOPMENT ENVIRONMENT

      ~r"priv/gettext/.*\.po$"i,
      # Core LiveView and template files (prioritized)
      #     mix phx.gen.cert
      # HOTEL SQUAD: Optimized file watching for <2s hot reload performance
      #
      # ============================================================================

      # Run `mix help phx.gen.cert` for more information.
      #
      ~r"lib/prismatic_web/live/.*\.(ex|heex)$"i,
      ~r"lib/prismatic_web/components/.*\.(ex|heex)$"i,
      ~r"lib/prismatic_web/controllers/.*\.ex$"i,
      # Router and core files
      # The `http:` config above can be replaced with:
      #
      ~r"lib/prismatic_web/router\.ex$"i,
      # Cross-app LiveView files for umbrella hot reload
      #     https: [
      #       port: 4001,
      #       cipher_suite: :strong,
      #       keyfile: "priv/cert/selfsigned_key.pem",
      ~r"apps/.*/lib/.*/live/.*\.(ex|heex)$"i,
      ~r"apps/.*/lib/.*/components/.*\.(ex|heex)$"i
    ],
    # Optimized reload settings
    #       certfile: "priv/cert/selfsigned.pem"
    #     ],
    #
    # If desired, both `http:` and `https:` keys can be
    # configured to run both http and https servers on
    # different ports.

    reload_timeout: 1000,
    iframe_attrs: [style: "display: none;"]
  ]

# NOTE: Sparkline.Repo is configured below (single definition) to avoid duplicate pool connections

if System.get_env("STANDALONE") == "true" do
  config :prismatic_hawkeye_web, PrismaticHawkeyeWeb.Endpoint, server: false

  config :prismatic_web, PrismaticWeb.Endpoint, server: false

  config :sparkline, SparklineWeb.Endpoint, server: false
end

# AppIde development configuration
config :app_ide, AppIdeWeb.Endpoint,
  http: [ip: {127, 0, 0, 1}, port: String.to_integer(System.get_env("APP_IDE_PORT") || "4007")],
  check_origin: false,
  secret_key_base: "dev_only_app_ide_secret_key_base_must_be_at_least_64_bytes_long_for_security",
  watchers: []

config :app_ide,
  workspace_allowlist: [
    Path.expand("../", __DIR__)
  ],
  aiad_project_root: Path.expand("../", __DIR__)

# `:pdf_generator` hex package is NOT in mix.exs deps — internal modules at
# apps/prismatic/lib/prismatic/ma/reports/pdf_generator.ex and

# HOTEL SQUAD: Optimized PrismaticApi development endpoint
# apps/prismatic_perimeter/lib/prismatic_perimeter/reporting/pdf_generator.ex
# don't read this config. Removed to silence "configured but not available"
# boot warning. If a hex package is added later, restore the config.

config :prismatic_api, PrismaticApi.Endpoint,
  http: [
    ip: {127, 0, 0, 1},
    port: 4004
  ],
  check_origin: false,
  # Enable hot reload for API development
  code_reloader: true,
  debug_errors: true,
  secret_key_base: "prismatic-api-dev-secret-key-base-must-be-at-least-64-bytes-long-for-phoenix-security",
  # API-specific development settings
  server: true,
  reloadable_compilers: [:elixir, :app]

# PrismaticKernel.Health.Monitor periodically spawns `mix compile` /
# `mix test --max-failures 5` / `mix credo --strict` / `mix sobelow` /
# `mix hex.outdated` / `mix hex.audit` via System.cmd/2 from
# PrismaticKernel.Health.Diagnostics. Same _build lock contention as
# PrismaticSafety guardians above — disabled in dev so canonical Phoenix
# code_reloader works. Production default keeps full self-healing kernel.
config :prismatic_kernel, :health_monitor_enabled, false

# PRISMATIC PERIMETER ENDPOINT CONFIGURATION (DEVELOPMENT)
# Primary Perimeter endpoint (business logic)
# DEDICATED PORT 4005 to avoid conflicts with Hawkeye (4001)
config :prismatic_perimeter, PerimeterWeb.Endpoint,
  adapter: Bandit.PhoenixAdapter,
  http: [ip: {127, 0, 0, 1}, port: String.to_integer(System.get_env("PERIMETER_PORT") || "4005")],
  check_origin: false,
  debug_errors: true,
  secret_key_base: "perimeter-dev-secret-key-base-must-be-at-least-64-bytes-long-for-phoenix-security",
  server: true

# Perimeter Web endpoint (web interface) - dedicated port 4006 to avoid conflicts
# Uses PERIMETER_WEB_PORT env var (NOT PORT which conflicts with PrismaticWeb.Endpoint)
config :prismatic_perimeter_web, PrismaticPerimeterWeb.Endpoint,
  adapter: Bandit.PhoenixAdapter,
  http: [ip: {127, 0, 0, 1}, port: String.to_integer(System.get_env("PERIMETER_WEB_PORT") || "4006")],
  check_origin: false,
  # Enable for testing
  debug_errors: true,
  secret_key_base: "perimeter-web-dev-secret-key-base-must-be-at-least-64-bytes-long-for-phoenix-security",
  server: true

# PrismaticSafety guardians (QualityFloorGuardian, NMNDCoordinator, Gen16
# Trinity Gate, AutonomousEvolutionEngine, QualityPredictionEngine) periodically
# spawn `mix quality.gates` / `mix compile` / `mix credo` / `mix autoevolve`
# via System.cmd/2. Each subprocess holds the `_build/dev` lock; combined with
# Phoenix.CodeReloader.Server's `GenServer.call(..., :infinity)` this deadlocks
# every dynamic HTTP request. Disabled in dev so the canonical Phoenix
# `code_reloader: true` works without _build lock contention. Production
# default (PrismaticSafety.Application.guardians_enabled?/0) keeps them on.
config :prismatic_safety, :guardians_enabled, false

config :prismatic_web, PrismaticWeb.LLM.RoomLive, llm_client: PrismaticWeb.LLM.Client.Gateway

# MCP Authentication - Bypass in development for localhost
config :prismatic_web, PrismaticWeb.Plugs.McpAuth,
  enabled: true,
  bypass_in_dev: true,
  allowed_ips: ["127.0.0.1", "::1"]

# Orchestration API Authentication - Bypass in development for localhost
config :prismatic_web, PrismaticWeb.Plugs.OrchestrationAuth,
  bypass_in_dev: true,
  api_keys: System.get_env("PRISMATIC_ORCHESTRATION_API_KEYS", "")

# Anthropic Configuration
config :prismatic_web, :anthropic,
  api_key: System.get_env("ANTHROPIC_API_KEY") || "sk-ant-test-key-for-development",
  timeout: 60_000,
  max_retries: 3,
  base_url: "https://api.anthropic.com"

# Google Gemini Configuration
config :prismatic_web, :gemini,
  api_key: System.get_env("GEMINI_API_KEY") || "test-gemini-key-for-development",
  timeout: 60_000,
  max_retries: 3,
  base_url: "https://generativelanguage.googleapis.com/v1"

# Groq Configuration
config :prismatic_web, :groq,
  api_key: System.get_env("GROQ_API_KEY") || "gsk_test-groq-key-for-development",
  timeout: 30_000,
  max_retries: 3,
  base_url: "https://api.groq.com/openai/v1"

# ============================================================================
# LANDING PAGE GUARDIAN CONFIGURATION
# ============================================================================
# Protect landing pages from unauthorized changes and server conflicts
config :prismatic_web, :landing_page_guardian,
  # Enable protection
  enabled: true,
  # :strict blocks, :moderate warns, :development logs only
  level: :moderate,
  protected_routes: ["/", "/home", "/hawkeye"],
  # Enable in production for tamper detection
  checksum_validation: false,
  # Alert configuration
  alert_on_violation: true,
  alert_channels: [:logger, :telemetry]

# LLM Health Check Configuration
config :prismatic_web, :llm_health,
  check_interval: 30_000,
  timeout: 10_000,
  enabled_backends: [:openai, :anthropic, :ollama, :gemini, :together, :groq, :mistral]

# ============================================================================
# LLM BACKEND CONFIGURATION - ARCHER SUPREME DEPLOYMENT

# Mistral AI Configuration
# ============================================================================
# Development LLM backend configurations for all 7 providers
# Environment variables take precedence for security

config :prismatic_web, :mistral,
  api_key: System.get_env("MISTRAL_API_KEY") || "test-mistral-key-for-development",
  timeout: 60_000,
  max_retries: 3,
  base_url: "https://api.mistral.ai/v1"

# Ollama Configuration
config :prismatic_web, :ollama,
  base_url: System.get_env("OLLAMA_BASE_URL") || "http://localhost:11434",
  timeout: 120_000,
  max_retries: 2,
  health_endpoint: "/api/tags"

# OpenAI Configuration
config :prismatic_web, :openai,
  api_key: System.get_env("OPENAI_API_KEY") || "sk-test-key-for-development",
  timeout: 60_000,
  max_retries: 3,
  base_url: "https://api.openai.com/v1"

# Performance monitoring configuration
config :prismatic_web, :performance_monitoring,
  enabled: true,
  # 2 seconds
  slow_request_threshold: 2_000,
  # 1 hour
  metrics_retention: 3600

# Rate limiting configuration for development
config :prismatic_web, :rate_limiting,
  # Disabled in development
  enabled: false,
  requests_per_minute: 1000,
  burst_allowance: 100

# ============================================================================
# REDIS CONFIGURATION - Development Environment
# ============================================================================
# Redis for distributed caching, session storage, and agent state management
config :prismatic_web, :redis,
  host: "localhost",
  port: 6379,
  password: nil,
  database: 0,
  pool_size: 5,
  timeout: 5000,
  socket_opts: [],
  sync_connect: false,
  exit_on_disconnection: false

config :prismatic_web, :stripe,
  price_ids: %{
    # Placeholder Price IDs - create products in Stripe dashboard
    # Format: price_[random_string]
    starter_monthly: System.get_env("STRIPE_PRICE_STARTER_MONTHLY") || "price_starter_monthly_test",
    starter_annual: System.get_env("STRIPE_PRICE_STARTER_ANNUAL") || "price_starter_annual_test",
    professional_monthly: System.get_env("STRIPE_PRICE_PRO_MONTHLY") || "price_pro_monthly_test",
    professional_annual: System.get_env("STRIPE_PRICE_PRO_ANNUAL") || "price_pro_annual_test",
    enterprise_monthly: System.get_env("STRIPE_PRICE_ENT_MONTHLY") || "price_ent_monthly_test",
    enterprise_annual: System.get_env("STRIPE_PRICE_ENT_ANNUAL") || "price_ent_annual_test"
  }

# Together AI Configuration
config :prismatic_web, :together,
  api_key: System.get_env("TOGETHER_API_KEY") || "test-together-key-for-development",
  timeout: 60_000,
  max_retries: 3,
  base_url: "https://api.together.xyz/v1"

# API Swagger URL for development
config :prismatic_web, api_swagger_url: "http://localhost:4004/api/v1/swagger"

# Enable dev routes for dashboard and mailbox
config :prismatic_web, dev_routes: true

# Configure LLM default model for providers
config :prismatic_web,
  llm_default_model: "llama3.2"

# Enable dev-only chaos dashboard options (social/ethical scenarios)
config :prismatic_web, show_dev_chaos_options: true

config :prismatic_web,
  stripe_api_key: System.get_env("STRIPE_SECRET_KEY") || "sk_test_fake_development_key",
  stripe_publishable_key: System.get_env("STRIPE_PUBLISHABLE_KEY") || "pk_test_fake_development_key",
  stripe_webhook_secret: System.get_env("STRIPE_WEBHOOK_SECRET") || "whsec_fake_development_secret",
  # Use FakeStripeClient from test/support in development for testing without real API calls
  stripe_client: PrismaticWeb.Billing.FakeStripeClient

# SASL: log ONLY errors, not progress reports. The previous
# `errlog_type: :all` + `:tty` flooded the dev console with one ~700-char
# ServerConfig dump per supervisor child (100+ lines per ThousandIsland
# acceptor pool — pure noise that buried real signals). Phoenix dev
# convention is errors-only. To temporarily debug a supervision tree
# issue: set `errlog_type: :all` locally + restart, but do not commit.
config :sasl,
  sasl_error_logger: :tty,
  errlog_type: :error

# ============================================================================
# SPARKLINE DATABASE CONFIGURATION (DEVELOPMENT)
# ============================================================================
config :sparkline, Sparkline.Repo,
  username: "postgres",
  password: "postgres",
  hostname: "localhost",
  database: "sparkline_dev",
  stacktrace: true,
  show_sensitive_data_on_connection_error: true,
  log: false,
  pool_size: 3,
  queue_target: 500,
  queue_interval: 5000,
  timeout: 30_000,
  ownership_timeout: 60_000,
  prepare: :named,
  parameters: [
    application_name: "sparkline_dev",
    tcp_keepalives_idle: "600",
    tcp_keepalives_interval: "30",
    tcp_keepalives_count: "3"
  ]

# ============================================================================
# SPARKLINE WEB ENDPOINT CONFIGURATION (DEVELOPMENT)
# ============================================================================
# HOTEL SQUAD: Optimized Sparkline development endpoint
config :sparkline, SparklineWeb.Endpoint,
  adapter: Bandit.PhoenixAdapter,
  http: [
    ip: {127, 0, 0, 1},
    port: 4002
  ],
  check_origin: false,
  # Enable hot reload for Sparkline development
  code_reloader: true,
  debug_errors: true,
  secret_key_base: "sparkline_dev_secret_base_***REMOVED***",
  server: true,
  # Development-specific settings
  reloadable_compilers: [:elixir, :app]

# ============================================================================
# STRIPE DEVELOPMENT CONFIGURATION (TEST MODE)
# ============================================================================
# In development, use FakeStripeClient for testing without real API calls
config :stripity_stripe,
  api_key: System.get_env("STRIPE_SECRET_KEY") || "sk_test_fake_development_key"

# Enable Swoosh mailbox preview in development
# Disable swoosh api client as it is only required for production adapters
config :swoosh, :api_client, false

# Enterprise-scale telemetry configuration
config :telemetry_poller, :default,
  # Poll VM metrics every 5 seconds for monitoring
  vm_measurements: [:total_run_queue_lengths],
  period: 5_000
