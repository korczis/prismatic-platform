defmodule Mix.Tasks.Realtime do
  @shortdoc "Manage real-time state synchronization system"
  @moduledoc """
  Mix task for managing the real-time state synchronization system.

  Provides commands for:
  - System status and health monitoring
  - Performance metrics and diagnostics
  - Connection management and debugging
  - State synchronization testing

  ## Usage

      # Show system status
      mix realtime

      # Show detailed health check
      mix realtime.health

      # Show performance metrics
      mix realtime.metrics

      # Test state synchronization
      mix realtime.test

      # Show connection status
      mix realtime.connections

      # Broadcast test message
      mix realtime.broadcast --scope=investigation --key=test_case

      # Clear all state (development only)
      mix realtime.clear --confirm

  ## Examples

      # Monitor real-time system
      mix realtime
      # => Shows overview of StateSync, WebSocketCoordinator, EventBroadcaster

      # Check system health
      mix realtime.health
      # => Shows detailed health metrics with recommendations

      # View performance metrics
      mix realtime.metrics --watch
      # => Continuously displays performance data

      # Test state updates
      mix realtime.test --scope=investigation --updates=10
      # => Sends 10 test state updates and measures performance
  """

  use Mix.Task

  # Module references resolved at runtime via apply/3 to avoid compile-time warnings
  # for modules that may not be available: StateSync, WebSocketCoordinator, EventBroadcaster
  @state_sync_mod PrismaticWeb.Realtime.StateSync
  @ws_coordinator_mod PrismaticWeb.Realtime.WebSocketCoordinator
  @supervisor_mod PrismaticWeb.Realtime.Supervisor
  @event_broadcaster_mod PrismaticWeb.Realtime.StateSync.EventBroadcaster

  @switches [
    help: :boolean,
    scope: :string,
    key: :string,
    updates: :integer,
    confirm: :boolean,
    watch: :boolean,
    verbose: :boolean,
    format: :string
  ]

  @aliases [
    h: :help,
    s: :scope,
    k: :key,
    n: :updates,
    c: :confirm,
    w: :watch,
    v: :verbose,
    f: :format
  ]

  @impl Mix.Task
  def run(args) do
    {opts, commands} = OptionParser.parse!(args, switches: @switches, aliases: @aliases)

    if Map.get(opts, :help) do
      print_help()
    else
      # Start the application if not already started
      Mix.Task.run("app.start")

      case commands do
        [] -> show_status(opts)
        ["health"] -> show_health(opts)
        ["metrics"] -> show_metrics(opts)
        ["test"] -> run_test(opts)
        ["connections"] -> show_connections(opts)
        ["broadcast"] -> broadcast_test(opts)
        ["clear"] -> clear_state(opts)
        [command] -> Mix.shell().error("Unknown command: #{command}")
      end
    end
  end

  # ============================================================================
  # Command Implementations
  # ============================================================================

  @spec show_status(keyword()) :: :ok
  defp show_status(opts) do
    format = Keyword.get(opts, :format, "table")
    verbose = Keyword.get(opts, :verbose, false)

    Mix.shell().info("🔄 Real-time State Synchronization System")
    "=" |> String.duplicate(50) |> Mix.shell().info()

    # Get supervisor status
    supervisor_status = apply(@supervisor_mod, :get_status, [])

    Mix.shell().info("📋 Supervisor Status:")
    Mix.shell().info("  Children: #{supervisor_status.children_count}")
    Mix.shell().info("  Uptime: #{format_duration(supervisor_status.uptime)}")
    Mix.shell().info("  Restarts: #{supervisor_status.restart_count}")
    Mix.shell().info("")

    # Show children status
    Mix.shell().info("🎯 Component Status:")

    case format do
      "json" ->
        supervisor_status
        |> Jason.encode!(pretty: true)
        |> Mix.shell().info()

      "table" ->
        print_children_table(supervisor_status.children, verbose)

      _ ->
        Mix.shell().error("Unknown format: #{format}")
    end

    # Get state sync metrics if available
    try do
      state_metrics = apply(@state_sync_mod, :get_metrics, [])
      Mix.shell().info("📊 State Sync Metrics:")
      print_metrics_summary(state_metrics)
    rescue
      _e in [RuntimeError, ArgumentError, UndefinedFunctionError] ->
        Mix.shell().info("📊 State Sync: Not available")
    end

    # Get WebSocket coordinator health
    try do
      ws_health = apply(@ws_coordinator_mod, :get_connection_health, [])
      Mix.shell().info("🌐 WebSocket Health:")
      print_websocket_summary(ws_health)
    rescue
      _e in [RuntimeError, ArgumentError, UndefinedFunctionError] ->
        Mix.shell().info("🌐 WebSocket Coordinator: Not available")
    end

    :ok
  end

  @spec show_health(keyword()) :: :ok
  defp show_health(opts) do
    verbose = Keyword.get(opts, :verbose, false)

    Mix.shell().info("🏥 Real-time System Health Check")
    "=" |> String.duplicate(40) |> Mix.shell().info()

    # Overall health check
    health = apply(@supervisor_mod, :health_check, [])

    status_emoji =
      case health.status do
        :healthy -> "✅"
        :degraded -> "⚠️"
        :unhealthy -> "❌"
        _ -> "❓"
      end

    Mix.shell().info("#{status_emoji} Overall Status: #{String.upcase(to_string(health.status))}")
    Mix.shell().info("")

    # Detailed health metrics
    details = health.details

    Mix.shell().info("📈 Health Details:")
    Mix.shell().info("  Children Running: #{details.children_running}/#{details.children_total}")
    Mix.shell().info("  Critical Components: #{if details.critical_components_ok, do: "✅ OK", else: "❌ FAILED"}")
    Mix.shell().info("  Uptime: #{format_duration(details.uptime_seconds)}")
    Mix.shell().info("  Restart Count: #{details.restart_count}")
    Mix.shell().info("")

    # Component-specific health checks
    check_state_sync_health(verbose)
    check_websocket_health(verbose)
    check_event_broadcaster_health(verbose)

    # Health recommendations
    provide_health_recommendations(health)

    :ok
  end

  @spec show_metrics(keyword()) :: :ok
  defp show_metrics(opts) do
    watch_mode = Keyword.get(opts, :watch, false)
    format = Keyword.get(opts, :format, "table")

    if watch_mode do
      run_watch_mode(format)
    else
      print_current_metrics(format)
    end
  end

  @spec run_test(keyword()) :: :ok
  defp run_test(opts) do
    scope = opts |> Keyword.get(:scope, "global") |> String.to_existing_atom()
    key = Keyword.get(opts, :key, "test_#{:rand.uniform(1000)}")
    update_count = Keyword.get(opts, :updates, 10)

    Mix.shell().info("🧪 Testing Real-time State Synchronization")
    "=" |> String.duplicate(45) |> Mix.shell().info()
    Mix.shell().info("Scope: #{scope}")
    Mix.shell().info("Key: #{key}")
    Mix.shell().info("Updates: #{update_count}")
    Mix.shell().info("")

    # Run the test
    results = run_state_sync_test(scope, key, update_count)

    # Display results
    Mix.shell().info("📊 Test Results:")
    Mix.shell().info("  Success Rate: #{results.success_rate}%")
    Mix.shell().info("  Average Latency: #{results.average_latency_ms}ms")
    Mix.shell().info("  Min Latency: #{results.min_latency_ms}ms")
    Mix.shell().info("  Max Latency: #{results.max_latency_ms}ms")
    Mix.shell().info("  Total Time: #{results.total_time_ms}ms")
    Mix.shell().info("  Errors: #{results.error_count}")

    if results.error_count > 0 do
      Mix.shell().info("")
      Mix.shell().info("⚠️ Errors encountered:")

      Enum.each(results.errors, fn error ->
        Mix.shell().info("  - #{inspect(error)}")
      end)
    end

    :ok
  end

  @spec show_connections(keyword()) :: :ok
  defp show_connections(opts) do
    verbose = Keyword.get(opts, :verbose, false)
    format = Keyword.get(opts, :format, "table")

    Mix.shell().info("🔗 WebSocket Connections")
    "=" |> String.duplicate(30) |> Mix.shell().info()

    try do
      stats = apply(@ws_coordinator_mod, :get_connection_stats, [])

      case format do
        "json" ->
          stats
          |> Jason.encode!(pretty: true)
          |> Mix.shell().info()

        "table" ->
          print_connection_stats_table(stats, verbose)

        _ ->
          Mix.shell().error("Unknown format: #{format}")
      end
    rescue
      error in [RuntimeError, ArgumentError, UndefinedFunctionError] ->
        Mix.shell().error("Failed to get connection stats: #{inspect(error)}")
    end

    :ok
  end

  @spec broadcast_test(keyword()) :: :ok
  defp broadcast_test(opts) do
    scope = opts |> Keyword.get(:scope, "global") |> String.to_existing_atom()
    key = Keyword.get(opts, :key, "test_broadcast")

    Mix.shell().info("📡 Broadcasting Test Message")
    Mix.shell().info("Scope: #{scope}")
    Mix.shell().info("Key: #{key}")
    Mix.shell().info("")

    test_message = %{
      type: :test_message,
      timestamp: DateTime.utc_now(),
      data: %{
        test_id: :rand.uniform(1_000_000),
        message: "Test broadcast from Mix task"
      }
    }

    try do
      apply(@event_broadcaster_mod, :broadcast_immediate, [scope, key, test_message])
      Mix.shell().info("✅ Test message broadcast successfully")
    rescue
      error in [RuntimeError, ArgumentError, UndefinedFunctionError] ->
        Mix.shell().error("❌ Broadcast failed: #{inspect(error)}")
    end

    :ok
  end

  @spec clear_state(keyword()) :: :ok
  defp clear_state(opts) do
    confirm = Keyword.get(opts, :confirm, false)

    cond do
      not confirm ->
        Mix.shell().error("This will clear ALL real-time state data!")
        Mix.shell().error("Use --confirm to proceed (DEVELOPMENT ONLY)")

      Mix.env() == :prod ->
        Mix.shell().error("Cannot clear state in production environment")

      true ->
        Mix.shell().info("Clearing Real-time State (DEVELOPMENT ONLY)")

        try do
          apply(@state_sync_mod, :cleanup, [])
          Mix.shell().info("State cleared successfully")
        rescue
          error in [RuntimeError, ArgumentError, UndefinedFunctionError] ->
            Mix.shell().error("Failed to clear state: #{inspect(error)}")
        end
    end

    :ok
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  @spec print_help() :: :ok
  defp print_help do
    Mix.shell().info("""
    Real-time State Synchronization Management

    USAGE:
        mix realtime [COMMAND] [OPTIONS]

    COMMANDS:
        (none)        Show system status overview
        health        Detailed health check with recommendations
        metrics       Show performance metrics
        test          Run state synchronization tests
        connections   Show WebSocket connection status
        broadcast     Send test broadcast message
        clear         Clear all state data (development only)

    OPTIONS:
        --help, -h         Show this help message
        --scope, -s        Set scope for operations (global, user, investigation, osint)
        --key, -k          Set key for operations
        --updates, -n      Number of test updates to send (default: 10)
        --confirm, -c      Confirm destructive operations
        --watch, -w        Watch mode for continuous monitoring
        --verbose, -v      Show verbose output
        --format, -f       Output format (table, json)

    EXAMPLES:
        mix realtime                              # Show status overview
        mix realtime.health --verbose             # Detailed health check
        mix realtime.metrics --watch              # Monitor metrics continuously
        mix realtime.test --scope=investigation --updates=50  # Run performance test
        mix realtime.connections --format=json   # Show connections in JSON
        mix realtime.broadcast --scope=global --key=announcement  # Test broadcast
        mix realtime.clear --confirm              # Clear all state (dev only)
    """)
  end

  @spec print_children_table([map()], boolean()) :: :ok
  defp print_children_table(children, verbose) do
    headers = ["ID", "Status", "PID", "Type"]
    headers = if verbose, do: headers ++ ["Modules"], else: headers

    rows =
      Enum.map(children, fn child ->
        status_emoji =
          case child.status do
            :running -> "✅"
            :dead -> "💀"
            :not_started -> "⏸️"
            _ -> "❓"
          end

        pid_str =
          case child.pid do
            pid when is_pid(pid) -> inspect(pid)
            other -> to_string(other)
          end

        row = [
          to_string(child.id),
          "#{status_emoji} #{child.status}",
          pid_str,
          to_string(child.type)
        ]

        if verbose do
          modules_str = Enum.map_join(child.modules, ", ", &to_string/1)
          row ++ [modules_str]
        else
          row
        end
      end)

    print_table(headers, rows)
  end

  @spec print_metrics_summary(map()) :: :ok
  defp print_metrics_summary(metrics) do
    Mix.shell().info("  Updates/sec: #{metrics.updates_per_second}")
    Mix.shell().info("  Conflicts resolved: #{metrics.conflicts_resolved}")
    Mix.shell().info("  Subscribers: #{metrics.subscribers_count}")
    Mix.shell().info("  ETS table size: #{metrics.ets_table_size}")
    Mix.shell().info("")
  end

  @spec print_websocket_summary(map()) :: :ok
  defp print_websocket_summary(health) do
    status_emoji =
      case health.status do
        :healthy -> "✅"
        :degraded -> "⚠️"
        :unhealthy -> "❌"
        :critical -> "🚨"
        _ -> "❓"
      end

    Mix.shell().info("  Status: #{status_emoji} #{health.status}")
    Mix.shell().info("  Total connections: #{health.total_connections}")
    Mix.shell().info("  Pool utilization:")

    Enum.each(health.pool_utilization, fn {priority, utilization} ->
      utilization_pct = round(utilization * 100)
      Mix.shell().info("    #{priority}: #{utilization_pct}%")
    end)

    Mix.shell().info("")
  end

  @spec check_state_sync_health(boolean()) :: :ok
  defp check_state_sync_health(verbose) do
    Mix.shell().info("🔄 StateSync Component:")

    try do
      status = apply(@state_sync_mod, :get_status, [])
      metrics = apply(@state_sync_mod, :get_metrics, [])

      Mix.shell().info("  ✅ Status: Running")
      Mix.shell().info("  Subscribers: #{status.subscribers_count}")
      Mix.shell().info("  Pending conflicts: #{status.pending_conflicts}")
      Mix.shell().info("  ETS table: #{status.ets_table_size} entries")

      if verbose do
        Mix.shell().info("  Memory usage:")
        Mix.shell().info("    ETS table: #{format_bytes(metrics.memory_usage.ets_table)}")
        Mix.shell().info("    Version table: #{format_bytes(metrics.memory_usage.version_table)}")
      end
    rescue
      error in [RuntimeError, ArgumentError, UndefinedFunctionError] ->
        Mix.shell().info("  ❌ Error: #{inspect(error)}")
    end

    Mix.shell().info("")
  end

  @spec check_websocket_health(boolean()) :: :ok
  defp check_websocket_health(verbose) do
    Mix.shell().info("🌐 WebSocketCoordinator:")

    try do
      health = apply(@ws_coordinator_mod, :get_connection_health, [])

      status_emoji =
        case health.status do
          :healthy -> "✅"
          _ -> "⚠️"
        end

      Mix.shell().info("  #{status_emoji} Status: #{health.status}")
      Mix.shell().info("  Connections: #{health.total_connections}")

      if verbose do
        stats = apply(@ws_coordinator_mod, :get_connection_stats, [])
        Mix.shell().info("  Performance:")
        Mix.shell().info("    Broadcasts: #{stats.performance_metrics.broadcasts_completed}")
        Mix.shell().info("    Messages sent: #{stats.performance_metrics.messages_sent}")
      end
    rescue
      error in [RuntimeError, ArgumentError, UndefinedFunctionError] ->
        Mix.shell().info("  ❌ Error: #{inspect(error)}")
    end

    Mix.shell().info("")
  end

  @spec check_event_broadcaster_health(boolean()) :: :ok
  defp check_event_broadcaster_health(verbose) do
    Mix.shell().info("📡 EventBroadcaster:")

    try do
      metrics = apply(@event_broadcaster_mod, :get_metrics, [])

      Mix.shell().info("  ✅ Status: Running")
      Mix.shell().info("  Events/sec: #{metrics.events_per_second}")
      Mix.shell().info("  Batches sent: #{metrics.batches_sent}")

      if verbose do
        Mix.shell().info("  Subscriber counts:")

        Enum.each(metrics.subscriber_counts, fn {scope, count} ->
          Mix.shell().info("    #{scope}: #{count}")
        end)
      end
    rescue
      error in [RuntimeError, ArgumentError, UndefinedFunctionError] ->
        Mix.shell().info("  ❌ Error: #{inspect(error)}")
    end

    Mix.shell().info("")
  end

  @spec provide_health_recommendations(map()) :: :ok
  defp provide_health_recommendations(health) do
    case health.status do
      :healthy ->
        Mix.shell().info("💡 System is healthy! No recommendations.")

      :degraded ->
        Mix.shell().info("💡 Recommendations:")
        Mix.shell().info("  • Monitor component restart patterns")
        Mix.shell().info("  • Check WebSocket connection stability")
        Mix.shell().info("  • Review error logs for patterns")

      :unhealthy ->
        Mix.shell().info("🚨 Urgent Actions Required:")
        Mix.shell().info("  • Restart failed components: mix realtime.restart <component>")
        Mix.shell().info("  • Check system resources (memory, CPU)")
        Mix.shell().info("  • Review recent error logs")
        Mix.shell().info("  • Consider scaling if under high load")

      _ ->
        Mix.shell().info("❓ Unable to provide specific recommendations.")
    end

    Mix.shell().info("")
  end

  @spec run_watch_mode(String.t()) :: :ok
  defp run_watch_mode(format) do
    Mix.shell().info("👁️ Watch Mode - Press Ctrl+C to exit")
    "=" |> String.duplicate(40) |> Mix.shell().info()

    watch_loop(format)
  end

  @spec watch_loop(String.t()) :: :ok
  defp watch_loop(format) do
    # Clear screen (ANSI escape code)
    Mix.shell().info("\e[2J\e[H")

    print_current_metrics(format)

    # Wait 2 seconds before next update
    receive do
    after
      2000 -> :ok
    end

    watch_loop(format)
  end

  @spec print_current_metrics(String.t()) :: :ok
  defp print_current_metrics(format) do
    timestamp = DateTime.to_string(DateTime.utc_now())
    Mix.shell().info("📊 Real-time Metrics - #{timestamp}")
    "=" |> String.duplicate(50) |> Mix.shell().info()

    try do
      # Get metrics from all components
      state_metrics = apply(@state_sync_mod, :get_metrics, [])
      ws_health = apply(@ws_coordinator_mod, :get_connection_health, [])
      broadcast_metrics = apply(@event_broadcaster_mod, :get_metrics, [])

      all_metrics = %{
        timestamp: timestamp,
        state_sync: state_metrics,
        websocket: ws_health,
        event_broadcaster: broadcast_metrics
      }

      case format do
        "json" ->
          all_metrics
          |> Jason.encode!(pretty: true)
          |> Mix.shell().info()

        "table" ->
          print_metrics_table(all_metrics)

        _ ->
          Mix.shell().error("Unknown format: #{format}")
      end
    rescue
      error in [RuntimeError, ArgumentError, UndefinedFunctionError] ->
        Mix.shell().error("Failed to get metrics: #{inspect(error)}")
    end
  end

  @spec print_metrics_table(map()) :: :ok
  defp print_metrics_table(metrics) do
    Mix.shell().info("StateSync:")
    Mix.shell().info("  Updates/sec: #{metrics.state_sync.updates_per_second}")
    Mix.shell().info("  Conflicts: #{metrics.state_sync.conflicts_resolved}")
    Mix.shell().info("  Subscribers: #{metrics.state_sync.subscribers_count}")
    Mix.shell().info("")

    Mix.shell().info("WebSocket:")
    Mix.shell().info("  Status: #{metrics.websocket.status}")
    Mix.shell().info("  Connections: #{metrics.websocket.total_connections}")
    Mix.shell().info("")

    Mix.shell().info("EventBroadcaster:")
    Mix.shell().info("  Events/sec: #{metrics.event_broadcaster.events_per_second}")
    Mix.shell().info("  Batches: #{metrics.event_broadcaster.batches_sent}")
    Mix.shell().info("")
  end

  @spec print_connection_stats_table(map(), boolean()) :: :ok
  defp print_connection_stats_table(stats, verbose) do
    Mix.shell().info("Total Connections: #{stats.total_connections}")
    Mix.shell().info("")

    Mix.shell().info("By Priority:")
    headers = ["Priority", "Count", "Avg Messages", "Avg Uptime (s)"]

    rows =
      Enum.map(stats.by_priority, fn {priority, priority_stats} ->
        [
          to_string(priority),
          to_string(priority_stats.count),
          to_string(priority_stats.avg_message_count),
          to_string(priority_stats.avg_uptime_seconds)
        ]
      end)

    print_table(headers, rows)

    if verbose do
      Mix.shell().info("")
      Mix.shell().info("Performance Metrics:")
      perf = stats.performance_metrics
      Mix.shell().info("  Broadcasts completed: #{perf.broadcasts_completed}")
      Mix.shell().info("  Messages sent: #{perf.messages_sent}")
      Mix.shell().info("  Total connections: #{perf.total_connections}")
    end
  end

  @spec run_state_sync_test(atom(), String.t(), integer()) :: map()
  defp run_state_sync_test(scope, key, update_count) do
    start_time = System.monotonic_time(:millisecond)
    successes = 0
    errors = []
    latencies = []

    {successes, errors, latencies} =
      Enum.reduce(1..update_count, {successes, errors, latencies}, fn i, {succ, errs, lats} ->
        update_start = System.monotonic_time(:millisecond)

        test_data = %{
          test_update: i,
          timestamp: DateTime.utc_now(),
          random_value: :rand.uniform(1000)
        }

        try do
          case apply(@state_sync_mod, :update_state, [scope, key, test_data, [user_id: "mix_task_test"]]) do
            {:ok, _document} ->
              update_end = System.monotonic_time(:millisecond)
              latency = update_end - update_start
              {succ + 1, errs, [latency | lats]}

            {:error, reason} ->
              {succ, [reason | errs], lats}
          end
        rescue
          error in [RuntimeError, ArgumentError, UndefinedFunctionError] ->
            {succ, [error | errs], lats}
        end
      end)

    end_time = System.monotonic_time(:millisecond)
    total_time = end_time - start_time

    success_rate = if update_count > 0, do: round(successes / update_count * 100), else: 0

    %{
      success_rate: success_rate,
      average_latency_ms: if(latencies == [], do: 0, else: Enum.sum(latencies) / length(latencies)),
      min_latency_ms: if(latencies == [], do: 0, else: Enum.min(latencies)),
      max_latency_ms: if(latencies == [], do: 0, else: Enum.max(latencies)),
      total_time_ms: total_time,
      error_count: length(errors),
      errors: Enum.reverse(errors)
    }
  end

  @spec print_table([String.t()], [[String.t()]]) :: :ok
  defp print_table(headers, rows) do
    # Calculate column widths
    all_rows = [headers | rows]

    col_widths =
      Enum.reduce(all_rows, [], fn row, widths ->
        row
        |> Enum.with_index()
        |> Enum.map(fn {cell, i} ->
          current_width = Enum.at(widths, i, 0)
          max(current_width, String.length(cell))
        end)
      end)

    # Print header
    header_line =
      headers
      |> Enum.with_index()
      |> Enum.map_join(" | ", fn {header, i} ->
        String.pad_trailing(header, Enum.at(col_widths, i))
      end)

    Mix.shell().info(header_line)

    # Print separator
    separator = Enum.map_join(col_widths, "-+-", fn width -> String.duplicate("-", width) end)

    Mix.shell().info(separator)

    # Print rows
    Enum.each(rows, fn row ->
      row_line =
        row
        |> Enum.with_index()
        |> Enum.map_join(" | ", fn {cell, i} ->
          String.pad_trailing(cell, Enum.at(col_widths, i))
        end)

      Mix.shell().info(row_line)
    end)
  end

  @spec format_duration(integer()) :: String.t()
  defp format_duration(seconds) when seconds < 60 do
    "#{seconds}s"
  end

  defp format_duration(seconds) when seconds < 3600 do
    minutes = div(seconds, 60)
    remaining_seconds = rem(seconds, 60)
    "#{minutes}m #{remaining_seconds}s"
  end

  defp format_duration(seconds) do
    hours = div(seconds, 3600)
    remaining_seconds = rem(seconds, 3600)
    minutes = div(remaining_seconds, 60)
    remaining_seconds = rem(remaining_seconds, 60)
    "#{hours}h #{minutes}m #{remaining_seconds}s"
  end

  @spec format_bytes(integer()) :: String.t()
  defp format_bytes(bytes) when bytes < 1024 do
    "#{bytes} B"
  end

  defp format_bytes(bytes) when bytes < 1024 * 1024 do
    kb = Float.round(bytes / 1024, 1)
    "#{kb} KB"
  end

  defp format_bytes(bytes) when bytes < 1024 * 1024 * 1024 do
    mb = Float.round(bytes / (1024 * 1024), 1)
    "#{mb} MB"
  end

  defp format_bytes(bytes) do
    gb = Float.round(bytes / (1024 * 1024 * 1024), 1)
    "#{gb} GB"
  end
end
