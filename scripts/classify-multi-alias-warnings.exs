#!/usr/bin/env elixir

# Session 8: Multi-Alias Warning Classification Script
# Classifies warnings into Pattern A (partial removal) vs Pattern B (full removal)

defmodule MultiAliasClassifier do
  @doc """
  Parse compilation output and classify warnings.

  Pattern A: Line has multiple aliases, only some unused
    - Requires surgical removal (complex AST)
    - Example: alias Foo.{Bar, Baz, Qux}  # Only Bar unused

  Pattern B: All aliases on line are unused
    - Can remove entire alias line
    - Example: alias Foo.{Bar, Baz}  # Both unused
  """

  def run do
    IO.puts("\n=== Session 8: Multi-Alias Warning Classification ===\n")

    # Step 1: Get all warnings with file locations
    {output, 0} = System.cmd("mix", ["compile", "--force"], stderr_to_stdout: true)

    warnings = parse_warnings(output)

    IO.puts("Total unused alias warnings found: #{length(warnings)}")

    # Step 2: Group warnings by file and line
    grouped = group_by_location(warnings)

    IO.puts("Unique locations: #{map_size(grouped)}")

    # Step 3: Classify each location
    {pattern_a, pattern_b} = classify_patterns(grouped)

    # Step 4: Generate reports
    generate_reports(pattern_a, pattern_b)

    # Step 5: Create elimination batches
    create_batches(pattern_a, pattern_b)

    IO.puts("\n=== Classification Complete ===\n")
  end

  defp parse_warnings(output) do
    output
    |> String.split("\n")
    |> Enum.reduce({[], nil}, fn line, {warnings, current_file} ->
      cond do
        # File path line: "Compiling lib/some/file.ex"
        String.contains?(line, "Compiling") ->
          file = extract_file_path(line)
          {warnings, file}

        # Warning line with location
        String.match?(line, ~r/^\s+warning:.*unused alias/) ->
          if current_file do
            warning = parse_warning_line(line, current_file)
            {[warning | warnings], current_file}
          else
            {warnings, current_file}
          end

        # Location line: "  lib/some/file.ex:123: SomeModule"
        String.match?(line, ~r/^\s+lib\/.*:\d+:/) ->
          if warnings != [] do
            [last | rest] = warnings
            updated = Map.put(last, :location_line, line)
            {[updated | rest], current_file}
          else
            {warnings, current_file}
          end

        true ->
          {warnings, current_file}
      end
    end)
    |> elem(0)
    |> Enum.reverse()
  end

  defp extract_file_path(line) do
    case Regex.run(~r/Compiling\s+(.+\.exs?)/, line) do
      [_, path] -> path
      _ -> nil
    end
  end

  defp parse_warning_line(line, file) do
    # Extract alias name from "warning: unused alias AliasName"
    alias_name =
      case Regex.run(~r/unused alias\s+(\w+)/, line) do
        [_, name] -> name
        _ -> "Unknown"
      end

    %{
      alias_name: alias_name,
      file: file,
      warning_line: String.trim(line)
    }
  end

  defp group_by_location(warnings) do
    Enum.reduce(warnings, %{}, fn warning, acc ->
      # Extract file:line from location_line if present
      location = warning[:location_line] || ""

      key =
        case Regex.run(~r/(lib\/[^:]+):(\d+):/, location) do
          [_, file, line] -> "#{file}:#{line}"
          _ -> "#{warning.file}:unknown"
        end

      Map.update(acc, key, [warning], fn existing ->
        [warning | existing]
      end)
    end)
  end

  defp classify_patterns(grouped) do
    Enum.reduce(grouped, {[], []}, fn {location, warnings}, {pattern_a, pattern_b} ->
      [file, line] = String.split(location, ":")

      # Read the source line
      source_line = read_source_line(file, line)

      # Count total aliases on this line
      total_aliases = count_aliases_on_line(source_line)
      unused_count = length(warnings)

      classification = %{
        location: location,
        file: file,
        line: line,
        source_line: source_line,
        total_aliases: total_aliases,
        unused_count: unused_count,
        unused_aliases: Enum.map(warnings, & &1.alias_name)
      }

      if unused_count == total_aliases do
        # Pattern B: All aliases unused, can remove entire line
        {pattern_a, [classification | pattern_b]}
      else
        # Pattern A: Partial removal needed
        {[classification | pattern_a], pattern_b}
      end
    end)
  end

  defp read_source_line(file, line_num) do
    case Integer.parse(line_num) do
      {num, _} ->
        case File.read(file) do
          {:ok, content} ->
            content
            |> String.split("\n")
            |> Enum.at(num - 1, "")
            |> String.trim()

          _ -> ""
        end

      _ -> ""
    end
  end

  defp count_aliases_on_line(line) do
    # Count aliases in multi-alias syntax: alias Foo.{Bar, Baz, Qux}
    case Regex.run(~r/alias\s+[\w\.]+\.\{([^}]+)\}/, line) do
      [_, aliases_str] ->
        aliases_str
        |> String.split(",")
        |> Enum.count()

      _ ->
        # Single alias or no alias found
        if String.contains?(line, "alias "), do: 1, else: 0
    end
  end

  defp generate_reports(pattern_a, pattern_b) do
    # Pattern A Report
    File.write!("/tmp/session8-pattern-a.txt", format_pattern_report("A (Partial Removal)", pattern_a))

    # Pattern B Report
    File.write!("/tmp/session8-pattern-b.txt", format_pattern_report("B (Full Removal)", pattern_b))

    # Summary Report
    summary = """
    === Session 8 Classification Summary ===

    Pattern A (Partial Removal): #{length(pattern_a)} locations
      - Requires surgical AST manipulation
      - Must preserve used aliases
      - Higher complexity, slower execution

    Pattern B (Full Removal): #{length(pattern_b)} locations
      - Can remove entire alias line
      - Simple line deletion
      - Lower complexity, faster execution

    Total Warnings: #{length(pattern_a) + length(pattern_b)}

    Recommended Strategy:
    1. Execute Pattern B first (easier, faster)
    2. Execute Pattern A second (complex, requires care)
    3. Batch size: 5-10 per commit for safety

    Files Generated:
    - /tmp/session8-pattern-a.txt
    - /tmp/session8-pattern-b.txt
    - /tmp/session8-batch-plan.txt
    """

    File.write!("/tmp/session8-summary.txt", summary)
    IO.puts(summary)
  end

  defp format_pattern_report(pattern_name, classifications) do
    header = """
    === Pattern #{pattern_name} ===
    Total Locations: #{length(classifications)}

    """

    entries =
      classifications
      |> Enum.sort_by(& &1.file)
      |> Enum.map(fn c ->
        """
        Location: #{c.location}
        Source: #{c.source_line}
        Unused: #{Enum.join(c.unused_aliases, ", ")} (#{c.unused_count}/#{c.total_aliases})

        """
      end)
      |> Enum.join("\n")

    header <> entries
  end

  defp create_batches(pattern_a, pattern_b) do
    batch_size = 10

    # Pattern B batches (execute first)
    b_batches = Enum.chunk_every(pattern_b, batch_size)

    # Pattern A batches (execute second)
    a_batches = Enum.chunk_every(pattern_a, batch_size)

    batch_plan = """
    === Session 8 Batch Execution Plan ===

    PHASE 1: Pattern B Elimination (#{length(pattern_b)} locations, #{length(b_batches)} batches)
    #{format_batches("B", b_batches)}

    PHASE 2: Pattern A Elimination (#{length(pattern_a)} locations, #{length(a_batches)} batches)
    #{format_batches("A", a_batches)}

    Safety Protocol:
    1. Git checkpoint before each batch
    2. Compile + test after each batch
    3. Auto-rollback on failure
    4. Progress tracking in session context

    Expected Session 8 Results:
    - Pattern B: #{length(pattern_b)} warnings eliminated
    - Pattern A: #{length(pattern_a)} warnings eliminated
    - Total: #{length(pattern_a) + length(pattern_b)} warnings eliminated
    - Remaining: ~0-5 warnings for Session 9 (edge cases)
    """

    File.write!("/tmp/session8-batch-plan.txt", batch_plan)
    IO.puts("\nBatch plan written to: /tmp/session8-batch-plan.txt")
  end

  defp format_batches(pattern, batches) do
    batches
    |> Enum.with_index(1)
    |> Enum.map(fn {batch, idx} ->
      files = batch |> Enum.map(& &1.file) |> Enum.uniq()
      "  Batch #{pattern}-#{idx}: #{length(batch)} locations across #{length(files)} files"
    end)
    |> Enum.join("\n")
  end
end

# Execute classification
MultiAliasClassifier.run()
