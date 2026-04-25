defmodule Mix.Tasks.Sparkline.CoreTest do
  @moduledoc """
  Local test harness for Sparkline CORE without UI.

  Tests CORE responses on JSON input, prints human-readable summaries,
  verifies determinism across N runs, and saves raw output.

  ## Usage

      mix sparkline.core_test --input ./sparkline_samples/sample1.json --runs 10 --mode core

  ## Options

    * `--input` - Path to JSON input file (required)
    * `--runs` - Number of runs to test determinism (default: 3)
    * `--mode` - Analysis mode: lite or core (default: core)

  ## Output

  Prints run time, mode, top scenarios, confidence score, platform gates,
  and determinism check result. Saves full raw output to ./tmp/sparkline_core_last.json
  """

  use Mix.Task

  require Logger

  @shortdoc "Test Sparkline CORE locally with determinism verification"

  @default_runs 3
  @timeout_ms 35_000  # 30s CORE timeout + 5s buffer

  def run(args) do
    {opts, _argv} = OptionParser.parse!(args,
      strict: [input: :string, runs: :integer, mode: :string],
      aliases: [i: :input, r: :runs, m: :mode]
    )

    input_file = Keyword.get(opts, :input) ||
      Mix.raise("--input is required. Example: --input ./sparkline_samples/sample1.json")

    runs = Keyword.get(opts, :runs, @default_runs)
    mode = parse_mode(Keyword.get(opts, :mode, "core"))

    if runs < 1 or runs > 50 do
      Mix.raise("--runs must be between 1 and 50, got: #{runs}")
    end

    # Ensure tmp directory exists
    File.mkdir_p!("./tmp")

    Mix.shell().info("🧪 Sparkline CORE Test Harness")
    Mix.shell().info("Input: #{input_file}")
    Mix.shell().info("Runs: #{runs}")
    Mix.shell().info("Mode: #{mode}")
    Mix.shell().info("")

    # Start minimal application dependencies
    start_dependencies()

    # Load and validate JSON input
    request = load_and_validate_input(input_file, mode)

    # Run CORE analysis N times
    {results, total_duration} = run_core_analysis(request, runs)

    # Check determinism
    determinism_result = check_determinism(results)

    # Print summary
    print_summary(results, total_duration, determinism_result, mode)

    # Save last result to file
    save_last_result(List.last(results))

    # Exit with appropriate code
    case determinism_result do
      :pass -> :ok
      :fail -> Mix.raise("Determinism check FAILED")
    end
  end

  defp parse_mode("lite"), do: :lite
  defp parse_mode("core"), do: :core
  defp parse_mode("l"), do: :lite
  defp parse_mode("c"), do: :core
  defp parse_mode(mode), do: Mix.raise("Invalid mode '#{mode}'. Use 'lite' or 'core'")

  defp start_dependencies do
    # Start minimal dependencies for CORE analysis
    Mix.shell().info("🚀 Starting dependencies...")

    # Start Application if not already started
    case Application.ensure_all_started(:prismatic) do
      {:ok, _started} ->
        Mix.shell().info("✅ Prismatic application started")
      {:error, reason} ->
        Mix.raise("Failed to start Prismatic application: #{inspect(reason)}")
    end
  end

  defp load_and_validate_input(file_path, mode) do
    Mix.shell().info("📁 Loading input from #{file_path}...")

    # Read file
    content = case File.read(file_path) do
      {:ok, content} -> content
      {:error, :enoent} -> Mix.raise("Input file not found: #{file_path}")
      {:error, reason} -> Mix.raise("Failed to read #{file_path}: #{inspect(reason)}")
    end

    # Parse JSON
    parsed = case Jason.decode(content) do
      {:ok, data} -> data
      {:error, %Jason.DecodeError{} = error} ->
        Mix.raise("Invalid JSON in #{file_path}: #{Exception.message(error)}")
    end

    # Convert to atom-keyed map and validate
    request = convert_keys_to_atoms(parsed)

    # Validate required fields
    unless Map.has_key?(request, :text) and is_binary(request.text) do
      Mix.raise("Input must contain 'text' field with string value")
    end

    # Set mode
    request = Map.put(request, :mode, mode)

    Mix.shell().info("✅ Input loaded and validated (#{String.length(request.text)} chars)")
    request
  end

  defp convert_keys_to_atoms(map) when is_map(map) do
    for {key, value} <- map, into: %{} do
      atom_key = if is_binary(key), do: String.to_existing_atom(key), else: key
      {atom_key, convert_keys_to_atoms(value)}
    rescue
      ArgumentError -> {key, convert_keys_to_atoms(value)}
    end
  end

  defp convert_keys_to_atoms(list) when is_list(list) do
    Enum.map(list, &convert_keys_to_atoms/1)
  end

  defp convert_keys_to_atoms(value), do: value

  defp run_core_analysis(request, runs) do
    Mix.shell().info("🔄 Running CORE analysis #{runs} times...")

    start_time = System.monotonic_time(:millisecond)

    results = for run_num <- 1..runs do
      run_start = System.monotonic_time(:millisecond)

      Mix.shell().info("  Run #{run_num}/#{runs}...")

      # Call Sparkline.Core.Orchestrator.analyze/1
      result = case Sparkline.Core.Orchestrator.analyze(request) do
        {:ok, response} ->
          run_duration = System.monotonic_time(:millisecond) - run_start
          Map.put(response, :run_duration_ms, run_duration)

        {:error, reason} ->
          Mix.raise("CORE analysis failed on run #{run_num}: #{inspect(reason)}")
      end

      Mix.shell().info("    ✅ Completed in #{result.run_duration_ms}ms")
      result
    end

    total_duration = System.monotonic_time(:millisecond) - start_time

    Mix.shell().info("🏁 All runs completed in #{total_duration}ms")
    {results, total_duration}
  end

  defp check_determinism([single_result]) do
    Mix.shell().info("ℹ️  Determinism check skipped (only 1 run)")
    :pass
  end

  defp check_determinism([first | rest] = results) do
    Mix.shell().info("🔍 Checking determinism across #{length(results)} runs...")

    # Remove timing fields that are expected to vary
    normalize_result = fn result ->
      result
      |> Map.drop([:run_duration_ms, :timestamp, :orchestration_time_ms])
      |> Map.update(:metadata, %{}, fn meta ->
        Map.drop(meta, [:start_time, :end_time, :processing_time])
      end)
    end

    normalized_first = normalize_result.(first)

    all_identical = Enum.all?(rest, fn result ->
      normalize_result.(result) == normalized_first
    end)

    if all_identical do
      Mix.shell().info("✅ Determinism check PASSED - all runs identical")
      :pass
    else
      Mix.shell().error("❌ Determinism check FAILED - results differ between runs")
      Mix.shell().error("💡 Hint: Check for random number generation, timestamps, or non-deterministic data")
      :fail
    end
  end

  defp print_summary([first_result | _] = results, total_duration, determinism_result, mode) do
    avg_duration = total_duration / length(results)

    Mix.shell().info("")
    Mix.shell().info("📊 === SUMMARY ===")
    Mix.shell().info("Mode: #{mode}")
    Mix.shell().info("Runs: #{length(results)}")
    Mix.shell().info("Total time: #{total_duration}ms")
    Mix.shell().info("Avg time per run: #{Float.round(avg_duration, 1)}ms")

    # Confidence score
    confidence = get_in(first_result, [:summary, :confidence_score]) ||
                 get_in(first_result, [:lite_results, :confidence_score]) ||
                 "unknown"
    Mix.shell().info("Confidence score: #{confidence}")

    # Mode-specific details
    case mode do
      :core -> print_core_summary(first_result)
      :lite -> print_lite_summary(first_result)
    end

    # Determinism result
    case determinism_result do
      :pass -> Mix.shell().info("Determinism: ✅ PASS")
      :fail -> Mix.shell().info("Determinism: ❌ FAIL")
    end

    Mix.shell().info("")
  end

  defp print_core_summary(result) do
    # Top 3 counterfactual scenarios
    scenarios = get_in(result, [:core_results, :counterfactual, :counterfactual_scenarios]) || []

    case scenarios do
      [_ | _] ->
        Mix.shell().info("Top scenarios:")
        scenarios
        |> Enum.take(3)
        |> Enum.with_index(1)
        |> Enum.each(fn {scenario, idx} ->
          type = Map.get(scenario, :scenario_type, "unknown")
          improvement = Map.get(scenario, :expected_improvement_pct, 0)
          Mix.shell().info("  #{idx}. #{type}: +#{Float.round(improvement, 1)}%")
        end)

      [] ->
        :ok
    end

    # Platform gates (if available)
    gates = get_in(result, [:core_results, :platform, :gate_analysis])
    if gates do
      Mix.shell().info("Platform gates: #{inspect(Map.keys(gates))}")
    end
  end

  defp print_lite_summary(result) do
    # Epistemic factors
    factors = get_in(result, [:lite_results, :epistemic_factors])
    if factors do
      Mix.shell().info("Epistemic factors: #{map_size(factors)} categories")
    end

    # Truth claims
    claims = get_in(result, [:lite_results, :truth_claims]) || []
    Mix.shell().info("Truth claims: #{length(claims)}")

    # Uncertainty markers
    markers = get_in(result, [:lite_results, :uncertainty_markers]) || []
    Mix.shell().info("Uncertainty markers: #{length(markers)}")
  end

  defp save_last_result(result) do
    output_file = "./tmp/sparkline_core_last.json"

    json_content = Jason.encode!(result, pretty: true)

    case File.write(output_file, json_content) do
      :ok ->
        Mix.shell().info("💾 Raw output saved to #{output_file}")
      {:error, reason} ->
        Mix.shell().error("⚠️  Failed to save output: #{inspect(reason)}")
    end
  end
end
