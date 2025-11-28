#!/usr/bin/env elixir
# ARCHER SUPREME MEGA-CASCADE AUTOMATION
# UnsafeMapAccess Transformer - Batch Processing Script
#
# Transforms: map[:key] -> Map.get(map, :key)
# Transforms: opts[:key] || default -> Map.get(opts, :key, default)
#
# Usage:
#   mix run scripts/unsafe_map_access_transformer.exs --dry-run
#   mix run scripts/unsafe_map_access_transformer.exs --batch=500
#   mix run scripts/unsafe_map_access_transformer.exs --file=path/to/file.ex

defmodule UnsafeMapAccessTransformer do
  @moduledoc """
  ARCHER SUPREME MEGA-CASCADE Automation Tool

  Transforms unsafe bracket map access to safe Map.get/2 or Map.get/3 calls.

  ## Patterns Transformed

  1. Simple access: `map[:key]` -> `Map.get(map, :key)`
  2. Access with default: `map[:key] || default` -> `Map.get(map, :key, default)`
  3. Nested access preserved: `map[:key][:nested]` -> requires manual review
  4. Keyword list access: `opts[:key]` -> `Map.get(opts, :key)` (for maps only)

  ## Safety Mechanisms

  - Dry-run mode by default
  - Batch processing for large codebases
  - Compilation verification after each batch
  - Automatic rollback on failure
  - Detailed logging and metrics
  """

  @doc """
  Main entry point - parses args and executes transformation
  """
  def run(args) do
    opts = parse_args(args)

    IO.puts("\n" <> String.duplicate("=", 70))
    IO.puts("ARCHER SUPREME MEGA-CASCADE AUTOMATION")
    IO.puts("UnsafeMapAccess Transformation Engine")
    IO.puts(String.duplicate("=", 70) <> "\n")

    cond do
      opts[:help] ->
        print_help()

      opts[:analyze] ->
        analyze_codebase(opts)

      opts[:file] ->
        transform_single_file(opts[:file], opts)

      true ->
        transform_batch(opts)
    end
  end

  defp parse_args(args) do
    {opts, _, _} = OptionParser.parse(args,
      switches: [
        dry_run: :boolean,
        batch: :integer,
        file: :string,
        analyze: :boolean,
        help: :boolean,
        verbose: :boolean,
        exclude_tests: :boolean,
        skip_verification: :boolean
      ],
      aliases: [
        d: :dry_run,
        b: :batch,
        f: :file,
        a: :analyze,
        h: :help,
        v: :verbose
      ]
    )

    # Default to dry-run for safety
    Keyword.put_new(opts, :dry_run, true)
    |> Keyword.put_new(:batch, 100)
    |> Keyword.put_new(:exclude_tests, false)
  end

  defp print_help do
    IO.puts("""
    ARCHER SUPREME MEGA-CASCADE - UnsafeMapAccess Transformer

    Usage:
      mix run scripts/unsafe_map_access_transformer.exs [options]

    Options:
      -d, --dry-run          Preview changes without writing (default: true)
      -b, --batch=N          Process N files per batch (default: 100)
      -f, --file=PATH        Transform single file
      -a, --analyze          Analyze codebase without transforming
      -v, --verbose          Show detailed output
      --exclude-tests        Skip test files
      --skip-verification    Skip compilation verification (dangerous!)
      -h, --help             Show this help

    Examples:
      # Analyze the codebase (safe)
      mix run scripts/unsafe_map_access_transformer.exs --analyze

      # Preview changes for a single file
      mix run scripts/unsafe_map_access_transformer.exs -f apps/prismatic/lib/foo.ex

      # Execute transformation (disable dry-run)
      mix run scripts/unsafe_map_access_transformer.exs --no-dry-run --batch=200

    Safety:
      - Always runs in dry-run mode unless --no-dry-run is specified
      - Verifies compilation after each batch
      - Creates backup files before modification
    """)
  end

  @doc """
  Analyze codebase and report on UnsafeMapAccess violations
  """
  def analyze_codebase(opts) do
    IO.puts("Scanning codebase for UnsafeMapAccess patterns...\n")

    files = find_elixir_files(opts)
    total_files = length(files)

    results = files
    |> Enum.with_index(1)
    |> Enum.map(fn {file, idx} ->
      if opts[:verbose] do
        IO.write("\rAnalyzing [#{idx}/#{total_files}]: #{Path.basename(file)}          ")
      end
      analyze_file_with_complexity(file)
    end)

    IO.puts("\n")

    total_violations = Enum.sum(Enum.map(results, fn {_, count, _, _} -> count end))
    total_simple = Enum.sum(Enum.map(results, fn {_, _, simple, _} -> simple end))
    total_complex = Enum.sum(Enum.map(results, fn {_, _, _, complex} -> complex end))
    files_with_violations = Enum.count(results, fn {_, count, _, _} -> count > 0 end)

    # Top files by violation count
    top_files = results
    |> Enum.filter(fn {_, count, _, _} -> count > 0 end)
    |> Enum.sort_by(fn {_, count, _, _} -> -count end)
    |> Enum.take(20)

    IO.puts(String.duplicate("-", 70))
    IO.puts("ANALYSIS COMPLETE")
    IO.puts(String.duplicate("-", 70))
    IO.puts("")
    IO.puts("Total files scanned:    #{total_files}")
    IO.puts("Files with violations:  #{files_with_violations}")
    IO.puts("Total violations:       #{total_violations}")
    IO.puts("")
    IO.puts("PATTERN COMPLEXITY BREAKDOWN:")
    IO.puts("  Simple (automatable):  #{total_simple} (#{percentage(total_simple, total_violations)}%)")
    IO.puts("  Complex (manual):      #{total_complex} (#{percentage(total_complex, total_violations)}%)")
    IO.puts("")
    IO.puts("QDP Impact:             #{total_violations * 2} (#{total_violations} x 2 QDP each)")
    IO.puts("Automatable QDP:        #{total_simple * 2}")
    IO.puts("Manual Review QDP:      #{total_complex * 2}")
    IO.puts("")
    IO.puts("Top 20 files by violation count:")
    IO.puts("")

    top_files
    |> Enum.with_index(1)
    |> Enum.each(fn {{file, count, simple, complex}, idx} ->
      relative = String.replace(file, File.cwd!() <> "/", "")
      complexity_note = if complex > 0, do: " (#{simple} auto, #{complex} manual)", else: ""
      IO.puts("  #{String.pad_leading(to_string(idx), 2)}. #{String.pad_trailing(relative, 50)} #{count}#{complexity_note}")
    end)

    IO.puts("")
    IO.puts(String.duplicate("-", 70))
    IO.puts("RECOMMENDATIONS:")
    IO.puts("  1. Run automated transformation for #{total_simple} simple patterns:")
    IO.puts("     mix run scripts/unsafe_map_access_transformer.exs --no-dry-run --batch=50")
    IO.puts("")
    IO.puts("  2. Review #{total_complex} complex patterns manually (chained access, captures, etc.)")
    IO.puts("     See: .claude/patterns/map-access-safety.md for guidance")
    IO.puts(String.duplicate("-", 70))
  end

  defp percentage(part, total) when total > 0, do: Float.round(part / total * 100, 1)
  defp percentage(_, _), do: 0.0

  defp analyze_file_with_complexity(file_path) do
    content = File.read!(file_path)
    lines = String.split(content, "\n")

    {simple_count, complex_count} = lines
    |> Enum.reduce({0, 0}, fn line, {simple, complex} ->
      case classify_pattern(line) do
        :simple -> {simple + 1, complex}
        :complex -> {simple, complex + 1}
        :none -> {simple, complex}
      end
    end)

    total = simple_count + complex_count
    {file_path, total, simple_count, complex_count}
  end

  defp analyze_file(file_path) do
    content = File.read!(file_path)
    lines = String.split(content, "\n")

    patterns = lines
    |> Enum.with_index(1)
    |> Enum.filter(fn {line, _} -> has_unsafe_access?(line) end)
    |> Enum.map(fn {line, num} -> {num, line} end)

    {file_path, length(patterns), patterns}
  end

  defp has_unsafe_access?(line) do
    # Match bracket access patterns but exclude safe patterns
    String.match?(line, ~r/\w+\[:[a-z_]+\]/) and
      not String.match?(line, ~r/^\s*#/) and  # Not a comment
      not String.match?(line, ~r/@\w+\s*\[/) and  # Not module attribute definition
      not String.match?(line, ~r/defmodule|def\s|defp\s|defmacro/) and  # Not function definition
      not String.match?(line, ~r/\[\s*:\w+\s*\|\s*\w+\s*\]/) and  # Not list pattern match [head | tail]
      not String.match?(line, ~r/case\s+.*\[.*\].*do/) and # Not case statement patterns
      not String.contains?(line, "Map.get(") # Not already transformed
  end

  @doc """
  Classify a line's unsafe access pattern complexity.
  Returns :simple, :complex, or :none
  """
  def classify_pattern(line) do
    cond do
      not has_unsafe_access?(line) ->
        :none

      # Complex patterns that require manual review
      String.match?(line, ~r/\w+\.\w+\[:[a-z_]+\]/) ->
        :complex  # Chained access: struct.field[:key]

      String.match?(line, ~r/&\s*&?\d+\[:[a-z_]+\]/) ->
        :complex  # Capture shorthand: & &1[:key]

      String.match?(line, ~r/#\{[^}]*\w+\[:[a-z_]+\]/) ->
        :complex  # String interpolation: "#{var[:key]}"

      String.match?(line, ~r/\w+\[:[a-z_]+\]\s*\|\|\s*[\[\{]/) ->
        :complex  # Complex list/map default

      String.match?(line, ~r/\w+\[:[a-z_]+\]\s*\|\|\s*\w+\(/) ->
        :complex  # Function call default

      String.match?(line, ~r/\w+\[:[a-z_]+\]\[:[a-z_]+\]/) ->
        :complex  # Multi-bracket: data[:a][:b]

      true ->
        :simple  # Safe for automated transformation
    end
  end

  @doc """
  Transform a single file
  """
  def transform_single_file(file_path, opts) do
    IO.puts("Transforming file: #{file_path}")

    unless File.exists?(file_path) do
      IO.puts("ERROR: File not found: #{file_path}")
      System.halt(1)
    end

    {original, transformed, changes} = transform_file_content(file_path)

    if changes == 0 do
      IO.puts("No transformations needed.")
    else
      IO.puts("Transformations: #{changes}")

      if opts[:verbose] do
        IO.puts("\n--- DIFF ---")
        show_diff(original, transformed)
        IO.puts("--- END DIFF ---\n")
      end

      if opts[:dry_run] do
        IO.puts("\n[DRY-RUN] Would write #{changes} transformations to #{file_path}")
      else
        # Backup original
        backup_path = file_path <> ".bak"
        File.write!(backup_path, original)

        # Write transformed
        File.write!(file_path, transformed)

        IO.puts("Written #{changes} transformations to #{file_path}")
        IO.puts("Backup saved to #{backup_path}")

        # Verify compilation
        unless opts[:skip_verification] do
          verify_compilation(file_path)
        end
      end
    end
  end

  @doc """
  Transform files in batches
  """
  def transform_batch(opts) do
    IO.puts("Finding files to transform...")

    files = find_elixir_files(opts)
    |> Enum.filter(fn file ->
      {_, count, _} = analyze_file(file)
      count > 0
    end)

    total_files = length(files)
    batch_size = opts[:batch]

    IO.puts("Files with violations: #{total_files}")
    IO.puts("Batch size: #{batch_size}")
    IO.puts("Dry run: #{opts[:dry_run]}")
    IO.puts("")

    if total_files == 0 do
      IO.puts("No files need transformation. Victory already achieved!")
      System.halt(0)
    end

    batches = Enum.chunk_every(files, batch_size)
    total_batches = length(batches)

    IO.puts("Processing #{total_batches} batches...")
    IO.puts("")

    results = batches
    |> Enum.with_index(1)
    |> Enum.reduce({0, 0, []}, fn {batch, batch_num}, {total_changes, total_files_processed, errors} ->
      IO.puts("=== BATCH #{batch_num}/#{total_batches} ===")

      batch_results = Enum.map(batch, fn file ->
        transform_file_with_result(file, opts)
      end)

      batch_changes = Enum.sum(Enum.map(batch_results, fn {_, changes, _} -> changes end))
      batch_errors = Enum.filter(batch_results, fn {_, _, error} -> error != nil end)

      IO.puts("Batch #{batch_num} complete: #{batch_changes} changes in #{length(batch)} files")

      unless opts[:dry_run] or opts[:skip_verification] do
        IO.puts("Verifying compilation...")
        case verify_batch_compilation() do
          :ok ->
            IO.puts("Compilation OK")
          {:error, msg} ->
            IO.puts("COMPILATION FAILED: #{msg}")
            IO.puts("Rolling back batch...")
            rollback_batch(batch)
        end
      end

      IO.puts("")

      {
        total_changes + batch_changes,
        total_files_processed + length(batch),
        errors ++ batch_errors
      }
    end)

    {total_changes, files_processed, errors} = results

    IO.puts(String.duplicate("=", 70))
    IO.puts("MEGA-CASCADE COMPLETE")
    IO.puts(String.duplicate("=", 70))
    IO.puts("")
    IO.puts("Files processed:     #{files_processed}")
    IO.puts("Total changes:       #{total_changes}")
    IO.puts("QDP eliminated:      #{total_changes * 2}")
    IO.puts("Errors:              #{length(errors)}")

    if opts[:dry_run] do
      IO.puts("")
      IO.puts("[DRY-RUN] No files were modified.")
      IO.puts("Run with --no-dry-run to apply transformations.")
    end
  end

  defp find_elixir_files(opts) do
    base_path = "apps"

    Path.wildcard("#{base_path}/**/*.ex")
    |> Enum.reject(fn path -> String.contains?(path, "/deps/") end)
    |> Enum.reject(fn path ->
      opts[:exclude_tests] and String.contains?(path, "/test/")
    end)
    |> Enum.sort()
  end

  defp transform_file_with_result(file_path, opts) do
    try do
      {original, transformed, changes} = transform_file_content(file_path)

      if changes > 0 and not opts[:dry_run] do
        # Backup and write
        File.write!(file_path <> ".bak", original)
        File.write!(file_path, transformed)
      end

      relative = String.replace(file_path, File.cwd!() <> "/", "")
      if changes > 0 do
        status = if opts[:dry_run], do: "[DRY-RUN]", else: "[WRITTEN]"
        IO.puts("  #{status} #{relative}: #{changes} changes")
      end

      {file_path, changes, nil}
    rescue
      e ->
        IO.puts("  [ERROR] #{file_path}: #{inspect(e)}")
        {file_path, 0, e}
    end
  end

  defp transform_file_content(file_path) do
    original = File.read!(file_path)
    lines = String.split(original, "\n")

    {transformed_lines, changes} = lines
    |> Enum.map_reduce(0, fn line, acc ->
      {transformed, changed} = transform_line(line)
      {transformed, acc + changed}
    end)

    transformed = Enum.join(transformed_lines, "\n")

    {original, transformed, changes}
  end

  defp transform_line(line) do
    # Skip comments, module attributes, and certain patterns
    cond do
      String.match?(line, ~r/^\s*#/) ->
        {line, 0}

      String.match?(line, ~r/@\w+\s*\[/) ->
        {line, 0}

      String.match?(line, ~r/\[\s*:\w+\s*\|\s*\w+\s*\]/) ->
        # Pattern match [head | tail] - skip
        {line, 0}

      # Skip lines with bracket access inside string interpolation
      # These require manual review due to complex nesting
      String.match?(line, ~r/#\{[^}]*\w+\[:[a-z_]+\][^}]*\}/) ->
        {line, 0}

      # Skip capture shorthand &1[:key], &2[:key], etc
      String.match?(line, ~r/&\d+\[:[a-z_]+\]/) ->
        {line, 0}

      true ->
        transform_bracket_access(line)
    end
  end

  defp transform_bracket_access(line) do
    # Pattern: var[:key] || default -> Map.get(var, :key, default)
    # This must come FIRST to handle the more specific pattern
    {line, count1} = transform_with_default(line)

    # Pattern: var[:key] -> Map.get(var, :key)
    {line, count2} = transform_simple_access(line)

    {line, count1 + count2}
  end

  defp transform_with_default(line) do
    # Match: variable[:key] || default_value
    # Transform to: Map.get(variable, :key, default_value)

    # CONSERVATIVE: Only match simple scalar defaults
    # Avoid: lists, maps, function calls, multi-char strings
    # Safe defaults: integers, floats, atoms, nil, true, false, empty map/list, simple strings
    regex = ~r/(\w+)\[(:[a-z_]+)\]\s*\|\|\s*(:[\w_]+|nil|true|false|\d+(?:\.\d+)?|%\{\}|\[\])/

    if String.match?(line, regex) do
      transformed = Regex.replace(regex, line, fn _, var, key, default ->
        "Map.get(#{var}, #{key}, #{default})"
      end)

      # Count how many replacements were made
      count = length(Regex.scan(regex, line))
      {transformed, count}
    else
      {line, 0}
    end
  end

  defp transform_simple_access(line) do
    # Match: variable[:key] (not followed by || or another [)
    # Transform to: Map.get(variable, :key)

    # Skip if already transformed (contains Map.get)
    if String.contains?(line, "Map.get(") do
      {line, 0}
    else
      # CONSERVATIVE: Skip lines with complex patterns that could break
      # - Lines with || followed by complex defaults (lists, function calls)
      # - Lines inside map/list literals that might be assignment targets
      # - Lines with pipe access patterns
      # - Lines with chained access (struct.field[:key])
      cond do
        # Skip lines with || and complex defaults
        String.match?(line, ~r/\w+\[:[a-z_]+\]\s*\|\|\s*[\[\{]/) ->
          {line, 0}

        # Skip lines with || and function calls
        String.match?(line, ~r/\w+\[:[a-z_]+\]\s*\|\|\s*\w+\(/) ->
          {line, 0}

        # Skip lines with multiple bracket accesses in assignment context
        String.match?(line, ~r/%\{.*\w+\[:[a-z_]+\]/) ->
          {line, 0}

        # CRITICAL FIX: Skip lines with chained access (struct.field[:key])
        # This pattern would incorrectly transform:
        #   event.payload[:capabilities] -> event.Map.get(payload, :capabilities) (WRONG)
        # The correct transformation would be:
        #   event.payload[:capabilities] -> Map.get(event.payload, :capabilities)
        # But this requires semantic understanding, so we skip these for manual review
        String.match?(line, ~r/\w+\.\w+\[:[a-z_]+\]/) ->
          {line, 0}

        # Skip capture shorthand patterns: & &1[:key], &(&1[:key])
        String.match?(line, ~r/&\s*&?\d+\[:[a-z_]+\]/) ->
          {line, 0}

        # Skip string interpolation patterns: "#{var[:key]}"
        String.match?(line, ~r/#\{[^}]*\w+\[:[a-z_]+\]/) ->
          {line, 0}

        true ->
          # Match simple variable names only (standalone, not chained)
          # The variable must be at word boundary and not preceded by a dot
          # Pattern: word_boundary + variable + [:key] + not followed by || or [
          #
          # We use a two-step approach:
          # 1. Match potential patterns
          # 2. Verify each match is not preceded by a dot

          # First, find all potential matches
          potential_regex = ~r/\b(\w+)\[(:[a-z_][a-z0-9_]*)\](?!\s*\|\|)(?!\s*\[)/

          if String.match?(line, potential_regex) do
            # Transform each match, but verify it's not chained
            transformed = Regex.replace(potential_regex, line, fn full_match, var, key ->
              # Check if this specific match is preceded by a dot
              # Find the position of this match in the line
              case :binary.match(line, full_match) do
                {pos, _len} when pos > 0 ->
                  # Check the character before this match
                  char_before = String.at(line, pos - 1)
                  if char_before == "." do
                    # Chained access - keep original
                    full_match
                  else
                    # Safe to transform
                    "Map.get(#{var}, #{key})"
                  end

                {0, _len} ->
                  # At start of line - safe to transform
                  "Map.get(#{var}, #{key})"

                :nomatch ->
                  # Should not happen, keep original
                  full_match
              end
            end)

            # Count actual transformations (not skipped chains)
            count = count_actual_transformations(line, transformed)
            {transformed, count}
          else
            {line, 0}
          end
      end
    end
  end

  # Count how many actual transformations were made
  defp count_actual_transformations(original, transformed) do
    if original == transformed do
      0
    else
      # Count Map.get occurrences in transformed that weren't in original
      original_count = length(Regex.scan(~r/Map\.get\(/, original))
      transformed_count = length(Regex.scan(~r/Map\.get\(/, transformed))
      transformed_count - original_count
    end
  end

  defp show_diff(original, transformed) do
    orig_lines = String.split(original, "\n")
    trans_lines = String.split(transformed, "\n")

    Enum.zip(orig_lines, trans_lines)
    |> Enum.with_index(1)
    |> Enum.filter(fn {{o, t}, _} -> o != t end)
    |> Enum.take(20)
    |> Enum.each(fn {{orig, trans}, line_num} ->
      IO.puts("L#{line_num}:")
      IO.puts("  - #{String.trim(orig)}")
      IO.puts("  + #{String.trim(trans)}")
    end)
  end

  defp verify_compilation(file_path) do
    IO.puts("Verifying compilation of #{Path.basename(file_path)}...")

    case System.cmd("mix", ["compile", "--force", file_path], stderr_to_stdout: true) do
      {_, 0} ->
        IO.puts("Compilation successful")
        :ok
      {output, _} ->
        IO.puts("Compilation failed:")
        IO.puts(output)
        {:error, output}
    end
  end

  defp verify_batch_compilation do
    case System.cmd("mix", ["compile"], stderr_to_stdout: true) do
      {_, 0} -> :ok
      {output, _} -> {:error, output}
    end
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

# Execute the transformer
UnsafeMapAccessTransformer.run(System.argv())
