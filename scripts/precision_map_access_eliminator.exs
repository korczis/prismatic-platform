#!/usr/bin/env elixir
# ARCHER PRECISION - Precision Map Access Eliminator
# Targets remaining complex unsafe map access patterns
# Focus: map_var[key] patterns that escaped safe transformation

defmodule PrecisionMapAccessEliminator do
  @moduledoc """
  Precision eliminator for remaining unsafe map access violations.
  Targets complex patterns that safe fixer skipped.
  """

  def run(args) do
    opts = parse_args(args)

    IO.puts("\n" <> String.duplicate("=", 60))
    IO.puts("ARCHER PRECISION - Map Access Eliminator")
    IO.puts("Targeting Complex Remaining Patterns")
    IO.puts(String.duplicate("=", 60) <> "\n")

    if opts[:analyze] do
      analyze_remaining_violations(opts)
    else
      eliminate_violations(opts)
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
    |> Keyword.put_new(:batch, 25)
  end

  def analyze_remaining_violations(opts) do
    files = find_elixir_files()
    IO.puts("Analyzing #{length(files)} files for precision patterns...\n")

    violations = Enum.flat_map(files, fn file ->
      content = File.read!(file)
      find_precision_violations(content, file)
    end)
    |> Enum.sort_by(fn {file, _, _} -> file end)

    IO.puts("Found #{length(violations)} precision violations:\n")

    violations
    |> Enum.group_by(fn {file, _, _} -> file end)
    |> Enum.with_index(1)
    |> Enum.each(fn {{file, file_violations}, idx} ->
      relative = String.replace(file, File.cwd!() <> "/", "")
      IO.puts("#{String.pad_leading(to_string(idx), 3)}. #{relative}: #{length(file_violations)} violations")

      if opts[:verbose] do
        file_violations
        |> Enum.with_index(1)
        |> Enum.each(fn {{_, line_no, pattern}, v_idx} ->
          IO.puts("     #{v_idx}. Line #{line_no}: #{String.trim(pattern)}")
        end)
        IO.puts("")
      end
    end)

    IO.puts("\nPattern categories:")
    pattern_counts = violations
    |> Enum.group_by(fn {_, _, pattern} -> categorize_pattern(pattern) end)
    |> Enum.map(fn {category, patterns} -> {category, length(patterns)} end)
    |> Enum.sort_by(fn {_, count} -> -count end)

    pattern_counts
    |> Enum.each(fn {category, count} ->
      IO.puts("  #{category}: #{count} violations")
    end)
  end

  def eliminate_violations(opts) do
    files = if opts[:file] do
      [opts[:file]]
    else
      find_elixir_files()
      |> Enum.filter(fn file ->
        content = File.read!(file)
        find_precision_violations(content, file) != []
      end)
    end

    IO.puts("Files to transform: #{length(files)}")
    IO.puts("Dry run: #{opts[:dry_run]}\n")

    if length(files) == 0 do
      IO.puts("No files need precision transformation.")
      System.halt(0)
    end

    total_changes = files
    |> Enum.chunk_every(opts[:batch])
    |> Enum.with_index(1)
    |> Enum.reduce(0, fn {batch, batch_num}, acc ->
      IO.puts("=== PRECISION BATCH #{batch_num} ===")

      batch_changes = Enum.map(batch, fn file ->
        transform_file_precision(file, opts)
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
    IO.puts("PRECISION ELIMINATION COMPLETE")
    IO.puts("Total changes: #{total_changes}")
    IO.puts("QDP eliminated: #{total_changes * 2}")

    if opts[:dry_run] do
      IO.puts("\n[DRY-RUN] No files were modified.")
      IO.puts("Run with --no-dry-run to apply changes.")
    end
  end

  defp find_precision_violations(content, file) do
    lines = String.split(content, "\n")

    lines
    |> Enum.with_index(1)
    |> Enum.flat_map(fn {line, line_no} ->
      if should_analyze_line?(line) do
        find_line_violations(line, line_no)
      else
        []
      end
    end)
    |> Enum.map(fn {line_no, pattern} -> {file, line_no, pattern} end)
  end

  defp should_analyze_line?(line) do
    not (
      # Skip comments
      String.match?(line, ~r/^\s*#/) or
      # Skip already converted
      String.contains?(line, "Map.get(") or
      # Skip list literals (not map access)
      String.match?(line, ~r/^\s*\[.*\]/) or
      # Skip single-element pattern matches
      String.match?(line, ~r/\[_?[a-z_][a-z0-9_]*\]/) or
      # Skip apply calls
      String.contains?(line, "apply(") or
      # Skip string interpolation
      String.contains?(line, "#{")
    )
  end

  defp find_line_violations(line, line_no) do
    # Pattern: variable_name[key] where key is atom or variable
    # Match: map_var[:atom] or map_var[variable]
    regex = ~r/([a-z_][a-z0-9_]*)(\[(?::[a-z_][a-z0-9_]*|[a-z_][a-z0-9_]*)\])/

    Regex.scan(regex, line, return: :index)
    |> Enum.map(fn [_full, {var_start, var_len}, {access_start, access_len}] ->
      var = String.slice(line, var_start, var_len)
      access = String.slice(line, access_start, access_len)
      pattern = var <> access
      {line_no, pattern}
    end)
    |> Enum.filter(fn {_, pattern} -> is_unsafe_pattern?(pattern, line) end)
  end

  defp is_unsafe_pattern?(pattern, line) do
    cond do
      # Skip if part of function definition
      String.contains?(line, "def ") or String.contains?(line, "defp ") -> false
      # Skip if it's a case pattern match
      String.match?(line, ~r/^\s*(case|->|when)/) -> false
      # Skip if it's in function call arguments (likely pattern match)
      String.match?(line, ~r/apply\([^)]*#{Regex.escape(pattern)}/) -> false
      # Include if it's a map access operation
      true -> true
    end
  end

  defp categorize_pattern(pattern) do
    cond do
      String.contains?(pattern, "[:") -> "atom_key_access"
      String.match?(pattern, ~r/\[[a-z_][a-z0-9_]*\]/) -> "variable_key_access"
      true -> "other_access"
    end
  end

  defp transform_file_precision(file_path, opts) do
    content = File.read!(file_path)
    {transformed, changes} = transform_content_precision(content)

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

  defp transform_content_precision(content) do
    lines = String.split(content, "\n")

    {transformed_lines, total_changes} =
      Enum.map_reduce(lines, 0, fn line, acc ->
        if should_analyze_line?(line) do
          {new_line, changes} = transform_line_precision(line)
          {new_line, acc + changes}
        else
          {line, acc}
        end
      end)

    {Enum.join(transformed_lines, "\n"), total_changes}
  end

  defp transform_line_precision(line) do
    # Pattern 1: var[:atom] -> Map.get(var, :atom)
    {line, count1} = transform_atom_access(line)

    # Pattern 2: var[variable] -> Map.get(var, variable)
    {line, count2} = transform_variable_access(line)

    {line, count1 + count2}
  end

  defp transform_atom_access(line) do
    regex = ~r/([a-z_][a-z0-9_]*)\[(:[a-z_][a-z0-9_]*)\]/

    if String.match?(line, regex) and not excluded_from_transform?(line) do
      transformed = Regex.replace(regex, line, fn _, var, key ->
        "Map.get(#{var}, #{key})"
      end)

      count = length(Regex.scan(regex, line))
      {transformed, count}
    else
      {line, 0}
    end
  end

  defp transform_variable_access(line) do
    # Only transform if it's clearly a map access, not pattern matching
    regex = ~r/([a-z_][a-z0-9_]*)\[([a-z_][a-z0-9_]*)\]/

    if String.match?(line, regex) and
       not excluded_from_transform?(line) and
       is_map_access_context?(line) do

      transformed = Regex.replace(regex, line, fn _, var, key ->
        "Map.get(#{var}, #{key})"
      end)

      count = length(Regex.scan(regex, line))
      {transformed, count}
    else
      {line, 0}
    end
  end

  defp excluded_from_transform?(line) do
    cond do
      # Function definitions
      String.contains?(line, "def ") or String.contains?(line, "defp ") -> true
      # Pattern matches
      String.match?(line, ~r/^\s*(case|->|when|=)/) -> true
      # Apply calls
      String.contains?(line, "apply(") -> true
      # Comments
      String.match?(line, ~r/^\s*#/) -> true
      # Already transformed
      String.contains?(line, "Map.get(") -> true
      true -> false
    end
  end

  defp is_map_access_context?(line) do
    cond do
      # Assignment context suggests map access
      String.contains?(line, " = ") -> true
      # Return value context
      String.match?(line, ~r/^\s*(do|else)/) -> true
      # Function call argument
      String.match?(line, ~r/\([^)]*[a-z_][a-z0-9_]*\[[a-z_][a-z0-9_]*\]/) -> true
      # Comparison or operation
      String.match?(line, ~r/(==|!=|&&|\|\||<|>|\\+|-|\\*|\\/)/) -> true
      true -> false
    end
  end

  defp find_elixir_files do
    Path.wildcard("apps/**/*.ex")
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

PrecisionMapAccessEliminator.run(System.argv())