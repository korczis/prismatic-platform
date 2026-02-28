#!/usr/bin/env elixir
# ALPHA SQUAD - Safe Map Access Transformer
# Ultra-conservative: ONLY transforms standalone variable patterns
# Pattern: varname[:key] -> Map.get(varname, :key)
# Pattern: varname[:key] || default -> Map.get(varname, :key, default)
#
# SKIPS all complex patterns:
# - Chained access: struct.field[:key]
# - Capture shorthand: &1[:key]
# - String interpolation: "#{var[:key]}"
# - Multi-bracket: data[:a][:b]
# - Function call defaults: var[:key] || func()
# - List/map defaults: var[:key] || []

defmodule SafeMapAccessFixer do
  @moduledoc """
  Ultra-conservative unsafe map access transformer.
  Only transforms patterns we are 100% certain about.
  """

  def run(args) do
    opts = parse_args(args)

    IO.puts("\n" <> String.duplicate("=", 60))
    IO.puts("ALPHA SQUAD - Safe Map Access Fixer")
    IO.puts("Ultra-Conservative Mode")
    IO.puts(String.duplicate("=", 60) <> "\n")

    if opts[:analyze] do
      analyze_codebase(opts)
    else
      transform_codebase(opts)
    end
  end

  defp parse_args(args) do
    {opts, _, _} = OptionParser.parse(args,
      switches: [
        dry_run: :boolean,
        analyze: :boolean,
        verbose: :boolean,
        file: :string,
        batch: :integer
      ],
      aliases: [d: :dry_run, a: :analyze, v: :verbose, f: :file, b: :batch]
    )

    opts
    |> Keyword.put_new(:dry_run, true)
    |> Keyword.put_new(:batch, 50)
  end

  def analyze_codebase(opts) do
    files = find_files(opts)
    IO.puts("Scanning #{length(files)} files...\n")

    results = Enum.map(files, fn file ->
      content = File.read!(file)
      count = count_safe_patterns(content)
      {file, count}
    end)
    |> Enum.filter(fn {_, count} -> count > 0 end)
    |> Enum.sort_by(fn {_, count} -> -count end)

    total = Enum.sum(Enum.map(results, fn {_, c} -> c end))

    IO.puts("Files with safe patterns: #{length(results)}")
    IO.puts("Total safe patterns: #{total}")
    IO.puts("QDP impact: #{total * 2}\n")

    IO.puts("Top 20 files:")
    results
    |> Enum.take(20)
    |> Enum.with_index(1)
    |> Enum.each(fn {{file, count}, idx} ->
      relative = String.replace(file, File.cwd!() <> "/", "")
      IO.puts("  #{String.pad_leading(to_string(idx), 2)}. #{relative}: #{count}")
    end)
  end

  def transform_codebase(opts) do
    files = if opts[:file] do
      [opts[:file]]
    else
      find_files(opts)
      |> Enum.filter(fn file ->
        content = File.read!(file)
        count_safe_patterns(content) > 0
      end)
    end

    IO.puts("Files to transform: #{length(files)}")
    IO.puts("Dry run: #{opts[:dry_run]}\n")

    if length(files) == 0 do
      IO.puts("No files need transformation.")
      System.halt(0)
    end

    total_changes = files
    |> Enum.chunk_every(opts[:batch])
    |> Enum.with_index(1)
    |> Enum.reduce(0, fn {batch, batch_num}, acc ->
      IO.puts("=== BATCH #{batch_num} ===")

      batch_changes = Enum.map(batch, fn file ->
        transform_file(file, opts)
      end)
      |> Enum.sum()

      IO.puts("Batch complete: #{batch_changes} changes\n")

      unless opts[:dry_run] do
        IO.puts("Verifying compilation...")
        case System.cmd("mix", ["compile"], stderr_to_stdout: true) do
          {_, 0} ->
            IO.puts("Compilation OK")
          {output, _} ->
            IO.puts("COMPILATION FAILED!")
            IO.puts(output)
            IO.puts("Rolling back batch...")
            rollback_batch(batch)
            System.halt(1)
        end
      end

      acc + batch_changes
    end)

    IO.puts(String.duplicate("=", 60))
    IO.puts("COMPLETE")
    IO.puts("Total changes: #{total_changes}")
    IO.puts("QDP eliminated: #{total_changes * 2}")

    if opts[:dry_run] do
      IO.puts("\n[DRY-RUN] No files were modified.")
      IO.puts("Run with --no-dry-run to apply changes.")
    end
  end

  defp transform_file(file_path, opts) do
    content = File.read!(file_path)
    {transformed, changes} = transform_content(content)

    relative = String.replace(file_path, File.cwd!() <> "/", "")

    if changes > 0 do
      if opts[:dry_run] do
        IO.puts("  [DRY-RUN] #{relative}: #{changes} changes")
      else
        File.write!(file_path <> ".bak", content)
        File.write!(file_path, transformed)
        IO.puts("  [WRITTEN] #{relative}: #{changes} changes")
      end
    end

    changes
  end

  defp transform_content(content) do
    lines = String.split(content, "\n")

    {transformed_lines, total_changes} =
      Enum.map_reduce(lines, 0, fn line, acc ->
        if should_skip_line?(line) do
          {line, acc}
        else
          {new_line, changes} = transform_line_safe(line)
          {new_line, acc + changes}
        end
      end)

    {Enum.join(transformed_lines, "\n"), total_changes}
  end

  # Lines to skip entirely
  defp should_skip_line?(line) do
    cond do
      # Comment
      String.match?(line, ~r/^\s*#/) -> true
      # Module attribute
      String.match?(line, ~r/@\w+\s*\[/) -> true
      # Already has Map.get
      String.contains?(line, "Map.get(") -> true
      # Chained access (struct.field[:key])
      String.match?(line, ~r/\w+\.\w+\[:[a-z_]+\]/) -> true
      # Capture shorthand (&1[:key])
      String.match?(line, ~r/&\d+\[:[a-z_]+\]/) -> true
      # String interpolation
      String.match?(line, ~r/#\{[^}]*\w+\[:[a-z_]+\]/) -> true
      # Multi-bracket (data[:a][:b])
      String.match?(line, ~r/\w+\[:[a-z_]+\]\[/) -> true
      # Inside function call as argument with complex structure
      String.match?(line, ~r/\(\s*\w+\[:[a-z_]+\]\s*,/) -> true
      # Keyword list access pattern [key: value]
      String.match?(line, ~r/\[:[a-z_]+:\s/) -> true
      true -> false
    end
  end

  defp transform_line_safe(line) do
    # Pattern 1: var[:key] || simple_default
    # Simple defaults: atoms, nil, true, false, integers, empty list/map
    {line, count1} = transform_with_simple_default(line)

    # Pattern 2: Standalone var[:key] not followed by ||
    {line, count2} = transform_standalone(line)

    {line, count1 + count2}
  end

  defp transform_with_simple_default(line) do
    # Match: standalone_var[:key] || simple_default
    # Simple defaults: atoms (:foo), nil, true, false, numbers (including underscored like 30_000), %{}, [], simple strings
    # IMPORTANT: Number regex uses negative lookahead (?!_) to avoid matching partial numbers like 30 from 30_000
    # Full number pattern: \d+(?:_\d+)* matches 30, 30_000, 1_000_000
    # String pattern: "..." (simple strings without interpolation)
    regex = ~r/(?<![.\w])([a-z_][a-z0-9_]*)\[(:[a-z_][a-z0-9_]*)\]\s*\|\|\s*(:[a-z_][a-z0-9_]*|nil|true|false|\d+(?:_\d+)*(?:\.\d+)?(?!_)|%\{\}|\[\]|"[^"#]*")/

    if String.match?(line, regex) do
      # Verify this is a standalone variable (not part of chain)
      transformed = Regex.replace(regex, line, fn _full, var, key, default ->
        "Map.get(#{var}, #{key}, #{default})"
      end)

      count = length(Regex.scan(regex, line))
      {transformed, count}
    else
      {line, 0}
    end
  end

  defp transform_standalone(line) do
    # Match: standalone_var[:key] NOT followed by || or [
    # Must be preceded by space, (, =, or start of line
    regex = ~r/(?<![.\w])([a-z_][a-z0-9_]*)\[(:[a-z_][a-z0-9_]*)\](?!\s*\|\|)(?!\s*\[)/

    if String.match?(line, regex) do
      transformed = Regex.replace(regex, line, fn _full, var, key ->
        "Map.get(#{var}, #{key})"
      end)

      count = length(Regex.scan(regex, line))
      {transformed, count}
    else
      {line, 0}
    end
  end

  defp count_safe_patterns(content) do
    lines = String.split(content, "\n")

    Enum.reduce(lines, 0, fn line, acc ->
      if should_skip_line?(line) do
        acc
      else
        {_, changes} = transform_line_safe(line)
        acc + changes
      end
    end)
  end

  defp find_files(opts) do
    base = if opts[:file], do: opts[:file], else: "apps"

    Path.wildcard("#{base}/**/*.ex")
    |> Enum.reject(&String.contains?(&1, "/deps/"))
    |> Enum.reject(&String.contains?(&1, "/_build/"))
    |> Enum.sort()
  end

  defp rollback_batch(files) do
    Enum.each(files, fn file ->
      backup = file <> ".bak"
      if File.exists?(backup) do
        File.rename!(backup, file)
        IO.puts("  Rolled back: #{Path.basename(file)}")
      end
    end)
  end
end

SafeMapAccessFixer.run(System.argv())
