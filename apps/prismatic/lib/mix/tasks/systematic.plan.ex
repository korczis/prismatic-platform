defmodule Mix.Tasks.Systematic.Plan do
  @moduledoc """
  Generate granular sub-item TODO structure for systematic elimination campaigns.

  ## Revolutionary Feature

  Automates the creation of Wave 3-style enhanced TODO structures with unprecedented
  visibility into deployment progress through granular sub-items.

  ## Usage

      # Plan Wave 4 with consolidated strategy
      mix systematic.plan --wave=4 --strategy=consolidated

      # Plan with specific target files
      mix systematic.plan --wave=4 --targets="file1.exs,file2.exs"

      # Plan with custom squad names
      mix systematic.plan --wave=4 --squads="Delta,Echo,Foxtrot"

      # Analyze targets and suggest optimal strategy
      mix systematic.plan --analyze-only

  ## Strategies

  - **consolidated**: Group many small files (1-5 violations each) → 10-20 files per squad
  - **medium_density**: Group medium files (5-15 violations each) → 3-5 files per squad
  - **high_density**: Individual large files (15+ violations each) → 1-2 files per squad
  - **balanced**: Mix of sizes for balanced effort per squad

  ## Output

  Generates comprehensive TODO file in `.claude/todos/YYYY/MM/DD/` with:
  - Granular sub-items per squad (Read, Apply, Verify, Commit)
  - Violation counts and file lists
  - Integration and documentation tasks
  - Estimated effort and timeline

  ## Examples

      # Wave 4 consolidation campaign
      mix systematic.plan --wave=4 --strategy=consolidated
      # → Scans for small files, groups into 4 squads, generates TODO

      # Analyze remaining violations
      mix systematic.plan --analyze-only
      # → Reports density distribution and suggests optimal strategy
  """

  use Mix.Task
  require Logger

  @shortdoc "Generate granular sub-item TODO structure for systematic campaigns"

  @requirements ["app.config"]

  # Default squad names for each strategy
  @squad_names %{
    consolidated: ["Delta", "Echo", "Foxtrot", "Golf"],
    medium_density: ["Alpha", "Bravo", "Charlie"],
    high_density: ["Alpha", "Bravo"],
    balanced: ["Alpha", "Bravo", "Charlie", "Delta"]
  }

  @impl Mix.Task
  def run(args) do
    {opts, _rest} =
      OptionParser.parse!(args,
        strict: [
          wave: :string,
          strategy: :string,
          targets: :string,
          squads: :string,
          analyze_only: :boolean,
          pattern: :string,
          output_path: :string
        ]
      )

    Mix.shell().info("")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("🏹 ARCHER SUPREME SYSTEMATIC CAMPAIGN PLANNER")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("")

    # Default pattern is Process.sleep detection
    pattern = Map.get(opts, :pattern) || "Process.sleep"

    if Map.get(opts, :analyze_only) do
      analyze_targets(pattern)
    else
      generate_campaign_plan(opts, pattern)
    end
  end

  # Analyze codebase and suggest optimal strategy
  defp analyze_targets(pattern) do
    Mix.shell().info("🔍 Analyzing codebase for #{pattern} violations...")
    Mix.shell().info("")

    # Scan test directory for violations
    targets = scan_violations(pattern)

    case targets do
      [] ->
        Mix.shell().info("✅ No #{pattern} violations found!")
        Mix.shell().info("")
        {:ok, 0}

      [_ | _] ->
        display_analysis(targets, pattern)
        suggest_strategy(targets)
    end
  end

  # Generate comprehensive campaign plan
  defp generate_campaign_plan(opts, pattern) do
    wave = Map.get(opts, :wave) || "X"
    # Memory Safety: Whitelist validation for strategy option
    strategy = safe_strategy_atom(Map.get(opts, :strategy) || "consolidated")

    Mix.shell().info("📋 Planning Wave #{wave} (#{strategy} strategy)...")
    Mix.shell().info("")

    # Get targets
    targets =
      if Map.get(opts, :targets) do
        parse_target_list(Map.get(opts, :targets))
      else
        scan_violations(pattern)
      end

    case targets do
      [] ->
        Mix.shell().info("❌ No targets found!")
        Mix.shell().info("")
        {:error, :no_targets}

      [_ | _] ->
        # Form squads based on strategy
        squad_names =
          parse_squad_names(Map.get(opts, :squads)) ||
            Map.get(@squad_names, strategy, ["Alpha", "Bravo", "Charlie"])

        squads = form_squads(targets, strategy, squad_names)

        # Generate TODO content
        todo_content = generate_todo_content(wave, strategy, squads, targets)

        # Write TODO file
        output_path = Map.get(opts, :output_path) || generate_todo_path(wave)
        write_todo_file(output_path, todo_content)

        # Display summary
        display_plan_summary(wave, strategy, squads, output_path)

        {:ok, output_path}
    end
  end

  # Scan codebase for violations
  defp scan_violations(pattern) do
    # Scan apps/*/test directories
    test_dirs = Path.wildcard("apps/*/test")

    Enum.flat_map(test_dirs, fn test_dir ->
      case System.cmd("grep", ["-r", pattern, test_dir, "--include=*.exs"],
             stderr_to_stdout: true
           ) do
        {output, 0} ->
          parse_grep_output(output, pattern)

        {_output, _code} ->
          []
      end
    end)
    |> Enum.group_by(& &1.file)
    |> Enum.map(fn {file, violations} ->
      %{
        file: file,
        count: length(violations),
        app: extract_app_name(file),
        category: extract_category(file)
      }
    end)
    |> Enum.sort_by(& &1.count, :desc)
  end

  # Parse grep output
  defp parse_grep_output(output, pattern) do
    output
    |> String.split("\n", trim: true)
    |> Enum.map(fn line ->
      case String.split(line, ":", parts: 2) do
        [file, _rest] ->
          %{file: file, pattern: pattern}

        _ ->
          nil
      end
    end)
    |> Enum.reject(&is_nil/1)
  end

  # Extract app name from file path
  defp extract_app_name(file) do
    case Regex.run(~r/apps\/([^\/]+)\//, file) do
      [_, app] -> app
      _ -> "unknown"
    end
  end

  # Extract category from file path
  defp extract_category(file) do
    case Regex.run(~r/test\/[^\/]+\/([^\/]+)/, file) do
      [_, category] -> category
      _ -> "general"
    end
  end

  # Parse comma-separated target list
  defp parse_target_list(targets_str) do
    targets_str
    |> String.split(",", trim: true)
    |> Enum.map(&String.trim/1)
    |> Enum.map(fn file ->
      case System.cmd("grep", ["-c", "Process.sleep", file], stderr_to_stdout: true) do
        {count_str, 0} ->
          count = String.trim(count_str) |> String.to_integer()

          %{
            file: file,
            count: count,
            app: extract_app_name(file),
            category: extract_category(file)
          }

        _ ->
          nil
      end
    end)
    |> Enum.reject(&is_nil/1)
  end

  # Parse comma-separated squad names
  defp parse_squad_names(nil), do: nil

  defp parse_squad_names(squads_str) do
    squads_str
    |> String.split(",", trim: true)
    |> Enum.map(&String.trim/1)
  end

  # Form squads based on strategy
  defp form_squads(targets, :consolidated, squad_names) do
    # Group many small files (1-5 violations) into squads
    small_files = Enum.filter(targets, &(&1.count <= 5))

    squad_names
    |> Enum.with_index()
    |> Enum.map(fn {name, idx} ->
      squad_files = small_files |> Enum.drop(idx * 5) |> Enum.take(5)

      %{
        name: name,
        files: squad_files,
        total_violations: Enum.sum(Enum.map(squad_files, & &1.count))
      }
    end)
    |> Enum.reject(&(&1.files == []))
  end

  defp form_squads(targets, :high_density, squad_names) do
    # Individual large files (15+ violations)
    large_files = Enum.filter(targets, &(&1.count > 15))

    squad_names
    |> Enum.with_index()
    |> Enum.map(fn {name, idx} ->
      squad_files = large_files |> Enum.drop(idx) |> Enum.take(1)

      %{
        name: name,
        files: squad_files,
        total_violations: Enum.sum(Enum.map(squad_files, & &1.count))
      }
    end)
    |> Enum.reject(&(&1.files == []))
  end

  defp form_squads(targets, :balanced, squad_names) do
    # Balanced distribution for similar effort per squad
    total_violations = Enum.sum(Enum.map(targets, & &1.count))
    target_per_squad = div(total_violations, length(squad_names))

    {squads, _remaining} =
      Enum.reduce(squad_names, {[], targets}, fn name, {squads, remaining} ->
        {squad_files, rest} = take_balanced_files(remaining, target_per_squad)

        squad = %{
          name: name,
          files: squad_files,
          total_violations: Enum.sum(Enum.map(squad_files, & &1.count))
        }

        {squads ++ [squad], rest}
      end)

    Enum.reject(squads, &Enum.empty?(&1.files))
  end

  # Take files to reach target violation count
  defp take_balanced_files(files, target) do
    {selected, remaining} =
      Enum.reduce_while(files, {[], files, 0}, fn file, {selected, remaining, count} ->
        new_count = count + file.count

        if new_count <= target * 1.2 do
          {:cont, {selected ++ [file], List.delete(remaining, file), new_count}}
        else
          {:halt, {selected, remaining, count}}
        end
      end)

    {selected, remaining}
  end

  # Generate TODO file content
  defp generate_todo_content(wave, strategy, squads, _all_targets) do
    """
    # ARCHER SUPREME Systematic Campaign - Wave #{wave} Plan

    **Strategy**: #{strategy}
    **Squads**: #{length(squads)}
    **Total Violations**: #{Enum.sum(Enum.map(squads, & &1.total_violations))}
    **Generated**: #{DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_string()}

    ---

    ## Campaign Overview

    Enhanced systematic elimination campaign using proven Wave 3 methodology:
    - Granular sub-item tracking for maximum visibility
    - Frequent integration after each squad deployment
    - Frequent commits with detailed documentation
    - Proactive quality integration during deployment

    ---

    ## Squad Deployment Tasks

    #{Enum.map_join(squads, "\n", &format_squad_tasks(wave, &1))}

    ---

    ## Integration & Documentation

    ### Wave #{wave} Integration
    - [ ] Compile all changes in dev environment
    - [ ] Compile all changes in test environment
    - [ ] Compile all changes in prod environment
    - [ ] Verify zero NEW compilation errors
    - [ ] Run Credo strict mode on all modified files

    ### Wave #{wave} Documentation
    - [ ] Generate campaign completion report
    - [ ] Update platform progress metrics
    - [ ] Complete session context with restoration instructions
    - [ ] Verify all deliverables documented

    ---

    ## Success Criteria

    - ✅ All squad sub-items completed
    - ✅ Zero NEW compilation errors
    - ✅ All commits follow standard format
    - ✅ Integration verification successful
    - ✅ Documentation complete
    - ✅ Platform progress updated

    ---

    **Generated by**: ARCHER SUPREME Systematic Campaign Planner
    **Methodology**: Enhanced Wave 3 proven protocols
    """
  end

  # Format squad tasks with granular sub-items
  defp format_squad_tasks(wave, squad) do
    file_list =
      Enum.map_join(squad.files, "\n     ", fn file ->
        "- #{file.file} (#{file.count} violations)"
      end)

    """
    ### Wave #{wave} #{squad.name} Squad: #{squad.total_violations} violations

    **Files**:
    #{file_list}

    **Sub-items**:
    - [ ] #{String.at(squad.name, 0)}.1: Read and analyze target file structures
    - [ ] #{String.at(squad.name, 0)}.2: Apply universal async pattern to all #{squad.total_violations} violations
    - [ ] #{String.at(squad.name, 0)}.3: Verify zero Process.sleep remaining in all files
    - [ ] #{String.at(squad.name, 0)}.4: Compile changes and verify zero NEW errors
    - [ ] #{String.at(squad.name, 0)}.5: Commit #{squad.name} Squad transformations
    """
  end

  # Generate TODO file path
  defp generate_todo_path(wave) do
    today = Date.utc_today()
    year = today.year
    month = today.month |> Integer.to_string() |> String.pad_leading(2, "0")
    day = today.day |> Integer.to_string() |> String.pad_leading(2, "0")

    Path.join([".claude", "todos", "#{year}", month, day, "systematic-wave-#{wave}-plan.md"])
  end

  # Write TODO file
  defp write_todo_file(path, content) do
    # Ensure directory exists
    path |> Path.dirname() |> File.mkdir_p!()

    # Write file
    File.write!(path, content)

    Mix.shell().info("✅ TODO file generated: #{path}")
    Mix.shell().info("")
  end

  # Display analysis results
  defp display_analysis(targets, _pattern) do
    total_violations = Enum.sum(Enum.map(targets, & &1.count))
    total_files = length(targets)

    Mix.shell().info("📊 Violation Analysis")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("")
    Mix.shell().info("Total Files: #{total_files}")
    Mix.shell().info("Total Violations: #{total_violations}")
    Mix.shell().info("Average per File: #{Float.round(total_violations / total_files, 1)}")
    Mix.shell().info("")

    # Density distribution
    small = Enum.count(targets, &(&1.count <= 5))
    medium = Enum.count(targets, &(&1.count > 5 and &1.count <= 15))
    large = Enum.count(targets, &(&1.count > 15))

    Mix.shell().info("📈 Density Distribution")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("")
    Mix.shell().info("Small (1-5 violations):   #{small} files")
    Mix.shell().info("Medium (6-15 violations):  #{medium} files")
    Mix.shell().info("Large (16+ violations):    #{large} files")
    Mix.shell().info("")

    # Top 10 files
    Mix.shell().info("🎯 Top 10 Files")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("")

    targets
    |> Enum.take(10)
    |> Enum.each(fn target ->
      Mix.shell().info("#{String.pad_trailing("#{target.count}", 4)} - #{target.file}")
    end)

    Mix.shell().info("")
  end

  # Suggest optimal strategy
  defp suggest_strategy(targets) do
    small = Enum.count(targets, &(&1.count <= 5))
    medium = Enum.count(targets, &(&1.count > 5 and &1.count <= 15))
    large = Enum.count(targets, &(&1.count > 15))

    Mix.shell().info("💡 Strategy Recommendations")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("")

    cond do
      small > medium + large ->
        Mix.shell().info("✅ RECOMMENDED: --strategy=consolidated")
        Mix.shell().info("   Reason: Majority of files have 1-5 violations")
        Mix.shell().info("   Approach: Group 5-10 small files per squad")
        Mix.shell().info("   Expected Squads: #{div(small, 7) + 1}")

      medium > small + large ->
        Mix.shell().info("✅ RECOMMENDED: --strategy=medium_density")
        Mix.shell().info("   Reason: Majority of files have 6-15 violations")
        Mix.shell().info("   Approach: Group 3-5 medium files per squad")
        Mix.shell().info("   Expected Squads: #{div(medium, 4) + 1}")

      large > small + medium ->
        Mix.shell().info("✅ RECOMMENDED: --strategy=high_density")
        Mix.shell().info("   Reason: Majority of files have 16+ violations")
        Mix.shell().info("   Approach: 1-2 large files per squad")
        Mix.shell().info("   Expected Squads: #{large}")

      true ->
        Mix.shell().info("✅ RECOMMENDED: --strategy=balanced")
        Mix.shell().info("   Reason: Mixed density distribution")
        Mix.shell().info("   Approach: Balance violations across squads")
        Mix.shell().info("   Expected Squads: 4-5")
    end

    Mix.shell().info("")
  end

  # Display plan summary
  defp display_plan_summary(wave, strategy, squads, output_path) do
    total_violations = Enum.sum(Enum.map(squads, & &1.total_violations))
    total_files = Enum.sum(Enum.map(squads, &length(&1.files)))

    Mix.shell().info("✅ Wave #{wave} Plan Generated")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("")
    Mix.shell().info("Strategy: #{strategy}")
    Mix.shell().info("Squads: #{length(squads)}")
    Mix.shell().info("Files: #{total_files}")
    Mix.shell().info("Total Violations: #{total_violations}")
    Mix.shell().info("Sub-items: #{length(squads) * 5 + 9}")
    Mix.shell().info("")
    Mix.shell().info("Output: #{output_path}")
    Mix.shell().info("")

    # Squad breakdown
    Mix.shell().info("📋 Squad Breakdown")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("")

    Enum.each(squads, fn squad ->
      Mix.shell().info(
        "#{squad.name}: #{squad.total_violations} violations (#{length(squad.files)} files)"
      )
    end)

    Mix.shell().info("")
    Mix.shell().info("🏹 Ready for ARCHER SUPREME deployment")
    Mix.shell().info("")
  end

  # Memory Safety: Safe strategy atom conversion with whitelist validation
  defp safe_strategy_atom(strategy) when is_binary(strategy) do
    case String.downcase(strategy) do
      "consolidated" -> :consolidated
      "phased" -> :phased
      "incremental" -> :incremental
      "aggressive" -> :aggressive
      "conservative" -> :conservative
      "balanced" -> :balanced
      "high_density" -> :high_density
      # Default to consolidated for unknown strategies
      _other -> :consolidated
    end
  end
end
