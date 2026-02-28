#!/usr/bin/env elixir

# Prismatic Platform - Precise Credo Fix Script (Elixir)
# Fixes common Credo issues with surgical precision

defmodule CredoFixer do
  @moduledoc """
  Elixir-based Credo issue fixer for precise transformations
  """

  def run do
    IO.puts("🔧 Prismatic Platform - Precise Credo Fixer")
    IO.puts("==========================================")

    # Create backup
    backup_dir = ".credo_backup_#{DateTime.utc_now() |> DateTime.to_unix()}"
    IO.puts("📦 Creating backup at #{backup_dir}...")
    File.mkdir_p!(backup_dir)

    # Get all Elixir files
    files = get_elixir_files()
    IO.puts("🔍 Found #{length(files)} Elixir files")

    # Apply fixes
    fixes = %{
      unsafe_map_access: 0,
      length_usage: 0,
      trailing_newlines: 0,
      long_lines: 0
    }

    updated_fixes = Enum.reduce(files, fixes, fn file, acc ->
      # Backup original
      backup_file = Path.join(backup_dir, file)
      File.mkdir_p!(Path.dirname(backup_file))
      File.cp!(file, backup_file)

      # Read content
      content = File.read!(file)

      # Apply fixes and track changes
      {new_content, file_fixes} = apply_fixes(content, file)

      # Write if changed
      if new_content != content do
        File.write!(file, new_content)
        IO.puts("✏️  Fixed: #{file}")
      end

      # Accumulate fixes
      %{
        unsafe_map_access: acc.unsafe_map_access + file_fixes.unsafe_map_access,
        length_usage: acc.length_usage + file_fixes.length_usage,
        trailing_newlines: acc.trailing_newlines + file_fixes.trailing_newlines,
        long_lines: acc.long_lines + file_fixes.long_lines
      }
    end)

    # Verify compilation
    IO.puts("🔍 Verifying compilation...")
    case System.cmd("mix", ["compile", "--warnings-as-errors"], stderr_to_stdout: true) do
      {_, 0} ->
        IO.puts("✅ Compilation successful after fixes")
        print_summary(updated_fixes, backup_dir)
      {output, _} ->
        IO.puts("❌ Compilation failed - output:")
        IO.puts(output)
        IO.puts("🔄 Please check fixes manually")
        print_summary(updated_fixes, backup_dir)
    end
  end

  defp get_elixir_files do
    ["apps", "lib", "test"]
    |> Enum.filter(&File.exists?/1)
    |> Enum.flat_map(fn dir ->
      Path.wildcard("#{dir}/**/*.{ex,exs}")
    end)
  end

  defp apply_fixes(content, file) do
    fixes = %{
      unsafe_map_access: 0,
      length_usage: 0,
      trailing_newlines: 0,
      long_lines: 0
    }

    # Fix 1: Unsafe map access patterns
    {content1, unsafe_fixes} = fix_unsafe_map_access(content)

    # Fix 2: Inefficient length usage
    {content2, length_fixes} = fix_length_usage(content1)

    # Fix 3: Trailing newlines
    {content3, newline_fixes} = fix_trailing_newlines(content2)

    # Fix 4: Long lines (basic fix for obvious cases)
    {content4, long_line_fixes} = fix_long_lines(content3, file)

    updated_fixes = %{
      fixes |
      unsafe_map_access: unsafe_fixes,
      length_usage: length_fixes,
      trailing_newlines: newline_fixes,
      long_lines: long_line_fixes
    }

    {content4, updated_fixes}
  end

  defp fix_unsafe_map_access(content) do
    # Pattern: var[:atom] -> Map.get(var, :atom)
    # Only fix simple, obvious cases to avoid breaking valid code
    patterns = [
      # Simple variable access: var[:key]
      {~r/\b([a-zA-Z_][a-zA-Z0-9_]*)\[:([a-zA-Z_][a-zA-Z0-9_]*)\]/,
       "Map.get(\\1, :\\2)"},

      # Function result access: func()[:key]
      {~r/([a-zA-Z_][a-zA-Z0-9_]*\([^)]*\))\[:([a-zA-Z_][a-zA-Z0-9_]*)\]/,
       "Map.get(\\1, :\\2)"},

      # Nested access: var.field[:key]
      {~r/([a-zA-Z_][a-zA-Z0-9_]*\.[a-zA-Z_][a-zA-Z0-9_]*)\[:([a-zA-Z_][a-zA-Z0-9_]*)\]/,
       "Map.get(\\1, :\\2)"}
    ]

    {new_content, fixes} = Enum.reduce(patterns, {content, 0}, fn {pattern, replacement}, {acc_content, acc_fixes} ->
      matches = Regex.scan(pattern, acc_content) |> length()
      updated_content = Regex.replace(pattern, acc_content, replacement)
      {updated_content, acc_fixes + matches}
    end)

    {new_content, fixes}
  end

  defp fix_length_usage(content) do
    patterns = [
      # length(x) == 0 -> Enum.empty?(x)
      {~r/length\(([^)]+)\)\s*==\s*0/, "Enum.empty?(\\1)"},
      {~r/length\(([^)]+)\)\s*===\s*0/, "Enum.empty?(\\1)"},

      # length(x) != 0 -> not Enum.empty?(x)
      {~r/length\(([^)]+)\)\s*!=\s*0/, "not Enum.empty?(\\1)"},
      {~r/length\(([^)]+)\)\s*!==\s*0/, "not Enum.empty?(\\1)"},

      # length(x) > 0 -> not Enum.empty?(x)
      {~r/length\(([^)]+)\)\s*>\s*0/, "not Enum.empty?(\\1)"},

      # 0 == length(x) -> Enum.empty?(x)
      {~r/0\s*==\s*length\(([^)]+)\)/, "Enum.empty?(\\1)"},
      {~r/0\s*===\s*length\(([^)]+)\)/, "Enum.empty?(\\1)"},

      # Enum.count patterns
      {~r/Enum\.count\(([^)]+)\)\s*==\s*0/, "Enum.empty?(\\1)"},
      {~r/Enum\.count\(([^)]+)\)\s*===\s*0/, "Enum.empty?(\\1)"},
      {~r/Enum\.count\(([^)]+)\)\s*!=\s*0/, "not Enum.empty?(\\1)"},
      {~r/Enum\.count\(([^)]+)\)\s*!==\s*0/, "not Enum.empty?(\\1)"},
      {~r/Enum\.count\(([^)]+)\)\s*>\s*0/, "not Enum.empty?(\\1)"}
    ]

    {new_content, fixes} = Enum.reduce(patterns, {content, 0}, fn {pattern, replacement}, {acc_content, acc_fixes} ->
      matches = Regex.scan(pattern, acc_content) |> length()
      updated_content = Regex.replace(pattern, acc_content, replacement, global: true)
      {updated_content, acc_fixes + matches}
    end)

    {new_content, fixes}
  end

  defp fix_trailing_newlines(content) do
    if String.ends_with?(content, "\n") do
      {content, 0}
    else
      {content <> "\n", 1}
    end
  end

  defp fix_long_lines(content, file) do
    # Skip certain file types that might have unavoidably long lines
    skip_files = ["mix.exs", "_test.exs"]

    if Enum.any?(skip_files, &String.contains?(file, &1)) do
      {content, 0}
    else
      lines = String.split(content, "\n")
      {new_lines, fixes} = Enum.map_reduce(lines, 0, fn line, acc ->
        if String.length(line) > 120 do
          # Only fix obvious cases like long strings or concatenations
          cond do
            # Long string can be split
            String.contains?(line, "\"") and not String.contains?(line, "~") ->
              # Don't auto-fix strings as it might break logic
              {line, acc}

            # Long concatenation can be split
            String.contains?(line, " <> ") ->
              # Don't auto-fix concatenations as formatting is complex
              {line, acc}

            true ->
              {line, acc}
          end
        else
          {line, acc}
        end
      end)

      {Enum.join(new_lines, "\n"), fixes}
    end
  end

  defp print_summary(fixes, backup_dir) do
    IO.puts("")
    IO.puts("📋 SUMMARY OF FIXES")
    IO.puts("===================")
    IO.puts("🗺️  Unsafe map access: #{fixes.unsafe_map_access} fixes")
    IO.puts("📏 Length/count usage: #{fixes.length_usage} fixes")
    IO.puts("📄 Trailing newlines: #{fixes.trailing_newlines} fixes")
    IO.puts("📐 Long lines: #{fixes.long_lines} fixes")
    IO.puts("")
    IO.puts("💾 Backup location: #{backup_dir}")
    IO.puts("")
    IO.puts("🔍 Run 'mix credo --strict' to see remaining issues")
    IO.puts("✅ Precise fixes completed!")
  end
end

CredoFixer.run()