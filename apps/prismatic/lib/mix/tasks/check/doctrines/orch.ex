# TACH:EXEMPT - Enforcement infrastructure
defmodule Mix.Tasks.Check.Doctrines.Orch do
  @moduledoc """
  ORCH (Orchestration Fanout Contract) doctrine enforcement.

  Validates that AIAD slash commands declaring multi-agent orchestration
  intent contain the executable fanout directive block in their prompt body.

  Spec: `.aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md`
  Auto-fix: `mix aiad.commands.validate_orchestration --apply`

  Eligibility: a command file is subject to the contract when its metadata
  declares any of `agent:` / `agent_id:` / `agents:` / `primary_agents:` /
  `supporting_agents:` / `specialist_agents:` / `coordination:` /
  `orchestration:`, when `Task` appears in `allowed-tools:`, when the
  category is one of the orchestration-class categories, or when the
  command name is in the curated force-eligible set.

  Enforces presence of the canonical block delimited by
  `<!-- ORCHESTRATION_FANOUT:BEGIN/END -->`.
  """

  alias Mix.Tasks.Aiad.Commands.ValidateOrchestration
  alias Mix.Tasks.Check.Doctrines.Helpers

  @command_file_pattern ~r"^(\.aiad|\.claude)/commands/.*\.(cmd\.)?md$"

  @doc """
  Runs the orchestration fanout check.

  Returns `:ok` when all eligible command files carry the fanout
  directive; `{:violations, [violation()]}` otherwise.

  In `--changed` mode, only staged command files are scanned (fast path
  for pre-commit). Outside changed mode, the full `.aiad/commands/` and
  `.claude/commands/` trees are walked.
  """
  @spec check([String.t()], keyword()) :: Helpers.check_result()
  def check(files, opts) do
    target_files = select_targets(files, opts)

    case scan(target_files, opts) do
      {:ok, summary} ->
        if summary.violation_count == 0 do
          :ok
        else
          {:violations, build_violations(summary)}
        end

      {:skip, _reason} ->
        :ok
    end
  end

  defp select_targets(files, opts) do
    if opts[:changed] == true and files != [] do
      Enum.filter(files, &command_file?/1)
    else
      :full_scan
    end
  end

  defp command_file?(path), do: Regex.match?(@command_file_pattern, path)

  defp scan([], _opts), do: {:skip, :no_command_files_staged}

  defp scan(:full_scan, _opts) do
    summary = analyze_full_repo()
    {:ok, summary}
  end

  defp scan(files, _opts) when is_list(files) do
    summary = analyze_files(files)
    {:ok, summary}
  end

  defp analyze_full_repo do
    root = File.cwd!()

    aiad =
      Path.wildcard(Path.join([root, ".aiad/commands", "*.cmd.md"]))

    claude =
      Path.wildcard(Path.join([root, ".claude/commands", "*.md"]))

    (aiad ++ claude)
    |> Enum.reject(&symlink?/1)
    |> Enum.reject(&(Path.basename(&1) |> String.starts_with?("README")))
    |> analyze_paths(root)
  end

  defp analyze_files(rel_paths) do
    root = File.cwd!()

    rel_paths
    |> Enum.map(&Path.expand(&1, root))
    |> Enum.filter(&File.regular?/1)
    |> analyze_paths(root)
  end

  defp analyze_paths(paths, root) do
    results = Enum.map(paths, &analyze_one(&1, root))

    violations =
      Enum.filter(results, fn r ->
        r.eligible? and not r.has_fanout? and not r.empty_or_stub?
      end)

    %{
      total: length(results),
      violations: violations,
      violation_count: length(violations)
    }
  end

  defp symlink?(path) do
    case File.lstat(path) do
      {:ok, %File.Stat{type: :symlink}} -> true
      _ -> false
    end
  end

  defp analyze_one(path, root) do
    case File.read(path) do
      {:ok, content} ->
        meta = ValidateOrchestration.parse_metadata(content)
        relpath = Path.relative_to(path, root)
        cmd = command_name(path)

        eligible? =
          ValidateOrchestration.eligible?(meta) or
            cmd in force_eligible_commands()

        %{
          relpath: relpath,
          command: cmd,
          eligible?: eligible?,
          has_fanout?: ValidateOrchestration.has_fanout_block?(content),
          empty_or_stub?: byte_size(content) < 200
        }

      _ ->
        %{
          relpath: Path.relative_to(path, root),
          command: command_name(path),
          eligible?: false,
          has_fanout?: false,
          empty_or_stub?: true
        }
    end
  end

  defp command_name(path) do
    path
    |> Path.basename()
    |> String.replace_suffix(".cmd.md", "")
    |> String.replace_suffix(".md", "")
  end

  defp force_eligible_commands do
    ~w(orchestrate orchestrate-enhanced
       archer-supreme archer-supreme-dx
       auto auto-pro auto-ultimate
       autoevolve autoheal
       code fix test investigate deploy emergency
       evolve evolve-mycelialize
       quality-enforce seadf mcp agents)
  end

  defp build_violations(summary) do
    Enum.map(summary.violations, fn v ->
      %{
        file: v.relpath,
        line: nil,
        check: "fanout-block-present",
        message:
          "Command /#{v.command} declares orchestration intent but is missing the " <>
            "<!-- ORCHESTRATION_FANOUT:BEGIN/END --> block. " <>
            "Auto-fix: mix aiad.commands.validate_orchestration --apply",
        pillar: :orch
      }
    end)
  end
end
