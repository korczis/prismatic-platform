defmodule Mix.Tasks.Dd.Reconciliation.BackfillTraceId do
  @shortdoc "Backfills trace_id on dd_reconciliation_reports from the latest envelope per case"

  @moduledoc """
  Convergence backfill (2026-04-09).

  The migration `20260409180000_extend_dd_reconciliation_reports` added a
  nullable `trace_id` column. Existing rows have NULL. This task fills
  them in by joining each reconciliation against the most recent
  `dd_decision_envelopes` row for the same `case_id`.

  ## Strategy

  This is the same lookup logic that `DecisionEngine.reconcile/1` now
  uses at write time: take the latest envelope by `inserted_at` and copy
  its `trace_id`. The implementation is intentionally simple — one
  query per case (not one per reconciliation), bounded by the number of
  distinct cases that have NULL trace_ids.

  ## Usage

      mix dd.reconciliation.backfill_trace_id              # default: dry-run
      mix dd.reconciliation.backfill_trace_id --commit     # actually write
      mix dd.reconciliation.backfill_trace_id --commit --limit 500

  ## Idempotency

  Running with `--commit` repeatedly is safe — only rows where
  `trace_id IS NULL` are touched on each pass.
  """

  use Mix.Task

  import Ecto.Query

  alias PrismaticDd.Schemas.{DecisionEnvelopeRecord, ReconciliationReportRecord}

  @impl Mix.Task
  def run(args) do
    {opts, _, _} =
      OptionParser.parse(args, switches: [commit: :boolean, limit: :integer])

    commit? = Keyword.get(opts, :commit, false)
    limit = Keyword.get(opts, :limit, 10_000)

    Mix.Task.run("app.start")

    repo = Application.get_env(:prismatic_dd, :repo, Prismatic.Repo)

    case_ids =
      repo.all(
        from(r in ReconciliationReportRecord,
          where: is_nil(r.trace_id),
          distinct: r.case_id,
          select: r.case_id,
          limit: ^limit
        )
      )

    Mix.shell().info("[backfill] Found #{length(case_ids)} cases needing trace_id backfill")

    {filled, skipped} =
      Enum.reduce(case_ids, {0, 0}, fn case_id, {ok, skip} ->
        case latest_trace_id_for(repo, case_id) do
          nil ->
            {ok, skip + 1}

          trace_id ->
            backfill_case(repo, case_id, trace_id, commit?, {ok, skip})
        end
      end)

    Mix.shell().info(
      "[backfill] #{if commit?, do: "Updated", else: "Would update"} #{filled} rows " <>
        "(#{skipped} cases had no envelope)"
    )

    if not commit? and not Enum.empty?(case_ids) do
      Mix.shell().info("[backfill] Re-run with --commit to apply.")
    end
  end

  defp backfill_case(repo, case_id, trace_id, true = _commit?, {ok, skip}) do
    {count, _} =
      repo.update_all(
        from(r in ReconciliationReportRecord,
          where: r.case_id == ^case_id and is_nil(r.trace_id)
        ),
        set: [trace_id: trace_id]
      )

    {ok + count, skip}
  end

  defp backfill_case(_repo, case_id, trace_id, false = _commit?, {ok, skip}) do
    Mix.shell().info("  [dry-run] case=#{case_id} -> trace=#{trace_id}")
    {ok + 1, skip}
  end

  defp latest_trace_id_for(repo, case_id) do
    repo.one(
      from(env in DecisionEnvelopeRecord,
        where: env.case_id == ^case_id,
        order_by: [desc: env.inserted_at],
        limit: 1,
        select: env.trace_id
      )
    )
  end
end
