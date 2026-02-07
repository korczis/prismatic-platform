defmodule AppAiDrift.Jobs.TTLCleanup do
  @moduledoc """
  Background job for cleaning up events older than TTL.

  Runs daily to delete events older than 90 days to prevent database bloat.
  Also manages cleanup of related detection and risk score records.
  """

  use Oban.Worker,
    queue: :maintenance,
    max_attempts: 3,
    priority: 2

  require Logger

  import Ecto.Query

  alias AppAiDrift.Repo
  alias AppAiDrift.Core.Event
  alias AppAiDrift.Core.DriftDetection
  alias AppAiDrift.Core.RiskScore

  @ttl_days 90
  @batch_size 5000

  @impl Oban.Worker
  def perform(%Oban.Job{} = job) do
    Logger.info("[TTLCleanup] Starting TTL cleanup job", job_id: job.id)

    cutoff_date = DateTime.utc_now() |> DateTime.add(-@ttl_days, :day)

    with {:ok, events_deleted} <- delete_old_events(cutoff_date),
         {:ok, detections_deleted} <- delete_old_detections(cutoff_date),
         {:ok, risk_scores_deleted} <- delete_old_risk_scores(cutoff_date) do
      Logger.info("[TTLCleanup] Cleanup completed successfully",
        events_deleted: events_deleted,
        detections_deleted: detections_deleted,
        risk_scores_deleted: risk_scores_deleted
      )

      # Track metrics
      :telemetry.execute(
        [:ai_drift, :jobs, :ttl_cleanup, :completed],
        %{
          events_deleted: events_deleted,
          detections_deleted: detections_deleted,
          risk_scores_deleted: risk_scores_deleted
        },
        %{job_id: job.id}
      )

      {:ok,
       %{
         events_deleted: events_deleted,
         detections_deleted: detections_deleted,
         risk_scores_deleted: risk_scores_deleted,
         cutoff_date: cutoff_date
       }}
    else
      {:error, reason} = error ->
        Logger.error("[TTLCleanup] Cleanup failed", reason: reason, job_id: job.id)

        :telemetry.execute(
          [:ai_drift, :jobs, :ttl_cleanup, :failed],
          %{count: 1},
          %{job_id: job.id, reason: reason}
        )

        error
    end
  end

  @doc """
  Delete events older than the cutoff date in batches.
  """
  def delete_old_events(cutoff_date) do
    try do
      deleted_count =
        Event
        |> where([e], e.timestamp < ^cutoff_date)
        |> select([e], e.id)
        |> limit(@batch_size)
        |> Repo.all()
        |> delete_in_batches()

      Logger.debug("[TTLCleanup] Deleted #{deleted_count} old events")
      {:ok, deleted_count}
    rescue
      error ->
        Logger.error("[TTLCleanup] Failed to delete old events", error: error)
        {:error, :event_deletion_failed}
    end
  end

  @doc """
  Delete detection records older than the cutoff date.
  """
  def delete_old_detections(cutoff_date) do
    try do
      {deleted_count, _} =
        DriftDetection
        |> where([d], d.detected_at < ^cutoff_date)
        |> Repo.delete_all()

      Logger.debug("[TTLCleanup] Deleted #{deleted_count} old detections")
      {:ok, deleted_count}
    rescue
      error ->
        Logger.error("[TTLCleanup] Failed to delete old detections", error: error)
        {:error, :detection_deletion_failed}
    end
  end

  @doc """
  Delete risk scores older than the cutoff date.
  """
  def delete_old_risk_scores(cutoff_date) do
    try do
      {deleted_count, _} =
        RiskScore
        |> where([r], r.calculated_at < ^cutoff_date)
        |> Repo.delete_all()

      Logger.debug("[TTLCleanup] Deleted #{deleted_count} old risk scores")
      {:ok, deleted_count}
    rescue
      error ->
        Logger.error("[TTLCleanup] Failed to delete old risk scores", error: error)
        {:error, :risk_score_deletion_failed}
    end
  end

  # Helper function to delete records in batches
  defp delete_in_batches([]), do: 0

  defp delete_in_batches(ids) do
    {count, _} =
      Event
      |> where([e], e.id in ^ids)
      |> Repo.delete_all()

    count + delete_next_batch(length(ids))
  end

  defp delete_next_batch(last_batch_size) when last_batch_size < @batch_size, do: 0

  defp delete_next_batch(_) do
    cutoff_date = DateTime.utc_now() |> DateTime.add(-@ttl_days, :day)

    next_batch =
      Event
      |> where([e], e.timestamp < ^cutoff_date)
      |> select([e], e.id)
      |> limit(@batch_size)
      |> Repo.all()

    delete_in_batches(next_batch)
  end

  @doc """
  Manually trigger TTL cleanup (for testing or immediate cleanup).
  """
  def cleanup_now(opts \\ []) do
    %{ttl_days: opts[:ttl_days] || @ttl_days}
    |> __MODULE__.new()
    |> Oban.insert()
  end

  @doc """
  Get statistics about data eligible for cleanup.
  """
  def cleanup_stats do
    cutoff_date = DateTime.utc_now() |> DateTime.add(-@ttl_days, :day)

    events_count =
      Event
      |> where([e], e.timestamp < ^cutoff_date)
      |> Repo.aggregate(:count, :id)

    detections_count =
      DriftDetection
      |> where([d], d.detected_at < ^cutoff_date)
      |> Repo.aggregate(:count, :id)

    risk_scores_count =
      RiskScore
      |> where([r], r.calculated_at < ^cutoff_date)
      |> Repo.aggregate(:count, :id)

    %{
      cutoff_date: cutoff_date,
      ttl_days: @ttl_days,
      eligible_for_deletion: %{
        events: events_count || 0,
        detections: detections_count || 0,
        risk_scores: risk_scores_count || 0
      }
    }
  end
end
