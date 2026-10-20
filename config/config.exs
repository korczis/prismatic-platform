# This file is responsible for configuring your umbrella
# and **all applications** and their dependencies with the
# help of the Config module.
#
# Note that all applications in your umbrella share the
# same configuration and dependencies, which is why they
# all use the same configuration file. If you want different
# configurations or dependencies per app, it is best to
# move said applications out of the umbrella.
import Config

# Import mycelial configuration system v2.0 (ARCHER SUPREME)
# Using simplified mycelial config + modular registries
alias Prismatic.CzechCrawler.DiscoveryJob

# Helper function for timeout conversion (must be at module level in config files)
to_timeout = fn
  [{:second, value}] -> value * 1_000
  [{:minute, value}] -> value * 60_000
  [{:hour, value}] -> value * 3_600_000
  [{:day, value}] -> value * 24 * 3_600_000
  [{:week, value}] -> value * 7 * 24 * 3_600_000
end

import_config "hardcoded_extraction/mycelial_config_simple.exs"

# Import Oban background job configuration (PLAT-1222, PLAT-009, PLAT-008, PLAT-006)
import_config "oban.exs"

# Import HAWKEYE circuit breaker configuration
import_config "hawkeye_circuit_breakers.exs"

# ============================================================================
# AI DRIFT BASE CONFIGURATION
# ============================================================================
# Base ecto_repos declaration ensures repo is discoverable in all environments.
# Environment-specific database connection details are in dev.exs/test.exs/runtime.exs.
# AI Drift configuration disabled - apps not yet implemented

# Import performance optimizations
import_config "performance_optimizations.exs"

# Import API Transcendence Configuration (REAL-TIME INTELLIGENCE ENGINE)
import_config "api_transcendence.exs"

# Configure ErrorTracker for production error monitoring
config :error_tracker,
  repo: Prismatic.Repo,
  otp_app: :prismatic_web,
  store: ErrorTracker.Integrations.Ecto

