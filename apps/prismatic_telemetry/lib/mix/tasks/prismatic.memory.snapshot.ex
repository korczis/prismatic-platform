defmodule Mix.Tasks.Prismatic.Memory.Snapshot do
  @shortdoc "Capture a BEAM memory snapshot (erlang.memory + top processes + ETS + ports + atoms)"

  @moduledoc """
  Capture a point-in-time BEAM memory snapshot for diagnostics.

  Walks the live runtime via `PrismaticTelemetry.Memory.snapshot/1` and
  prints a human-readable report. Optionally writes JSON to
  `tmp/memory/<timestamp>-snapshot.json` (gitignored).

  ## Usage

      mix prismatic.memory.snapshot                  # text report on stdout
      mix prismatic.memory.snapshot --json           # raw JSON on stdout
      mix prismatic.memory.snapshot --write          # text + JSON file under tmp/memory/
      mix prismatic.memory.snapshot --gc             # force global GC before snapshot
      mix prismatic.memory.snapshot --top-n 50       # show top 50 entries per category

  ## Options

    * `--json`     — print JSON instead of text (suppresses warning logs)
    * `--write`    — write a JSON snapshot to `tmp/memory/`
    * `--gc`       — call `:erlang.garbage_collect/1` on every process first
    * `--top-n N`  — number of top entries per ranking (default 25)
    * `--quiet`    — suppress threshold warning logs
  """

  use Mix.Task

  alias PrismaticTelemetry.Memory

  @impl Mix.Task
  @spec run([String.t()]) :: :ok
  def run(args) do
    {opts, _argv, _} =
      OptionParser.parse(args,
        strict: [
          json: :boolean,
          write: :boolean,
          gc: :boolean,
          quiet: :boolean,
          top_n: :integer
        ],
        aliases: [j: :json, w: :write, g: :gc, q: :quiet, n: :top_n]
      )

    Mix.Task.run("app.start")

    if opts[:gc] do
      gc_count = Memory.gc_all()
      unless opts[:json], do: Mix.shell().info("[memory] forced GC across #{gc_count} processes")
    end

    snap_opts = [
      top_n: opts[:top_n] || 25,
      emit_telemetry: true
    ]

    snap_opts =
      if opts[:quiet] do
        # Disable threshold warning logs by setting impossibly high thresholds
        Keyword.merge(snap_opts,
          process_memory_warn_bytes: 1_000_000_000_000,
          queue_warn_len: 100_000_000,
          ets_warn_bytes: 1_000_000_000_000,
          binary_warn_bytes: 1_000_000_000_000
        )
      else
        snap_opts
      end

    snap = Memory.snapshot(snap_opts)

    cond do
      opts[:json] ->
        snap
        |> Memory.to_json_safe()
        |> Jason.encode!(pretty: true)
        |> Mix.shell().info()

      true ->
        Mix.shell().info(IO.iodata_to_binary(Memory.format_text(snap)))
    end

    if opts[:write] do
      case Memory.write_json(snap) do
        {:ok, path} -> Mix.shell().info("[memory] snapshot written to #{path}")
        {:error, reason} -> Mix.shell().error("[memory] write failed: #{inspect(reason)}")
      end
    end

    :ok
  end
end
