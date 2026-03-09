# CLAUDE.md - Prismatic Health

**Version**: 1.0.0
**Status**: Production - Universal Health Check System
**Created**: 2026-03-08
**Authority**: ARCHER SUPREME

---

## Navigation

| Link | Description |
|------|-------------|
| [Main Project](../../CLAUDE.md) | Platform overview |
| [Apps Overview](../README.md) | All applications |
| [Prismatic Core](../prismatic_core/CLAUDE.md) | Core platform utilities |
| [Prismatic Supervisor](../prismatic_supervisor/CLAUDE.md) | Application supervision system |
| [Prismatic System](../prismatic_system/CLAUDE.md) | System-level monitoring |
| [Prismatic Telemetry](../prismatic_telemetry/CLAUDE.md) | Metrics and observability |

---

## Overview

**Prismatic Health** is a robust, fault-tolerant, and production-ready health monitoring system for Elixir/OTP applications. It provides comprehensive health checking capabilities with configurable thresholds, circuit breaker patterns, and extensive telemetry integration. The system follows the **NO MERCY, NO DOUBTS** doctrine with 100% fault tolerance, never blocking or crashing while providing complete observability across all platform applications.

### Core Principles

| Principle | Implementation |
|-----------|----------------|
| **100% Fault Tolerant** | Never crashes or blocks, always returns within specified timeouts |
| **Universal Environment Support** | Works seamlessly across dev/staging/prod/test environments |
| **Circuit Breaker Protection** | Prevents cascade failures with automatic recovery mechanisms |
| **Comprehensive Telemetry** | Full observability with detailed metrics and event emission |
| **Self-Healing Architecture** | Automatic recovery and adaptation mechanisms |
| **Configurable Thresholds** | Environment-specific health check configuration |

### Key Features

- **5 Built-in Health Checkers** - Memory, disk space, database, Redis, external APIs
- **Circuit Breaker Pattern** - Fault tolerance and cascade failure prevention
- **Multiple Output Formats** - JSON, HTML, Prometheus metrics, text reports
- **Dynamic Configuration** - Runtime configuration updates and environment adaptation
- **Custom Checker Support** - Extensible architecture for application-specific health checks
- **Real-time Monitoring** - Continuous health assessment with configurable intervals
- **Advanced Reporting** - Dashboard generation and metrics visualization

---

## Architecture

### System Composition

```
Prismatic Health System
├── PrismaticHealth (Facade)               # Main public API and coordination
├── Health Checkers                        # Built-in health assessment modules
│   ├── Memory Checker                     # BEAM memory usage and GC stats
│   ├── Disk Space Checker                 # Filesystem usage monitoring
│   ├── Database Checker                   # Database connectivity and performance
│   ├── Redis Checker                      # Redis connectivity and metrics
│   └── External APIs Checker              # Third-party API availability
├── CircuitBreaker (GenServer)             # Fault tolerance and failure prevention
├── Config (GenServer)                     # Dynamic configuration management
├── Telemetry Integration                  # Event emission and metrics collection
└── Reporter                               # Multi-format report generation
```

### OTP Supervision Tree

```elixir
PrismaticHealth.Application
├── PrismaticHealth.Config                    # Configuration GenServer
├── PrismaticHealth.CircuitBreaker            # Circuit breaker GenServer
├── PrismaticHealth.Telemetry                 # Telemetry coordination
└── Registry (PrismaticHealth.CheckerRegistry) # Health checker process registry
```

### Core Modules

