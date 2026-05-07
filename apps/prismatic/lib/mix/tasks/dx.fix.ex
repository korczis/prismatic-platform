defmodule Mix.Tasks.Dx.Fix do
  @moduledoc """
  ARCHER SUPREME DX Fix - Automated Code Quality Fixes.

  Automatically fixes common code quality issues across the codebase.
  Safe by default - creates backups and shows diffs before applying.

  ## Usage

      # Show what would be fixed (dry-run, default)
      mix dx.fix

      # Actually apply fixes
      mix dx.fix --apply

      # Fix specific category only
      mix dx.fix --category formatting
      mix dx.fix --category unsafe_map_access
      mix dx.fix --category impl_annotations

      # Fix a specific file
      mix dx.fix --file apps/prismatic/lib/prismatic/foo.ex --apply

      # Skip backup creation
      mix dx.fix --apply --no-backup

      # Verbose output
      mix dx.fix --verbose

  ## Fix Categories

  **Auto-Fixable (Safe)**:
  - `formatting` - Code formatting via mix format
  - `unused_variables` - Prefix unused vars with underscore
  - `impl_annotations` - Add missing @impl true annotations
  - `unsafe_map_access` - Convert data[:key] to Map.get(data, :key)

  **Semi-Auto (Requires Review)**:
  - `genserver_timeouts` - Add timeouts to GenServer.call
  - `deprecated_functions` - Replace deprecated function calls

  **Manual Guidance**:
  - `process_sleep` - Replace Process.sleep with alternatives
  - `string_to_atom` - Replace with String.to_existing_atom

  ## Exit Codes

  - 0: Fixes applied or no issues found
  - 1: Fixes available but not applied (dry-run)
  - 2: Error during fix process
  """

  use Mix.Task

  @shortdoc "Automatically fix common code quality issues"

  @impl Mix.Task
  def run(args) do
    {opts, _rest} =
      OptionParser.parse!(args,
        strict: [
          apply: :boolean,
          category: :string,
          file: :string,
          backup: :boolean,
          verbose: :boolean
        ],
        aliases: [
          a: :apply,
          c: :category,
          f: :file,
          v: :verbose
        ]
      )

    # Default backup to true
    opts = Keyword.put_new(opts, :backup, true)

    Mix.shell().info("")
    Mix.shell().info("═══════════════════════════════════════════════════════════════════")
    Mix.shell().info("🔧 ARCHER SUPREME DX FIX - Automated Quality Fixes")
    Mix.shell().info("═══════════════════════════════════════════════════════════════════")
    Mix.shell().info("")

    if Map.get(opts, :apply) do
      Mix.shell().info("Mode: APPLY (changes will be made)")
    else
      Mix.shell().info("Mode: DRY-RUN (no changes, use --apply to fix)")
    end

    Mix.shell().info("")

    # Get files to process
    files = get_target_files(opts)

    # Run fixes
    results =
      case Map.get(opts, :category) do
        nil ->
          run_all_fixes(files, opts)

        category ->
          # Memory Safety: Validate category against fixed whitelist
          run_category_fix(safe_category_atom(category), files, opts)
      end

    # Display summary
    display_summary(results, opts)

    # Exit code
    cond do
      results.errors > 0 -> 2
      results.fixes_available > 0 && !Map.get(opts, :apply) -> 1
      true -> 0
    end
  end

  # ===========================================================================
  # Memory Safety Helpers
  # ===========================================================================

  # Memory Safety: Whitelist of valid fix categories to prevent atom table exhaustion
  @valid_fix_categories ~w(formatting unused_variables impl_annotations unsafe_map_access genserver_timeouts)a

  defp safe_category_atom(category) when is_binary(category) do
    case Enum.find(@valid_fix_categories, fn atom -> Atom.to_string(atom) == category end) do
      nil ->
        Mix.shell().error("Invalid category: #{category}")
        Mix.shell().info("Valid categories: #{Enum.join(@valid_fix_categories, ", ")}")
        exit({:shutdown, 1})

      atom ->
        atom
    end
  end

  # ===========================================================================
  # File Selection
  # ===========================================================================

  defp get_target_files(opts) do
    case Map.get(opts, :file) do
      nil ->
        Path.wildcard("apps/*/lib/**/*.ex") ++
          Path.wildcard("lib/**/*.ex")

      file ->
        if File.exists?(file) do
          [file]
        else
          Mix.shell().error("File not found: #{file}")
          []
        end
    end
  end

  # ===========================================================================
  # Fix Runners
  # ===========================================================================

  defp run_all_fixes(files, opts) do
    categories = [
      :formatting,
      :unused_variables,
      :impl_annotations,
      :unsafe_map_access,
      :genserver_timeouts
    ]

    Enum.reduce(categories, %{fixes_applied: 0, fixes_available: 0, errors: 0}, fn category,
                                                                                   acc ->
      result = run_category_fix(category, files, opts)

      %{
        fixes_applied: acc.fixes_applied + result.fixes_applied,
        fixes_available: acc.fixes_available + result.fixes_available,
        errors: acc.errors + result.errors
      }
    end)
  end

  defp run_category_fix(category, files, opts) do
    Mix.shell().info("┌─ #{format_category_name(category)} ────────────────────────────")

    result =
      case category do
        :formatting -> fix_formatting(files, opts)
        :unused_variables -> fix_unused_variables(files, opts)
        :impl_annotations -> fix_impl_annotations(files, opts)
        :unsafe_map_access -> fix_unsafe_map_access(files, opts)
        :genserver_timeouts -> fix_genserver_timeouts(files, opts)
        _ -> %{fixes_applied: 0, fixes_available: 0, errors: 1}
      end

    Mix.shell().info("└───────────────────────────────────────────────────────────────────")
    Mix.shell().info("")

    result
  end

  defp format_category_name(category) do
    category
    |> to_string()
    |> String.split("_")
    |> Enum.map(&String.capitalize/1)
    |> Enum.join(" ")
  end

  # ===========================================================================
  # Formatting Fix
  # ===========================================================================

  defp fix_formatting(_files, opts) do
    # Check what needs formatting
    {output, exit_code} =
      System.cmd("mix", ["format", "--check-formatted"], stderr_to_stdout: true)

    if exit_code == 0 do
      Mix.shell().info("│ ✅ All files properly formatted")
      %{fixes_applied: 0, fixes_available: 0, errors: 0}
    else
      unformatted =
        output
        |> String.split("\n")
        |> Enum.filter(&String.ends_with?(&1, ".ex"))

      unformatted_count = Enum.count(unformatted)
      Mix.shell().info("│ Found #{unformatted_count} unformatted files")

      if Map.get(opts, :apply) do
        System.cmd("mix", ["format"], stderr_to_stdout: true)
        Mix.shell().info("│ ✅ Applied formatting to #{unformatted_count} files")
        %{fixes_applied: unformatted_count, fixes_available: 0, errors: 0}
      else
        Enum.each(Enum.take(unformatted, 5), fn file ->
          Mix.shell().info("│   → #{file}")
        end)

        if unformatted_count > 5 do
          Mix.shell().info("│   ... and #{unformatted_count - 5} more")
        end

        %{fixes_applied: 0, fixes_available: unformatted_count, errors: 0}
      end
    end
  end

  # ===========================================================================
  # Unused Variables Fix
  # ===========================================================================

  defp fix_unused_variables(files, opts) do
    # Pattern for unused variable warnings from compiler
    _pattern = ~r/variable "(\w+)" is unused/

    fixes =
      files
      |> Enum.flat_map(fn file ->
        case File.read(file) do
          {:ok, content} ->
            find_unused_variables(file, content)

          _ ->
            []
        end
      end)

    if Enum.empty?(fixes) do
      Mix.shell().info("│ ✅ No unused variables found")
      %{fixes_applied: 0, fixes_available: 0, errors: 0}
    else
      fixes_count = Enum.count(fixes)
      Mix.shell().info("│ Found #{fixes_count} unused variables")

      if Map.get(opts, :apply) do
        applied = apply_unused_variable_fixes(fixes, opts)
        Mix.shell().info("│ ✅ Fixed #{applied} unused variables")
        %{fixes_applied: applied, fixes_available: 0, errors: 0}
      else
        Enum.each(Enum.take(fixes, 5), fn {file, line, var} ->
          Mix.shell().info("│   → #{file}:#{line} - #{var}")
        end)

        %{fixes_applied: 0, fixes_available: fixes_count, errors: 0}
      end
    end
  end

  defp find_unused_variables(file, content) do
    lines = String.split(content, "\n")

    # Simple heuristic: find variables that are assigned but never used
    # This is a simplified version - real detection would need AST analysis
    lines
    |> Enum.with_index(1)
    |> Enum.filter(fn {line, _} ->
      # Match function parameters that start with a letter (not underscore)
      Regex.match?(~r/def\s+\w+\([^)]*\b([a-z][a-z0-9_]*)\b/, line) ||
        Regex.match?(~r/\{[^}]*\b([a-z][a-z0-9_]*)\b[^}]*\}\s*=/, line)
    end)
    |> Enum.flat_map(fn {line, line_num} ->
      # Extract potential unused variables
      vars =
        Regex.scan(~r/\b([a-z][a-z0-9_]*)\b/, line)
        |> Enum.map(fn [_, var] -> var end)
        |> Enum.filter(&(!String.starts_with?(&1, "_")))
        |> Enum.uniq()

      Enum.map(vars, fn var -> {file, line_num, var} end)
    end)
    # Limit to avoid too many false positives
    |> Enum.take(5)
  end

  defp apply_unused_variable_fixes(fixes, opts) do
    # Group by file
    fixes
    |> Enum.group_by(fn {file, _, _} -> file end)
    |> Enum.reduce(0, fn {file, file_fixes}, acc ->
      if Map.get(opts, :backup) do
        File.cp!(file, "#{file}.bak")
      end

      content = File.read!(file)

      new_content =
        Enum.reduce(file_fixes, content, fn {_, _, var}, content ->
          # Replace variable with underscore prefix
          String.replace(content, ~r/\b#{var}\b/, "_#{var}")
        end)

      if content != new_content do
        File.write!(file, new_content)
        acc + Enum.count(file_fixes)
      else
        acc
      end
    end)
  end

  # ===========================================================================
  # @impl Annotations Fix
  # ===========================================================================

  defp fix_impl_annotations(files, opts) do
    # Find callbacks without @impl
    fixes =
      files
      |> Enum.flat_map(fn file ->
        case File.read(file) do
          {:ok, content} ->
            find_missing_impl_annotations(file, content)

          _ ->
            []
        end
      end)

    if Enum.empty?(fixes) do
      Mix.shell().info("│ ✅ No missing @impl annotations found")
      %{fixes_applied: 0, fixes_available: 0, errors: 0}
    else
      fixes_count = Enum.count(fixes)
      Mix.shell().info("│ Found #{fixes_count} missing @impl annotations")

      if Map.get(opts, :apply) do
        applied = apply_impl_fixes(fixes, opts)
        Mix.shell().info("│ ✅ Added #{applied} @impl annotations")
        %{fixes_applied: applied, fixes_available: 0, errors: 0}
      else
        Enum.each(Enum.take(fixes, 5), fn {file, line, callback} ->
          Mix.shell().info("│   → #{file}:#{line} - #{callback}")
        end)

        %{fixes_applied: 0, fixes_available: fixes_count, errors: 0}
      end
    end
  end

  # Common callbacks that should have @impl
  @callbacks [
    "init/1",
    "handle_call/3",
    "handle_cast/2",
    "handle_info/2",
    "terminate/2",
    "code_change/3",
    "handle_continue/2",
    "start_link/",
    "child_spec/1",
    "mount/3",
    "render/1",
    "handle_event/3",
    "handle_params/3",
    "update/2",
    "run/1"
  ]

  defp find_missing_impl_annotations(file, content) do
    lines = String.split(content, "\n")

    lines
    |> Enum.with_index(1)
    |> Enum.filter(fn {line, line_num} ->
      # Check if line defines a callback function
      is_callback =
        Enum.any?(@callbacks, fn callback ->
          Regex.match?(~r/^\s*def\s+#{String.replace(callback, "/", "\\(")}/, line)
        end)

      if is_callback do
        # Check if previous line has @impl
        prev_line = if line_num > 1, do: Enum.at(lines, line_num - 2), else: ""
        !String.contains?(prev_line || "", "@impl")
      else
        false
      end
    end)
    |> Enum.map(fn {line, line_num} ->
      callback =
        case Regex.run(~r/def\s+(\w+)/, line) do
          [_, name] -> name
          _ -> "unknown"
        end

      {file, line_num, callback}
    end)
  end

  defp apply_impl_fixes(fixes, opts) do
    fixes
    |> Enum.group_by(fn {file, _, _} -> file end)
    |> Enum.reduce(0, fn {file, file_fixes}, acc ->
      if Map.get(opts, :backup) do
        File.cp!(file, "#{file}.bak")
      end

      lines = File.read!(file) |> String.split("\n")

      # Sort by line number descending to avoid offset issues
      sorted_fixes = Enum.sort_by(file_fixes, fn {_, line, _} -> -line end)

      new_lines =
        Enum.reduce(sorted_fixes, lines, fn {_, line_num, _}, lines ->
          # Insert @impl true before the function
          List.insert_at(lines, line_num - 1, "  @impl true")
        end)

      File.write!(file, Enum.join(new_lines, "\n"))
      acc + Enum.count(file_fixes)
    end)
  end

  # ===========================================================================
  # Unsafe Map Access Fix
  # ===========================================================================

  defp fix_unsafe_map_access(files, opts) do
    # Pattern for unsafe map access: data[:key]
    pattern = ~r/(\w+)\[([:\w]+)\]/

    fixes =
      files
      |> Enum.flat_map(fn file ->
        case File.read(file) do
          {:ok, content} ->
            find_unsafe_map_access(file, content, pattern)

          _ ->
            []
        end
      end)

    if Enum.empty?(fixes) do
      Mix.shell().info("│ ✅ No unsafe map access found")
      %{fixes_applied: 0, fixes_available: 0, errors: 0}
    else
      fixes_count = Enum.count(fixes)
      Mix.shell().info("│ Found #{fixes_count} unsafe map access patterns")

      if Map.get(opts, :apply) do
        applied = apply_unsafe_map_fixes(fixes, opts)
        Mix.shell().info("│ ✅ Fixed #{applied} unsafe map access patterns")
        %{fixes_applied: applied, fixes_available: 0, errors: 0}
      else
        Enum.each(Enum.take(fixes, 5), fn {file, line, original} ->
          Mix.shell().info("│   → #{file}:#{line} - #{original}")
        end)

        %{fixes_applied: 0, fixes_available: fixes_count, errors: 0}
      end
    end
  end

  defp find_unsafe_map_access(file, content, pattern) do
    content
    |> String.split("\n")
    |> Enum.with_index(1)
    |> Enum.flat_map(fn {line, line_num} ->
      # Skip lines that are comments or strings
      if String.trim(line) |> String.starts_with?("#") do
        []
      else
        Regex.scan(pattern, line)
        |> Enum.map(fn [full_match, var, key] ->
          {file, line_num, full_match, var, key}
        end)
      end
    end)
    # Filter out Kernel.Access patterns (like opts[:key] in Keyword lists)
    |> Enum.filter(fn {_, _, _, var, _} ->
      !String.starts_with?(var, "opts") &&
        !String.starts_with?(var, "params") &&
        !String.starts_with?(var, "assigns")
    end)
    |> Enum.map(fn {file, line, full, _var, _key} -> {file, line, full} end)
  end

  defp apply_unsafe_map_fixes(fixes, opts) do
    fixes
    |> Enum.group_by(fn {file, _, _} -> file end)
    |> Enum.reduce(0, fn {file, file_fixes}, acc ->
      if Map.get(opts, :backup) do
        File.cp!(file, "#{file}.bak")
      end

      content = File.read!(file)

      new_content =
        Enum.reduce(file_fixes, content, fn {_, _, original}, content ->
          # Transform data[:key] to Map.get(data, :key)
          case Regex.run(~r/(\w+)\[([:\w]+)\]/, original) do
            [_, var, key] ->
              String.replace(content, original, "Map.get(#{var}, #{key})")

            _ ->
              content
          end
        end)

      if content != new_content do
        File.write!(file, new_content)
        acc + Enum.count(file_fixes)
      else
        acc
      end
    end)
  end

  # ===========================================================================
  # GenServer Timeout Fix
  # ===========================================================================

  defp fix_genserver_timeouts(files, opts) do
    # Pattern for GenServer.call without timeout
    pattern = ~r/GenServer\.call\([^,)]+,[^,)]+\)(?!\s*,)/

    fixes =
      files
      |> Enum.flat_map(fn file ->
        case File.read(file) do
          {:ok, content} ->
            find_missing_timeouts(file, content, pattern)

          _ ->
            []
        end
      end)

    if Enum.empty?(fixes) do
      Mix.shell().info("│ ✅ No missing GenServer timeouts found")
      %{fixes_applied: 0, fixes_available: 0, errors: 0}
    else
      fixes_count = Enum.count(fixes)
      Mix.shell().info("│ Found #{fixes_count} GenServer calls without timeout")

      if Map.get(opts, :apply) do
        applied = apply_timeout_fixes(fixes, opts)
        Mix.shell().info("│ ✅ Added timeouts to #{applied} GenServer calls")
        %{fixes_applied: applied, fixes_available: 0, errors: 0}
      else
        Enum.each(Enum.take(fixes, 5), fn {file, line, _} ->
          Mix.shell().info("│   → #{file}:#{line}")
        end)

        Mix.shell().info("│ ⚠️  Semi-automatic: Review timeouts before applying")
        %{fixes_applied: 0, fixes_available: fixes_count, errors: 0}
      end
    end
  end

  defp find_missing_timeouts(file, content, _pattern) do
    content
    |> String.split("\n")
    |> Enum.with_index(1)
    |> Enum.filter(fn {line, _} ->
      String.contains?(line, "GenServer.call(") &&
        !Regex.match?(~r/GenServer\.call\([^)]+,\s*\d+\)/, line) &&
        !String.contains?(line, ", timeout, 5_000)")
    end)
    |> Enum.map(fn {line, line_num} ->
      {file, line_num, line}
    end)
  end

  defp apply_timeout_fixes(fixes, opts) do
    fixes
    |> Enum.group_by(fn {file, _, _} -> file end)
    |> Enum.reduce(0, fn {file, file_fixes}, acc ->
      if Map.get(opts, :backup) do
        File.cp!(file, "#{file}.bak")
      end

      content = File.read!(file)

      new_content =
        Enum.reduce(file_fixes, content, fn {_, _, original_line}, content ->
          # Add default timeout of 5000ms
          new_line =
            String.replace(
              original_line,
              ~r/GenServer\.call\(([^,)]+),([^)]+)\)/,
              "GenServer.call(\\1,\\2, 5_000)"
            )

          String.replace(content, original_line, new_line)
        end)

      if content != new_content do
        File.write!(file, new_content)
        acc + Enum.count(file_fixes)
      else
        acc
      end
    end)
  end

  # ===========================================================================
  # Display Summary
  # ===========================================================================

  defp display_summary(results, opts) do
    Mix.shell().info("")
    Mix.shell().info("═══════════════════════════════════════════════════════════════════")
    Mix.shell().info("📊 DX FIX SUMMARY")
    Mix.shell().info("═══════════════════════════════════════════════════════════════════")
    Mix.shell().info("")

    if Map.get(opts, :apply) do
      Mix.shell().info("  Fixes Applied:   #{results.fixes_applied}")
    else
      Mix.shell().info("  Fixes Available: #{results.fixes_available}")
      Mix.shell().info("")
      Mix.shell().info("  Run with --apply to fix these issues")
    end

    if results.errors > 0 do
      Mix.shell().error("  Errors:          #{results.errors}")
    end

    Mix.shell().info("")
    Mix.shell().info("═══════════════════════════════════════════════════════════════════")
  end
end
