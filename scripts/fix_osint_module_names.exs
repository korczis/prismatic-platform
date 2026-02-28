#!/usr/bin/env elixir

# OSINT Module Name Professionalization Script
#
# Purpose: Fix invalid Elixir module names in 27,332 OSINT source files
#
# Issues Fixed:
# 1. Czech/Slovak diacritics → ASCII transliteration
# 2. Forward slashes (/) → Removed or converted
# 3. Hyphens (-) → CamelCase
# 4. Spaces → CamelCase
#
# Usage:
#   mix run scripts/fix_osint_module_names.exs
#   mix run scripts/fix_osint_module_names.exs --dry-run
#   mix run scripts/fix_osint_module_names.exs --limit 10

defmodule OSINTModuleNameFixer do
  @moduledoc """
  Fixes invalid Elixir module names in OSINT source markdown files.

  Transformations:
  - Diacritics → ASCII (č→c, ř→r, etc.)
  - Slashes → Removed (Twitter/X → TwitterX)
  - Hyphens → CamelCase (Hlídač-Státu → HlidacStatu)
  - Spaces → CamelCase (Company Name → CompanyName)
  """

  # Diacritics transliteration map (Czech/Slovak → ASCII)
  @diacritics_map %{
    # Czech
    "á" => "a", "Á" => "A",
    "č" => "c", "Č" => "C",
    "ď" => "d", "Ď" => "D",
    "é" => "e", "É" => "E",
    "ě" => "e", "Ě" => "E",
    "í" => "i", "Í" => "I",
    "ň" => "n", "Ň" => "N",
    "ó" => "o", "Ó" => "O",
    "ř" => "r", "Ř" => "R",
    "š" => "s", "Š" => "S",
    "ť" => "t", "Ť" => "T",
    "ú" => "u", "Ú" => "U",
    "ů" => "u", "Ů" => "U",
    "ý" => "y", "Ý" => "Y",
    "ž" => "z", "Ž" => "Z",
    # Slovak
    "ľ" => "l", "Ľ" => "L",
    "ĺ" => "l", "Ĺ" => "L",
    "ŕ" => "r", "Ŕ" => "R",
    "ô" => "o", "Ô" => "O",
    # Other common European diacritics
    "ä" => "a", "Ä" => "A",
    "ö" => "o", "Ö" => "O",
    "ü" => "u", "Ü" => "U",
    "ß" => "ss",
    "ñ" => "n", "Ñ" => "N"
  }

  @osint_sources_dir ".claude/knowledge/06-osint/27k-sources"
  @backup_dir ".claude/knowledge/06-osint/27k-sources.backup.2025-10-01"

  def main(args \\ []) do
    opts = parse_args(args)

    IO.puts("\n╔════════════════════════════════════════════════════════════╗")
    IO.puts("║   OSINT Module Name Professionalization                    ║")
    IO.puts("╚════════════════════════════════════════════════════════════╝\n")

    if opts[:dry_run] do
      IO.puts("🔍 DRY RUN MODE - No files will be modified\n")
    end

    # Create backup unless dry run
    unless opts[:dry_run] do
      create_backup()
    end

    # Find all markdown files
    files = find_all_files()

    total_files = length(files)
    limit = opts[:limit] || total_files

    IO.puts("📁 Found: #{total_files} markdown files")
    IO.puts("🎯 Processing: #{min(limit, total_files)} files\n")

    # Process files
    files
    |> Enum.take(limit)
    |> Enum.with_index(1)
    |> Enum.reduce(%{processed: 0, fixed: 0, errors: 0, skipped: 0}, fn {file, index}, stats ->
      result = process_file(file, index, limit, opts[:dry_run])
      update_stats(stats, result)
    end)
    |> print_summary(opts[:dry_run])
  end

  defp parse_args(args) do
    {opts, _remaining, _invalid} =
      OptionParser.parse(args,
        switches: [dry_run: :boolean, limit: :integer],
        aliases: [d: :dry_run, l: :limit]
      )

    Enum.into(opts, %{})
  end

  defp create_backup do
    unless File.exists?(@backup_dir) do
      IO.puts("💾 Creating backup at: #{@backup_dir}")

      case File.cp_r(@osint_sources_dir, @backup_dir) do
        {:ok, _} ->
          IO.puts("✅ Backup created successfully\n")

        {:error, reason} ->
          IO.puts("❌ Backup failed: #{inspect(reason)}")
          IO.puts("Exiting for safety...")
          System.halt(1)
      end
    else
      IO.puts("✅ Backup already exists: #{@backup_dir}\n")
    end
  end

  defp find_all_files do
    Path.wildcard("#{@osint_sources_dir}/**/*.md")
    |> Enum.sort()
  end

  defp process_file(file_path, index, total, dry_run) do
    case File.read(file_path) do
      {:ok, content} ->
        {new_content, changes} = fix_module_names_in_content(content)

        if changes > 0 do
          print_progress(index, total, file_path, changes, dry_run)

          unless dry_run do
            File.write!(file_path, new_content)
          end

          {:fixed, changes}
        else
          {:skipped, 0}
        end

      {:error, reason} ->
        IO.puts("❌ Error reading #{file_path}: #{inspect(reason)}")
        {:error, 0}
    end
  end

  defp fix_module_names_in_content(content) do
    # Find all defmodule declarations
    regex = ~r/defmodule\s+([\w.\/\-\sčšřžýáíéúůěťňďóľĺŕôäöüßñ]+)\s+do/u

    changes = Regex.scan(regex, content) |> length()

    new_content =
      Regex.replace(regex, content, fn full_match, module_name ->
        fixed_name = fix_module_name(module_name)

        if fixed_name == module_name do
          full_match
        else
          "defmodule #{fixed_name} do"
        end
      end)

    {new_content, changes}
  end

  defp fix_module_name(module_name) do
    module_name
    |> String.trim()
    |> transliterate_diacritics()
    |> remove_special_chars()
    |> ensure_proper_casing()
  end

  defp transliterate_diacritics(text) do
    @diacritics_map
    |> Enum.reduce(text, fn {from, to}, acc ->
      String.replace(acc, from, to)
    end)
  end

  defp remove_special_chars(text) do
    text
    # Handle Twitter/X -> TwitterX
    |> String.replace(~r{/X\b}, "X")
    # Remove other slashes
    |> String.replace("/", "")
    # Remove diacritics should already be done by this point
    # Convert multiple dashes to single dash first
    |> String.replace(~r/-+/, "-")
    # Then convert single dash to space for CamelCase
    |> String.replace("-", " ")
    # Convert underscores followed by uppercase to just uppercase (e.g., SK_Twitter -> SK Twitter)
    |> String.replace(~r/_([A-Z])/, " \\1")
    # Convert other underscores to spaces
    |> String.replace("_", " ")
    # Clean up multiple spaces
    |> String.replace(~r/\s+/, " ")
    # Keep dots (module separators) and alphanumerics, remove all else
    |> String.replace(~r/[^\w.\s]/u, "")
    # Trim each component around dots
    |> String.split(".")
    |> Enum.map(&String.trim/1)
    |> Enum.join(".")
  end

  defp ensure_proper_casing(text) do
    # Split by dots (module separators)
    text
    |> String.split(".")
    |> Enum.map(&capitalize_component/1)
    |> Enum.join(".")
  end

  # Acronyms that should remain uppercase
  @acronyms ~w(OSINT API URL HTTP HTTPS CZ SK DE FR GB AT PL ES IT NL SE DK FI NO BE CH EU US UK)

  defp capitalize_component(component) do
    # Convert to CamelCase: "some component" → "SomeComponent"
    # But preserve known acronyms
    component
    |> String.split()
    |> Enum.map(&capitalize_word/1)
    |> Enum.join("")
  end

  defp capitalize_word(word) do
    upper = String.upcase(word)

    if upper in @acronyms do
      upper
    else
      # Ensure first letter is capitalized without lowercasing the rest
      # This preserves existing CamelCase like "HlidacStatu"
      case String.split_at(word, 1) do
        {first, rest} -> String.upcase(first) <> rest
      end
    end
  end

  defp print_progress(index, total, file_path, changes, dry_run) do
    mode = if dry_run, do: "🔍", else: "✅"
    percentage = Float.round(index / total * 100, 1)

    short_path =
      file_path
      |> String.replace(@osint_sources_dir <> "/", "")
      |> String.slice(0..60)

    IO.puts("#{mode} [#{percentage}%] #{index}/#{total} - #{short_path} (#{changes} changes)")
  end

  defp update_stats(stats, result) do
    case result do
      {:fixed, _} ->
        %{stats | processed: stats.processed + 1, fixed: stats.fixed + 1}

      {:skipped, _} ->
        %{stats | processed: stats.processed + 1, skipped: stats.skipped + 1}

      {:error, _} ->
        %{stats | processed: stats.processed + 1, errors: stats.errors + 1}
    end
  end

  defp print_summary(stats, dry_run) do
    IO.puts("\n" <> String.duplicate("=", 60))
    IO.puts("Summary")
    IO.puts(String.duplicate("=", 60))
    IO.puts("📊 Total Processed: #{stats.processed}")
    IO.puts("✅ Files Fixed: #{stats.fixed}")
    IO.puts("⏭️  Files Skipped: #{stats.skipped}")
    IO.puts("❌ Errors: #{stats.errors}")
    IO.puts(String.duplicate("=", 60))

    if dry_run do
      IO.puts("\n🔍 DRY RUN complete - No files were modified")
      IO.puts("Run without --dry-run to apply changes")
    else
      if stats.fixed > 0 do
        IO.puts("\n✅ SUCCESS: #{stats.fixed} files updated")
        IO.puts("💾 Backup available at: #{@backup_dir}")
        IO.puts("\nNext steps:")
        IO.puts("  1. Verify changes: git diff")
        IO.puts("  2. Test compilation: cd apps/prismatic && mix compile")
        IO.puts("  3. Test loading: mix run -e 'Prismatic.OSINT.SourcesInitializer.reload()'")
      else
        IO.puts("\n✅ No files required changes")
      end
    end

    stats
  end
end

# Run the script
OSINTModuleNameFixer.main(System.argv())
