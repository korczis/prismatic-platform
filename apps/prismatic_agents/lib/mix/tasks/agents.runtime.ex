# TACH:EXEMPT - Statistics update only
defmodule Mix.Tasks.Agents.Runtime do
  @moduledoc """
  Agent Runtime management and monitoring task.

  Provides comprehensive runtime management for 1,085+ AIAD agents including:
  - Runtime status monitoring
  - Agent spawning and lifecycle management
  - Performance metrics and health checks
  - Scaling and optimization operations

  ## Commands

      mix agents.runtime status              # Get runtime status
      mix agents.runtime metrics             # Get performance metrics
      mix agents.runtime spawn               # Spawn all AIAD agents
      mix agents.runtime health              # Perform health check
      mix agents.runtime scale TYPE SIZE     # Scale agent pool
      mix agents.runtime shutdown            # Graceful shutdown

  ## Examples

      # Check runtime status
      mix agents.runtime status

      # Get detailed performance metrics
      mix agents.runtime metrics --format json

      # Spawn all agents with monitoring
      mix agents.runtime spawn --batch-size 25 --parallel

      # Scale intelligence agents to 30
      mix agents.runtime scale intelligence 30

      # Perform comprehensive health check
      mix agents.runtime health --detailed

  ## Options

      --format FORMAT         Output format (table, json, yaml) [default: table]
      --timeout TIMEOUT       Operation timeout in seconds [default: 300]
      --batch-size SIZE       Agent spawn batch size [default: 50]
      --parallel              Enable parallel spawning [default: true]
      --detailed              Show detailed information
      --watch                 Watch mode for continuous monitoring
  """

  use Mix.Task
  require Logger

  alias PrismaticAgents.Runtime.LifecycleManager

  @shortdoc "Agent Runtime management and monitoring"

  @commands %{
    "status" => "Get runtime status",
    "metrics" => "Get performance metrics",
    "spawn" => "Spawn all AIAD agents",
    "health" => "Perform health check",
    "scale" => "Scale agent pool",
    "shutdown" => "Graceful shutdown"
  }

  @impl Mix.Task
  def run(args) do
    case OptionParser.parse(args, strict: [
      format: :string,
      timeout: :integer,
      batch_size: :integer,
      parallel: :boolean,
      detailed: :boolean,
      watch: :boolean,
      help: :boolean
    ]) do
      {opts, [command | rest], []} ->
        if Map.get(opts, :help) do
          print_help()
        else
          execute_command(command, rest, opts)
        end

      {opts, [], []} ->
        if Map.get(opts, :help) do
          print_help()
        else
          execute_command("status", [], opts)
        end

      {_, _, invalid} ->
        Mix.shell().error("Invalid options: #{inspect(invalid)}")
        print_help()
    end
  end

  defp execute_command(command, args, opts) do
    ensure_app_started()

    case command do
      "status" ->
        show_runtime_status(opts)

      "metrics" ->
        show_performance_metrics(opts)

      "spawn" ->
        spawn_all_agents(opts)

      "health" ->
        perform_health_check(opts)

      "scale" ->
        scale_agent_pool(args, opts)

      "shutdown" ->
        perform_shutdown(opts)

      _ ->
        Mix.shell().error("Unknown command: #{command}")
        print_help()
    end
  end

  defp ensure_app_started do
    case Application.ensure_all_started(:prismatic_agents) do
      {:ok, _apps} ->
        :ok

      {:error, reason} ->
        Mix.shell().error("Failed to start prismatic_agents: #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp show_runtime_status(opts) do
    format = Keyword.get(opts, :format, "table")

    Mix.shell().info("Getting runtime status...")

    case PrismaticAgents.get_runtime_status() do
      {:ok, status} ->
        case format do
          "json" ->
            status |> Jason.encode!(pretty: true) |> Mix.shell().info()

          "yaml" ->
            Mix.shell().error("YAML output not available. YamlElixir dependency not installed.")
            Mix.shell().info("Using JSON format instead:")
            status |> Jason.encode!(pretty: true) |> Mix.shell().info()

          _ ->
            print_status_table(status)
        end

        if Map.get(opts, :watch) do
          Mix.shell().info("\nWatching runtime status (press Ctrl+C to exit)...")
          watch_runtime_status(opts)
        end

      {:error, reason} ->
        Mix.shell().error("Failed to get runtime status: #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp print_status_table(status) do
    Mix.shell().info("""

    ╔══════════════════════════════════════════════════════════════════════╗
    ║                        Agent Runtime Status                          ║
    ╠══════════════════════════════════════════════════════════════════════╣
    ║ Runtime Healthy:        #{format_boolean(status.runtime_healthy)}                                    ║
    ║ Engine Status:          #{String.pad_trailing(to_string(status.engine_status), 10)}                           ║
    ║ Total Active Agents:    #{String.pad_trailing(to_string(status.total_active_agents), 10)}                           ║
    ║ Execution Backpressure: #{format_boolean(status.execution_backpressure)}                                    ║
    ║ Overall Health Score:   #{Float.round(status.overall_health_score * 100, 1)}%                                 ║
    ║ Last Updated:           #{format_datetime(status.last_updated)}                    ║
    ╚══════════════════════════════════════════════════════════════════════╝
    """)
  end

  defp show_performance_metrics(opts) do
    format = Keyword.get(opts, :format, "table")

    Mix.shell().info("Collecting performance metrics...")

    case PrismaticAgents.get_runtime_metrics() do
      {:ok, metrics} ->
        case format do
          "json" ->
            metrics |> Jason.encode!(pretty: true) |> Mix.shell().info()

          "yaml" ->
            Mix.shell().error("YAML output not available. YamlElixir dependency not installed.")
            Mix.shell().info("Using JSON format instead:")
            metrics |> Jason.encode!(pretty: true) |> Mix.shell().info()

          _ ->
            print_metrics_table(metrics)
        end

      {:error, reason} ->
        Mix.shell().error("Failed to get performance metrics: #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp print_metrics_table(metrics) do
    execution = metrics.execution_engine
    lifecycle = metrics.lifecycle_manager
    factory = metrics.agent_factory

    Mix.shell().info("""

    ╔══════════════════════════════════════════════════════════════════════╗
    ║                      Runtime Performance Metrics                     ║
    ╠══════════════════════════════════════════════════════════════════════╣
    ║                          Execution Engine                            ║
    ║ Total Executions:       #{String.pad_trailing(to_string(execution.total_executions), 10)}                           ║
    ║ Successful Executions:  #{String.pad_trailing(to_string(execution.successful_executions), 10)}                           ║
    ║ Failed Executions:      #{String.pad_trailing(to_string(execution.failed_executions), 10)}                           ║
    ║ Active Executions:      #{String.pad_trailing(to_string(execution.active_executions), 10)}                           ║
    ║ Avg Execution Time:     #{format_duration(execution.average_execution_time)}                           ║
    ║ Throughput:             #{Float.round(execution.throughput_per_second, 1)} tasks/sec                   ║
    ╠══════════════════════════════════════════════════════════════════════╣
    ║                         Lifecycle Manager                            ║
    ║ Total Managed Agents:   #{String.pad_trailing(to_string(lifecycle.total_managed_agents), 10)}                           ║
    ║ Healthy Agents:         #{String.pad_trailing(to_string(lifecycle.health_status.healthy_agents), 10)}                           ║
    ║ Unhealthy Agents:       #{String.pad_trailing(to_string(lifecycle.health_status.unhealthy_agents), 10)}                           ║
    ║ Overall Health Score:   #{Float.round(lifecycle.health_status.overall_health_score * 100, 1)}%                     ║
    ╠══════════════════════════════════════════════════════════════════════╣
    ║                          Agent Factory                               ║
    ║ Total Spawned:          #{String.pad_trailing(to_string(factory.total_spawned), 10)}                           ║
    ║ Active Agents:          #{String.pad_trailing(to_string(factory.active_agents), 10)}                           ║
    ║ Failed Agents:          #{String.pad_trailing(to_string(factory.failed_agents), 10)}                           ║
    ║ Last Spawn Time:        #{format_datetime(factory.last_spawn_time)}                    ║
    ╚══════════════════════════════════════════════════════════════════════╝
    """)
  end

  defp spawn_all_agents(opts) do
    batch_size = Keyword.get(opts, :batch_size, 50)
    parallel = Keyword.get(opts, :parallel, true)
    timeout = Keyword.get(opts, :timeout, 300) * 1000

    spawn_opts = [
      batch_size: batch_size,
      parallel: parallel,
      timeout: timeout
    ]

    Mix.shell().info("Spawning all AIAD agents...")
    Mix.shell().info("  Batch size: #{batch_size}")
    Mix.shell().info("  Parallel: #{parallel}")
    Mix.shell().info("  Timeout: #{div(timeout, 1000)}s")

    start_time = System.monotonic_time(:millisecond)

    case PrismaticAgents.spawn_all_agents(spawn_opts) do
      {:ok, count} ->
        duration = System.monotonic_time(:millisecond) - start_time

        Mix.shell().info("""

        ✅ Successfully spawned #{count} agents in #{format_duration(duration)}

        Runtime Status:
        """)

        # Show updated status after spawning
        show_runtime_status(Keyword.put(opts, :format, "table"))

      {:error, reason} ->
        Mix.shell().error("Failed to spawn agents: #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp perform_health_check(opts) do
    detailed = Keyword.get(opts, :detailed, false)

    Mix.shell().info("Performing health check on all agents...")

    case LifecycleManager.health_check_all() do
      {:ok, health_summary} ->
        print_health_summary(health_summary)

        if detailed do
          show_detailed_health_info(opts)
        end

      {:error, reason} ->
        Mix.shell().error("Health check failed: #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp print_health_summary(summary) do
    total = summary.total_agents
    healthy = summary.healthy_agents
    unhealthy = summary.unhealthy_agents
    health_percentage = if total > 0, do: (healthy / total) * 100, else: 100

    status_indicator = case health_percentage do
      p when p >= 95 -> "🟢 EXCELLENT"
      p when p >= 85 -> "🟡 GOOD"
      p when p >= 70 -> "🟠 WARNING"
      _ -> "🔴 CRITICAL"
    end

    Mix.shell().info("""

    ╔══════════════════════════════════════════════════════════════════════╗
    ║                        Agent Health Summary                          ║
    ╠══════════════════════════════════════════════════════════════════════╣
    ║ Overall Status:         #{status_indicator}                                  ║
    ║ Total Agents:           #{String.pad_trailing(to_string(total), 10)}                           ║
    ║ Healthy Agents:         #{String.pad_trailing(to_string(healthy), 10)} (#{Float.round(health_percentage, 1)}%)             ║
    ║ Unhealthy Agents:       #{String.pad_trailing(to_string(unhealthy), 10)}                           ║
    ║ Failed Health Checks:   #{String.pad_trailing(to_string(summary.failed_health_checks || 0), 10)}                           ║
    ╚══════════════════════════════════════════════════════════════════════╝
    """)
  end

  defp scale_agent_pool([agent_type, size_str], _opts) do
    case Integer.parse(size_str) do
      {size, ""} when size > 0 ->
        Mix.shell().info("Scaling #{agent_type} agent pool to #{size} agents...")

        case LifecycleManager.scale_pool(agent_type, size) do
          {:ok, :scaled} ->
            Mix.shell().info("✅ Successfully scaled #{agent_type} pool to #{size} agents")

          {:error, reason} ->
            Mix.shell().error("Failed to scale #{agent_type} pool: #{inspect(reason)}")
            System.halt(1)
        end

      _ ->
        Mix.shell().error("Invalid size: #{size_str}. Must be a positive integer.")
        System.halt(1)
    end
  end

  defp scale_agent_pool(_args, _opts) do
    Mix.shell().error("Invalid arguments for scale command.")
    Mix.shell().error("Usage: mix agents.runtime scale AGENT_TYPE SIZE")
    Mix.shell().error("Example: mix agents.runtime scale intelligence 25")
    System.halt(1)
  end

  defp perform_shutdown(opts) do
    timeout = Keyword.get(opts, :timeout, 300) * 1000

    Mix.shell().info("Performing graceful shutdown of agent runtime...")
    Mix.shell().info("  Timeout: #{div(timeout, 1000)}s")

    case PrismaticAgents.shutdown_runtime(timeout: timeout) do
      :ok ->
        Mix.shell().info("✅ Agent runtime shutdown completed successfully")

      {:error, reason} ->
        Mix.shell().error("Shutdown failed: #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp show_detailed_health_info(_opts) do
    Mix.shell().info("\n📊 Detailed Health Information:")
    # Additional detailed health information would go here
    Mix.shell().info("(Detailed health monitoring features coming soon)")
  end

  defp watch_runtime_status(opts) do
    interval = 5000  # 5 seconds

    :timer.apply_interval(interval, fn ->
      Mix.shell().info(String.duplicate("=", 80))
      show_runtime_status(Keyword.delete(opts, :watch))
    end)

    # Keep the process alive for watching with proper shutdown support
    receive do
      :stop -> :ok
    end
  end

  defp format_boolean(true), do: "✅ YES"
  defp format_boolean(false), do: "❌ NO"
  defp format_boolean(nil), do: "⚪ N/A"

  defp format_datetime(nil), do: "N/A"
  defp format_datetime(%DateTime{} = dt) do
    dt |> DateTime.truncate(:second) |> DateTime.to_string()
  end

  defp format_duration(ms) when is_number(ms) do
    cond do
      ms < 1000 -> "#{round(ms)}ms"
      ms < 60_000 -> "#{Float.round(ms / 1000, 1)}s"
      ms < 3_600_000 -> "#{Float.round(ms / 60_000, 1)}m"
      true -> "#{Float.round(ms / 3_600_000, 1)}h"
    end
  end
  defp format_duration(_), do: "N/A"

  defp print_help do
    Mix.shell().info("""
    Agent Runtime Management

    COMMANDS:
    """)

    Enum.each(@commands, fn {cmd, desc} ->
      Mix.shell().info("  #{String.pad_trailing(cmd, 12)} #{desc}")
    end)

    Mix.shell().info("""

    OPTIONS:
      --format FORMAT         Output format (table, json, yaml) [default: table]
      --timeout TIMEOUT       Operation timeout in seconds [default: 300]
      --batch-size SIZE       Agent spawn batch size [default: 50]
      --parallel              Enable parallel spawning [default: true]
      --detailed              Show detailed information
      --watch                 Watch mode for continuous monitoring
      --help                  Show this help

    EXAMPLES:
      mix agents.runtime status
      mix agents.runtime metrics --format json
      mix agents.runtime spawn --batch-size 25
      mix agents.runtime scale intelligence 30
      mix agents.runtime health --detailed
      mix agents.runtime status --watch
    """)
  end
end
