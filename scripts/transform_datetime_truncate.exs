#!/usr/bin/env elixir
# DateTime.truncate Automated Transformation Script
#
# This script transforms DateTime.utc_now() patterns to DateTime.utc_now() |> DateTime.truncate(:second)
# for Ecto compatibility (Ecto requires :second precision, DateTime.utc_now() returns :microsecond)
#
# Usage:
#   elixir scripts/transform_datetime_truncate.exs [--dry-run] [--verbose] [--file PATH] [--batch N]
#
# Options:
#   --dry-run   Show what would be changed without making changes
#   --verbose   Show detailed transformation info
#   --file      Transform only specific file
#   --batch     Process N files at a time (default: 10)
#   --confirm   Require confirmation before each file

defmodule DateTimeTruncateTransformer do
  @moduledoc """
  Automated transformer for DateTime.utc_now() patterns to add truncation for Ecto compatibility.

  Safe Transformation Pattern:
  - `DateTime.utc_now()` → `DateTime.utc_now() |> DateTime.truncate(:second)`

  Context-Aware Rules:
  - ONLY transform in Ecto schema contexts (struct field assignments)
  - Skip patterns already using truncate
  - Skip patterns that pipe to other functions (iso8601, to_unix, etc.)
  - Skip comments and documentation
  - Skip test files (they may need microsecond precision)
  """

  # Pattern to find DateTime.utc_now() that needs transformation
  # Matches: DateTime.utc_now() when followed by comma, }, newline, or end of assignment
  # NOT followed by |> (already piped to something)
  @target_pattern ~r/DateTime\.utc_now\(\)(?!\s*\|>)/

  # Patterns that indicate Ecto schema context (field assignments in struct literals)
  # Includes both atom keys (field: value) and string keys ("field" => value)
  @schema_context_patterns [
    # Atom key patterns: field: DateTime.utc_now()
    ~r/^\s*(inserted_at|updated_at|created_at|started_at|completed_at|timestamp|registered_at|last_heartbeat|last_activity|checked_at|extracted_at|processed_at|synchronized_at|cached_at|enhanced_at|initialized_at|integrated_at|joined_at|assigned_at|generated_at|validation_timestamp|restored_at|last_reset|last_used|last_active|opens_at|last_check|last_active_at|last_processed_at|last_task_at|duration_ms|modified_at|accessed_at|synced_at|verified_at):\s*DateTime\.utc_now\(\)/,
    # String key patterns: "field" => DateTime.utc_now()
    ~r/"(inserted_at|updated_at|created_at|started_at|completed_at|timestamp|registered_at|last_heartbeat|last_activity|checked_at|extracted_at|processed_at|synchronized_at|cached_at|enhanced_at|initialized_at|integrated_at|joined_at|assigned_at|generated_at|validation_timestamp|restored_at|last_reset|last_used|last_active|opens_at|last_check|last_active_at|last_processed_at|last_task_at|duration_ms|modified_at|accessed_at|synced_at|verified_at|notified_at|updated|modified|accessed|modified_by_date)"\s*=>\s*DateTime\.utc_now\(\)/
  ]

  def run(args) do
    opts = parse_args(args)

    IO.puts("\n🔄 DateTime.truncate Automated Transformer")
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
        confirm: :boolean,
        aggressive: :boolean
      ],
      aliases: [
        d: :dry_run,
        v: :verbose,
        f: :file,
        b: :batch,
        c: :confirm,
        a: :aggressive
      ]
    )

    %{
      dry_run: Keyword.get(opts, :dry_run, false),
      verbose: Keyword.get(opts, :verbose, false),
      file: Keyword.get(opts, :file, nil),
      batch: Keyword.get(opts, :batch, 10),
      confirm: Keyword.get(opts, :confirm, false),
      aggressive: Keyword.get(opts, :aggressive, false)
    }
  end

  defp get_target_files(%{file: file}) when is_binary(file) do
    if File.exists?(file), do: [file], else: []
  end

  defp get_target_files(_opts) do
    # Only process lib/ files (not test files)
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
        if skip_line?(line, opts) do
          {line, acc}
        else
          {new_line, transformations} = transform_line(line, line_num, opts)
          {new_line, acc ++ transformations}
        end
      end)

    {Enum.join(transformed_lines, "\n"), all_transformations}
  end

  defp skip_line?(line, opts) do
    trimmed = String.trim_leading(line)

    # Skip comments, documentation
    String.starts_with?(trimmed, "#") or
    String.starts_with?(trimmed, "@doc") or
    String.starts_with?(trimmed, "@moduledoc") or
    String.starts_with?(trimmed, "@spec") or
    String.starts_with?(trimmed, "@type") or
    # Skip if already using truncate
    String.contains?(line, "DateTime.truncate") or
    # Skip if not containing DateTime.utc_now()
    not String.contains?(line, "DateTime.utc_now()") or
    # Skip if piping to other functions (|> DateTime.to_iso8601, |> DateTime.to_unix, etc.)
    Regex.match?(~r/DateTime\.utc_now\(\)\s*\|>/, line) or
    # Skip heredocs
    String.contains?(line, ~s(""")) or
    # Skip nosafe directive
    String.contains?(line, "# nosafe") or
    # Skip DateTime.diff calls (don't need truncation for calculations)
    String.contains?(line, "DateTime.diff") or
    # Skip DateTime.add calls
    String.contains?(line, "DateTime.add") or
    # Skip lines that don't have schema context patterns (unless aggressive mode)
    (not opts.aggressive and not has_schema_context?(line))
  end

  defp has_schema_context?(line) do
    Enum.any?(@schema_context_patterns, fn pattern ->
      Regex.match?(pattern, line)
    end)
  end

  defp transform_line(line, line_num, _opts) do
    if Regex.match?(@target_pattern, line) do
      # Replace DateTime.utc_now() with DateTime.utc_now() |> DateTime.truncate(:second)
      new_line = Regex.replace(
        @target_pattern,
        line,
        "DateTime.utc_now() |> DateTime.truncate(:second)"
      )

      if new_line != line do
        transformation = %{
          line: line_num,
          original: String.trim(line),
          replacement: String.trim(new_line)
        }
        {new_line, [transformation]}
      else
        {line, []}
      end
    else
      {line, []}
    end
  end

  defp confirm_changes?(file, transformations) do
    IO.puts("\n📄 File: #{file}")
    IO.puts("   Transformations:")
    Enum.each(transformations, fn t ->
      IO.puts("   Line #{t.line}:")
      IO.puts("     - #{t.original}")
      IO.puts("     + #{t.replacement}")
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

    IO.puts("\n" <> String.duplicate("=", 46))
    IO.puts("📊 TRANSFORMATION SUMMARY")
    IO.puts(String.duplicate("=", 46))
    IO.puts("Files processed:     #{total_files}")
    IO.puts("Files #{if opts.dry_run, do: "would be ", else: ""}changed:      #{changed_files}")
    IO.puts("Total transformations: #{total_transformations}")
    IO.puts("QDP eliminated:        #{total_transformations * 2}")

    if opts.dry_run do
      IO.puts("\n⚠️  DRY RUN - No changes were made")
      IO.puts("   Run without --dry-run to apply transformations")
      IO.puts("   Use --aggressive for broader transformation scope")
    else
      IO.puts("\n✅ Transformations applied successfully!")
      IO.puts("   Run `mix compile --warnings-as-errors` to verify")
    end
  end
end

# Run the transformer
DateTimeTruncateTransformer.run(System.argv())
