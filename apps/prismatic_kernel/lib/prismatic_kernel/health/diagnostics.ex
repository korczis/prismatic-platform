defmodule PrismaticKernel.Health.Diagnostics do
  @moduledoc """
  Diagnostic checks for the Prismatic Self-Healing Kernel.

  This module provides individual diagnostic functions that check various
  aspects of the Prismatic platform health. Each diagnostic returns a
  standardized result format with status, score, and recommendations.
  """

  require Logger

  @type diagnostic_result :: %{
          diagnostic_type: String.t(),
          component: String.t(),
          status: String.t(),
          score: float(),
          details: map(),
          recommendations: map(),
          executed_at: DateTime.t()
        }

  @doc """
  Checks the build health of all apps in the umbrella.
  """
  @spec check_build() :: diagnostic_result()
  def check_build do
    Logger.debug("Running build diagnostic check")

    start_time = DateTime.utc_now() |> DateTime.truncate(:second)

    try do
      # Run mix compile to check for compilation errors
      {output, exit_code} = System.cmd("mix", ["compile", "--warnings-as-errors"],
        stderr_to_stdout: true,
        cd: File.cwd!()
      )

      {status, score, details, recommendations} =
        case exit_code do
          0 ->
            {"healthy", 100.0, %{output: output}, %{}}

          _ ->
            {"error", 0.0,
             %{output: output, exit_code: exit_code},
             %{action: "Fix compilation errors", command: "mix compile"}}
        end

      %{
        diagnostic_type: "build",
        component: "umbrella",
        status: status,
        score: score,
        details: details,
        recommendations: recommendations,
        executed_at: start_time
      }
    rescue
      error ->
        create_error_result("build", "umbrella", error, start_time)
    end
  end

  @doc """
  Checks the test health by running the test suite.
  """
  @spec check_tests() :: diagnostic_result()
  def check_tests do
    Logger.debug("Running test diagnostic check")

    start_time = DateTime.utc_now() |> DateTime.truncate(:second)

    try do
      # Run mix test to check for test failures
      {output, exit_code} = System.cmd("mix", ["test", "--max-failures", "5"],
        stderr_to_stdout: true,
        cd: File.cwd!()
      )

      {status, score, details, recommendations} =
        case exit_code do
          0 ->
            # Parse test output for more details
            test_stats = parse_test_output(output)
            {"healthy", 100.0, Map.merge(%{output: output}, test_stats), %{}}

          _ ->
            test_stats = parse_test_output(output)
            failure_count = Map.get(test_stats, :failures, 0)

            score = max(0.0, 100.0 - (failure_count * 10))
            status = if score > 50.0, do: "warning", else: "critical"

            {"#{status}", score,
             Map.merge(%{output: output, exit_code: exit_code}, test_stats),
             %{action: "Fix failing tests", command: "mix test --failed"}}
        end

      %{
        diagnostic_type: "test",
        component: "umbrella",
        status: status,
        score: score,
        details: details,
        recommendations: recommendations,
        executed_at: start_time
      }
    rescue
      error ->
        create_error_result("test", "umbrella", error, start_time)
    end
  end

  @doc """
  Checks dependency health including outdated and vulnerable packages.
  """
  @spec check_dependencies() :: diagnostic_result()
  def check_dependencies do
    Logger.debug("Running dependency diagnostic check")

    start_time = DateTime.utc_now() |> DateTime.truncate(:second)

    try do
      # Check for outdated dependencies
      {outdated_output, _} = System.cmd("mix", ["hex.outdated"],
        stderr_to_stdout: true,
        cd: File.cwd!()
      )

      # Check for security vulnerabilities
      {audit_output, audit_exit_code} = System.cmd("mix", ["hex.audit"],
        stderr_to_stdout: true,
        cd: File.cwd!()
      )

      outdated_count = count_outdated_deps(outdated_output)
      vulnerabilities = parse_audit_output(audit_output)

      {status, score, recommendations} =
        cond do
          audit_exit_code != 0 and length(vulnerabilities) > 0 ->
            {"critical", 20.0, %{
              action: "Update vulnerable dependencies immediately",
              command: "mix deps.update --all"
            }}

          outdated_count > 10 ->
            {"warning", 60.0, %{
              action: "Consider updating outdated dependencies",
              command: "mix hex.outdated"
            }}

          outdated_count > 5 ->
            {"warning", 80.0, %{
              action: "Review outdated dependencies",
              command: "mix hex.outdated"
            }}

          true ->
            {"healthy", 100.0, %{}}
        end

      %{
        diagnostic_type: "dependency",
        component: "umbrella",
        status: status,
        score: score,
        details: %{
          outdated_count: outdated_count,
          vulnerabilities: vulnerabilities,
          outdated_output: outdated_output,
          audit_output: audit_output
        },
        recommendations: recommendations,
        executed_at: start_time
      }
    rescue
      error ->
        create_error_result("dependency", "umbrella", error, start_time)
    end
  end

  @doc """
  Checks system performance metrics.
  """
  @spec check_performance() :: diagnostic_result()
  def check_performance do
    Logger.debug("Running performance diagnostic check")

    start_time = DateTime.utc_now() |> DateTime.truncate(:second)

    try do
      # Get system metrics
      memory_info = get_memory_info()
      process_info = get_process_info()
      load_info = get_load_info()

      # Calculate performance score based on metrics
      {status, score, recommendations} = calculate_performance_score(
        memory_info,
        process_info,
        load_info
      )

      %{
        diagnostic_type: "performance",
        component: "system",
        status: status,
        score: score,
        details: %{
          memory: memory_info,
          processes: process_info,
          load: load_info
        },
        recommendations: recommendations,
        executed_at: start_time
      }
    rescue
      error ->
        create_error_result("performance", "system", error, start_time)
    end
  end

  @doc """
  Checks code quality using Credo and other tools.
  """
  @spec check_quality() :: diagnostic_result()
  def check_quality do
    Logger.debug("Running quality diagnostic check")

    start_time = DateTime.utc_now() |> DateTime.truncate(:second)

    try do
      # Run Credo for code quality analysis
      {credo_output, credo_exit_code} = System.cmd("mix", ["credo", "--strict"],
        stderr_to_stdout: true,
        cd: File.cwd!()
      )

      credo_issues = parse_credo_output(credo_output)

      {status, score, recommendations} =
        case {credo_exit_code, length(credo_issues)} do
          {0, 0} ->
            {"healthy", 100.0, %{}}

          {_, issue_count} when issue_count < 5 ->
            {"warning", 80.0, %{
              action: "Address code quality issues",
              command: "mix credo --strict"
            }}

          {_, issue_count} when issue_count < 15 ->
            {"warning", 60.0, %{
              action: "Address code quality issues",
              command: "mix credo --strict"
            }}

          _ ->
            {"critical", 30.0, %{
              action: "Address critical code quality issues",
              command: "mix credo --strict"
            }}
        end

      %{
        diagnostic_type: "quality",
        component: "codebase",
        status: status,
        score: score,
        details: %{
          credo_issues: credo_issues,
          credo_output: credo_output,
          exit_code: credo_exit_code
        },
        recommendations: recommendations,
        executed_at: start_time
      }
    rescue
      error ->
        create_error_result("quality", "codebase", error, start_time)
    end
  end

  @doc """
  Checks security using Sobelow and other security tools.
  """
  @spec check_security() :: diagnostic_result()
  def check_security do
    Logger.debug("Running security diagnostic check")

    start_time = DateTime.utc_now() |> DateTime.truncate(:second)

    try do
      # Run Sobelow for security analysis
      {sobelow_output, sobelow_exit_code} = System.cmd("mix", ["sobelow", "--config"],
        stderr_to_stdout: true,
        cd: File.cwd!()
      )

      security_issues = parse_sobelow_output(sobelow_output)

      {status, score, recommendations} =
        case {sobelow_exit_code, length(security_issues)} do
          {0, 0} ->
            {"healthy", 100.0, %{}}

          {_, issue_count} when issue_count < 3 ->
            {"warning", 70.0, %{
              action: "Review security findings",
              command: "mix sobelow --config"
            }}

          _ ->
            {"critical", 20.0, %{
              action: "Address security vulnerabilities immediately",
              command: "mix sobelow --config"
            }}
        end

      %{
        diagnostic_type: "security",
        component: "codebase",
        status: status,
        score: score,
        details: %{
          security_issues: security_issues,
          sobelow_output: sobelow_output,
          exit_code: sobelow_exit_code
        },
        recommendations: recommendations,
        executed_at: start_time
      }
    rescue
      error ->
        create_error_result("security", "codebase", error, start_time)
    end
  end

  ## Private Helper Functions

  defp create_error_result(diagnostic_type, component, error, timestamp) do
    %{
      diagnostic_type: diagnostic_type,
      component: component,
      status: "error",
      score: 0.0,
      details: %{error: inspect(error)},
      recommendations: %{action: "Check system configuration and try again"},
      executed_at: timestamp
    }
  end

  defp parse_test_output(output) do
    # Extract test statistics from output
    if String.contains?(output, "test") do
      %{
        tests_run: extract_number(output, ~r/(\d+) tests?/),
        failures: extract_number(output, ~r/(\d+) failures?/),
        errors: extract_number(output, ~r/(\d+) errors?/)
      }
    else
      %{}
    end
  end

  defp count_outdated_deps(output) do
    output
    |> String.split("\n")
    |> Enum.count(&String.contains?(&1, "Update available"))
  end

  defp parse_audit_output(output) do
    output
    |> String.split("\n")
    |> Enum.filter(&String.contains?(&1, "vulnerability"))
    |> Enum.map(&String.trim/1)
  end

  defp parse_credo_output(output) do
    output
    |> String.split("\n")
    |> Enum.filter(fn line ->
      String.contains?(line, "|") and String.contains?(line, ".ex")
    end)
    |> Enum.map(&String.trim/1)
  end

  defp parse_sobelow_output(output) do
    output
    |> String.split("\n")
    |> Enum.filter(&String.contains?(&1, "Confidence:"))
    |> Enum.map(&String.trim/1)
  end

  defp get_memory_info do
    memory = :erlang.memory()

    %{
      total: Keyword.get(memory, :total),
      processes: Keyword.get(memory, :processes),
      system: Keyword.get(memory, :system),
      atom: Keyword.get(memory, :atom),
      binary: Keyword.get(memory, :binary),
      ets: Keyword.get(memory, :ets)
    }
  end

  defp get_process_info do
    %{
      process_count: :erlang.system_info(:process_count),
      process_limit: :erlang.system_info(:process_limit),
      port_count: :erlang.system_info(:port_count),
      port_limit: :erlang.system_info(:port_limit)
    }
  end

  defp get_load_info do
    %{
      schedulers: :erlang.system_info(:schedulers),
      schedulers_online: :erlang.system_info(:schedulers_online),
      logical_processors: :erlang.system_info(:logical_processors),
      logical_processors_online: :erlang.system_info(:logical_processors_online)
    }
  end

  defp calculate_performance_score(memory_info, process_info, _load_info) do
    # Calculate memory usage percentage
    memory_usage = memory_info.total / (1024 * 1024 * 1024)  # Convert to GB

    # Calculate process usage percentage
    process_usage = process_info.process_count / process_info.process_limit * 100

    score =
      cond do
        memory_usage > 8.0 or process_usage > 80 ->
          {"critical", 20.0, %{
            action: "System resources critically low",
            details: "Consider scaling or optimizing resource usage"
          }}

        memory_usage > 4.0 or process_usage > 60 ->
          {"warning", 60.0, %{
            action: "Monitor system resources",
            details: "Resource usage is elevated"
          }}

        true ->
          {"healthy", 100.0, %{}}
      end

    score
  end

  defp extract_number(text, regex) do
    case Regex.run(regex, text) do
      [_, number] -> String.to_integer(number)
      _ -> 0
    end
  end
end
