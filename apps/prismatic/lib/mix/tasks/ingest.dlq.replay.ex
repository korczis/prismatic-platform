defmodule Mix.Tasks.Ingest.Dlq.Replay do
  @shortdoc "Replays a dead-letter-queue envelope back into ingest_outbox"

  @moduledoc """
  Replay an envelope from `ingest_outbox_dlq` back into `ingest_outbox` for
  another fan-out attempt. The DLQ row is deleted and a fresh outbox row is
  inserted with `retry_count = 0`, atomically via `Ecto.Multi`.

  Use this after the Dispatcher has moved a poisoned envelope to the DLQ
  and you have either (a) fixed the handler bug that was failing, or (b)
  confirmed the fix is live and want to re-exercise the envelope.

  ## Usage

      mix ingest.dlq.replay --id 42            # replay DLQ row 42
      mix ingest.dlq.replay --id 42 --dry-run  # show plan, don't apply

  ## Options

    * `--id`       — required; the `ingest_outbox_dlq.id` to replay.
    * `--dry-run`  — show what would happen, don't write anything.

  ## Exit codes

    * `0` — replay succeeded (or dry-run completed).
    * `1` — row not found, already abandoned, or a DB error.

  ## See also

    * `mix ingest.dlq.abandon` — mark a DLQ row permanently unrecoverable.
    * `docs/executive/CONSISTENCY_MODEL.md` §5.5 and §6 — the operational
      contract this task implements.
  """

  use Mix.Task

  alias PrismaticCore.Ingest.Dlq
  alias PrismaticCore.Ingest.Dlq.Record

  @impl Mix.Task
  def run(args) do
    Mix.Task.run("app.start")

    {opts, _} =
      OptionParser.parse!(args,
        strict: [
          id: :integer,
          dry_run: :boolean
        ]
      )

    case Keyword.fetch(opts, :id) do
      {:ok, id} -> run_replay(id, Keyword.get(opts, :dry_run, false))
      :error -> usage_error("--id <N> is required")
    end
  end

  defp run_replay(id, true = _dry_run) do
    repo = repo()

    case repo.get(Record, id) do
      nil ->
        Mix.shell().error("[ingest.dlq.replay] dlq row ##{id} not found")
        Mix.raise("ingest.dlq.replay: aborted")

      %Record{abandoned_at: %DateTime{}} = record ->
        Mix.shell().error(
          "[ingest.dlq.replay] dlq row ##{id} is ABANDONED (by #{record.abandon_actor} — " <>
            "#{record.abandon_reason}); abandoned rows are not replayable"
        )

        Mix.raise("ingest.dlq.replay: aborted")

      %Record{} = record ->
        Mix.shell().info("[ingest.dlq.replay] dry-run: would replay dlq ##{id}")
        Mix.shell().info("  envelope_id = #{record.envelope_id}")
        Mix.shell().info("  domain      = #{record.domain}")
        Mix.shell().info("  kind        = #{record.kind}")
        Mix.shell().info("  original_outbox_id = #{record.original_outbox_id}")
        Mix.shell().info("  dlq_reason  = #{record.dlq_reason}")
        Mix.shell().info("[ingest.dlq.replay] re-run without --dry-run to apply")
    end
  end

  defp run_replay(id, false = _dry_run) do
    case Dlq.replay(id, repo: repo()) do
      {:ok, outbox_row} ->
        Mix.shell().info(
          "[ingest.dlq.replay] replayed dlq ##{id} → outbox ##{outbox_row.id} " <>
            "(envelope=#{outbox_row.envelope_id}, domain=#{outbox_row.domain}, " <>
            "retry_count=0)"
        )

      {:error, :not_found} ->
        Mix.shell().error("[ingest.dlq.replay] dlq row ##{id} not found")
        Mix.raise("ingest.dlq.replay: aborted")

      {:error, :abandoned} ->
        Mix.shell().error(
          "[ingest.dlq.replay] dlq row ##{id} is ABANDONED; use a direct DB " <>
            "intervention if you really mean to revive it"
        )

        Mix.raise("ingest.dlq.replay: aborted")

      {:error, reason} ->
        Mix.shell().error("[ingest.dlq.replay] replay failed: #{inspect(reason)}")
        Mix.raise("ingest.dlq.replay: aborted")
    end
  end

  defp usage_error(message) do
    Mix.shell().error("[ingest.dlq.replay] #{message}")
    Mix.shell().error("Usage: mix ingest.dlq.replay --id <N> [--dry-run]")
    Mix.raise("ingest.dlq.replay: invalid arguments")
  end

  defp repo do
    Application.get_env(:prismatic_core, :repo, Prismatic.Repo)
  end
end
