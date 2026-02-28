defmodule Mix.Tasks.CircuitBreaker.Status do
  @moduledoc """
  Display status of all OSINT adapter circuit breakers.

  This task provides real-time monitoring of circuit breaker states across
  all OSINT adapters, showing health status, failure counts, and recent activity.

  ## Usage

      # One-time status check
      mix circuit_breaker.status

      # Watch mode (updates every 5 seconds)
      mix circuit_breaker.status --watch

      # Custom watch interval (10 seconds)
      mix circuit_breaker.status --watch --interval 10

      # Filter by status
      mix circuit_breaker.status --status=open
      mix circuit_breaker.status --status=half_open

      # JSON output for scripting
      mix circuit_breaker.status --format=json

      # Detailed view with statistics
      mix circuit_breaker.status --verbose

  ## Options

  - `--watch` - Continuous monitoring mode (refresh every 5s)
  - `--interval N` - Watch interval in seconds (default: 5)
  - `--status STATUS` - Filter by status (closed, open, half_open)
  - `--format FORMAT` - Output format: table (default), json, compact
  - `--verbose` - Show detailed statistics
  - `--sort FIELD` - Sort by: name (default), status, failures

  ## Examples

      # Monitor open circuits only
      mix circuit_breaker.status --watch --status=open

      # Get JSON for automation
      mix circuit_breaker.status --format=json

      # Detailed monitoring
      mix circuit_breaker.status --watch --verbose --interval 3
  """

  use Mix.Task

  alias PrismaticOsintCore.CircuitBreakerSupervisor
  alias PrismaticOsintCore.Infrastructure.CircuitBreaker

  @shortdoc "Display OSINT adapter circuit breaker status"

  @switches [
    watch: :boolean,
    interval: :integer,
    status: :string,
    format: :string,
    verbose: :boolean,
    sort: :string
  ]

  @impl Mix.Task
  def run(args) do
    # Parse arguments
    {opts, _} = OptionParser.parse!(args, strict: @switches)

    # Start application to access circuit breakers
    Mix.Task.run("app.start")

    # Check if running in watch mode
    case Keyword.get(opts, :watch, false) do
      true -> run_watch_mode(opts)
      false -> run_single_check(opts)
    end
  end

  # Single status check
  defp run_single_check(opts) do
    status_data = collect_status_data()

    # Apply filtering
    filtered_data = apply_filters(status_data, opts)

    # Apply sorting
    sorted_data = apply_sorting(filtered_data, opts)

    # Display based on format
    case Keyword.get(opts, :format, "table") do
      "json" -> display_json(sorted_data, opts)
      "compact" -> display_compact(sorted_data)
      _ -> display_table(sorted_data, opts)
    end
  end

  # Watch mode - continuous monitoring
  defp run_watch_mode(opts) do
    interval_seconds = Keyword.get(opts, :interval, 5)
    interval_ms = interval_seconds * 1_000

    Mix.shell().info("Circuit Breaker Monitor (refresh every #{interval_seconds}s)")
    Mix.shell().info("Press Ctrl+C to exit\n")

    watch_loop(opts, interval_ms)
  end

  defp watch_loop(opts, interval_ms) do
    # Clear screen
    IO.write(IO.ANSI.clear())
    IO.write(IO.ANSI.home())

    # Display timestamp
    timestamp =
      DateTime.utc_now()
      |> DateTime.truncate(:second)
      |> DateTime.to_string()

    Mix.shell().info("Last Updated: #{timestamp}\n")

    # Display status
    run_single_check(opts)

    # Wait for interval using receive/after for non-blocking wait
    receive do
    after
      interval_ms -> :ok
    end

    # Loop
    watch_loop(opts, interval_ms)
  end

  # Collect circuit breaker data
  defp collect_status_data do
    CircuitBreakerSupervisor.list_circuit_breakers()
    |> Enum.map(fn {service_name, _pid} ->
      {:ok, status} = CircuitBreaker.status(service_name)
      {:ok, stats} = CircuitBreaker.stats(service_name)

      %{
        service: service_name,
        status: status,
        failure_count: stats.failure_count,
        success_count: stats.success_count,
        last_failure: stats.last_failure,
        thresholds: stats.thresholds
      }
    end)
  end

  # Apply status filter
  defp apply_filters(data, opts) do
    case Keyword.get(opts, :status) do
      nil ->
        data

      status_filter ->
        status_atom = String.to_existing_atom(status_filter)

        Enum.filter(data, fn item ->
          item.status == status_atom
        end)
    end
  end

  # Apply sorting
  defp apply_sorting(data, opts) do
    sort_field = Keyword.get(opts, :sort, "name")

    case sort_field do
      "status" ->
        Enum.sort_by(data, & &1.status)

      "failures" ->
        Enum.sort_by(data, & &1.failure_count, :desc)

      _ ->
        Enum.sort_by(data, & &1.service)
    end
  end

  # Display as table
  defp display_table(data, opts) do
    verbose = Keyword.get(opts, :verbose, false)

    if Enum.empty?(data) do
      Mix.shell().info("No circuit breakers running")
    else
      Mix.shell().info(table_header(verbose))
      Mix.shell().info(String.duplicate("=", if(verbose, do: 140, else: 80)))

      Enum.each(data, fn item ->
        Mix.shell().info(format_table_row(item, verbose))
      end)

      Mix.shell().info(String.duplicate("=", if(verbose, do: 140, else: 80)))
      Mix.shell().info("Total: #{length(data)} circuit breakers")
      display_summary(data)
    end
  end

  defp table_header(verbose) do
    if verbose do
      String.pad_trailing("Service", 30) <>
        String.pad_trailing("Status", 12) <>
        String.pad_trailing("Failures", 10) <>
        String.pad_trailing("Successes", 12) <>
        String.pad_trailing("F Threshold", 12) <>
        String.pad_trailing("S Threshold", 12) <>
        String.pad_trailing("Recovery (ms)", 15) <>
        "Last Failure"
    else
      String.pad_trailing("Service", 30) <>
        String.pad_trailing("Status", 12) <>
        String.pad_trailing("Failures", 10) <>
        String.pad_trailing("Successes", 12) <>
        "Health"
    end
  end

  defp format_table_row(item, verbose) do
    status_display = format_status(item.status)
    health_display = health_indicator(item)

    if verbose do
      String.pad_trailing(to_string(item.service), 30) <>
        String.pad_trailing(status_display, 12) <>
        String.pad_trailing(to_string(item.failure_count), 10) <>
        String.pad_trailing(to_string(item.success_count), 12) <>
        String.pad_trailing(to_string(item.thresholds.failure), 12) <>
        String.pad_trailing(to_string(item.thresholds.success), 12) <>
        String.pad_trailing(to_string(item.thresholds.recovery_timeout_ms), 15) <>
        format_timestamp(item.last_failure)
    else
      String.pad_trailing(to_string(item.service), 30) <>
        String.pad_trailing(status_display, 12) <>
        String.pad_trailing(to_string(item.failure_count), 10) <>
        String.pad_trailing(to_string(item.success_count), 12) <>
        health_display
    end
  end

  defp format_status(:closed), do: IO.ANSI.green() <> "CLOSED" <> IO.ANSI.reset()
  defp format_status(:open), do: IO.ANSI.red() <> "OPEN" <> IO.ANSI.reset()
  defp format_status(:half_open), do: IO.ANSI.yellow() <> "HALF-OPEN" <> IO.ANSI.reset()

  defp health_indicator(item) do
    case item.status do
      :closed ->
        if item.failure_count > 0 do
          IO.ANSI.yellow() <> "⚠ Warning" <> IO.ANSI.reset()
        else
          IO.ANSI.green() <> "✓ Healthy" <> IO.ANSI.reset()
        end

      :half_open ->
        IO.ANSI.yellow() <> "↻ Testing" <> IO.ANSI.reset()

      :open ->
        IO.ANSI.red() <> "✗ Failing" <> IO.ANSI.reset()
    end
  end

  defp format_timestamp(nil), do: "Never"

  defp format_timestamp(datetime) do
    DateTime.to_string(datetime)
  end

  defp display_summary(data) do
    closed = Enum.count(data, &(&1.status == :closed))
    open = Enum.count(data, &(&1.status == :open))
    half_open = Enum.count(data, &(&1.status == :half_open))

    Mix.shell().info("\nSummary:")
    Mix.shell().info("  Closed (Healthy): #{closed}")
    Mix.shell().info("  Half-Open (Testing): #{half_open}")
    Mix.shell().info("  Open (Failing): #{open}")
  end

  # Display as compact
  defp display_compact(data) do
    if Enum.empty?(data) do
      Mix.shell().info("No circuit breakers")
    else
      Enum.each(data, fn item ->
        status_emoji =
          case item.status do
            :closed -> "✓"
            :half_open -> "↻"
            :open -> "✗"
          end

        Mix.shell().info("#{status_emoji} #{item.service} (#{item.failure_count} failures)")
      end)
    end
  end

  # Display as JSON
  defp display_json(data, _opts) do
    json =
      data
      |> Enum.map(fn item ->
        %{
          service: item.service,
          status: item.status,
          failure_count: item.failure_count,
          success_count: item.success_count,
          last_failure:
            if(item.last_failure,
              do: DateTime.to_iso8601(item.last_failure),
              else: nil
            ),
          thresholds: item.thresholds
        }
      end)
      |> Jason.encode!(pretty: true)

    Mix.shell().info(json)
  end
end
