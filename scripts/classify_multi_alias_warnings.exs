#!/usr/bin/env elixir

# Multi-Alias Warning Classification Script
# Part of ARCHER SUPREME Sessions 8-9
# Automatically classifies all 70 multi-alias warnings into execution patterns

defmodule MultiAliasClassifier do
  @moduledoc """
  Analyzes compilation output and classifies unused alias warnings
  into tactical elimination patterns (A, B, C).
  """

  defmodule Warning do
    @moduledoc "Represents a single unused alias warning"
    defstruct [:alias_name, :file, :line, :source_line, :pattern, :complexity]
  end

  def run do
    IO.puts("=" <> String.duplicate("=", 79))
    IO.puts("MULTI-ALIAS WARNING CLASSIFICATION")
    IO.puts("Sessions 8-9 Tactical Analysis")
    IO.puts("=" <> String.duplicate("=", 79) <> "\n")

    # Step 1: Compile and capture warnings
    IO.puts("Step 1: Compiling codebase and extracting warnings...")
    compile_output = compile_and_capture()

    # Step 2: Parse warnings
    IO.puts("Step 2: Parsing warning data...")
    warnings = parse_warnings(compile_output)
    IO.puts("  Total warning instances: #{length(warnings)}\n")

    # Step 3: Group by source line
    IO.puts("Step 3: Grouping by source line...")
    grouped = group_by_source(warnings)
    IO.puts("  Unique source lines: #{map_size(grouped)}\n")

    # Step 4: Classify patterns
    IO.puts("Step 4: Classifying elimination patterns...")
    classified = classify_patterns(grouped)

    # Step 5: Generate reports
    IO.puts("\nStep 5: Generating tactical reports...\n")
    print_summary(classified)
    print_pattern_breakdown(classified)
    generate_batch_plans(classified)
    generate_detailed_inventory(classified)

    IO.puts("\n" <> String.duplicate("=", 80))
    IO.puts("Classification complete. Review batch plans in /tmp/session8_batches/")
    IO.puts(String.duplicate("=", 80))
  end

  defp compile_and_capture do
    {output, _exit_code} = System.cmd("mix", ["compile", "--force"],
      stderr_to_stdout: true,
      env: [{"MIX_ENV", "dev"}]
    )
    output
  end

  defp parse_warnings(compile_output) do
    lines = String.split(compile_output, "\n")

    lines
    |> Enum.chunk_every(10, 1, :discard)
    |> Enum.filter(&has_unused_alias?/1)
    |> Enum.flat_map(&extract_warning/1)
    |> Enum.reject(&is_nil/1)
  end

  defp has_unused_alias?(chunk) do
    Enum.any?(chunk, &String.contains?(&1, "unused alias"))
  end

  defp extract_warning(chunk) do
    # Find warning line
    warning_line = Enum.find(chunk, &String.contains?(&1, "unused alias"))

    # Find source line (contains actual alias declaration)
    source_line = Enum.find(chunk, &Regex.match?(~r/^\s+\d+\s+│.*alias/, &1))

    # Find file location
    file_line = Enum.find(chunk, &Regex.match?(~r/└─.*\.ex:\d+/, &1))

    case {warning_line, source_line, file_line} do
      {w, s, f} when not is_nil(w) and not is_nil(s) and not is_nil(f) ->
        parse_warning_details(w, s, f)
      _ ->
        [nil]
    end
  end

  defp parse_warning_details(warning_line, source_line, file_line) do
    # Extract alias name
    alias_name = extract_alias_name(warning_line)

    # Extract file and line number
    {file, line} = extract_file_location(file_line)

    # Extract source line content
    source = extract_source_content(source_line)

    [%Warning{
      alias_name: alias_name,
      file: file,
      line: line,
      source_line: source,
      pattern: nil,  # Will be classified later
      complexity: nil
    }]
  end

  defp extract_alias_name(warning_line) do
    case Regex.run(~r/warning:\s+unused alias\s+(\w+)/, warning_line) do
      [_, name] -> name
      _ -> "Unknown"
    end
  end

  defp extract_file_location(file_line) do
    case Regex.run(~r/([\w\/]+\.ex):(\d+)/, file_line) do
      [_, file, line] -> {file, String.to_integer(line)}
      _ -> {"unknown.ex", 0}
    end
  end

  defp extract_source_content(source_line) do
    # Extract everything after line number and │
    case Regex.run(~r/^\s+\d+\s+│\s*(.+)$/, source_line) do
      [_, content] -> String.trim(content)
      _ -> ""
    end
  end

  defp group_by_source(warnings) do
    Enum.group_by(warnings, fn w ->
      # Group by file + line + source
      "#{w.file}:#{w.line}:#{w.source_line}"
    end)
  end

  defp classify_patterns(grouped) do
    grouped
    |> Enum.map(fn {key, warnings} ->
      first = List.first(warnings)
      pattern = determine_pattern(first.source_line, warnings)
      complexity = calculate_complexity(first.source_line, warnings)

      updated_warnings = Enum.map(warnings, fn w ->
        %{w | pattern: pattern, complexity: complexity}
      end)

      {key, updated_warnings, pattern, complexity}
    end)
  end

  defp determine_pattern(source_line, warnings) do
    cond do
      # Pattern B: All aliases unused (complete removal)
      all_aliases_unused?(source_line, warnings) ->
        :pattern_b

      # Pattern C: Complex multiline or 4+ aliases
      is_complex_multiline?(source_line) or count_aliases(source_line) >= 4 ->
        :pattern_c

      # Pattern A: Simple partial removal (2-3 aliases, some used)
      true ->
        :pattern_a
    end
  end

  defp all_aliases_unused?(source_line, warnings) do
    # Count aliases in source vs warnings
    alias_count = count_aliases(source_line)
    warning_count = length(warnings)

    # If warning count matches alias count, all unused
    alias_count == warning_count
  end

  defp is_complex_multiline?(source_line) do
    # Check for multiline indicators
    String.contains?(source_line, "\n") or
    not String.contains?(source_line, "}") or
    String.length(source_line) > 100
  end

  defp count_aliases(source_line) do
    # Count commas in multi-alias declaration + 1
    case Regex.scan(~r/\{([^}]+)\}/, source_line) do
      [[_, aliases_str]] ->
        aliases_str
        |> String.split(",")
        |> length()
      _ ->
        1
    end
  end

  defp calculate_complexity(source_line, warnings) do
    alias_count = count_aliases(source_line)
    warning_count = length(warnings)
    is_multiline = is_complex_multiline?(source_line)

    cond do
      is_multiline -> :high
      alias_count >= 4 -> :medium
      warning_count == alias_count -> :low  # Full removal
      true -> :low
    end
  end

  defp print_summary(classified) do
    IO.puts("=" <> String.duplicate("=", 79))
    IO.puts("CLASSIFICATION SUMMARY")
    IO.puts("=" <> String.duplicate("=", 79) <> "\n")

    total = length(classified)
    pattern_a = Enum.count(classified, fn {_, _, p, _} -> p == :pattern_a end)
    pattern_b = Enum.count(classified, fn {_, _, p, _} -> p == :pattern_b end)
    pattern_c = Enum.count(classified, fn {_, _, p, _} -> p == :pattern_c end)

    IO.puts("Total unique source lines: #{total}")
    IO.puts("  Pattern A (Partial removal):    #{pattern_a} (#{percentage(pattern_a, total)}%)")
    IO.puts("  Pattern B (Full removal):       #{pattern_b} (#{percentage(pattern_b, total)}%)")
    IO.puts("  Pattern C (AST restructure):    #{pattern_c} (#{percentage(pattern_c, total)}%)")

    total_warnings = Enum.reduce(classified, 0, fn {_, warnings, _, _}, acc ->
      acc + length(warnings)
    end)
    IO.puts("\nTotal warning instances: #{total_warnings}")
  end

  defp percentage(part, total) when total > 0 do
    Float.round(part / total * 100, 1)
  end
  defp percentage(_, _), do: 0.0

  defp print_pattern_breakdown(classified) do
    IO.puts("\n" <> String.duplicate("=", 79))
    IO.puts("PATTERN BREAKDOWN")
    IO.puts(String.duplicate("=", 79) <> "\n")

    [:pattern_a, :pattern_b, :pattern_c]
    |> Enum.each(fn pattern ->
      pattern_items = Enum.filter(classified, fn {_, _, p, _} -> p == pattern end)

      IO.puts("#{pattern_name(pattern)} (#{length(pattern_items)} items):")
      IO.puts(String.duplicate("-", 79))

      pattern_items
      |> Enum.take(5)
      |> Enum.each(fn {key, warnings, _, complexity} ->
        [file, line, source] = String.split(key, ":", parts: 3)
        IO.puts("  File: #{file}:#{line}")
        IO.puts("  Source: #{String.slice(source, 0..70)}")
        IO.puts("  Unused: #{Enum.map(warnings, & &1.alias_name) |> Enum.join(", ")}")
        IO.puts("  Complexity: #{complexity}")
        IO.puts("")
      end)

      if length(pattern_items) > 5 do
        IO.puts("  ... and #{length(pattern_items) - 5} more\n")
      end
    end)
  end

  defp pattern_name(:pattern_a), do: "Pattern A (Surgical Partial Removal)"
  defp pattern_name(:pattern_b), do: "Pattern B (Complete Line Removal)"
  defp pattern_name(:pattern_c), do: "Pattern C (AST Restructuring)"

  defp generate_batch_plans(classified) do
    File.mkdir_p!("/tmp/session8_batches")

    # Generate Pattern A batches (10 items each)
    pattern_a = Enum.filter(classified, fn {_, _, p, _} -> p == :pattern_a end)
    generate_pattern_batches(pattern_a, :pattern_a, 10)

    # Generate Pattern B batches (15 items each)
    pattern_b = Enum.filter(classified, fn {_, _, p, _} -> p == :pattern_b end)
    generate_pattern_batches(pattern_b, :pattern_b, 15)

    # Generate Pattern C batches (1 item each - sequential)
    pattern_c = Enum.filter(classified, fn {_, _, p, _} -> p == :pattern_c end)
    generate_pattern_batches(pattern_c, :pattern_c, 1)
  end

  defp generate_pattern_batches(items, pattern, batch_size) do
    items
    |> Enum.chunk_every(batch_size)
    |> Enum.with_index(1)
    |> Enum.each(fn {batch, idx} ->
      filename = "/tmp/session8_batches/#{pattern}_batch_#{idx}.txt"

      content = Enum.map(batch, fn {key, warnings, _, complexity} ->
        [file, line, source] = String.split(key, ":", parts: 3)
        aliases = Enum.map(warnings, & &1.alias_name) |> Enum.join(", ")

        """
        File: #{file}
        Line: #{line}
        Source: #{source}
        Unused: #{aliases}
        Complexity: #{complexity}
        #{String.duplicate("-", 70)}
        """
      end)
      |> Enum.join("\n")

      File.write!(filename, content)
      IO.puts("  Generated: #{filename}")
    end)
  end

  defp generate_detailed_inventory(classified) do
    filename = "/tmp/session8_detailed_inventory.txt"

    content = """
    DETAILED MULTI-ALIAS WARNING INVENTORY
    Sessions 8-9 Tactical Execution
    Generated: #{DateTime.utc_now() |> DateTime.to_string()}

    #{String.duplicate("=", 80)}

    """ <>
    Enum.map(classified, fn {key, warnings, pattern, complexity} ->
      [file, line, source] = String.split(key, ":", parts: 3)
      aliases = Enum.map(warnings, & &1.alias_name)

      """
      #{String.duplicate("-", 80)}
      File:       #{file}
      Line:       #{line}
      Pattern:    #{pattern_name(pattern)}
      Complexity: #{complexity}
      Source:     #{source}
      Unused:     #{Enum.join(aliases, ", ")} (#{length(aliases)} aliases)
      """
    end)
    |> Enum.join("\n")

    File.write!(filename, content)
    IO.puts("\n  Detailed inventory: #{filename}")
  end
end

# Run classification
MultiAliasClassifier.run()
