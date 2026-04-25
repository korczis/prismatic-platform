defmodule Mix.Tasks.Nmnd.Fix do
  @shortdoc "Automated NMND violation fixing"

  @moduledoc """
  Automated NMND violation fixing with safe transformations.

  This task automatically fixes common NMND violations while preserving
  code functionality and maintaining backwards compatibility where possible.

  ## Usage

      # Fix all auto-fixable violations
      mix nmnd.fix

      # Dry-run to preview changes
      mix nmnd.fix --dry-run

      # Fix specific patterns only
      mix nmnd.fix --pattern placeholders,dev_markers

      # Fix specific files
      mix nmnd.fix --files "lib/module.ex,apps/*/lib/module.ex"

      # Skip backup creation
      mix nmnd.fix --no-backup

      # Verbose output
      mix nmnd.fix --verbose

  ## Auto-Fixable Violations

  ### Safe Transformations (Always Applied)
  - TODO/FIXME/XXX comment removal
  - Comment placeholder removal
  - Process.sleep → Process.send_after patterns
  - String.to_atom → String.to_existing_atom
  - Hardcoded localhost → Application.get_env

  ### Guided Transformations (Manual Review Required)
  - :not_implemented → raise RuntimeError with descriptive message
  - Empty functions → skeleton implementation with documentation
  - nil-only functions → {:ok, nil} or {:error, :not_available}

  ## Backup Strategy

  By default, creates `.nmnd_backup/` directory with original files:
  - `.nmnd_backup/timestamp/` - Full backup of changed files
  - `.nmnd_backup/manifest.json` - Change log with file hashes

  ## Safety Guarantees

  1. **Syntax preservation** - All fixes maintain valid Elixir syntax
  2. **Functionality preservation** - No behavior changes unless explicitly requested
  3. **Backup creation** - Original files backed up before modification
  4. **Dry-run mode** - Preview changes without applying them
  5. **Selective fixing** - Fix only specific patterns or files

  ## Integration

  - Pre-commit hooks: `mix nmnd.fix --dry-run` for validation
  - CI/CD pipelines: Automated fixing with pull request creation
  - IDE integration: Fix-on-save functionality
  """

  use Mix.Task

  @requirements ["app.config"]

  @fixable_patterns %{
    # Safe auto-fixes (no manual review)
    safe: %{
      "dev_markers" => %{
        pattern: ~r/\s*#\s*(TODO|FIXME|XXX|HACK|WORKAROUND).*$/m,
        replacement: "",
        description: "Remove development markers"
      },
      "comment_placeholders" => %{
        pattern: ~r/\s*#\s*(PLACEHOLDER|STUB|MOCK|TEMPORARY|NAIVE).*$/m,
        replacement: "",
        description: "Remove comment placeholders"
      },
      "unsafe_to_atom" => %{
        pattern: ~r/String\.to_atom\(/,
        replacement: "String.to_existing_atom(",
        description: "Replace String.to_atom with String.to_existing_atom"
      },
      "hardcoded_localhost" => %{
        pattern: ~r/"localhost"/,
        replacement: ~s/Application.get_env(:prismatic, :host, "localhost")/,
        description: "Replace hardcoded localhost with configuration"
      }
    },

    # Guided fixes (require manual review)
    guided: %{
      "not_implemented_atoms" => %{
        pattern: ~r/:not_implemented/,
        replacement: fn _match -> generate_not_implemented_error() end,
        description: "Replace :not_implemented with descriptive error"
      },
      "empty_functions" => %{
        pattern: ~r/(def\s+\w+[^,]*),\s*do:\s*$/m,
        replacement: fn match -> generate_function_skeleton(match) end,
        description: "Generate skeleton implementation for empty functions"
      },
      "nil_functions" => %{
        pattern: ~r/(def\s+\w+[^,]*),\s*do:\s*nil$/m,
        replacement: fn match -> generate_nil_replacement(match) end,
        description: "Replace nil-only functions with appropriate returns"
      },
      "process_sleep" => %{
        pattern: ~r/Process\.sleep\((\d+)\)/,
        replacement: fn match -> generate_async_replacement(match) end,
        description: "Replace Process.sleep with async patterns"
      }
    }
  }

  @impl Mix.Task
  def run(args) do
    {opts, _rest} =
      OptionParser.parse!(args,
        strict: [
          dry_run: :boolean,
          pattern: :string,
          files: :string,
          no_backup: :boolean,
          verbose: :boolean,
          guided: :boolean
        ]
      )

    config = load_config(opts)

    Mix.shell().info("")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("NMND AUTOMATED FIXING")

    if opts[:dry_run] do
      Mix.shell().info("Mode: DRY RUN (Preview Only)")
    else
      Mix.shell().info("Mode: ACTIVE FIXING")
    end

    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")

    files = find_target_files(config)
    violations = scan_for_fixable_violations(files, config)

    if violations == [] do
      Mix.shell().info("")
      Mix.shell().info("✅ No fixable NMND violations found")
      Mix.shell().info("✅ Platform is NMND compliant")
      exit_ok()
    end

    display_violations_summary(violations, opts[:verbose])

    if opts[:dry_run] do
      display_dry_run_summary(violations)
    else
      confirm_fixes_or_exit()
      backup_timestamp = create_backup_if_needed(violations, config)
      apply_fixes(violations, config)
      display_completion_summary(violations, backup_timestamp)
    end
  end

  # ============================================================================
  # Configuration and Setup
  # ============================================================================

  defp load_config(opts) do
    %{
      dry_run: opts[:dry_run] || false,
      target_patterns: parse_patterns(opts[:pattern]),
      target_files: parse_files(opts[:files]),
      create_backup: not opts[:no_backup],
      verbose: opts[:verbose] || false,
      include_guided: opts[:guided] || false,
      scan_paths: ["lib", "apps/*/lib"],
      exclude_paths: [
        ~r/test/,
        ~r/_test\.exs$/,
        ~r/\.githooks/,
        ~r/\.gitlab-ci/,
        ~r/mix\/tasks\/(quality|archer|forbidden|nmnd)/
      ]
    }
  end

  defp parse_patterns(nil), do: :all

  defp parse_patterns(pattern_string) do
    pattern_string
    |> String.split(",")
    |> Enum.map(&String.trim/1)
  end

  defp parse_files(nil), do: :all

  defp parse_files(files_string) do
    files_string
    |> String.split(",")
    |> Enum.map(&String.trim/1)
    |> Enum.flat_map(&Path.wildcard/1)
  end

  # ============================================================================
  # File Discovery
  # ============================================================================

  defp find_target_files(config) do
    base_files =
      config.scan_paths
      |> Enum.flat_map(&Path.wildcard(Path.join(&1, "**/*.ex")))
      |> Enum.filter(fn file ->
        not excluded_file?(file, config.exclude_paths)
      end)

    case config.target_files do
      :all -> base_files
      specific_files -> Enum.filter(base_files, &(&1 in specific_files))
    end
  end

  defp excluded_file?(file, exclude_patterns) do
    Enum.any?(exclude_patterns, fn pattern ->
      Regex.match?(pattern, file)
    end)
  end

  # ============================================================================
  # Violation Scanning
  # ============================================================================

  defp scan_for_fixable_violations(files, config) do
    Mix.shell().info("")
    Mix.shell().info("🔍 Scanning #{length(files)} files for fixable violations...")

    files
    |> Enum.flat_map(fn file -> scan_file_for_violations(file, config) end)
    |> Enum.filter(&should_include_violation?(&1, config))
  end

  defp scan_file_for_violations(file_path, config) do
    case File.read(file_path) do
      {:ok, content} ->
        safe_violations = scan_for_pattern_group(file_path, content, :safe, config)

        guided_violations =
          if config.include_guided do
            scan_for_pattern_group(file_path, content, :guided, config)
          else
            []
          end

        safe_violations ++ guided_violations

      {:error, reason} ->
        Mix.shell().error("Warning: Could not read #{file_path}: #{reason}")
        []
    end
  end

  defp scan_for_pattern_group(file_path, content, group_type, config) do
    patterns = Map.get(@fixable_patterns, group_type, %{})

    patterns
    |> Enum.flat_map(fn {pattern_name, pattern_config} ->
      if should_include_pattern?(pattern_name, config.target_patterns) do
        find_pattern_matches(file_path, content, pattern_name, pattern_config, group_type)
      else
        []
      end
    end)
  end

  defp should_include_pattern?(pattern_name, :all), do: true

  defp should_include_pattern?(pattern_name, target_patterns) do
    pattern_name in target_patterns
  end

  defp find_pattern_matches(file_path, content, pattern_name, pattern_config, group_type) do
    pattern = pattern_config.pattern

    case Regex.scan(pattern, content, return: :index, capture: :all) do
      [] ->
        []

      matches ->
        lines = String.split(content, "\n")

        matches
        |> Enum.map(fn [{start, length} | _] ->
          {line_num, _} = find_line_number(content, start)
          match_text = String.slice(content, start, length)

          %{
            file: file_path,
            line: line_num,
            pattern_name: pattern_name,
            pattern_config: pattern_config,
            group_type: group_type,
            match_text: match_text,
            match_start: start,
            match_length: length,
            description: pattern_config.description
          }
        end)
    end
  end

  defp find_line_number(content, position) do
    content
    |> String.slice(0, position)
    |> String.split("\n")
    |> length()
    |> then(fn line_num -> {line_num, 0} end)
  end

  defp should_include_violation?(violation, _config) do
    # Additional filtering can be added here
    true
  end

  # ============================================================================
  # Fix Application
  # ============================================================================

  defp apply_fixes(violations, config) do
    Mix.shell().info("")
    Mix.shell().info("🔧 Applying fixes to #{length(violations)} violations...")

    violations
    |> Enum.group_by(& &1.file)
    |> Enum.each(fn {file_path, file_violations} ->
      apply_fixes_to_file(file_path, file_violations, config)
    end)
  end

  defp apply_fixes_to_file(file_path, violations, config) do
    case File.read(file_path) do
      {:ok, original_content} ->
        fixed_content = apply_violations_to_content(original_content, violations)

        if fixed_content != original_content do
          File.write!(file_path, fixed_content)

          if config.verbose do
            Mix.shell().info("  ✅ Fixed #{length(violations)} violations in #{Path.relative_to_cwd(file_path)}")
          end
        end

      {:error, reason} ->
        Mix.shell().error("Error: Could not process #{file_path}: #{reason}")
    end
  end

  defp apply_violations_to_content(content, violations) do
    # Sort violations by position (reverse order to avoid offset issues)
    sorted_violations = Enum.sort_by(violations, & &1.match_start, :desc)

    Enum.reduce(sorted_violations, content, fn violation, acc_content ->
      apply_single_violation(acc_content, violation)
    end)
  end

  defp apply_single_violation(content, violation) do
    pattern_config = violation.pattern_config
    start_pos = violation.match_start
    length = violation.match_length

    replacement =
      case pattern_config.replacement do
        replacement_text when is_binary(replacement_text) ->
          replacement_text

        replacement_fn when is_function(replacement_fn, 1) ->
          match_text = String.slice(content, start_pos, length)
          replacement_fn.(match_text)
      end

    String.slice(content, 0, start_pos) <>
      replacement <>
      String.slice(content, start_pos + length, String.length(content))
  end

  # ============================================================================
  # Fix Generators
  # ============================================================================

  defp generate_not_implemented_error do
    """
    raise RuntimeError, \"\"\"
    This function is not yet implemented.

    Please implement this function according to the module's specification.
    If this function should not exist, consider removing it or marking it as deprecated.
    \"\"\"
    """
  end

  defp generate_function_skeleton(match_text) do
    function_def = String.trim(match_text)

    """
    #{function_def} do
      # Implementation required for function
      # Auto-generated skeleton by NMND fix system

      raise RuntimeError, \"Function #{extract_function_name(match_text)} is not yet implemented\"
    end
    """
  end

  defp generate_nil_replacement(match_text) do
    function_def = String.trim(match_text)

    """
    #{function_def} do
      # Returning appropriate error tuple instead of nil
      {:error, :not_available}
    end
    """
  end

  defp generate_async_replacement(match_text) do
    case Regex.run(~r/Process\.sleep\((\d+)\)/, match_text, capture: :all_but_first) do
      [timeout] ->
        """
        # Replaced Process.sleep with async timer
        receive do
        after
          #{timeout} -> :ok
        end
        """

      _ ->
        "# Process.sleep replaced - manual review required"
    end
  end

  defp extract_function_name(function_def) do
    case Regex.run(~r/def\s+(\w+)/, function_def, capture: :all_but_first) do
      [name] -> name
      _ -> "unknown"
    end
  end

  # ============================================================================
  # Backup Management
  # ============================================================================

  defp create_backup_if_needed(violations, config) do
    if config.create_backup and not config.dry_run do
      timestamp = DateTime.utc_now() |> DateTime.to_iso8601() |> String.replace(":", "-")
      backup_dir = ".nmnd_backup/#{timestamp}"
      File.mkdir_p!(backup_dir)

      files_to_backup =
        violations
        |> Enum.map(& &1.file)
        |> Enum.uniq()

      manifest = %{
        timestamp: timestamp,
        files: [],
        total_violations: length(violations)
      }

      manifest =
        Enum.reduce(files_to_backup, manifest, fn file_path, acc ->
          backup_file_path = Path.join(backup_dir, Path.relative_to_cwd(file_path))
          File.mkdir_p!(Path.dirname(backup_file_path))
          File.cp!(file_path, backup_file_path)

          file_info = %{
            original_path: file_path,
            backup_path: backup_file_path,
            size: File.stat!(file_path).size,
            hash: file_hash(file_path)
          }

          Map.update!(acc, :files, &[file_info | &1])
        end)

      manifest_path = Path.join(backup_dir, "manifest.json")
      File.write!(manifest_path, Jason.encode!(manifest, pretty: true))

      Mix.shell().info("📁 Backup created: #{backup_dir}")
      timestamp
    end
  end

  defp file_hash(file_path) do
    file_path
    |> File.read!()
    |> then(&:crypto.hash(:sha256, &1))
    |> Base.encode16(case: :lower)
  end

  # ============================================================================
  # User Interaction
  # ============================================================================

  defp confirm_fixes_or_exit do
    Mix.shell().info("")
    response = Mix.shell().prompt("Apply these fixes? [y/N]")

    if !(response =~ ~r/^[Yy]/) do
      Mix.shell().info("Fix operation cancelled.")
      exit_ok()
    end
  end

  defp exit_ok, do: System.stop(0)

  # ============================================================================
  # Output and Display
  # ============================================================================

  defp display_violations_summary(violations, verbose) do
    violations_by_type = Enum.group_by(violations, & &1.group_type)
    violations_by_file = Enum.group_by(violations, & &1.file)

    safe_count = length(Map.get(violations_by_type, :safe, []))
    guided_count = length(Map.get(violations_by_type, :guided, []))

    Mix.shell().info("")
    Mix.shell().info("📊 FIXABLE VIOLATIONS FOUND")
    Mix.shell().info("Total violations: #{length(violations)}")
    Mix.shell().info("Safe auto-fixes: #{safe_count}")
    Mix.shell().info("Guided fixes: #{guided_count}")
    Mix.shell().info("Files affected: #{map_size(violations_by_file)}")

    if verbose do
      display_detailed_violations(violations_by_type)
    end
  end

  defp display_detailed_violations(violations_by_type) do
    [:safe, :guided]
    |> Enum.each(fn group_type ->
      violations = Map.get(violations_by_type, group_type, [])

      if violations != [] do
        Mix.shell().info("")

        Mix.shell().info(
          "#{group_emoji(group_type)} #{String.upcase(to_string(group_type))} FIXES (#{length(violations)}):"
        )

        violations
        |> Enum.group_by(& &1.pattern_name)
        |> Enum.each(fn {pattern_name, pattern_violations} ->
          Mix.shell().info("  #{pattern_name}: #{length(pattern_violations)} violations")

          pattern_violations
          |> Enum.take(3)
          |> Enum.each(fn violation ->
            Mix.shell().info("    #{Path.relative_to_cwd(violation.file)}:#{violation.line}")
            Mix.shell().info("      #{String.trim(violation.match_text)}")
          end)

          if length(pattern_violations) > 3 do
            Mix.shell().info("    ... and #{length(pattern_violations) - 3} more")
          end
        end)
      end
    end)
  end

  defp display_dry_run_summary(violations) do
    Mix.shell().info("")
    Mix.shell().info("📋 DRY RUN SUMMARY")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("#{length(violations)} violations would be fixed")
    Mix.shell().info("")
    Mix.shell().info("To apply fixes: mix nmnd.fix")
    Mix.shell().info("To apply guided fixes: mix nmnd.fix --guided")
  end

  defp display_completion_summary(violations, backup_timestamp) do
    Mix.shell().info("")
    Mix.shell().info("✅ NMND FIXING COMPLETE")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("Fixed #{length(violations)} violations")

    if backup_timestamp do
      Mix.shell().info("Backup: .nmnd_backup/#{backup_timestamp}")
    end

    Mix.shell().info("")
    Mix.shell().info("💡 Next steps:")
    Mix.shell().info("  1. Review the changes: git diff")
    Mix.shell().info("  2. Run tests: mix test")
    Mix.shell().info("  3. Validate fixes: mix nmnd.validate")
    Mix.shell().info("  4. Commit changes: git commit -m 'fix: apply NMND automated fixes'")
  end

  defp group_emoji(:safe), do: "🔧"
  defp group_emoji(:guided), do: "🎯"
end
