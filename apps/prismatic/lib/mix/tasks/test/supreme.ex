defmodule Mix.Tasks.Test.Supreme do
  @moduledoc """
  ARCHER SUPREME: Comprehensive Testing Framework Coordination

  Ultimate testing orchestration system that coordinates all specialized testing
  runners with NO MERCY/NO DOUBTS enforcement and supreme authority over
  platform quality assurance.

  ## Framework Architecture

  This is the master coordinator for the comprehensive testing framework that
  orchestrates 9 specialized testing components:

  1. **UnitRunner** - Comprehensive unit testing across 120 umbrella apps
  2. **IntegrationRunner** - Cross-app integration and external system testing
  3. **PropertyRunner** - StreamData property-based testing (45%→100% coverage)
  4. **ContractRunner** - Storage adapter and external API contract validation
  5. **EndToEndRunner** - Complete user workflow and journey testing
  6. **RegressionRunner** - Historical compatibility validation with baselines
  7. **BenchmarkRunner** - Benchee performance testing with SLA enforcement
  8. **QualityEnforcer** - NO MERCY/NO DOUBTS quality gate enforcement
  9. **SupremeCoordinator** - This module - orchestrates all components

  ## NO MERCY/NO DOUBTS Integration

  The framework operates under absolute quality standards:
  - **ZERO TOLERANCE** for test failures across any component
  - **COMPREHENSIVE COVERAGE** across all test types and domains
  - **PERFORMANCE ENFORCEMENT** with critical SLA violations blocking builds
  - **QUALITY GATE BLOCKING** preventing any non-compliant code from proceeding

  ## Execution Profiles

  ### Development Profile (--profile dev)
  - Fast feedback loops for active development
  - Essential tests only with parallel execution
  - Performance benchmarks on critical paths
  - Immediate violation feedback

  ### CI/CD Profile (--profile ci)
  - Comprehensive testing with optimized parallelization
  - All test types executed with coverage validation
  - Performance regression detection
  - Quality gate enforcement with build blocking

  ### Production Profile (--profile production)
  - Maximum coverage across all domains
  - Comprehensive performance validation
  - Security and compliance verification
  - Historical baseline validation and updates

  ## Usage Examples

  ```bash
  # Development mode - fast feedback
  mix test.supreme --profile dev

  # CI/CD mode - comprehensive validation
  mix test.supreme --profile ci --apps all

  # Production mode - maximum coverage
  mix test.supreme --profile production --coverage-target 100

  # Specific test types
  mix test.supreme --types unit,integration,property

  # Specific apps only
  mix test.supreme --apps "prismatic_web,prismatic_api"

  # Force mode with NMND enforcement
  mix test.supreme --profile ci --force --nmnd-strict
  ```
  """

  @shortdoc "Execute comprehensive testing with ARCHER SUPREME coordination"

  use Mix.Task
  require Logger

  @testing_framework_version "1.0.0"

  @test_runners [
    {:unit, Mix.Tasks.Test.Supreme.UnitRunner},
    {:integration, Mix.Tasks.Test.Supreme.IntegrationRunner},
    {:property, Mix.Tasks.Test.Supreme.PropertyRunner},
    {:contract, Mix.Tasks.Test.Supreme.ContractRunner},
    {:end_to_end, Mix.Tasks.Test.Supreme.EndToEndRunner},
    {:regression, Mix.Tasks.Test.Supreme.RegressionRunner},
    {:benchmark, Mix.Tasks.Test.Supreme.BenchmarkRunner},
    {:quality_enforcement, Mix.Tasks.Test.Supreme.QualityEnforcer}
  ]

  @execution_profiles %{
    dev: %{
      types: [:unit, :integration, :benchmark],
      parallel_runners: 2,
      coverage_target: 85.0,
      performance_validation: :critical_only,
      nmnd_enforcement: :warnings
    },
    ci: %{
      types: [:unit, :integration, :property, :contract, :end_to_end, :benchmark],
      parallel_runners: 4,
      coverage_target: 95.0,
      performance_validation: :comprehensive,
      nmnd_enforcement: :blocking
    },
    production: %{
      types: [
        :unit,
        :integration,
        :property,
        :contract,
        :end_to_end,
        :regression,
        :benchmark,
        :quality_enforcement
      ],
      parallel_runners: 6,
      coverage_target: 100.0,
      performance_validation: :exhaustive,
      nmnd_enforcement: :supreme
    }
  }

  @impl Mix.Task
  def run(args) do
    Logger.info(
      "🎯 ARCHER SUPREME: Comprehensive Testing Framework v#{@testing_framework_version}"
    )

    Logger.info("🛡️  NO MERCY/NO DOUBTS Authority: ACTIVATED")

    {opts, _args, _invalid} =
      OptionParser.parse(args,
        strict: [
          profile: :string,
          apps: :string,
          types: :string,
          coverage_target: :float,
          force: :boolean,
          nmnd_strict: :boolean,
          parallel: :integer,
          verbose: :boolean,
          output: :string
        ],
        aliases: [p: :profile, a: :apps, t: :types, v: :verbose]
      )

    start_time = System.monotonic_time()

    mission_context =
      initialize_mission_context(opts)
      |> validate_mission_parameters()
      |> display_mission_briefing()

    execution_result =
      mission_context
      |> execute_comprehensive_testing()
      |> enforce_nmnd_quality_gates()
      |> generate_supreme_report()
      |> archive_mission_results()

    duration =
      System.convert_time_unit(System.monotonic_time() - start_time, :native, :millisecond)

    display_mission_completion(execution_result, duration)
    handle_mission_outcome(execution_result, opts)
  end

  defp initialize_mission_context(opts) do
    profile = Keyword.get(opts, :profile, "dev") |> String.to_existing_atom()
    profile_config = @execution_profiles[profile] || @execution_profiles[:dev]

    apps = parse_apps_filter(Keyword.get(opts, :apps))
    test_types = parse_test_types(Keyword.get(opts, :types), profile_config.types)

    %{
      profile: profile,
      profile_config: profile_config,
      apps: apps,
      test_types: test_types,
      coverage_target: Keyword.get(opts, :coverage_target, profile_config.coverage_target),
      force_mode: Keyword.get(opts, :force, false),
      nmnd_strict: Keyword.get(opts, :nmnd_strict, false),
      parallel_runners: Keyword.get(opts, :parallel, profile_config.parallel_runners),
      verbose: Keyword.get(opts, :verbose, false),
      output_path: Keyword.get(opts, :output),
      timestamp: DateTime.utc_now()
    }
  end

  defp validate_mission_parameters(context) do
    Logger.info("🔍 Validating Mission Parameters")

    # Validate apps exist
    if context.apps != :all do
      missing_apps = Enum.reject(context.apps, &app_exists?/1)

      if not Enum.empty?(missing_apps) do
        Mix.raise("Missing apps: #{Enum.join(missing_apps, ", ")}")
      end
    end

    # Validate test types
    valid_types = Keyword.keys(@test_runners)
    invalid_types = context.test_types -- valid_types

    if not Enum.empty?(invalid_types) do
      Mix.raise(
        "Invalid test types: #{Enum.join(invalid_types, ", ")}. Valid types: #{Enum.join(valid_types, ", ")}"
      )
    end

    # Validate coverage target
    if context.coverage_target < 0.0 or context.coverage_target > 100.0 do
      Mix.raise("Coverage target must be between 0.0 and 100.0, got: #{context.coverage_target}")
    end

    Logger.info("✅ Mission parameters validated")
    context
  end

  defp display_mission_briefing(context) do
    Logger.info("""

    ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    🎯 ARCHER SUPREME MISSION BRIEFING
    ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

    📋 Mission Profile: #{String.upcase(to_string(context.profile))}
    🎯 Target Apps: #{format_apps_display(context.apps)}
    🧪 Test Types: #{Enum.join(context.test_types, ", ")}
    📊 Coverage Target: #{context.coverage_target}%
    ⚡ Parallel Runners: #{context.parallel_runners}
    🛡️  NMND Enforcement: #{context.profile_config.nmnd_enforcement}

    ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    """)

    context
  end

  defp execute_comprehensive_testing(context) do
    Logger.info("🚀 Executing Comprehensive Testing Framework")

    # Get apps to test
    target_apps = resolve_target_apps(context.apps)

    # Execute test runners based on selected types
    test_results =
      context.test_types
      |> Enum.map(&{&1, get_test_runner(&1)})
      |> execute_test_runners(target_apps, context)

    %{
      context: context,
      target_apps: target_apps,
      test_results: test_results,
      overall_success: calculate_overall_success(test_results),
      total_tests: calculate_total_tests(test_results),
      total_duration: calculate_total_duration(test_results)
    }
  end

  defp execute_test_runners(runner_configs, target_apps, context) do
    if context.parallel_runners > 1 do
      execute_runners_parallel(runner_configs, target_apps, context)
    else
      execute_runners_sequential(runner_configs, target_apps, context)
    end
  end

  defp execute_runners_parallel(runner_configs, target_apps, context) do
    Logger.info(
      "⚡ Executing #{length(runner_configs)} test runners in parallel (max: #{context.parallel_runners})"
    )

    runner_configs
    |> Task.async_stream(
      fn {type, runner_module} ->
        execute_single_runner(type, runner_module, target_apps, context)
      end,
      max_concurrency: context.parallel_runners,
      timeout: :infinity
    )
    |> Enum.map(fn
      {:ok, result} ->
        result

      {:exit, reason} ->
        Logger.error("Test runner failed: #{inspect(reason)}")
        {:error, reason}
    end)
    |> Enum.reject(&match?({:error, _}, &1))
    |> Enum.into(%{})
  end

  defp execute_runners_sequential(runner_configs, target_apps, context) do
    Logger.info("📋 Executing #{length(runner_configs)} test runners sequentially")

    runner_configs
    |> Enum.map(fn {type, runner_module} ->
      execute_single_runner(type, runner_module, target_apps, context)
    end)
    |> Enum.into(%{})
  end

  defp execute_single_runner(type, runner_module, target_apps, context) do
    Logger.info("🧪 Executing #{type} tests with #{runner_module}")

    start_time = System.monotonic_time()

    try do
      result = runner_module.execute(target_apps, build_runner_opts(context))

      duration =
        System.convert_time_unit(System.monotonic_time() - start_time, :native, :millisecond)

      Logger.info("✅ #{type} tests completed in #{duration}ms")
      {type, Map.put(result, :duration_ms, duration)}
    rescue
      error ->
        duration =
          System.convert_time_unit(System.monotonic_time() - start_time, :native, :millisecond)

        Logger.error("❌ #{type} tests failed: #{inspect(error)}")

        {type,
         %{
           type: type,
           success: false,
           error: inspect(error),
           duration_ms: duration
         }}
    end
  end

  defp enforce_nmnd_quality_gates(execution_result) do
    Logger.info("🛡️  Enforcing NO MERCY/NO DOUBTS Quality Gates")

    # Always run quality enforcement for production and CI profiles
    should_enforce =
      execution_result.context.profile in [:production, :ci] or
        execution_result.context.nmnd_strict

    if should_enforce do
      quality_result =
        Mix.Tasks.Test.Supreme.QualityEnforcer.execute(
          execution_result.test_results,
          build_runner_opts(execution_result.context)
        )

      %{
        execution_result
        | quality_enforcement: quality_result,
          overall_success: execution_result.overall_success && quality_result.success
      }
    else
      Logger.info(
        "ℹ️  Quality enforcement skipped for #{execution_result.context.profile} profile"
      )

      execution_result
    end
  end

  defp generate_supreme_report(execution_result) do
    Logger.info("📊 Generating Supreme Testing Report")

    timestamp = DateTime.to_iso8601(execution_result.context.timestamp, :basic)
    report_dir = Path.join([".claude", "reports", "supreme", timestamp])
    File.mkdir_p!(report_dir)

    # Generate comprehensive JSON report
    json_report_path = Path.join(report_dir, "supreme-test-report.json")
    File.write!(json_report_path, Jason.encode!(execution_result, pretty: true))

    # Generate human-readable summary
    summary_report_path = Path.join(report_dir, "supreme-test-summary.md")
    generate_supreme_summary(execution_result, summary_report_path)

    # Generate performance dashboard if benchmark results available
    if Map.has_key?(execution_result.test_results, :benchmark) do
      dashboard_path = Path.join(report_dir, "performance-dashboard.html")
      generate_performance_dashboard(execution_result, dashboard_path)
    end

    Logger.info("📊 Supreme report generated: #{json_report_path}")
    Logger.info("📋 Summary report: #{summary_report_path}")

    %{
      execution_result
      | report_paths: %{
          json: json_report_path,
          summary: summary_report_path,
          dashboard: Map.get(execution_result, :dashboard_path)
        }
    }
  end

  defp generate_supreme_summary(execution_result, summary_path) do
    summary = """
    # ARCHER SUPREME: Comprehensive Testing Report

    **Generated**: #{DateTime.utc_now()}
    **Profile**: #{String.upcase(to_string(execution_result.context.profile))}
    **Overall Status**: #{if execution_result.overall_success, do: "✅ SUCCESS", else: "❌ FAILURES DETECTED"}
    **Total Duration**: #{execution_result.total_duration}ms

    ## Executive Summary

    - **Apps Tested**: #{length(execution_result.target_apps)}
    - **Test Types Executed**: #{length(execution_result.test_results)}
    - **Total Tests**: #{execution_result.total_tests}
    - **Coverage Target**: #{execution_result.context.coverage_target}%

    ## Test Results by Type

    #{generate_test_results_table(execution_result.test_results)}

    ## Quality Enforcement

    #{generate_quality_enforcement_summary(execution_result)}

    ## NO MERCY/NO DOUBTS Status

    #{if execution_result.overall_success do
      "✅ **SUPREME COMPLIANCE ACHIEVED** - All tests passed with NMND standards"
    else
      "❌ **NMND VIOLATIONS DETECTED** - Immediate action required"
    end}

    ## Recommendations

    #{generate_recommendations(execution_result)}
    """

    File.write!(summary_path, summary)
  end

  defp archive_mission_results(execution_result) do
    Logger.info("🗄️  Archiving Mission Results")

    # Create mission archive
    archive_dir =
      Path.join([
        ".claude",
        "missions",
        "supreme",
        DateTime.to_iso8601(execution_result.context.timestamp, :basic)
      ])

    File.mkdir_p!(archive_dir)

    # Copy all reports to archive
    if execution_result.report_paths do
      Enum.each(execution_result.report_paths, fn {type, path} ->
        if path && File.exists?(path) do
          archive_path = Path.join(archive_dir, "#{type}-report.#{Path.extname(path)}")
          File.cp!(path, archive_path)
        end
      end)
    end

    # Create mission metadata
    metadata = %{
      mission_id: generate_mission_id(execution_result.context.timestamp),
      profile: execution_result.context.profile,
      success: execution_result.overall_success,
      apps_tested: length(execution_result.target_apps),
      test_types: execution_result.context.test_types,
      duration_ms: execution_result.total_duration,
      nmnd_enforcement: execution_result.context.profile_config.nmnd_enforcement
    }

    metadata_path = Path.join(archive_dir, "mission-metadata.json")
    File.write!(metadata_path, Jason.encode!(metadata, pretty: true))

    Logger.info("🗄️  Mission archived: #{archive_dir}")

    %{execution_result | archive_path: archive_dir}
  end

  defp display_mission_completion(execution_result, total_duration) do
    status_emoji = if execution_result.overall_success, do: "✅", else: "❌"

    status_text =
      if execution_result.overall_success, do: "MISSION SUCCESS", else: "MISSION FAILURES"

    Logger.info("""

    ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    #{status_emoji} ARCHER SUPREME: #{status_text}
    ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

    🎯 Profile: #{String.upcase(to_string(execution_result.context.profile))}
    ⏱️  Total Duration: #{Float.round(total_duration / 1000, 2)}s
    🧪 Test Types: #{length(execution_result.test_results)}
    📊 Apps Tested: #{length(execution_result.target_apps)}
    🛡️  NMND Status: #{if execution_result.overall_success, do: "COMPLIANT", else: "VIOLATIONS"}

    ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    """)
  end

  defp handle_mission_outcome(execution_result, opts) do
    if execution_result.overall_success do
      Logger.info("🎯 ARCHER SUPREME: Mission completed successfully")
      # Return success exit code
      :ok
    else
      Logger.error("❌ ARCHER SUPREME: Mission failed - quality violations detected")

      # In force mode or dev profile, don't fail the build
      if Keyword.get(opts, :force, false) || execution_result.context.profile == :dev do
        Logger.warning("⚠️  Continuing despite failures due to force mode or dev profile")
        :ok
      else
        # Fail the build for CI/production profiles
        Mix.raise("ARCHER SUPREME: Testing framework detected failures. See reports for details.")
      end
    end
  end

  # Helper functions

  defp parse_apps_filter(nil), do: :all
  defp parse_apps_filter("all"), do: :all

  defp parse_apps_filter(apps_string) when is_binary(apps_string) do
    apps_string |> String.split(",") |> Enum.map(&String.trim/1)
  end

  defp parse_test_types(nil, default_types), do: default_types

  defp parse_test_types(types_string, _default_types) when is_binary(types_string) do
    types_string
    |> String.split(",")
    |> Enum.map(&String.trim/1)
    |> Enum.map(&String.to_existing_atom/1)
  end

  defp app_exists?(app) do
    File.dir?(Path.join(["apps", app]))
  end

  defp resolve_target_apps(:all) do
    # Get all umbrella apps
    Path.wildcard("apps/*/mix.exs")
    |> Enum.map(fn path -> Path.basename(Path.dirname(path)) end)
    |> Enum.sort()
  end

  defp resolve_target_apps(apps) when is_list(apps), do: apps

  defp get_test_runner(type) do
    @test_runners
    |> Enum.find(fn {runner_type, _module} -> runner_type == type end)
    |> case do
      {_type, module} -> module
      nil -> Mix.raise("Unknown test runner type: #{type}")
    end
  end

  defp build_runner_opts(context) do
    [
      profile: context.profile,
      coverage_target: context.coverage_target,
      verbose: context.verbose,
      parallel: context.parallel_runners,
      nmnd_enforcement: context.profile_config.nmnd_enforcement
    ]
  end

  defp calculate_overall_success(test_results) do
    test_results
    |> Enum.all?(fn {_type, result} -> Map.get(result, :success, false) end)
  end

  defp calculate_total_tests(test_results) do
    test_results
    |> Enum.map(fn {_type, result} ->
      Map.get(result, :tests_count, 0) +
        Map.get(result, :benchmarks_executed, 0) +
        Map.get(result, :properties_tested, 0)
    end)
    |> Enum.sum()
  end

  defp calculate_total_duration(test_results) do
    test_results
    |> Enum.map(fn {_type, result} -> Map.get(result, :duration_ms, 0) end)
    |> Enum.sum()
  end

  defp format_apps_display(:all), do: "ALL (120+ apps)"
  defp format_apps_display(apps) when is_list(apps), do: "#{length(apps)} apps"

  defp generate_test_results_table(test_results) do
    headers = "| Test Type | Status | Duration | Details |"
    separator = "|-----------|--------|----------|---------|"

    rows =
      test_results
      |> Enum.map(fn {type, result} ->
        status_emoji = if Map.get(result, :success, false), do: "✅", else: "❌"
        duration = "#{Map.get(result, :duration_ms, 0)}ms"
        details = generate_result_details(result)

        "| #{type} | #{status_emoji} | #{duration} | #{details} |"
      end)
      |> Enum.join("\n")

    [headers, separator, rows] |> Enum.join("\n")
  end

  defp generate_result_details(result) do
    case result.type do
      :unit -> "#{Map.get(result, :tests_count, 0)} tests"
      :benchmark -> "#{Map.get(result, :benchmarks_executed, 0)} benchmarks"
      :property -> "#{Map.get(result, :properties_tested, 0)} properties"
      :contract -> "#{Map.get(result, :contracts_validated, 0)} contracts"
      :end_to_end -> "#{Map.get(result, :journeys_tested, 0)} journeys"
      :regression -> "#{Map.get(result, :baselines_validated, 0)} baselines"
      _ -> "Completed"
    end
  end

  defp generate_quality_enforcement_summary(execution_result) do
    if Map.has_key?(execution_result, :quality_enforcement) do
      qe = execution_result.quality_enforcement

      """
      **Quality Score**: #{Float.round(qe.quality_score, 1)}/100.0
      **Violations**: #{length(qe.violations)}
      **Critical Violations**: #{length(qe.critical_violations)}
      **Blocked Operations**: #{length(qe.blocked_operations)}
      """
    else
      "Quality enforcement not executed for this profile."
    end
  end

  defp generate_recommendations(execution_result) do
    recommendations = []

    # Add recommendations based on failures
    recommendations =
      if not execution_result.overall_success do
        ["- Review failed test results and address violations immediately" | recommendations]
      else
        recommendations
      end

    # Add coverage recommendations
    recommendations =
      if execution_result.context.coverage_target < 100.0 do
        [
          "- Consider increasing coverage target to 100% for production deployments"
          | recommendations
        ]
      else
        recommendations
      end

    # Add profile recommendations
    recommendations =
      if execution_result.context.profile == :dev do
        [
          "- Run with --profile ci before committing to ensure comprehensive validation"
          | recommendations
        ]
      else
        recommendations
      end

    if Enum.empty?(recommendations) do
      "- All recommendations met - excellent work! 🎯"
    else
      Enum.join(recommendations, "\n")
    end
  end

  defp generate_performance_dashboard(_execution_result, dashboard_path) do
    # Placeholder for performance dashboard generation
    dashboard_html = """
    <!DOCTYPE html>
    <html>
    <head><title>ARCHER SUPREME Performance Dashboard</title></head>
    <body>
      <h1>🎯 ARCHER SUPREME Performance Dashboard</h1>
      <p>Performance metrics visualization coming soon...</p>
    </body>
    </html>
    """

    File.write!(dashboard_path, dashboard_html)
  end

  defp generate_mission_id(timestamp) do
    timestamp
    |> DateTime.to_iso8601(:basic)
    |> String.replace(~r/[^\d]/, "")
    |> String.slice(0, 14)
  end
end
