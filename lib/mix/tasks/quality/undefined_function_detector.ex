defmodule Mix.Tasks.Quality.UndefinedFunctionDetector do
  @moduledoc """
  Proactive undefined function detection based on 100+ session analysis.

  This tool identifies likely undefined functions BEFORE compilation fails,
  using patterns discovered from historical session analysis.

  ## Usage

      mix quality.undefined_function_detector                    # Scan all files
      mix quality.undefined_function_detector --suspicious-only  # High-confidence only
      mix quality.undefined_function_detector --verbose          # Detailed output
      mix quality.undefined_function_detector --fix-stubs        # Generate stub implementations

  ## Detection Patterns

  Based on session analysis, the most common undefined function patterns are:

  1. **API Mismatches**: Functions that changed signatures
     - `create_changeset/2` → `create_changeset/1`
     - `get_state()` → `get_stats()`

  2. **Missing Implementations**: Stubs that were never implemented
     - `simulate_cypher_execution/1`
     - `generate_mock_data/1`

  3. **Module Availability**: Modules not yet loaded
     - `Prismatic.SignalBlackboard.*`
     - `AIAD.JSON.*`

  4. **Wrong Import/Alias**: Function exists but not accessible
     - Missing `import`/`alias` statements
     - Typos in module names

  ## QDP Impact

  Each undefined function = 2 QDP (compilation failure)
  Early detection prevents session time waste (avg 30-90 min per batch)
  """

  use Mix.Task

  @shortdoc "Detect likely undefined functions before compilation fails"

  # Patterns discovered from session analysis (203+ violations across sessions)
  @suspicious_patterns [
    # API signature mismatches (most common in sessions)
    %{
      pattern: ~r/(\w+)\.create_changeset\(([^,)]+),\s*([^,)]+)\)/,
      message: "create_changeset/2 might be create_changeset/1",
      confidence: :high,
      suggestion: "Check if second parameter should be merged into first"
    },

    # State vs stats confusion
    %{
      pattern: ~r/(\w+)\.get_state\(\)/,
      message: "get_state() might be get_stats() or get_status()",
      confidence: :high,
      suggestion: "Verify function name - sessions show get_stats() is common"
    },

    # Common simulation stubs
    %{
      pattern: ~r/(\w+)\.simulate_(\w+)_execution\(/,
      message: "Simulation function likely not implemented",
      confidence: :medium,
      suggestion: "Check if this is a stub that needs implementation"
    },

    # SignalBlackboard (found in 6+ sessions)
    %{
      pattern: ~r/Prismatic\.SignalBlackboard\.(\w+)\(/,
      message: "SignalBlackboard module availability issue",
      confidence: :high,
      suggestion: "Check if SignalBlackboard module is properly loaded/started"
    },

    # Blackboard vs SignalBlackboard confusion
    %{
      pattern: ~r/Blackboard\.read_frame\(/,
      message: "read_frame/1 might be search_frames/1",
      confidence: :medium,
      suggestion: "Sessions show search_frames/1 is the correct function"
    },

    # AIAD JSON module (session pattern)
    %{
      pattern: ~r/AIAD\.JSON\.(\w+)\(/,
      message: "AIAD.JSON module might not be available",
      confidence: :medium,
      suggestion: "Check if AIAD modules are properly loaded"
    },

    # NutrientFlow patterns
    %{
      pattern: ~r/NutrientFlow\.get_(\w+)\(\)/,
      message: "NutrientFlow function availability",
      confidence: :medium,
      suggestion: "Verify NutrientFlow process is started and function exists"
    },

    # PromptRun arity mismatches
    %{
      pattern: ~r/PromptRun\.(\w+)\(([^,)]+),\s*([^,)]+)\)/,
      message: "PromptRun function might have different arity",
      confidence: :medium,
      suggestion: "Check if this function expects different number of arguments"
    },

    # Task execution patterns (from darwinization)
    %{
      pattern: ~r/IR\.\w+\.(\w+)\([^)]*\)/,
      message: "IR module function might be undefined",
      confidence: :low,
      suggestion: "Check if IR modules are compiled and available"
    },

    # Process registration patterns
    %{
      pattern: ~r/Process\.whereis\((\w+\.\w+)\)/,
      message: "Process name might not be registered",
      confidence: :low,
      suggestion: "Verify process is started with this name"
    }
  ]

  @impl Mix.Task
  def run(args) do
    {opts, _, _} = OptionParser.parse(args,
      switches: [
        suspicious_only: :boolean,
        verbose: :boolean,
        fix_stubs: :boolean,
        confidence: :string
      ]
    )

    suspicious_only = Keyword.get(opts, :suspicious_only, false)
    verbose = Keyword.get(opts, :verbose, false)
    fix_stubs = Keyword.get(opts, :fix_stubs, false)
    min_confidence = parse_confidence(Keyword.get(opts, :confidence, "low"))

    Mix.shell().info("🔍 ARCHER SUPREME Undefined Function Detector")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("")

    # Get all Elixir files
    files = get_elixir_files()
    Mix.shell().info("📁 Scanning #{length(files)} Elixir files...")

    detections = scan_files(files, min_confidence, verbose)

    if suspicious_only do
      high_confidence_detections = Enum.filter(detections, & &1.confidence == :high)
      print_results(high_confidence_detections, verbose)
    else
      print_results(detections, verbose)
    end

    if fix_stubs and not Enum.empty?(detections) do
      generate_stub_implementations(detections)
    end

    # Calculate impact
    total_detections = length(detections)
    high_confidence_count = Enum.count(detections, & &1.confidence == :high)
    potential_qdp = high_confidence_count * 2

    Mix.shell().info("")
    Mix.shell().info("📊 Detection Summary:")
    Mix.shell().info("   Total suspicious patterns: #{total_detections}")
    Mix.shell().info("   High confidence: #{high_confidence_count}")
    Mix.shell().info("   Potential QDP saved: #{potential_qdp}")

    if high_confidence_count > 0 do
      Mix.shell().error("")
      Mix.shell().error("⚠️  RECOMMENDATION: Review high-confidence detections before compilation")
      {:error, high_confidence_count}
    else
      Mix.shell().info("")
      Mix.shell().info("✅ No high-confidence undefined function risks detected")
      :ok
    end
  end

  defp parse_confidence("high"), do: :high
  defp parse_confidence("medium"), do: :medium
  defp parse_confidence("low"), do: :low
  defp parse_confidence(_), do: :low

  defp get_elixir_files do
    Path.wildcard("apps/**/*.{ex,exs}")
    |> Enum.filter(&File.regular?/1)
    |> Enum.reject(&String.contains?(&1, "/deps/"))
  end

  defp scan_files(files, min_confidence, verbose) do
    confidence_order = [:high, :medium, :low]
    min_index = Enum.find_index(confidence_order, & &1 == min_confidence) || 2

    files
    |> Enum.flat_map(fn file ->
      scan_file(file, min_confidence, min_index, verbose)
    end)
  end

  defp scan_file(file_path, min_confidence, min_index, verbose) do
    case File.read(file_path) do
      {:ok, content} ->
        if verbose do
          Mix.shell().info("🔍 Scanning: #{file_path}")
        end

        content
        |> String.split("\n")
        |> Enum.with_index(1)
        |> Enum.flat_map(fn {line, line_num} ->
          detect_patterns(line, file_path, line_num, min_index)
        end)

      {:error, _} ->
        []
    end
  end

  defp detect_patterns(line, file_path, line_num, min_index) do
    # Skip comments and docs
    if String.starts_with?(String.trim(line), "#") or
       String.contains?(line, "@doc") or
       String.contains?(line, "@moduledoc") do
      []
    else
      @suspicious_patterns
      |> Enum.filter(fn pattern ->
        confidence_index = case pattern.confidence do
          :high -> 0
          :medium -> 1
          :low -> 2
        end
        confidence_index <= min_index
      end)
      |> Enum.flat_map(fn pattern ->
        case Regex.run(pattern.pattern, line, capture: :all_but_first) do
          nil ->
            []

          captures ->
            [%{
              file: relative_path(file_path),
              line: line_num,
              content: String.trim(line),
              pattern: pattern,
              captures: captures,
              confidence: pattern.confidence
            }]
        end
      end)
    end
  end

  defp print_results(detections, verbose) do
    if Enum.empty?(detections) do
      Mix.shell().info("✅ No suspicious undefined function patterns detected")
      return
    end

    Mix.shell().info("🎯 Suspicious Undefined Function Patterns Detected:")
    Mix.shell().info("")

    grouped = Enum.group_by(detections, & &1.confidence)

    for confidence <- [:high, :medium, :low] do
      items = Map.get(grouped, confidence, [])

      unless Enum.empty?(items) do
        confidence_icon = case confidence do
          :high -> "🔥"
          :medium -> "⚠️"
          :low -> "🔍"
        end

        Mix.shell().info("#{confidence_icon} #{String.upcase(to_string(confidence))} CONFIDENCE (#{length(items)} items):")

        for detection <- items do
          Mix.shell().info("   📍 #{detection.file}:#{detection.line}")
          Mix.shell().info("      #{detection.pattern.message}")
          Mix.shell().info("      Code: #{detection.content}")

          if verbose do
            Mix.shell().info("      💡 #{detection.pattern.suggestion}")
            Mix.shell().info("")
          end
        end

        Mix.shell().info("")
      end
    end
  end

  defp generate_stub_implementations(detections) do
    Mix.shell().info("🔧 Generating stub implementations...")

    stub_suggestions = detections
    |> Enum.filter(& &1.confidence == :high)
    |> Enum.group_by(& extract_module_function(&1.content))
    |> Enum.map(fn {module_func, _detections} ->
      generate_stub(module_func)
    end)
    |> Enum.reject(&is_nil/1)

    if Enum.empty?(stub_suggestions) do
      Mix.shell().info("   No high-confidence stubs to generate")
    else
      stub_file = "generated_stubs.ex"
      stub_content = """
      # Generated stub implementations
      # Review and implement these functions based on session analysis

      #{Enum.join(stub_suggestions, "\n\n")}
      """

      File.write!(stub_file, stub_content)
      Mix.shell().info("   Generated stub file: #{stub_file}")
    end
  end

  defp extract_module_function(line) do
    case Regex.run(~r/(\w+(?:\.\w+)*)\.(\w+)\(/, line) do
      [_, module, function] -> {module, function}
      _ -> nil
    end
  end

  defp generate_stub({module, function}) do
    """
    # Implementation required for #{module}.#{function} based on session analysis
    def #{function}(args) do
      # Professional implementation required
      Logger.warning("#{module}.#{function} called - requires implementation")
      {:ok, :stub_response}
    end
    """
  end

  defp generate_stub(_), do: nil

  defp relative_path(full_path) do
    cwd = File.cwd!()
    String.replace_prefix(full_path, cwd <> "/", "")
  end
end