| Module | Purpose |
|--------|---------|
| `PrismaticHealth` | Main facade - health check orchestration and public API |
| `PrismaticHealth.Application` | OTP application supervisor with fault isolation |
| `PrismaticHealth.CircuitBreaker` | Fault tolerance and cascade failure prevention |
| `PrismaticHealth.Config` | Dynamic configuration with environment adaptation |
| `PrismaticHealth.Telemetry` | Comprehensive event emission and metrics collection |
| `PrismaticHealth.Reporter` | Multiple output formats (JSON, HTML, Prometheus, text) |
| `PrismaticHealth.Checkers.Memory` | BEAM memory usage monitoring with GC statistics |
| `PrismaticHealth.Checkers.DiskSpace` | Multi-path filesystem usage monitoring |
| `PrismaticHealth.Checkers.Database` | Database connectivity and query performance |
| `PrismaticHealth.Checkers.Redis` | Redis connectivity and performance metrics |
| `PrismaticHealth.Checkers.ExternalAPIs` | Third-party API availability monitoring |

---

## Built-in Health Checkers

### 1. Memory Checker (`PrismaticHealth.Checkers.Memory`)

Comprehensive BEAM memory usage monitoring with detailed breakdown:

```elixir
{:ok, status, data} = PrismaticHealth.Checkers.Memory.health_check([
  warning_threshold: 75.0,
  critical_threshold: 90.0,
  include_gc_stats: true
])

# Result structure:
%{
  status: :healthy,
  memory_usage_percent: 45.2,
  total_memory_mb: 512.0,
  used_memory_mb: 231.4,
  process_count: 1247,
  gc_stats: %{
    minor_gcs: 1234,
    major_gcs: 45,
    words_reclaimed: 9876543
  },
  binary_memory_mb: 12.3,
  ets_memory_mb: 8.7
}
```

**Monitoring Features**:
- Process memory usage and limits
- Garbage collection statistics and efficiency
- Binary and ETS memory tracking
- System memory information (when available)
- Threshold-based alerting with configurable levels

### 2. Disk Space Checker (`PrismaticHealth.Checkers.DiskSpace`)

Multi-path filesystem usage monitoring with comprehensive coverage:

```elixir
{:ok, status, data} = PrismaticHealth.Checkers.DiskSpace.health_check([
  paths: ["/", "/var", "/tmp"],
  warning_threshold: 85.0,
  critical_threshold: 95.0,
  min_free_gb: 2.0
])

# Result structure:
%{
  status: :healthy,
  paths: [
    %{
      path: "/",
      usage_percent: 67.3,
      free_space_gb: 45.2,
      total_space_gb: 137.8,
      filesystem_type: "ext4"
    }
  ],
  overall_status: :healthy,
  critical_paths: []
}
```

**Monitoring Features**:
- Multi-path monitoring with individual thresholds
- Inode monitoring (Linux/Unix systems)
- Temporary directory specific checks
- Filesystem type detection and optimization
- Predictive alerting based on usage trends

### 3. Database Checker (`PrismaticHealth.Checkers.Database`)

Database connectivity and performance assessment:

```elixir
{:ok, status, data} = PrismaticHealth.Checkers.Database.health_check([
  host: "localhost",
  database: "prismatic_prod",
  timeout: 5_000,
  pool_size_check: true
])

# Result structure:
%{
  status: :healthy,
  connection_status: :connected,
  query_response_time_ms: 12.3,
  active_connections: 8,
  max_connections: 20,
  pool_utilization_percent: 40.0,
  last_successful_query: ~U[2026-03-08 12:00:00Z]
}
```

**Monitoring Features**:
- Connection pool health and utilization
- Query execution time measurement
- Active vs. maximum connection tracking
- Database-specific metrics (PostgreSQL, MySQL support)
- Timeout and retry logic with exponential backoff

### 4. Redis Checker (`PrismaticHealth.Checkers.Redis`)

Redis instance monitoring with performance metrics:

```elixir
{:ok, status, data} = PrismaticHealth.Checkers.Redis.health_check([
  host: "redis.example.com",
  port: 6379,
  warning_response_time_ms: 100,
  password: System.get_env("REDIS_PASSWORD")
])

# Result structure:
%{
  status: :healthy,
  connection_status: :connected,
  response_time_ms: 8.4,
  memory_usage_mb: 156.7,
  key_count: 12847,
  connected_clients: 23,
  replication_lag_ms: 0
}
```

