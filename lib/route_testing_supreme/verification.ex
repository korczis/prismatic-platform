defmodule RouteTestingSupreme.Verification do
  @moduledoc """
  Verification module pro ARCHER SUPREME route testing enforcement.
  Verifikuje funkčnost všech route testů.
  """

  require Logger

  def verify_comprehensive do
    Logger.info("🔍 Verifying comprehensive route testing...")

    verification_results = %{
      timestamp: DateTime.utc_now(),
      test_execution: execute_route_tests(),
      coverage_verification: verify_coverage(),
      security_checks: verify_security(),
      performance_checks: verify_performance(),
      overall_status: :pending
    }

    # Calculate overall status
    overall_status = calculate_overall_status(verification_results)
    verification_results = %{verification_results | overall_status: overall_status}

    # Save verification results
    File.mkdir_p!("tmp/route_testing_supreme")
    File.write!(
      "tmp/route_testing_supreme/verification.json",
      Jason.encode!(verification_results, pretty: true)
    )

    case overall_status do
      :passed ->
        Logger.info("✅ Comprehensive verification PASSED")
        :ok

      :failed ->
        Logger.error("❌ Comprehensive verification FAILED")
        {:error, :verification_failed}

      :partial ->
        Logger.warning("⚠️ Comprehensive verification PARTIAL")
        {:error, :verification_partial}
    end
  end

  defp execute_route_tests do
    Logger.info("🧪 Executing route tests...")

    # Run different categories of tests
    results = %{
      unit_tests: run_test_category("test/unit"),
      integration_tests: run_test_category("test/integration"),
      ui_tests: run_test_category("test/ui"),
      generated_tests: run_generated_tests()
    }

    # Calculate summary
    total_passed = results |> Map.values() |> Enum.map(&(&1.passed)) |> Enum.sum()
    total_failed = results |> Map.values() |> Enum.map(&(&1.failed)) |> Enum.sum()
    total_tests = total_passed + total_failed

    Map.put(results, :summary, %{
      total: total_tests,
      passed: total_passed,
      failed: total_failed,
      success_rate: if(total_tests > 0, do: total_passed / total_tests * 100, else: 0)
    })
  end

  defp run_test_category(test_dir) do
    if File.exists?(test_dir) do
      # Run tests in this category
      {output, exit_code} = System.cmd("mix", ["test", test_dir], stderr_to_stdout: true)

      # Parse output for results
      parse_test_output(output, exit_code)
    else
      Logger.warning("⚠️ Test directory #{test_dir} does not exist")
      %{passed: 0, failed: 0, skipped: 0, status: :no_tests}
    end
  rescue
    error ->
      Logger.error("❌ Error running tests in #{test_dir}: #{inspect(error)}")
      %{passed: 0, failed: 0, skipped: 0, status: :error}
  end

  defp run_generated_tests do
    Logger.info("🎯 Running generated route tests...")

    # Find generated test files using GitTrees O(1) pattern
    {:ok, all_test_files} = PrismaticCore.GitTrees.list_files("test", extension: ".exs")

    generated_files = all_test_files
    |> Enum.filter(fn file ->
      String.contains?(file, "_generated_") or
      String.contains?(file, "test/integration/api/") and String.ends_with?(file, "_integration_test.exs") or
      String.contains?(file, "test/ui/pages/") and String.ends_with?(file, "_ui_test.exs")
    end)

    if generated_files != [] do
      # Run generated tests specifically
      {output, exit_code} = System.cmd("mix", ["test"] ++ generated_files, stderr_to_stdout: true)

      parse_test_output(output, exit_code)
    else
      Logger.warning("⚠️ No generated test files found")
      %{passed: 0, failed: 0, skipped: 0, status: :no_generated_tests}
    end
  rescue
    error ->
      Logger.error("❌ Error running generated tests: #{inspect(error)}")
      %{passed: 0, failed: 0, skipped: 0, status: :error}
  end

  defp parse_test_output(output, exit_code) do
    # Parse mix test output to extract results
    lines = String.split(output, "\n")

    # Look for summary line like: "3 tests, 0 failures"
    summary_line = Enum.find(lines, &String.contains?(&1, "test"))

    if summary_line do
      parse_summary_line(summary_line, exit_code)
    else
      # Fallback parsing
      %{
        passed: if(exit_code == 0, do: 1, else: 0),
        failed: if(exit_code != 0, do: 1, else: 0),
        skipped: 0,
        status: if(exit_code == 0, do: :passed, else: :failed),
        output: output
      }
    end
  end

  defp parse_summary_line(summary_line, exit_code) do
    # Parse lines like: "15 tests, 2 failures, 1 skipped"
    test_count = extract_number_before(summary_line, "test")
    failure_count = extract_number_before(summary_line, "failure") || 0
    skip_count = extract_number_before(summary_line, "skipped") || 0

    passed_count = test_count - failure_count - skip_count

    %{
      passed: max(passed_count, 0),
      failed: failure_count,
      skipped: skip_count,
      status: if(exit_code == 0, do: :passed, else: :failed)
    }
  end

  defp extract_number_before(text, word) do
    # Extract number before a word, e.g., "15 tests" -> 15
    case Regex.run(~r/(\d+)\s+#{word}/, text) do
      [_, number] -> String.to_integer(number)
      _ -> nil
    end
  end

  defp verify_coverage do
    Logger.info("📊 Verifying test coverage...")

    # Calculate route coverage
    total_routes = 644  # From our discovery
    tested_routes = count_tested_routes()
    coverage_percent = tested_routes / total_routes * 100

    critical_routes = get_critical_routes()
    critical_tested = count_critical_tested_routes(critical_routes)
    critical_coverage = if critical_routes != [] do
      critical_tested / length(critical_routes) * 100
    else
      100
    end

    %{
      total_routes: total_routes,
      tested_routes: tested_routes,
      coverage_percent: coverage_percent,
      critical_routes: length(critical_routes),
      critical_tested: critical_tested,
      critical_coverage: critical_coverage,
      meets_requirements: coverage_percent >= 95 and critical_coverage >= 100
    }
  end

  defp count_tested_routes do
    # Count routes that have tests using GitTrees O(1) pattern
    {:ok, test_files} = PrismaticCore.GitTrees.list_files("test", extension: ".exs")
    route_test_files = Enum.filter(test_files, fn file ->
      content = File.read!(file)
      String.contains?(content, "live(conn,") or
      String.contains?(content, "get(conn,") or
      String.contains?(content, "post(conn,")
    end)

    # Estimate based on test files (simplified)
    length(route_test_files) * 5  # Assume 5 routes per test file on average
  end

  defp get_critical_routes do
    RouteTestingSupreme.critical_routes()
  end

  defp count_critical_tested_routes(critical_routes) do
    # Check if critical routes have tests using GitTrees O(1) pattern
    {:ok, test_files} = PrismaticCore.GitTrees.list_files("test", extension: ".exs")

    critical_with_tests = Enum.filter(critical_routes, fn route ->
      Enum.any?(test_files, fn file ->
        content = File.read!(file)
        String.contains?(content, route)
      end)
    end)

    length(critical_with_tests)
  end

  defp verify_security do
    Logger.info("🛡️ Verifying security tests...")

    # Find security test files using GitTrees O(1) pattern
    {:ok, all_test_files} = PrismaticCore.GitTrees.list_files("test", extension: ".exs")
    security_tests = Enum.filter(all_test_files, fn file ->
      String.contains?(file, "security")
    end)

    security_results = if security_tests != [] do
      run_test_category("test/security")
    else
      %{passed: 0, failed: 0, status: :no_security_tests}
    end

    # Check for security test patterns in other test files
    files_with_security = Enum.count(all_test_files, fn file ->
      content = File.read!(file)
      String.contains?(content, "@tag :security") or
      String.contains?(content, "SQL injection") or
      String.contains?(content, "XSS") or
      String.contains?(content, "malicious")
    end)

    %{
      dedicated_security_tests: length(security_tests),
      files_with_security_tests: files_with_security,
      security_test_results: security_results,
      has_adequate_security: files_with_security >= 10  # At least 10 files with security tests
    }
  end

  defp verify_performance do
    Logger.info("⚡ Verifying performance tests...")

    # Find performance test files using GitTrees O(1) pattern
    {:ok, all_test_files} = PrismaticCore.GitTrees.list_files("test", extension: ".exs")
    performance_tests = Enum.filter(all_test_files, fn file ->
      String.contains?(file, "performance")
    end)

    performance_results = if performance_tests != [] do
      run_test_category("test/performance")
    else
      %{passed: 0, failed: 0, status: :no_performance_tests}
    end

    # Check for performance test patterns
    files_with_performance = Enum.count(all_test_files, fn file ->
      content = File.read!(file)
      String.contains?(content, "@tag :performance") or
      String.contains?(content, ":timer.tc") or
      String.contains?(content, "SLA") or
      String.contains?(content, "response time")
    end)

    %{
      dedicated_performance_tests: length(performance_tests),
      files_with_performance_tests: files_with_performance,
      performance_test_results: performance_results,
      has_adequate_performance: files_with_performance >= 5  # At least 5 files with performance tests
    }
  end

  defp calculate_overall_status(verification_results) do
    # Determine overall verification status
    test_success = verification_results.test_execution.summary.success_rate >= 90
    coverage_success = verification_results.coverage_verification.meets_requirements
    security_adequate = verification_results.security_checks.has_adequate_security
    performance_adequate = verification_results.performance_checks.has_adequate_performance

    cond do
      test_success and coverage_success and security_adequate and performance_adequate ->
        :passed

      test_success and coverage_success ->
        :partial

      true ->
        :failed
    end
  end
end
