defmodule Mix.Tasks.Test.Coverage.Check do
  @moduledoc """
  Verifies test coverage meets defined thresholds.

  ## Usage

      # Check overall coverage with default 80% threshold
      mix test.coverage.check

      # Check with custom threshold
      mix test.coverage.check --threshold 90

      # Check specific apps
      mix test.coverage.check --apps prismatic_core,prismatic_agents

      # Generate coverage report and check
      mix test.coverage.check --generate

      # Output JSON report
      mix test.coverage.check --json coverage-report.json

  ## Thresholds

  Default thresholds by app (configurable in config/test.exs):

  - Overall: 80%
  - prismatic_core: 90%
  - prismatic_storage_core: 90%
  - prismatic_agents: 85%
  - prismatic_web: 75%
  - prismatic_mcp: 80%

  ## Exit Codes

  - 0: All coverage thresholds met
  - 1: One or more thresholds not met
  - 2: Coverage data unavailable
  """

  use Mix.Task

  @shortdoc "Verify test coverage meets thresholds"

  @requirements ["app.config"]

  @default_threshold 80

  @default_app_thresholds %{
    prismatic_core: 90,
    prismatic_storage_core: 90,
    prismatic_agents: 85,
    prismatic_web: 75,
    prismatic_mcp: 80,
    prismatic_ir_pvm: 80,
    prismatic_osint_core: 75
  }

  @impl Mix.Task
  @spec run(list()) :: term()
  @doc """
  Executes run.

    iex> Mix.Tasks.Test.Coverage.Check.run(arg_1)
    result

    iex> Mix.Tasks.Test.Coverage.Check.run(arg_2)
    result

    iex> Mix.Tasks.Test.Coverage.Check.run(arg_3)
    result
  """
  def run(args) do
    {opts, _rest} =
      OptionParser.parse!(args,
        strict: [
          threshold: :integer,
          apps: :string,
          generate: :boolean,
          json: :string,
          verbose: :boolean
        ]
      )

    overall_threshold = Map.get(opts, :threshold) || @default_threshold
    target_apps = parse_apps(Map.get(opts, :apps))
    verbose = Map.get(opts, :verbose, false)

    # Generate coverage if requested
    if Map.get(opts, :generate) do
      Mix.shell().info("Generating coverage report...")
      run_coverage()
    end

    # Load coverage data
    coverage_data = load_coverage_data()

    case coverage_data do
      {:ok, data} ->
        results = analyze_coverage(data, overall_threshold, target_apps, verbose)

        # Output JSON if requested
        if json_path = Map.get(opts, :json) do
          write_json_report(results, json_path)
        end

        output_results(results, verbose)

        if results.passed do
          Mix.shell().info("\n[PASS] All coverage thresholds met!")
          :ok
        else
          Mix.shell().error("\n[FAIL] Coverage thresholds not met")
          exit({:shutdown, 1})
        end

      {:error, reason} ->
        Mix.shell().error("Failed to load coverage data: #{reason}")
        Mix.shell().info("Run with --generate to create coverage report first")
        exit({:shutdown, 2})
    end
  end

  # ===========================================================================
  # Coverage Generation
  # ===========================================================================

  defp run_coverage do
    case System.cmd("mix", ["test", "--cover"], stderr_to_stdout: true) do
      {output, 0} ->
        Mix.shell().info("Coverage report generated successfully")
        {:ok, output}

      {output, exit_code} ->
        Mix.shell().error("Tests failed with exit code #{exit_code}")
        {:error, output}
    end
  end

  # ===========================================================================
  # Coverage Loading
  # ===========================================================================

  defp load_coverage_data do
    # Try multiple sources for coverage data
    cond do
      File.exists?("cover/excoveralls.json") ->
        load_excoveralls_json()

      File.exists?("cover/modules.json") ->
        load_modules_json()

      File.exists?("cover") ->
        load_from_cover_directory()

      true ->
        {:error, "No coverage data found. Run `mix test --cover` or `mix coveralls`"}
    end
  end

  defp load_excoveralls_json do
    case File.read("cover/excoveralls.json") do
      {:ok, content} ->
        case Jason.decode(content) do
          {:ok, data} -> {:ok, parse_excoveralls_data(data)}
          {:error, _} -> {:error, "Invalid JSON in excoveralls.json"}
        end

      {:error, reason} ->
        {:error, "Failed to read excoveralls.json: #{inspect(reason)}"}
    end
  end

  defp load_modules_json do
    case File.read("cover/modules.json") do
      {:ok, content} ->
        case Jason.decode(content) do
          {:ok, data} -> {:ok, parse_modules_data(data)}
          {:error, _} -> {:error, "Invalid JSON in modules.json"}
        end

      {:error, reason} ->
        {:error, "Failed to read modules.json: #{inspect(reason)}"}
    end
  end

  defp load_from_cover_directory do
    # Parse HTML coverage files if available
    html_files = Path.wildcard("cover/*.html")

    if html_files == [] do
      {:error, "No coverage HTML files found"}
    else
      # Extract coverage from HTML files (basic parsing)
      coverage_data =
        html_files
        |> Enum.map(&parse_html_coverage/1)
        |> Enum.reject(&is_nil/1)
        |> Map.new()

      if coverage_data == %{} do
        {:error, "Could not parse coverage from HTML files"}
      else
        {:ok, %{modules: coverage_data, overall: calculate_overall(coverage_data)}}
      end
    end
  end

  defp parse_html_coverage(file_path) do
    content = File.read!(file_path)

    # Extract module name from filename
    module_name =
      file_path
      |> Path.basename(".html")
      |> String.replace("-", ".")

    # Extract coverage percentage from HTML
    case Regex.run(~r/Coverage:\s*([\d.]+)%/, content) do
      [_, percentage] ->
        {module_name, String.to_float(percentage)}

      nil ->
        nil
    end
  rescue
    _ -> nil
  end

  # ===========================================================================
  # Data Parsing
  # ===========================================================================

  defp parse_excoveralls_data(%{"source_files" => files}) do
    modules =
      files
      |> Enum.map(fn file ->
        module_name = extract_module_name(file["name"])
        coverage = calculate_file_coverage(file["coverage"])
        {module_name, coverage}
      end)
      |> Map.new()

    %{
      modules: modules,
      overall: calculate_overall(modules)
    }
  end

  defp parse_excoveralls_data(_), do: %{modules: %{}, overall: 0.0}

  defp parse_modules_data(data) when is_map(data) do
    modules =
      data
      |> Enum.map(fn {module, coverage_data} ->
        coverage =
          case coverage_data do
            %{"percentage" => pct} -> pct
            pct when is_number(pct) -> pct
            _ -> 0.0
          end

        {module, coverage}
      end)
      |> Map.new()

    %{
      modules: modules,
      overall: calculate_overall(modules)
    }
  end

  defp parse_modules_data(_), do: %{modules: %{}, overall: 0.0}

  defp extract_module_name(file_path) do
    file_path
    |> Path.basename(".ex")
    |> Macro.camelize()
  end

  defp calculate_file_coverage(nil), do: 0.0

  defp calculate_file_coverage(coverage_list) when is_list(coverage_list) do
    _total_lines = length(coverage_list)
    covered_lines = Enum.count(coverage_list, &(&1 != nil and &1 > 0))
    relevant_lines = Enum.count(coverage_list, &(&1 != nil))

    if relevant_lines > 0 do
      Float.round(covered_lines / relevant_lines * 100, 2)
    else
      100.0
    end
  end

  defp calculate_file_coverage(_), do: 0.0

  defp calculate_overall(modules) when is_map(modules) do
    if modules == %{} do
      0.0
    else
      total = Enum.reduce(modules, 0.0, fn {_, coverage}, acc -> acc + coverage end)
      Float.round(total / map_size(modules), 2)
    end
  end

  # ===========================================================================
  # Coverage Analysis
  # ===========================================================================

  defp analyze_coverage(data, overall_threshold, target_apps, verbose) do
    # Check overall threshold
    overall_result = %{
      name: "Overall",
      coverage: data.overall,
      threshold: overall_threshold,
      passed: data.overall >= overall_threshold
    }

    # Check per-app thresholds
    app_results =
      get_app_thresholds(target_apps)
      |> Enum.map(fn {app, threshold} ->
        app_coverage = get_app_coverage(data.modules, app)

        %{
          name: Atom.to_string(app),
          coverage: app_coverage,
          threshold: threshold,
          passed: app_coverage >= threshold
        }
      end)

    all_results = [overall_result | app_results]
    all_passed = Enum.all?(all_results, & &1.passed)

    %{
      results: all_results,
      passed: all_passed,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      modules: if(verbose, do: data.modules, else: %{})
    }
  end

  defp get_app_thresholds(nil), do: @default_app_thresholds

  defp get_app_thresholds(apps) when is_list(apps) do
    Map.take(@default_app_thresholds, apps)
  end

  defp get_app_coverage(modules, app) do
    app_prefix = Atom.to_string(app) |> Macro.camelize()

    app_modules =
      modules
      |> Enum.filter(fn {name, _} ->
        String.starts_with?(name, app_prefix)
      end)

    if app_modules == [] do
      0.0
    else
      total = Enum.reduce(app_modules, 0.0, fn {_, coverage}, acc -> acc + coverage end)
      Float.round(total / length(app_modules), 2)
    end
  end

  # ===========================================================================
  # Output
  # ===========================================================================

  defp output_results(results, verbose) do
    Mix.shell().info("\n" <> String.duplicate("=", 60))
    Mix.shell().info("TEST COVERAGE CHECK RESULTS")
    Mix.shell().info(String.duplicate("=", 60) <> "\n")

    Enum.each(results.results, fn result ->
      status = if result.passed, do: "[PASS]", else: "[FAIL]"
      color = if result.passed, do: :green, else: :red

      message =
        "#{status} #{String.pad_trailing(result.name, 25)} " <>
          "#{Float.round(result.coverage, 1)}% (threshold: #{result.threshold}%)"

      Mix.shell().info(IO.ANSI.format([color, message]))
    end)

    if verbose and map_size(results.modules) > 0 do
      Mix.shell().info("\n" <> String.duplicate("-", 60))
      Mix.shell().info("DETAILED MODULE COVERAGE")
      Mix.shell().info(String.duplicate("-", 60) <> "\n")

      results.modules
      |> Enum.sort_by(fn {_, coverage} -> coverage end)
      |> Enum.take(20)
      |> Enum.each(fn {module, coverage} ->
        Mix.shell().info("  #{String.pad_trailing(module, 50)} #{coverage}%")
      end)
    end

    Mix.shell().info("\n" <> String.duplicate("=", 60))
  end

  defp write_json_report(results, path) do
    json = Jason.encode!(results, pretty: true)
    File.write!(path, json)
    Mix.shell().info("Coverage report written to: #{path}")
  end

  # ===========================================================================
  # Helpers
  # ===========================================================================

  defp parse_apps(nil), do: nil

  defp parse_apps(apps_string) do
    # Get valid app atoms from the default thresholds (compile-time defined)
    valid_apps = Map.keys(@default_app_thresholds)

    apps_string
    |> String.split(",")
    |> Enum.map(&String.trim/1)
    |> Enum.map(&safe_app_atom(&1, valid_apps))
    |> Enum.reject(&is_nil/1)
  end

  # Safe app atom conversion - validates against known umbrella apps
  defp safe_app_atom(app_str, valid_apps) do
    try do
      atom = String.to_existing_atom(app_str)
      if atom in valid_apps, do: atom, else: nil
    rescue
      ArgumentError ->
        Mix.shell().error("Unknown app: #{app_str}. Valid apps: #{inspect(valid_apps)}")
        nil
    end
  end
end
