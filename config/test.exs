import Config

# ============================================================================
# APP IDE TEST CONFIGURATION
# ============================================================================
alias Ecto.Adapters.SQL.Sandbox

# ============================================================================
# ============================================================================
#   username: "postgres",
#   password: "postgres",
config :app_ide, AppIdeWeb.Endpoint,
  http: [ip: {127, 0, 0, 1}, port: 4016],
  secret_key_base: "test_only_app_ide_secret_key_base_must_be_at_least_64_bytes_long_for_testing",
  server: false

config :app_ide,
  workspace_allowlist: ["/tmp/test_workspace"],
  max_sessions: 10,
  session_timeout_ms: 60_000,
  audit_enabled: false

config :chromic_pdf,
  on_demand: true,
  discard: true

# Initialize plugs at runtime for faster test compilation
# Configure ChromicPDF for test environment (disable or use test-friendly config)
#   hostname: System.get_env("POSTGRES_HOST") || "localhost",
#   pool: Sandbox,
config :joken, default_signer: "test-jwt-secret-key-for-deterministic-testing-results"

config :logger, :console, level: :warning

config :phoenix, :plug_init_mode, :runtime

# Enable helpful, but potentially expensive runtime checks
#   pool_size: System.schedulers_online() * 2,
#   ownership_timeout: 120_000,
#   timeout: 60_000
# Configure embeddings for test environment
config :phoenix_live_view,
  enable_expensive_runtime_checks: true

# Quality gates never run their built-in `mix` commands in tests (#2088): `mix test --cover`
# from inside the suite would run the suite again. Gates whose command a test overrides
# (`:gate_overrides`) still run.
config :prismatic, Prismatic.Autoevolve.QualityGates, real_commands: false

config :prismatic, Prismatic.Embeddings,
  provider: :openai,
  providers: %{
    # ============================================================================
    # JOKEN JWT CONFIGURATION FOR PRISMATIC PERIMETER
    # Configure AI Drift with ecto_repos for migrations
    # ============================================================================
    # Configure Joken for JWT token generation and validation
    openai: %{
      base_url: "https://api.openai.com/v1",
      api_key: "test-api-key",
      model: "text-embedding-3-small",
      dimensions: 384
    },
    ollama: %{
      base_url: "http://localhost:11434",
      model: "bge-m3",
      dimensions: 1024,
      timeout: 30_000
    }
  },
  cache: %{
    embedding_ttl_hours: 24,
    query_cache_size: 1000
  }

# Configure Ollama embedder provider
config :prismatic, Prismatic.Embeddings.Providers.Ollama,
  base_url: "http://localhost:11434",
  model: "bge-m3",
  dimensions: 1024,
  timeout: 30_000

# In test we don't send emails
# =============================================================================
# The MIX_TEST_PARTITION environment variable provides built-in test
# partitioning in CI environment for 8-way parallel execution.
config :prismatic, Prismatic.Mailer, adapter: Swoosh.Adapters.Test

# A test run must not append to the tracked docs/reports/reality_gaps.jsonl (GitLab #2098).
# One file per test VM, so concurrent runs (partitions, worktrees) never share a ledger.
config :prismatic, Prismatic.NCLB.IncidentLoop,
  gaps_path: Path.join(System.tmp_dir!(), "prismatic_test_reality_gaps_#{System.pid()}.jsonl")

config :prismatic, Prismatic.Repo,
  username: "postgres",
  password: "postgres",
  # Use CI DATABASE_URL if available, otherwise localhost
  # Run `mix help test` for more information.
  # =============================================================================

  hostname: System.get_env("POSTGRES_HOST") || "localhost",
  database: "prismatic_test#{System.get_env("MIX_TEST_PARTITION")}",
  pool: Sandbox,
  # Optimized pool size for parallel execution (reduced per-partition)
  pool_size: "POOL_SIZE" |> System.get_env("10") |> String.to_integer(),
  # Increased ownership timeout for long-running tests in CI
  ownership_timeout: "OWNERSHIP_TIMEOUT" |> System.get_env("60000") |> String.to_integer(),
  # Queue management for high-concurrency scenarios
  queue_target: 5000,
  queue_interval: 1000,
  # Disable prepared statements for better connection sharing
  prepare: :unnamed

