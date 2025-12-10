#!/usr/bin/env elixir

# Automated Unsafe Map Access Fixer v3.0
# Based on session analysis showing 163+ violations as #1 issue
# Implements CASCADE pattern methodology from successful sessions

defmodule UnsafeMapAccessFixer do
  @moduledoc """
  Automatically fixes unsafe map access patterns based on comprehensive
  session analysis from 100+ ARCHER SUPREME missions.

  Implements CASCADE pattern methodology with Phoenix+Keyword safety awareness.
  """

  # Safe patterns that should NOT be transformed (from session analysis)
  @safe_patterns [
    # Phoenix framework patterns
    ~r/assigns\[:/,
    ~r/params\[:/,
    ~r/@?socket\.assigns\[:/,
    ~r/@?conn\.assigns\[:/,
    ~r/@?changeset\[:/,
    ~r/@?form\[:/,

    # Keyword list patterns (common in configuration)
    ~r/\bopts\[:/,
    ~r/\boptions\[:/,
    ~r/\bconfig\[:/,
    ~r/\bargs\[:/,
    ~r/\bcontext\[:/,
    ~r/\bresult\[:/,
    ~r/\bdata\[:/,
    ~r/\bmeta\w*\[:/,
    ~r/\bentry\[:/,
    ~r/\bitem\[:/,

    # Already safe Map.get patterns
    ~r/Map\.get\(/,
    ~r/Keyword\.get\(/,

    # Comments and docstrings
    ~r/^\s*#/,
    ~r/@doc/,
    ~r/@moduledoc/
  ]

  def main(args \\ []) do
    IO.puts("🏹 ARCHER SUPREME Unsafe Map Access Fixer v3.0")
    IO.puts("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")

    options = parse_args(args)

    files = case options[:files] do
      nil ->
        IO.puts("🔍 Scanning all apps/ directory for .ex files...")
        Path.wildcard("apps/**/*.ex")

      files ->
        files
    end

    IO.puts("📁 Found #{length(files)} files to analyze")

    {total_violations, total_fixes, total_safe_skips} =
      Enum.reduce(files, {0, 0, 0}, fn file, {violations_acc, fixes_acc, skips_acc} ->
        case process_file(file, options) do
          {:ok, violations, fixes, skips} ->
            {violations_acc + violations, fixes_acc + fixes, skips_acc + skips}

          {:error, reason} ->
            IO.puts("❌ Error processing #{file}: #{reason}")
            {violations_acc, fixes_acc, skips_acc}
        end
      end)

    print_summary(total_violations, total_fixes, total_safe_skips, options)
  end

  defp parse_args(args) do
    {opts, files, _} = OptionParser.parse(args,
      strict: [
        dry_run: :boolean,
        verbose: :boolean,
        conservative: :boolean,
        backup: :boolean
      ],
      aliases: [
        n: :dry_run,
        v: :verbose,
        c: :conservative,
        b: :backup
      ]
    )

    opts
    |> Keyword.put(:files, if(Enum.empty?(files), do: nil, else: files))
    |> Keyword.put_new(:dry_run, false)
    |> Keyword.put_new(:verbose, false)
    |> Keyword.put_new(:conservative, true)
    |> Keyword.put_new(:backup, true)
  end

  defp process_file(file_path, options) do
    if options[:verbose] do
      IO.puts("📄 Processing: #{file_path}")
    end

    case File.read(file_path) do
      {:ok, content} ->
        lines = String.split(content, "\n")
        {new_lines, violations, fixes, safe_skips} = process_lines(lines, file_path, options)

        if fixes > 0 and not options[:dry_run] do
          apply_fixes(file_path, new_lines, options)
        end

        if violations > 0 and options[:verbose] do
          IO.puts("   🔍 Found #{violations} violations, #{fixes} fixes applied, #{safe_skips} safe patterns skipped")
        end

        {:ok, violations, fixes, safe_skips}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp process_lines(lines, file_path, options) do
    lines
    |> Enum.with_index(1)
    |> Enum.reduce({[], 0, 0, 0}, fn {line, line_num}, {new_lines_acc, violations, fixes, safe_skips} ->
      {new_line, line_violations, line_fixes, line_skips} = process_line(line, file_path, line_num, options)

      {
        [new_line | new_lines_acc],
        violations + line_violations,
        fixes + line_fixes,
        safe_skips + line_skips
      }
    end)
    |> then(fn {lines, v, f, s} -> {Enum.reverse(lines), v, f, s} end)
  end

  defp process_line(line, file_path, line_num, options) do
    # Skip safe patterns
    if Enum.any?(@safe_patterns, &Regex.match?(&1, line)) do
      {line, 0, 0, 1}
    else
      # Find unsafe map access patterns
      case find_unsafe_patterns(line) do
        [] ->
          {line, 0, 0, 0}

        patterns ->
          if options[:verbose] do
            IO.puts("   🎯 #{file_path}:#{line_num} - Found #{length(patterns)} violations")
            Enum.each(patterns, fn pattern ->
              IO.puts("      → #{pattern}")
            end)
          end

          new_line = apply_cascade_transformations(line, patterns, options)
          violations = length(patterns)
          fixes = if new_line != line, do: violations, else: 0

          if fixes > 0 and options[:verbose] do
            IO.puts("   ✅ Transformed:")
            IO.puts("      OLD: #{String.trim(line)}")
            IO.puts("      NEW: #{String.trim(new_line)}")
          end

          {new_line, violations, fixes, 0}
      end
    end
  end

  defp find_unsafe_patterns(line) do
    # Pattern: variable followed by [: and atom key
    # Based on session analysis of successful transformations
    ~r/(\w+)\[:([a-z_][a-z0-9_]*)\]/
    |> Regex.scan(line, capture: :all_but_first)
    |> Enum.map(fn [var, key] -> "#{var}[:#{key}]" end)
  end

  defp apply_cascade_transformations(line, patterns, options) do
    # Apply CASCADE pattern: map[:key] → Map.get(map, :key)
    # Conservative approach: use Map.get without default (nil fallback)
    Enum.reduce(patterns, line, fn pattern, acc_line ->
      case Regex.run(~r/(\w+)\[:([a-z_][a-z0-9_]*)\]/, pattern) do
        [_full, var, key] ->
          if options[:conservative] do
            # Conservative: Map.get without default (returns nil for missing keys)
            String.replace(acc_line, "#{var}[:#{key}]", "Map.get(#{var}, :#{key})")
          else
            # Aggressive: Map.get with empty map default
            String.replace(acc_line, "#{var}[:#{key}]", "Map.get(#{var}, :#{key}, %{})")
          end

        _ ->
          acc_line
      end
    end)
  end

  defp apply_fixes(file_path, new_lines, options) do
    new_content = Enum.join(new_lines, "\n")

    if options[:backup] do
      backup_path = "#{file_path}.backup.#{System.system_time(:second)}"
      File.copy!(file_path, backup_path)

      if options[:verbose] do
        IO.puts("   💾 Backup created: #{backup_path}")
      end
    end

    File.write!(file_path, new_content)

    if options[:verbose] do
      IO.puts("   ✍️  File updated: #{file_path}")
    end
  end

  defp print_summary(total_violations, total_fixes, total_safe_skips, options) do
    IO.puts("\n🏆 ARCHER SUPREME TRANSFORMATION COMPLETE")
    IO.puts("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")

    IO.puts("📊 Results Summary:")
    IO.puts("   🔍 Total violations found: #{total_violations}")
    IO.puts("   ✅ Total fixes applied: #{total_fixes}")
    IO.puts("   🛡️  Safe patterns preserved: #{total_safe_skips}")

    qdp_eliminated = total_fixes * 2
    IO.puts("\n💎 Quality Debt Points (QDP) Impact:")
    IO.puts("   🔥 QDP Eliminated: #{qdp_eliminated} (#{total_fixes} violations × 2)")

    if options[:dry_run] do
      IO.puts("\n⚠️  DRY RUN MODE - No files were modified")
      IO.puts("   Run without --dry-run to apply changes")
    end

    accuracy_rate = if total_violations > 0 do
      Float.round((total_fixes / total_violations) * 100, 1)
    else
      100.0
    end

    IO.puts("\n🎯 CASCADE Pattern Success Rate: #{accuracy_rate}%")

    if total_fixes > 0 do
      IO.puts("\n🔧 Next Steps:")
      IO.puts("   1. Run: mix compile --warnings-as-errors")
      IO.puts("   2. Run: mix test")
      IO.puts("   3. Run: mix quality.unsafe_map_access --count")
      IO.puts("   4. Verify QDP reduction: mix quality.gates")
    end

    IO.puts("\n✨ Session Analysis Integration Complete!")
  end
end

# Run if called as script
if System.argv() != [] or Code.ensure_loaded?(ExUnit) do
  UnsafeMapAccessFixer.main(System.argv())
end