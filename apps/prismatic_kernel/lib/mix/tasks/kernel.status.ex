defmodule Mix.Tasks.Kernel.Status do
  @moduledoc """
  Shows the current status of the Prismatic Kernel system.

  ## Usage

      mix kernel.status
      mix kernel.status --format json
      mix kernel.status --history 5

  ## Options

    * `--format` - Output format: table (default) or json
    * `--history` - Number of recent operations to show (default: 10)

  ## Examples

      # Show current status
      mix kernel.status

      # Show status as JSON
      mix kernel.status --format json

      # Show last 5 operations
      mix kernel.status --history 5

  """

  use Mix.Task
  require Logger

  alias PrismaticKernel.Health.Monitor
  alias PrismaticKernel.Operations.Manager

  @shortdoc "Shows the current status of the Prismatic Kernel system"

  @switches [
    format: :string,
    history: :integer
  ]

  @aliases [
    f: :format,
    h: :history
  ]

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    {opts, _} = OptionParser.parse!(args, switches: @switches, aliases: @aliases)

    # Start the application if not already started
    Mix.Task.run("app.start")

    format = Map.get(opts, :format) || "table"
    history_limit = Map.get(opts, :history, 10)

    Mix.shell().info("Prismatic Kernel Status")

    # Get current health status
    health_status = get_health_status()

    # Get active operations
    active_operations = get_active_operations()

    # Get recent operations history
    operation_history = get_operation_history(history_limit)

    case format do
      "json" -> output_json(health_status, active_operations, operation_history)
      _ -> output_table(health_status, active_operations, operation_history)
    end
  end

  defp get_health_status do
    # Add timeout wrapper to prevent hanging
    task = Task.async(fn ->
      case Monitor.get_status() do
        {:ok, status} -> {:ok, status}
        {:error, :no_recent_check} ->
          Mix.shell().info("No recent health check found. Running quick check...")
          Monitor.run_health_check()
      end
    end)

    case Task.yield(task, 5_000) || Task.shutdown(task) do
      {:ok, {:ok, status}} ->
        status
      {:ok, {:error, reason}} ->
        Mix.shell().error("Failed to run health check: #{inspect(reason)}")
        nil
      nil ->
        Mix.shell().error("Health check timed out after 5 seconds. Monitor may not be running.")
        nil
    end
  rescue
    error ->
      Mix.shell().error("Error getting health status: #{inspect(error)}")
      nil
  end

  defp get_active_operations do
    try do
      Manager.list_active_operations()
    rescue
      _ -> []
    end
  end

  defp get_operation_history(limit) do
    try do
      Manager.list_operation_history(limit)
    rescue
      _ -> []
    end
  end

  defp output_table(health_status, active_operations, operation_history) do
    Mix.shell().info(String.duplicate("=", 80))

    # Health Status Section
    if health_status do
      overall_status = colorize_status(String.upcase(to_string(health_status.status)))
      score = Float.round(health_status.score, 1)
      timestamp = format_timestamp(health_status.timestamp)

      Mix.shell().info("HEALTH STATUS")
      Mix.shell().info("  Overall: #{overall_status} (Score: #{score}%)")
      Mix.shell().info("  Last Check: #{timestamp}")
      Mix.shell().info("  Duration: #{health_status.duration_ms}ms")

      if length(health_status.checks) > 0 do
        Mix.shell().info("\n  Component Health:")
        Enum.each(health_status.checks, fn check ->
          status_color = colorize_status(String.upcase(check.status))
          score_str = Float.round(check.score, 1) |> to_string() |> String.pad_leading(5)
          Mix.shell().info("    #{String.pad_trailing(check.diagnostic_type, 12)} | #{status_color} | #{score_str}%")
        end)
      end
    else
      Mix.shell().info("HEALTH STATUS: #{colorize_status("UNKNOWN")}")
    end

    Mix.shell().info("")

    # Active Operations Section
    Mix.shell().info("ACTIVE OPERATIONS (#{length(active_operations)})")
    if Enum.empty?(active_operations) do
      Mix.shell().info("  No active operations")
    else
      Enum.each(active_operations, fn op ->
        status_color = colorize_status(String.upcase(op.status))
        started = format_timestamp(op.started_at)
        Mix.shell().info("  #{op.operation_id} | #{op.operation_type} | #{status_color} | #{started}")
      end)
    end

    Mix.shell().info("")

    # Recent Operations History
    Mix.shell().info("RECENT OPERATIONS (#{length(operation_history)})")
    if Enum.empty?(operation_history) do
      Mix.shell().info("  No recent operations")
    else
      Enum.each(operation_history, fn op ->
        status_color = colorize_status(String.upcase(op.status))
        started = format_timestamp(op.started_at)
        duration = if op.completed_at do
          diff = DateTime.diff(op.completed_at, op.started_at, :millisecond)
          "#{diff}ms"
        else
          "ongoing"
        end

        Mix.shell().info("  #{op.operation_id} | #{op.operation_type} | #{status_color} | #{started} | #{duration}")
      end)
    end

    Mix.shell().info(String.duplicate("=", 80))
  end

  defp output_json(health_status, active_operations, operation_history) do
    output = %{
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      health_status: health_status,
      active_operations: active_operations,
      operation_history: operation_history,
      summary: %{
        health_score: if(health_status, do: health_status.score, else: 0),
        active_operations_count: length(active_operations),
        recent_operations_count: length(operation_history)
      }
    }

    Mix.shell().info(Jason.encode!(output, pretty: true))
  end

  defp colorize_status(status) do
    case status do
      "HEALTHY" -> IO.ANSI.green() <> status <> IO.ANSI.reset()
      "WARNING" -> IO.ANSI.yellow() <> status <> IO.ANSI.reset()
      "CRITICAL" -> IO.ANSI.red() <> status <> IO.ANSI.reset()
      "ERROR" -> IO.ANSI.red() <> status <> IO.ANSI.reset()
      "PENDING" -> IO.ANSI.blue() <> status <> IO.ANSI.reset()
      "RUNNING" -> IO.ANSI.cyan() <> status <> IO.ANSI.reset()
      "COMPLETED" -> IO.ANSI.green() <> status <> IO.ANSI.reset()
      "FAILED" -> IO.ANSI.red() <> status <> IO.ANSI.reset()
      "CANCELLED" -> IO.ANSI.yellow() <> status <> IO.ANSI.reset()
      _ -> status
    end
  end

  defp format_timestamp(nil), do: "N/A"
  defp format_timestamp(timestamp) do
    timestamp
    |> DateTime.truncate(:second)
    |> DateTime.to_string()
  end
end
