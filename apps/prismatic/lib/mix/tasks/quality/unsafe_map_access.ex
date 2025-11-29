defmodule Mix.Tasks.Quality.UnsafeMapAccess do
  @moduledoc """
  Analyzes UnsafeMapAccess violations (bracket map access patterns).

  ## Usage

      mix quality.unsafe_map_access           # Full analysis
      mix quality.unsafe_map_access --count   # Count only
      mix quality.unsafe_map_access --top 10  # Top N files

  ## What It Detects

  UnsafeMapAccess patterns like `Map.get(map, :key)` that should be
  replaced with `Map.get(map, :key)` or `Map.get(map, :key, default)`.

  ## Pattern Categories

  - **A (Automatable)**: Simple `Map.get(var, :key)`, scalar defaults
  - **B (Semi-Auto)**: `Map.get(struct.field, :key)`, conditionals
  - **C (Manual)**: Chained `[:a][:b]`, function defaults, captures

  ## QDP Impact

  Each UnsafeMapAccess violation = 2 Quality Debt Points (QDP)
  """

  use Mix.Task

  @shortdoc "Analyze UnsafeMapAccess violations"

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    {opts, _, _} =
      OptionParser.parse(args,
        switches: [
          count: :boolean,
          top: :integer,
          verbose: :boolean
        ]
      )

    count_only = Keyword.get(opts, :count, false)
    top_n = Keyword.get(opts, :top, 25)
    verbose = Keyword.get(opts, :verbose, false)

    Mix.shell().info("🔍 Analyzing UnsafeMapAccess violations...\n")

    # Get all violations
    violations = scan_violations()

    if count_only do
      print_count_summary(violations)
    else
      print_full_analysis(violations, top_n, verbose)
    end

    total = length(violations)
    qdp = total * 2

    if total > 0 do
      Mix.shell().error("\n⚠️  Total: #{total} violations = #{qdp} QDP")
      {:error, total}
    else
      Mix.shell().info("\n✅ No UnsafeMapAccess violations found!")
      :ok
    end
  end

  defp scan_violations do
    apps_dir = Path.join(File.cwd!(), "apps")

    apps_dir
    |> Path.join("**/*.ex")
    |> Path.wildcard()
    |> Enum.reject(&String.contains?(&1, "/deps/"))
    |> Enum.flat_map(&scan_file/1)
  end

  defp scan_file(file_path) do
    case File.read(file_path) do
      {:ok, content} ->
        content
        |> String.split("\n")
        |> Enum.with_index(1)
        |> Enum.flat_map(fn {line, line_num} ->
          find_violations_in_line(file_path, line, line_num)
        end)

      {:error, _} ->
        []
    end
  end

  defp find_violations_in_line(file_path, line, line_num) do
    # Skip comments and doc strings
    if String.starts_with?(String.trim(line), "#") or
         String.starts_with?(String.trim(line), "@doc") or
         String.starts_with?(String.trim(line), "@moduledoc") or
         String.contains?(line, "Map.get") do
      []
    else
      # Pattern: word followed by [: and atom key
      ~r/\w\[:[a-z_][a-z0-9_]*\]/
      |> Regex.scan(line)
      |> Enum.map(fn [match] ->
        category = categorize_pattern(line, match)

        %{
          file: relative_path(file_path),
          line: line_num,
          match: match,
          category: category,
          full_line: String.trim(line)
        }
      end)
    end
  end

  defp categorize_pattern(line, _match) do
    cond do
      # Chained access [:a][:b]
      Regex.match?(~r/\]\s*\[/, line) ->
        :c_chained

      # Capture shorthand & &1[:key]
      String.contains?(line, "& &1[") or String.contains?(line, "&(&1[") ->
        :c_capture

      # Interpolation #{...[:key]}
      Regex.match?(~r/#\{[^}]*\[:[a-z_]+\]/, line) ->
        :c_interpolation

      # Function default || func()
      Regex.match?(~r/\[:[a-z_]+\]\s*\|\|\s*\w+\(/, line) ->
        :c_func_default

      # Struct.field[:key]
      Regex.match?(~r/\.\w+\[:[a-z_]+\]/, line) ->
        :b_nested

      # Conditional if/unless var[:key]
      Regex.match?(~r/\b(if|unless)\s+\w+\[/, line) ->
        :b_conditional

      # Scalar default || literal
      Regex.match?(~r/\[:[a-z_]+\]\s*\|\|\s*(nil|true|false|\d+|:[a-z_]+|%\{\}|\[\])/, line) ->
        :a_scalar_default

      # Simple access
      true ->
        :a_simple
    end
  end

  defp relative_path(full_path) do
    cwd = File.cwd!()
    String.replace_prefix(full_path, cwd <> "/", "")
  end

  defp print_count_summary(violations) do
    total = length(violations)

    by_category =
      violations
      |> Enum.group_by(& &1.category)
      |> Enum.map(fn {cat, items} -> {cat, length(items)} end)
      |> Enum.sort_by(fn {_, count} -> -count end)

    Mix.shell().info("📊 UnsafeMapAccess Summary")
    Mix.shell().info("=" <> String.duplicate("=", 40))
    Mix.shell().info("")

    Mix.shell().info("Category Breakdown:")

    for {category, count} <- by_category do
      pct = Float.round(count / total * 100, 1)
      label = category_label(category)
      Mix.shell().info("  #{label}: #{count} (#{pct}%)")
    end

    automatable =
      Enum.count(violations, fn v ->
        v.category in [:a_simple, :a_scalar_default]
      end)

    Mix.shell().info("")
    Mix.shell().info("Automation Potential:")

    Mix.shell().info(
      "  Automatable (A): #{automatable} (#{Float.round(automatable / total * 100, 1)}%)"
    )

    Mix.shell().info(
      "  Semi-auto (B): #{Enum.count(violations, &(&1.category in [:b_nested, :b_conditional]))}"
    )

    Mix.shell().info(
      "  Manual (C): #{total - automatable - Enum.count(violations, &(&1.category in [:b_nested, :b_conditional]))}"
    )
  end

  defp print_full_analysis(violations, top_n, verbose) do
    # File density
    by_file =
      violations
      |> Enum.group_by(& &1.file)
      |> Enum.map(fn {file, items} -> {file, length(items)} end)
      |> Enum.sort_by(fn {_, count} -> -count end)
      |> Enum.take(top_n)

    Mix.shell().info("📁 Top #{top_n} Files by Violation Count")
    Mix.shell().info("=" <> String.duplicate("=", 50))

    for {file, count} <- by_file do
      Mix.shell().info("  #{count} │ #{file}")
    end

    print_count_summary(violations)

    if verbose do
      Mix.shell().info("")
      Mix.shell().info("📝 Sample Violations (first 20)")
      Mix.shell().info("=" <> String.duplicate("=", 50))

      violations
      |> Enum.take(20)
      |> Enum.each(fn v ->
        Mix.shell().info("  #{v.file}:#{v.line}")
        Mix.shell().info("    #{v.match} [#{v.category}]")
        Mix.shell().info("    #{String.slice(v.full_line, 0, 80)}")
        Mix.shell().info("")
      end)
    end
  end

  defp category_label(:a_simple), do: "A1: Simple access"
  defp category_label(:a_scalar_default), do: "A2: Scalar default"
  defp category_label(:b_nested), do: "B1: Nested access"
  defp category_label(:b_conditional), do: "B2: Conditional"
  defp category_label(:c_chained), do: "C1: Chained access"
  defp category_label(:c_func_default), do: "C2: Function default"
  defp category_label(:c_interpolation), do: "C3: Interpolation"
  defp category_label(:c_capture), do: "C5: Capture"
  defp category_label(other), do: "#{other}"
end