config :prismatic, :chaos,
  # Enabled for automated testing
  # =============================================================================
  # DATABASE CONFIGURATION FOR PARALLEL TESTS (ARCHER SUPREME Optimization)

  enabled?: true,
  default_profile: :test,

  # Only production-safe layers for integration tests
  allow_layers: [:process_kill, :data_corrupt, :semantic_deform],

  # Lower budget for focused testing
  entropy_budget_per_hour: 50,
  intensity: :low,

  # Dry-run mode for safety in CI
  dry_run?: true,

  # Test-friendly configuration
  ledger_wal_path: "priv/chaos/test_ledger.wal",

  # Minimal telemetry for fast tests
  telemetry: [
    enabled: true,
    detailed_logging: false,
    metrics_window_seconds: 60
  ],

  # Strict safety thresholds for test stability
  safety_thresholds: [
    cpu_usage_max: 0.85,
    memory_usage_max: 0.85,
    error_rate_max: 0.05,
    latency_p95_max_ms: 200,
    gc_pressure_max: 0.75
  ]

# Set environment to :test for conditional worker supervision
config :prismatic, :env, :test

# MCP (Model Context Protocol) configuration for testing
config :prismatic, :mcp,
  # Enable MCP endpoints in test environment
  enabled: false,
  # Test token (fixed for test reproducibility)
  token: "test-mcp-token-for-automated-testing-fixed-value-48-bytes",
  # Disable authentication for test environment
  require_auth: false,
  # Rate limiting configuration (generous limits for testing)
  # Set to 10000 requests/minute to avoid rate limiting during tests
  rate_limit_max_requests: 10_000,
  # Maximum concurrent executions
  # ============================================================================
  # CHAOS ENGINEERING - TEST ENVIRONMENT
  max_concurrent_executions: 10,
  # Test default society and room
  # ============================================================================
  # Test environment uses chaos for automated resilience testing.
  # Fast heartbeat for testing (1 second)
  default_society: "test_society",
  default_room: "test_room",
  heartbeat_interval_ms: 1_000

# ============================================================================
# MEILISEARCH TEST CONFIGURATION
# ============================================================================
# Configure Meilisearch for testing (matches GitHub Actions service config)
config :prismatic, :meilisearch,
  # Use localhost for local testing and GitHub Actions services
  host: System.get_env("MEILISEARCH_HOST") || "http://localhost:7700",
  # Test master key (matches GitHub Actions and docker-compose)
  # 1 second for overall health check in tests
  # Test index name
  api_key: System.get_env("MEILISEARCH_API_KEY") || "test-master-key",
  index: "test_documents",
  # Fast settings for testing
  batch_size: 100,
  timeout: 5_000,
  max_retries: 2,
  retry_delay: 500

# Set environment to test
config :prismatic, env: :test

# ============================================================================
# RESOURCEREGISTRY TEST CONFIGURATION (deterministic boot)
# ============================================================================
# The app-level registry does NOT open the persistent DETS snapshot in test; the
# Store/Reconciler/Registry tests drive the Store directly with isolated temp dirs.
config :prismatic_claude, PrismaticClaude.ResourceRegistry,
  persistent_cache?: false,
  reconcile_on_start?: false

# Configure PrismaticCore JWT authentication for testing
config :prismatic_core, :jwt,
  # Use HS256 for fast testing (no key pairs needed)
  algorithm: :hs256,
  # Test secret key (fixed for deterministic testing)
  secret_key: "test-jwt-secret-key-for-deterministic-testing-results",
  # Short expiration for testing edge cases
  expiration_hours: 1,
  # Moderate refresh for testing refresh functionality
  refresh_hours: 2

# Configure PrismaticCore feature flags for testing
# Master toggle for MCP infrastructure - disabled in test environment
config :prismatic_core, :mcp_enabled, false

# Configure PrismaticCore rate limiting for testing
config :prismatic_core, :rate_limiter,
  # Test-friendly rate limiting settings
  # 1 second window (fast tests)
  default_window_ms: 1_000,
  # Very high limit for parallel tests
  default_max_requests: 1000,
  # Clean up every 5 seconds (fast cleanup)
  cleanup_interval_ms: 5_000,
  # Enable for testing functionality
  enabled: true

