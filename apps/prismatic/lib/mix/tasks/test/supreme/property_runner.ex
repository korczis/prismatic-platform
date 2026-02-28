defmodule Mix.Tasks.Test.Supreme.PropertyRunner do
  @moduledoc """
  StreamData property-based testing coverage analysis and execution for the Supreme testing framework.

  Discovers property test files across umbrella apps, executes them, scans source modules
  for coverage gaps, and reports property test coverage metrics.

  Called by the Supreme coordinator via `execute/2`.
  """

  require Logger

  @property_test_patterns [
    "test/**/*property*test.exs",
    "test/**/*prop_test.exs",
    "test/property/**/*.exs"
  ]

  @property_source_markers [
    "use ExUnitProperties",
    "use PropCheck",
    "property \"",
    "check all(",
    "StreamData."
  ]

  @source_candidate_markers [
    "defp validate_",
    "defp transform_",
    "defp encode_",
    "defp decode_",
    "defp parse_",
    "defp normalize_",
    "defp sanitize_",
    "defp convert_",
    "defp format_",
    "defp build_"
  ]

  @spec execute([String.t()], keyword()) :: map()
  def execute(apps, opts) do
    start_ts = System.monotonic_time(:millisecond)
    verbose = Keyword.get(opts, :verbose, false)
    parallel = Keyword.get(opts, :parallel, false)
    coverage_target = Keyword.get(opts, :coverage_target, 50.0)
    nmnd = Keyword.get(opts, :nmnd_enforcement, :blocking)

    project_root = File.cwd!()

    app_analyses =
      if parallel do
        apps
        |> Task.async_stream(&analyse_app(&1, project_root, verbose),
          ordered: false,
          timeout: 120_000
        )
        |> Enum.map(fn {:ok, result} -> result end)
      else
        Enum.map(apps, &analyse_app(&1, project_root, verbose))
      end

    apps_with = Enum.filter(app_analyses, & &1.has_property_tests)
    apps_without = Enum.reject(app_analyses, & &1.has_property_tests)
    apps_needing = Enum.filter(app_analyses, & &1.should_have_property_tests)

    test_results =
      if parallel do
        apps_with
        |> Task.async_stream(&run_property_tests(&1, verbose), ordered: false, timeout: 300_000)
        |> Enum.map(fn {:ok, result} -> result end)
      else
        Enum.map(apps_with, &run_property_tests(&1, verbose))
      end

    total_properties =
      test_results
      |> Enum.map(& &1.properties_run)
      |> Enum.sum()

    all_passed = Enum.all?(test_results, & &1.passed)

    denominator = max(length(apps_needing), 1)
    coverage_pct = Float.round(length(apps_with) / denominator * 100.0, 2)

    if verbose do
      report_summary(apps_with, apps_without, apps_needing, test_results, coverage_pct, nmnd)
    end

    success =
      all_passed and
        (nmnd not in [:blocking, :supreme] or coverage_pct >= coverage_target)

    duration_ms = System.monotonic_time(:millisecond) - start_ts

    %{
      type: :property,
      success: success,
      properties_tested: total_properties,
      apps_with_property_tests: length(apps_with),
      apps_without_property_tests: length(apps_without),
      coverage_percentage: coverage_pct,
      duration_ms: duration_ms
    }
  end

  # ---------------------------------------------------------------------------
  # Per-app analysis
  # ---------------------------------------------------------------------------

  defp analyse_app(app_name, project_root, verbose) do
    app_path = Path.join([project_root, "apps", app_name])

    if File.dir?(app_path) do
      property_files = discover_property_test_files(app_path)
      candidate_modules = discover_source_candidates(app_path)
      should_have = length(candidate_modules) >= 3

      if verbose do
        Logger.info(
          "[PropertyRunner] #{app_name}: #{length(property_files)} property files, " <>
            "#{length(candidate_modules)} source candidates, should_have=#{should_have}"
        )
      end

      %{
        app: app_name,
        path: app_path,
        has_property_tests: length(property_files) > 0,
        should_have_property_tests: should_have,
        property_test_files: property_files,
        source_candidate_modules: candidate_modules
      }
    else
      if verbose, do: Logger.warning("[PropertyRunner] app path not found: #{app_name}")

      %{
        app: app_name,
        path: nil,
        has_property_tests: false,
        should_have_property_tests: false,
        property_test_files: [],
        source_candidate_modules: []
      }
    end
  end

  # ---------------------------------------------------------------------------
  # File discovery
  # ---------------------------------------------------------------------------

  defp discover_property_test_files(app_path) do
    glob_matches =
      @property_test_patterns
      |> Enum.flat_map(fn pattern ->
        Path.wildcard(Path.join(app_path, pattern))
      end)
      |> Enum.uniq()

    content_matches =
      find_test_files(app_path)
      |> Enum.filter(&file_contains_property_patterns?/1)

    (glob_matches ++ content_matches)
    |> Enum.uniq()
    |> Enum.filter(&File.regular?/1)
  end

  defp find_test_files(app_path) do
    test_dir = Path.join(app_path, "test")

    if File.dir?(test_dir) do
      Path.wildcard(Path.join(test_dir, "**/*.exs"))
    else
      []
    end
  end

  defp file_contains_property_patterns?(file_path) do
    case File.read(file_path) do
      {:ok, content} ->
        Enum.any?(@property_source_markers, &String.contains?(content, &1))

      {:error, _} ->
        false
    end
  end

  # ---------------------------------------------------------------------------
  # Source candidate scanning
  # ---------------------------------------------------------------------------

  defp discover_source_candidates(app_path) do
    lib_dir = Path.join(app_path, "lib")

    if File.dir?(lib_dir) do
      Path.wildcard(Path.join(lib_dir, "**/*.ex"))
      |> Enum.filter(&source_file_is_candidate?/1)
    else
      []
    end
  end

  defp source_file_is_candidate?(file_path) do
    case File.read(file_path) do
      {:ok, content} ->
        pattern_hits =
          @source_candidate_markers
          |> Enum.count(&String.contains?(content, &1))

        pattern_hits >= 2

      {:error, _} ->
        false
    end
  end

  # ---------------------------------------------------------------------------
  # Test execution
  # ---------------------------------------------------------------------------

  defp run_property_tests(%{path: nil, app: app_name}, _verbose) do
    %{app: app_name, passed: true, properties_run: 0, failures: []}
  end

  defp run_property_tests(%{app: app_name, path: path} = analysis, verbose) do
    if verbose, do: Logger.info("[PropertyRunner] running property tests for #{app_name}")

    try do
      {output, exit_code} =
        System.cmd(
          "mix",
          ["test", "--only", "property"],
          cd: path,
          stderr_to_stdout: true,
          env: [{"MIX_ENV", "test"}]
        )

      properties_run = parse_properties_run(output)
      failures = parse_failures(output)
      passed = exit_code == 0

      if verbose and not passed do
        Logger.warning("[PropertyRunner] #{app_name} property tests FAILED")
      end

      %{
        app: app_name,
        passed: passed,
        properties_run: properties_run,
        failures: failures,
        property_files: analysis.property_test_files
      }
    rescue
      e ->
        Logger.error(
          "[PropertyRunner] failed to run tests for #{app_name}: #{Exception.message(e)}"
        )

        %{
          app: app_name,
          passed: false,
          properties_run: 0,
          failures: [Exception.message(e)],
          property_files: analysis.property_test_files
        }
    end
  end

  # ---------------------------------------------------------------------------
  # Output parsing
  # ---------------------------------------------------------------------------

  defp parse_properties_run(output) do
    case Regex.run(~r/(\d+)\s+tests?/, output) do
      [_, count_str] -> String.to_integer(count_str)
      _ -> 0
    end
  end

  defp parse_failures(output) do
    failure_regex = ~r/\d+\)\s+(?:property|test)\s+"([^"]+)"/

    Regex.scan(failure_regex, output, capture: :all_but_first)
    |> Enum.map(fn [name] -> name end)
  end

  # ---------------------------------------------------------------------------
  # Reporting
  # ---------------------------------------------------------------------------

  defp report_summary(apps_with, apps_without, apps_needing, test_results, coverage_pct, nmnd) do
    Logger.info("[PropertyRunner] === Property Test Coverage Report ===")
    Logger.info("[PropertyRunner] Apps with property tests : #{length(apps_with)}")
    Logger.info("[PropertyRunner] Apps without property tests: #{length(apps_without)}")
    Logger.info("[PropertyRunner] Apps that should have tests: #{length(apps_needing)}")
    Logger.info("[PropertyRunner] Coverage: #{coverage_pct}%")

    total_props =
      test_results
      |> Enum.map(& &1.properties_run)
      |> Enum.sum()

    failed_apps =
      test_results
      |> Enum.reject(& &1.passed)
      |> Enum.map(& &1.app)

    Logger.info("[PropertyRunner] Total properties exercised: #{total_props}")

    if length(failed_apps) > 0 do
      Logger.warning("[PropertyRunner] FAILED apps: #{Enum.join(failed_apps, ", ")}")
    end

    gaps =
      apps_needing
      |> Enum.reject(fn a -> Enum.any?(apps_with, &(&1.app == a.app)) end)
      |> Enum.map(& &1.app)

    if length(gaps) > 0 do
      severity = if nmnd in [:blocking, :supreme], do: :error, else: :warning

      Logger.log(
        severity,
        "[PropertyRunner] Missing property tests in: #{Enum.join(gaps, ", ")}"
      )
    end

    :ok
  end
end