**Monitoring Features**:
- Connection health and response times
- Memory usage and key statistics
- Replication lag monitoring for Redis clusters
- Multi-instance support for Redis Sentinel/Cluster
- Authentication support with secure credential handling

### 5. External APIs Checker (`PrismaticHealth.Checkers.ExternalAPIs`)

Third-party API availability and performance monitoring:

```elixir
{:ok, status, data} = PrismaticHealth.Checkers.ExternalAPIs.health_check([
  endpoints: [
    %{
      name: "payment_api",
      url: "https://api.stripe.com/v1/charges",
      auth: %{type: :bearer, token: System.get_env("STRIPE_TOKEN")},
      expected_status: 200,
      timeout: 10_000
    },
    %{
      name: "geocoding_api",
      url: "https://api.mapbox.com/geocoding/v5/",
      auth: %{type: :api_key, key: System.get_env("MAPBOX_API_KEY")},
      ssl_cert_check: true
    }
  ]
])

# Result structure:
%{
  status: :healthy,
  endpoints: [
    %{
      name: "payment_api",
      status: :healthy,
      response_time_ms: 245.7,
      status_code: 200,
      ssl_cert_valid: true,
      ssl_cert_expires_days: 87
    }
  ],
  overall_availability_percent: 100.0,
  average_response_time_ms: 198.3
}
```

**Monitoring Features**:
- HTTP/HTTPS endpoint monitoring with full SSL support
- Authentication support (Bearer, Basic, API Key, Custom Headers)
- Response time and status code validation
- SSL certificate monitoring with expiration alerts
- Batch endpoint assessment with parallel execution

---

## Circuit Breaker System

### Circuit Breaker States

The circuit breaker operates in three states for automatic fault tolerance:

| State | Description | Behavior |
|-------|-------------|----------|
| **Closed** | Normal operation | All calls pass through, failures tracked |
| **Open** | Service failing | Calls immediately fail, service protected |
| **Half-open** | Testing recovery | Limited calls allowed to test service recovery |

### Circuit Breaker Usage

```elixir
# Use circuit breaker for external service calls
result = PrismaticHealth.CircuitBreaker.call(:payment_service, fn ->
  PaymentAPI.process_payment(payment_data)
end, [
  failure_threshold: 5,
  reset_timeout: 30_000,
  success_threshold: 3
])

case result do
  {:ok, payment_result} ->
    # Payment processed successfully
    payment_result
  {:error, :circuit_breaker_open} ->
    # Service temporarily unavailable
    {:error, :service_temporarily_unavailable}
  {:error, reason} ->
    # Other failure
    {:error, reason}
end

# Check circuit breaker state and statistics
state = PrismaticHealth.CircuitBreaker.get_state(:payment_service)
stats = PrismaticHealth.CircuitBreaker.get_stats(:payment_service)
```

### Circuit Breaker Configuration

```elixir
config :prismatic_health, :circuit_breaker, %{
  failure_threshold: 3,      # Open after 3 consecutive failures
  reset_timeout: 30_000,     # Try to close after 30 seconds
  success_threshold: 2,      # Close after 2 consecutive successes in half-open
  timeout: 10_000           # Individual call timeout
}
```

---

## Usage

### Basic Health Checking

```elixir
# Check overall system health
{:ok, status, data} = PrismaticHealth.health()

# Result structure:
%{
  status: :healthy,  # :healthy, :degraded, :unhealthy
  checks: %{
    memory: %{status: :healthy, details: %{...}},
    disk_space: %{status: :healthy, details: %{...}},
    database: %{status: :healthy, details: %{...}},
    redis: %{status: :degraded, details: %{...}},
    external_apis: %{status: :healthy, details: %{...}}
  },
  summary: %{
    total_checks: 5,
    passed: 4,
    failed: 0,
    degraded: 1
  },
  timestamp: ~U[2026-03-08 12:00:00Z],
  duration_ms: 487
}
```

### Subsystem-Specific Health Checks

