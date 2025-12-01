defmodule PrismaticCrawler.MeilisearchIndexJob do
  @moduledoc """
  Oban job for indexing documents to Meilisearch.

  Handles:
  - Document transformation for search
  - Meilisearch API communication
  - Index configuration and settings
  - Error handling and retries
  """

  use Oban.Worker, queue: :indexing, max_attempts: 3
  require Logger

  alias PrismaticCrawler.HttpClient

  @index_name "infodeska_justice_cz"

  @impl Oban.Worker
  def perform(%Oban.Job{args: args}) do
    %{
      "document" => document,
      "options" => options
    } = args

    meilisearch_url = options["meilisearch_url"] || "http://localhost:7700"

    Logger.info("Indexing document: #{document["case_number"]} to #{meilisearch_url}")

    try do
      # Ensure index exists with proper settings
      :ok = ensure_index_exists(meilisearch_url)

      # Transform document for search
      search_doc = transform_for_search(document, args)

      # Index document
      case index_document(meilisearch_url, search_doc) do
        {:ok, task_uid} ->
          Logger.info("Indexed document #{document["case_number"]} - task: #{task_uid}")
          :ok

        {:error, reason} ->
          Logger.error("Failed to index document #{document["case_number"]}: #{inspect(reason)}")
          {:error, reason}
      end

    rescue
      error ->
        Logger.error("Meilisearch indexing job failed: #{inspect(error)}")
        {:error, error}
    end
  end

  defp ensure_index_exists(meilisearch_url) do
    # Check if index exists
    case HttpClient.get("#{meilisearch_url}/indexes/#{@index_name}") do
      {:ok, %{status: 200}} ->
        :ok  # Index exists

      {:ok, %{status: 404}} ->
        # Create index
        create_index(meilisearch_url)

      {:error, reason} ->
        Logger.error("Failed to check Meilisearch index: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp create_index(meilisearch_url) do
    Logger.info("Creating Meilisearch index: #{@index_name}")

    # Create index
    index_config = %{
      uid: @index_name,
      primaryKey: "id"
    }

    case HttpClient.post(
      "#{meilisearch_url}/indexes",
      Jason.encode!(index_config),
      [{"Content-Type", "application/json"}]
    ) do
      {:ok, %{status: status}} when status in [201, 202] ->
        # Configure index settings
        configure_index_settings(meilisearch_url)

      {:error, reason} ->
        Logger.error("Failed to create Meilisearch index: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp configure_index_settings(meilisearch_url) do
    Logger.info("Configuring Meilisearch index settings")

    # Set searchable attributes (ordered by relevance)
    searchable_attributes = [
      "case_number",
      "document_type",
      "pdf_text",
      "pdf_text_raw",  # Unprocessed raw text
      "searchable_text",
      "court_name",
      "agenda",
      "chunk_texts"  # Searchable chunks
    ]

    # Set filterable attributes
    filterable_attributes = [
      "court_category",
      "court_subjkod",
      "date_published",
      "document_type",
      "agenda",
      "language",  # Language detection
      "has_tables",  # Content features
      "has_lists"
    ]

    # Set sortable attributes
    sortable_attributes = [
      "date_published",
      "file_size_kb",
      "discovered_at",
      "word_count",  # Content metrics
      "char_count"
    ]

    # Apply settings
    settings = %{
      searchableAttributes: searchable_attributes,
      filterableAttributes: filterable_attributes,
      sortableAttributes: sortable_attributes,
      displayedAttributes: ["*"],
      rankingRules: [
        "words",
        "typo",
        "proximity",
        "attribute",
        "date_published:desc",
        "exactness"
      ]
    }

    case HttpClient.post(
      "#{meilisearch_url}/indexes/#{@index_name}/settings",
      Jason.encode!(settings),
      [{"Content-Type", "application/json"}]
    ) do
      {:ok, %{status: 202}} ->
        Logger.info("Index settings configured successfully")
        :ok

      {:error, reason} ->
        Logger.warning("Failed to configure index settings: #{inspect(reason)}")
        :ok  # Don't fail the job for settings
    end
  end

  defp transform_for_search(document, args) do
    content_metadata = document["content_metadata"] || %{}
    chunks = document["pdf_text_chunks"] || []

    base_document = %{
      # Unique identifier
      id: generate_document_id(document),

      # Court information
      court_name: document["court_name"],
      court_subjkod: document["court_subjkod"],
      court_category: document["court_category"],

      # Document details
      date_published: parse_czech_date(document["date_published"]),
      document_type: document["document_type"],
      case_number: document["case_number"],
      agenda: document["agenda"],

      # Content
      pdf_url: document["pdf_url"],
      pdf_text: document["pdf_text"],
      pdf_text_raw: document["pdf_text_raw"],
      searchable_text: build_searchable_text(document),

      # File information
      pdf_file_path: args["pdf_file_path"],
      metadata_file_path: args["metadata_file_path"],
      file_size_kb: extract_file_size_kb(document),

      # Timestamps (as Unix timestamps for sorting)
      discovered_at: parse_datetime(document["discovered_at"]),
      processed_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix(),

      # Source metadata
      source: "infodeska.justice.cz",
      crawler_version: "2.0-broadway"
    }

    # Add enhanced content metadata if available
    enhanced_document = if map_size(content_metadata) > 0 do
      Map.merge(base_document, %{
        # Content statistics
        char_count: content_metadata["char_count"],
        word_count: content_metadata["word_count"],
        line_count: content_metadata["line_count"],
        paragraph_count: content_metadata["paragraph_count"],

        # Language and features
        language: content_metadata["language"],
        has_tables: content_metadata["has_tables"],
        has_lists: content_metadata["has_lists"],

        # Extraction metadata
        extraction_timestamp: content_metadata["extraction_timestamp"]
      })
    else
      base_document
    end

    # Add text chunks if available
    if length(chunks) > 0 do
      Map.merge(enhanced_document, %{
        chunk_count: length(chunks),
        chunk_texts: Enum.map(chunks, & &1["text"]),  # Searchable chunk texts
        chunks: chunks  # Full chunk metadata
      })
    else
      enhanced_document
    end
  end

  defp generate_document_id(document) do
    # Generate stable ID from court + case number + published date
    base = "#{document["court_subjkod"]}_#{document["case_number"]}_#{document["date_published"]}"

    base
    |> String.replace(~r/[^\w-]/, "_")
    |> String.downcase()
    |> String.slice(0, 255)  # Meilisearch ID length limit
  end

  defp build_searchable_text(document) do
    [
      document["court_name"],
      document["case_number"],
      document["document_type"],
      document["agenda"],
      document["pdf_text"]
    ]
    |> Enum.reject(&is_nil/1)
    |> Enum.join(" ")
  end

  defp parse_czech_date(date_string) when is_binary(date_string) do
    # Parse "18.11.2025" to ISO format
    case Regex.run(~r/(\d{1,2})\.(\d{1,2})\.(\d{4})/, date_string) do
      [_, day, month, year] ->
        case Date.new(String.to_integer(year), String.to_integer(month), String.to_integer(day)) do
          {:ok, date} -> Date.to_iso8601(date)
          _ -> date_string
        end

      _ ->
        date_string
    end
  end

  defp parse_czech_date(date), do: date

  defp parse_datetime(datetime_string) when is_binary(datetime_string) do
    case DateTime.from_iso8601(datetime_string) do
      {:ok, dt, _} -> DateTime.to_unix(dt)
      _ -> DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix()
    end
  end

  defp parse_datetime(_), do: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix()

  defp extract_file_size_kb(document) do
    # Parse file size from various formats
    case document["file_size"] do
      nil -> nil
      size when is_integer(size) -> size
      size_string when is_binary(size_string) ->
        case Regex.run(~r/([\d,]+)/, size_string) do
          [_, size] ->
            size
            |> String.replace(",", "")
            |> String.to_integer()
          _ -> nil
        end
      _ -> nil
    end
  rescue
    _ -> nil
  end

  defp index_document(meilisearch_url, document) do
    url = "#{meilisearch_url}/indexes/#{@index_name}/documents"

    case HttpClient.post(
      url,
      Jason.encode!([document]),  # Array of documents
      [{"Content-Type", "application/json"}]
    ) do
      {:ok, %{status: 202, body: body}} ->
        # Extract task UID from response
        case Jason.decode(body) do
          {:ok, %{"taskUid" => task_uid}} -> {:ok, task_uid}
          _ -> {:ok, "unknown"}
        end

      {:ok, %{status: status, body: body}} ->
        {:error, {:http_error, status, body}}

      {:error, reason} ->
        {:error, reason}
    end
  end
end
