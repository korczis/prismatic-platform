# M5M Test Performance Optimization Configuration
# Optimized test configuration for <3-minute test suite execution

import Config

# ============================================================================
# M5M TEST PERFORMANCE OPTIMIZATION
# ============================================================================

# ExUnit Performance Configuration
config :ex_unit,
  # Maximum parallel test cases - utilize all CPU cores efficiently
  max_cases: System.schedulers_online() * 3,
  # Increased timeout for complex tests
  timeout: 120_000,
  # Optimized test reporting
  formatters: [ExUnit.CLIFormatter],
  # Capture logs for debugging
  capture_log: true,
  # Exclude slow/flaky tests by default
  exclude: [:skip, :pending, :slow],
  # Show slowest tests for optimization opportunities
  slowest: 20

# ============================================================================
# OPTIMIZED DATABASE POOL CONFIGURATION
# ============================================================================

# Test Database Pool Optimization
# Dynamically sized pools based on test category and CPU cores
optimized_pool_size = max(System.schedulers_online() * 2, 20)
optimized_ownership_timeout = 180_000  # 3 minutes

# Prismatic Main Database
config :prismatic, Prismatic.Repo,
  username: "postgres",
  password: "postgres",
  hostname: System.get_env("POSTGRES_HOST") || "localhost",
  database: "prismatic_test#{System.get_env("MIX_TEST_PARTITION")}",
  pool: Ecto.Adapters.SQL.Sandbox,
  # Optimized pool size for parallel execution
  pool_size: optimized_pool_size,
  # Extended ownership timeout for complex tests
  ownership_timeout: optimized_ownership_timeout,
  # Reduced queue target for faster test execution
  queue_target: 2_000,
  queue_interval: 500,
  # Disable migration logging in tests
  log: false,
  # Optimized connection settings
  timeout: 30_000,
  # Prepare statements for better performance
  prepare: :named

# Customer Success Database
config :prismatic_customer_success, PrismaticCustomerSuccess.Repo,
  username: "postgres",
  password: "postgres",
  hostname: System.get_env("POSTGRES_HOST") || "localhost",
  database: "prismatic_customer_success_test#{System.get_env("MIX_TEST_PARTITION")}",
  pool: Ecto.Adapters.SQL.Sandbox,
  pool_size: optimized_pool_size,
  ownership_timeout: optimized_ownership_timeout,
  queue_target: 2_000,
  queue_interval: 500,
  log: false,
  timeout: 30_000

# Hawkeye Database
config :hawkeye, Hawkeye.Repo,
  username: "postgres",
  password: "postgres",
  hostname: System.get_env("POSTGRES_HOST") || "localhost",
  database: "hawkeye_test#{System.get_env("MIX_TEST_PARTITION")}",
  pool: Ecto.Adapters.SQL.Sandbox,
  pool_size: optimized_pool_size,
  ownership_timeout: optimized_ownership_timeout,
  queue_target: 2_000,
  log: false,
  timeout: 30_000

# IR PVM Database
config :prismatic_ir_pvm, PrismaticIrPvm.Repo,
  username: "postgres",
  password: "postgres",
  hostname: System.get_env("POSTGRES_HOST") || "localhost",
  database: "prismatic_ir_pvm_test#{System.get_env("MIX_TEST_PARTITION")}",
  pool: Ecto.Adapters.SQL.Sandbox,
  pool_size: optimized_pool_size,
  ownership_timeout: optimized_ownership_timeout,
  queue_target: 2_000,
  log: false,
  timeout: 30_000

# Sparkline Database
config :sparkline, Sparkline.Repo,
  username: "postgres",
  password: "postgres",
  hostname: System.get_env("POSTGRES_HOST") || "localhost",
  database: "sparkline_test#{System.get_env("MIX_TEST_PARTITION")}",
  pool: Ecto.Adapters.SQL.Sandbox,
  pool_size: optimized_pool_size,
  log: false,
  timeout: 30_000

# ============================================================================
# MEMORY OPTIMIZATION CONFIGURATION
# ============================================================================

# Erlang VM Memory Settings for Test Environment
# Optimized garbage collection for test workloads
config :kernel,
  # More aggressive garbage collection in tests
  logger_level: :warning,
  # Optimize process memory
  spawn_opt: [:link, :monitor, {:min_heap_size, 233}]