```elixir
# Check specific subsystem health
{:ok, status, data} = PrismaticHealth.subsystem_health(:memory, [
  include_detailed: true,
  warning_threshold: 80.0
])

# Check multiple subsystems
{:ok, results} = PrismaticHealth.batch_health_check([
  {:memory, []},
  {:database, [timeout: 3000]},
  {:redis, [host: "localhost", port: 6379]}
])
```

### Advanced Configuration

```elixir
# Custom health check with comprehensive options
{:ok, status, data} = PrismaticHealth.health([
  timeout: 15_000,                    # Overall timeout
  parallel_checks: true,              # Run checks in parallel
  include_detailed: true,             # Include detailed metrics
  fail_fast: false,                   # Complete all checks even if some fail
  custom_checkers: [MyAppChecker],    # Include custom health checkers
  thresholds: %{
    memory: %{warning: 75.0, critical: 90.0},
    disk_space: %{warning: 80.0, critical: 95.0}
  }
])
```

### Custom Health Checker Registration

```elixir
# Register a custom health checker
:ok = PrismaticHealth.register_checker(:my_service, MyServiceChecker, [
  enabled: true,
  check_interval: 30_000,
  timeout: 5_000
])

# Unregister a checker
:ok = PrismaticHealth.unregister_checker(:my_service)

# List all registered checkers
checkers = PrismaticHealth.list_checkers()
```

---

## Reporting & Visualization

### Report Generation

```elixir
# Generate JSON report
{:ok, json_report} = PrismaticHealth.Reporter.generate(:json, health_result, [
  pretty: true,
  include_metadata: true
])

# Generate HTML dashboard
{:ok, html_report} = PrismaticHealth.Reporter.generate(:html, health_result, %{
  template: :dashboard,
  theme: :dark,
  refresh_interval: 30_000,
  include_charts: true
})

# Generate Prometheus metrics
{:ok, metrics} = PrismaticHealth.Reporter.generate(:metrics, health_result, %{
  format: :prometheus,
  labels: %{environment: "production", version: "1.0.0"},
  namespace: "prismatic_health"
})

# Generate plain text report
{:ok, text_report} = PrismaticHealth.Reporter.generate(:text, health_result, %{
  format: :table,
  color: true,
  include_summary: true
})
```

### Dashboard Features

The HTML dashboard provides:
- **Real-time Health Status** - Auto-refreshing health indicators
- **Historical Trends** - Chart.js visualizations of health metrics over time
- **Interactive Filtering** - Filter by subsystem, status, or time period
- **Threshold Configuration** - Adjust warning/critical thresholds in real-time
- **Export Functionality** - Export reports in multiple formats
- **Mobile Responsive** - Optimized for mobile and tablet viewing

---

## Custom Health Checkers

### Creating Custom Checkers

Implement the `PrismaticHealth.Checker` behaviour for application-specific health checks:

```elixir
defmodule MyApp.ServiceChecker do
  @behaviour PrismaticHealth.Checker

  @impl true
  def health_check(opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 5_000)

    try do
      case MyApp.Service.ping(timeout: timeout) do
        {:ok, response} ->
          PrismaticHealth.Checker.success_result(:healthy, %{
            service_version: response.version,
            uptime_seconds: response.uptime,
            active_sessions: response.sessions,
            last_heartbeat: response.heartbeat
          })

        {:error, :timeout} ->
          PrismaticHealth.Checker.error_result(:timeout, "Service ping timeout")

        {:error, reason} ->
          PrismaticHealth.Checker.error_result(reason, "Service unavailable")
      end
    rescue
      error ->
        PrismaticHealth.Checker.error_result(
          {:exception, Exception.message(error)},
          "Service checker exception"
        )
    end
  end

  @impl true
  def health_check_name, do: "My Application Service"

  @impl true
  def health_check_description do
    "Monitors the availability and performance of MyApp core service"
  end
end
```

### Advanced Custom Checker Features

