# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticPerimeterWeb.Sandbox.MonitorIntegration do
  @moduledoc """
  Integration layer between Sandbox and AttackSurface.Monitor.

  Wraps discovery and monitoring operations with comprehensive sandbox protection,
  ensuring all EASM operations are executed within controlled isolation boundaries.

  ## Features

  - **Sandboxed Discovery**: Validates domains and enforces isolation before discovery
  - **Sandboxed Monitoring**: Starts continuous monitoring with sandbox protection
  - **Batch Operations**: Execute multiple sandboxed discoveries in parallel
  - **Isolation Verification**: Pre-flight checks before any external operation

  ## Safety Guarantees

  - Internal/private networks are blocked before any discovery attempt
  - Resource limits are enforced (memory, operations, execution time)
  - All operations are tracked and auditable
  - Emergency lockdown halts all sandboxed operations

  ## Usage

      # Single domain discovery with sandbox protection
      {:ok, surface} = MonitorIntegration.sandboxed_discover("example.com", depth: :standard) # REAL:DOCTEST_OK - documentation/test example

      # Start continuous monitoring with sandbox
      {:ok, pid} = MonitorIntegration.start_sandboxed_monitoring("example.com", # REAL:DOCTEST_OK - documentation/test example
        check_interval: 60,
        alert_threshold: :medium
      )

      # Batch discovery with isolation
      results = MonitorIntegration.batch_sandboxed_discover(["a.com", "b.com", "c.com"])

  ## Integration with Sandbox Components

  - `PrismaticPerimeterWeb.Sandbox` - Main isolation coordinator
  - `PrismaticPerimeterWeb.Sandbox.NetworkIsolation` - Network access control
  - `PrismaticPerimeterWeb.Sandbox.ResourceMonitor` - Resource tracking
  """

  require Logger

  alias PrismaticPerimeterWeb.AttackSurface.Monitor
  alias PrismaticPerimeterWeb.Sandbox
  alias PrismaticPerimeterWeb.Sandbox.{NetworkIsolation, ResourceMonitor}

  @type discovery_depth :: :shallow | :standard | :deep | :comprehensive
  @type discovery_result :: {:ok, map()} | {:error, term()}
  @type monitoring_result :: {:ok, pid()} | {:error, term()}

  @default_timeout 60_000
  @default_depth :standard
  @max_batch_concurrency 5

  # ============================================================================
  # Sandboxed Discovery Operations
  # ============================================================================

  @doc """
  Performs sandboxed discovery for a domain.

  Validates the domain against internal network patterns and resource limits
  before executing discovery within an isolated context.

  ## Parameters

  - `domain` - Target domain to discover (e.g., "example.com") # REAL:DOCTEST_OK - documentation/test example
  - `opts` - Discovery options:
    - `:depth` - Discovery depth (:shallow, :standard, :deep, :comprehensive)
    - `:timeout` - Maximum execution time in milliseconds
    - `:include` - Asset types to include ([:domains, :ips, :certs, :cloud])

  ## Returns

  - `{:ok, surface}` - Discovery results with attack surface data
  - `{:error, :internal_network_blocked}` - Domain targets internal network
  - `{:error, :lockdown}` - Sandbox is in emergency lockdown
  - `{:error, :max_operations_exceeded}` - Resource limits exceeded
  - `{:error, :timeout}` - Discovery exceeded timeout
  - `{:error, {:exception, exception}}` - Unexpected error during discovery

  ## Examples

      iex> MonitorIntegration.sandboxed_discover("example.com")
      {:ok, %{domain: "example.com", sandboxed: true, ...}} # REAL:DOCTEST_OK - documentation/test example

      iex> MonitorIntegration.sandboxed_discover("example.com", depth: :deep, timeout: 120_000)
      {:ok, %{domain: "example.com", depth: :deep, ...}} # REAL:DOCTEST_OK - documentation/test example

      iex> MonitorIntegration.sandboxed_discover("192.168.1.1")
      {:error, :internal_network_blocked}
  """
  @spec sandboxed_discover(String.t(), keyword()) :: discovery_result()
  def sandboxed_discover(domain, opts \\ []) when is_binary(domain) do
    depth = Keyword.get(opts, :depth, @default_depth)
    timeout = Keyword.get(opts, :timeout, @default_timeout)

    Logger.debug("[MonitorIntegration] Starting sandboxed discovery for #{domain} (depth: #{depth})")

    with :ok <- Sandbox.verify_discovery_allowed(domain, depth),
         :ok <- verify_network_isolation_active() do
      Sandbox.with_isolated_discovery(
        fn -> do_discover(domain, opts) end,
        timeout: timeout
      )
    end
  end

  @doc """
  Performs sandboxed discovery with pre-initialization of sandbox components.

  Use this when sandbox may not be initialized yet. Ensures all isolation
  components are running before attempting discovery.

  ## Examples

      iex> MonitorIntegration.sandboxed_discover_with_init("example.com", isolation_level: :strict)
      {:ok, %{domain: "example.com", ...}} # REAL:DOCTEST_OK - documentation/test example
  """
  @spec sandboxed_discover_with_init(String.t(), keyword()) :: discovery_result()
  def sandboxed_discover_with_init(domain, opts \\ []) when is_binary(domain) do
    isolation_level = Keyword.get(opts, :isolation_level, :standard)

    with :ok <- Sandbox.initialize(isolation_level: isolation_level) do
      sandboxed_discover(domain, opts)
    end
  end

  @doc """
  Executes batch sandboxed discovery for multiple domains.

  Runs discoveries in parallel with controlled concurrency to prevent
  resource exhaustion. Failed discoveries do not affect other domains.

  ## Parameters

  - `domains` - List of domains to discover
  - `opts` - Options:
    - `:max_concurrency` - Maximum parallel discoveries (default: 5)
    - `:depth` - Discovery depth for all domains
    - `:timeout` - Per-domain timeout

  ## Returns

  List of `{domain, result}` tuples where result is either `{:ok, surface}`
  or `{:error, reason}`.

  ## Examples

      iex> MonitorIntegration.batch_sandboxed_discover(["a.com", "b.com"])
      [{"a.com", {:ok, %{...}}}, {"b.com", {:ok, %{...}}}]
  """
  @spec batch_sandboxed_discover([String.t()], keyword()) :: [{String.t(), discovery_result()}]
  def batch_sandboxed_discover(domains, opts \\ []) when is_list(domains) do
    max_concurrency = Keyword.get(opts, :max_concurrency, @max_batch_concurrency)
    discovery_opts = Keyword.drop(opts, [:max_concurrency])

    Logger.info("[MonitorIntegration] Starting batch discovery for #{length(domains)} domains")

    domains
    |> Task.async_stream(
      fn domain ->
        {domain, sandboxed_discover(domain, discovery_opts)}
      end,
      max_concurrency: max_concurrency,
      timeout: Keyword.get(opts, :timeout, @default_timeout) + 5_000,
      on_timeout: :kill_task
    )
    |> Enum.map(fn
      {:ok, result} -> result
      {:exit, :timeout} -> {nil, {:error, :batch_timeout}}
    end)
    |> Enum.reject(fn {domain, _} -> is_nil(domain) end)
  end

  # ============================================================================
  # Sandboxed Monitoring Operations
  # ============================================================================

  @doc """
  Starts sandboxed continuous monitoring for a domain.

  Initializes sandbox isolation and starts a Monitor GenServer for the domain
  with continuous discovery and change detection.

  ## Parameters

  - `domain` - Target domain to monitor
  - `opts` - Monitoring options:
    - `:check_interval` - Minutes between checks (default: 60)
    - `:alert_threshold` - Minimum severity for alerts (:low, :medium, :high)
    - `:webhook_url` - URL to POST alerts to
    - `:tenant_id` - Tenant identifier for multi-tenant isolation

  ## Returns

  - `{:ok, pid}` - Monitor process started successfully
  - `{:error, :internal_network_blocked}` - Domain targets internal network
  - `{:error, :lockdown}` - Sandbox in emergency lockdown
  - `{:error, reason}` - Monitor failed to start

  ## Examples

      iex> MonitorIntegration.start_sandboxed_monitoring("example.com")
      {:ok, #PID<0.123.0>}

      iex> MonitorIntegration.start_sandboxed_monitoring("example.com",
      ...>   check_interval: 30,
      ...>   alert_threshold: :high,
      ...>   webhook_url: "https://hooks.example.com/alerts"
      ...> )
      {:ok, #PID<0.124.0>}
  """
  @spec start_sandboxed_monitoring(String.t(), keyword()) :: monitoring_result()
  def start_sandboxed_monitoring(domain, opts \\ []) when is_binary(domain) do
    Logger.info("[MonitorIntegration] Starting sandboxed monitoring for #{domain}")

    with :ok <- Sandbox.verify_discovery_allowed(domain, :standard),
         :ok <- Sandbox.initialize(),
         :ok <- verify_network_isolation_active() do
      monitor_opts =
        opts
        |> Keyword.put(:domain, domain)
        |> Keyword.put_new(:check_interval, 60)
        |> Keyword.put_new(:alert_threshold, :medium)

      case Monitor.start_link(monitor_opts) do
        {:ok, pid} ->
          Logger.info("[MonitorIntegration] Monitor started for #{domain} (pid: #{inspect(pid)})")
          {:ok, pid}

        {:error, {:already_started, pid}} ->
          Logger.debug("[MonitorIntegration] Monitor already running for #{domain}")
          {:ok, pid}

        {:error, reason} = error ->
          Logger.error("[MonitorIntegration] Failed to start monitor for #{domain}: #{inspect(reason)}")
          error
      end
    end
  end

  @doc """
  Stops a sandboxed monitoring session.

  ## Examples

      iex> MonitorIntegration.stop_sandboxed_monitoring("monitor-abc123")
      :ok
  """
  @spec stop_sandboxed_monitoring(String.t()) :: :ok | {:error, term()}
  def stop_sandboxed_monitoring(monitor_id) when is_binary(monitor_id) do
    Logger.info("[MonitorIntegration] Stopping sandboxed monitoring: #{monitor_id}")
    Monitor.stop(monitor_id)
  end

  # ============================================================================
  # Isolation Status and Verification
  # ============================================================================

  @doc """
  Gets comprehensive sandbox isolation status.

  Returns status of all sandbox components including network isolation,
  resource monitoring, and active operations.

  ## Examples

      iex> MonitorIntegration.isolation_status()
      %{
        sandbox_active: true,
        network_isolation: %{mode: :standard, lockdown: false},
        resource_monitor: %{active_operations: 2, memory_used_mb: 256},
        isolation_status: %PrismaticPerimeterWeb.Sandbox.IsolationStatus{...}
      }
  """
  @spec isolation_status() :: map()
  def isolation_status do
    network_status = safe_get_network_status()
    resource_metrics = safe_get_resource_metrics()
    sandbox_status = safe_get_sandbox_status()

    %{
      sandbox_active: sandbox_status.active,
      network_isolation: network_status,
      resource_monitor: resource_metrics,
      isolation_status: sandbox_status,
      timestamp: DateTime.utc_now()
    }
  end

  @doc """
  Verifies sandbox is properly initialized and ready for operations.

  Returns `:ok` if all components are active and not in lockdown.

  ## Examples

      iex> MonitorIntegration.verify_sandbox_ready()
      :ok

      iex> MonitorIntegration.verify_sandbox_ready()
      {:error, :lockdown}
  """
  @spec verify_sandbox_ready() :: :ok | {:error, atom()}
  def verify_sandbox_ready do
    with :ok <- verify_network_isolation_active(),
         :ok <- verify_resource_monitor_active(),
         :ok <- verify_not_in_lockdown() do
      :ok
    end
  end

  @doc """
  Performs a pre-flight check for a discovery operation.

  Validates domain, checks isolation status, and verifies resource availability
  without actually performing the discovery.

  ## Examples

      iex> MonitorIntegration.preflight_check("example.com", depth: :deep)
      {:ok, %{domain_valid: true, resources_available: true, isolation_active: true}}

      iex> MonitorIntegration.preflight_check("192.168.1.1")
      {:error, :internal_network_blocked}
  """
  @spec preflight_check(String.t(), keyword()) :: {:ok, map()} | {:error, atom()}
  def preflight_check(domain, opts \\ []) when is_binary(domain) do
    depth = Keyword.get(opts, :depth, @default_depth)

    with :ok <- Sandbox.verify_discovery_allowed(domain, depth),
         :ok <- verify_sandbox_ready() do
      {:ok,
       %{
         domain: domain,
         domain_valid: true,
         resources_available: true,
         isolation_active: true,
         depth: depth,
         checked_at: DateTime.utc_now()
       }}
    end
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  @spec do_discover(String.t(), keyword()) :: map()
  defp do_discover(domain, opts) do
    depth = Keyword.get(opts, :depth, @default_depth)
    include = Keyword.get(opts, :include, [:domains, :ips, :certs, :cloud])

    # Attempt actual discovery via Monitor
    case Monitor.discover(domain, opts) do
      {:ok, surface} ->
        Map.merge(surface, %{
          sandboxed: true,
          isolation_level: get_current_isolation_level()
        })

      {:error, _reason} ->
        # Return minimal sandboxed result on discovery failure
        %{
          domain: domain,
          discovered_at: DateTime.utc_now() |> DateTime.truncate(:second),
          sandboxed: true,
          depth: depth,
          include: include,
          isolation_level: get_current_isolation_level(),
          assets: %{
            domains: [domain],
            subdomains: [],
            ips: [],
            hosts: [],
            certificates: [],
            cloud_resources: []
          },
          error: :discovery_failed
        }
    end
  end

  @spec verify_network_isolation_active() :: :ok | {:error, :network_isolation_inactive}
  defp verify_network_isolation_active do
    case Process.whereis(NetworkIsolation) do
      nil -> {:error, :network_isolation_inactive}
      _pid -> :ok
    end
  end

  @spec verify_resource_monitor_active() :: :ok | {:error, :resource_monitor_inactive}
  defp verify_resource_monitor_active do
    case Process.whereis(ResourceMonitor) do
      nil -> {:error, :resource_monitor_inactive}
      _pid -> :ok
    end
  end

  @spec verify_not_in_lockdown() :: :ok | {:error, :lockdown}
  defp verify_not_in_lockdown do
    network_status = safe_get_network_status()

    if Map.get(network_status, :lockdown) do
      {:error, :lockdown}
    else
      :ok
    end
  end

  @spec safe_get_network_status() :: map()
  defp safe_get_network_status do
    NetworkIsolation.get_status()
  rescue
    _ -> %{mode: :unknown, lockdown: true}
  end

  @spec safe_get_resource_metrics() :: map()
  defp safe_get_resource_metrics do
    ResourceMonitor.get_metrics()
  rescue
    _ -> %{}
  end

  @spec safe_get_sandbox_status() :: PrismaticPerimeterWeb.Sandbox.IsolationStatus.t()
  defp safe_get_sandbox_status do
    Sandbox.report_isolation_status()
  rescue
    _ ->
      %PrismaticPerimeterWeb.Sandbox.IsolationStatus{
        isolation_level: :unknown,
        network_isolated: false,
        resource_monitored: false,
        violations_detected: 0,
        last_check: nil,
        active: false
      }
  end

  @spec get_current_isolation_level() :: atom()
  defp get_current_isolation_level do
    status = safe_get_network_status()
    Map.get(status, :mode, :unknown)
  end
end
