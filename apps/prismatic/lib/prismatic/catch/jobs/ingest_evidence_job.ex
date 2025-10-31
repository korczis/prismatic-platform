defmodule Prismatic.Catch.Jobs.IngestEvidenceJob do
  @moduledoc """
  Background job for processing evidence ingestion.

  Handles:
  - Text extraction from URLs (web scraping)
  - OCR for images
  - Text extraction from PDFs/documents
  - Indexing extracted text into Meilisearch for RAG

  Uses Task.Supervisor for async processing.
  TODO(CATCH-1): Integrate Oban for production-grade job queue
  """

  require Logger
  alias Prismatic.Catch.{Evidence, RAG}
  alias Prismatic.Repo

  @doc """
  Enqueue evidence ingestion job (async).

  ## Parameters
    - evidence_id: UUID of evidence
    - type: Evidence type (:url, :image, :file, :text)

  ## Returns
    {:ok, task} - Task reference
  """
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
        Logger.error("Evidence ingestion failed: #{evidence_id} - #{inspect(reason)}")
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

        if String.length(extracted) > 0 do
          {:ok, extracted}
        else
          {:error, :no_text_extracted}
        end

      {:ok, %{status: status}} ->
        Logger.warning("HTTP #{status} for URL: #{url}")
        {:error, {:http_error, status}}

      {:error, reason} ->
        Logger.error("Failed to fetch URL #{url}: #{inspect(reason)}")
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

  defp extract_text_from_image(_file_key) do
    # TODO(PLAT-2031): Implement OCR using Tesseract or cloud OCR service [priority:medium, feature]
    # For now, return placeholder
    Logger.warning("OCR not implemented yet, returning empty text")
    {:error, :no_text_extracted}
  end

  defp extract_text_from_file(_file_key, _mime_type) do
    # TODO(PLAT-2032): Implement text extraction for PDFs, DOCX, etc. [priority:medium, feature]
    # For now, return placeholder
    Logger.warning("File text extraction not implemented yet, returning empty text")
    {:error, :no_text_extracted}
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
        Logger.error("Failed to save extracted text: #{inspect(changeset.errors)}")
        {:error, :save_failed}
    end
  end

  defp index_for_rag(evidence_id, extracted_text) do
    # Only index if text is meaningful
    if String.length(extracted_text) >= 10 do
      RAG.index_evidence(evidence_id, extracted_text)
    else
      Logger.warning("Skipping RAG indexing for evidence #{evidence_id} (text too short)")
      :ok
    end
  end
end