```elixir
defmodule MyApp.AdvancedChecker do
  @behaviour PrismaticHealth.Checker

  @impl true
  def health_check(opts \\ []) do
    # Multiple validation steps
    with {:ok, connectivity} <- check_connectivity(opts),
         {:ok, performance} <- check_performance(opts),
         {:ok, resources} <- check_resource_usage(opts) do

      overall_score = calculate_health_score(connectivity, performance, resources)

      status = cond do
        overall_score >= 0.9 -> :healthy
        overall_score >= 0.7 -> :degraded
        true -> :unhealthy
      end

      PrismaticHealth.Checker.success_result(status, %{
        overall_score: overall_score,
        connectivity: connectivity,
        performance: performance,
        resources: resources,
        recommendations: generate_recommendations(overall_score)
      })
    else
      {:error, reason} ->
        PrismaticHealth.Checker.error_result(reason)
    end
  end

  # Custom validation functions...
end
```

---

## Configuration

### Application Configuration

```elixir
config :prismatic_health,
  # Core settings
  check_timeout: 10_000,               # Default timeout for health checks
  parallel_checks: true,               # Run checks in parallel
  fail_fast: false,                    # Complete all checks even if some fail
  check_interval: 30_000,              # Default interval for periodic checks

  # Circuit breaker settings
  circuit_breaker: %{
    failure_threshold: 3,              # Open after N consecutive failures
    reset_timeout: 30_000,             # Try to close after N milliseconds
    success_threshold: 2,              # Close after N consecutive successes
    timeout: 10_000                    # Individual call timeout
  },

  # Individual checker configurations
  checkers: %{
    memory: %{
      enabled: true,
      warning_threshold: 80.0,         # Warning at 80% memory usage
      critical_threshold: 95.0,        # Critical at 95% memory usage
      include_gc_stats: true,
      check_interval: 15_000
    },
    disk_space: %{
      enabled: true,
      paths: ["/", "/tmp", "/var"],     # Paths to monitor
      warning_threshold: 85.0,
      critical_threshold: 95.0,
      min_free_gb: 2.0,               # Minimum free space in GB
      check_inodes: true
    },
    database: %{
      enabled: true,
      timeout: 5_000,
      pool_size_check: true,
      query_timeout_threshold: 1000,   # Consider slow queries > 1s
      connection_pool_threshold: 80.0  # Alert when pool > 80% utilized
    },
    redis: %{
      enabled: true,
      host: "localhost",
      port: 6379,
      timeout: 3_000,
      warning_response_time_ms: 100,
      critical_response_time_ms: 500,
      memory_threshold_mb: 1024
    },
    external_apis: %{
      enabled: true,
      endpoints: [
        %{
          name: "payment_gateway",
          url: "https://api.stripe.com/v1/charges",
          method: :get,
          expected_status: [200, 401],    # 401 is expected without auth
          timeout: 10_000,
          ssl_cert_check: true,
          auth: %{type: :bearer, token: {:system, "STRIPE_SECRET_KEY"}}
        }
      ],
      warning_response_time_ms: 1000,
      critical_response_time_ms: 5000
    }
  },

  # Telemetry settings
  telemetry: %{
    level: :info,                      # :debug, :info, :warning, :error
    emit_metrics: true,
    emit_events: true,
    include_system_metrics: true
  },

  # Reporting settings
  reporting: %{
    default_format: :json,
    include_metadata: true,
    dashboard_refresh_interval: 30_000,
    prometheus_namespace: "prismatic_health"
  }
```

### Environment Variables

```bash
# Override configuration via environment variables
export PRISMATIC_HEALTH_CHECK_TIMEOUT=15000
export PRISMATIC_HEALTH_CIRCUIT_BREAKER_FAILURES=5
export PRISMATIC_HEALTH_TELEMETRY_LEVEL=debug
export PRISMATIC_HEALTH_MEMORY_WARNING_THRESHOLD=75.0
export PRISMATIC_HEALTH_DATABASE_TIMEOUT=8000
```

### Runtime Configuration Updates

