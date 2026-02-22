# Sandbox Isolation Pattern Guide

**Version**: 1.0.0
**Last Updated**: 2026-01-30
**Status**: Production Ready
**Coverage**: prismatic_dark, prismatic_perimeter
**Authority**: Strategic Command

---

## Table of Contents

1. [Overview](#1-overview)
2. [Architecture](#2-architecture)
3. [Implementation in PrismaticDark](#3-implementation-in-prismatic_dark)
4. [Implementation in PrismaticPerimeter](#4-implementation-in-prismatic_perimeter)
5. [Integration Patterns](#5-integration-patterns)
6. [Configuration](#6-configuration)
7. [Telemetry and Monitoring](#7-telemetry-and-monitoring)
8. [Audit and Compliance](#8-audit-and-compliance)
9. [Emergency Procedures](#9-emergency-procedures)
10. [Best Practices](#10-best-practices)

---

## 1. Overview

### 1.1 What is the Sandbox Isolation Pattern?

The Sandbox Isolation Pattern provides **multi-layer defense-in-depth** for operations that require controlled execution environments. It ensures that sensitive operations (educational simulations, external scanning, OSINT collection) cannot escape their boundaries or access unauthorized resources.

### 1.2 Core Principles

| Principle | Description |
|-----------|-------------|
| **Whitelist-Only** | All access is denied by default; only explicitly allowed operations permitted |
| **Multi-Layer Defense** | Network, filesystem, process, and resource isolation work together |
| **Fail-Closed** | Any ambiguity or failure results in denied access |
| **Full Auditability** | Every operation, violation, and state change is logged |
| **Emergency Response** | Instant lockdown capability for security incidents |

### 1.3 Use Cases in Prismatic Platform

| Application | Use Case | Isolation Focus |
|-------------|----------|-----------------|
| **prismatic_dark** | Educational surveillance simulation | Network, filesystem, process, resource |
| **prismatic_perimeter** | External Attack Surface Management | Network (OSINT APIs), resource limits |

### 1.4 Key Benefits

- **Security**: Prevents unauthorized access to external systems
- **Compliance**: Meets NIS2 and ZKB 264/2025 Sb. audit requirements
- **Safety**: Protects against accidental or malicious misuse
- **Observability**: Full visibility into all sandbox operations
- **Recoverability**: Quick recovery from security incidents

---

## 2. Architecture

### 2.1 Isolation Layers

The sandbox pattern implements **5 isolation layers**, each providing defense against specific attack vectors:

```
+------------------------------------------------------------------+
|                      SANDBOX BOUNDARY                             |
|  +--------------------------------------------------------------+ |
|  |  Layer 5: RESOURCE ISOLATION                                 | |
|  |  - Memory limits (512MB default)                             | |
|  |  - CPU usage limits (80% default)                            | |
|  |  - Operation count limits (1000 default)                     | |
|  |  - Execution time limits (5 min default)                     | |
|  +--------------------------------------------------------------+ |
|  +--------------------------------------------------------------+ |
|  |  Layer 4: PROCESS ISOLATION                                  | |
|  |  - Subprocess creation limits                                | |
|  |  - System call restrictions                                  | |
|  |  - Shell access prevention                                   | |
|  |  - Privilege escalation blocking                             | |
|  +--------------------------------------------------------------+ |
|  +--------------------------------------------------------------+ |
|  |  Layer 3: FILESYSTEM ISOLATION                               | |
|  |  - Read-only system file access                              | |
|  |  - Temp directory restrictions                               | |
|  |  - Home directory protection                                 | |
|  |  - Root access denial                                        | |
|  +--------------------------------------------------------------+ |
|  +--------------------------------------------------------------+ |
|  |  Layer 2: NETWORK ISOLATION                                  | |
|  |  - External DNS blocking                                     | |
|  |  - HTTP/HTTPS connection filtering                           | |
|  |  - Socket creation monitoring                                | |
|  |  - Whitelist-based access control                            | |
|  +--------------------------------------------------------------+ |
|  +--------------------------------------------------------------+ |
|  |  Layer 1: ETHICS/POLICY VALIDATION                           | |
|  |  - Constraint validation before execution                    | |
|  |  - Educational context verification                          | |
|  |  - Audit logging of all activities                           | |
|  +--------------------------------------------------------------+ |
+------------------------------------------------------------------+
```

### 2.2 Component Architecture

```
Sandbox System
    |
    +-- Supervisor (one_for_one)
    |       |
    |       +-- NetworkIsolation (GenServer)
    |       |       - Whitelist management
    |       |       - Connection filtering
    |       |       - Rate limiting
    |       |
    |       +-- FilesystemIsolation (GenServer)  [prismatic_dark only]
    |       |       - Path validation
    |       |       - Access control
    |       |
    |       +-- ProcessIsolation (GenServer)  [prismatic_dark only]
    |       |       - Process monitoring
    |       |       - Spawn limits
    |       |
    |       +-- ResourceMonitor (GenServer)
    |               - Memory tracking
    |               - Operation counting
    |               - Limit enforcement
    |
    +-- AuditLogger (GenServer)  [prismatic_perimeter only]
    |       - Compliance logging
    |       - Export capabilities
    |
    +-- Integration Module
            - Unified execution wrapper
            - Status aggregation
            - Diagnostic tools
```

### 2.3 Supervision Strategy

Both implementations use `:one_for_one` supervision strategy:

```elixir
# From PrismaticDark.Sandbox.Supervisor
def init(_init_arg) do
  children = [
    {PrismaticDark.Sandbox.NetworkIsolation, []},
    {PrismaticDark.Sandbox.FilesystemIsolation, []},
    {PrismaticDark.Sandbox.ProcessIsolation, []},
    {PrismaticDark.Sandbox.ResourceMonitor, []}
  ]

  Supervisor.init(children, strategy: :one_for_one)
end
```

**Rationale**: Each isolation layer is independent. A crash in one layer should not affect others, and individual layer restart is sufficient for recovery.

---

## 3. Implementation in PrismaticDark

### 3.1 Purpose

PrismaticDark provides **educational simulation** of surveillance techniques. The sandbox ensures:

- No real network connections to external systems
- No access to real user data or files
- No privilege escalation possible
- All activities logged for educational review

### 3.2 Module Structure

```
apps/prismatic_dark/lib/prismatic_dark/sandbox/
    +-- sandbox.ex              # Main API (759 lines)
    +-- network_isolation.ex    # Network layer (508 lines)
    +-- filesystem_isolation.ex # Filesystem layer (54 lines)
    +-- process_isolation.ex    # Process layer (54 lines)
    +-- resource_monitor.ex     # Resource layer (54 lines)
    +-- supervisor.ex           # OTP Supervisor (33 lines)
    +-- integration.ex          # Integration helpers (387 lines)
```

### 3.3 Isolation Levels

```elixir
@isolation_levels [:strict, :moderate, :educational]
@default_isolation_level :strict
```

| Level | Network | Filesystem | Process | Resources | Use Case |
|-------|---------|------------|---------|-----------|----------|
| `:strict` | Localhost only | Read-only | Limited | Enforced | Production default |
| `:moderate` | +Educational domains | +Temp access | Normal | Enforced | Testing |
| `:educational` | +Demo resources | Normal | Normal | Monitored | Learning |

### 3.4 Core API

#### Initialization

```elixir
# Initialize with default strict isolation
{:ok, status} = PrismaticDark.Sandbox.initialize()

# Initialize with custom settings
{:ok, status} = PrismaticDark.Sandbox.initialize(
  isolation_level: :educational,
  resource_limits: %{max_memory_mb: 512, max_cpu_percent: 50}
)
```

#### Verification

```elixir
# Verify all isolation layers
case PrismaticDark.Sandbox.verify_isolation() do
  :ok ->
    Logger.info("Sandbox isolation verified")
  {:error, violations} ->
    Logger.error("Violations detected: #{inspect(violations)}")
end
```

#### Status Check

```elixir
# Get comprehensive status
status = PrismaticDark.Sandbox.get_isolation_status()
# => %{
#   status: :active,
#   active: true,
#   network: %{...},
#   filesystem: %{...},
#   process: %{...},
#   resources: %{...},
#   violations: %{...},
#   ethical_compliance: true,
#   educational_mode: true,
#   emergency_mode: false
# }
```

#### Boundary Testing

```elixir
# Test all isolation boundaries
case PrismaticDark.Sandbox.test_isolation_boundaries() do
  {:ok, test_results} ->
    Logger.info("All boundary tests passed")
  {:error, reason} ->
    Logger.error("Boundary tests failed: #{reason}")
end
```

### 3.5 Network Isolation Details

The network isolation GenServer maintains a whitelist-based approach:

```elixir
@allowed_hosts ["localhost", "127.0.0.1", "::1"]

# Check if host is allowed
true = PrismaticDark.Sandbox.NetworkIsolation.is_host_allowed?("localhost")
false = PrismaticDark.Sandbox.NetworkIsolation.is_host_allowed?("google.com")

# Add to whitelist (requires educational justification)
:ok = PrismaticDark.Sandbox.NetworkIsolation.add_to_whitelist(
  "example.edu",
  "Educational domain for training"
)
```

**Educational Domain Patterns** (auto-allowed):

```elixir
educational_patterns = [
  ".edu",
  ".ac.",
  "example.com",
  "test.com",
  "localhost",
  "synthetic."
]
```

### 3.6 Integration Helper

The `Integration` module provides a unified execution context:

```elixir
alias PrismaticDark.Sandbox.Integration

# Execute with full isolation (ethics + sandbox)
{:ok, result} = Integration.with_full_isolation(fn ->
  PrismaticDark.Synthetic.generate_persons(10)
end)

# With custom timeout
{:ok, result} = Integration.with_full_isolation(
  fn -> long_running_simulation() end,
  timeout: 60_000,
  isolation_level: :educational
)

# Check system readiness
if Integration.ready?() do
  # Safe to proceed
end

# Get detailed status
status = Integration.status()
# => %{
#   ethics: %{constraints: ..., audit: ...},
#   sandbox: %{status: :active, ...},
#   ready: true,
#   timestamp: ~U[2026-01-30 12:00:00Z]
# }

# Diagnose issues
case Integration.diagnose() do
  {:ok, :healthy} -> :continue
  {:error, diagnostics} -> Logger.error(inspect(diagnostics))
end
```

---

## 4. Implementation in PrismaticPerimeter

### 4.1 Purpose

PrismaticPerimeter provides **External Attack Surface Management (EASM)**. The sandbox ensures:

- Only whitelisted OSINT APIs are accessed
- Internal/private networks are never scanned
- Resource limits prevent runaway operations
- Full audit trail for compliance

### 4.2 Module Structure

```
apps/prismatic_perimeter/lib/prismatic_perimeter/sandbox/
    +-- sandbox.ex             # Main API (287 lines)
    +-- network_isolation.ex   # Network layer (348 lines)
    +-- resource_monitor.ex    # Resource layer (374 lines)
    +-- audit_logger.ex        # Audit logging (554 lines)
    +-- supervisor.ex          # OTP Supervisor (30 lines)
```

### 4.3 Isolation Levels

```elixir
@isolation_levels [:strict, :standard, :permissive]
@default_isolation_level :standard
```

| Level | OSINT APIs | CT Logs | DNS Resolvers | Internal Networks |
|-------|------------|---------|---------------|-------------------|
| `:strict` | None | None | None | Blocked |
| `:standard` | Whitelisted | Whitelisted | Whitelisted | Blocked |
| `:permissive` | All | All | All | Blocked |

**Note**: Internal networks are **always blocked** regardless of isolation level.

### 4.4 Internal Network Blocking

The sandbox blocks all private/internal network ranges:

```elixir
@internal_patterns [
  ~r/^localhost$/i,
  ~r/^127\./,                           # 127.0.0.0/8
  ~r/^10\./,                            # 10.0.0.0/8
  ~r/^172\.(1[6-9]|2[0-9]|3[0-1])\./,   # 172.16.0.0/12
  ~r/^192\.168\./,                      # 192.168.0.0/16
  ~r/^169\.254\./,                      # Link-local
  ~r/^fc[0-9a-f]{2}:/i,                 # IPv6 ULA
  ~r/^fd[0-9a-f]{2}:/i,                 # IPv6 ULA
  ~r/^fe80:/i,                          # IPv6 Link-local
  ~r/\.local$/i,                        # .local domains
  ~r/\.internal$/i,                     # .internal domains
  ~r/\.lan$/i                           # .lan domains
]
```

### 4.5 Core API

#### Initialization

```elixir
# Initialize sandbox
:ok = PrismaticPerimeter.Sandbox.initialize()

# Initialize with strict mode
:ok = PrismaticPerimeter.Sandbox.initialize(isolation_level: :strict)
```

#### Discovery Verification

```elixir
# Check if discovery is allowed for a domain
case PrismaticPerimeter.Sandbox.verify_discovery_allowed("example.com", :standard) do
  :ok ->
    # Proceed with discovery
  {:error, :internal_network_blocked} ->
    Logger.warning("Cannot scan internal network")
  {:error, :invalid_depth} ->
    Logger.warning("Invalid discovery depth")
end

# These will be blocked:
{:error, :internal_network_blocked} =
  PrismaticPerimeter.Sandbox.verify_discovery_allowed("192.168.1.1", :standard)

{:error, :internal_network_blocked} =
  PrismaticPerimeter.Sandbox.verify_discovery_allowed("server.internal", :standard)
```

#### Isolated Execution

```elixir
# Execute discovery within sandbox
{:ok, result} = PrismaticPerimeter.Sandbox.with_isolated_discovery(fn ->
  discover_assets("example.com")
end, timeout: 30_000)

# Handle timeout
case PrismaticPerimeter.Sandbox.with_isolated_discovery(fn ->
  long_discovery()
end, timeout: 5_000) do
  {:ok, result} -> process_result(result)
  {:error, :timeout} -> Logger.warning("Discovery timed out")
  {:error, {:exception, e}} -> Logger.error("Discovery failed: #{inspect(e)}")
end
```

#### Status Reporting

```elixir
status = PrismaticPerimeter.Sandbox.report_isolation_status()
# => %PrismaticPerimeter.Sandbox.IsolationStatus{
#   isolation_level: :standard,
#   network_isolated: true,
#   resource_monitored: true,
#   violations_detected: 0,
#   last_check: ~U[2026-01-30 12:00:00Z],
#   active: true
# }
```

### 4.6 Network Isolation Whitelists

The Perimeter sandbox maintains three categories of whitelists:

#### Certificate Transparency Logs

```elixir
@ct_log_whitelist [
  "crt.sh",
  "ct.googleapis.com",
  "ct.cloudflare.com",
  "yeti2025.ct.digicert.com",
  "mammoth.ct.digicert.com",
  "oak.ct.letsencrypt.org",
  "ct.entrust.net",
  "ctlog.api.venafi.com",
  "ct2.digicert-ct.com"
]
```

#### OSINT API Providers

```elixir
@osint_api_whitelist [
  "api.shodan.io",
  "internetdb.shodan.io",
  "viewdns.info",
  "api.securitytrails.com",
  "search.censys.io",
  "ipinfo.io",
  "api.greynoise.io",
  "api.abuseipdb.com",
  "otx.alienvault.com",
  "api.virustotal.com",
  "urlhaus-api.abuse.ch",
  "threatfox-api.abuse.ch",
  "api.binaryedge.io",
  "onyphe.io",
  "fullhunt.io"
]
```

#### DNS Resolvers

```elixir
@dns_whitelist [
  "1.1.1.1",      # Cloudflare
  "1.0.0.1",      # Cloudflare
  "8.8.8.8",      # Google
  "8.8.4.4",      # Google
  "9.9.9.9",      # Quad9
  "149.112.112.112",  # Quad9
  "208.67.222.222",   # OpenDNS
  "208.67.220.220"    # OpenDNS
]
```

#### Managing Whitelists

```elixir
alias PrismaticPerimeter.Sandbox.NetworkIsolation

# Check if host is allowed
true = NetworkIsolation.is_host_allowed?("api.shodan.io")
false = NetworkIsolation.is_host_allowed?("malicious.com")

# Check specific categories
true = NetworkIsolation.is_ct_log_allowed?("crt.sh")
true = NetworkIsolation.is_osint_api_allowed?("api.virustotal.com")

# Add custom host
:ok = NetworkIsolation.add_to_whitelist(:osint_api, "custom-api.example.com")
:ok = NetworkIsolation.add_to_whitelist(:custom, "internal-tool.company.com")

# Rate limiting
:ok = NetworkIsolation.record_request("api.shodan.io")
{:error, :rate_limited} = NetworkIsolation.record_request("api.shodan.io")  # After limit exceeded
```

### 4.7 Resource Monitoring

```elixir
alias PrismaticPerimeter.Sandbox.ResourceMonitor

# Check if new operation is allowed
case ResourceMonitor.check_limits() do
  :ok -> start_operation()
  {:error, :max_operations_exceeded} -> queue_operation()
  {:error, :lockdown} -> reject_operation()
end

# Track operation lifecycle
operation_id = "op-#{System.unique_integer()}"
:ok = ResourceMonitor.track_operation(operation_id, :started)
# ... do work ...
:ok = ResourceMonitor.track_operation(operation_id, :completed)

# On error
:ok = ResourceMonitor.track_operation(operation_id, :error)

# Get metrics
metrics = ResourceMonitor.get_metrics()
# => %{
#   memory_used_mb: 256,
#   memory_limit_mb: 512,
#   memory_usage_percent: 50.0,
#   active_operations: 5,
#   completed_operations: 150,
#   error_operations: 2,
#   timeout_operations: 1,
#   limit_breaches: 0,
#   lockdown: false,
#   uptime_seconds: 3600
# }

# Update limits dynamically
:ok = ResourceMonitor.set_limits(
  memory_limit_mb: 1024,
  max_operations: 2000
)
```

### 4.8 Audit Logger

```elixir
alias PrismaticPerimeter.Sandbox.AuditLogger

# Log network access
AuditLogger.log_network_access("api.shodan.io", true, %{category: :osint_api})
AuditLogger.log_network_access("blocked.com", false, %{reason: :not_whitelisted})

# Log resource check
AuditLogger.log_resource_check(:memory, :ok)
AuditLogger.log_resource_check(:operations, {:error, :max_operations_exceeded})

# Log isolation event
AuditLogger.log_isolation_event(:mode_change, %{from: :standard, to: :strict})
AuditLogger.log_isolation_event(:whitelist_update, %{category: :osint_api, host: "new-api.com"})

# Log lockdown
AuditLogger.log_lockdown(:memory_exceeded)

# Query audit trail
{:ok, entries} = AuditLogger.get_audit_trail(
  since: ~U[2026-01-01 00:00:00Z],
  type: :network_access,
  result: :denied,
  limit: 100
)

# Export for compliance
{:ok, json} = AuditLogger.export_audit_trail(:json, since: ~U[2026-01-01 00:00:00Z])
{:ok, csv} = AuditLogger.export_audit_trail(:csv, type: :lockdown)

# Get statistics
stats = AuditLogger.get_stats()
# => %{
#   entry_count: 1500,
#   max_entries: 10000,
#   retention_hours: 168,
#   uptime_seconds: 86400,
#   counters: %{
#     network_access_allowed: 1200,
#     network_access_denied: 50,
#     resource_checks_ok: 200,
#     resource_checks_error: 5,
#     isolation_events: 10,
#     lockdowns: 0
#   }
# }
```

---

## 5. Integration Patterns

### 5.1 Pattern: Pre-Operation Validation

Always validate before executing sensitive operations:

```elixir
defmodule MyModule do
  alias PrismaticPerimeter.Sandbox

  def discover_target(domain) do
    with :ok <- Sandbox.verify_discovery_allowed(domain, :standard),
         {:ok, result} <- Sandbox.with_isolated_discovery(fn ->
           do_discovery(domain)
         end, timeout: 60_000) do
      {:ok, result}
    else
      {:error, :internal_network_blocked} ->
        {:error, :forbidden_target}
      {:error, :timeout} ->
        {:error, :discovery_timeout}
      {:error, reason} ->
        {:error, reason}
    end
  end
end
```

### 5.2 Pattern: Sandbox-Aware GenServer

```elixir
defmodule MyWorker do
  use GenServer
  alias PrismaticPerimeter.Sandbox.{ResourceMonitor, NetworkIsolation}

  def handle_call({:process, target}, _from, state) do
    operation_id = generate_id()

    with :ok <- ResourceMonitor.check_limits(),
         :ok <- ResourceMonitor.track_operation(operation_id, :started),
         true <- NetworkIsolation.is_host_allowed?(target) do
      result = do_work(target)
      ResourceMonitor.track_operation(operation_id, :completed)
      {:reply, {:ok, result}, state}
    else
      {:error, reason} ->
        {:reply, {:error, reason}, state}
      false ->
        {:reply, {:error, :host_not_allowed}, state}
    end
  end
end
```

### 5.3 Pattern: Batch Operations with Isolation

```elixir
defmodule BatchProcessor do
  alias PrismaticDark.Sandbox.Integration

  def process_batch(items) do
    operations = Enum.map(items, fn item ->
      fn -> process_item(item) end
    end)

    case Integration.with_sequential_isolation(operations, timeout: 5_000) do
      {:ok, results} ->
        {:ok, results}
      {:error, {:execution_failed, reason}} ->
        # Partial failure - some items may have succeeded
        {:partial_error, reason}
    end
  end
end
```

### 5.4 Pattern: Health Check Integration

```elixir
defmodule HealthController do
  def health_check(conn, _params) do
    dark_status = PrismaticDark.Sandbox.Integration.ready?()
    perimeter_status = PrismaticPerimeter.Sandbox.report_isolation_status()

    health = %{
      prismatic_dark: %{
        sandbox_ready: dark_status,
        isolation_active: dark_status
      },
      prismatic_perimeter: %{
        sandbox_ready: perimeter_status.active,
        violations: perimeter_status.violations_detected,
        isolation_level: perimeter_status.isolation_level
      }
    }

    status_code = if dark_status and perimeter_status.active, do: 200, else: 503
    json(conn, status_code, health)
  end
end
```

---

## 6. Configuration

### 6.1 PrismaticDark Configuration

```elixir
# config/config.exs
config :prismatic_dark, :sandbox,
  # Default isolation level
  isolation_level: :strict,

  # Resource limits
  resource_limits: %{
    max_memory_mb: 512,
    max_cpu_percent: 80,
    max_execution_time_seconds: 3600
  },

  # Network whitelist additions
  network_whitelist: [
    "educational-demo.example.com"
  ],

  # Enable/disable monitoring
  monitoring_active: true,

  # Monitoring interval
  monitor_interval_ms: 30_000
```

### 6.2 PrismaticPerimeter Configuration

```elixir
# config/config.exs
config :prismatic_perimeter, :sandbox,
  # Default isolation level
  isolation_level: :standard,

  # Resource limits
  memory_limit_mb: 512,
  cpu_limit_percent: 80,
  max_operations: 1000,
  max_execution_time_ms: 300_000,

  # Rate limiting
  rate_limit: 100,           # Requests per host
  rate_window_ms: 60_000,    # Per minute

  # Audit logger
  audit_max_entries: 10_000,
  audit_retention_hours: 168  # 7 days
```

### 6.3 Environment-Specific Configuration

```elixir
# config/dev.exs
config :prismatic_dark, :sandbox,
  isolation_level: :educational

config :prismatic_perimeter, :sandbox,
  isolation_level: :permissive,
  max_operations: 10_000

# config/test.exs
config :prismatic_dark, :sandbox,
  isolation_level: :strict,
  monitoring_active: false

config :prismatic_perimeter, :sandbox,
  isolation_level: :strict,
  max_operations: 100

# config/prod.exs
config :prismatic_dark, :sandbox,
  isolation_level: :strict

config :prismatic_perimeter, :sandbox,
  isolation_level: :standard,
  audit_retention_hours: 720  # 30 days for compliance
```

---

## 7. Telemetry and Monitoring

### 7.1 PrismaticDark Telemetry Events

```elixir
# Available events
events = PrismaticDark.Sandbox.get_telemetry_events()
# => [
#   [:prismatic_dark, :sandbox, :isolation_check],
#   [:prismatic_dark, :sandbox, :violation],
#   [:prismatic_dark, :sandbox, :initialized],
#   [:prismatic_dark, :sandbox, :lockdown],
#   [:prismatic_dark, :sandbox, :boundary_test]
# ]
```

| Event | Measurements | Metadata |
|-------|--------------|----------|
| `:isolation_check` | `%{duration: native_time}` | `%{layer: atom, result: atom}` |
| `:violation` | `%{count: 1}` | `%{type: atom, details: map}` |
| `:initialized` | `%{duration: native_time}` | `%{isolation_level: atom}` |
| `:lockdown` | `%{count: 1}` | `%{reason: atom}` |
| `:boundary_test` | `%{duration: native_time, passed_count: int, failed_count: int}` | `%{all_passed: boolean}` |

### 7.2 PrismaticPerimeter Telemetry Events

```elixir
# Network events
[:prismatic_perimeter, :sandbox, :network, :host_check]
[:prismatic_perimeter, :sandbox, :network, :rate_limit]
[:prismatic_perimeter, :sandbox, :network, :lockdown]

# Resource events
[:prismatic_perimeter, :sandbox, :resource, :limit_check]
[:prismatic_perimeter, :sandbox, :resource, :operation]
[:prismatic_perimeter, :sandbox, :resource, :metrics]

# Audit events
[:prismatic_perimeter, :sandbox, :audit, :network_access]
[:prismatic_perimeter, :sandbox, :audit, :resource_check]
[:prismatic_perimeter, :sandbox, :audit, :isolation_event]
[:prismatic_perimeter, :sandbox, :audit, :lockdown]
```

### 7.3 Setting Up Telemetry Handlers

```elixir
defmodule SandboxTelemetryHandler do
  require Logger

  def setup do
    :telemetry.attach_many(
      "sandbox-handler",
      [
        [:prismatic_dark, :sandbox, :violation],
        [:prismatic_dark, :sandbox, :lockdown],
        [:prismatic_perimeter, :sandbox, :network, :lockdown],
        [:prismatic_perimeter, :sandbox, :audit, :lockdown]
      ],
      &handle_event/4,
      nil
    )
  end

  def handle_event([:prismatic_dark, :sandbox, :violation], measurements, metadata, _config) do
    Logger.error("""
    [SANDBOX VIOLATION]
    Type: #{metadata.type}
    Details: #{inspect(metadata.details)}
    """)

    # Alert security team
    SecurityAlerts.notify(:sandbox_violation, metadata)
  end

  def handle_event([_, :sandbox, _, :lockdown], _measurements, metadata, _config) do
    Logger.error("[SANDBOX LOCKDOWN] Reason: #{metadata.reason}")
    SecurityAlerts.notify(:lockdown, metadata)
  end
end
```

### 7.4 Prometheus Metrics Integration

```elixir
defmodule SandboxMetrics do
  use PromEx.Plugin

  @impl true
  def polling_metrics(opts) do
    poll_rate = Keyword.get(opts, :poll_rate, 5_000)

    Polling.build(
      :sandbox_metrics,
      poll_rate,
      {__MODULE__, :poll_sandbox_metrics, []},
      []
    )
  end

  def poll_sandbox_metrics do
    # PrismaticDark
    dark_status = PrismaticDark.Sandbox.get_isolation_status()

    # PrismaticPerimeter
    perimeter_status = PrismaticPerimeter.Sandbox.report_isolation_status()
    resource_metrics = PrismaticPerimeter.Sandbox.ResourceMonitor.get_metrics()

    [
      # Dark metrics
      last_value(
        [:sandbox, :dark, :active],
        if(dark_status.active, do: 1, else: 0)
      ),
      last_value(
        [:sandbox, :dark, :violations],
        dark_status.violations[:total_violations] || 0
      ),

      # Perimeter metrics
      last_value(
        [:sandbox, :perimeter, :active],
        if(perimeter_status.active, do: 1, else: 0)
      ),
      last_value(
        [:sandbox, :perimeter, :active_operations],
        resource_metrics.active_operations
      ),
      last_value(
        [:sandbox, :perimeter, :memory_usage_percent],
        resource_metrics.memory_usage_percent
      )
    ]
  end
end
```

---

## 8. Audit and Compliance

### 8.1 NIS2 Directive Compliance

The sandbox pattern helps meet NIS2 (EU 2022/2555) requirements:

| NIS2 Requirement | Sandbox Implementation |
|------------------|------------------------|
| **Risk Management (Article 21)** | Multi-layer isolation, resource limits, access control |
| **Incident Handling (Article 21)** | Emergency lockdown, violation detection, audit trails |
| **Business Continuity (Article 21)** | Supervision tree, fault isolation, automatic recovery |
| **Security Monitoring (Article 21)** | Telemetry events, audit logging, status reporting |

### 8.2 ZKB 264/2025 Sb. Compliance (Czech)

| ZKB Requirement | Sandbox Implementation |
|-----------------|------------------------|
| **Access Control (Section 8)** | Whitelist-based permissions |
| **Network Security (Section 9)** | Network isolation layer |
| **Audit Logging (Section 11)** | AuditLogger with export |
| **Incident Response (Section 12)** | Emergency lockdown |

### 8.3 Generating Compliance Reports

```elixir
# PrismaticDark compliance report
report = PrismaticDark.Sandbox.generate_compliance_report()
# => %{
#   isolation_effective: true,
#   educational_compliance: true,
#   generated_at: ~U[2026-01-30 12:00:00Z],
#   compliance_areas: %{
#     network: %{compliant: true},
#     process: %{compliant: true},
#     filesystem: %{compliant: true}
#   }
# }

# PrismaticPerimeter audit export
{:ok, json} = PrismaticPerimeter.Sandbox.AuditLogger.export_audit_trail(:json,
  since: ~U[2026-01-01 00:00:00Z],
  type: :lockdown
)

# Save for compliance records
File.write!("audit_export_#{Date.utc_today()}.json", json)
```

### 8.4 Audit Entry Structure

```elixir
%{
  id: "a1b2c3d4e5f6g7h8",
  timestamp: ~U[2026-01-30 12:00:00Z],
  type: :network_access,
  action: :check,
  result: :denied,
  metadata: %{
    host: "malicious.com",
    reason: :not_whitelisted
  },
  correlation_id: "req-abc123"
}
```

---

## 9. Emergency Procedures

### 9.1 Triggering Lockdown

**Automatic Triggers**:
- Critical sandbox violation detected
- Resource limits severely exceeded
- Security breach detected

**Manual Triggers**:

```elixir
# PrismaticDark lockdown
:ok = PrismaticDark.Sandbox.emergency_lockdown()

# PrismaticPerimeter lockdown
:ok = PrismaticPerimeter.Sandbox.emergency_lockdown()
```

### 9.2 Lockdown Effects

When lockdown is triggered:

| Layer | Effect |
|-------|--------|
| **Network** | All connections blocked, whitelist reset to minimum |
| **Filesystem** | Maximum restrictions applied |
| **Process** | All new operations rejected |
| **Resource** | Strict limits enforced |

### 9.3 Recovery Procedures

```elixir
# 1. Assess the situation
dark_status = PrismaticDark.Sandbox.get_isolation_status()
perimeter_status = PrismaticPerimeter.Sandbox.report_isolation_status()

# 2. Review audit logs
{:ok, lockdown_events} = PrismaticPerimeter.Sandbox.AuditLogger.get_audit_trail(
  type: :lockdown,
  limit: 10
)

# 3. Diagnose root cause
case PrismaticDark.Sandbox.Integration.diagnose() do
  {:ok, :healthy} ->
    Logger.info("System is healthy")
  {:error, diagnostics} ->
    Logger.error("Issues found: #{inspect(diagnostics)}")
end

# 4. Reset isolation (after root cause addressed)
:ok = PrismaticDark.Sandbox.reset_isolation()

# 5. Reinitialize with appropriate level
:ok = PrismaticPerimeter.Sandbox.set_isolation_level(:standard)

# 6. Verify recovery
:ok = PrismaticDark.Sandbox.verify_isolation()
```

### 9.4 Emergency Protocols Documentation

```elixir
protocols = PrismaticDark.Sandbox.get_emergency_protocols()
# => %{
#   procedures: [
#     %{
#       name: "Immediate Lockdown",
#       description: "Activates maximum isolation and blocks all non-essential operations"
#     },
#     %{
#       name: "Audit Logging",
#       description: "Ensures complete audit trail during emergency"
#     },
#     %{
#       name: "State Preservation",
#       description: "Saves current system state for later analysis"
#     }
#   ]
# }
```

---

## 10. Best Practices

### 10.1 DO

- **Always initialize sandbox before operations**
  ```elixir
  # Good
  :ok = PrismaticPerimeter.Sandbox.initialize()
  {:ok, result} = discover(domain)
  ```

- **Verify discovery targets before scanning**
  ```elixir
  # Good
  :ok = PrismaticPerimeter.Sandbox.verify_discovery_allowed(domain, depth)
  ```

- **Use isolation wrappers for sensitive operations**
  ```elixir
  # Good
  {:ok, result} = PrismaticPerimeter.Sandbox.with_isolated_discovery(fn ->
    do_discovery(target)
  end)
  ```

- **Track operation lifecycle**
  ```elixir
  # Good
  ResourceMonitor.track_operation(id, :started)
  result = do_work()
  ResourceMonitor.track_operation(id, :completed)
  ```

- **Log all access for audit**
  ```elixir
  # Good
  AuditLogger.log_network_access(host, allowed?, %{reason: reason})
  ```

- **Check system readiness before batch operations**
  ```elixir
  # Good
  if Integration.ready?(), do: process_batch(items)
  ```

- **Handle lockdown gracefully**
  ```elixir
  # Good
  case ResourceMonitor.check_limits() do
    {:error, :lockdown} -> queue_for_later()
    :ok -> proceed()
  end
  ```

### 10.2 DON'T

- **Never bypass sandbox checks**
  ```elixir
  # Bad - bypasses all protections
  :httpc.request(url)  # Direct HTTP without sandbox
  ```

- **Never hardcode internal IPs**
  ```elixir
  # Bad - could scan internal network
  discover("192.168.1.1")
  ```

- **Never disable monitoring in production**
  ```elixir
  # Bad
  config :prismatic_dark, :sandbox, monitoring_active: false
  ```

- **Never ignore lockdown errors**
  ```elixir
  # Bad
  _ = ResourceMonitor.check_limits()
  do_work()  # May fail catastrophically
  ```

- **Never clear audit logs without authorization**
  ```elixir
  # Bad - destroys compliance evidence
  AuditLogger.reset()
  ```

- **Never use permissive mode in production**
  ```elixir
  # Bad
  config :prismatic_perimeter, :sandbox, isolation_level: :permissive
  ```

### 10.3 Security Checklist

- [ ] Sandbox initialized at application start
- [ ] Isolation level appropriate for environment
- [ ] Resource limits configured
- [ ] Telemetry handlers attached
- [ ] Audit logging enabled
- [ ] Lockdown procedures documented
- [ ] Recovery procedures tested
- [ ] Compliance exports scheduled

### 10.4 Testing Sandbox Isolation

```elixir
defmodule SandboxTest do
  use ExUnit.Case

  describe "network isolation" do
    test "blocks internal networks" do
      assert {:error, :internal_network_blocked} ==
        PrismaticPerimeter.Sandbox.verify_discovery_allowed("192.168.1.1", :standard)
    end

    test "allows whitelisted hosts" do
      assert PrismaticPerimeter.Sandbox.NetworkIsolation.is_host_allowed?("api.shodan.io")
    end
  end

  describe "resource limits" do
    test "enforces operation limits" do
      # Start max operations
      for i <- 1..1000 do
        PrismaticPerimeter.Sandbox.ResourceMonitor.track_operation("op-#{i}", :started)
      end

      # Next should fail
      assert {:error, :max_operations_exceeded} ==
        PrismaticPerimeter.Sandbox.ResourceMonitor.check_limits()
    end
  end

  describe "emergency lockdown" do
    test "blocks all operations after lockdown" do
      :ok = PrismaticPerimeter.Sandbox.emergency_lockdown()

      assert {:error, :lockdown} ==
        PrismaticPerimeter.Sandbox.ResourceMonitor.track_operation("new-op", :started)
    end
  end
end
```

---

## Related Documentation

| Document | Path |
|----------|------|
| PrismaticDark CLAUDE.md | `apps/prismatic_dark/CLAUDE.md` |
| PrismaticPerimeter CLAUDE.md | `apps/prismatic_perimeter/CLAUDE.md` |
| AIAD Patterns Library | `.aiad/patterns/prismatic-dark-patterns.library.md` |
| NIS2 Compliance Guide | `.aiad/guides/NIS2-COMPLIANCE-GUIDE.md` |
| Ethics System Guide | `.aiad/guides/ETHICS-SYSTEM-GUIDE.md` |

---

**Document Metadata**

| Field | Value |
|-------|-------|
| Author | Strategic Command |
| Classification | PUBLIC |
| Review Cycle | Quarterly |
| Next Review | 2026-04-30 |
| Related Issues | M46 Perimeter MVP |

---

*Built for security. Designed for compliance. Ready for production.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
