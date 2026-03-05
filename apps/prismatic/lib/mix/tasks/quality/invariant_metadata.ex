defmodule Mix.Tasks.Quality.InvariantMetadata do
  @moduledoc """
  Scans critical modules for `@invariant` metadata declarations.

  Modules that maintain state (GenServers), enforce safety properties, or
  participate in formal verification MUST declare their invariants using
  `use PrismaticCore.InvariantAnnotation`.

  ## Usage

      mix quality.invariant_metadata              # Full scan with report
      mix quality.invariant_metadata --count-only # Machine-readable count
      mix quality.invariant_metadata --verbose    # Show all scanned modules
      mix quality.invariant_metadata --strict     # Require ALL critical modules

  ## Exit Codes

    - 0: All critical modules have invariant declarations
    - 1: Missing invariant declarations detected

  ## Critical Module Classification

  Modules are classified as requiring invariants based on:

    1. **GenServer modules** with `use GenServer` in safety/core/formal domains
    2. **Safety theorem modules** implementing `TheoremBehaviour`
    3. **Quality enforcement modules** (Quality Floor Guardian, gates)
    4. **Formal verification modules** (Trinity Bridge, Engine)

  Non-critical modules (mix tasks, schemas, views, templates, helpers) are excluded.
  """

  use Mix.Task

  @shortdoc "Scan critical modules for @invariant metadata declarations"

  @critical_app_prefixes [
    "prismatic_safety",
    "prismatic_core",
    "prismatic_supervisor"
  ]

  @critical_module_patterns [
    ~r/quality_floor_guardian\.ex$/,
    ~r/circuit_breaker\.ex$/,
    ~r/rate_limiter\.ex$/,
    ~r/authorization_gate\.ex$/,
    ~r/platform_coordinator\.ex$/,
    ~r/dependency_resolver\.ex$/,
    ~r/health_monitor\.ex$/,
    ~r/adaptive_supervisor\.ex$/
  ]

  @excluded_patterns [
    ~r{/mix/tasks/},
    ~r{/application\.ex$},
    ~r{_test\.exs$},
    ~r{\.ex\.bak$},
    ~r{\.ex\.tmp$},
    ~r{/schemas/},
    ~r{/views/},
    ~r{/templates/},
    ~r{/components/},
    ~r{_web/},
    ~r{/test_generation/},
    ~r{/generator/}
  ]

  @impl Mix.Task
  @spec run(term()) :: :ok | {:error, non_neg_integer()}
  def run(args) do
    count_only = "--count-only" in args
    verbose = "--verbose" in args
    strict = "--strict" in args

    # Ensure compilation so we can check module attributes
    Mix.Task.run("compile", ["--no-warnings-as-errors"])

    {critical_modules, annotated_modules, missing_modules} = scan_modules(strict)

    if count_only do
      missing_count = length(missing_modules)
      IO.puts("#{missing_count}")

      if missing_count > 0 do
        {:error, missing_count}
      else
        :ok
      end
    else
      print_report(critical_modules, annotated_modules, missing_modules, verbose)

      missing_count = length(missing_modules)

      if missing_count > 0 do
        {:error, missing_count}
      else
        :ok
      end
    end
  end

  @spec scan_modules(boolean()) :: {[map()], [map()], [map()]}
  defp scan_modules(strict) do
    critical_files = find_critical_files(strict)

    {annotated, missing} =
      critical_files
      |> Enum.map(&analyze_file/1)
      |> Enum.split_with(fn info -> info.has_invariants end)

    all = annotated ++ missing
    {all, annotated, missing}
  end

  @spec find_critical_files(boolean()) :: [String.t()]
  defp find_critical_files(strict) do
    base_files = find_pattern_matched_files()
    app_files = if strict, do: find_critical_app_files(), else: []

    (base_files ++ app_files)
    |> Enum.uniq()
    |> Enum.reject(&excluded?/1)
    |> Enum.sort()
  end

  defp find_pattern_matched_files do
    Path.wildcard("apps/*/lib/**/*.ex")
    |> Enum.filter(fn file ->
      Enum.any?(@critical_module_patterns, &Regex.match?(&1, file))
    end)
  end

  defp find_critical_app_files do
    @critical_app_prefixes
    |> Enum.flat_map(fn prefix ->
      Path.wildcard("apps/#{prefix}/lib/**/*.ex")
    end)
    |> Enum.filter(&contains_genserver?/1)
  end

  defp excluded?(file) do
    Enum.any?(@excluded_patterns, &Regex.match?(&1, file))
  end

  defp contains_genserver?(file) do
    case File.read(file) do
      {:ok, content} -> String.contains?(content, "use GenServer")
      {:error, _} -> false
    end
  end

  @spec analyze_file(String.t()) :: map()
  defp analyze_file(file) do
    content = File.read!(file)
    module_name = extract_module_name(content)
    has_annotation = String.contains?(content, "use PrismaticCore.InvariantAnnotation")
    has_invariants = String.contains?(content, "invariant :")
    uses_genserver = String.contains?(content, "use GenServer")

    invariant_count =
      if has_invariants do
        content
        |> String.split("\n")
        |> Enum.count(&Regex.match?(~r/^\s+invariant\s+:/, &1))
      else
        0
      end

    %{
      file: file,
      module: module_name,
      has_annotation: has_annotation,
      has_invariants: has_annotation and has_invariants,
      invariant_count: invariant_count,
      uses_genserver: uses_genserver,
      classification: classify_module(file)
    }
  end

  defp extract_module_name(content) do
    case Regex.run(~r/defmodule\s+([\w.]+)/, content) do
      [_, name] -> name
      _ -> "Unknown"
    end
  end

  defp classify_module(file) do
    cond do
      String.contains?(file, "safety") -> :safety
      String.contains?(file, "supervisor") -> :supervision
      String.contains?(file, "formal") -> :formal
      String.contains?(file, "core") -> :core
      true -> :other
    end
  end

  defp print_report(all_modules, annotated, missing, verbose) do
    IO.puts("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    IO.puts("Invariant Metadata Enforcement Report")
    IO.puts("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    IO.puts("")
    IO.puts("  Critical modules scanned: #{length(all_modules)}")
    IO.puts("  With invariant metadata:  #{length(annotated)}")
    IO.puts("  Missing invariant metadata: #{length(missing)}")
    IO.puts("")

    if length(annotated) > 0 and verbose do
      IO.puts("  Annotated modules:")

      Enum.each(annotated, fn info ->
        IO.puts(
          "    #{info.module} (#{info.invariant_count} invariants) [#{info.classification}]"
        )
      end)

      IO.puts("")
    end

    if length(missing) > 0 do
      IO.puts("  Missing invariant declarations:")
      IO.puts("")

      missing
      |> Enum.group_by(& &1.classification)
      |> Enum.each(fn {classification, modules} ->
        IO.puts("    [#{classification}]")

        Enum.each(modules, fn info ->
          genserver_tag = if info.uses_genserver, do: " (GenServer)", else: ""
          IO.puts("      #{info.module}#{genserver_tag}")
          IO.puts("        #{info.file}")
        end)

        IO.puts("")
      end)

      IO.puts("  To fix: Add `use PrismaticCore.InvariantAnnotation` and declare invariants.")
      IO.puts("  Example:")
      IO.puts("")
      IO.puts("    use PrismaticCore.InvariantAnnotation")
      IO.puts("")
      IO.puts("    invariant :state_consistency,")
      IO.puts("      level: :L1,")
      IO.puts("      description: \"State must contain all required keys\",")
      IO.puts("      verification: :test")
      IO.puts("")
    else
      IO.puts("  All critical modules have invariant metadata declarations.")
    end

    IO.puts("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
  end
end