```elixir
# Update configuration at runtime
:ok = PrismaticHealth.Config.update_checker_config(:memory, %{
  warning_threshold: 85.0,
  critical_threshold: 98.0
})

# Update circuit breaker settings
:ok = PrismaticHealth.Config.update_circuit_breaker_config(%{
  failure_threshold: 5,
  reset_timeout: 60_000
})

# Get current configuration
config = PrismaticHealth.Config.get_config()
```

---

## Telemetry Integration

### Comprehensive Telemetry Events

```elixir
# Health check lifecycle events
[:prismatic_health, :health, :check, :start]
[:prismatic_health, :health, :check, :success]
[:prismatic_health, :health, :check, :failure]
[:prismatic_health, :health, :check, :timeout]

# Individual checker events
[:prismatic_health, :checker, :memory, :completed]
[:prismatic_health, :checker, :database, :completed]
[:prismatic_health, :checker, :redis, :completed]

# Circuit breaker events
[:prismatic_health, :circuit_breaker, :state_change]
[:prismatic_health, :circuit_breaker, :call, :success]
[:prismatic_health, :circuit_breaker, :call, :failure]

# Configuration events
[:prismatic_health, :config, :updated]
[:prismatic_health, :config, :checker_registered]
[:prismatic_health, :config, :checker_unregistered]
```

### Event Metadata

```elixir
# Example event metadata for health check completion
%{
  checker_name: :memory,
  status: :healthy,
  duration_ms: 45.7,
  threshold_warning: 80.0,
  threshold_critical: 95.0,
  current_value: 67.3,
  timestamp: ~U[2026-03-08 12:00:00Z]
}
```

### Telemetry Handler Examples

```elixir
# Attach comprehensive telemetry handler
:telemetry.attach_many(
  "prismatic_health_monitoring",
  [
    [:prismatic_health, :health, :check, :success],
    [:prismatic_health, :health, :check, :failure],
    [:prismatic_health, :circuit_breaker, :state_change]
  ],
  &handle_health_events/4,
  %{logger: Logger}
)

defp handle_health_events(event, measurements, metadata, config) do
  case event do
    [:prismatic_health, :health, :check, :success] ->
      Logger.info("Health check completed successfully", %{
        status: metadata.status,
        duration: measurements.duration,
        checks_total: measurements.total,
        checks_passed: measurements.passed,
        checks_failed: measurements.failed
      })

    [:prismatic_health, :health, :check, :failure] ->
      Logger.warning("Health check failed", %{
        reason: metadata.reason,
        checker: metadata.checker,
        duration: measurements.duration
      })

    [:prismatic_health, :circuit_breaker, :state_change] ->
      Logger.info("Circuit breaker state changed", %{
        service: metadata.service,
        previous_state: metadata.previous_state,
        new_state: metadata.new_state,
        failure_count: metadata.failure_count
      })
  end
end
```

### Metrics Collection

| Metric | Type | Description |
|--------|------|-------------|
| `prismatic_health.check.duration` | Histogram | Health check completion time by checker |
| `prismatic_health.check.status` | Gauge | Current health status (0=unhealthy, 1=degraded, 2=healthy) |
| `prismatic_health.memory.usage_percent` | Gauge | BEAM memory usage percentage |
| `prismatic_health.disk_space.usage_percent` | Gauge | Disk space usage by path |
| `prismatic_health.database.response_time` | Histogram | Database query response times |
| `prismatic_health.redis.response_time` | Histogram | Redis command response times |
| `prismatic_health.circuit_breaker.state` | Gauge | Circuit breaker state (0=closed, 1=half-open, 2=open) |
| `prismatic_health.external_api.availability` | Gauge | External API availability percentage |

---

## Testing

### Test Structure

