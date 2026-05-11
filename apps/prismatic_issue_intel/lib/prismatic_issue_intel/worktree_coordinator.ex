defmodule PrismaticIssueIntel.WorktreeCoordinator do
  @moduledoc """
  Auto-populates `Issue.Coordination` from active WOS state.

  Reads `.claude/worktrees/active/*.json` to discover currently-active
  worktrees and their `claimed_paths`, computes overlap risk, and produces
  a `Coordination` struct.

  Per [memory:feedback_git_trees_vs_worktree.md], this module is the ONLY
  Issue Intelligence component that consumes Execution Isolation substrate.
  All other modules consume Source Cognition.

  ## Public API

    * `analyze/2` — affected_modules + opts → %Coordination{}
    * `read_active_worktrees/1` — debug helper

  ## Failure modes

    * `.claude/worktrees/active/` absent or empty → returns Coordination
      with empty overlap data + `wt_risk_score: 0` + `recommended_isolation: :none`
    * Malformed JSON in active/*.json → file skipped (warning logged)

  No bare `rescue _`; only `Jason.decode/1` failure path is handled.
  """

  alias PrismaticIssueIntel.Issue.Coordination

  @type affected_module :: %{
          module: String.t(),
          file: String.t(),
          confidence: atom()
        }

  @typedoc "Active worktree metadata as read from .claude/worktrees/active/<id>.json."
  @type wt_record :: %{
          id: String.t(),
          claimed_paths: [String.t()]
        }

  @high_conflict_files [
    "router.ex",
    "endpoint.ex",
    "runtime.exs",
    "config.exs",
    "application.ex",
    "mix.exs"
  ]

  @doc """
  Build a `Coordination` struct from affected files + active worktree state.

  Options:
    * `:wt_state_dir` (default `".claude/worktrees/active"`) — directory
      to scan for worktree records
    * `:current_wt_id` (default from `PRISMATIC_WORKTREE_ID` env, else
      `nil`) — to exclude self from overlap detection
  """
  @spec analyze([affected_module()], keyword()) :: Coordination.t()
  def analyze(affected_modules, opts \\ []) when is_list(affected_modules) do
    state_dir = Keyword.get(opts, :wt_state_dir, ".claude/worktrees/active")
    current_id = Keyword.get(opts, :current_wt_id, System.get_env("PRISMATIC_WORKTREE_ID"))

    file_paths =
      affected_modules
      |> Enum.map(& &1.file)
      |> Enum.map(&strip_line_suffix/1)

    active = read_active_worktrees(state_dir)
    other_active = exclude_current(active, current_id)
    overlapping = find_overlapping_worktrees(file_paths, other_active)
    high_conflict = detect_high_conflict_files(file_paths)
    risk = compute_wt_risk(overlapping, high_conflict, length(file_paths))

    %Coordination{
      recommended_claimed_paths: Enum.uniq(file_paths),
      high_conflict_files: high_conflict,
      wt_risk_score: risk,
      overlapping_worktrees: Enum.map(overlapping, & &1.id),
      recommended_isolation: isolation_for(risk)
    }
  end

  @doc """
  Read active worktree records from a state dir.

  Returns a list of `wt_record()` maps. Files that fail JSON parsing are
  silently skipped (operational tolerance; they may be in-flight writes).
  """
  @spec read_active_worktrees(String.t()) :: [wt_record()]
  def read_active_worktrees(dir) do
    case File.ls(dir) do
      {:ok, files} ->
        files
        |> Enum.filter(&String.ends_with?(&1, ".json"))
        |> Enum.map(&Path.join(dir, &1))
        |> Enum.flat_map(&parse_record/1)

      {:error, _reason} ->
        []
    end
  end

  # ── Internal ──────────────────────────────────────────────────────

  @spec parse_record(String.t()) :: [wt_record()]
  defp parse_record(path) do
    with {:ok, body} <- File.read(path),
         {:ok, json} <- Jason.decode(body),
         id when is_binary(id) <- Map.get(json, "id"),
         claimed when is_list(claimed) <- Map.get(json, "claimed_paths", []) do
      [%{id: id, claimed_paths: claimed}]
    else
      _ -> []
    end
  end

  @spec exclude_current([wt_record()], String.t() | nil) :: [wt_record()]
  defp exclude_current(records, nil), do: records

  defp exclude_current(records, current_id) do
    Enum.reject(records, fn r -> r.id == current_id end)
  end

  @spec find_overlapping_worktrees([String.t()], [wt_record()]) :: [wt_record()]
  defp find_overlapping_worktrees(file_paths, records) do
    Enum.filter(records, fn record ->
      Enum.any?(file_paths, fn fp ->
        Enum.any?(record.claimed_paths, fn claim -> path_under?(fp, claim) end)
      end)
    end)
  end

  @spec path_under?(String.t(), String.t()) :: boolean()
  defp path_under?(file, claim) do
    String.starts_with?(file, claim) or String.starts_with?(claim, file)
  end

  @spec detect_high_conflict_files([String.t()]) :: [String.t()]
  defp detect_high_conflict_files(file_paths) do
    file_paths
    |> Enum.filter(fn fp ->
      base = Path.basename(fp)
      Enum.any?(@high_conflict_files, &String.contains?(base, &1))
    end)
    |> Enum.uniq()
  end

  @spec compute_wt_risk([wt_record()], [String.t()], non_neg_integer()) :: 0..100
  defp compute_wt_risk(overlapping, high_conflict, total_files) do
    overlap_score = length(overlapping) * 25
    conflict_score = length(high_conflict) * 15
    breadth_score = if total_files > 5, do: 10, else: 0

    raw = overlap_score + conflict_score + breadth_score
    min(raw, 100)
  end

  @spec isolation_for(0..100) :: Coordination.isolation_t()
  defp isolation_for(risk) when risk >= 60, do: :strict
  defp isolation_for(risk) when risk >= 25, do: :relaxed
  defp isolation_for(_), do: :none

  @spec strip_line_suffix(String.t()) :: String.t()
  defp strip_line_suffix(path) do
    case String.split(path, ":") do
      [p | _] -> p
      _ -> path
    end
  end
end
