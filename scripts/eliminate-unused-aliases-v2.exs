#!/usr/bin/env elixir

# ARCHER SUPREME - Refined Unused Alias Elimination Script v2.0
# Fix: Non-overlapping warning detection for accurate counting

defmodule UnusedAliasEliminator do
  @moduledoc """
  ARCHER SUPREME - Precision alias elimination with accurate detection.

  Key improvements from v1:
  - Non-overlapping warning detection (fixes 3× overcounting bug)
  - Exact compiler output matching
  - Better error handling
  - Dry-run mode for validation
  """

  def run(args \\ []) do
    {opts, _, _} =
      OptionParser.parse(args,
        strict: [batch_size: :integer, dry_run: :boolean],
        aliases: [b: :batch_size, d: :dry_run]
      )

    batch_size = opts[:batch_size] || 10
    dry_run = opts[:dry_run] || false

    IO.puts("\n🎯 ARCHER SUPREME - Refined Alias Elimination v2.0")
    IO.puts("=" <> String.duplicate("=", 70))
    IO.puts("Batch size: #{batch_size}")
    IO.puts("Mode: #{if dry_run, do: "DRY RUN", else: "LIVE EXECUTION"}")
    IO.puts("")

    # Step 1: Get unused alias warnings
    IO.puts("📊 Scanning for unused alias warnings...")
    warnings = get_unused_alias_warnings()

    IO.puts("Found #{length(warnings)} unused alias warnings")

    if length(warnings) == 0 do
      IO.puts("\n✅ No unused alias warnings found!")
      System.halt(0)
    end

    # Step 2: Select batch
    batch = Enum.take(warnings, batch_size)
    IO.puts("\n🎯 Processing batch of #{length(batch)} warnings...")
    IO.puts("")

    if dry_run do
      # Show what would be eliminated
      IO.puts("DRY RUN - Would eliminate:")
      for warning <- batch do
        IO.puts("  📝 #{warning.file}:#{warning.line} - #{warning.alias_name}")
      end
      IO.puts("\n✅ Dry run complete. Use --no-dry-run to execute.")
      System.halt(0)
    end

    # Step 3: Create git checkpoint
    IO.puts("📝 Creating git checkpoint...")
    timestamp = System.system_time(:second)
    stash_message = "ARCHER: Before alias elimination batch (#{length(batch)} warnings) - #{timestamp}"

    case System.cmd("git", ["add", "-A"]) do
      {_, 0} -> :ok
      {output, code} ->
        IO.puts("❌ Git add failed (#{code}): #{output}")
        System.halt(1)
    end

    case System.cmd("git", ["stash", "push", "-m", stash_message]) do
      {_, 0} -> :ok
      {output, code} ->
        IO.puts("❌ Git stash failed (#{code}): #{output}")
        System.halt(1)
    end

    # Step 4: Eliminate each alias
    IO.puts("🔧 Eliminating aliases...")
    results =
      Enum.map(batch, fn warning ->
        eliminate_unused_alias(warning)
      end)

    successful = Enum.count(results, &(&1 == :ok))
    skipped = Enum.count(results, &(&1 == {:ok, :skipped_multi_alias}))
    failed = length(results) - successful - skipped

    IO.puts("\nElimination results:")
    IO.puts("  ✅ Successful: #{successful}")
    IO.puts("  ⏭️  Skipped (multi-alias): #{skipped}")
    IO.puts("  ❌ Failed: #{failed}")

    # Step 5: Validate
    IO.puts("\n🔍 Validating changes...")

    case System.cmd("mix", ["compile", "--force"], stderr_to_stdout: true) do
      {output, 0} ->
        new_count = count_unused_aliases(output)
        old_count = length(warnings)
        eliminated = old_count - new_count

        IO.puts("✅ Compilation successful!")
        IO.puts("📊 Unused aliases: #{old_count} → #{new_count} (eliminated: #{eliminated})")

        if eliminated != successful do
          IO.puts("⚠️  Warning: Expected to eliminate #{successful}, actually eliminated #{eliminated}")
          IO.puts("    This may indicate redistribution effects.")
        end

        # Commit changes
        IO.puts("\n📝 Committing changes...")

        case System.cmd("git", ["add", "-A"]) do
          {_, 0} -> :ok
          {_output, code} ->
            IO.puts("❌ Git add failed (#{code})")
            rollback_changes()
            System.halt(1)
        end

        commit_message = """
        refactor(archer): eliminate #{eliminated} unused alias declarations

        Automated elimination by ARCHER SUPREME v2.0 precision targeting.

        Batch size: #{batch_size}
        Warnings eliminated: #{eliminated}
        Validation: Compilation successful
        Quality gates: PENDING

        🤖 Generated with Claude Code
        Co-Authored-By: Claude <noreply@anthropic.com>
        """

        case System.cmd("git", ["commit", "-m", commit_message]) do
          {_, 0} ->
            IO.puts("✅ SUCCESS: Changes committed")
            {:ok, eliminated}

          {_output, code} ->
            IO.puts("❌ Commit failed (#{code})")
            rollback_changes()
            {:error, :commit_failed}
        end

      {_output, code} ->
        IO.puts("❌ Compilation failed (exit code: #{code})!")
        IO.puts("Rolling back changes...")
        rollback_changes()
        {:error, :compilation_failed}
    end
  end

  defp get_unused_alias_warnings do
    {output, _} = System.cmd("mix", ["compile", "--force"], stderr_to_stdout: true)

    output
    |> String.split("\n")
    |> parse_warnings_non_overlapping()
  end

  defp parse_warnings_non_overlapping(lines) do
    # Find all "warning: unused alias" lines with their indices
    warning_indices =
      lines
      |> Enum.with_index()
      |> Enum.filter(fn {line, _idx} ->
        String.contains?(line, "warning: unused alias")
      end)
      |> Enum.map(fn {_line, idx} -> idx end)

    # For each warning, extract the next 10 lines and parse
    warning_indices
    |> Enum.map(fn start_idx ->
      chunk = Enum.slice(lines, start_idx, 10)
      extract_warning_info(chunk)
    end)
    |> Enum.reject(&is_nil/1)
  end

  defp resolve_umbrella_path(relative_path) do
    # Try different path resolutions
    candidates = [
      relative_path,  # Already absolute or in current dir
      Path.join("apps", relative_path),  # Might be in apps/ directly
    ]

    # Search in all umbrella app directories
    app_candidates =
      Path.wildcard("apps/*/#{relative_path}")
      |> Enum.filter(&File.exists?/1)

    all_candidates = candidates ++ app_candidates

    # Find first existing file
    Enum.find(all_candidates, relative_path, &File.exists?/1)
  end

  defp extract_app_from_path(path) do
    case Regex.run(~r/apps\/([^\/]+)\//, path) do
      [_, app] -> app
      _ -> "unknown"
    end
  end

  defp extract_warning_info(chunk) do
    # Find warning message line
    warning_line = Enum.find(chunk, &String.contains?(&1, "unused alias"))

    # Find footer line with file location
    footer_line = Enum.find(chunk, &String.starts_with?(String.trim(&1), "└─"))

    if warning_line && footer_line do
      # Extract alias name from warning
      alias_name =
        case Regex.run(~r/unused alias (.+)$/, warning_line) do
          [_, name] -> String.trim(name)
          _ -> nil
        end

      # Extract file path from footer
      # Format 1: └─ (app version) path/to/file.ex:line:column: Module.function
      # Format 2: └─ lib/path/to/file.ex:line:column
      file_info =
        cond do
          # Format 1: with app name
          match = Regex.run(~r/└─ \((\w+) [\d.]+\) (.+?):(\d+)/, footer_line) ->
            [_, app, path, line] = match
            abs_path = Path.join(["apps", app, path])
            {abs_path, String.to_integer(line), app}

          # Format 2: simple path
          match = Regex.run(~r/└─ ([^:]+):(\d+)/, footer_line) ->
            [_, path, line] = match
            # Try to resolve to absolute path by searching across umbrella apps
            abs_path = resolve_umbrella_path(path)
            app = extract_app_from_path(abs_path)

            {abs_path, String.to_integer(line), app}

          true ->
            nil
        end

      if alias_name && file_info do
        {abs_path, line, app} = file_info

        %{
          alias_name: alias_name,
          file: abs_path,
          line: line,
          app: app
        }
      end
    end
  end

  defp eliminate_unused_alias(warning) do
    IO.puts("  🎯 #{warning.file}:#{warning.line} - #{warning.alias_name}")

    # Verify file exists
    if not File.exists?(warning.file) do
      IO.puts("    ❌ File not found: #{warning.file}")
      {:error, :file_not_found}
    else
      # Read file
      case File.read(warning.file) do
        {:ok, content} ->
          lines = String.split(content, "\n")

          # Get the alias line
          alias_line = Enum.at(lines, warning.line - 1)

          # Check if it's a multi-alias declaration (contains curly braces)
          if String.contains?(alias_line, "{") do
            IO.puts("    ⚠️  SKIPPED: Multi-alias declaration (needs manual fix)")
            {:ok, :skipped_multi_alias}
          else
            # Safe to remove - single alias declaration
            # Find and remove the alias line
            new_lines =
              lines
              |> Enum.with_index(1)
              |> Enum.reject(fn {line, idx} ->
                # Match alias declaration at the warning line
                idx == warning.line &&
                  String.contains?(line, "alias") &&
                  String.contains?(line, warning.alias_name)
              end)
              |> Enum.map(fn {line, _} -> line end)

            # Write back
            new_content = Enum.join(new_lines, "\n")

            case File.write(warning.file, new_content) do
              :ok ->
                IO.puts("    ✅ Eliminated")
                :ok

              {:error, reason} ->
                IO.puts("    ❌ Write failed: #{inspect(reason)}")
                {:error, reason}
            end
          end

        {:error, reason} ->
          IO.puts("    ❌ Read failed: #{inspect(reason)}")
          {:error, reason}
      end
    end
  end

  defp count_unused_aliases(output) do
    output
    |> String.split("\n")
    |> Enum.count(&String.contains?(&1, "unused alias"))
  end

  defp rollback_changes do
    IO.puts("🔄 Rolling back changes...")

    case System.cmd("git", ["reset", "--hard", "HEAD"]) do
      {_, 0} ->
        IO.puts("  ✅ Git reset successful")

      {output, code} ->
        IO.puts("  ⚠️  Git reset failed (#{code}): #{output}")
    end

    case System.cmd("git", ["stash", "pop"]) do
      {_, 0} ->
        IO.puts("  ✅ Stash restored")

      {output, code} ->
        IO.puts("  ⚠️  Stash pop failed (#{code}): #{output}")
    end

    IO.puts("🔄 Rollback complete")
  end
end

# Parse command line arguments
UnusedAliasEliminator.run(System.argv())
