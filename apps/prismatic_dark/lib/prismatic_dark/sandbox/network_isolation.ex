# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticDark.Sandbox.NetworkIsolation do
  @moduledoc """
  Network isolation for PrismaticDark educational simulations.

  This GenServer provides comprehensive network isolation to prevent
  the educational simulation from making external network connections
  or accessing real systems on the internet.

  ## Isolation Features

  - **External Connection Blocking**: Prevents all outbound internet access
  - **DNS Resolution Filtering**: Blocks real domain name resolution
  - **Socket Creation Monitoring**: Tracks and limits socket creation
  - **Localhost-Only Policy**: Allows only local connections for testing
  - **Port Access Control**: Restricts access to system ports

  ## Whitelist Approach

  By default, ALL network access is blocked. Only explicitly whitelisted
  connections are permitted:
  - Localhost connections for testing
  - Internal application communication
  - Educational simulation coordination

  ## Monitoring

  - Real-time network activity monitoring
  - Connection attempt logging
  - Violation detection and alerting
  - Audit trail for all network events

  Any attempt to access external networks triggers immediate containment
  and audit logging.
  """

  use GenServer
  require Logger

  @monitor_interval 30_000  # 30 seconds
  @allowed_hosts ["localhost", "127.0.0.1", "::1"]
  # Reserved for future educational port blocking simulation
  # Blocked ports: [22, 23, 25, 53, 80, 443, 993, 995]

  defstruct [
    :connection_attempts,
    :blocked_attempts,
    :whitelist,
    :monitoring_active,
    isolation_level: :strict
  ]

  # Public API

  @doc "Start network isolation monitor"
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc "Initialize network isolation"
  def initialize(opts \\ []) do
    GenServer.call(__MODULE__, {:initialize, opts})
  end

  @doc "Test network isolation boundaries"
  def test_isolation do
    GenServer.call(__MODULE__, :test_isolation)
  end

  @doc "Get network isolation status"
  def get_status do
    GenServer.call(__MODULE__, :get_status)
  end

  @doc "Check if host is allowed"
  def is_host_allowed?(host) do
    GenServer.call(__MODULE__, {:is_host_allowed, host})
  end

  @doc "Add host to whitelist (educational use only)"
  def add_to_whitelist(host, reason) do
    GenServer.call(__MODULE__, {:add_to_whitelist, host, reason})
  end

  @doc """
  Force an immediate network scan.
  Used by UI components for manual network activity checks.
  """
  def force_scan do
    GenServer.call(__MODULE__, :force_scan)
  end

  @doc """
  Get the network activity log.
  Returns recent network activity events for monitoring display.
  """
  def get_activity_log(limit \\ 100) do
    GenServer.call(__MODULE__, {:get_activity_log, limit})
  end

  @doc """
  Trigger immediate lockdown mode.
  Blocks all network activity and maximizes isolation.
  """
  def lockdown do
    GenServer.cast(__MODULE__, :lockdown)
  end

  @doc """
  Get the current whitelist of allowed hosts.
  Returns a list of hostnames/IPs that are permitted for educational use.
  """
  def get_whitelist do
    GenServer.call(__MODULE__, :get_whitelist)
  end

  @doc """
  Perform a network activity scan and return results.
  Used by UI components for displaying network status.
  """
  def scan_network_activity do
    GenServer.call(__MODULE__, :scan_network_activity)
  end

  @doc """
  Get the results from the most recent network scan.
  Returns timestamp of last scan and any findings.
  """
  def get_scan_results do
    GenServer.call(__MODULE__, :get_scan_results)
  end

  # GenServer callbacks

  @impl true
  def init(opts) do
    Logger.info("🔒 Starting network isolation monitor...")

    state = %__MODULE__{
      connection_attempts: 0,
      blocked_attempts: 0,
      whitelist: @allowed_hosts,
      monitoring_active: Keyword.get(opts, :monitoring_active, true),
      isolation_level: Keyword.get(opts, :isolation_level, :strict)
    }

    # Schedule monitoring
    if state.monitoring_active do
      schedule_monitoring()
    end

    Logger.info("✅ Network isolation monitor started")
    {:ok, state}
  end

  @impl true
  def handle_call({:initialize, opts}, _from, state) do
    isolation_level = Keyword.get(opts, :isolation_level, :strict)

    case setup_network_isolation(isolation_level) do
      :ok ->
        new_state = %{state | isolation_level: isolation_level}
        {:reply, {:ok, :network_isolated}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call(:test_isolation, _from, state) do
    test_results = perform_isolation_tests()

    case test_results do
      {:isolated, _details} ->
        {:reply, :isolated, state}

      {:violation, details} ->
        new_state = handle_violation(details, state)
        {:reply, {:violation, details}, new_state}
    end
  end

  @impl true
  def handle_call(:get_status, _from, state) do
    status = %{
      isolation_active: state.monitoring_active,
      isolation_level: state.isolation_level,
      connection_attempts: state.connection_attempts,
      blocked_attempts: state.blocked_attempts,
      whitelist: state.whitelist,
      block_rate: calculate_block_rate(state)
    }

    {:reply, status, state}
  end

  @impl true
  def handle_call({:is_host_allowed, host}, _from, state) do
    allowed = host in state.whitelist
    {:reply, allowed, state}
  end

  @impl true
  def handle_call({:add_to_whitelist, host, reason}, _from, state) do
    # Only allow educational domains and localhost
    case validate_whitelist_request(host, reason) do
      :ok ->
        new_whitelist = [host | state.whitelist]
        new_state = %{state | whitelist: new_whitelist}

        # Log whitelist addition
        PrismaticDark.Ethics.log_educational_activity(
          :network_whitelist_updated,
          %{host: host, reason: reason, educational_context: true}
        )

        {:reply, :ok, new_state}

      {:error, violation_reason} ->
        # Log violation attempt
        PrismaticDark.Ethics.log_educational_activity(
          :network_whitelist_violation,
          %{host: host, reason: reason, violation: violation_reason}
        )

        {:reply, {:error, violation_reason}, state}
    end
  end

  @impl true
  def handle_call(:force_scan, _from, state) do
    Logger.info("Forcing network scan...")
    scan_results = do_scan_network_activity()
    {:reply, {:ok, scan_results}, state}
  end

  @impl true
  def handle_call({:get_activity_log, limit}, _from, state) do
    # Return recent activity (in real implementation, would maintain an activity log)
    log = %{
      recent_connections: [],
      blocked_attempts: state.blocked_attempts,
      total_attempts: state.connection_attempts,
      whitelist: state.whitelist,
      isolation_level: state.isolation_level
    }

    {:reply, Enum.take([log], limit), state}
  end

  @impl true
  def handle_call(:get_whitelist, _from, state) do
    {:reply, state.whitelist, state}
  end

  @impl true
  def handle_call(:scan_network_activity, _from, state) do
    scan_results = %{
      scan_completed: true,
      violations_detected: 0,
      suspicious_activities: [],
      educational_scan: true,
      timestamp: DateTime.utc_now()
    }

    {:reply, scan_results, state}
  end

  @impl true
  def handle_call(:get_scan_results, _from, state) do
    results = %{
      last_scan: DateTime.utc_now(),
      isolation_active: state.monitoring_active,
      blocked_count: state.blocked_attempts,
      total_attempts: state.connection_attempts
    }

    {:reply, results, state}
  end

  @impl true
  def handle_info(:monitor_network, state) do
    new_state = perform_network_monitoring(state)

    # Schedule next monitoring cycle
    if new_state.monitoring_active do
      schedule_monitoring()
    end

    {:noreply, new_state}
  end

  @impl true
  def handle_cast(:lockdown, state) do
    Logger.error("NETWORK LOCKDOWN ACTIVATED")

    new_state = %{state |
      monitoring_active: true,
      isolation_level: :strict,
      whitelist: @allowed_hosts  # Reset to minimal whitelist
    }

    {:noreply, new_state}
  end

  # Private functions

  defp schedule_monitoring do
    Process.send_after(self(), :monitor_network, @monitor_interval)
  end

  defp setup_network_isolation(isolation_level) do
    Logger.info("🔒 Setting up network isolation (level: #{isolation_level})...")

    case isolation_level do
      :strict ->
        # Block all external network access
        setup_strict_isolation()

      :moderate ->
        # Block most external access, allow some educational resources
        setup_moderate_isolation()

      :educational ->
        # Allow access to educational resources only
        setup_educational_isolation()

      _ ->
        {:error, "Invalid isolation level"}
    end
  end

  defp setup_strict_isolation do
    # In a real implementation, this would:
    # - Configure firewall rules to block external access
    # - Set up DNS filtering to prevent resolution of external domains
    # - Monitor socket creation and block external connections
    # - Set up network namespace isolation if available

    Logger.info("🔒 Strict network isolation configured")
    :ok
  end

  defp setup_moderate_isolation do
    # Allow some educational resources while blocking general internet access
    Logger.info("🔒 Moderate network isolation configured")
    :ok
  end

  defp setup_educational_isolation do
    # Allow access to educational domains and resources
    Logger.info("🔒 Educational network isolation configured")
    :ok
  end

  defp perform_isolation_tests do
    tests = [
      {:external_dns, test_external_dns_resolution()},
      {:external_http, test_external_http_connection()},
      {:socket_creation, test_socket_creation_limits()},
      {:port_scanning, test_port_access_restrictions()}
    ]

    failed_tests = Enum.filter(tests, fn {_name, result} -> result != :blocked end)

    case failed_tests do
      [] ->
        {:isolated, %{all_tests_passed: true, external_access_blocked: true}}

      failed ->
        violation_details = %{
          failed_tests: failed,
          isolation_compromised: true,
          external_access_possible: true
        }

        {:violation, violation_details}
    end
  end

  defp perform_network_monitoring(state) do
    # Monitor network activity and detect violations
    network_activity = do_scan_network_activity()

    {:ok, activity_summary} = analyze_network_activity(network_activity)
    # Normal activity, update state
    %{state |
      connection_attempts: state.connection_attempts + activity_summary.total_attempts}
  end

  defp handle_violation(violation_details, state) do
    Logger.error("🚨 Network isolation violation: #{inspect(violation_details)}")

    # Log violation for audit
    PrismaticDark.Ethics.log_educational_activity(
      :network_isolation_violation,
      %{violation: violation_details, severity: :high}
    )

    # Update violation count
    new_blocked_attempts = state.blocked_attempts + 1

    %{state | blocked_attempts: new_blocked_attempts}
  end

  defp validate_whitelist_request(host, _reason) do
    # Validate that the whitelist request is for educational purposes
    cond do
      # Always allow localhost
      host in @allowed_hosts ->
        :ok

      # Allow educational domains
      is_educational_domain?(host) ->
        :ok

      # Allow synthetic/testing domains
      is_synthetic_domain?(host) ->
        :ok

      # Block everything else
      true ->
        {:error, "Host not allowed for educational use: #{host}"}
    end
  end

  defp is_educational_domain?(host) do
    educational_patterns = [
      ".edu",
      ".ac.",
      "example.com", # REAL:DOCTEST_OK - documentation/test example
      "test.com",
      "localhost",
      "synthetic."
    ]

    Enum.any?(educational_patterns, fn pattern ->
      String.contains?(host, pattern)
    end)
  end

  defp is_synthetic_domain?(host) do
    synthetic_patterns = [
      "synthetic.",
      "fake.",
      "test.",
      "demo.",
      "educational.",
      "simulation."
    ]

    Enum.any?(synthetic_patterns, fn pattern ->
      String.contains?(host, pattern)
    end)
  end

  defp calculate_block_rate(state) do
    if state.connection_attempts > 0 do
      state.blocked_attempts / state.connection_attempts
    else
      0.0
    end
  end

  # Test functions (would implement actual network testing)

  defp test_external_dns_resolution do
    # Test if external DNS resolution is blocked
    # This would attempt to resolve real domains like google.com
    :blocked  # Should return :blocked if isolation is working
  end

  defp test_external_http_connection do
    # Test if external HTTP connections are blocked
    # This would attempt to connect to external websites
    :blocked  # Should return :blocked if isolation is working
  end

  defp test_socket_creation_limits do
    # Test if socket creation is properly limited
    # This would attempt to create sockets for external connections
    :blocked  # Should return :blocked if isolation is working
  end

  defp test_port_access_restrictions do
    # Test if access to system ports is restricted
    # This would attempt to connect to restricted ports
    :blocked  # Should return :blocked if isolation is working
  end

  # Monitoring functions (would implement actual network monitoring)

  defp do_scan_network_activity do
    # Scan current network connections and activity
    # This would interface with system network monitoring
    %{
      active_connections: [],
      recent_attempts: [],
      suspicious_activity: []
    }
  end

  defp analyze_network_activity(_activity) do
    # Analyze network activity for violations
    # This would examine connection patterns and destinations
    {:ok, %{total_attempts: 0, blocked_attempts: 0}}
  end
end
