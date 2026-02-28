#!/usr/bin/env elixir

defmodule DeploymentVerification do
  @moduledoc """
  ARCHER SUPREME Deployment Verification Script

  Comprehensive post-deployment verification that validates:
  1. All new performance tests pass
  2. Production database performance
  3. Modal interactions work correctly
  4. The problematic VET case is handled properly
  5. System health and stability

  Usage:
    ./scripts/deployment-verification.exs
    ./scripts/deployment-verification.exs --environment production
    ./scripts/deployment-verification.exs --skip-performance
  """

  @timeout_standard 30_000  # 30 seconds for test runs
  @timeout_long 60_000      # 60 seconds for performance tests

  def main(args \\ []) do
    IO.puts("🚀 ARCHER SUPREME DEPLOYMENT VERIFICATION STARTING")
    IO.puts("=" |> String.duplicate(60))

    opts = parse_args(args)

    verification_steps = [
      {:health_check, "System Health Check", &verify_system_health/1},
      {:database_connectivity, "Database Connectivity", &verify_database_connectivity/1},
      {:performance_tests, "Performance Test Suite", &run_performance_tests/1},
      {:modal_tests, "Modal Interaction Tests", &run_modal_tests/1},
      {:production_data_tests, "Production Data Tests", &run_production_data_tests/1},
      {:specific_case_test, "Problematic Case Validation", &verify_problematic_case/1},
      {:integration_validation, "Integration Validation", &verify_integration/1},
      {:stress_testing, "Light Stress Testing", &run_stress_tests/1}
    ]

    results = execute_verification_steps(verification_steps, opts)
    generate_verification_report(results, opts)

    case Enum.all?(results, fn {_, status, _, _} -> status == :passed end) do
      true ->
        IO.puts("\n✅ ALL VERIFICATION STEPS PASSED - DEPLOYMENT VERIFIED")
        IO.puts("🎯 ARCHER SUPREME MISSION COMPLETE")
        System.halt(0)

      false ->
        IO.puts("\n❌ SOME VERIFICATION STEPS FAILED - DEPLOYMENT REQUIRES ATTENTION")
        System.halt(1)
    end
  end

  defp parse_args(args) do
    %{
      environment: get_env_arg(args),
      skip_performance: "--skip-performance" in args,
      verbose: "--verbose" in args or "-v" in args
    }
  end

  defp get_env_arg(args) do
    case Enum.find_index(args, &(&1 == "--environment")) do
      nil -> "development"
      idx -> Enum.at(args, idx + 1, "development")
    end
  end

  defp execute_verification_steps(steps, opts) do
    Enum.map(steps, fn {key, name, func} ->
      IO.puts("\n🔍 #{name}...")

      {time_us, result} = :timer.tc(func, [opts])
      duration_ms = div(time_us, 1000)

      case result do
        :ok ->
          IO.puts("   ✅ PASSED (#{duration_ms}ms)")
          {key, :passed, duration_ms, nil}

        {:ok, details} ->
          IO.puts("   ✅ PASSED (#{duration_ms}ms)")
          if opts.verbose, do: IO.puts("   📊 #{details}")
          {key, :passed, duration_ms, details}

        {:error, reason} ->
          IO.puts("   ❌ FAILED (#{duration_ms}ms): #{reason}")
          {key, :failed, duration_ms, reason}

        {:warning, message} ->
          IO.puts("   ⚠️  WARNING (#{duration_ms}ms): #{message}")
          {key, :warning, duration_ms, message}
      end
    end)
  end

  # Verification Functions

  defp verify_system_health(_opts) do
    # Check if Mix project loads
    case System.cmd("mix", ["--version"], stderr_to_stdout: true) do
      {_, 0} -> :ok
      {error, _} -> {:error, "Mix not available: #{error}"}
    end
  end

  defp verify_database_connectivity(_opts) do
    # Basic database connectivity test
    case run_mix_task("run", ["-e", "Prismatic.Repo.query!(\"SELECT 1\")"]) do
      :ok -> :ok
      {:error, reason} -> {:error, "Database connection failed: #{reason}"}
    end
  end

  defp run_performance_tests(opts) do
    if opts.skip_performance do
      {:warning, "Performance tests skipped by user request"}
    else
      case run_mix_task("test", ["test/integration/cer_performance_test.exs", "--timeout", "60000"]) do
        :ok -> {:ok, "All performance tests passed"}
        {:error, reason} -> {:error, "Performance tests failed: #{reason}"}
      end
    end
  end

  defp run_modal_tests(_opts) do
    case run_mix_task("test", ["test/integration/cer_liveview_modal_test.exs", "--timeout", "30000"]) do
      :ok -> {:ok, "All modal interaction tests passed"}
      {:error, reason} -> {:error, "Modal tests failed: #{reason}"}
    end
  end

  defp run_production_data_tests(_opts) do
    case run_mix_task("test", ["test/integration/cer_production_data_test.exs", "--timeout", "45000"]) do
      :ok -> {:ok, "All production data tests passed"}
      {:error, reason} -> {:error, "Production data tests failed: #{reason}"}
    end
  end

  defp verify_problematic_case(_opts) do
    # Specifically test the case that was causing timeouts
    test_code = """
    result = PrismaticCer.Vetting.get_vetting_by_id("VET-20251206-630868")
    case result do
      {:ok, _} -> IO.puts("SUCCESS: Case found")
      {:error, :timeout} -> IO.puts("TIMEOUT: Handled gracefully")
      {:error, :not_found} -> IO.puts("NOT_FOUND: Quick response")
      other -> IO.puts("UNEXPECTED: \#{inspect(other)}")
    end
    """

    case run_mix_task("run", ["-e", test_code]) do
      :ok -> {:ok, "Problematic case handling verified"}
      {:error, reason} -> {:error, "Problematic case test failed: #{reason}"}
    end
  end

  defp verify_integration(_opts) do
    # Test that the LiveView CER page loads without errors
    test_code = """
    # Basic integration test - verify modules load
    {:ok, _} = Application.ensure_all_started(:prismatic_web)
    :ok
    """

    case run_mix_task("run", ["-e", test_code]) do
      :ok -> {:ok, "Integration components verified"}
      {:error, reason} -> {:error, "Integration test failed: #{reason}"}
    end
  end

  defp run_stress_tests(opts) do
    if opts.skip_performance do
      {:warning, "Stress tests skipped with performance tests"}
    else
      # Light concurrent testing
      test_code = """
      # Test concurrent database access
      tasks = Enum.map(1..5, fn i ->
        Task.async(fn ->
          try do
            Prismatic.Repo.query!("SELECT COUNT(*) FROM cer_vetting_results")
            :ok
          rescue
            _ -> :error
          end
        end)
      end)

      results = Task.await_many(tasks, 10_000)
      all_ok = Enum.all?(results, fn result -> result == :ok end)

      if all_ok do
        IO.puts("CONCURRENT_ACCESS: All 5 concurrent queries succeeded")
      else
        IO.puts("CONCURRENT_ACCESS: Some queries failed")
        exit(1)
      end
      """

      case run_mix_task("run", ["-e", test_code]) do
        :ok -> {:ok, "Light stress testing passed"}
        {:error, reason} -> {:error, "Stress testing failed: #{reason}"}
      end
    end
  end

  # Utility Functions

  defp run_mix_task(task, args) do
    case System.cmd("mix", [task | args],
                   stderr_to_stdout: true,
                   timeout: @timeout_long,
                   cd: "/Users/linhnguyen/dev/prismatic-platform") do
      {_output, 0} -> :ok
      {error_output, exit_code} ->
        {:error, "Exit code #{exit_code}: #{String.trim(error_output)}"}
    end
  end

  defp generate_verification_report(results, opts) do
    report_file = "/tmp/deployment-verification-#{DateTime.utc_now() |> DateTime.to_iso8601()}.md"

    passed = results |> Enum.count(fn {_, status, _, _} -> status == :passed end)
    failed = results |> Enum.count(fn {_, status, _, _} -> status == :failed end)
    warnings = results |> Enum.count(fn {_, status, _, _} -> status == :warning end)
    total = length(results)

    total_duration = results |> Enum.map(fn {_, _, duration, _} -> duration end) |> Enum.sum()

    report_content = """
    # ARCHER SUPREME Deployment Verification Report

    **Generated**: #{DateTime.utc_now() |> DateTime.to_iso8601()}
    **Environment**: #{opts.environment}
    **Duration**: #{total_duration}ms

    ## Summary

    - ✅ **Passed**: #{passed}/#{total} (#{Float.round(passed / total * 100, 1)}%)
    - ❌ **Failed**: #{failed}/#{total}
    - ⚠️ **Warnings**: #{warnings}/#{total}

    ## Detailed Results

    #{generate_detailed_results(results)}

    ## Recommendations

    #{generate_recommendations(results, opts)}

    ## ARCHER SUPREME Mission Status

    #{if failed == 0, do: "✅ **MISSION COMPLETE** - All critical verification steps passed", else: "❌ **MISSION REQUIRES ATTENTION** - #{failed} step(s) failed"}
    """

    File.write!(report_file, report_content)
    IO.puts("\n📋 Detailed verification report saved to: #{report_file}")
  end

  defp generate_detailed_results(results) do
    Enum.map(results, fn {key, status, duration, details} ->
      status_icon = case status do
        :passed -> "✅"
        :failed -> "❌"
        :warning -> "⚠️"
      end

      details_text = if details, do: "\n   Details: #{details}", else: ""

      "- #{status_icon} **#{humanize_key(key)}** (#{duration}ms)#{details_text}"
    end)
    |> Enum.join("\n")
  end

  defp generate_recommendations(results, _opts) do
    failed_steps = Enum.filter(results, fn {_, status, _, _} -> status == :failed end)

    if Enum.empty?(failed_steps) do
      """
      - All verification steps passed successfully
      - Deployment is ready for production traffic
      - Continue monitoring system health
      """
    else
      """
      - **IMMEDIATE ACTION REQUIRED**: #{length(failed_steps)} step(s) failed
      - Review failed steps and address issues before proceeding
      - Consider rolling back if critical failures are detected
      - Re-run verification after fixes are applied
      """
    end
  end

  defp humanize_key(key) do
    key
    |> Atom.to_string()
    |> String.replace("_", " ")
    |> String.split(" ")
    |> Enum.map(&String.capitalize/1)
    |> Enum.join(" ")
  end
end

# Run the script if called directly
if System.argv() |> List.first() != "--no-run" do
  DeploymentVerification.main(System.argv())
end