# ============================================================================
# HAWKEYE DATABASE CONFIGURATION (TEST - Parallel Optimized)
# ============================================================================
config :prismatic_hawkeye, PrismaticHawkeye.Repo,
  username: "postgres",
  password: "postgres",
  hostname: System.get_env("POSTGRES_HOST") || "localhost",
  database: "hawkeye_test#{System.get_env("MIX_TEST_PARTITION")}",
  pool: Sandbox,
  pool_size: "POOL_SIZE" |> System.get_env("10") |> String.to_integer(),
  ownership_timeout: "OWNERSHIP_TIMEOUT" |> System.get_env("60000") |> String.to_integer(),
  prepare: :unnamed

# Set environment to :test for conditional behavior (e.g., schema management)
config :prismatic_hawkeye, :env, :test

# Configure Hawkeye Web endpoint for tests
config :prismatic_hawkeye_web, PrismaticHawkeyeWeb.Endpoint,
  http: [ip: {127, 0, 0, 1}, port: 4003],
  secret_key_base: "hawkeye_test_secret_base_***REMOVED***",
  server: false

# Configure IR/PVM Repo for testing (Parallel Optimized)
config :prismatic_ir_pvm, PrismaticIrPvm.Repo,
  username: "postgres",
  password: "postgres",
  hostname: System.get_env("POSTGRES_HOST") || "localhost",
  database: "prismatic_ir_pvm_test#{System.get_env("MIX_TEST_PARTITION")}",
  pool: Sandbox,
  pool_size: "POOL_SIZE" |> System.get_env("10") |> String.to_integer(),
  ownership_timeout: "OWNERSHIP_TIMEOUT" |> System.get_env("60000") |> String.to_integer(),
  queue_target: 5000,
  queue_interval: 1000,
  prepare: :unnamed

# Configure IR/PVM environment for testing (used by Application module)
config :prismatic_ir_pvm, :env, :test

# PrismaticKernel.Health.Monitor spawns `mix test` / `mix compile` / `mix credo`
# / `mix sobelow` etc. as subprocesses — would recursively spawn tests inside
# tests. Off in test; prod default keeps full self-healing kernel.
config :prismatic_kernel, :health_monitor_enabled, false

# MCP auto-boot stays dormant in tests whatever PRISMATIC_MCP_AUTOBOOT says (#2089). Tests
# that exercise the orchestrator pass `autoboot: true` to init/1 explicitly.
config :prismatic_mcp, autoboot: false

# PrismaticOllama - Use mock HTTP client in tests
config :prismatic_ollama,
  http_client: PrismaticOllama.HttpClient.Mock,
  base_url: "http://localhost:0",
  timeout_ms: 5_000

# Per-process NodeMac key/token overrides (NodeMac.with_overrides/2). Test only;
# off by default everywhere else.
config :prismatic_osint_social_media, allow_test_overrides: true

# Perimeter Web endpoint (disabled in test)
config :prismatic_perimeter_web, PrismaticPerimeterWeb.Endpoint,
  http: [ip: {127, 0, 0, 1}, port: 4106],
  server: false,
  # PrismaticSafety guardians spawn `mix` subprocesses that would hold
  # `_build/test` locks and interfere with `mix test`. Off in test; prod
  # default in PrismaticSafety.Application.guardians_enabled?/0 keeps them on.
  secret_key_base: "perimeter-web-test-secret-key-base-must-be-at-least-64-bytes-long-for-phoenix-security"

config :prismatic_safety, :guardians_enabled, false

# Disable SystemCollector in test environment to prevent spawn loop issues
config :prismatic_storage, PrismaticStorage.Telemetry.SystemCollector,
  enabled: false,
  os_mon_enabled: false

# ============================================================================
# DUCKDB TEST CONFIGURATION
# ============================================================================
# Use in-memory database for tests to avoid file lock contention
config :prismatic_storage_duckdb, use_memory_db: true

config :prismatic_storage_ecto, TestRepo,
  username: "postgres",
  password: "postgres",
  hostname: System.get_env("POSTGRES_HOST") || "localhost",
  database: "prismatic_storage_ecto_test#{System.get_env("MIX_TEST_PARTITION")}",
  pool: Sandbox,
  pool_size: "POOL_SIZE" |> System.get_env("10") |> String.to_integer()

