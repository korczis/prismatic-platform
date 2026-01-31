defmodule PrismaticDevtools.PreCommitOrchestrator do
  @moduledoc """
  Unified pre-commit validation framework for the Prismatic Platform.

  Orchestrates all pre-commit checks with parallel execution, early termination,
  and comprehensive reporting. Eliminates scattered hook scripts and provides
  centralized validation with performance optimization.

  Based on analysis of 370+ commits from Jan 24-31, 2026, this orchestrator
  addresses key pain points:
  - ANSI contamination (fixed via dedicated blocker)
  - Telemetry handler validation (8 fix commits)
  - Quality gate enforcement
  - Regression test enforcement
  - Module naming standardization

  ## Usage

      # In .git/hooks/pre-commit
      #!/bin/bash
      mix devtools.pre_commit.orchestrate

  ## Configuration

  Add to config.exs:

      config :prismatic_devtools, :pre_commit_orchestrator,
        parallel_workers: 4,
        timeout_ms: 30_000,
        fail_fast: true,
        report_format: :detailed

  """

  alias PrismaticDevtools.PreCommitOrchestrator.{
    AnsiContaminationCheck,
    TelemetryHandlerCheck,
    QualityGatesCheck,
    RegressionTestCheck,
    ModuleNamingCheck,
    CompilationWarningCheck
  }

  @type check_result :: {:ok, String.t()} | {:error, String.t()}
  @type check_module :: module()
  @type staged_files :: [String.t()]

  # Check definitions with priority and criticality
  @checks [
    # Critical checks (fail immediately)
    {AnsiContaminationCheck, priority: 100, critical: true},
    {CompilationWarningCheck, priority: 90, critical: true},
    {RegressionTestCheck, priority: 85, critical: true},

    # High priority checks
    {TelemetryHandlerCheck, priority: 80, critical: false},
    {QualityGatesCheck, priority: 70, critical: false},
    {ModuleNamingCheck, priority: 60, critical: false}
  ]

  @spec run_all_checks(staged_files()) :: {:ok, [check_result()]} | {:error, String.t()}
  def run_all_checks(staged_files \\ []) do
    staged_files = if Enum.empty?(staged_files), do: get_staged_files(), else: staged_files

    config = Application.get_env(:prismatic_devtools, :pre_commit_orchestrator, [])
    parallel_workers = Keyword.get(config, :parallel_workers, 4)
    timeout_ms = Keyword.get(config, :timeout_ms, 30_000)
    fail_fast = Keyword.get(config, :fail_fast, true)

    IO.puts("\n🔍 Pre-Commit Orchestrator: Running #{length(@checks)} checks...")
    IO.puts("📁 Staged files: #{length(staged_files)}")

    start_time = System.monotonic_time(:millisecond)

    # Sort checks by priority (highest first)
    sorted_checks = Enum.sort_by(@checks, fn {_, opts} -> opts[:priority] end, :desc)

    # Run checks with parallel execution and fail-fast for critical checks
    results = if fail_fast do
      run_with_fail_fast(sorted_checks, staged_files, parallel_workers, timeout_ms)
    else
      run_all_parallel(sorted_checks, staged_files, parallel_workers, timeout_ms)
    end

    end_time = System.monotonic_time(:millisecond)
    duration_ms = end_time - start_time

    # Generate comprehensive report
    generate_report(results, duration_ms, staged_files)
  end

  @spec run_with_fail_fast([{check_module(), Keyword.t()}], staged_files(), pos_integer(), pos_integer())
        :: {:ok, [check_result()]} | {:error, String.t()}
  defp run_with_fail_fast(checks, staged_files, workers, timeout_ms) do
    # First run all critical checks sequentially
    critical_checks = Enum.filter(checks, fn {_, opts} -> opts[:critical] end)
    non_critical_checks = Enum.reject(checks, fn {_, opts} -> opts[:critical] end)

    case run_critical_checks(critical_checks, staged_files, timeout_ms) do
      {:ok, critical_results} ->
        # If critical checks pass, run non-critical in parallel
        case run_parallel_checks(non_critical_checks, staged_files, workers, timeout_ms) do
          {:ok, non_critical_results} ->
            {:ok, critical_results ++ non_critical_results}

          {:error, _} = error ->
            error
        end

      {:error, _} = error ->
        error
    end
  end

  @spec run_critical_checks([{check_module(), Keyword.t()}], staged_files(), pos_integer())
        :: {:ok, [check_result()]} | {:error, String.t()}
  defp run_critical_checks(critical_checks, staged_files, timeout_ms) do
    IO.puts("🚨 Running #{length(critical_checks)} critical checks (fail-fast)...")

    results =
      Enum.map(critical_checks, fn {check_module, opts} ->
        IO.write("  ⏳ #{format_check_name(check_module)}... ")

        result = Task.async(fn -> check_module.run(staged_files) end)
        |> Task.await(timeout_ms)

        case result do
          {:ok, message} ->
            IO.puts("✅ #{message}")
            {:ok, {check_module, message}}

          {:error, error} ->
            IO.puts("❌ #{error}")
            {:error, {check_module, error}}
        end
      end)

    # Check if any critical checks failed
    errors = Enum.filter(results, fn
      {:error, _} -> true
      _ -> false
    end)

    if Enum.empty?(errors) do
      {:ok, Enum.map(results, fn {:ok, result} -> result end)}
    else
      first_error = hd(errors)
      {:error, "Critical check failed: #{inspect(first_error)}"}
    end
  end

  @spec run_parallel_checks([{check_module(), Keyword.t()}], staged_files(), pos_integer(), pos_integer())
        :: {:ok, [check_result()]} | {:error, String.t()}
  defp run_parallel_checks(checks, staged_files, workers, timeout_ms) do
    IO.puts("🔄 Running #{length(checks)} checks in parallel (#{workers} workers)...")

    tasks =
      checks
      |> Enum.map(fn {check_module, _opts} ->
        Task.async(fn ->
          result = check_module.run(staged_files)
          {check_module, result}
        end)
      end)

    results = Task.await_many(tasks, timeout_ms)

    # Check for failures
    failures = Enum.filter(results, fn
      {_, {:error, _}} -> true
      _ -> false
    end)

    if Enum.empty?(failures) do
      successful_results =
        Enum.map(results, fn {check_module, {:ok, message}} ->
          {check_module, message}
        end)

      {:ok, successful_results}
    else
      failure_messages =
        Enum.map(failures, fn {check_module, {:error, error}} ->
          "#{format_check_name(check_module)}: #{error}"
        end)

      {:error, "Multiple check failures:\n" <> Enum.join(failure_messages, "\n")}
    end
  end

  @spec run_all_parallel([{check_module(), Keyword.t()}], staged_files(), pos_integer(), pos_integer())
        :: {:ok, [check_result()]} | {:error, String.t()}
  defp run_all_parallel(checks, staged_files, workers, timeout_ms) do
    IO.puts("🔄 Running all #{length(checks)} checks in parallel...")
    run_parallel_checks(checks, staged_files, workers, timeout_ms)
  end

  @spec generate_report([{check_module(), String.t()}], non_neg_integer(), staged_files())
        :: {:ok, [check_result()]} | {:error, String.t()}
  defp generate_report(results, duration_ms, staged_files) do
    case results do
      {:ok, successful_results} ->
        IO.puts("\n✅ All pre-commit checks passed!")
        IO.puts("⏱️  Total duration: #{duration_ms}ms")
        IO.puts("📊 Checks completed: #{length(successful_results)}")
        IO.puts("📁 Files validated: #{length(staged_files)}")

        if length(staged_files) > 0 do
          IO.puts("\n📋 Check results:")
          Enum.each(successful_results, fn {check_module, message} ->
            IO.puts("   ✓ #{format_check_name(check_module)}: #{message}")
          end)
        end

        {:ok, successful_results}

      {:error, error_message} ->
        IO.puts("\n❌ Pre-commit checks FAILED!")
        IO.puts("⏱️  Duration before failure: #{duration_ms}ms")
        IO.puts("🚫 Error: #{error_message}")
        IO.puts("\n💡 Fix the issues above and try again.")
        {:error, error_message}
    end
  end

  @spec get_staged_files() :: [String.t()]
  defp get_staged_files do
    {output, 0} = System.cmd("git", ["diff", "--cached", "--name-only"])

    output
    |> String.trim()
    |> String.split("\n", trim: true)
  end

  @spec format_check_name(check_module()) :: String.t()
  defp format_check_name(check_module) do
    check_module
    |> Module.split()
    |> List.last()
    |> String.replace("Check", "")
    |> String.replace(~r/([A-Z])/, " \\1")
    |> String.trim()
  end
end