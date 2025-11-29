#!/usr/bin/env elixir
# UnsafeMapAccess Automated Transformation Script
#
# This script transforms Category A (automatable) unsafe map access patterns:
# - A1: Simple access `map[:key]` → `Map.get(map, :key)`
# - A2: Scalar default `map[:key] || default` → `Map.get(map, :key, default)`
#
# Usage:
#   elixir scripts/transform_unsafe_map_access.exs [--dry-run] [--verbose] [--file PATH] [--batch N]
#
# Options:
#   --dry-run   Show what would be changed without making changes
#   --verbose   Show detailed transformation info
#   --file      Transform only specific file
#   --batch     Process N files at a time (default: 10)
#   --confirm   Require confirmation before each file

defmodule UnsafeMapAccessTransformer do
  @moduledoc """
  Automated transformer for Category A UnsafeMapAccess patterns.

  Pattern Categories:
  - A1: Simple access - `map[:key]` → `Map.get(map, :key)`
  - A2: Scalar default - `map[:key] || default` → `Map.get(map, :key, default)`

  Safety Rules:
  - Skip patterns inside comments or documentation
  - Skip patterns that are already Map.get
  - Skip complex patterns (B1-C5 categories)
  - Preserve original formatting/indentation
  """

  # A1 Pattern: Simple bracket access
  # Matches: variable[:atom_key] where variable is a simple identifier
  # Examples: params[:key], opts[:timeout], config[:debug]
  @a1_pattern ~r/\b([a-z_][a-z0-9_]*)\[(:[\w]+)\]/

  # A2 Pattern: Bracket access with scalar default
  # Matches: variable[:key] || scalar_default
  # Examples: opts[:timeout] || 5000, config[:enabled] || true
  @a2_pattern ~r/\b([a-z_][a-z0-9_]*)\[(:[\w]+)\]\s*\|\|\s*(true|false|nil|\d+(?:\.\d+)?|"[^"]*"|'[^']*'|:[a-z_][a-z0-9_]*)\b/

  def run(args) do
    opts = parse_args(args)

    IO.puts("\n🔄 UnsafeMapAccess Automated Transformer")
    IO.puts("=" <> String.duplicate("=", 45))

    if opts.dry_run do
      IO.puts("⚠️  DRY RUN MODE - No changes will be made\n")
    end

    files = get_target_files(opts)
    IO.puts("📁 Found #{length(files)} Elixir files to process\n")

    results = process_files(files, opts)
    print_summary(results, opts)
  end

  defp parse_args(args) do
    {opts, _, _} = OptionParser.parse(args,
      switches: [
        dry_run: :boolean,
        verbose: :boolean,
        file: :string,
        batch: :integer,
        confirm: :boolean
      ],
      aliases: [
        d: :dry_run,
        v: :verbose,
        f: :file,
        b: :batch,
        c: :confirm
      ]
    )

    %{
      dry_run: Keyword.get(opts, :dry_run, false),
      verbose: Keyword.get(opts, :verbose, false),
      file: Keyword.get(opts, :file, nil),
      batch: Keyword.get(opts, :batch, 10),
      confirm: Keyword.get(opts, :confirm, false)
    }
  end

  defp get_target_files(%{file: file}) when is_binary(file) do
    if File.exists?(file), do: [file], else: []
  end

  defp get_target_files(_opts) do
    Path.wildcard("apps/*/lib/**/*.ex")
    |> Enum.reject(&String.contains?(&1, "_build"))
    |> Enum.reject(&String.contains?(&1, "deps"))
    |> Enum.sort()
  end

  defp process_files(files, opts) do
    files
    |> Enum.chunk_every(opts.batch)
    |> Enum.with_index(1)
    |> Enum.flat_map(fn {batch, batch_num} ->
      total_batches = ceil(length(files) / opts.batch)
      IO.puts("Processing batch #{batch_num}/#{total_batches}...")

      Enum.map(batch, fn file ->
        process_file(file, opts)
      end)
    end)
  end

  defp process_file(file, opts) do
    content = File.read!(file)

    {new_content, transformations} = transform_content(content, opts)

    result = %{
      file: file,
      transformations: transformations,
      changed: content != new_content
    }

    if result.changed and not opts.dry_run do
      if opts.confirm do
        if confirm_changes?(file, transformations) do
          File.write!(file, new_content)
          IO.puts("  ✅ #{file} - #{length(transformations)} transformations applied")
        else
          IO.puts("  ⏭️  #{file} - skipped by user")
          %{result | changed: false}
        end
      else
        File.write!(file, new_content)
        if opts.verbose do
          IO.puts("  ✅ #{file} - #{length(transformations)} transformations applied")
        end
      end
    else
      if opts.verbose and length(transformations) > 0 do
        IO.puts("  📋 #{file} - #{length(transformations)} patterns found (dry run)")
      end
    end

    result
  end

  defp transform_content(content, opts) do
    lines = String.split(content, "\n")

    {transformed_lines, all_transformations} =
      lines
      |> Enum.with_index(1)
      |> Enum.map_reduce([], fn {line, line_num}, acc ->
        if skip_line?(line) do
          {line, acc}
        else
          {new_line, transformations} = transform_line(line, line_num, opts)
          {new_line, acc ++ transformations}
        end
      end)

    {Enum.join(transformed_lines, "\n"), all_transformations}
  end

  defp skip_line?(line) do
    trimmed = String.trim_leading(line)

    # Skip comments, documentation, and already safe patterns
    String.starts_with?(trimmed, "#") or
    String.starts_with?(trimmed, "@doc") or
    String.starts_with?(trimmed, "@moduledoc") or
    String.starts_with?(trimmed, "@spec") or
    String.starts_with?(trimmed, "@type") or
    String.contains?(line, "Map.get") or
    String.contains?(line, "# nosafe") or
    # Skip function definitions that use pattern matching (e.g., `def foo(opts) when is_map(opts[:key])`)
    # These are actually fine as-is for pattern matching
    Regex.match?(~r/^\s*(def|defp)\s+\w+.*when.*\[:/, line) or
    # Skip multiline strings/heredocs
    String.contains?(line, ~s(""")) or
    # Skip test assertions (they often check for bracket access intentionally)
    String.contains?(line, "assert ") and String.contains?(line, "[:") and String.contains?(line, "]") or
    # Skip pipe operations where bracket access is idiomatic
    Regex.match?(~r/\|>\s*[A-Z]\w*\.\w+.*\[:/, line) or
    # Skip struct.field[:key] patterns (these are accessing a struct field, not a map)
    # Examples: socket.assigns[:key], conn.assigns[:key], struct.field[:key]
    Regex.match?(~r/\w+\.\w+\[:/, line) or
    # Skip put_in/update_in/get_in macro path expressions
    Regex.match?(~r/(put_in|update_in|get_in|pop_in)\(/, line) or
    # Skip Access-based patterns with square brackets after a dot
    Regex.match?(~r/\.\w+\[/, line) or
    # Skip string interpolation containing bracket access (#{var[:key]})
    # These can break when transformed due to regex matching inside interpolation
    Regex.match?(~r/#\{[^}]*\[:/, line) or
    # Skip lines with Access key/all/at macros
    Regex.match?(~r/Access\.(key|all|at|elem|filter)\(/, line) or
    # Skip Kernel.put_in/get_in patterns with Access paths
    Regex.match?(~r/Kernel\.(put_in|get_in|update_in)\(/, line) or
    # Skip module attribute access patterns (@var[:key])
    # These become @Map.get(...) which is invalid
    Regex.match?(~r/@[a-z_][a-z0-9_]*\[:/, line) or
    # Skip lines with multiple bracket accesses (too risky for automated transformation)
    # because index shifting during transformation causes issues
    multiple_bracket_access?(line) or
    # Skip Enum.join with || patterns (complex default handling)
    Regex.match?(~r/Enum\.\w+\([^)]*\[:[^\]]+\]\s*\|\|/, line) or
    # Skip lines inside HEEx templates (interpolation can break)
    String.contains?(line, "{") and String.contains?(line, "}") and String.contains?(line, "[:") or
    # Skip case/cond/with clauses that use bracket access as pattern match
    Regex.match?(~r/^\s*\{.*\[:/, line)
  end

  defp multiple_bracket_access?(line) do
    # Count occurrences of [:key] pattern
    count = length(Regex.scan(~r/\[:[a-z_][a-z0-9_]*\]/, line))
    count > 1
  end

  defp transform_line(line, line_num, opts) do
    # Try A2 pattern first (more specific)
    {line1, t1} = apply_a2_transform(line, line_num, opts)

    # Then try A1 pattern
    {line2, t2} = apply_a1_transform(line1, line_num, opts)

    {line2, t1 ++ t2}
  end

  defp apply_a2_transform(line, line_num, _opts) do
    case Regex.scan(@a2_pattern, line, return: :index) do
      [] ->
        {line, []}
      matches ->
        {new_line, transformations} =
          matches
          |> Enum.reverse()  # Process from end to preserve indices
          |> Enum.reduce({line, []}, fn match_indices, {current_line, acc} ->
            [{start, length} | _] = match_indices
            original = String.slice(current_line, start, length)

            # Extract parts: var[:key] || default
            case Regex.run(@a2_pattern, original) do
              [_, var, key, default] ->
                replacement = "Map.get(#{var}, #{key}, #{default})"
                new_line = String.slice(current_line, 0, start) <>
                           replacement <>
                           String.slice(current_line, start + length, String.length(current_line))

                transformation = %{
                  line: line_num,
                  pattern: :a2,
                  original: original,
                  replacement: replacement
                }

                {new_line, [transformation | acc]}
              _ ->
                {current_line, acc}
            end
          end)

        {new_line, transformations}
    end
  end

  defp apply_a1_transform(line, line_num, _opts) do
    case Regex.scan(@a1_pattern, line, return: :index) do
      [] ->
        {line, []}
      matches ->
        # Filter out matches that are part of already transformed Map.get calls
        valid_matches = Enum.reject(matches, fn [{start, _length} | _] ->
          prefix = String.slice(line, max(0, start - 8), 8)
          String.contains?(prefix, "Map.get(")
        end)

        if valid_matches == [] do
          {line, []}
        else
          {new_line, transformations} =
            valid_matches
            |> Enum.reverse()
            |> Enum.reduce({line, []}, fn match_indices, {current_line, acc} ->
              [{start, length} | _] = match_indices
              original = String.slice(current_line, start, length)

              case Regex.run(@a1_pattern, original) do
                [_, var, key] ->
                  # Skip if this is part of a chained access (complex pattern)
                  suffix = String.slice(current_line, start + length, 2)
                  prefix_char = if start > 0, do: String.at(current_line, start - 1), else: ""

                  if suffix == "[:" or prefix_char == "]" do
                    # Chained access - skip (C1 category)
                    {current_line, acc}
                  else
                    replacement = "Map.get(#{var}, #{key})"
                    new_line = String.slice(current_line, 0, start) <>
                               replacement <>
                               String.slice(current_line, start + length, String.length(current_line))

                    transformation = %{
                      line: line_num,
                      pattern: :a1,
                      original: original,
                      replacement: replacement
                    }

                    {new_line, [transformation | acc]}
                  end
                _ ->
                  {current_line, acc}
              end
            end)

          {new_line, transformations}
        end
    end
  end

  defp confirm_changes?(file, transformations) do
    IO.puts("\n📄 File: #{file}")
    IO.puts("   Transformations:")
    Enum.each(transformations, fn t ->
      IO.puts("   Line #{t.line}: #{t.original} → #{t.replacement}")
    end)
    IO.write("\n   Apply changes? [y/N]: ")

    case IO.gets("") |> String.trim() |> String.downcase() do
      "y" -> true
      "yes" -> true
      _ -> false
    end
  end

  defp print_summary(results, opts) do
    total_files = length(results)
    changed_files = Enum.count(results, & &1.changed)
    total_transformations = results |> Enum.flat_map(& &1.transformations) |> length()

    a1_count = results
      |> Enum.flat_map(& &1.transformations)
      |> Enum.count(& &1.pattern == :a1)

    a2_count = results
      |> Enum.flat_map(& &1.transformations)
      |> Enum.count(& &1.pattern == :a2)

    IO.puts("\n" <> String.duplicate("=", 46))
    IO.puts("📊 TRANSFORMATION SUMMARY")
    IO.puts(String.duplicate("=", 46))
    IO.puts("Files processed:     #{total_files}")
    IO.puts("Files #{if opts.dry_run, do: "would be ", else: ""}changed:      #{changed_files}")
    IO.puts("Total transformations: #{total_transformations}")
    IO.puts("  - A1 (simple):       #{a1_count}")
    IO.puts("  - A2 (with default): #{a2_count}")
    IO.puts("QDP eliminated:        #{total_transformations * 2}")

    if opts.dry_run do
      IO.puts("\n⚠️  DRY RUN - No changes were made")
      IO.puts("   Run without --dry-run to apply transformations")
    else
      IO.puts("\n✅ Transformations applied successfully!")
      IO.puts("   Run `mix compile --warnings-as-errors` to verify")
    end
  end
end

# Run the transformer
UnsafeMapAccessTransformer.run(System.argv())