# Phoenix Endpoint Optimization for Tests
config :prismatic_web, PrismaticWeb.Endpoint,
  http: [ip: {127, 0, 0, 1}, port: 4002],
  secret_key_base: "test_secret_key_base_at_least_64_bytes_long_for_testing_environment_optimization",
  server: false,
  # Disable live reloading in tests
  live_reload: [
    enabled: false
  ],
  # Optimize static file serving
  static_url: [host: "localhost", port: 4002],
  # Disable HTTPS redirects in tests
  force_ssl: false

# ============================================================================
# SERVICE OPTIMIZATION FOR TESTS
# ============================================================================

# Disable heavy services during tests
config :prismatic,
  # Disable OSINT monitoring to reduce startup time
  osint_monitoring_enabled: false,
  # Disable complex supervision trees not needed for tests
  living_intelligence_enabled: false,
  # Disable external service integrations
  external_apis_enabled: false,
  # Enable test mode optimizations
  test_mode_optimizations: true

# Disable PDF generation in tests
config :pdf_generator,
  raise_on_missing_wkhtmltopdf_binary: false,
  # Disable actual PDF generation
  disable_pdf_generation: true

# ChromicPDF test optimization
config :chromic_pdf,
  # Disable Chrome in test environment
  on_demand: false,
  discard: true,
  # Disable PDF generation completely
  offline: true

# Disable Finch HTTP client pools in tests (use mocks)
config :finch,
  # Minimal configuration for tests
  default_pool_config: %{
    size: 2,
    count: 1
  }

# ============================================================================
# LOGGING OPTIMIZATION
# ============================================================================

# Minimal logging for test performance
config :logger,
  level: :warning,
  compile_time_purge_matching: [
    [level_lower_than: :warning]
  ],
  # Disable console output except for critical errors
  backends: []

# Disable Phoenix request logging
config :phoenix,
  logger: false

# ============================================================================
# TEST CATEGORY CONFIGURATION
# ============================================================================

# Configure test environment variables for category-based execution
System.put_env("TEST_CATEGORY", System.get_env("TEST_CATEGORY") || "unit")
System.put_env("PARALLEL_EXECUTION", "true")
System.put_env("OPTIMIZE_MEMORY", "true")

# Performance monitoring configuration
config :telemetry,
  # Disable telemetry in tests unless explicitly needed
  enabled: false

# Disable Broadway in tests
config :broadway,
  # Minimal configuration
  test_mode: true

# ============================================================================
# M5M COMPLIANCE VALIDATION
# ============================================================================

# Configure automatic M5M compliance checking
config :prismatic, :test_performance,
  # Enable M5M compliance monitoring
  m5m_compliance_enabled: true,
  # Maximum test suite duration (3 minutes)
  max_suite_duration_ms: 180_000,
  # Maximum category duration (5 minutes)
  max_category_duration_ms: 300_000,
  # Memory limit (2GB)
  memory_limit_bytes: 2_000_000_000,
  # CPU efficiency target (80%)
  cpu_efficiency_target: 0.80,
  # Enable automatic optimization
  auto_optimization_enabled: true

# ============================================================================
# ENVIRONMENT-SPECIFIC OPTIMIZATIONS
# ============================================================================

# CI/CD Environment Optimizations
if System.get_env("CI") do
  # Additional CI-specific optimizations
  config :ex_unit,
    # Reduced parallelism in CI due to limited resources
    max_cases: 10,
    # Increased timeout for CI environment
    timeout: 180_000

  # Reduce database pools in CI
  config :prismatic, Prismatic.Repo,
    pool_size: 15,
    ownership_timeout: 240_000

  # Disable expensive operations in CI
  config :prismatic,
    ci_mode: true,
    disable_heavy_computations: true
end

# Local Development Optimizations
if System.get_env("MIX_ENV") == "test" and not System.get_env("CI") do
  # Local development can use more resources
  config :ex_unit,
    max_cases: System.schedulers_online() * 4

  # Enable development-specific test helpers
  config :prismatic,
    dev_test_helpers_enabled: true
end