defmodule Sparkline.Perimeter.Risk.AssessmentJob do
  @moduledoc """
  Oban background job for asynchronous risk assessments.

  Features:
  - Batch processing support
  - Priority queues
  - Automatic retries with exponential backoff
  - Result persistence
  - Webhook notifications
  """

  use Oban.Worker,
    queue: :risk_assessment,
    priority: 1,
    max_attempts: 3,
    tags: ["risk", "assessment"],
    unique: [period: 60, states: [:available, :scheduled, :executing, :retryable, :suspended]]

  require Logger
  import Ecto.Query

  alias Sparkline.Perimeter.Risk.Performance
  alias Sparkline.Perimeter.Risk.UnifiedScorer
  alias Sparkline.Repo

  @impl Oban.Worker
  def perform(%Oban.Job{
        args:
          %{
            "type" => "single",
            "domain" => domain
          } = args
      }) do
    Logger.info("Starting risk assessment for #{domain}")

    Performance.track(:background_assessment, %{type: :single}, fn ->
      # Perform assessment
      result = UnifiedScorer.calculate_risk(domain, use_cache: false)

      # Handle result
      case result do
        {:ok, assessment} ->
          # Store result
          store_assessment_result(domain, assessment, args)

          # Send notifications if configured
          maybe_send_notifications(domain, assessment, args)

          {:ok, assessment}

        {:error, reason} = error ->
          Logger.error("Risk assessment failed for #{domain}: #{inspect(reason)}")
          error
      end
    end)
  end

  @impl Oban.Worker
  def perform(%Oban.Job{
        args:
          %{
            "type" => "batch",
            "domains" => domains
          } = args
      })
      when is_list(domains) do
    Logger.info("Starting batch risk assessment for #{length(domains)} domains")

    Performance.track(:background_assessment, %{type: :batch, count: length(domains)}, fn ->
      # Process batch
      result = UnifiedScorer.batch_calculate_risk(domains, args["options"] || %{})

      case result do
        {:ok, %{successes: successes, failures: failures, success_rate: rate}} ->
          Logger.info(
            "Batch assessment complete: #{length(successes)} succeeded, #{length(failures)} failed (#{Float.round(rate * 100, 2)}% success rate)"
          )

          # Store results
          Enum.each(successes, fn {domain, assessment} ->
            store_assessment_result(domain, assessment, args)
          end)

          # Handle failures
          if failures != [] do
            schedule_retries(failures, args)
          end

          # Send batch notification
          maybe_send_batch_notification(successes, failures, args)

          {:ok, %{successes: length(successes), failures: length(failures), rate: rate}}

        {:error, reason} = error ->
          Logger.error("Batch assessment failed: #{inspect(reason)}")
          error
      end
    end)
  end

  @impl Oban.Worker
  def perform(%Oban.Job{
        args:
          %{
            "type" => "incremental",
            "domain" => domain,
            "updated_evidence" => evidence
          } = args
      }) do
    Logger.info("Starting incremental risk update for #{domain}")

    Performance.track(:incremental_assessment, fn ->
      result = UnifiedScorer.incremental_update(domain, evidence)

      case result do
        {:ok, assessment} ->
          store_assessment_result(domain, assessment, Map.put(args, "incremental", true))
          maybe_send_notifications(domain, assessment, args)
          {:ok, assessment}

        error ->
          error
      end
    end)
  end

  @impl Oban.Worker
  def perform(%Oban.Job{
        args:
          %{
            "type" => "monitoring",
            "domains" => domains,
            "schedule" => schedule
          } = args
      }) do
    Logger.info("Running scheduled monitoring for #{length(domains)} domains")

    # Process all domains
    results =
      Enum.map(domains, fn domain ->
        UnifiedScorer.calculate_risk(domain)
      end)

    # Compare with previous results
    changes = detect_changes(domains, results)

    if changes != [] do
      Logger.info("Detected #{length(changes)} risk score changes")
      notify_changes(changes, args)
    end

    # Schedule next monitoring run
    schedule_next_monitoring(domains, schedule, args)

    {:ok, %{monitored: length(domains), changes: length(changes)}}
  end

  # Public API for scheduling jobs

  @doc """
  Schedule a single domain risk assessment.

  ## Options
    - priority: 0-3 (0 highest)
    - webhook_url: URL for result notification
    - persist: Whether to save results to database
  """
  def schedule_assessment(domain, opts \\ %{}) do
    %{
      type: "single",
      domain: domain,
      scheduled_at: DateTime.utc_now(),
      options: opts
    }
    |> Oban.Job.new(
      queue: :risk_assessment,
      priority: Map.get(opts, :priority, 1),
      scheduled_at: opts[:scheduled_at] || DateTime.utc_now()
    )
    |> Oban.insert()
  end

  @doc """
  Schedule batch risk assessments.

  ## Options
    - batch_size: Number of domains per worker (default: 10)
    - priority: 0-3 (0 highest)
    - parallel: Use parallel processing
  """
  def schedule_batch_assessment(domains, opts \\ %{}) when is_list(domains) do
    batch_size = Map.get(opts, :batch_size, 10)

    domains
    |> Enum.chunk_every(batch_size)
    |> Enum.map(fn batch ->
      %{
        type: "batch",
        domains: batch,
        scheduled_at: DateTime.utc_now(),
        options: opts
      }
      |> Oban.Job.new(
        queue: :risk_assessment,
        priority: Map.get(opts, :priority, 2)
      )
    end)
    |> Oban.insert_all()
  end

  @doc """
  Schedule continuous monitoring for domains.

  ## Schedule Options
    - :hourly
    - :daily
    - :weekly
    - {:cron, "0 * * * *"}
  """
  def schedule_monitoring(domains, schedule, opts \\ %{}) do
    %{
      type: "monitoring",
      domains: domains,
      schedule: schedule,
      options: opts
    }
    |> Oban.Job.new(
      queue: :risk_monitoring,
      priority: 3,
      scheduled_at: calculate_next_run(schedule)
    )
    |> Oban.insert()
  end

  @doc """
  Get job statistics.
  """
  def stats do
    %{
      queued:
        Oban.Job
        |> where([j], j.queue == "risk_assessment" and j.state == "available")
        |> Repo.aggregate(:count),
      executing:
        Oban.Job
        |> where([j], j.queue == "risk_assessment" and j.state == "executing")
        |> Repo.aggregate(:count),
      completed_today:
        Oban.Job
        |> where([j], j.queue == "risk_assessment" and j.state == "completed")
        |> where([j], j.completed_at > ^DateTime.add(DateTime.utc_now(), -1, :day))
        |> Repo.aggregate(:count),
      failed_today:
        Oban.Job
        |> where([j], j.queue == "risk_assessment" and j.state == "discarded")
        |> where([j], j.discarded_at > ^DateTime.add(DateTime.utc_now(), -1, :day))
        |> Repo.aggregate(:count)
    }
  end

  # Private functions

  defp store_assessment_result(domain, assessment, args) do
    if args["persist"] != false do
      # Store in database
      %{
        domain: domain,
        risk_score: assessment.overall_score,
        category_scores: assessment.category_scores,
        evidence: assessment.evidence,
        evidence_quality: assessment.evidence_quality,
        calculated_at: assessment.calculated_at,
        job_id: args["job_id"]
      }
      |> Sparkline.Perimeter.RiskAssessment.create()
    end

    # Always cache the result
    Sparkline.Perimeter.Risk.EvidenceCache.put(domain, assessment)
  end

  defp maybe_send_notifications(domain, assessment, args) do
    cond do
      args["webhook_url"] ->
        send_webhook(args["webhook_url"], %{
          domain: domain,
          assessment: assessment,
          timestamp: DateTime.utc_now()
        })

      args["email"] ->
        send_email_notification(args["email"], domain, assessment)

      true ->
        :ok
    end
  end

  defp maybe_send_batch_notification(successes, failures, args) do
    if args["webhook_url"] do
      send_webhook(args["webhook_url"], %{
        type: "batch_complete",
        successes: length(successes),
        failures: length(failures),
        success_rate: length(successes) / (length(successes) + length(failures)),
        timestamp: DateTime.utc_now()
      })
    end
  end

  defp send_webhook(url, payload) do
    Task.start(fn ->
      Req.post(url,
        json: payload,
        receive_timeout: 10_000,
        connect_options: [timeout: 10_000]
      )
    end)
  end

  defp send_email_notification(email, domain, _assessment) do
    # Email implementation would go here
    Logger.info("Would send email to #{email} about #{domain} assessment")
  end

  defp schedule_retries(failures, args) do
    failures
    |> Enum.each(fn {domain, _reason} ->
      schedule_assessment(
        domain,
        Map.merge(args["options"] || %{}, %{
          retry: true,
          priority: 0,
          # Retry in 5 minutes
          scheduled_at: DateTime.add(DateTime.utc_now(), 300, :second)
        })
      )
    end)
  end

  defp detect_changes(domains, results) do
    domains
    |> Enum.zip(results)
    |> Enum.filter(fn {_domain, result} -> match?({:ok, _}, result) end)
    |> Enum.filter(fn {domain, {:ok, new_assessment}} ->
      case get_previous_assessment(domain) do
        {:ok, old_assessment} ->
          score_change = abs(new_assessment.overall_score - old_assessment.overall_score)
          score_change > 5.0

        _ ->
          false
      end
    end)
    |> Enum.map(fn {domain, {:ok, assessment}} -> {domain, assessment} end)
  end

  defp get_previous_assessment(domain) do
    # Would query from database
    Sparkline.Perimeter.Risk.EvidenceCache.get(domain)
  end

  defp notify_changes(changes, args) do
    Enum.each(changes, fn {domain, assessment} ->
      maybe_send_notifications(domain, assessment, args)
    end)
  end

  defp schedule_next_monitoring(domains, schedule, args) do
    next_run = calculate_next_run(schedule)

    %{
      type: "monitoring",
      domains: domains,
      schedule: schedule,
      options: args["options"]
    }
    |> Oban.Job.new(
      queue: :risk_monitoring,
      priority: 3,
      scheduled_at: next_run
    )
    |> Oban.insert()
  end

  defp calculate_next_run(:hourly), do: DateTime.add(DateTime.utc_now(), 3600, :second)
  defp calculate_next_run(:daily), do: DateTime.add(DateTime.utc_now(), 86_400, :second)
  defp calculate_next_run(:weekly), do: DateTime.add(DateTime.utc_now(), 604_800, :second)

  defp calculate_next_run({:cron, _expression}) do
    # Would use cron parser library
    DateTime.add(DateTime.utc_now(), 3600, :second)
  end

  defp calculate_next_run(_), do: DateTime.add(DateTime.utc_now(), 3600, :second)
end
