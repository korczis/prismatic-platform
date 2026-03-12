defmodule Mix.Tasks.Test.Supreme.UnitRunner do
  @shortdoc "Supreme unit test orchestrator across all umbrella applications"

  @moduledoc """
  NMND-compliant comprehensive unit test orchestration for all umbrella
  applications in the Prismatic Platform.

  Executes unit tests in parallel using Task.async_stream with intelligent
  resource management, real-time streaming progress, comprehensive coverage
  analysis, and enforces NMND doctrine (zero tolerance for failures).

  ## Examples

      mix test.supreme.unit_runner
      mix test.supreme.unit_runner --app prismatic_web
      mix test.supreme.unit_runner --concurrency 4
      mix test.supreme.unit_runner --timeout 60000
      mix test.supreme.unit_runner --exclude-app prismatic_lean
      mix test.supreme.unit_runner --coverage
      mix test.supreme.unit_runner --json
      mix test.supreme.unit_runner --dry-run
      mix test.supreme.unit_runner --no-strict
      mix test.supreme.unit_runner --help

  """

  use Mix.Task

  @doc """
  Execute unit tests across target apps. Called by Supreme coordinator.

  Returns a result map compatible with the Supreme framework.
  """
  @spec execute([String.t()], keyword()) :: map()
  def execute(apps, opts) do
    start_time = System.monotonic_time(:millisecond)
    project_root = File.cwd!()

    all_app_descriptors = discover_apps(project_root)

    # Filter to only the requested apps
    filtered_apps =
      if apps == :all || apps == [] do
        all_app_descriptors
      else
        Enum.filter(all_app_descriptors, &(&1.name in apps))
      end

    options = [
      concurrency: Keyword.get(opts, :parallel, System.schedulers_online() - 1),
      timeout: 120_000,
      strict: Keyword.get(opts, :nmnd_enforcement, :blocking) != :warnings,
      quiet: true,
      json: false,
      coverage: false
    ]

    results = execute_parallel(filtered_apps, options)

    coverage_analysis = %{
      analyzed: false,
      gaps: [],
      gap_count: 0,
      platform_ratio: 0.0,
      total_test_files: 0,
      total_source_files: 0,
      threshold: 0.1
    }

    summary = aggregate_results(results, coverage_analysis, start_time)

    %{
      type: :unit,
      success: summary.overall_status == :passed,
      tests_count: summary.total_tests,
      total_passed: summary.total_passed_tests,
      total_failures: summary.total_failures,
      apps_tested: summary.total_apps,
      apps_passed: summary.passed_apps,
      apps_failed: summary.failed_apps,
      duration_ms: summary.total_duration_ms
    }
  end

  @impl Mix.Task
  @spec run([String.t()]) :: :ok
  def run(args) do
    {options, _remaining, _invalid} =
      OptionParser.parse(args,
        switches: [
          app: :string,
          exclude_app: :keep,
          concurrency: :integer,
          timeout: :integer,
          coverage: :boolean,
          coverage_threshold: :float,
          json: :boolean,
          quiet: :boolean,
          verbose: :boolean,
          dry_run: :boolean,
          strict: :boolean,
          only: :string,
          exclude: :string,
          seed: :integer,
          trace: :boolean,
          help: :boolean
        ],
        aliases: [
          a: :app,
          c: :concurrency,
          t: :timeout,
          j: :json,
          q: :quiet,
          v: :verbose,
          d: :dry_run,
          s: :strict,
          h: :help
        ]
      )

    if Map.get(options, :help) do
      show_help()
    else
      run_unit_tests(options)
    end
  end

  # ---------------------------------------------------------------------------
  # Core Execution Pipeline
  # ---------------------------------------------------------------------------

  defp run_unit_tests(options) do
    start_time = System.monotonic_time(:millisecond)
    project_root = File.cwd!()

    unless options[:quiet] || Map.get(options, :json) do
      print_banner()
    end

    apps = discover_apps(project_root)
    apps = apply_app_filters(apps, options)

    unless options[:quiet] || Map.get(options, :json) do
      print_discovery_summary(apps)
    end

    if Map.get(options, :dry_run) do
      print_dry_run_report(apps)
      :ok
    else
      results = execute_parallel(apps, options)

      coverage_analysis =
        if Map.get(options, :coverage) do
          analyze_coverage(apps, results, options)
        else
          %{
            analyzed: false,
            gaps: [],
            gap_count: 0,
            platform_ratio: 0.0,
            total_test_files: 0,
            total_source_files: 0,
            threshold: 0.1
          }
        end

      summary = aggregate_results(results, coverage_analysis, start_time)

      if Map.get(options, :json) do
        print_json_report(summary, results)
      else
        print_human_report(summary, results, coverage_analysis, options)
      end

      enforce_nmnd(summary, options)
    end
  end

  # ---------------------------------------------------------------------------
  # App Discovery
  # ---------------------------------------------------------------------------

  @doc false
  @spec discover_apps(String.t()) :: [map()]
  def discover_apps(project_root) do
    apps_path = Path.join(project_root, "apps")

    unless File.dir?(apps_path) do
      Mix.Shell.IO.error("ERROR: apps/ directory not found at #{apps_path}")
      Mix.Shell.IO.error("Run from the umbrella project root.")
      System.halt(1)
    end

    apps_path
    |> File.ls!()
    |> Enum.sort()
    |> Enum.filter(fn entry ->
      app_path = Path.join(apps_path, entry)
      mix_exs = Path.join(app_path, "mix.exs")
      File.dir?(app_path) && File.regular?(mix_exs)
    end)
    |> Enum.map(fn app_name ->
      build_app_descriptor(app_name, Path.join(apps_path, app_name))
    end)
  end

  defp build_app_descriptor(app_name, app_path) do
    test_path = Path.join(app_path, "test")
    lib_path = Path.join(app_path, "lib")
    test_files = discover_test_files(test_path)
    source_files = discover_source_files(lib_path)

    %{
      name: app_name,
      path: app_path,
      test_path: test_path,
      lib_path: lib_path,
      test_files: test_files,
      source_files: source_files,
      test_count: length(test_files),
      source_count: length(source_files),
      has_tests: length(test_files) > 0,
      categories: categorize_app(app_name, test_files)
    }
  end

  @doc false
  @spec discover_test_files(String.t()) :: [String.t()]
  def discover_test_files(test_path) do
    if File.dir?(test_path) do
      Path.wildcard(Path.join([test_path, "**", "*_test.exs"]))
    else
      []
    end
  end

  @doc false
  @spec discover_source_files(String.t()) :: [String.t()]
  def discover_source_files(lib_path) do
    if File.dir?(lib_path) do
      lib_path
      |> Path.join("**/*.ex")
      |> Path.wildcard()
      |> Enum.reject(
        &(String.contains?(&1, "/.build/") || String.contains?(&1, "/test/support/"))
      )
    else
      []
    end
  end

  defp categorize_app(app_name, test_files) do
    name_cats =
      [
        {:web, &String.contains?(&1, "web")},
        {:storage, &String.contains?(&1, "storage")},
        {:agents, &String.contains?(&1, "agent")},
        {:osint, &String.contains?(&1, "osint")},
        {:security,
         &(String.contains?(&1, "security") ||
             String.contains?(&1, "perimeter") ||
             String.contains?(&1, "safety"))},
        {:telemetry, &String.contains?(&1, "telemetry")},
        {:api, &String.contains?(&1, "api")},
        {:academy, &String.contains?(&1, "academy")},
        {:nabla, &String.contains?(&1, "nabla")},
        {:hawkeye, &String.contains?(&1, "hawkeye")}
      ]
      |> Enum.flat_map(fn {cat, pred} -> if pred.(app_name), do: [cat], else: [] end)

    test_cats =
      [
        {:property_tests, fn -> Enum.any?(test_files, &String.contains?(&1, "property")) end},
        {:integration_tests,
         fn -> Enum.any?(test_files, &String.contains?(&1, "integration")) end},
        {:contract_tests, fn -> Enum.any?(test_files, &String.contains?(&1, "contract")) end}
      ]
      |> Enum.flat_map(fn {cat, check} -> if check.(), do: [cat], else: [] end)

    all = name_cats ++ test_cats
    if all == [], do: [:general], else: all
  end

  # ---------------------------------------------------------------------------
  # App Filtering
  # ---------------------------------------------------------------------------

  defp apply_app_filters(apps, options) do
    apps
    |> filter_by_app_name(Map.get(options, :app))
    |> filter_by_exclusions(Keyword.get_values(options, :exclude_app))
  end

  defp filter_by_app_name(apps, nil), do: apps
  defp filter_by_app_name(apps, name), do: Enum.filter(apps, &(&1.name == name))

  defp filter_by_exclusions(apps, []), do: apps
  defp filter_by_exclusions(apps, excluded), do: Enum.reject(apps, &(&1.name in excluded))

  # ---------------------------------------------------------------------------
  # Parallel Test Execution
  # ---------------------------------------------------------------------------

  defp execute_parallel(apps, options) do
    concurrency = options[:concurrency] || max(1, System.schedulers_online() - 1)
    timeout_ms = Map.get(options, :timeout, 120_000)

    unless options[:quiet] || Map.get(options, :json) do
      Mix.Shell.IO.info("Executing tests across #{length(apps)} apps")

      Mix.Shell.IO.info(
        "Concurrency: #{concurrency} | Timeout: #{format_duration(timeout_ms)}/app"
      )

      Mix.Shell.IO.info("")
    end

    apps
    |> Task.async_stream(
      &execute_app_tests(&1, options),
      max_concurrency: concurrency,
      timeout: timeout_ms + 10_000,
      on_timeout: :kill_task,
      ordered: false
    )
    |> Enum.map(fn
      {:ok, result} ->
        result

      {:exit, :timeout} ->
        %{
          app_name: "(worker_timeout)",
          app_path: "",
          status: :timeout,
          tests: 0,
          failures: 0,
          skipped: 0,
          duration_ms: timeout_ms,
          exit_code: -1,
          output: "",
          error_output: "Worker timed out",
          test_count: 0,
          source_count: 0
        }

      {:exit, reason} ->
        %{
          app_name: "(worker_crashed)",
          app_path: "",
          status: :crashed,
          tests: 0,
          failures: 0,
          skipped: 0,
          duration_ms: 0,
          exit_code: -1,
          output: "",
          error_output: "Worker crashed: #{inspect(reason)}",
          test_count: 0,
          source_count: 0
        }
    end)
    |> Enum.sort_by(& &1.app_name)
  end

  @doc false
  @spec execute_app_tests(map(), keyword()) :: map()
  def execute_app_tests(app, options) do
    start_time = System.monotonic_time(:millisecond)

    if app.has_tests do
      run_mix_test(app, options, start_time)
    else
      elapsed = System.monotonic_time(:millisecond) - start_time

      result = %{
        app_name: app.name,
        app_path: app.path,
        status: :no_tests,
        tests: 0,
        failures: 0,
        skipped: 0,
        duration_ms: elapsed,
        exit_code: 0,
        output: "",
        error_output: "",
        test_count: app.test_count,
        source_count: app.source_count
      }

      unless options[:quiet] || Map.get(options, :json) do
        print_app_result(result)
      end

      result
    end
  end

  defp run_mix_test(app, options, start_time) do
    {output, exit_code} =
      System.cmd(
        "mix",
        ["test" | build_mix_test_args(options)],
        cd: app.path,
        env: build_env_vars(options),
        stderr_to_stdout: true
      )

    elapsed = System.monotonic_time(:millisecond) - start_time
    parsed = parse_test_output(output)

    status =
      cond do
        exit_code == 0 && parsed.failures == 0 -> :passed
        exit_code == 0 && parsed.failures > 0 -> :failed
        exit_code != 0 && parsed.tests > 0 -> :failed
        exit_code != 0 -> :error
        true -> :passed
      end

    result = %{
      app_name: app.name,
      app_path: app.path,
      status: status,
      tests: parsed.tests,
      failures: parsed.failures,
      skipped: parsed.skipped,
      duration_ms: elapsed,
      exit_code: exit_code,
      output: output,
      error_output: if(exit_code != 0 || parsed.failures > 0, do: output, else: ""),
      test_count: app.test_count,
      source_count: app.source_count
    }

    unless options[:quiet] || Map.get(options, :json) do
      print_app_result(result)
    end

    if Map.get(options, :verbose) && status != :passed do
      print_verbose_output(app.name, output)
    end

    result
  end

  defp build_mix_test_args(options) do
    []
    |> maybe_append("--only", Map.get(options, :only))
    |> maybe_append("--exclude", Map.get(options, :exclude))
    |> maybe_append(
      "--seed",
      Map.get(options, :seed) && Integer.to_string(Map.get(options, :seed))
    )
    |> maybe_append_flag("--trace", Map.get(options, :trace))
  end

  defp maybe_append(args, _flag, nil), do: args
  defp maybe_append(args, flag, value), do: args ++ [flag, value]

  defp maybe_append_flag(args, _flag, nil), do: args
  defp maybe_append_flag(args, _flag, false), do: args
  defp maybe_append_flag(args, flag, true), do: args ++ [flag]

  defp build_env_vars(options) do
    base = [{"MIX_ENV", "test"}]
    if Map.get(options, :coverage), do: [{"MIX_COVERAGE", "true"} | base], else: base
  end

  # ---------------------------------------------------------------------------
  # Test Output Parsing
  # ---------------------------------------------------------------------------

  @doc false
  @spec parse_test_output(String.t()) :: map()
  def parse_test_output(output) do
    default = %{tests: 0, failures: 0, skipped: 0, finished: false}

    output
    |> String.split("\n")
    |> Enum.reduce(default, fn line, acc ->
      cond do
        Regex.match?(~r/\d+\s+tests?,\s+\d+\s+failures?/, line) ->
          parse_summary_line(line, acc)

        String.contains?(line, "Finished in") ->
          %{acc | finished: true}

        true ->
          acc
      end
    end)
  end

  defp parse_summary_line(line, acc) do
    tests =
      case Regex.run(~r/(\d+)\s+tests?/, line) do
        [_, n] -> String.to_integer(n)
        _ -> acc.tests
      end

    failures =
      case Regex.run(~r/(\d+)\s+failures?/, line) do
        [_, n] -> String.to_integer(n)
        _ -> acc.failures
      end

    skipped =
      case Regex.run(~r/(\d+)\s+skipped/, line) do
        [_, n] -> String.to_integer(n)
        _ -> acc.skipped
      end

    %{acc | tests: tests, failures: failures, skipped: skipped}
  end

  # ---------------------------------------------------------------------------
  # Coverage Analysis
  # ---------------------------------------------------------------------------

  @doc false
  @spec analyze_coverage([map()], [map()], keyword()) :: map()
  def analyze_coverage(apps, results, options) do
    threshold = Map.get(options, :coverage_threshold, 0.1)

    app_coverage =
      Enum.map(apps, fn app ->
        ratio =
          cond do
            app.source_count > 0 -> app.test_count / app.source_count
            app.test_count > 0 -> 1.0
            true -> 0.0
          end

        result = Enum.find(results, &(&1.app_name == app.name))

        %{
          app_name: app.name,
          test_files: app.test_count,
          source_files: app.source_count,
          coverage_ratio: ratio,
          below_threshold: ratio < threshold,
          has_tests: app.has_tests,
          passed: result != nil && result.status == :passed
        }
      end)

    gaps =
      app_coverage
      |> Enum.filter(& &1.below_threshold)
      |> Enum.sort_by(& &1.coverage_ratio)

    total_test_files = Enum.sum(Enum.map(app_coverage, & &1.test_files))
    total_source_files = Enum.sum(Enum.map(app_coverage, & &1.source_files))

    platform_ratio =
      if total_source_files > 0, do: total_test_files / total_source_files, else: 0.0

    %{
      analyzed: true,
      threshold: threshold,
      app_coverage: app_coverage,
      gaps: gaps,
      total_test_files: total_test_files,
      total_source_files: total_source_files,
      platform_ratio: platform_ratio,
      gap_count: length(gaps)
    }
  end

  # ---------------------------------------------------------------------------
  # Result Aggregation
  # ---------------------------------------------------------------------------

  @doc false
  @spec aggregate_results([map()], map(), integer()) :: map()
  def aggregate_results(results, coverage_analysis, start_time) do
    elapsed_ms = System.monotonic_time(:millisecond) - start_time

    passed_apps = Enum.count(results, &(&1.status == :passed))
    failed_apps = Enum.count(results, &(&1.status == :failed))
    error_apps = Enum.count(results, &(&1.status == :error))
    timeout_apps = Enum.count(results, &(&1.status == :timeout))
    crashed_apps = Enum.count(results, &(&1.status == :crashed))
    no_test_apps = Enum.count(results, &(&1.status == :no_tests))

    total_tests = Enum.sum(Enum.map(results, & &1.tests))
    total_failures = Enum.sum(Enum.map(results, & &1.failures))
    total_skipped = Enum.sum(Enum.map(results, & &1.skipped))

    failed_results =
      Enum.filter(results, &(&1.status in [:failed, :error, :timeout, :crashed]))

    slowest_apps =
      results
      |> Enum.filter(&(&1.status in [:passed, :failed, :error]))
      |> Enum.sort_by(&(-&1.duration_ms))
      |> Enum.take(5)

    overall_status =
      cond do
        failed_apps > 0 || error_apps > 0 || timeout_apps > 0 || crashed_apps > 0 -> :failed
        total_failures > 0 -> :failed
        passed_apps == 0 && no_test_apps == length(results) -> :no_tests
        true -> :passed
      end

    %{
      overall_status: overall_status,
      total_duration_ms: elapsed_ms,
      total_apps: length(results),
      passed_apps: passed_apps,
      failed_apps: failed_apps,
      error_apps: error_apps,
      timeout_apps: timeout_apps,
      crashed_apps: crashed_apps,
      no_test_apps: no_test_apps,
      total_tests: total_tests,
      total_passed_tests: total_tests - total_failures,
      total_failures: total_failures,
      total_skipped: total_skipped,
      failed_results: failed_results,
      slowest_apps: slowest_apps,
      coverage: coverage_analysis,
      timestamp: DateTime.utc_now()
    }
  end

  # ---------------------------------------------------------------------------
  # Human-Readable Output
  # ---------------------------------------------------------------------------

  defp print_banner do
    Mix.Shell.IO.info(String.duplicate("=", 70))
    Mix.Shell.IO.info("  PRISMATIC SUPREME UNIT RUNNER")
    Mix.Shell.IO.info("  NMND: No Mercy, No Doubts - Zero Tolerance Test Orchestrator")
    Mix.Shell.IO.info(String.duplicate("=", 70))
    Mix.Shell.IO.info("")
  end

  defp print_discovery_summary(apps) do
    apps_with_tests = Enum.count(apps, & &1.has_tests)
    total_test_files = Enum.sum(Enum.map(apps, & &1.test_count))
    total_source_files = Enum.sum(Enum.map(apps, & &1.source_count))

    Mix.Shell.IO.info("DISCOVERY SUMMARY")
    Mix.Shell.IO.info(String.duplicate("-", 40))
    Mix.Shell.IO.info("  Apps discovered     : #{length(apps)}")
    Mix.Shell.IO.info("  Apps with tests     : #{apps_with_tests}")
    Mix.Shell.IO.info("  Apps without tests  : #{length(apps) - apps_with_tests}")
    Mix.Shell.IO.info("  Total test files    : #{total_test_files}")
    Mix.Shell.IO.info("  Total source files  : #{total_source_files}")
    Mix.Shell.IO.info("")
  end

  defp print_dry_run_report(apps) do
    Mix.Shell.IO.info("DRY RUN - Test Discovery Report")
    Mix.Shell.IO.info(String.duplicate("=", 70))
    Mix.Shell.IO.info("")

    apps
    |> Enum.group_by(&if &1.has_tests, do: :with_tests, else: :without_tests)
    |> Enum.sort_by(fn {k, _} -> k end)
    |> Enum.each(fn {group, group_apps} ->
      label = if group == :with_tests, do: "WITH TESTS", else: "WITHOUT TESTS"
      Mix.Shell.IO.info("#{label} (#{length(group_apps)}):")
      Mix.Shell.IO.info(String.duplicate("-", 40))

      Enum.each(group_apps, fn app ->
        cats = app.categories |> Enum.map(&to_string/1) |> Enum.join(", ")

        Mix.Shell.IO.info(
          "  #{String.pad_trailing(app.name, 42)} " <>
            "#{String.pad_trailing("#{app.test_count}t/#{app.source_count}s", 12)} [#{cats}]"
        )
      end)

      Mix.Shell.IO.info("")
    end)

    Mix.Shell.IO.info("Total: #{length(apps)} apps. No tests executed.")
  end

  defp print_app_result(result) do
    status_label =
      case result.status do
        :passed -> "PASS"
        :failed -> "FAIL"
        :error -> "ERR "
        :timeout -> "TIME"
        :no_tests -> "    "
        :crashed -> "CRSH"
        _ -> "??? "
      end

    tests_str =
      case result.status do
        :no_tests -> "(no tests)"
        _ -> "#{result.tests} tests, #{result.failures} failed"
      end

    Mix.Shell.IO.info(
      "  [#{status_label}] #{String.pad_trailing(result.app_name, 40)} " <>
        "#{String.pad_trailing(tests_str, 28)} #{format_duration(result.duration_ms)}"
    )
  end

  defp print_verbose_output(app_name, output) do
    Mix.Shell.IO.info("")
    Mix.Shell.IO.info("  --- Output: #{app_name} ---")
    output |> String.split("\n") |> Enum.each(&Mix.Shell.IO.info("  #{&1}"))
    Mix.Shell.IO.info("  --- End ---")
    Mix.Shell.IO.info("")
  end

  defp print_human_report(summary, results, coverage_analysis, options) do
    Mix.Shell.IO.info("")
    Mix.Shell.IO.info(String.duplicate("=", 70))
    Mix.Shell.IO.info("  UNIT TEST EXECUTION COMPLETE")
    Mix.Shell.IO.info(String.duplicate("=", 70))
    Mix.Shell.IO.info("")

    print_overall_status(summary)
    print_results_table(summary)

    if summary.failed_results != [] do
      print_failures_detail(summary.failed_results, options)
    end

    if summary.slowest_apps != [] do
      print_slowest_apps(summary.slowest_apps)
    end

    if coverage_analysis.analyzed do
      print_coverage_report(coverage_analysis)
    end

    print_apps_without_tests(results)
    print_nmnd_verdict(summary)
  end

  defp print_overall_status(summary) do
    status_str =
      case summary.overall_status do
        :passed -> "PASSED"
        :failed -> "FAILED"
        :no_tests -> "NO TESTS FOUND"
        _ -> "UNKNOWN"
      end

    Mix.Shell.IO.info("Overall Status  : #{status_str}")
    Mix.Shell.IO.info("Total Duration  : #{format_duration(summary.total_duration_ms)}")
    Mix.Shell.IO.info("Timestamp       : #{DateTime.to_string(summary.timestamp)}")
    Mix.Shell.IO.info("")
  end

  defp print_results_table(summary) do
    Mix.Shell.IO.info("APPLICATION RESULTS")
    Mix.Shell.IO.info(String.duplicate("-", 40))
    Mix.Shell.IO.info("  Total apps      : #{summary.total_apps}")
    Mix.Shell.IO.info("  Passed          : #{summary.passed_apps}")
    Mix.Shell.IO.info("  Failed          : #{summary.failed_apps}")
    Mix.Shell.IO.info("  Errors          : #{summary.error_apps}")
    Mix.Shell.IO.info("  Timeouts        : #{summary.timeout_apps}")
    Mix.Shell.IO.info("  No-test apps    : #{summary.no_test_apps}")
    Mix.Shell.IO.info("")
    Mix.Shell.IO.info("TEST COUNTS")
    Mix.Shell.IO.info(String.duplicate("-", 40))
    Mix.Shell.IO.info("  Total tests     : #{summary.total_tests}")
    Mix.Shell.IO.info("  Passed tests    : #{summary.total_passed_tests}")
    Mix.Shell.IO.info("  Failed tests    : #{summary.total_failures}")
    Mix.Shell.IO.info("  Skipped tests   : #{summary.total_skipped}")
    Mix.Shell.IO.info("")
  end

  defp print_failures_detail(failed_results, options) do
    Mix.Shell.IO.info("FAILURES (#{length(failed_results)} app(s))")
    Mix.Shell.IO.info(String.duplicate("=", 70))

    Enum.each(failed_results, fn result ->
      Mix.Shell.IO.info("")
      Mix.Shell.IO.info("  App      : #{result.app_name}")
      Mix.Shell.IO.info("  Status   : #{result.status}")
      Mix.Shell.IO.info("  Tests    : #{result.tests} total, #{result.failures} failed")
      Mix.Shell.IO.info("  Exit code: #{result.exit_code}")
      Mix.Shell.IO.info("  Duration : #{format_duration(result.duration_ms)}")

      if options[:verbose] || result.status in [:error, :timeout, :crashed] do
        output_str = result.error_output || result.output || ""

        if output_str != "" do
          Mix.Shell.IO.info("")
          Mix.Shell.IO.info("  Output (last 30 lines):")

          output_str
          |> String.split("\n")
          |> Enum.take(-30)
          |> Enum.each(&Mix.Shell.IO.info("    #{&1}"))
        end
      end

      Mix.Shell.IO.info("")
    end)

    Mix.Shell.IO.info(String.duplicate("=", 70))
    Mix.Shell.IO.info("")
  end

  defp print_slowest_apps(slowest_apps) do
    Mix.Shell.IO.info("SLOWEST APPS (Top 5)")
    Mix.Shell.IO.info(String.duplicate("-", 40))

    slowest_apps
    |> Enum.with_index(1)
    |> Enum.each(fn {app, rank} ->
      Mix.Shell.IO.info(
        "  #{rank}. #{String.pad_trailing(app.app_name, 40)} " <>
          "#{String.pad_trailing(format_duration(app.duration_ms), 12)} [#{app.status}]"
      )
    end)

    Mix.Shell.IO.info("")
  end

  defp print_coverage_report(coverage) do
    Mix.Shell.IO.info("STRUCTURAL COVERAGE ANALYSIS")
    Mix.Shell.IO.info(String.duplicate("-", 40))
    Mix.Shell.IO.info("  Platform ratio  : #{format_ratio(coverage.platform_ratio)}")
    Mix.Shell.IO.info("  Total test files: #{coverage.total_test_files}")
    Mix.Shell.IO.info("  Total src files : #{coverage.total_source_files}")
    Mix.Shell.IO.info("  Threshold       : #{format_ratio(coverage.threshold)}")
    Mix.Shell.IO.info("  Coverage gaps   : #{coverage.gap_count}")

    if coverage.gap_count > 0 do
      Mix.Shell.IO.info("")
      Mix.Shell.IO.info("  GAPS (below #{format_ratio(coverage.threshold)}):")

      coverage.gaps
      |> Enum.take(20)
      |> Enum.each(fn gap ->
        Mix.Shell.IO.info(
          "    #{String.pad_trailing(gap.app_name, 42)} " <>
            "#{String.pad_trailing(format_ratio(gap.coverage_ratio), 8)} " <>
            "(#{gap.test_files}t / #{gap.source_files}s)"
        )
      end)

      if coverage.gap_count > 20 do
        Mix.Shell.IO.info("    ... and #{coverage.gap_count - 20} more")
      end
    end

    Mix.Shell.IO.info("")
  end

  defp print_apps_without_tests(results) do
    no_test_apps = Enum.filter(results, &(&1.status == :no_tests))

    if no_test_apps != [] do
      Mix.Shell.IO.info("APPS WITHOUT TESTS (#{length(no_test_apps)})")
      Mix.Shell.IO.info(String.duplicate("-", 40))

      no_test_apps
      |> Enum.chunk_every(4)
      |> Enum.each(fn chunk ->
        line = chunk |> Enum.map(& &1.app_name) |> Enum.join("  ")
        Mix.Shell.IO.info("  #{line}")
      end)

      Mix.Shell.IO.info("")
    end
  end

  defp print_nmnd_verdict(summary) do
    Mix.Shell.IO.info(String.duplicate("=", 70))

    case summary.overall_status do
      :passed ->
        Mix.Shell.IO.info("  NMND VERDICT: COMPLIANT")
        Mix.Shell.IO.info("  All tests passed. Zero failures. Platform integrity confirmed.")

      :failed ->
        Mix.Shell.IO.info("  NMND VERDICT: VIOLATION DETECTED")
        Mix.Shell.IO.info("  #{summary.failed_apps} app(s) with failures.")
        Mix.Shell.IO.info("  #{summary.total_failures} test failure(s) detected.")

      :no_tests ->
        Mix.Shell.IO.info("  NMND VERDICT: NO TESTS")
        Mix.Shell.IO.info("  No test files found. All apps require test coverage.")

      _ ->
        Mix.Shell.IO.info("  NMND VERDICT: INDETERMINATE")
    end

    Mix.Shell.IO.info(String.duplicate("=", 70))
    Mix.Shell.IO.info("")
  end

  # ---------------------------------------------------------------------------
  # JSON Output
  # ---------------------------------------------------------------------------

  defp print_json_report(summary, results) do
    report = %{
      overall_status: summary.overall_status,
      nmnd_compliant: summary.overall_status == :passed,
      timestamp: DateTime.to_iso8601(summary.timestamp),
      duration_ms: summary.total_duration_ms,
      apps: %{
        total: summary.total_apps,
        passed: summary.passed_apps,
        failed: summary.failed_apps,
        errors: summary.error_apps,
        timeouts: summary.timeout_apps,
        no_tests: summary.no_test_apps
      },
      tests: %{
        total: summary.total_tests,
        passed: summary.total_passed_tests,
        failures: summary.total_failures,
        skipped: summary.total_skipped
      },
      coverage:
        if summary.coverage.analyzed do
          %{
            platform_ratio: summary.coverage.platform_ratio,
            threshold: summary.coverage.threshold,
            gap_count: summary.coverage.gap_count,
            total_test_files: summary.coverage.total_test_files,
            total_source_files: summary.coverage.total_source_files
          }
        else
          nil
        end,
      results:
        Enum.map(results, fn r ->
          %{
            app: r.app_name,
            status: r.status,
            tests: r.tests,
            failures: r.failures,
            skipped: r.skipped,
            duration_ms: r.duration_ms,
            exit_code: r.exit_code,
            test_files: r.test_count,
            source_files: r.source_count
          }
        end)
    }

    Mix.Shell.IO.info(Jason.encode!(report, pretty: true))
  end

  # ---------------------------------------------------------------------------
  # NMND Enforcement
  # ---------------------------------------------------------------------------

  @doc false
  @spec enforce_nmnd(map(), keyword()) :: :ok
  def enforce_nmnd(summary, options) do
    strict = Keyword.get(options, :strict, true)

    case summary.overall_status do
      :passed ->
        :ok

      :no_tests ->
        :ok

      :failed when strict ->
        unless Map.get(options, :json) do
          Mix.Shell.IO.info("")
          Mix.Shell.IO.info("NMND ENFORCEMENT TRIGGERED")
          Mix.Shell.IO.info(String.duplicate("-", 40))
          Mix.Shell.IO.info("Failed apps  : #{summary.failed_apps}")
          Mix.Shell.IO.info("Failed tests : #{summary.total_failures}")
          Mix.Shell.IO.info("Exiting with code 1.")
          Mix.Shell.IO.info("")
        end

        System.halt(1)

      _ ->
        :ok
    end
  end

  # ---------------------------------------------------------------------------
  # Utilities
  # ---------------------------------------------------------------------------

  @doc false
  @spec format_duration(integer()) :: String.t()
  def format_duration(ms) when is_integer(ms) and ms >= 0 do
    cond do
      ms >= 60_000 ->
        minutes = div(ms, 60_000)
        seconds = Float.round(rem(ms, 60_000) / 1000.0, 1)
        "#{minutes}m #{seconds}s"

      ms >= 1_000 ->
        "#{Float.round(ms / 1000.0, 2)}s"

      true ->
        "#{ms}ms"
    end
  end

  def format_duration(ms), do: "#{ms}ms"

  @doc false
  @spec format_ratio(number()) :: String.t()
  def format_ratio(ratio) when is_number(ratio) do
    "#{Float.round(ratio * 100, 1)}%"
  end

  def format_ratio(_), do: "N/A"

  # ---------------------------------------------------------------------------
  # Help
  # ---------------------------------------------------------------------------

  defp show_help do
    Mix.Shell.IO.info("""
    Supreme Unit Runner - Prismatic Platform NMND Test Orchestrator

    USAGE:
        mix test.supreme.unit_runner [options]

    APP SELECTION:
        --app, -a <name>            Run only the specified app
        --exclude-app <name>        Exclude an app (repeatable)

    EXECUTION CONTROL:
        --concurrency, -c <n>       Max parallel workers (default: schedulers - 1)
        --timeout, -t <ms>          Per-app timeout in ms (default: 120000)
        --only <tag>                Pass --only <tag> to each mix test
        --exclude <tag>             Pass --exclude <tag> to each mix test
        --seed <n>                  Pass --seed <n> to each mix test
        --trace                     Pass --trace to each mix test
        --dry-run, -d               Discover apps/tests without executing

    COVERAGE:
        --coverage                  Enable structural coverage analysis
        --coverage-threshold <f>    Gap threshold 0.0-1.0 (default: 0.1)

    OUTPUT:
        --json, -j                  Machine-readable JSON output
        --quiet, -q                 Final summary only
        --verbose, -v               Show full output for failed apps

    NMND ENFORCEMENT:
        --strict, -s                Exit 1 on failure (default: enabled)
        --no-strict                 Disable NMND exit enforcement

    EXAMPLES:
        mix test.supreme.unit_runner
        mix test.supreme.unit_runner --dry-run
        mix test.supreme.unit_runner --app prismatic_web
        mix test.supreme.unit_runner --concurrency 8 --coverage
        mix test.supreme.unit_runner --json > results.json
    """)
  end
end