```
test/
├── prismatic_health_test.exs                           # Main facade tests
├── prismatic_health/
│   ├── checkers/
│   │   ├── memory_test.exs                             # Memory checker tests
│   │   ├── disk_space_test.exs                         # Disk space checker tests
│   │   ├── database_test.exs                           # Database checker tests
│   │   ├── redis_test.exs                              # Redis checker tests
│   │   └── external_apis_test.exs                      # External API checker tests
│   ├── circuit_breaker_test.exs                        # Circuit breaker tests
│   ├── config_test.exs                                 # Configuration tests
│   ├── telemetry_test.exs                              # Telemetry integration tests
│   └── reporter_test.exs                               # Report generation tests
├── integration/
│   ├── full_health_check_integration_test.exs          # End-to-end health check tests
│   ├── circuit_breaker_integration_test.exs            # Circuit breaker integration
│   └── custom_checker_integration_test.exs             # Custom checker integration
└── support/
    ├── test_helpers.ex                                 # Shared test utilities
    └── mock_checkers.ex                                # Mock health checkers for testing
```

### Running Tests

```bash
# Run all health system tests
mix test apps/prismatic_health/test/

# Run specific checker tests
mix test apps/prismatic_health/test/prismatic_health/checkers/

# Run integration tests
mix test apps/prismatic_health/test/integration/

# Run with coverage report
mix test --cover

# Run quality checks
mix quality
```

### Test Coverage

The test suite maintains **100% code coverage** with comprehensive scenarios:

**Unit Tests**:
- Individual health checker validation across all supported systems
- Circuit breaker state transitions and failure scenarios
- Configuration validation and runtime updates
- Telemetry event emission and metadata verification
- Report generation across all output formats

**Integration Tests**:
- Full health check workflows with multiple checkers
- Circuit breaker integration with real service calls
- Custom health checker registration and execution
- Telemetry handler integration and event processing
- Multi-format report generation and validation

**Performance Tests**:
- Health check completion within timeout constraints
- Circuit breaker performance under high load
- Memory usage validation for long-running health checks
- Concurrent health check execution and resource management

---

## Performance & Scalability

### Performance Metrics

| Metric | Target | Current |
|--------|--------|---------|
| **Complete Health Check** | < 5 seconds | ~2.5 seconds |
| **Individual Checker** | < 1 second | ~400ms avg |
| **Memory Checker** | < 100ms | ~45ms |
| **Database Checker** | < 2 seconds | ~800ms |
| **Circuit Breaker Overhead** | < 5ms | ~2ms |
| **Concurrent Health Checks** | 50+ | 75+ |

### Scalability Features

- **Parallel Checker Execution** - All health checkers run concurrently by default
- **Timeout Protection** - Individual and overall timeout enforcement
- **Resource Isolation** - Each checker runs in isolated process context
- **Adaptive Configuration** - Runtime configuration updates without restarts
- **Efficient Circuit Breakers** - Minimal overhead with ETS-based state tracking
- **Batch Operations** - Efficient batch health check execution

### Optimization Techniques

- **ETS Caching** - Configuration and state caching for fast access
- **Process Pooling** - Reusable process pools for health checker execution
- **Lazy Evaluation** - On-demand checker initialization and execution
- **Memory Management** - Automatic cleanup of temporary health check data
- **Connection Reuse** - Persistent connections for database and Redis checkers

---

## Monitoring & Alerting

### Platform Integration

#### Prismatic Supervisor Integration
```elixir
# Health status contributes to supervisor health scoring
health_score = PrismaticHealth.get_health_score()
PrismaticSupervisor.update_app_health(:prismatic_health, health_score)
```

#### Prismatic Telemetry Integration
```elixir
# Health metrics automatically exported to platform telemetry
config :prismatic_health, :telemetry_integration,
  export_to_platform: true,
  metric_prefix: "health",
  event_prefix: [:prismatic_platform, :health]
```

### Alert Channels

The system supports multiple alert channels for health check failures:

```elixir
# Configure alert channels
config :prismatic_health, :alerts,
  channels: [
    {:email, %{
      smtp_server: "smtp.example.com",
      recipients: ["ops-team@example.com"],
      threshold: :critical
    }},
    {:slack, %{
      webhook_url: System.get_env("SLACK_WEBHOOK"),
      channel: "#alerts",
      threshold: :warning
    }},
    {:pagerduty, %{
      service_key: System.get_env("PAGERDUTY_SERVICE_KEY"),
      threshold: :critical
    }}
  ]
```

