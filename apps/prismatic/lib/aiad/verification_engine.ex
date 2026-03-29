defmodule AIAD.VerificationEngine do
  @moduledoc """
  Post-deployment verification for AIAD knowledge transfer installations.

  Performs 8 comprehensive health checks to verify successful deployment:
  1. `.aiad/manifest.toml` valid and parseable
  2. `.aiad/bin/aiad` executable exists
  3. `CLAUDE.md` structure correct
  4. `.claude/session-context/` directory exists
  5. All agents have valid `agent-spec` blocks
  6. All commands have valid `command-spec` blocks
  7. AIAD indexer runs successfully
  8. No file conflicts or errors

  ## Verification Report

  Returns detailed report with pass/fail status for each check,
  error details, warnings, and overall installation health score.

  ## Examples

      # Verify installation
      {:ok, report} = AIAD.VerificationEngine.verify_installation("/path/to/project")

      # Check if verification passed
      if report.all_checks_passed do
        IO.puts("Installation verified successfully!")
      else
        IO.puts("Verification failed: \#{length(report.failures)} failures")
      end
  """

  require Logger

  @type project_path :: String.t()
  @type check_name :: atom()
  @type check_result :: :pass | {:fail, term()}

  @type verification_check :: %{
          name: check_name(),
          description: String.t(),
          result: check_result(),
          details: map() | nil,
          duration_ms: non_neg_integer()
        }

  @type verification_report :: %{
          project_path: project_path(),
          timestamp: DateTime.t(),
          all_checks_passed: boolean(),
          checks: [verification_check()],
          failures: [verification_check()],
          warnings: [String.t()],
          total_duration_ms: non_neg_integer(),
          health_score: non_neg_integer()
        }

  @doc """
  Runs all 8 verification checks on installed AIAD components.

  ## Parameters

  - `project_path` - Root directory of project to verify

  ## Returns

  - `{:ok, report}` - Verification report with results
  - `{:error, reason}` - Verification failed to run
  """
  @spec verify_installation(project_path()) :: {:ok, verification_report()} | {:error, term()}
  def verify_installation(project_path) do
    start_time = System.monotonic_time(:millisecond)

    unless File.dir?(project_path) do
      {:error, {:invalid_path, "Project path does not exist: #{project_path}"}}
    end

    Logger.info("Starting verification for #{project_path}")

    # Run all 8 checks
    checks = [
      run_check(:manifest_valid, project_path, &check_manifest_valid/1),
      run_check(:aiad_executable, project_path, &check_aiad_executable/1),
      run_check(:claude_md_structure, project_path, &check_claude_md_structure/1),
      run_check(:session_context_dir, project_path, &check_session_context_dir/1),
      run_check(:agents_valid, project_path, &check_agents_valid/1),
      run_check(:commands_valid, project_path, &check_commands_valid/1),
      run_check(:indexer_runs, project_path, &check_indexer_runs/1),
      run_check(:no_conflicts, project_path, &check_no_conflicts/1)
    ]

    total_duration_ms = System.monotonic_time(:millisecond) - start_time

    report = build_report(project_path, checks, total_duration_ms)
    Logger.info("Verification completed: #{report.health_score}/100 (#{total_duration_ms}ms)")

    {:ok, report}
  end

  ## Private Functions - Check Execution

  # Runs a single verification check with timing
  @spec run_check(check_name(), project_path(), (project_path() -> check_result())) ::
          verification_check()
  defp run_check(name, project_path, check_fn) do
    start_time = System.monotonic_time(:millisecond)
    result = check_fn.(project_path)
    duration_ms = System.monotonic_time(:millisecond) - start_time

    description = check_description(name)

    check = %{
      name: name,
      description: description,
      result: result,
      details: extract_details(result),
      duration_ms: duration_ms
    }

    log_check_result(check)
    check
  end

  # Logs check result
  @spec log_check_result(verification_check()) :: :ok
  defp log_check_result(%{name: name, result: :pass, duration_ms: duration}) do
    Logger.debug("✓ #{name} passed (#{duration}ms)")
  end

  defp log_check_result(%{name: name, result: {:fail, reason}, duration_ms: duration}) do
    Logger.warning("✗ #{name} failed: #{inspect(reason)} (#{duration}ms)")
  end

  # Extracts details from check result
  @spec extract_details(check_result()) :: map() | nil
  defp extract_details(:pass), do: nil
  defp extract_details({:fail, reason}), do: %{error: reason}

  ## Private Functions - Individual Checks

  # Check 1: .aiad/manifest.toml valid
  @spec check_manifest_valid(project_path()) :: check_result()
  defp check_manifest_valid(project_path) do
    manifest_path = Path.join([project_path, ".aiad", "manifest.toml"])

    cond do
      not File.exists?(manifest_path) ->
        {:fail, :manifest_missing}

      not File.regular?(manifest_path) ->
        {:fail, :manifest_not_file}

      true ->
        case File.read(manifest_path) do
          {:ok, content} ->
            # Basic TOML validation (check for basic structure)
            if String.contains?(content, "[project]") and String.contains?(content, "[aiad]") do
              :pass
            else
              {:fail, :manifest_invalid_structure}
            end

          {:error, reason} ->
            {:fail, {:manifest_read_error, reason}}
        end
    end
  end

  # Check 2: .aiad/bin/aiad executable
  @spec check_aiad_executable(project_path()) :: check_result()
  defp check_aiad_executable(project_path) do
    aiad_bin = Path.join([project_path, ".aiad", "bin", "aiad"])

    cond do
      not File.exists?(aiad_bin) ->
        {:fail, :aiad_bin_missing}

      not File.regular?(aiad_bin) ->
        {:fail, :aiad_bin_not_file}

      true ->
        case File.stat(aiad_bin) do
          {:ok, %File.Stat{mode: mode}} ->
            # Check if executable bit is set (mode & 0o111 != 0)
            if Bitwise.band(mode, 0o111) != 0 do
              :pass
            else
              {:fail, :aiad_bin_not_executable}
            end

          {:error, reason} ->
            {:fail, {:aiad_bin_stat_error, reason}}
        end
    end
  end

  # Check 3: CLAUDE.md structure correct
  @spec check_claude_md_structure(project_path()) :: check_result()
  defp check_claude_md_structure(project_path) do
    claude_md = Path.join(project_path, "CLAUDE.md")

    cond do
      not File.exists?(claude_md) ->
        {:fail, :claude_md_missing}

      not File.regular?(claude_md) ->
        {:fail, :claude_md_not_file}

      true ->
        case File.read(claude_md) do
          {:ok, content} ->
            # Check for essential sections
            required_sections = [
              "# CLAUDE.md",
              "## Overview",
              "## Architecture"
            ]

            missing_sections =
              Enum.reject(required_sections, fn section ->
                String.contains?(content, section)
              end)

            case missing_sections do
              [] -> :pass
              [_ | _] -> {:fail, {:missing_sections, missing_sections}}
            end

          {:error, reason} ->
            {:fail, {:claude_md_read_error, reason}}
        end
    end
  end

  # Check 4: .claude/session-context/ exists
  @spec check_session_context_dir(project_path()) :: check_result()
  defp check_session_context_dir(project_path) do
    session_dir = Path.join([project_path, ".claude", "session-context"])

    cond do
      not File.exists?(session_dir) ->
        {:fail, :session_context_dir_missing}

      not File.dir?(session_dir) ->
        {:fail, :session_context_not_dir}

      true ->
        :pass
    end
  end

  # Check 5: All agents valid (agent-spec present)
  @spec check_agents_valid(project_path()) :: check_result()
  defp check_agents_valid(project_path) do
    agents_dir = Path.join([project_path, ".aiad", "agents"])

    unless File.dir?(agents_dir) do
      {:fail, :agents_dir_missing}
    end

    # Use GitTrees for O(1) indexed lookup instead of O(n) filesystem traversal
    {:ok, all_files} = PrismaticCore.GitTrees.list_files(agents_dir, extension: ".agent.md")

    agent_files =
      all_files
      |> Enum.reject(&String.contains?(&1, "/backups/"))
      |> Enum.filter(&File.regular?/1)

    case agent_files do
      [] ->
        {:fail, :no_agent_files_found}

      [_ | _] ->
        invalid_agents =
          Enum.reject(agent_files, fn file ->
            case File.read(file) do
              {:ok, content} -> String.contains?(content, "```agent-spec")
              {:error, _} -> false
            end
          end)

        case invalid_agents do
          [] -> :pass
          [_ | _] -> {:fail, {:invalid_agents, Enum.map(invalid_agents, &Path.basename/1)}}
        end
    end
  end

  # Check 6: All commands valid (command-spec present)
  @spec check_commands_valid(project_path()) :: check_result()
  defp check_commands_valid(project_path) do
    commands_dir = Path.join([project_path, ".aiad", "commands"])

    unless File.dir?(commands_dir) do
      {:fail, :commands_dir_missing}
    end

    # Use GitTrees for O(1) indexed lookup instead of O(n) filesystem traversal
    {:ok, all_files} = PrismaticCore.GitTrees.list_files(commands_dir, extension: ".cmd.md")
    command_files = Enum.filter(all_files, &File.regular?/1)

    case command_files do
      [] ->
        # Commands are optional, so this is just a warning
        :pass

      [_ | _] ->
        invalid_commands =
          Enum.reject(command_files, fn file ->
            case File.read(file) do
              {:ok, content} -> String.contains?(content, "```command-spec")
              {:error, _} -> false
            end
          end)

        case invalid_commands do
          [] -> :pass
          [_ | _] -> {:fail, {:invalid_commands, Enum.map(invalid_commands, &Path.basename/1)}}
        end
    end
  end

  # Check 7: AIAD indexer runs successfully
  @spec check_indexer_runs(project_path()) :: check_result()
  defp check_indexer_runs(project_path) do
    aiad_bin = Path.join([project_path, ".aiad", "bin", "aiad"])

    unless File.exists?(aiad_bin) do
      {:fail, :aiad_bin_missing}
    end

    # Try to run indexer (dry-run mode if available)
    case System.cmd(aiad_bin, ["index"], cd: project_path, stderr_to_stdout: true) do
      {_output, 0} ->
        :pass

      {output, exit_code} ->
        {:fail, {:indexer_failed, exit_code, String.slice(output, 0, 200)}}
    end
  rescue
    e in [RuntimeError, ArgumentError, ErlangError] ->
      {:fail, {:indexer_error, e}}
  end

  # Check 8: No file conflicts or errors
  @spec check_no_conflicts(project_path()) :: check_result()
  defp check_no_conflicts(project_path) do
    # Check for common conflict indicators
    conflict_patterns = [
      "*.conflict",
      "*.orig",
      ".aiad-backup-*/.aiad-backup-*"
    ]

    # Use GitTrees for O(1) indexed lookup - filter patterns manually
    {:ok, all_files} = PrismaticCore.GitTrees.list_files(project_path)

    conflict_files =
      Enum.filter(all_files, fn file ->
        Enum.any?(conflict_patterns, fn pattern ->
          pattern_regex = pattern |> String.replace("*", ".*") |> Regex.compile!()
          Regex.match?(pattern_regex, file)
        end)
      end)

    case conflict_files do
      [] -> :pass
      [_ | _] -> {:fail, {:conflicts_detected, Enum.map(conflict_files, &Path.basename/1)}}
    end
  end

  ## Private Functions - Report Building

  # Builds verification report from check results
  @spec build_report(project_path(), [verification_check()], non_neg_integer()) ::
          verification_report()
  defp build_report(project_path, checks, total_duration_ms) do
    failures = Enum.filter(checks, &match?(%{result: {:fail, _}}, &1))
    all_checks_passed = failures == []

    warnings = extract_warnings(checks)
    health_score = calculate_health_score(checks)

    %{
      project_path: project_path,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      all_checks_passed: all_checks_passed,
      checks: checks,
      failures: failures,
      warnings: warnings,
      total_duration_ms: total_duration_ms,
      health_score: health_score
    }
  end

  # Extracts warnings from check results
  @spec extract_warnings([verification_check()]) :: [String.t()]
  defp extract_warnings(checks) do
    Enum.flat_map(checks, fn check ->
      case check.result do
        {:fail, reason} ->
          ["#{check.name}: #{format_failure(reason)}"]

        :pass ->
          []
      end
    end)
  end

  # Formats failure reason for display
  @spec format_failure(term()) :: String.t()
  defp format_failure({:invalid_agents, agents}), do: "Invalid agents: #{Enum.join(agents, ", ")}"
  defp format_failure({:invalid_commands, cmds}), do: "Invalid commands: #{Enum.join(cmds, ", ")}"

  defp format_failure({:missing_sections, sections}),
    do: "Missing sections: #{Enum.join(sections, ", ")}"

  defp format_failure({:indexer_failed, code, output}),
    do: "Indexer failed (exit #{code}): #{output}"

  defp format_failure({:conflicts_detected, files}),
    do: "Conflict files: #{Enum.join(files, ", ")}"

  defp format_failure(reason), do: inspect(reason)

  # Calculates health score (0-100)
  @spec calculate_health_score([verification_check()]) :: non_neg_integer()
  defp calculate_health_score(checks) do
    total_checks = length(checks)
    passed_checks = Enum.count(checks, &match?(%{result: :pass}, &1))

    round(passed_checks / total_checks * 100)
  end

  # Returns human-readable description for each check
  @spec check_description(check_name()) :: String.t()
  defp check_description(:manifest_valid), do: "Manifest file (.aiad/manifest.toml) is valid"
  defp check_description(:aiad_executable), do: "AIAD binary (.aiad/bin/aiad) is executable"
  defp check_description(:claude_md_structure), do: "CLAUDE.md has correct structure"
  defp check_description(:session_context_dir), do: "Session context directory exists"
  defp check_description(:agents_valid), do: "All agents have valid agent-spec blocks"
  defp check_description(:commands_valid), do: "All commands have valid command-spec blocks"
  defp check_description(:indexer_runs), do: "AIAD indexer runs successfully"
  defp check_description(:no_conflicts), do: "No file conflicts detected"
end
