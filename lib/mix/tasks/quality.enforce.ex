defmodule Mix.Tasks.Quality.Enforce do
  @moduledoc """
  HARD ENFORCEMENT Mix Task - Quality Discipline System

  This task enforces mandatory QDP elimination quotas and provides
  visibility into platform quality debt.

  ## Usage

      # Check current QDP status
      mix quality.enforce

      # Check daily quota compliance
      mix quality.enforce --check-quota

      # Show elimination targets
      mix quality.enforce --targets

      # Generate quality radar
      mix quality.enforce --radar

      # Full daily ritual
      mix quality.enforce --daily

  ## QDP Calculation

      TODO without ticket: 2 QDP
      TODO with ticket: 1 QDP
      Credo Warning: 3 QDP
      Credo Refactoring: 2 QDP
      Credo Readability: 1 QDP
      Credo Consistency: 1 QDP
      Compilation Warning: 2 QDP

  ## Crisis Levels

      >10,000 QDP: EXTREME_CRISIS (50 QDP/day quota)
      5,000-10,000: EMERGENCY (30 QDP/day quota)
      2,500-5,000: AGGRESSIVE (20 QDP/day quota)
      <2,500: STANDARD (10 QDP/day quota)

  ## Enforcement

      - Pre-commit hooks block non-compliant commits
      - Pre-push hooks enforce full quality gates
      - CI/CD blocks MRs with net QDP increase
      - Penalty system for missed quotas
  """

  use Mix.Task

  @shortdoc "HARD ENFORCEMENT - Quality discipline system"

  @requirements ["app.config"]

  @impl Mix.Task
  def run(args) do
    {opts, _rest} =
      OptionParser.parse!(args,
        strict: [
          check_quota: :boolean,
          targets: :boolean,
          radar: :boolean,
          daily: :boolean,
          verbose: :boolean,
          json: :boolean
        ]
      )

    cond do
      opts[:check_quota] -> check_daily_quota()
      opts[:targets] -> show_elimination_targets()
      opts[:radar] -> generate_quality_radar()
      opts[:daily] -> run_daily_ritual()
      true -> show_qdp_status(opts)
    end
  end

  # ============================================================================
  # QDP Calculation
  # ============================================================================

  defp calculate_qdp do
    Mix.shell().info("")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("CALCULATING QUALITY DEBT POINTS (QDP)")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("")

    # Count TODOs
    {todo_no_ticket, todo_with_ticket} = count_todos()
    todo_qdp = todo_no_ticket * 2 + todo_with_ticket * 1

    Mix.shell().info("TODOs:")
    Mix.shell().info("  Without ticket: #{todo_no_ticket} x 2 = #{todo_no_ticket * 2} QDP")
    Mix.shell().info("  With ticket:    #{todo_with_ticket} x 1 = #{todo_with_ticket} QDP")
    Mix.shell().info("  Total TODO QDP: #{todo_qdp}")
    Mix.shell().info("")

    # Count Credo violations
    {credo_warnings, credo_refactor, credo_readability, credo_consistency, credo_design} =
      count_credo_violations()

    credo_qdp =
      credo_warnings * 3 +
        credo_refactor * 2 +
        credo_readability * 1 +
        credo_consistency * 1 +
        credo_design * 2

    Mix.shell().info("Credo Violations:")
    Mix.shell().info("  Warnings:     #{credo_warnings} x 3 = #{credo_warnings * 3} QDP")
    Mix.shell().info("  Refactoring:  #{credo_refactor} x 2 = #{credo_refactor * 2} QDP")
    Mix.shell().info("  Readability:  #{credo_readability} x 1 = #{credo_readability} QDP")
    Mix.shell().info("  Consistency:  #{credo_consistency} x 1 = #{credo_consistency} QDP")
    Mix.shell().info("  Design:       #{credo_design} x 2 = #{credo_design * 2} QDP")
    Mix.shell().info("  Total Credo QDP: #{credo_qdp}")
    Mix.shell().info("")

    # Count compilation warnings
    compile_warnings = count_compilation_warnings()
    compile_qdp = compile_warnings * 2

    Mix.shell().info("Compilation Warnings:")
    Mix.shell().info("  Count: #{compile_warnings} x 2 = #{compile_qdp} QDP")
    Mix.shell().info("")

    # Total
    total_qdp = todo_qdp + credo_qdp + compile_qdp

    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().error("TOTAL QUALITY DEBT: #{total_qdp} QDP")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")

    # Determine crisis level
    {crisis_level, daily_quota} = determine_crisis_level(total_qdp)

    Mix.shell().info("")
    Mix.shell().info("Crisis Level: #{crisis_level}")
    Mix.shell().info("Daily Quota:  #{daily_quota} QDP")
    Mix.shell().info("")

    %{
      total_qdp: total_qdp,
      todo_qdp: todo_qdp,
      credo_qdp: credo_qdp,
      compile_qdp: compile_qdp,
      crisis_level: crisis_level,
      daily_quota: daily_quota,
      breakdown: %{
        todo_no_ticket: todo_no_ticket,
        todo_with_ticket: todo_with_ticket,
        credo_warnings: credo_warnings,
        credo_refactor: credo_refactor,
        credo_readability: credo_readability,
        credo_consistency: credo_consistency,
        credo_design: credo_design,
        compile_warnings: compile_warnings
      }
    }
  end

  defp count_todos do
    files =
      Path.wildcard("apps/**/*.{ex,exs}") ++
        Path.wildcard("lib/**/*.{ex,exs}")

    todos =
      files
      |> Enum.flat_map(fn file ->
        case File.read(file) do
          {:ok, content} ->
            content
            |> String.split("\n")
            # TODO(PLAT-1000): |> Enum.filter(&String.contains?(&1, "# TODO")) [priority:medium]

          _ ->
            []
        end
      end)

    no_ticket =
      todos
      |> Enum.count(fn line ->
        # TODO(PLAT-1001): without (PLAT-XXX) format [priority:medium]
        # TODO(PLAT-1002): String.match?(line, ~r/# TODO[^(]|# TODO$/) and [priority:medium]
          # TODO(PLAT-1003): not String.match?(line, ~r/# TODO\(PLAT-\d+\)/) [priority:medium]
      end)

    with_ticket = length(todos) - no_ticket

    {no_ticket, with_ticket}
  end

  defp count_credo_violations do
    # Run credo and parse output
    {output, _exit_code} =
      System.cmd("mix", ["credo", "--strict", "--format", "flycheck"],
        stderr_to_stdout: true,
        env: [{"MIX_ENV", "dev"}]
      )

    lines = String.split(output, "\n")

    warnings = Enum.count(lines, &String.contains?(&1, ":warning:"))
    refactor = Enum.count(lines, &String.contains?(&1, ":refactor:"))
    readability = Enum.count(lines, &String.contains?(&1, ":readability:"))
    consistency = Enum.count(lines, &String.contains?(&1, ":consistency:"))
    design = Enum.count(lines, &String.contains?(&1, ":design:"))

    {warnings, refactor, readability, consistency, design}
  end

  defp count_compilation_warnings do
    {output, _} =
      System.cmd("mix", ["compile", "--force"],
        stderr_to_stdout: true,
        env: [{"MIX_ENV", "dev"}]
      )

    output
    |> String.split("\n")
    |> Enum.count(&String.contains?(&1, "warning:"))
  end

  defp determine_crisis_level(total_qdp) do
    cond do
      total_qdp >= 10_000 -> {"EXTREME_CRISIS", 50}
      total_qdp >= 5_000 -> {"EMERGENCY", 30}
      total_qdp >= 2_500 -> {"AGGRESSIVE", 20}
      true -> {"STANDARD", 10}
    end
  end

  # ============================================================================
  # Status Display
  # ============================================================================

  defp show_qdp_status(opts) do
    result = calculate_qdp()

    if opts[:json] do
      Mix.shell().info(Jason.encode!(result, pretty: true))
    end

    # Save snapshot
    save_qdp_snapshot(result)
  end

  defp save_qdp_snapshot(result) do
    File.mkdir_p!(".enforcement")

    snapshot = %{
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
      total_qdp: result.total_qdp,
      todo_qdp: result.todo_qdp,
      credo_qdp: result.credo_qdp,
      compile_qdp: result.compile_qdp,
      crisis_level: result.crisis_level
    }

    line = Jason.encode!(snapshot) <> "\n"
    File.write!(".enforcement/qdp_snapshots.jsonl", line, [:append])
  end

  # ============================================================================
  # Quota Check
  # ============================================================================

  defp check_daily_quota do
    Mix.shell().info("")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("DAILY QUOTA CHECK - #{Date.utc_today()}")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("")

    # Get yesterday's QDP from history
    yesterday_qdp = get_yesterday_qdp()

    # Calculate today's QDP
    result = calculate_qdp()
    today_qdp = result.total_qdp

    # Calculate elimination
    eliminated =
      if yesterday_qdp > 0 do
        yesterday_qdp - today_qdp
      else
        0
      end

    Mix.shell().info("")
    Mix.shell().info("Yesterday QDP: #{yesterday_qdp}")
    Mix.shell().info("Today QDP:     #{today_qdp}")
    Mix.shell().info("Eliminated:    #{eliminated} QDP")
    Mix.shell().info("Required:      #{result.daily_quota} QDP")
    Mix.shell().info("")

    if eliminated >= result.daily_quota do
      Mix.shell().info("DAILY QUOTA MET")
      update_streak(:success)
    else
      deficit = result.daily_quota - max(0, eliminated)
      Mix.shell().error("QUOTA NOT MET - DEFICIT: #{deficit} QDP")
      update_streak(:fail)
      apply_penalty()
    end
  end

  defp get_yesterday_qdp do
    case File.read(".enforcement/qdp_snapshots.jsonl") do
      {:ok, content} ->
        yesterday = Date.add(Date.utc_today(), -1) |> Date.to_iso8601()

        content
        |> String.split("\n", trim: true)
        |> Enum.filter(&String.contains?(&1, yesterday))
        |> List.last()
        |> case do
          nil ->
            0

          line ->
            case Jason.decode(line) do
              {:ok, %{"total_qdp" => qdp}} -> qdp
              _ -> 0
            end
        end

      _ ->
        0
    end
  end

  defp update_streak(result) do
    streak_file = ".enforcement/elimination_streak"

    current_streak =
      case File.read(streak_file) do
        {:ok, content} -> String.trim(content) |> String.to_integer()
        _ -> 0
      end

    new_streak =
      case result do
        :success ->
          current_streak + 1

        :fail ->
          0
      end

    File.write!(streak_file, "#{new_streak}")

    Mix.shell().info("Elimination Streak: #{new_streak} days")
  end

  defp apply_penalty do
    # Count missed days
    missed =
      case File.read(".enforcement/qdp_snapshots.jsonl") do
        {:ok, content} ->
          content
          |> String.split("\n", trim: true)
          |> Enum.count(fn line ->
            String.contains?(line, "\"result\":\"fail\"")
          end)

        _ ->
          0
      end

    cond do
      missed >= 7 ->
        Mix.shell().error("PENALTY LEVEL 3: BRANCH LOCK ACTIVE")
        Mix.shell().info("All commits to protected branches are BLOCKED")
        File.write!(".enforcement/penalty_level", "3")

      missed >= 5 ->
        Mix.shell().error("PENALTY LEVEL 2: COMMIT RESTRICTION")
        File.write!(".enforcement/penalty_level", "2")

      missed >= 3 ->
        Mix.shell().error("PENALTY LEVEL 1: WARNING")
        File.write!(".enforcement/penalty_level", "1")

      true ->
        :ok
    end
  end

  # ============================================================================
  # Elimination Targets
  # ============================================================================

  defp show_elimination_targets do
    Mix.shell().info("")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("ELIMINATION TARGETS")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("")

    # Find files with most TODOs
    todo_files = find_todo_heavy_files()

    Mix.shell().info("TOP 10 TODO-HEAVY FILES:")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━")

    todo_files
    |> Enum.take(10)
    |> Enum.each(fn {file, count} ->
      Mix.shell().info("  #{file} (#{count} TODOs = #{count * 2} QDP)")
    end)

    Mix.shell().info("")

    # Find files with most Credo violations
    credo_files = find_credo_heavy_files()

    Mix.shell().info("TOP 10 CREDO-HEAVY FILES:")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━")

    credo_files
    |> Enum.take(10)
    |> Enum.each(fn {file, count} ->
      Mix.shell().info("  #{file} (#{count} violations)")
    end)

    Mix.shell().info("")
  end

  defp find_todo_heavy_files do
    files =
      Path.wildcard("apps/**/*.{ex,exs}") ++
        Path.wildcard("lib/**/*.{ex,exs}")

    files
    |> Enum.map(fn file ->
      count =
        case File.read(file) do
          {:ok, content} ->
            content
            |> String.split("\n")
            # TODO(PLAT-1004): |> Enum.count(&String.contains?(&1, "# TODO")) [priority:medium]

          _ ->
            0
        end

      {file, count}
    end)
    |> Enum.filter(fn {_, count} -> count > 0 end)
    |> Enum.sort_by(fn {_, count} -> -count end)
  end

  defp find_credo_heavy_files do
    {output, _} =
      System.cmd("mix", ["credo", "--strict", "--format", "flycheck"],
        stderr_to_stdout: true
      )

    output
    |> String.split("\n")
    |> Enum.filter(&String.contains?(&1, ":"))
    |> Enum.map(fn line ->
      case String.split(line, ":") do
        [file | _] -> file
        _ -> nil
      end
    end)
    |> Enum.reject(&is_nil/1)
    |> Enum.frequencies()
    |> Enum.sort_by(fn {_, count} -> -count end)
  end

  # ============================================================================
  # Quality Radar
  # ============================================================================

  defp generate_quality_radar do
    Mix.shell().info("")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("APP-LEVEL QUALITY RADAR")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("")

    apps = Path.wildcard("apps/*")

    header = "| App | TODOs | Credo | QDP | Status |"
    separator = "|-----|-------|-------|-----|--------|"

    Mix.shell().info(header)
    Mix.shell().info(separator)

    apps
    |> Enum.each(fn app_dir ->
      app_name = Path.basename(app_dir)

      # Count TODOs
      todo_count =
        Path.wildcard("#{app_dir}/**/*.{ex,exs}")
        |> Enum.flat_map(fn file ->
          case File.read(file) do
            {:ok, content} ->
              content
              |> String.split("\n")
              # TODO(PLAT-1005): |> Enum.filter(&String.contains?(&1, "# TODO")) [priority:medium]

            _ ->
              []
          end
        end)
        |> length()

      # Count Credo violations (simplified)
      credo_count =
        case System.cmd("mix", ["credo", app_dir, "--strict", "--format", "flycheck"],
               stderr_to_stdout: true
             ) do
          {output, _} ->
            output
            |> String.split("\n")
            |> Enum.count(&String.contains?(&1, ":"))
        end

      # Calculate QDP
      app_qdp = todo_count * 2 + credo_count * 2

      # Determine status
      status =
        cond do
          app_qdp == 0 -> "PERFECT"
          app_qdp < 50 -> "GOOD"
          app_qdp < 200 -> "ATTENTION"
          app_qdp < 500 -> "WARNING"
          true -> "CRITICAL"
        end

      Mix.shell().info("| #{app_name} | #{todo_count} | #{credo_count} | #{app_qdp} | #{status} |")
    end)

    Mix.shell().info("")
  end

  # ============================================================================
  # Daily Ritual
  # ============================================================================

  defp run_daily_ritual do
    Mix.shell().info("")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("DAILY QDP ELIMINATION RITUAL")
    Mix.shell().info("#{DateTime.utc_now()}")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("")

    Mix.shell().info("STEP 1: QDP Assessment")
    result = calculate_qdp()

    Mix.shell().info("")
    Mix.shell().info("STEP 2: Yesterday's Performance")
    check_daily_quota()

    Mix.shell().info("")
    Mix.shell().info("STEP 3: Today's Targets")
    show_elimination_targets()

    Mix.shell().info("")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("TODAY'S MANDATORY QUOTA: #{result.daily_quota} QDP")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("")
    Mix.shell().info("Commands:")
    Mix.shell().info("  mix quality.enforce --targets     # See elimination targets")
    Mix.shell().info("  mix quality.enforce --check-quota # Verify progress")
    Mix.shell().info("  mix quality.enforce --radar       # App-level breakdown")
    Mix.shell().info("")
  end
end
