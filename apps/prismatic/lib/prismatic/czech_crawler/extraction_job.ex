defmodule Prismatic.CzechCrawler.ExtractionJob do
  @moduledoc """
  Oban job for extracting specific data from Czech public APIs.

  Extracts:
  - Individual court decisions from justice.cz
  - Business entity details from ARES
  - Tax records from MFCR
  - Property records from ČÚZK

  Uses the existing IngestEvidenceJob pattern for data processing.
  Stores results in PrismaticStorage with proper tagging.
  """

  use Oban.Worker, queue: :extraction, max_attempts: 5

  require Logger
  alias Prismatic.Catch.{Evidence, Jobs.IngestEvidenceJob}
  alias Prismatic.CzechCrawler.{ProcessingJob, RateLimiter}
  alias Prismatic.Repo

  @impl Oban.Worker
  def perform(%Oban.Job{
        args: %{"source" => source, "url" => url, "type" => type, "meta" => meta}
      }) do
    Logger.info("Starting extraction job for #{source}: #{url}")

    with {:ok, :permitted} <- RateLimiter.request_permission(source, url),
         {:ok, evidence} <- create_evidence_record(url, type, source, meta),
         {:ok, :queued} <- queue_evidence_processing(evidence.id, type) do
      Logger.info("Extraction queued for #{source}: #{evidence.id}")
      :ok
    else
      {:error, :rate_limited} ->
        Logger.warning("Rate limited for #{source}, snoozing")
        {:snooze, calculate_snooze_duration(source)}

      {:error, :duplicate} ->
        Logger.info("Duplicate URL for #{source}: #{url}")
        # Not an error - we already have this data
        :ok

      {:error, reason} = error ->
        Logger.error("Extraction failed for #{source}/#{url}: #{inspect(reason)}")
        error
    end
  end

  # Create evidence record for tracking
  defp create_evidence_record(url, type, source, meta) do
    evidence_attrs = %{
      source_url: url,
      type: map_type_to_evidence_type(type),
      status: :pending,
      meta: build_evidence_meta(source, type, meta)
    }

    changeset = Evidence.changeset(%Evidence{}, evidence_attrs)

    case Repo.insert(changeset) do
      {:ok, evidence} ->
        Logger.info("Created evidence record: #{evidence.id} for #{source}")

        # Broadcast entity extraction event for real-time dashboard updates
        broadcast_entity_extracted(evidence, source)

        {:ok, evidence}

      {:error, %{errors: [source_url: {"has already been taken", _}]}} ->
        # URL already exists - not an error for our purposes
        {:error, :duplicate}

      {:error, changeset} ->
        Logger.error("Failed to create evidence: #{inspect(changeset.errors)}")
        {:error, :evidence_creation_failed}
    end
  end

  # Broadcast entity extraction event via PubSub
  defp broadcast_entity_extracted(evidence, source) do
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "czech_crawler:progress",
      {:entity_extracted,
       %{
         evidence_id: evidence.id,
         source: source,
         type: get_in(evidence.meta, ["data_classification"]),
         timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
       }}
    )
  end

  # Map crawler types to evidence types
  defp map_type_to_evidence_type(:justice_decision), do: :url
  defp map_type_to_evidence_type(:business_entity), do: :url
  defp map_type_to_evidence_type(:tax_record), do: :url
  defp map_type_to_evidence_type(:property_record), do: :url
  defp map_type_to_evidence_type(_), do: :url

  # Build comprehensive metadata for evidence
  defp build_evidence_meta(source, type, original_meta) do
    base_meta = %{
      "crawler_source" => source,
      "crawler_type" => to_string(type),
      "extraction_date" =>
        DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      "language" => "cs",
      "jurisdiction" => "czech_republic",
      "data_classification" => classify_data(source, type)
    }

    Map.merge(base_meta, original_meta || %{})
  end

  # Classify data for downstream processing
  defp classify_data("justice", :justice_decision), do: "legal"
  defp classify_data("ares", :business_entity), do: "corporate"
  defp classify_data("tax_admin", :tax_record), do: "financial"
  defp classify_data("cuzk", :property_record), do: "real_estate"
  defp classify_data(_, _), do: "general"

  # Queue for evidence processing using existing infrastructure
  defp queue_evidence_processing(evidence_id, type) do
    case IngestEvidenceJob.enqueue(evidence_id, map_type_to_evidence_type(type)) do
      {:ok, _task} ->
        # Also schedule follow-up processing
        schedule_processing_job(evidence_id)
        {:ok, :queued}
    end
  end

  # Schedule processing job for extracted data
  defp schedule_processing_job(evidence_id) do
    job_args = %{"evidence_id" => evidence_id}

    %{args: job_args}
    # Delay to allow extraction to complete
    |> ProcessingJob.new(schedule_in: :timer.minutes(5))
    |> Oban.insert()
  end

  # Calculate snooze duration based on source rate limits
  # ARES has strict 500/min limit
  defp calculate_snooze_duration("ares"), do: :timer.minutes(2)
  # Conservative for justice
  defp calculate_snooze_duration("justice"), do: :timer.minutes(1)
  # Default conservative
  defp calculate_snooze_duration(_), do: :timer.minutes(1)
end