### Deployment Gates

Prismatic Health provides deployment gate functionality to prevent deployments during health issues:

```elixir
# Check if system is healthy enough for deployment
case PrismaticHealth.deployment_gate_check() do
  {:ok, :healthy} ->
    # Proceed with deployment
    Deploy.execute()

  {:error, :unhealthy, reasons} ->
    # Block deployment due to health issues
    Logger.error("Deployment blocked due to health issues", reasons: reasons)
    {:error, :deployment_blocked}

  {:warning, :degraded, reasons} ->
    # Allow deployment with warnings
    Logger.warning("Deployment proceeding with health warnings", reasons: reasons)
    Deploy.execute()
end
```

---

## Links

| Category | Link | Description |
|----------|------|-------------|
| **Platform** | [Main CLAUDE.md](../../CLAUDE.md) | Platform overview and navigation |
| **Core Platform** | [Prismatic Core](../prismatic_core/CLAUDE.md) | Core platform utilities and functions |
| **Supervision** | [Prismatic Supervisor](../prismatic_supervisor/CLAUDE.md) | Application supervision and health scoring |
| **Monitoring** | [Prismatic System](../prismatic_system/CLAUDE.md) | System-level monitoring and metrics |
| **Telemetry** | [Prismatic Telemetry](../prismatic_telemetry/CLAUDE.md) | Platform telemetry and observability |
| **API Integration** | [Prismatic API](../prismatic_api/CLAUDE.md) | Auto-introspecting REST API |
| **Development** | [AIAD Standard](../../.aiad/README.md) | AI-Assisted Development framework |

---

## Troubleshooting

### Common Issues

#### Health Check Timeouts
```elixir
# Check individual checker timeouts
{:ok, timeouts} = PrismaticHealth.get_checker_timeouts()

# Increase timeout for specific checker
PrismaticHealth.Config.update_checker_config(:database, %{timeout: 10_000})

# Check overall health check timeout
config = PrismaticHealth.Config.get_config()
Logger.info("Current timeout: #{config.check_timeout}ms")
```

#### Circuit Breaker Issues
```elixir
# Check circuit breaker states
states = PrismaticHealth.CircuitBreaker.get_all_states()
Enum.each(states, fn {service, state} ->
  Logger.info("Circuit breaker for #{service}: #{state}")
end)

# Reset circuit breaker for specific service
:ok = PrismaticHealth.CircuitBreaker.reset(:external_api_service)

# Get circuit breaker statistics
stats = PrismaticHealth.CircuitBreaker.get_stats(:external_api_service)
```

#### Memory Checker False Positives
```elixir
# Force garbage collection before memory check
:erlang.garbage_collect()
{:ok, status, data} = PrismaticHealth.Checkers.Memory.health_check([
  force_gc: true,
  detailed_analysis: true
])

# Adjust memory thresholds for environment
PrismaticHealth.Config.update_checker_config(:memory, %{
  warning_threshold: 85.0,  # Increase from 80%
  critical_threshold: 97.0  # Increase from 95%
})
```

#### Database Connectivity Issues
```elixir
# Test database connectivity manually
{:ok, status, data} = PrismaticHealth.Checkers.Database.health_check([
  host: "localhost",
  database: "prismatic_prod",
  timeout: 10_000,
  debug: true
])

# Check database pool status
pool_status = Ecto.Adapters.SQL.query(Repo, "SELECT count(*) FROM pg_stat_activity", [])
Logger.info("Database pool status: #{inspect(pool_status)}")
```

---

**Built with precision. Monitoring with excellence. Ready for production.**

**ARCHER SUPREME Mission: Prismatic Health v1.0 - Universal Health Excellence**
*Version 1.0.0 | 100% Fault Tolerant | Circuit Breaker Protected | 2026-03-08*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)