defmodule Mix.Tasks.Kernel.Diagnose do
  @moduledoc """
  Runs comprehensive health diagnostics on the Prismatic platform.

  ## Usage

      mix kernel.diagnose
      mix kernel.diagnose --checks build,test,dependencies
      mix kernel.diagnose --format json

  ## Options

    * `--checks` - Comma-separated list of checks to run (build, test, dependencies, performance, quality, security)
    * `--format` - Output format: table (default) or json
    * `--save` - Save results to database

  ## Examples

      # Run all checks
      mix kernel.diagnose

      # Run specific checks
      mix kernel.diagnose --checks build,test

      # Output as JSON
      mix kernel.diagnose --format json

      # Save results to database
      mix kernel.diagnose --save

  """

  use Mix.Task
  require Logger

  alias PrismaticKernel.Health.Diagnostics

  @shortdoc "Runs health diagnostics on the Prismatic platform"

  @switches [
    checks: :string,
    format: :string,
    save: :boolean
  ]

  @aliases [
    c: :checks,
    f: :format,
    s: :save
  ]

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    {opts, _} = OptionParser.parse!(args, switches: @switches, aliases: @aliases)

    # Start the application if not already started
    Mix.Task.run("app.start")

    checks = parse_checks(Map.get(opts, :checks))
    format = Map.get(opts, :format) || "table"
    save_results = Map.get(opts, :save, false)

    Mix.shell().info("Running Prismatic Kernel diagnostics...")
    Mix.shell().info("Checks: #{inspect(checks)}")

    start_time = System.monotonic_time(:millisecond)

    # Run diagnostics
    results = run_diagnostics(checks)

    duration = System.monotonic_time(:millisecond) - start_time

    # Output results
    case format do
      "json" -> output_json(results, duration)
      _ -> output_table(results, duration)
    end

    # Save to database if requested
    if save_results do
      save_diagnostic_results(results)
    end

    # Exit with appropriate code
    exit_code = determine_exit_code(results)

    if exit_code != 0 do
      Mix.shell().error("Diagnostics completed with issues (exit code: #{exit_code})")
    end

    System.at_exit(fn _ -> exit({:shutdown, exit_code}) end)
  end

  # Memory Safety: Valid diagnostic check names
  @valid_diagnostic_checks ~w(build test dependencies performance quality security)a

  defp parse_checks(nil), do: [:build, :test, :dependencies, :performance, :quality]

  defp parse_checks(checks_str) do
    checks_str
    |> String.split(",")
    |> Enum.map(&String.trim/1)
    |> Enum.map(&safe_check_atom/1)
    |> Enum.reject(&is_nil/1)
  end

  # Memory Safety: Safe check atom conversion with whitelist
  defp safe_check_atom(check) when is_binary(check) do
    normalized = String.downcase(check)

    Enum.find(@valid_diagnostic_checks, fn valid_atom ->
      Atom.to_string(valid_atom) == normalized
    end)
  end

  defp run_diagnostics(checks) do
    checks
    |> Task.async_stream(
      fn check ->
        Mix.shell().info("Running #{check} diagnostic...")

        result =
          case check do
            :build -> Diagnostics.check_build()
            :test -> Diagnostics.check_tests()
            :dependencies -> Diagnostics.check_dependencies()
            :performance -> Diagnostics.check_performance()
            :quality -> Diagnostics.check_quality()
            :security -> Diagnostics.check_security()
          end

        Mix.shell().info("✓ #{check} diagnostic completed (#{result.status})")
        result
      end,
      timeout: 60_000,
      max_concurrency: 3
    )
    |> Enum.map(fn
      {:ok, result} ->
        result

      {:exit, reason} ->
        Mix.shell().error("Diagnostic check failed: #{inspect(reason)}")
        create_error_result("unknown", "Diagnostic timed out or failed")
    end)
  end

  defp output_table(results, duration) do
    Mix.shell().info("\n" <> String.duplicate("=", 80))
    Mix.shell().info("PRISMATIC KERNEL DIAGNOSTIC RESULTS")
    Mix.shell().info(String.duplicate("=", 80))

    # Calculate overall health
    scores = Enum.map(results, & &1.score)
    avg_score = if Enum.empty?(scores), do: 0.0, else: Enum.sum(scores) / length(scores)

    overall_status =
      cond do
        avg_score >= 90.0 -> "HEALTHY"
        avg_score >= 70.0 -> "WARNING"
        avg_score >= 50.0 -> "CRITICAL"
        true -> "ERROR"
      end

    Mix.shell().info(
      "Overall Status: #{colorize_status(overall_status)} (Score: #{Float.round(avg_score, 1)})"
    )

    Mix.shell().info("Duration: #{duration}ms")
    Mix.shell().info("")

    # Output individual results
    Enum.each(results, fn result ->
      status_color = colorize_status(String.upcase(result.status))
      score_str = Float.round(result.score, 1) |> to_string() |> String.pad_leading(5)

      Mix.shell().info(
        "#{String.pad_trailing(result.diagnostic_type, 12)} | #{status_color} | #{score_str}% | #{result.component}"
      )

      # Show recommendations if any
      if map_size(result.recommendations) > 0 do
        action = Map.get(result.recommendations, :action, "")

        if action != "" do
          Mix.shell().info("  → #{action}")
        end
      end
    end)

    Mix.shell().info(String.duplicate("=", 80))
  end

  defp output_json(results, duration) do
    output = %{
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      duration_ms: duration,
      results: results,
      summary: calculate_summary(results)
    }

    Mix.shell().info(Jason.encode!(output, pretty: true))
  end

  defp calculate_summary(results) do
    scores = Enum.map(results, & &1.score)
    avg_score = if Enum.empty?(scores), do: 0.0, else: Enum.sum(scores) / length(scores)

    status_counts =
      results
      |> Enum.group_by(& &1.status)
      |> Enum.map(fn {status, list} -> {status, length(list)} end)
      |> Enum.into(%{})

    %{
      overall_score: Float.round(avg_score, 2),
      total_checks: length(results),
      status_counts: status_counts
    }
  end

  defp save_diagnosticresults(_results) do
    Mix.shell().info("Saving diagnostic results to database...")
    # In a real implementation, this would save to the database
    Mix.shell().info("✓ Results saved")
  end

  defp determine_exit_code(results) do
    critical_or_error = Enum.any?(results, &(&1.status in ["critical", "error"]))
    warnings = Enum.any?(results, &(&1.status == "warning"))

    cond do
      critical_or_error -> 2
      warnings -> 1
      true -> 0
    end
  end

  defp colorize_status(status) do
    case status do
      "HEALTHY" -> IO.ANSI.green() <> status <> IO.ANSI.reset()
      "WARNING" -> IO.ANSI.yellow() <> status <> IO.ANSI.reset()
      "CRITICAL" -> IO.ANSI.red() <> status <> IO.ANSI.reset()
      "ERROR" -> IO.ANSI.red() <> status <> IO.ANSI.reset()
      _ -> status
    end
  end

  defp create_error_result(diagnostic_type, message) do
    %{
      diagnostic_type: diagnostic_type,
      component: "system",
      status: "error",
      score: 0.0,
      details: %{error: message},
      recommendations: %{},
      executed_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp save_diagnostic_results(results) do
    path = Path.join([File.cwd!(), ".claude", "diagnostics"])
    File.mkdir_p!(path)
    filename = Path.join(path, "diagnostic-#{Date.utc_today()}.json")
    File.write!(filename, Jason.encode!(results, pretty: true))
    Mix.shell().info("Diagnostic results saved to #{filename}")
  end
end
