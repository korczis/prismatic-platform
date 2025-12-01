defmodule PrismaticCzechCourts.Jobs.InfoDeskaCrawlerJob do
  @moduledoc """
  Oban job for crawling InfoDeska court bulletin boards.

  Fetches PDF documents from court bulletin boards, extracts text,
  and indexes entities (names, companies, IČO, addresses).

  ## Usage

      # Crawl a single court
      %{subjkod: "201000"}
      |> InfoDeskaCrawlerJob.new()
      |> Oban.insert()

      # Crawl with options
      %{subjkod: "201000", limit: 100, skip_existing: true}
      |> InfoDeskaCrawlerJob.new()
      |> Oban.insert()

  ## Court Codes (subjkod)

  - 201000: Městský soud v Praze
  - 201010: Obvodní soud pro Prahu 1
  - 201020: Obvodní soud pro Prahu 2
  - etc.
  """

  use Oban.Worker,
    queue: :infodeska_crawler,
    max_attempts: 3,
    priority: 2

  require Logger

  alias PrismaticCzechCourts.Clients.InfoDeskaClient
  alias PrismaticCzechCourts.Extraction.PdfExtractor

  @base_url "https://infodeska.justice.cz"

  @impl Oban.Worker
  def perform(%Oban.Job{args: args}) do
    subjkod = Map.fetch!(args, "subjkod")
    limit = Map.get(args, "limit", 100)
    skip_existing = Map.get(args, "skip_existing", true)

    Logger.info("Starting InfoDeska crawl for court #{subjkod}, limit: #{limit}")

    with {:ok, %{documents: documents}} <- InfoDeskaClient.get_court_bulletin(subjkod) do
      documents_to_process =
        documents
        |> Enum.take(limit)
        |> maybe_filter_existing(skip_existing)

      Logger.info("Processing #{length(documents_to_process)} documents from court #{subjkod}")

      results =
        documents_to_process
        |> Task.async_stream(
          &process_document(&1, subjkod),
          max_concurrency: 2,
          timeout: 60_000,
          on_timeout: :kill_task
        )
        |> Enum.map(fn
          {:ok, result} -> result
          {:exit, :timeout} -> {:error, :timeout}
          {:exit, reason} -> {:error, reason}
        end)

      successful = Enum.count(results, fn r -> match?({:ok, _}, r) end)
      failed = Enum.count(results, fn r -> match?({:error, _}, r) end)

      Logger.info(
        "InfoDeska crawl complete for #{subjkod}: #{successful} successful, #{failed} failed"
      )

      {:ok,
       %{subjkod: subjkod, processed: length(results), successful: successful, failed: failed}}
    end
  end

  defp process_document(doc, subjkod) do
    file_url = Map.get(doc, :file_url) || Map.get(doc, "file_url")
    document_id = Map.get(doc, :document_id) || Map.get(doc, "document_id")

    if file_url && is_pdf?(file_url) do
      Logger.debug("Processing document #{document_id} from #{file_url}")

      full_url = build_full_url(file_url)

      case download_pdf(full_url) do
        {:ok, pdf_binary} ->
          case PdfExtractor.extract_with_entities_from_binary(pdf_binary) do
            {:ok, result} ->
              # Store/index the extracted data
              store_extracted_data(doc, subjkod, result)

            {:error, reason} ->
              Logger.warning("Failed to extract from PDF #{document_id}: #{inspect(reason)}")
              {:error, {:extraction_failed, reason}}
          end

        {:error, reason} ->
          Logger.warning("Failed to download PDF #{document_id}: #{inspect(reason)}")
          {:error, {:download_failed, reason}}
      end
    else
      Logger.debug("Skipping non-PDF document #{document_id}")
      {:ok, :skipped_non_pdf}
    end
  end

  defp is_pdf?(url) when is_binary(url) do
    String.contains?(url, "soubor.aspx") or
      String.ends_with?(String.downcase(url), ".pdf")
  end

  defp is_pdf?(_), do: false

  defp build_full_url(url) when is_binary(url) do
    if String.starts_with?(url, "http") do
      url
    else
      @base_url <> url
    end
  end

  defp build_full_url(_), do: nil

  defp download_pdf(url) when is_binary(url) do
    case Req.get(url, receive_timeout: 30_000) do
      {:ok, %Req.Response{status: 200, body: body}} ->
        {:ok, body}

      {:ok, %Req.Response{status: status}} ->
        {:error, {:http_error, status}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp download_pdf(_), do: {:error, :invalid_url}

  defp store_extracted_data(doc, subjkod, result) do
    document_id = Map.get(doc, :document_id) || Map.get(doc, "document_id")

    data = %{
      source: "infodeska",
      subjkod: subjkod,
      document_id: document_id,
      case_number: Map.get(doc, :case_number) || Map.get(doc, "case_number"),
      description: Map.get(doc, :description) || Map.get(doc, "description"),
      published_at: Map.get(doc, :published_at) || Map.get(doc, "published_at"),
      text_length: result.text_length,
      entities: result.entities,
      metadata: result.metadata,
      extracted_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    # Index to Meilisearch if available
    index_to_search(data)

    # Store in ETS for quick access (optional)
    store_in_cache(data)

    Logger.info(
      "Extracted #{length(result.entities.names)} names, " <>
        "#{length(result.entities.companies)} companies, " <>
        "#{length(result.entities.icos)} IČOs from document #{document_id}"
    )

    {:ok, data}
  end

  defp index_to_search(data) do
    # Index to Meilisearch if configured
    # Use function_exported? for runtime check to avoid compile-time warnings
    meilisearch = PrismaticStorageMeilisearch

    if Code.ensure_loaded?(meilisearch) and function_exported?(meilisearch, :put, 3) do
      try do
        adapter = apply(meilisearch, :new, [[index_name: "infodeska_documents"]])
        apply(meilisearch, :put, [adapter, data.document_id, data])
      rescue
        _ -> :ok
      end
    end

    :ok
  end

  defp store_in_cache(data) do
    # Store in ETS cache for quick access
    key = "infodeska:#{data.subjkod}:#{data.document_id}"

    try do
      :ets.insert(:infodeska_cache, {key, data})
    rescue
      ArgumentError ->
        # Table doesn't exist, create it
        :ets.new(:infodeska_cache, [:named_table, :public, :set])
        :ets.insert(:infodeska_cache, {key, data})
    end

    :ok
  end

  defp maybe_filter_existing(documents, false), do: documents

  defp maybe_filter_existing(documents, true) do
    # Filter out already processed documents
    Enum.reject(documents, fn doc ->
      document_id = Map.get(doc, :document_id) || Map.get(doc, "document_id")

      if document_id do
        try do
          case :ets.lookup(:infodeska_cache, "infodeska:*:#{document_id}") do
            [] -> false
            _ -> true
          end
        rescue
          _ -> false
        end
      else
        false
      end
    end)
  end

  @doc """
  Schedules crawl jobs for all major Czech courts.
  """
  @spec schedule_all_courts(keyword()) :: list()
  def schedule_all_courts(opts \\ []) do
    limit = Keyword.get(opts, :limit, 50)

    major_courts = [
      {"201000", "Městský soud v Praze"},
      {"201010", "Obvodní soud pro Prahu 1"},
      {"201020", "Obvodní soud pro Prahu 2"},
      {"201030", "Obvodní soud pro Prahu 3"},
      {"201040", "Obvodní soud pro Prahu 4"},
      {"201050", "Obvodní soud pro Prahu 5"},
      {"202000", "Krajský soud v Brně"},
      {"203000", "Krajský soud v Ostravě"},
      {"204000", "Krajský soud v Plzni"},
      {"205000", "Krajský soud v Hradci Králové"}
    ]

    Enum.map(major_courts, fn {subjkod, name} ->
      Logger.info("Scheduling crawl for #{name} (#{subjkod})")

      %{subjkod: subjkod, limit: limit, court_name: name}
      |> new()
      |> Oban.insert()
    end)
  end
end
