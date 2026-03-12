defmodule Prismatic.Catch.Jobs.IngestEvidenceJob do
  @moduledoc """
  Background job for processing evidence ingestion.

  Handles:
  - Text extraction from URLs (web scraping)
  - OCR for images
  - Text extraction from PDFs/documents
  - Indexing extracted text into Meilisearch for RAG

  ## Current Implementation

  Uses `Task.Supervisor` for async processing with supervised tasks:
  - Simple async/await pattern via `Task.Supervisor.async_nolink/2`
  - Automatic process cleanup on completion/failure
  - Suitable for development and low-volume production

  ## Future Enhancement (CATCH-1)

  For high-volume production workloads, consider migrating to Oban:
  - **Persistent job queue** - Survives application restarts
  - **Retry logic** - Automatic exponential backoff
  - **Job prioritization** - Priority queues for critical evidence
  - **Scheduled jobs** - Delayed processing and batch operations
  - **Web UI** - Job monitoring and management dashboard
  - **Concurrency control** - Fine-grained worker pool management

  Migration path documented in CATCH-1 ticket.
  """

  require Logger
  alias Prismatic.Catch.{Evidence, RAG}
  alias Prismatic.Catch.Processing.{OCR, DocumentExtractor}
  alias Prismatic.Repo

  @doc """
  Enqueue evidence ingestion job (async).

  ## Parameters
    - evidence_id: UUID of evidence
    - type: Evidence type (:url, :image, :file, :text)

  ## Returns
    {:ok, task} - Task reference
  """
  @spec enqueue(term(), term()) :: term()
  def enqueue(evidence_id, type) when is_binary(evidence_id) do
    task =
      Task.Supervisor.async_nolink(Prismatic.TaskSupervisor, fn ->
        perform(evidence_id, type)
      end)

    {:ok, task}
  end

  @doc """
  Perform evidence ingestion (synchronous for testing).

  ## Parameters
    - evidence_id: UUID string
    - type: Evidence type atom

  ## Returns
    :ok - Job succeeded
    {:error, reason} - Job failed
  """
  @spec perform(term(), term()) :: term()
  def perform(evidence_id, type) when is_binary(evidence_id) do
    Logger.info("Starting evidence ingestion job: #{evidence_id} (#{type})")

    with {:ok, evidence} <- fetch_evidence(evidence_id),
         {:ok, extracted_text} <- extract_text(evidence),
         {:ok, _evidence} <- save_extracted_text(evidence, extracted_text),
         :ok <- index_for_rag(evidence_id, extracted_text) do
      Logger.info("Successfully ingested evidence: #{evidence_id}")
      :ok
    else
      {:error, :evidence_not_found} ->
        Logger.error("Evidence not found: #{evidence_id}")
        {:error, :evidence_not_found}

      {:error, :no_text_extracted} ->
        Logger.warning("No text extracted from evidence: #{evidence_id}")
        :ok

      {:error, reason} = error ->
        Logger.error("Evidence ingestion failed: #{evidence_id} - #{classify_job_error(reason)}")
        error
    end
  end

  # Private Functions

  defp fetch_evidence(evidence_id) do
    case Repo.get(Evidence, evidence_id) do
      nil -> {:error, :evidence_not_found}
      evidence -> {:ok, evidence}
    end
  end

  defp extract_text(%Evidence{type: :text, meta: meta}) do
    # Text evidence already contains the text in metadata
    text = Map.get(meta, "content", "")
    {:ok, text}
  end

  defp extract_text(%Evidence{type: :url, source_url: url}) do
    Logger.info("Fetching URL: #{url}")
    extract_text_from_url(url)
  end

  defp extract_text(%Evidence{type: :image, file_key: file_key}) do
    Logger.info("Extracting text from image: #{file_key}")
    extract_text_from_image(file_key)
  end

  defp extract_text(%Evidence{type: :file, file_key: file_key, meta: meta}) do
    Logger.info("Extracting text from file: #{file_key}")
    mime_type = Map.get(meta, "mime_type", "application/octet-stream")
    extract_text_from_file(file_key, mime_type)
  end

  defp extract_text_from_url(url) do
    # Use Finch to fetch URL
    # Parse HTML with Floki
    # Extract text content

    _headers = [
      {"User-Agent", "PrismaticCatch/1.0"}
    ]

    case Finch.build(:get, url) |> Finch.request(Prismatic.Finch, receive_timeout: 15_000) do
      {:ok, %{status: 200, body: html}} ->
        extracted = extract_text_from_html(html)

        if extracted != "" do
          {:ok, extracted}
        else
          {:error, :no_text_extracted}
        end

      {:ok, %{status: status}} ->
        Logger.warning("HTTP #{status} for URL: #{url}")
        {:error, {:http_error, status}}

      {:error, reason} ->
        Logger.error("Failed to fetch URL #{url}: #{classify_job_error(reason)}")
        {:error, {:fetch_failed, reason}}
    end
  end

  defp extract_text_from_html(html) do
    # Use Floki to parse HTML and extract text
    # Remove script/style tags
    # Clean whitespace

    case Floki.parse_document(html) do
      {:ok, document} ->
        document
        |> Floki.find("body")
        |> Floki.filter_out("script, style, nav, footer")
        |> Floki.text(deep: true, sep: " ")
        |> String.trim()
        |> normalize_whitespace()

      {:error, _reason} ->
        # Fallback: strip HTML tags manually
        html
        |> String.replace(~r/<script[^>]*>.*?<\/script>/s, "")
        |> String.replace(~r/<style[^>]*>.*?<\/style>/s, "")
        |> String.replace(~r/<[^>]+>/, " ")
        |> normalize_whitespace()
    end
  end

  defp normalize_whitespace(text) do
    text
    |> String.replace(~r/\s+/, " ")
    |> String.trim()
  end

  defp extract_text_from_image(file_key) do
    # PLAT-2031: OCR implementation using Tesseract (completed)
    Logger.info("Extracting text from image via OCR: #{file_key}")

    # In production, file_key would reference S3/storage location
    # For now, assume file_key is a local path or we fetch from storage

    case resolve_file_path(file_key) do
      {:ok, file_path} ->
        case OCR.extract_from_file(file_path, languages: ["ces", "eng"]) do
          {:ok, %{text: text, confidence: confidence}} ->
            Logger.info(
              "OCR extraction successful: #{String.length(text)} chars, confidence: #{confidence}%"
            )

            {:ok, text}

          {:error, :no_text_detected} ->
            Logger.warning("No text detected in image: #{file_key}")
            {:error, :no_text_extracted}

          {:error, reason} ->
            Logger.error("OCR extraction failed for #{file_key}: #{classify_job_error(reason)}")
            {:error, :extraction_failed}
        end

      {:error, reason} ->
        Logger.error("Failed to resolve file path for #{file_key}: #{classify_job_error(reason)}")
        {:error, :file_not_found}
    end
  end

  defp extract_text_from_file(file_key, mime_type) do
    # PLAT-2032: Document text extraction implementation (completed)
    Logger.info("Extracting text from file: #{file_key} (#{mime_type})")

    case resolve_file_path(file_key) do
      {:ok, file_path} ->
        case DocumentExtractor.extract_from_file(file_path) do
          {:ok, %{text: text, format: format, word_count: word_count}} ->
            Logger.info(
              "Document extraction successful: #{format}, #{word_count} words, #{String.length(text)} chars"
            )

            {:ok, text}

          {:error, :unsupported_format} ->
            Logger.warning("Unsupported file format for #{file_key}: #{mime_type}")
            {:error, :no_text_extracted}

          {:error, reason} ->
            Logger.error(
              "Document extraction failed for #{file_key}: #{classify_job_error(reason)}"
            )

            {:error, :extraction_failed}
        end

      {:error, reason} ->
        Logger.error("Failed to resolve file path for #{file_key}: #{classify_job_error(reason)}")
        {:error, :file_not_found}
    end
  end

  defp save_extracted_text(evidence, extracted_text) do
    changeset =
      evidence
      |> Evidence.changeset(%{extracted_text: extracted_text})

    case Repo.update(changeset) do
      {:ok, updated} ->
        Logger.info(
          "Saved extracted text for evidence #{evidence.id} (#{byte_size(extracted_text)} bytes)"
        )

        {:ok, updated}

      {:error, changeset} ->
        Logger.error(
          "Failed to save extracted text: changeset_errors=#{length(changeset.errors)}"
        )

        {:error, :save_failed}
    end
  end

  defp index_for_rag(evidence_id, extracted_text) do
    # Only index if text is meaningful
    if extracted_text != "" and byte_size(extracted_text) > 0 do
      RAG.index_evidence(evidence_id, extracted_text)
    else
      Logger.warning("Skipping RAG indexing for evidence #{evidence_id} (text too short)")
      :ok
    end
  end

  # Helper function to resolve file_key to actual file path
  # In production, this would fetch from S3/storage adapter
  defp resolve_file_path(file_key) do
    # Strategy 1: file_key is already a local path (development/testing)
    if File.exists?(file_key) do
      {:ok, file_key}
    else
      # Strategy 2: file_key is S3 key, fetch from storage
      # For now, return error - in production would implement:
      # PrismaticStorage.get(:s3, file_key) |> write_tmp_file()
      Logger.warning("File path resolution not fully implemented for: #{file_key}")
      {:error, :file_not_found}
    end
  end

  defp classify_job_error(%{__exception__: true} = e),
    do: e.__struct__ |> Module.split() |> List.last()

  defp classify_job_error(reason) when is_atom(reason), do: Atom.to_string(reason)
  defp classify_job_error(_), do: "job_error"
end
