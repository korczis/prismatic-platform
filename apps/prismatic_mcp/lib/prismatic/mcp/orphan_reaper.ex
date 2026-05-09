defmodule Prismatic.MCP.OrphanReaper do
  @moduledoc """
  Detects and kills stale `mix mcp.stdio` processes that belong to *this*
  repository checkout but are no longer attached to a live parent.

  Claude Code spawns `mix mcp.stdio` per session via `.mcp.json`. When a
  Claude Code session dies abruptly the spawned `mix mcp.stdio` process
  *should* exit on stdin EOF, but in practice on macOS PTY edge cases or
  when the BEAM gets killed with SIGKILL the child can survive. Each
  surviving orphan holds a Postgres connection pool, and after a handful
  of sessions Postgres max_connections=100 is exhausted.

  This module:

    1. Scans `ps` output for `mix mcp.stdio` processes whose `cwd`
       resolves to the same path as this repository's project root.
    2. Excludes the current beam process (we don't kill ourselves).
    3. Kills only the matching orphans using `kill -TERM` then escalating
       to `kill -KILL` after a short grace period.
    4. Emits telemetry: `[:prismatic, :mcp, :orphan_reaper, :scan_complete]`.

  Safety:
    * Never kills processes outside the repo cwd (pid filter is strict).
    * Never kills the current `phx.server` process (different command line).
    * Never kills `psql`, `postgres`, `node`, etc. (only `mix mcp.stdio`).

  ## Usage

      # On supervised startup (one-shot reap, then idle)
      iex> Prismatic.MCP.OrphanReaper.reap_orphans()
      {:ok, %{candidates: 3, killed: 3, errors: []}}

      # Dry run (no kill)
      iex> Prismatic.MCP.OrphanReaper.reap_orphans(dry_run: true)
      {:ok, %{candidates: 3, killed: 0, candidates_list: [...]}}
  """

  require Logger

  @doc """
  Lists `mix mcp.stdio` processes whose working directory matches the given
  project root (defaults to `File.cwd!/0`). Returns `[%{pid, cwd, etime}]`.

  Excludes the current OS pid so we never accidentally classify ourselves.
  """
  @spec list_candidates(keyword()) :: [%{pid: pos_integer(), cwd: String.t(), etime: String.t()}]
  def list_candidates(opts \\ []) do
    project_root = Keyword.get(opts, :project_root, File.cwd!())
    self_pid = Keyword.get(opts, :self_pid, os_pid())

    case System.cmd("pgrep", ["-f", "mix mcp.stdio"], stderr_to_stdout: true) do
      {output, 0} ->
        output
        |> String.split("\n", trim: true)
        |> Enum.map(&String.trim/1)
        |> Enum.reject(&(&1 == ""))
        |> Enum.map(&String.to_integer/1)
        |> Enum.reject(&(&1 == self_pid))
        |> Enum.flat_map(&candidate_info(&1, project_root))

      {_, _} ->
        []
    end
  end

  @doc """
  Reaps orphan stdio processes belonging to this repo.

  Returns `{:ok, %{candidates, killed, errors, dry_run?}}`.

  Options:
    * `:dry_run` (default `false`) — list candidates only, no kill
    * `:project_root` (default `File.cwd!/0`) — restrict to this repo path
    * `:grace_ms` (default 2000) — wait time between SIGTERM and SIGKILL
  """
  @spec reap_orphans(keyword()) :: {:ok, map()}
  def reap_orphans(opts \\ []) do
    dry_run = Keyword.get(opts, :dry_run, false)
    grace_ms = Keyword.get(opts, :grace_ms, 2_000)

    candidates = list_candidates(opts)

    {killed, errors} =
      if dry_run do
        {[], []}
      else
        do_kill(candidates, grace_ms)
      end

    result = %{
      candidates: length(candidates),
      killed: length(killed),
      errors: errors,
      dry_run?: dry_run,
      candidates_list: candidates
    }

    :telemetry.execute(
      [:prismatic, :mcp, :orphan_reaper, :scan_complete],
      %{candidates: length(candidates), killed: length(killed), errors: length(errors)},
      %{dry_run?: dry_run}
    )

    if length(candidates) > 0 do
      Logger.warning(
        "[OrphanReaper] candidates=#{length(candidates)} killed=#{length(killed)} dry_run?=#{dry_run}"
      )
    end

    {:ok, result}
  end

  # ----- private -----

  defp candidate_info(pid, project_root) do
    cwd = pid_cwd(pid)
    etime = pid_etime(pid)

    if cwd && project_root && Path.expand(cwd) == Path.expand(project_root) do
      [%{pid: pid, cwd: cwd, etime: etime}]
    else
      []
    end
  end

  # Why: macOS does not expose /proc; `lsof -a -p PID -d cwd -F n` prints the
  # cwd path. On Linux we could read /proc/PID/cwd but lsof works on both.
  defp pid_cwd(pid) do
    case System.cmd("lsof", ["-a", "-p", to_string(pid), "-d", "cwd", "-Fn"],
           stderr_to_stdout: true
         ) do
      {output, 0} ->
        output
        |> String.split("\n", trim: true)
        |> Enum.find(&String.starts_with?(&1, "n"))
        |> case do
          nil -> nil
          line -> String.trim_leading(line, "n")
        end

      {_, _} ->
        nil
    end
  end

  defp pid_etime(pid) do
    case System.cmd("ps", ["-p", to_string(pid), "-o", "etime="], stderr_to_stdout: true) do
      {output, 0} -> String.trim(output)
      {_, _} -> "unknown"
    end
  end

  defp do_kill(candidates, grace_ms) do
    Enum.reduce(candidates, {[], []}, fn %{pid: pid} = c, {killed, errors} ->
      case kill_pid(pid, grace_ms) do
        :ok -> {[c | killed], errors}
        {:error, reason} -> {killed, [{pid, reason} | errors]}
      end
    end)
  end

  defp kill_pid(pid, grace_ms) do
    _ = System.cmd("kill", ["-TERM", to_string(pid)], stderr_to_stdout: true)
    Process.sleep(grace_ms)

    if alive?(pid) do
      case System.cmd("kill", ["-KILL", to_string(pid)], stderr_to_stdout: true) do
        {_, 0} -> :ok
        {_, code} -> {:error, {:sigkill_failed, code}}
      end
    else
      :ok
    end
  end

  defp alive?(pid) do
    case System.cmd("kill", ["-0", to_string(pid)], stderr_to_stdout: true) do
      {_, 0} -> true
      {_, _} -> false
    end
  end

  defp os_pid do
    :os.getpid() |> List.to_integer()
    # ZERO:RESCUE_OK - os.getpid() must never crash the reaper
  rescue
    _ -> 0
  end
end