# Configure esbuild (the version is required)
# Output to assets/ (not assets/js/) to match template references: ~p"/assets/app.js"
config :esbuild,
  version: "0.25.4",
  prismatic_web: [
    args:
      ~w(js/app.js --bundle --target=es2022 --outdir=../priv/static/assets --external:/fonts/* --external:/images/* --loader:.ttf=file --alias:@=.),
    cd: Path.expand("../apps/prismatic_web/assets", __DIR__),
    env: %{"NODE_PATH" => [Path.expand("../deps", __DIR__), Mix.Project.build_path()]}
  ],
  prismatic_ir_pvm_web: [
    args:
      ~w(js/app.js --bundle --target=es2017 --outdir=../priv/static/assets --external:/fonts/* --external:/images/*),
    cd: Path.expand("../apps/prismatic_ir_pvm_web/assets", __DIR__),
    env: %{"NODE_PATH" => Path.expand("../deps", __DIR__)}
  ]

# Configure Horde for distributed registry and supervisor
config :horde,
  # Use delta-CRDTs for distributed state
  delta_crdt_options: [sync_interval: 100],
  # Horde will automatically handle node membership
  members: :auto

# Configure libcluster for automatic node discovery
config :libcluster,
  topologies: [
    prismatic_cluster: [
      # Gossip strategy for local development (works across multiple iex sessions)
      strategy: Cluster.Strategy.Gossip,
      config: [
        # Port for gossip protocol
        port: 45_892,
        # Multicast address for node discovery
        multicast_addr: "230.1.1.251",
        # Network interface (0.0.0.0 for all interfaces)
        multicast_if: "0.0.0.0",
        # Gossip broadcast interval
        broadcast_every: 5_000,
        # Consider node down after
        node_ttl: 60_000,
        # Gossip cleanup interval
        cleanup_every: 10_000
      ]
    ]
  ]

# StreamLoggerBackend: all-level log streaming for LiveView consumption
# Broadcasts to PubSub "log_stream" topic with circular ETS buffer
config :logger, Prismatic.ErrorLedger.StreamLoggerBackend,
  level: :info,
  max_buffer: 500

# Mirror of :default_formatter for the legacy `:console` backend (some
# umbrella apps still pin a console reference). Same formatter, same
# metadata — only the wiring key differs.
config :logger, :console,
  format: {Prismatic.Logger, :format},
  metadata: [
    :request_id,
    :trace_id,
    :span_id,
    :user_id,
    :session_id,
    :case_id,
    :entity_id,
    :tool,
    :app,
    :subsystem,
    :module,
    :function,
    :line,
    :file,
    :pid,
    :node,
    :registered_name,
    :initial_call,
    :crash_reason,
    :duration_ms,
    :transport,
    :view,
    :live_view,
    :websocket_state,
    :source,
    :correlation_id
  ]

# Canonical Logger formatter for the Prismatic Platform.
#   - Dev / test: ANSI-colored, single-line, aligned metadata
#   - Prod (compiled with MIX_ENV=prod): single-line JSON, ECS-friendly
# See `Prismatic.Observability.Formatter` and
# `docs/architecture/logger-observability.md` for the full contract.
#
# The metadata key list MUST stay in sync with
# `Prismatic.Observability.Defaults.metadata_keys/0` — drift is asserted
# in `Prismatic.ObservabilityTest.test "metadata key list matches Defaults"`.
config :logger, :default_formatter,
  format: {Prismatic.Logger, :format},
  metadata: [
    :request_id,
    :trace_id,
    :span_id,
    :user_id,
    :session_id,
    :case_id,
    :entity_id,
    :tool,
    :app,
    :subsystem,
    :module,
    :function,
    :line,
    :file,
    :pid,
    :node,
    :registered_name,
    :initial_call,
    :crash_reason,
    :duration_ms,
    :transport,
    :view,
    :live_view,
    :websocket_state,
    :source,
    :correlation_id
  ]

# Configures Elixir's Logger
# Note: Custom backends should be added via LoggerBackends.add/1 in application startup
# The :backends key is deprecated in Elixir 1.19+
config :logger,
  level: :debug,
  truncate: 8192,
  compile_time_purge_matching: [
    [level_lower_than: :debug]
  ]

# Register text/event-stream MIME type for SSE endpoints
config :mime, :types, %{
  "text/event-stream" => ["event-stream"]
}

# Use Jason for JSON parsing in Phoenix
config :phoenix, :json_library, Jason

# Configure Oban for Czech Crawler background jobs
config :prismatic, Oban,
  repo: Prismatic.Repo,
  plugins: [
    # Periodic discovery jobs for Czech sources
    {Oban.Plugins.Cron,
     crontab: [
       # Daily discovery for justice system (6 AM daily)
       {"0 6 * * *", DiscoveryJob, args: %{source: "justice", endpoint: "daily"}},

       # Weekly business registry updates (2 AM Monday)
       {"0 2 * * 1", DiscoveryJob, args: %{source: "ares", endpoint: "updates"}},

       # Monthly tax data refresh (1 AM first of month)
       {"0 1 1 * *", DiscoveryJob, args: %{source: "tax_admin", endpoint: "monthly"}},

       # Weekly real estate updates (3 AM Sunday)
       {"0 3 * * 0", DiscoveryJob, args: %{source: "cuzk", endpoint: "updates"}}
     ]},

    # Error handling and retries
    {Oban.Plugins.Lifeline, rescue_after: to_timeout.(minute: 30)},

    # Rate limiting and job management
    {Oban.Plugins.Gossip, interval: to_timeout.(second: 10)}
  ],
  queues: [
    # 2 concurrent discovery workers
    discovery: 2,
    # 10 concurrent extraction workers
    extraction: 10,
    # 5 concurrent processing workers
    processing: 5
  ]

# Configure STT Mock Adapter
config :prismatic, Prismatic.Audio.STT.Mock,
  # Simulated processing delay (ms)
  delay_ms: 500,
  # Default confidence score
  confidence: 0.95,
  # Default language
  language: "en"

# Configure Audio Processing (Voice I/O Gateway)
config :prismatic, Prismatic.Audio.Supervisor,
  # STT adapters to start (Phase 1: Mock only, Phase 2: Add Whisper)
  stt_adapters: [:mock],
  # TTS adapters to start (Phase 1: Mock only, Phase 2: Add Piper)
  tts_adapters: [:mock]

# Configure TTS Mock Adapter
# Configures the mailer
#
config :prismatic, Prismatic.Audio.TTS.Mock,
  # Simulated processing delay (ms)
  # By default it uses the "Local" adapter which stores the emails
  # locally. You can see the emails in your browser, at "/dev/mailbox".
  delay_ms: 300,
  # Output sample rate (Hz)
  #
  # For production it's recommended to configure a different adapter
  sample_rate: 22_050,
  # Default output format
  # at the `config/runtime.exs`.
  format: :wav

config :prismatic, Prismatic.Mailer, adapter: Swoosh.Adapters.Local

# Configure OSINT Enrichment System
config :prismatic, Prismatic.OSINT.Enrichment,
  # Base directory for OSINT sources
  base_dir: Path.join([File.cwd!(), ".claude", "knowledge", "06-osint", "27k-sources"]),
  # Checkpoint file location
  checkpoint_file: "priv/enrichment/checkpoint.json",
  # Batch processing settings
  batch_size: 5,
  delay_between_batches: 2_000,
  max_retries: 3,
  # Claude API settings
  claude_api_key: System.get_env("ANTHROPIC_API_KEY"),
  claude_model: "claude-sonnet-4-20250514",
  # Agent-specific configurations
  enrichment_agent_configs: %{
    coordinator: %{model: "claude-sonnet-4-20250514", max_tokens: 4000, temperature: 0.3},
    researcher: %{model: "claude-sonnet-4-20250514", max_tokens: 8000, temperature: 0.5},
    technical: %{model: "claude-sonnet-4-20250514", max_tokens: 8000, temperature: 0.2},
    legal: %{model: "claude-sonnet-4-20250514", max_tokens: 6000, temperature: 0.4},
    use_case: %{model: "claude-sonnet-4-20250514", max_tokens: 8000, temperature: 0.5},
    validator: %{model: "claude-sonnet-4-20250514", max_tokens: 4000, temperature: 0.1}
  }

# Configure Justice/ISIR client endpoints and settings
config :prismatic, Prismatic.Registries.JusticeClient,
  # Czech Commercial Register URL
  commercial_register_url: System.get_env("JUSTICE_COMMERCIAL_URL", "https://or.justice.cz"),
  # Czech Insolvency Register (ISIR) URL
  insolvency_register_url: System.get_env("JUSTICE_INSOLVENCY_URL", "https://isir.justice.cz"),
  # Czech Court Decisions URL
  court_decisions_url: System.get_env("JUSTICE_COURT_URL", "https://infosoud.justice.cz"),
  # Request timeout in milliseconds
  timeout_ms: String.to_integer(System.get_env("JUSTICE_TIMEOUT_MS", "30000")),
  # Maximum number of retries for failed requests
  max_retries: String.to_integer(System.get_env("JUSTICE_MAX_RETRIES", "2")),
  # Rate limiting: maximum requests per minute
  rate_limit_requests: 60,
  # Rate limiting: window in milliseconds (1 minute)
  rate_limit_window_ms: 60_000

# Configure Ecto global settings for binary_id and microsecond timestamps
config :prismatic, Prismatic.Repo,
  migration_primary_key: [name: :id, type: :binary_id],
  migration_foreign_key: [column: :id, type: :binary_id],
  migration_timestamps: [type: :utc_datetime_usec]

config :prismatic, :chaos,
  # Master chaos switch - MUST be explicitly enabled (default: false)
  enabled?: false,

  # Default chaos profile (overridden per environment)
  # Options: :dev, :test, :staging, :prod
  default_profile: :dev,

  # Allowed chaos layers (restrict based on environment)
  # Production: [:process_kill, :data_corrupt, :semantic_deform]
  # Dev/Test: All layers including :social_disguise, :ethical_dilemma
  allow_layers: [:process_kill, :data_corrupt, :semantic_deform],

  # Layers absolutely prohibited in production
  disallow_in_prod: [:social_disguise, :ethical_dilemma],

  # Entropy budget configuration
  # Total chaos events allowed per time window
  entropy_budget_per_hour: 100,

  # Time window for budget (milliseconds) - default 1 hour
  entropy_window_ms: 3_600_000,

  # Default intensity level
  # Options: :low (50/hr), :medium (100/hr), :high (200/hr), :custom
  intensity: :low,

  # Dry-run mode - log operations without executing (testing)
  dry_run?: true,

  # ChaosLedger persistence
  ledger_wal_path: "priv/chaos/ledger.wal",
  ledger_snapshot_interval_ms: to_timeout.(minute: 30),

  # Safety thresholds for health gates
  safety_thresholds: [
    cpu_usage_max: 0.80,
    # 80% CPU
    memory_usage_max: 0.85,
    # 85% memory
    error_rate_max: 0.05,
    # 5% error rate
    latency_p95_max_ms: 500,
    # 500ms P95
    gc_pressure_max: 0.70
    # 70% GC pressure
  ],

  # Emergency stop configuration
  emergency_stop: [
    enabled: true,
    # Enable emergency stop capability
    response_time_ms: 100
    # <100ms response time guarantee
  ],

  # Telemetry configuration
  telemetry: [
    enabled: true,
    detailed_logging: false,
    # Only in dev/test
    metrics_window_seconds: 3600
    # 1 hour metrics window
  ]

# Configure Model Context Protocol (MCP) endpoint
config :prismatic, :mcp,
  # Feature flag - disabled by default for safe rollout
  enabled: false,
  # Authentication required for all endpoints
  require_auth: true,
  # SSE heartbeat interval in milliseconds
  sse_heartbeat_ms: 15_000,
  # Whitelisted tools for /exec endpoint
  exec_whitelist: [
    # Blackboard messaging tools (3 tools)
    "blackboard.list",
    "blackboard.get",
    "blackboard.post",
    # Agent coordination tools (3 tools)
    "agent.list",
    "agent.ping",
    "agent.status",
    # System introspection tools (2 tools)
    "system.health",
    "system.metrics",
    # Storage adapter tools (2 tools)
    "storage.adapters",
    "storage.query",
    # Command execution tool (1 tool)
    "exec.run",
    # Resource management tools (JSON-RPC format, 2 tools)
    "resources/list",
    "resources/read",
    # Prompt library tools (JSON-RPC format, 2 tools)
    "prompts/list",
    "prompts/get"
  ],
  # Maximum concurrent /exec operations
  max_exec_concurrency: 4,
  # Rate limiting configuration
  rate_limit: %{
    # Rate limit window in milliseconds
    window_ms: 60_000,
    # Maximum requests per window
    max: 120
  },
  # Development helpers (IEx functions) - disabled by default
  mcp_dev_helpers: false

# ============================================================================
# RETRY POLICIES CONFIGURATION
# ============================================================================
# Retry policies for external service calls with exponential backoff
config :prismatic, :retry_policies, %{
  blackboard: [max_attempts: 3, base_delay: 50, max_delay: 1000],
  health_monitor: [max_attempts: 5, base_delay: 100, max_delay: 2000],
  application_registry: [max_attempts: 3, base_delay: 50, max_delay: 1000],
  telemetry: [max_attempts: 2, base_delay: 100, max_delay: 500],
  mcp_exec: [max_attempts: 3, base_delay: 100, max_delay: 1000]
}

# Configure Mix tasks and generators
config :prismatic,
  ecto_repos: [Prismatic.Repo]

# Configure Prismatic Prompt Library
config :prismatic,
  prompt_storage_adapter: Prismatic.Prompts.Storage.PrismaticAdapter,
  prompt_library: [
    # Multi-backend storage configuration
    # Fast in-memory cache for frequently accessed prompts
    cache_adapter: :ets_cache,
    # Persistent storage for all prompts
    database_adapter: :database,
    # Full-text search index for prompt discovery
    search_adapter: :search,
    # Relationship and dependency tracking
    graph_adapter: :graph,

    # Storage behavior configuration
    # Backends to write to
    write_targets: [:ets_cache, :database, :search],
    # Fallback order for reads
    read_preference: [:ets_cache, :database],
    # Auto-index prompt relationships
    index_relationships: true,
    # Track prompt version history
    enable_versioning: true,
    # Emit performance metrics
    enable_telemetry: true,

    # Validation and processing
    # Validate prompts before storage
    validate_on_write: true,
    # Generate IDs if not provided
    auto_generate_ids: true,
    # Normalize whitespace and formatting
    normalize_content: true,

    # Cache configuration
    # Cache entries for 24 hours
    cache_ttl: to_timeout.(day: 1),
    # Maximum cached prompts
    cache_max_size: 10_000,

    # Search configuration
    # Batch size for search indexing
    search_index_batch_size: 100,
    # Search index refresh frequency
    search_refresh_interval: to_timeout.(second: 30),

    # Performance tuning
    # Index prompts asynchronously
    async_indexing: true,
    # Batch writes for performance
    batch_write_size: 50,
    # Database connection pool size
    connection_pool_size: 10
  ]

# PrismaticApi - Auto-introspecting REST API
config :prismatic_api, PrismaticApi.Endpoint,
  url: [host: "localhost"],
  adapter: Bandit.PhoenixAdapter,
  render_errors: [formats: [json: PrismaticApi.ErrorJSON], layout: false],
  pubsub_server: Prismatic.PubSub

config :prismatic_api,
  blocked_modules: [],
  allowed_modules: nil,
  rescan_interval_ms: 0

# Configure PrismaticAudio - Real-time Speech-to-Text System
config :prismatic_audio,
  # Enable cloud providers (WhisperLocal will be added in Phase 8)
  providers: [:deepgram, :assembly_ai],
  # Routing policy: :latency, :cost, :privacy, :accuracy
  routing_policy: :latency,
  # Telemetry configuration
  telemetry_prefix: [:prismatic_audio],
  # API keys (use environment variables in production)
  deepgram_api_key: System.get_env("DEEPGRAM_API_KEY"),
  assemblyai_api_key: System.get_env("ASSEMBLYAI_API_KEY")

# Configure PrismaticCore JWT authentication
config :prismatic_core, :jwt,
  # Default algorithm (HS256 for dev, RS256 for prod)
  algorithm: :hs256,
  # Token issuer
  issuer: "prismatic-platform",
  # Token audience for MCP API
  audience: "mcp-api",
  # Access token expiration (1 hour)
  expiration_hours: 1,
  # Refresh token expiration (24 hours)
  refresh_hours: 24,
  # Default secret - will be overridden in dev.exs and runtime.exs for production
  secret_key: System.get_env("MCP_JWT_SECRET") || "default-config-jwt-secret"

# Configure PrismaticCore feature flags
# Master toggle for MCP infrastructure - disabled by default in production
config :prismatic_core, :mcp_enabled, false

# Configure PrismaticCore rate limiting
config :prismatic_core, :rate_limiter,
  # Default rate limit window in milliseconds (1 minute)
  default_window_ms: 60_000,
  # Default maximum requests per window
  default_max_requests: 60,
  # Cleanup interval for expired entries (5 minutes)
  cleanup_interval_ms: 300_000,
  # Enable/disable rate limiting globally
  enabled: true

# Configure PrismaticCore RBAC authorization
config :prismatic_core, :rbac,
  # Default role for users without assigned roles
  default_role: :guest,
  # Enable context-based permissions (resource-specific rules)
  enable_context_permissions: true,
  # Cache permissions for performance
  cache_permissions: true

# Configure IR/PVM Ecto repository
config :prismatic_ir_pvm,
  ecto_repos: [PrismaticIrPvm.Repo]

# Configure PrismaticIrPvmWeb Phoenix endpoint (ARCHER SUPREME FIX)
config :prismatic_ir_pvm_web, PrismaticIrPvmWebWeb.Endpoint,
  url: [host: "localhost"],
  adapter: Bandit.PhoenixAdapter,
  render_errors: [
    formats: [html: PrismaticIrPvmWebWeb.ErrorHTML, json: PrismaticIrPvmWebWeb.ErrorJSON],
    layout: false
  ],
  pubsub_server: Prismatic.PubSub,
  live_view: [signing_salt: "emergency_ir_pvm_signing_salt"],
  secret_key_base: "emergency_ir_pvm_secret_key_base_for_development_only_replace_in_production"

# Configure Prismatic Self-Healing Kernel
config :prismatic_kernel,
  # Operational mode: :auto, :assist, :drive
  default_mode: :assist,
  # Health monitoring interval (milliseconds)
  # 5 minutes
  health_check_interval: 300_000,
  # Enable/disable automatic healing
  auto_heal_enabled: false,
  # Maximum concurrent operations
  max_concurrent_operations: 3,
  # Safety controller settings
  safety_controller: [
    # Require approval for destructive operations
    require_approval: true,
    # Maximum rollback depth
    max_rollback_depth: 10,
    # Emergency stop enabled
    emergency_stop_enabled: true
  ],
  # ADR system settings
  adr_system: [
    # Auto-generate ADRs for operations
    auto_generate: true,
    # ADR storage directory
    storage_dir: "docs/adrs"
  ]

# MCP auto-boot (Prismatic.MCP.AutoBootOrchestrator) is opt-in (#2089). With autoboot off the
# orchestrator stays dormant: it starts, health-checks and recovers no MCP server. With it on,
# the orchestrator boots the fleet when it initialises. Enable it for an explicit server
# deployment with PRISMATIC_MCP_AUTOBOOT=1 (or `true`), which config/runtime.exs reads at boot
# (this file is evaluated at build time for a release), or per run with
# `mix mcp.autoboot start`. config/test.exs pins it off and runtime.exs leaves test alone.
# apps/prismatic_mcp/config is never loaded: the app's mix.exs points config_path here.
config :prismatic_mcp, autoboot: false

# PrismaticOllama - Local AI Integration
config :prismatic_ollama,
  base_url: System.get_env("OLLAMA_BASE_URL", "http://localhost:11434"),
  default_model: System.get_env("OLLAMA_DEFAULT_MODEL", "qwen2.5-coder:7b"),
  embedding_model: "bge-m3",
  timeout_ms: 120_000

# ============================================================================
# OSINT CORE CIRCUIT BREAKER CONFIGURATION
# ============================================================================
# Universal circuit breaker for OSINT adapters with Redis-backed distributed state.
# Provides fault tolerance across nodes via Redis for distributed resilience.
config :prismatic_osint_core, :circuit_breaker,
  # Number of failures before opening circuit
  failure_threshold: 5,
  # Milliseconds before trying recovery
  recovery_timeout: 30_000,
  # Number of successes before closing circuit
  success_threshold: 3,
  # Use Redis for distributed state across nodes
  redis_enabled: true,
  # ETS cache TTL for local circuit state (ms)
  ets_cache_ttl: 5_000

# OSINT Core persistence Repo. `PrismaticWeb.Repo` is a plain `defdelegate`
# module (see apps/prismatic_web/lib/prismatic_web/repo.ex) with no
# supervised Ecto process of its own, so `ProvenanceArtifacts.repo_running?/1`
# (an `Ecto.Repo.Registry` lookup) always reported :repo_unavailable against
# it outside of tests that manually override this key — silently disabling
# the entire ADR-028 provenance spine (artifacts/assertions never persisted)
# in real dev/prod runtime. Point at the real, supervised repo directly; this
# is a plain config atom, not a compile-time reference, so it introduces no
# circular dependency.
config :prismatic_osint_core, :repo, Prismatic.Repo

# ============================================================================
# PRISMATIC PERIMETER CONFIGURATION
# ============================================================================
# External Attack Surface Management (EASM) configuration
config :prismatic_perimeter,
  sandbox_enabled: true,
  sandbox: [
    isolation_level: :standard,
    rate_limit: 100,
    rate_window_ms: 60_000,
    # Will be overridden by runtime.exs
    memory_limit_mb: 4096,
    cpu_limit_percent: 80,
    max_operations: 1000
  ]

# Configure Prismatic Storage adapters
config :prismatic_storage,
  # ============================================================================
  # 6-ADAPTER POLYGLOT PERSISTENCE ECOSYSTEM (ARCHER SUPREME)
  # ============================================================================
  # Complete storage ecosystem with specialized adapters for different data patterns:
  # - ETS: High-performance in-memory cache
  # - DuckDB: Analytics and knowledge warehouse
  # - Ecto: ACID transactions and relational data
  # - Meilisearch: Full-text search with typo tolerance
  # - KuzuDB: Graph traversal and relationship analysis (OPTIONAL - requires GLIBC 2.38+)
  # - Redis: Distributed cache and real-time pub/sub
  # CONDITIONAL: Graph database (requires GLIBC 2.38+ - optional in production)
  # Enable with: KUZU_ENABLED=true environment variable
  adapters:
    [
      # In-memory cache for hot data (primary cache)
      ets_cache: {PrismaticStorageEts, [table_name: :osint_data, options: [:named_table, :public]]},
      # Analytics warehouse for structured queries
      knowledge: {PrismaticStorage.DuckDB.Adapter, []},
      # ACID database for relational data and transactions
      database: {PrismaticStorageEcto, [repo: Prismatic.Repo]},
      # Full-text search engine for content discovery
      search: {PrismaticStorageMeilisearch, []},
      # Distributed cache and pub/sub messaging
      cache: {PrismaticStorageRedis, []}
    ] ++
      (if System.get_env("KUZU_ENABLED") == "true" do
         [graph: {PrismaticStorageKuzudb, []}]
       else
         []
       end),
  # Default adapter for general-purpose operations
  default_adapter: :ets_cache,

  # ✨ NEW: Cross-adapter synergy patterns (30× transformation enablers)
  synergy_patterns: [
    # 1. Unified search across all adapters
    :unified_search,
    # 2. Cross-adapter data migration
    :seamless_migration,
    # 3. Multi-adapter transactions
    :distributed_transactions,
    # 4. Real-time sync via Redis pub/sub
    :realtime_sync,
    # 5. Graph-enhanced search ranking
    :graph_search,
    # 6. Analytics-driven optimization
    :adaptive_routing
  ]

# Configure Prismatic Storage Health Monitoring
config :prismatic_storage_core, PrismaticStorageCore.Health,
  # Health check interval in milliseconds (30 seconds)
  health_check_interval: to_timeout.(second: 30),
  # Health check timeout in milliseconds (5 seconds)
  health_check_timeout: to_timeout.(second: 5),
  # Maximum acceptable latency in milliseconds (1 second)
  latency_threshold: to_timeout.(second: 1),
  # Enable automatic failover to backup adapters
  failover_enabled: true,
  # Adapter priority for failover (primary -> backup)
  adapter_priority: [
    # Primary - fastest for caching
    :redis,
    # Backup 1 - in-memory fallback
    :ets_cache,
    # Backup 2 - persistent fallback
    :database
  ],
  # Number of consecutive failures before marking adapter unhealthy
  # ============================================================================
  # PRISMATIC STORAGE REDIS CONFIGURATION
  failure_threshold: 3,
  # Recovery check interval after marking unhealthy (1 minute)
  # ============================================================================
  # Redis adapter for distributed caching, pub/sub, and circuit breaker state
  recovery_check_interval: to_timeout.(minute: 1)

config :prismatic_storage_redis, PrismaticStorageRedis,
  host: "localhost",
  port: 6379,
  password: nil,
  database: 0,
  pool_size: 10,
  timeout: 5_000,
  max_connections: 50,
  serializer: Jason,
  ssl: false,
  reconnect_interval: 1_000

# Configure token cleanup background job
config :prismatic_web, PrismaticWeb.Accounts.TokenCleanup,
  # Run cleanup every 24 hours
  cleanup_interval_hours: 24,
  # Wait 60 minutes after startup before first cleanup
  initial_delay_minutes: 60,
  # Delete up to 1000 tokens per batch
  batch_size: 1000

config :prismatic_web, PrismaticWeb.Endpoint,
  url: [host: "localhost"],
  adapter: Bandit.PhoenixAdapter,
  render_errors: [
    formats: [html: PrismaticWeb.ErrorHTML, json: PrismaticWeb.ErrorJSON],
    layout: false
  ],
  pubsub_server: Prismatic.PubSub,
  live_view: [signing_salt: "ilo7Cqhy"]

# Configures the endpoint
# Gettext i18n configuration
config :prismatic_web, PrismaticWeb.Gettext,
  default_locale: "en",
  locales: ~w(en cs)

# LLM Rate Limiter Configuration
# ============================================================================
# Production-grade rate limiting for LLM requests
config :prismatic_web, PrismaticWeb.LLM.RateLimiter,
  # Enable rate limiting (set to false to disable)
  enabled: true,
  # Per-user limit (requests per minute)
  per_user_limit: 100,
  # Per-IP limit (requests per minute)
  per_ip_limit: 1000,
  # Burst allowance (extra tokens for bursts)
  burst_allowance: 10,
  # Cleanup interval (milliseconds)
  cleanup_interval: 60_000,
  # Token refill rate (tokens per second)
  token_refill_rate: 100 / 60

config :prismatic_web, PrismaticWeb.Plugs.AuthRateLimiter,
  # Maximum failed login attempts per IP address before lockout
  max_attempts_per_ip: 5,

  # Maximum failed login attempts per email before lockout
  # (prevents distributed attacks across multiple IPs)
  max_attempts_per_email: 3,

  # Time window for IP-based rate limiting (minutes)
  ip_window_minutes: 5,

  # Time window for email-based rate limiting (minutes)
  email_window_minutes: 10,

  # Exponential backoff lockout durations (minutes)
  # First lockout: 5 minutes
  # Second lockout: 15 minutes
  # Third+ lockout: 60 minutes (1 hour)
  lockout_durations: [5, 15, 60]

# ============================================================================
# CUSTOMER DISCOVERY CALENDAR INTEGRATION
# ============================================================================
# Calendar API configuration for interview scheduling
config :prismatic_web, :calendar,
  # Calendar provider: :google_calendar or :calendly
  provider: System.get_env("CALENDAR_PROVIDER") || "google_calendar",
  # Google Calendar configuration
  google_calendar: %{
    client_id: System.get_env("GOOGLE_CALENDAR_CLIENT_ID"),
    client_secret: System.get_env("GOOGLE_CALENDAR_CLIENT_SECRET"),
    refresh_token: System.get_env("GOOGLE_CALENDAR_REFRESH_TOKEN"),
    calendar_id: System.get_env("GOOGLE_CALENDAR_CALENDAR_ID") || "primary",
    # Meeting provider: google_meet, zoom, or teams
    meeting_provider: System.get_env("MEETING_PROVIDER") || "google_meet"
  },
  # Calendly configuration
  calendly: %{
    api_key: System.get_env("CALENDLY_API_KEY"),
    org_uri: System.get_env("CALENDLY_ORG_URI"),
    user_uri: System.get_env("CALENDLY_USER_URI"),
    event_type_uuid: System.get_env("CALENDLY_EVENT_TYPE_UUID")
  },
  # Default interview settings
  defaults: %{
    duration_minutes: 30,
    time_zone: "America/New_York",
    interviewer_email: System.get_env("DEFAULT_INTERVIEWER_EMAIL") || "team@prismatic.com"
  },
  # Business hours validation (Eastern Time)
  business_hours: %{
    start_hour: 9,
    # 9 AM ET
    end_hour: 17,
    # 5 PM ET
    days: [1, 2, 3, 4, 5]
    # Monday-Friday
  }

# Disable Phoenix.HTML for Hawkeye routes
config :prismatic_web, :hawkeye,
  disable_html_pipeline: true,
  api_only_routes: true

# Mount path for the unified Hawkeye HTML landing page served by the single
# PrismaticWeb endpoint (standalone PrismaticHawkeyeWeb.Endpoint is retired).
# Read at compile time by PrismaticWeb.Router (@hawkeye_landing_path).
config :prismatic_web, :hawkeye_landing_path, "/hawkeye/landing"

config :prismatic_web, :llm,
  # Enable/disable streaming globally
  streaming_enabled: true,

  # Streaming timeout in milliseconds (60 seconds)
  streaming_timeout: to_timeout.(minute: 1),

  # ============================================================================
  # AUTHENTICATION RATE LIMITING CONFIGURATION

  # Maximum size of chunk buffer before processing
  # ============================================================================
  # Protects against brute-force attacks on login endpoints.
  # See apps/prismatic_web/lib/prismatic_web/plugs/auth_rate_limiter.ex

  chunk_buffer_size: 100,

  # SSE heartbeat interval to keep connection alive (15 seconds)
  sse_heartbeat_interval: to_timeout.(second: 15),

  # Maximum concurrent streaming sessions per LiveView
  max_concurrent_streams: 5,

  # Retry configuration for failed streams
  stream_retry: %{
    max_attempts: 3,
    initial_delay_ms: 1000,
    backoff_multiplier: 2
  },

  # Provider-specific streaming settings
  providers: %{
    openai: %{
      chunk_delimiter: "\n\n",
      completion_marker: "data: [DONE]"
    },
    anthropic: %{
      chunk_delimiter: "\n\n",
      completion_event: "message_stop"
    },

    # ============================================================================
    # MULTI-FACTOR AUTHENTICATION (MFA) CONFIGURATION
    # ============================================================================
    # TOTP-based MFA with QR code provisioning and backup codes.
    # See apps/prismatic_web/lib/prismatic_web/accounts/mfa.ex

    ollama: %{
      chunk_delimiter: "\n",
      format: :ndjson
    },
    lmstudio: %{
      chunk_delimiter: "\n\n",
      completion_marker: "data: [DONE]"
    }
  }

config :prismatic_web, :mfa,
  # Application name shown in authenticator apps
  issuer: "Prismatic Platform",

  # Roles that require MFA (empty list = optional for all)
  enforce_for_roles: [:admin, :analyst],

  # Number of backup codes to generate
  backup_codes_count: 10,

  # TOTP settings (RFC 6238 compliant)
  totp_period: 30,
  # Time step in seconds
  totp_digits: 6,
  # Number of digits in code
  totp_hash: :sha256,
  # Hash algorithm
  # ============================================================================
  # STRIPE PAYMENT CONFIGURATION

  # Grace period before MFA becomes mandatory for new admin users
  # ============================================================================
  # Stripe API configuration for subscription billing
  # API keys are set per environment (dev.exs, prod.exs)

  grace_period_days: 7

config :prismatic_web, :stripe,
  # 14-day free trial for all new subscriptions
  trial_period_days: 14,

  # Stripe Price IDs (set in environment config)
  price_ids: %{
    starter_monthly: {:system, "STRIPE_PRICE_STARTER_MONTHLY"},
    starter_annual: {:system, "STRIPE_PRICE_STARTER_ANNUAL"},
    professional_monthly: {:system, "STRIPE_PRICE_PRO_MONTHLY"},
    professional_annual: {:system, "STRIPE_PRICE_PRO_ANNUAL"},
    enterprise_monthly: {:system, "STRIPE_PRICE_ENT_MONTHLY"},
    enterprise_annual: {:system, "STRIPE_PRICE_ENT_ANNUAL"}
  },

  # Feature limits per tier
  tier_limits: %{
    starter: %{
      investigations_limit: 50,
      users_limit: 1,
      api_enabled: false,
      api_calls_per_day: 0
    },
    professional: %{
      investigations_limit: 500,
      users_limit: 5,
      api_enabled: true,
      api_calls_per_day: 1000
    },
    enterprise: %{
      investigations_limit: :unlimited,
      users_limit: :unlimited,
      api_enabled: true,
      api_calls_per_day: :unlimited
    }
  }

config :prismatic_web,
  ecto_repos: [Prismatic.Repo],
  generators: [context_app: :prismatic, binary_id: true, timestamp_type: :utc_datetime_usec]

config :stripity_stripe,
  # Configure tailwind (the version is required)
  # See apps/prismatic_web/lib/prismatic_web/llm/ for implementation.
  # ============================================================================
  # LLM STREAMING CONFIGURATION
  # ============================================================================
  # Configuration for streaming chat completions from LLM providers.
  api_key: {:system, "STRIPE_SECRET_KEY"},
  public_key: {:system, "STRIPE_PUBLIC_KEY"},
  webhook_secret: {:system, "STRIPE_WEBHOOK_SECRET"}

config :tailwind,
  version: "3.4.13",
  # Output file is `app.tailwind.css` (NOT `app.css`). Reason: esbuild's
  # bundle of `js/app.js` includes `import('monaco-editor')`, and esbuild
  # auto-extracts every CSS file imported transitively from JS into a
  # sibling `<entry>.css`. So esbuild always emits `app.css` filled with
  # monaco's stylesheet. If Tailwind also wrote `app.css`, esbuild (which
  # runs second in the `assets.build` alias) would overwrite the entire
  # Tailwind utility layer, leaving the platform unstyled (this regression
  # was introduced 2026-02-28 in 0950f4a08b2 and not noticed until now).
  #
  # Layouts link BOTH files in this order: Tailwind first (base layer),
  # then esbuild's app.css (monaco styles, scoped to .monaco-editor).
  # Pattern matches the canonical Phoenix-monaco recipe at
  # https://github.com/szajbus/phoenix_monaco_example.
  prismatic_web: [
    args: ~w(
      --config=assets/tailwind.config.js
      --input=assets/css/app.css
      --output=priv/static/assets/app.tailwind.css
    ),
    cd: Path.expand("../apps/prismatic_web", __DIR__)
  ],
  prismatic_ir_pvm_web: [
    args: ~w(
      --config=tailwind.config.js
      --input=css/app.css
      --output=../priv/static/assets/app.css
    ),
    cd: Path.expand("../apps/prismatic_ir_pvm_web/assets", __DIR__)
  ]

# Configure Tesla to disable deprecated builder warning
config :tesla, disable_deprecated_builder_warning: true

# Configure Ueberauth providers for SSO
config :ueberauth, Ueberauth,
  providers: [
    google: {Ueberauth.Strategy.Google, []},
    github: {Ueberauth.Strategy.Github, []},
    microsoft: {Ueberauth.Strategy.Microsoft, []}
  ]

config :ueberauth, Ueberauth.Strategy.Github.OAuth,
  client_id: System.get_env("GITHUB_CLIENT_ID"),
  client_secret: System.get_env("GITHUB_CLIENT_SECRET")

# Configure OAuth provider credentials (environment variables in runtime.exs)
config :ueberauth, Ueberauth.Strategy.Google.OAuth,
  client_id: System.get_env("GOOGLE_CLIENT_ID"),
  # ============================================================================
  # APP IDE CONFIGURATION - Browser-based Claude Code IDE
  # ============================================================================
  client_secret: System.get_env("GOOGLE_CLIENT_SECRET")

config :ueberauth, Ueberauth.Strategy.Microsoft.OAuth,
  # OPS Panel configuration
  client_id: System.get_env("MICROSOFT_CLIENT_ID"),
  client_secret: System.get_env("MICROSOFT_CLIENT_SECRET")

import_config "reference_data.exs"
import_config "ops.exs"
import_config "phases.exs"

config :app_ide, AppIdeWeb.Endpoint,
  url: [host: "localhost"],
  adapter: Bandit.PhoenixAdapter,
  render_errors: [
    formats: [html: AppIdeWeb.ErrorHTML, json: AppIdeWeb.ErrorJSON],
    layout: false
  ],
  pubsub_server: AppIde.PubSub,
  live_view: [signing_salt: "kJ9xH2mP"]

config :app_ide,
  workspace_allowlist: [],
  max_sessions: 10,
  session_timeout_ms: 3_600_000,
  max_job_duration_ms: 300_000,
  max_concurrent_jobs: 5,
  audit_enabled: true

import_config "#{config_env()}.exs"
