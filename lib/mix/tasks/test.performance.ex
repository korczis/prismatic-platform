defmodule Mix.Tasks.Test.Performance do
  @shortdoc "M5M Test Performance Optimization and Execution"

  @moduledoc """
  Advanced test performance optimization and execution with M5M discipline compliance.

  ## Usage

      # Run optimized test suite with all categories
      mix test.performance

      # Run specific test category with optimization
      mix test.performance --category unit

      # Run with performance monitoring
      mix test.performance --monitor --report

      # Run parallel categories (experimental)
      mix test.performance --parallel

      # Generate performance report only
      mix test.performance --report-only

      # Run with custom configuration
      mix test.performance --config test_optimized

  ## M5M Compliance Features

  - Automatic test categorization and optimization
  - Real-time performance monitoring
  - Memory and CPU efficiency tracking
  - Automatic optimization recommendations
  - <3-minute complete suite execution target
  - <5-minute individual category limits

  ## Test Categories

  - **unit**: Fast unit tests with minimal setup (target: <60s)
  - **integration**: Integration tests with database (target: <120s)
  - **property**: Property-based tests (target: <180s)
  - **e2e**: End-to-end tests (target: <300s)

  ## Performance Targets

  - Complete test suite: <3 minutes
  - Individual categories: <5 minutes
  - Memory usage: <2GB peak
  - CPU efficiency: >80%
  """

  use Mix.Task

  alias Prismatic.TestPerformance

  @preferred_cli_env :test

  @switches [
    category: :string,
    monitor: :boolean,
    report: :boolean,
    parallel: :boolean,
    report_only: :boolean,
    config: :string,
    verbose: :boolean,
    timeout: :integer,
    help: :boolean
  ]

  @aliases [
    c: :category,
    m: :monitor,
    r: :report,
    p: :parallel,
    v: :verbose,
    h: :help
  ]

  def run(args) do
    {opts, _remaining_args, _errors} = OptionParser.parse(args, switches: @switches, aliases: @aliases)

    if opts[:help] do
      print_help()
      return
    end

    # Set test environment
    Mix.env(:test)

    # Load optimized configuration if specified
    config_file = opts[:config] || "test_optimized"
    load_optimized_config(config_file)

    # Start applications if not already started
    ensure_applications_started()

    # Start performance monitoring
    {:ok, _pid} = TestPerformance.start_link()

    cond do
      opts[:report_only] ->
        generate_performance_report(opts)

      true ->
        run_optimized_tests(opts)
    end
  end

  defp print_help do
    IO.puts(@moduledoc)
  end

  defp load_optimized_config(config_file) do
    config_path = "config/#{config_file}.exs"

    if File.exists?(config_path) do
      Mix.shell().info("Loading optimized test configuration: #{config_path}")
      Config.Reader.read!(config_path)
      |> Application.put_all_env()
    else
      Mix.shell().info("Optimized config file not found: #{config_path}, using default test config")
    end
  end

  defp ensure_applications_started do
    # Start required applications for testing
    {:ok, _} = Application.ensure_all_started(:ex_unit)
    {:ok, _} = Application.ensure_all_started(:ecto_sql)
    {:ok, _} = Application.ensure_all_started(:postgrex)

    # Start the main application
    case Application.ensure_all_started(:prismatic) do
      {:ok, _} -> :ok
      {:error, {:already_started, :prismatic}} -> :ok
      {:error, reason} ->
        Mix.shell().error("Failed to start application: #{inspect(reason)}")
        exit(1)
    end
  end

  defp run_optimized_tests(opts) do
    Mix.shell().info("🚀 Starting M5M Test Performance Optimization")
    start_time = System.monotonic_time(:millisecond)

    # Configure performance monitoring
    if opts[:monitor] do
      start_performance_monitoring()
    end

    # Execute tests based on options
    result = cond do
      opts[:category] ->
        category = String.to_existing_atom(opts[:category])
        run_category_tests(category, opts)

      opts[:parallel] ->
        run_parallel_test_suite(opts)

      true ->
        run_sequential_test_suite(opts)
    end

    total_duration = System.monotonic_time(:millisecond) - start_time

    # Generate report if requested
    if opts[:report] do
      generate_performance_report(opts, %{
        total_duration: total_duration,
        test_results: result
      })
    end

    # Check M5M compliance
    check_m5m_compliance(total_duration, result, opts)

    Mix.shell().info("✅ M5M Test Optimization completed in #{total_duration}ms")
  end

  defp run_category_tests(category, opts) do
    Mix.shell().info("🎯 Running optimized tests for category: #{category}")

    # Configure ExUnit for this category
    case TestPerformance.configure_exunit_for_category(category) do
      {:ok, config} ->
        Mix.shell().info("ExUnit configured: max_cases=#{config.max_cases}, timeout=#{config.timeout}ms")

      {:error, reason} ->
        Mix.shell().error("Failed to configure ExUnit for #{category}: #{inspect(reason)}")
        exit(1)
    end

    # Get test patterns for this category
    test_files = get_test_files_for_category(category)

    if Enum.empty?(test_files) do
      Mix.shell().info("No test files found for category: #{category}")
      %{category => %{duration: 0, files: 0, success: true}}
    else
      Mix.shell().info("Running #{length(test_files)} test files for #{category}")

      # Execute tests
      start_time = System.monotonic_time(:millisecond)
      test_result = run_tests(test_files, opts)
      duration = System.monotonic_time(:millisecond) - start_time

      %{category => %{
        duration: duration,
        files: length(test_files),
        success: test_result.exit_code == 0,
        details: test_result
      }}
    end
  end

  defp run_parallel_test_suite(opts) do
    Mix.shell().info("⚡ Running parallel test suite (experimental)")

    categories = [:unit, :integration, :property, :e2e]

    # Run categories in parallel
    results = categories
    |> Task.async_stream(fn category ->
      {category, run_category_tests(category, opts)}
    end, max_concurrency: 2, timeout: 600_000)
    |> Enum.reduce(%{}, fn {:ok, {category, result}}, acc ->
      Map.put(acc, category, result[category])
    end)

    Mix.shell().info("Parallel execution completed for #{length(categories)} categories")
    results
  end

  defp run_sequential_test_suite(opts) do
    Mix.shell().info("📋 Running sequential test suite")

    categories = [:unit, :integration, :property, :e2e]

    Enum.reduce(categories, %{}, fn category, acc ->
      result = run_category_tests(category, opts)
      Map.merge(acc, result)
    end)
  end

  defp get_test_files_for_category(category) do
    patterns = %{
      unit: {"test/**/*_test.exs", ["test/integration/**/*", "test/e2e/**/*", "test/property/**/*"]},
      integration: {"test/integration/**/*_test.exs", []},
      property: {"test/property/**/*_test.exs", []},
      e2e: {"test/e2e/**/*_test.exs", []}
    }

    case Map.get(patterns, category) do
      {include_pattern, exclude_patterns} ->
        all_files = Path.wildcard(include_pattern)

        Enum.filter(all_files, fn file ->
          not Enum.any?(exclude_patterns, fn exclude_pattern ->
            String.contains?(file, exclude_pattern)
          end)
        end)

      nil ->
        Mix.shell().error("Unknown test category: #{category}")
        []
    end
  end

  defp run_tests(test_files, opts) do
    timeout = opts[:timeout] || 300_000  # 5 minutes default

    # Prepare test arguments
    test_args = [
      "--max-cases", "#{get_max_cases(length(test_files))}",
      "--timeout", "#{timeout}",
      "--formatter", "ExUnit.CLIFormatter"
    ] ++ test_files

    if opts[:verbose] do
      Mix.shell().info("Running: mix test #{Enum.join(test_args, " ")}")
    end

    # Execute tests
    {output, exit_code} = System.cmd(
      System.find_executable("mix"),
      ["test" | test_args],
      env: [{"MIX_ENV", "test"}],
      stderr_to_stdout: true,
      into: IO.stream(:stdio, :line)
    )

    %{
      exit_code: exit_code,
      output: output,
      test_count: length(test_files)
    }
  end

  defp get_max_cases(test_file_count) do
    # Dynamic max_cases based on test file count and available CPUs
    base_cases = System.schedulers_online() * 2
    adjusted_cases = min(base_cases, test_file_count)
    max(adjusted_cases, 1)
  end

  defp start_performance_monitoring do
    Mix.shell().info("📊 Starting performance monitoring")

    # Start telemetry monitoring
    :telemetry.attach(
      "test-performance-monitor",
      [:prismatic, :test, :performance],
      &handle_telemetry_event/4,
      %{}
    )

    # Schedule periodic memory/CPU checks
    spawn(fn ->
      monitor_system_resources()
    end)
  end

  defp handle_telemetry_event(event, measurements, metadata, _config) do
    IO.puts("Telemetry: #{inspect(event)} - #{inspect(measurements)} - #{inspect(metadata)}")
  end

  defp monitor_system_resources do
    Process.sleep(10_000)  # Check every 10 seconds

    memory_mb = :erlang.memory(:total) / (1024 * 1024)
    cpu_usage = try do
      :cpu_sup.util() |> Enum.sum() |> Kernel./(100)
    rescue
      _ -> 0.0
    end

    if memory_mb > 1500 do  # 1.5GB warning threshold
      Mix.shell().info("⚠️  High memory usage: #{Float.round(memory_mb, 1)}MB")
    end

    if cpu_usage > 0.9 do  # 90% CPU warning
      Mix.shell().info("⚠️  High CPU usage: #{Float.round(cpu_usage * 100, 1)}%")
    end

    monitor_system_resources()
  end

  defp generate_performance_report(opts, results \\ %{}) do
    Mix.shell().info("📊 Generating M5M Performance Report")

    report = TestPerformance.generate_performance_report()

    # Enhanced report with test results if available
    enhanced_report = if Map.has_key?(results, :test_results) do
      Map.merge(report, %{
        test_execution_results: results.test_results,
        total_execution_time: results.total_duration
      })
    else
      report
    end

    # Output report
    print_performance_report(enhanced_report, opts)

    # Save report to file if requested
    if opts[:report] do
      save_performance_report(enhanced_report)
    end
  end

  defp print_performance_report(report, opts) do
    Mix.shell().info("""

    ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    🎯 M5M TEST PERFORMANCE REPORT
    ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

    📊 M5M Compliance Targets:
       • Test Suite Duration: #{report.m5m_compliance.target_suite_time_ms}ms (3 minutes)
       • Category Duration: #{report.m5m_compliance.target_category_time_ms}ms (5 minutes)
       • Memory Limit: #{Float.round(report.m5m_compliance.memory_limit_bytes / 1_000_000, 0)}MB
       • CPU Efficiency: #{report.m5m_compliance.cpu_efficiency_target * 100}%

    ⚡ Current Performance:
    #{format_performance_metrics(report.current_performance)}

    💡 Optimization Opportunities:
    #{format_optimization_opportunities(report.optimization_opportunities)}

    📈 Recommendations:
    #{format_recommendations(report.recommendations)}

    ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    """)

    if opts[:verbose] do
      Mix.shell().info("\n🔍 Detailed Report:")
      IO.inspect(report, pretty: true, limit: :infinity)
    end
  end

  defp format_performance_metrics(metrics) do
    optimizations = metrics.optimizations_applied || []

    optimizations
    |> Enum.map(fn {category, optimization} ->
      "       • #{category}: #{optimization.optimization}"
    end)
    |> Enum.join("\n")
  end

  defp format_optimization_opportunities(opportunities) when is_list(opportunities) do
    if Enum.empty?(opportunities) do
      "       • No immediate optimization opportunities identified"
    else
      opportunities
      |> Enum.map(fn opportunity ->
        "       • #{opportunity}"
      end)
      |> Enum.join("\n")
    end
  end

  defp format_optimization_opportunities(_), do: "       • Analysis in progress"

  defp format_recommendations(recommendations) when is_list(recommendations) do
    if Enum.empty?(recommendations) do
      "       • Performance is within acceptable parameters"
    else
      recommendations
      |> Enum.map(fn recommendation ->
        "       • #{recommendation}"
      end)
      |> Enum.join("\n")
    end
  end

  defp format_recommendations(_), do: "       • Analysis in progress"

  defp save_performance_report(report) do
    timestamp = DateTime.utc_now() |> DateTime.to_iso8601(:basic)
    filename = "test_performance_report_#{timestamp}.json"
    filepath = Path.join(["reports", filename])

    # Ensure reports directory exists
    File.mkdir_p!("reports")

    # Write report
    case Jason.encode(report, pretty: true) do
      {:ok, json} ->
        File.write!(filepath, json)
        Mix.shell().info("📄 Performance report saved to: #{filepath}")

      {:error, reason} ->
        Mix.shell().error("Failed to save performance report: #{inspect(reason)}")
    end
  end

  defp check_m5m_compliance(total_duration, results, opts) do
    target_duration = 180_000  # 3 minutes

    compliance_status = if total_duration <= target_duration do
      "✅ M5M COMPLIANT"
    else
      "❌ M5M NON-COMPLIANT"
    end

    Mix.shell().info("""

    🎯 M5M COMPLIANCE CHECK
    ━━━━━━━━━━━━━━━━━━━━━━━━
    Total Duration: #{total_duration}ms
    Target Duration: #{target_duration}ms
    Status: #{compliance_status}

    Category Compliance:
    #{format_category_compliance(results)}
    """)

    if total_duration > target_duration and not opts[:ignore_compliance] do
      Mix.shell().error("❌ Test suite exceeds M5M 5-minute limit. Consider optimization.")

      # Provide specific recommendations
      suggest_optimizations(total_duration, results)
    end
  end

  defp format_category_compliance(results) do
    target_category_duration = 300_000  # 5 minutes

    results
    |> Enum.map(fn {category, result} ->
      duration = result[:duration] || 0
      status = if duration <= target_category_duration, do: "✅", else: "❌"
      "    #{category}: #{duration}ms #{status}"
    end)
    |> Enum.join("\n")
  end

  defp suggest_optimizations(total_duration, results) do
    Mix.shell().info("""

    💡 M5M OPTIMIZATION SUGGESTIONS:

    1. 🔄 Enable parallel test execution:
       mix test.performance --parallel

    2. 🎯 Focus on specific categories:
       mix test.performance --category unit

    3. ⚡ Use optimized configuration:
       mix test.performance --config test_optimized

    4. 📊 Enable monitoring for detailed analysis:
       mix test.performance --monitor --report

    5. 🔧 Consider test infrastructure improvements:
       • Increase database pool sizes
       • Enable more aggressive parallelization
       • Optimize test data setup/teardown
    """)
  end
end