# PrismaticTooling test configuration
config :prismatic_tooling,
  env: :test,
  health_timeout: 1_000

# ============================================================================
# EPISTEMIC ASSERTIONS - TEST (STRICT MODE)
# ============================================================================
# HAWKEYE Epistemic Hardening - Phase 2.5
# Strict mode ensures test suite catches epistemic violations
config :prismatic_visitor_intelligence, :epistemic_assertions,
  # GDPR erasure/export token signing secret (Phoenix.Token). Deterministic
  # test-only value — production reads GDPR_TOKEN_SECRET via config/runtime.exs
  enabled: true,
  # Raises EpistemicAssertionError on violations
  # and refuses to start without it. See PrismaticVisitorIntelligence.GDPR.TokenSecret.
  mode: :strict

config :prismatic_visitor_intelligence,
       :gdpr_token_secret,
       "test_only_gdpr_token_secret_deterministic_fixture_do_not_reuse_0000000"

# The DevTools TestRunner never shells out to `mix test` and never watches the working tree
# in tests (#2087). The application starts it as a singleton in the test env; tests that
# exercise runs or the watcher inject fakes through this same application env.
config :prismatic_web, PrismaticWeb.DevTools.TestRunner,
  runner: :disabled,
  watcher_starter: :disabled

# We don't run a server during test. If one is required,
# you can enable the server option below.
# For E2E tests with Wallaby, server needs to be running
config :prismatic_web, PrismaticWeb.Endpoint,
  http: [ip: {127, 0, 0, 1}, port: 4002],
  secret_key_base: "***REMOVED***",
  # Disable server by default, enable only for E2E tests with server: true tag
  server: false

# Configure test mocks for dependency injection
config :prismatic_web, :agent_registry, PrismaticWeb.Test.AgentRegistryMock

# Real DD cases are never committed; tests read the anonymised fixture tree.
config :prismatic_web, :dd_cases_root, Path.expand("../apps/prismatic_dd/test/fixtures/cases", __DIR__)
config :prismatic_web, :mcp_auto_loader, PrismaticClaude.McpAutoLoaderMock

# MCP LiveView module mocks for testing
config :prismatic_web, :mcp_blackboard_tools, Prismatic.MCP.Tools.BlackboardMock
config :prismatic_web, :mcp_execution_history, Prismatic.MCP.ExecutionHistoryMock
config :prismatic_web, :mcp_server, Prismatic.MCP.ServerMock

# Enable dev routes in test mode for LiveView testing
config :prismatic_web, dev_routes: true

config :prismatic_web,
  stripe_api_key: "sk_test_fake_test_key",
  stripe_publishable_key: "pk_test_fake_test_key",
  stripe_webhook_secret: "whsec_fake_test_secret",
  # Use FakeStripeClient from test/support for deterministic testing without real API calls
  stripe_client: PrismaticWeb.Billing.FakeStripeClient

# Using :manual testing mode - jobs can be tested explicitly
# name: ensures unique Oban instance to avoid conflicts with other apps
# Required for LiveView tests (signing_salt, secret_key_base)
# ============================================================================
# STRIPE TEST CONFIGURATION
# ============================================================================
# Use FakeStripeClient in test environment for deterministic testing
config :stripity_stripe,
  api_key: "sk_test_fake_test_key"

# Disable swoosh api client as it is only required for production adapters
config :swoosh, :api_client, false

# Wallaby browser automation configuration for E2E tests
config :wallaby,
  # Use Chrome for browser automation
  driver: Wallaby.Chrome,
  # Chrome-specific options
  chromedriver: [
    # Run headless for CI environments
    headless: System.get_env("CI") == "true" || System.get_env("WALLABY_HEADLESS") == "true"
  ],
  # Screenshot settings
  screenshot_on_failure: true,
  screenshot_dir: "tmp/wallaby_screenshots",
  # Timeouts
  max_wait_time: 10_000,
  # Phoenix server settings for E2E tests
  # Start server for E2E tests tagged with :e2e
  otp_app: :prismatic_web,
  # Use test endpoint
  endpoint: PrismaticWeb.Endpoint,
  # Enable SQL sandbox for E2E tests
  sql_sandbox: true

import_config "test.auto_start.exs"
