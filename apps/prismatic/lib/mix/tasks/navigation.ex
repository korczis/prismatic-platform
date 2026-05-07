defmodule Mix.Tasks.Navigation do
  @shortdoc "Supreme Navigation Link Testing Suite"

  @moduledoc """
  Supreme Navigation Link Testing Suite

  Comprehensive testing of all navigation links across the Prismatic Platform.

  ## Usage

      # Run full navigation test suite
      mix navigation

      # Run smoke tests only (pre-commit)
      mix navigation.smoke

      # Run performance validation
      mix navigation.performance

      # Run specific system tests
      mix navigation.zola
      mix navigation.liveview
      mix navigation.external

      # Performance gate (CI/CD integration)
      mix navigation.performance.gate

  ## Options

      --parallel         Run tests in parallel (default: true)
      --strict           Fail on performance violations (default: true)
      --timeout          Test timeout in milliseconds (default: 300000)
      --report           Generate detailed report (default: true)
      --systems          Comma-separated systems to test (zola,liveview,external)

  ## Examples

      # Pre-commit smoke test
      mix navigation.smoke --timeout 30000

      # Production deployment validation
      mix navigation --systems external --strict

      # Performance regression analysis
      mix navigation.performance --report

  ## CI/CD Integration

  This task is designed for GitLab CI/CD pipeline integration:

      navigation:test:
        stage: test
        script:
          - mix navigation --parallel --strict
        artifacts:
          reports:
            junit: navigation-test-results.xml

  """

  use Mix.Task

  @compile {:no_warn_undefined, PrismaticWeb.Navigation.SupremeTestCoordinator}

  alias PrismaticWeb.Navigation.SupremeTestCoordinator

  @switches [
    parallel: :boolean,
    strict: :boolean,
    timeout: :integer,
    report: :boolean,
    systems: :string,
    help: :boolean
  ]

  @aliases [
    p: :parallel,
    s: :strict,
    t: :timeout,
    r: :report,
    h: :help
  ]

  @impl Mix.Task
  def run(args) do
    {opts, _args, _invalid} = OptionParser.parse(args, switches: @switches, aliases: @aliases)

    if Map.get(opts, :help) do
      print_help()
    else
      # Start the application for testing
      Mix.Task.run("app.start")

      # Parse options
      parallel = Keyword.get(opts, :parallel, true)
      strict = Keyword.get(opts, :strict, true)
      timeout_ms = Keyword.get(opts, :timeout, 300_000)
      generate_report = Keyword.get(opts, :report, true)
      systems = parse_systems(Keyword.get(opts, :systems, "zola,liveview,external"))

      Mix.shell().info("🎯 Starting Supreme Navigation Test Suite...")
      Mix.shell().info("   Systems: #{Enum.join(systems, ", ")}")
      Mix.shell().info("   Parallel: #{parallel}")
      Mix.shell().info("   Strict mode: #{strict}")
      Mix.shell().info("   Timeout: #{timeout_ms}ms")

      # Execute test suite
      start_time = System.monotonic_time(:millisecond)

      result =
        SupremeTestCoordinator.coordinate_full_test_suite(
          systems: systems,
          parallel: parallel,
          timeout_ms: timeout_ms,
          performance_strict: strict
        )

      end_time = System.monotonic_time(:millisecond)
      execution_time = end_time - start_time

      # Generate and display report
      if generate_report do
        report = SupremeTestCoordinator.generate_summary_report(result)
        Mix.shell().info("\n#{report}")
      end

      # Export results for CI/CD
      export_ci_results(result)

      # Exit with appropriate code
      exit_code =
        case result.overall_status do
          :pass ->
            Mix.shell().info("✅ Navigation test suite PASSED")
            0

          :partial ->
            Mix.shell().info("⚠️  Navigation test suite PARTIAL (performance violations)")
            if strict, do: 1, else: 0

          :fail ->
            Mix.shell().info("❌ Navigation test suite FAILED")
            1
        end

      # Performance summary
      perf_violations = length(result.performance_violations)

      if perf_violations > 0 do
        Mix.shell().info("⚠️  Performance violations: #{perf_violations}")
      end

      Mix.shell().info(
        "📊 Results: #{result.summary.total_passed}/#{result.total_links} passed (#{execution_time}ms)"
      )

      if exit_code != 0 do
        System.halt(exit_code)
      end
    end
  end

  @valid_systems %{
    "zola" => :zola,
    "liveview" => :liveview,
    "external" => :external
  }

  defp parse_systems(systems_string) do
    systems_string
    |> String.split(",")
    |> Enum.map(&String.trim/1)
    |> Enum.flat_map(fn name ->
      case Map.fetch(@valid_systems, name) do
        {:ok, system} -> [system]
        :error -> []
      end
    end)
  end

  defp export_ci_results(result) do
    # Export JUnit XML for GitLab CI
    junit_xml = generate_junit_xml(result)
    File.write!("navigation-test-results.xml", junit_xml)

    # Export performance report JSON
    performance_report = %{
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
      total_links: result.total_links,
      execution_time_ms: result.execution_time_ms,
      overall_status: result.overall_status,
      violations:
        Enum.map(result.performance_violations, fn v ->
          %{
            url: v.link.href,
            text: v.link.text,
            time_ms: v.response_time_ms,
            limit: v.link.performance_limit_ms
          }
        end),
      summary: result.summary
    }

    performance_json = Jason.encode!(performance_report, pretty: true)
    File.write!("navigation-performance-report.json", performance_json)

    Mix.shell().info(
      "📄 Exported CI reports: navigation-test-results.xml, navigation-performance-report.json"
    )
  end

  defp generate_junit_xml(result) do
    testsuites =
      Enum.map(result.suite_results, fn suite ->
        testcases =
          Enum.map(suite.results, fn test_result ->
            case_attrs = [
              name: test_result.link.text,
              classname: "Navigation.#{String.capitalize(to_string(suite.system))}",
              time: (test_result.response_time_ms || 0) / 1000.0
            ]

            failure_content =
              case test_result.status do
                :fail ->
                  """
                  <failure message="#{escape_xml(test_result.error)}">
                  URL: #{test_result.link.href}
                  Error: #{escape_xml(test_result.error)}
                  </failure>
                  """

                :skip ->
                  """
                  <skipped message="#{escape_xml(test_result.error || "Skipped")}"/>
                  """

                _ ->
                  ""
              end

            """
            <testcase #{format_attributes(case_attrs)}>
            #{failure_content}
            </testcase>
            """
          end)

        suite_attrs = [
          name: "Navigation.#{String.capitalize(to_string(suite.system))}",
          tests: suite.total_links,
          failures: suite.failed,
          skipped: suite.skipped,
          time: suite.execution_time_ms / 1000.0
        ]

        """
        <testsuite #{format_attributes(suite_attrs)}>
        #{Enum.join(testcases, "\n")}
        </testsuite>
        """
      end)

    """
    <?xml version="1.0" encoding="UTF-8"?>
    <testsuites>
    #{Enum.join(testsuites, "\n")}
    </testsuites>
    """
  end

  defp format_attributes(attrs) do
    Enum.map_join(attrs, " ", fn {key, value} ->
      ~s(#{key}="#{escape_xml(to_string(value))}")
    end)
  end

  defp escape_xml(nil), do: ""

  defp escape_xml(text) when is_binary(text) do
    text
    |> String.replace("&", "&amp;")
    |> String.replace("<", "&lt;")
    |> String.replace(">", "&gt;")
    |> String.replace("\"", "&quot;")
    |> String.replace("'", "&#39;")
  end

  defp print_help do
    Mix.shell().info(@moduledoc)
  end
end

defmodule Mix.Tasks.Navigation.Smoke do
  @shortdoc "Quick navigation smoke test for pre-commit hooks"

  @moduledoc """
  Quick navigation smoke test for pre-commit hooks.

  Tests only critical navigation links to ensure basic functionality.
  Designed to complete in under 30 seconds.
  """

  use Mix.Task

  @impl Mix.Task
  def run(args) do
    Mix.shell().info("🚀 Running navigation smoke test...")

    # Run with smoke test settings
    Mix.Task.run("navigation", [
      "--systems",
      "liveview,external",
      "--timeout",
      "30000",
      "--parallel" | args
    ])
  end
end

defmodule Mix.Tasks.Navigation.Performance do
  @shortdoc "Navigation performance analysis and regression detection"

  @moduledoc """
  Navigation performance analysis and regression detection.

  Analyzes response times, identifies performance violations,
  and tracks performance trends over time.
  """

  use Mix.Task

  @compile {:no_warn_undefined, PrismaticWeb.Navigation.SupremeTestCoordinator}

  alias PrismaticWeb.Navigation.SupremeTestCoordinator

  @impl Mix.Task
  def run(_args) do
    Mix.shell().info("📊 Running navigation performance analysis...")

    Mix.Task.run("app.start")

    # Focus on performance testing
    result =
      SupremeTestCoordinator.coordinate_full_test_suite(
        systems: [:liveview, :external],
        # Sequential for accurate timing
        parallel: false,
        performance_strict: true
      )

    # Detailed performance analysis
    all_results = Enum.flat_map(result.suite_results, & &1.results)
    valid_times = all_results |> Enum.map(& &1.response_time_ms) |> Enum.filter(& &1)

    if valid_times != [] do
      stats = %{
        min: Enum.min(valid_times),
        max: Enum.max(valid_times),
        avg: (Enum.sum(valid_times) / length(valid_times)) |> Float.round(1),
        median: calculate_median(valid_times),
        p95: calculate_percentile(valid_times, 0.95),
        p99: calculate_percentile(valid_times, 0.99)
      }

      Mix.shell().info("\n📈 Performance Statistics:")
      Mix.shell().info("   Minimum: #{stats.min}ms")
      Mix.shell().info("   Average: #{stats.avg}ms")
      Mix.shell().info("   Median: #{stats.median}ms")
      Mix.shell().info("   P95: #{stats.p95}ms")
      Mix.shell().info("   P99: #{stats.p99}ms")
      Mix.shell().info("   Maximum: #{stats.max}ms")

      # Performance violations
      violations = result.performance_violations

      if violations != [] do
        Mix.shell().info("\n⚠️  Performance Violations (#{length(violations)}):")

        Enum.each(violations, fn v ->
          Mix.shell().info(
            "   #{v.link.text}: #{v.response_time_ms}ms (limit: #{v.link.performance_limit_ms}ms)"
          )
        end)
      else
        Mix.shell().info("\n✅ No performance violations detected")
      end

      # Store metrics for trending
      store_performance_baseline(stats)
    else
      Mix.shell().info("⚠️  No valid performance measurements collected")
      System.halt(1)
    end
  end

  defp calculate_median(values) do
    sorted = Enum.sort(values)
    length = length(sorted)

    if rem(length, 2) == 0 do
      mid1 = Enum.at(sorted, div(length, 2) - 1)
      mid2 = Enum.at(sorted, div(length, 2))
      ((mid1 + mid2) / 2) |> Float.round(1)
    else
      Enum.at(sorted, div(length, 2))
    end
  end

  defp calculate_percentile(values, percentile) do
    sorted = Enum.sort(values)
    index = (length(sorted) * percentile) |> Float.round() |> trunc()
    Enum.at(sorted, index - 1, 0)
  end

  defp store_performance_baseline(stats) do
    baseline_file = "navigation-performance-baseline.json"
    timestamp = DateTime.utc_now() |> DateTime.to_iso8601()

    baseline_data = %{
      timestamp: timestamp,
      git_commit: get_git_commit(),
      stats: stats
    }

    # Append to history
    history =
      case File.read(baseline_file) do
        {:ok, content} ->
          case Jason.decode(content) do
            {:ok, data} when is_list(data) -> data
            # Convert single entry to list
            {:ok, data} -> [data]
            _ -> []
          end

        _ ->
          []
      end

    # Keep last 100 entries
    updated_history = [baseline_data | Enum.take(history, 99)]
    File.write!(baseline_file, Jason.encode!(updated_history, pretty: true))

    Mix.shell().info("📊 Stored performance baseline: #{baseline_file}")
  end

  defp get_git_commit do
    case System.cmd("git", ["rev-parse", "HEAD"], stderr_to_stdout: true) do
      {commit, 0} -> String.trim(commit)
      _ -> "unknown"
    end
  end
end

defmodule Mix.Tasks.Navigation.Performance.Gate do
  @shortdoc "Performance gate for CI/CD pipelines"

  @moduledoc """
  Performance gate for CI/CD pipelines.

  Validates that all navigation meets performance requirements.
  Exits with code 1 if any violations are found.
  """

  use Mix.Task

  @impl Mix.Task
  def run(_args) do
    Mix.shell().info("🚧 Running navigation performance gate...")

    if File.exists?("navigation-performance-report.json") do
      case File.read("navigation-performance-report.json") do
        {:ok, content} ->
          case Jason.decode(content) do
            {:ok, %{"violations" => violations, "overall_status" => _status}} ->
              violation_count = length(violations)

              if violation_count > 0 do
                Mix.shell().info("❌ Performance gate FAILED: #{violation_count} violations")

                Enum.each(violations, fn v ->
                  Mix.shell().info("   #{v["url"]}: #{v["time_ms"]}ms (limit: #{v["limit"]}ms)")
                end)

                System.halt(1)
              else
                Mix.shell().info("✅ Performance gate PASSED: No violations")
              end

            {:error, reason} ->
              Mix.shell().info("❌ Failed to parse performance report: #{inspect(reason)}")
              System.halt(1)
          end

        {:error, reason} ->
          Mix.shell().info("❌ Failed to read performance report: #{inspect(reason)}")
          System.halt(1)
      end
    else
      Mix.shell().info("❌ Performance report not found. Run 'mix navigation' first.")
      System.halt(1)
    end
  end
end

# System-specific test runners
defmodule Mix.Tasks.Navigation.Zola do
  @shortdoc "Test Zola static site navigation only"
  use Mix.Task

  @impl Mix.Task
  def run(args) do
    Mix.Task.run("navigation", ["--systems", "zola" | args])
  end
end

defmodule Mix.Tasks.Navigation.Liveview do
  @moduledoc false
  @shortdoc "Test Phoenix LiveView navigation only"
  use Mix.Task

  @impl Mix.Task
  def run(args) do
    Mix.Task.run("navigation", ["--systems", "liveview" | args])
  end
end

defmodule Mix.Tasks.Navigation.External do
  @moduledoc false
  @shortdoc "Test external API navigation only"
  use Mix.Task

  @impl Mix.Task
  def run(args) do
    Mix.Task.run("navigation", ["--systems", "external" | args])
  end
end
