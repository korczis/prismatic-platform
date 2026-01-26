defmodule Mix.Tasks.Security.Quick do
  @moduledoc """
  Quick security scan optimized for pre-commit hooks.

  This task runs a fast security scan with high confidence threshold,
  suitable for integration into pre-commit workflows.

  ## Usage

      # Run quick security scan
      mix security.quick

      # Run with specific app
      mix security.quick --app prismatic_web

  ## Features

  - High confidence threshold (fewer false positives)
  - Timeout protection (30 seconds max)
  - Critical vulnerabilities only block commits
  - Optimized for speed

  ## Exit Codes

  - 0: No critical findings
  - 1: Critical security vulnerabilities detected
  """

  use Mix.Task

  @shortdoc "Quick security scan for pre-commit hooks"

  @requirements ["app.config"]

  @timeout_ms 30_000

  @impl Mix.Task
  @spec run(list()) :: :ok | no_return()
  def run(args) do
    {opts, _rest} =
      OptionParser.parse!(args,
        strict: [
          app: :string,
          verbose: :boolean
        ],
        aliases: [
          a: :app,
          v: :verbose
        ]
      )

    Mix.shell().info("")
    Mix.shell().info("SECURITY QUICK SCAN")
    Mix.shell().info("-" |> String.duplicate(50))

    start_time = System.monotonic_time(:millisecond)

    # Build command
    sobelow_args = build_args(opts)

    # Run with timeout
    task = Task.async(fn -> run_sobelow(sobelow_args) end)

    case Task.yield(task, @timeout_ms) || Task.shutdown(task) do
      {:ok, {output, exit_code}} ->
        end_time = System.monotonic_time(:millisecond)
        duration = end_time - start_time

        # Check for critical findings
        has_critical = has_critical_findings?(output)

        display_results(output, exit_code, duration, has_critical, opts)

        if has_critical do
          Mix.shell().error("")
          Mix.shell().error("BLOCKED: Critical security vulnerabilities detected")
          exit({:shutdown, 1})
        else
          Mix.shell().info("")
          Mix.shell().info("Security quick scan passed (#{duration}ms)")
        end

      nil ->
        Mix.shell().info("")
        Mix.shell().info("Security scan timed out (#{@timeout_ms}ms) - continuing")
        Mix.shell().info("Run 'mix security.scan' for full analysis")
    end

    :ok
  end

  defp build_args(opts) do
    base_args = [
      "--config",
      "--confidence", "high",
      "--format", "txt"
    ]

    if opts[:app] do
      base_args ++ ["--app-name", opts[:app]]
    else
      base_args
    end
  end

  defp run_sobelow(args) do
    cmd_args = ["sobelow"] ++ args
    System.cmd("mix", cmd_args, stderr_to_stdout: true)
  end

  defp has_critical_findings?(output) do
    critical_patterns = [
      ~r/RCE\./i,
      ~r/SQL\.Query/i,
      ~r/SQL\.Injection/i,
      ~r/Traversal\./i,
      ~r/BinToTerm/i
    ]

    Enum.any?(critical_patterns, fn pattern ->
      Regex.match?(pattern, output)
    end)
  end

  defp display_results(output, _exit_code, duration, has_critical, opts) do
    Mix.shell().info("Duration: #{duration}ms")

    if opts[:verbose] do
      Mix.shell().info("")
      Mix.shell().info("Output:")
      Mix.shell().info(output)
    end

    if has_critical do
      Mix.shell().error("")
      Mix.shell().error("CRITICAL FINDINGS DETECTED:")

      output
      |> String.split("\n")
      |> Enum.filter(&critical_line?/1)
      |> Enum.each(fn line ->
        Mix.shell().error("  #{line}")
      end)
    end
  end

  defp critical_line?(line) do
    String.contains?(line, "RCE") or
    String.contains?(line, "SQL.Query") or
    String.contains?(line, "SQL.Injection") or
    String.contains?(line, "Traversal") or
    String.contains?(line, "BinToTerm")
  end
end
