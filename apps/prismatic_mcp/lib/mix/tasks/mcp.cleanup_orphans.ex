defmodule Mix.Tasks.Mcp.CleanupOrphans do
  @moduledoc """
  Detects and (optionally) kills stale `mix mcp.stdio` processes belonging
  to this repository.

  ## Usage

      mix mcp.cleanup_orphans              # dry-run (default), reports candidates
      mix mcp.cleanup_orphans --dry-run    # explicit dry-run
      mix mcp.cleanup_orphans --kill       # actually kill candidates
      mix mcp.cleanup_orphans --kill --grace-ms 5000

  ## Why

  Claude Code spawns `mix mcp.stdio` per session. When a Claude Code session
  dies abruptly the spawned process can survive (PTY edge case). Each orphan
  holds a Postgres connection pool, and after a few sessions Postgres
  max_connections=100 is exhausted — manifesting as 60s+ HTTP timeouts on
  routes that need a DB connection.

  Default behavior is dry-run for safety; pass `--kill` to actually reap.
  Only processes whose `cwd` matches this repository are touched — never
  unrelated BEAM processes elsewhere on the machine.
  """

  use Mix.Task
  require Logger

  @shortdoc "List or kill stale mix mcp.stdio orphan processes"

  @switches [
    dry_run: :boolean,
    kill: :boolean,
    grace_ms: :integer,
    project_root: :string,
    json: :boolean
  ]

  @impl Mix.Task
  def run(args) do
    {opts, _argv, _invalid} = OptionParser.parse(args, switches: @switches)

    # `--kill` overrides default `--dry-run`. Without `--kill`, treat as dry-run.
    dry_run? = not Keyword.get(opts, :kill, false)

    reaper_opts =
      [
        dry_run: dry_run?,
        grace_ms: Keyword.get(opts, :grace_ms, 2_000)
      ]
      |> maybe_put(:project_root, Keyword.get(opts, :project_root))

    Mix.shell().info(banner(dry_run?))

    {:ok, result} = Prismatic.MCP.OrphanReaper.reap_orphans(reaper_opts)

    if Keyword.get(opts, :json, false) do
      Mix.shell().info(Jason.encode!(result, pretty: true))
    else
      print_human(result, dry_run?)
    end

    if not dry_run? and result.errors != [] do
      Mix.raise("Failed to kill #{length(result.errors)} processes: #{inspect(result.errors)}")
    end

    :ok
  end

  defp maybe_put(kw, _key, nil), do: kw
  defp maybe_put(kw, key, value), do: Keyword.put(kw, key, value)

  defp banner(true), do: "[mcp.cleanup_orphans] DRY-RUN — pass --kill to actually reap"
  defp banner(false), do: "[mcp.cleanup_orphans] LIVE — killing matching orphans"

  defp print_human(%{candidates: 0}, _dry_run?) do
    Mix.shell().info("No orphan mix mcp.stdio processes found for this repo. ✅")
  end

  defp print_human(%{candidates_list: list, killed: killed, errors: errors}, dry_run?) do
    Mix.shell().info("Candidates (#{length(list)}):")

    Enum.each(list, fn %{pid: pid, cwd: cwd, etime: etime} ->
      Mix.shell().info("  pid=#{pid}  etime=#{etime}  cwd=#{cwd}")
    end)

    cond do
      dry_run? ->
        Mix.shell().info("\nDry-run only. Pass --kill to terminate these.")

      errors == [] ->
        Mix.shell().info("\nKilled: #{killed} ✅")

      true ->
        Mix.shell().info("\nKilled: #{killed}, errors: #{length(errors)}")

        Enum.each(errors, fn {pid, reason} ->
          Mix.shell().error("  pid=#{pid}  reason=#{inspect(reason)}")
        end)
    end
  end
end
