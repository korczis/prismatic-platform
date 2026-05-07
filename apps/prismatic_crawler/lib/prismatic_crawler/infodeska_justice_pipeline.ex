defmodule PrismaticCrawler.InfodeskaJusticePipeline do
  @moduledoc """
  Broadway pipeline for InfodeskaJustice crawler with Flow and Oban integration.

  Modern streaming architecture:
  - Producer: Court discovery via GenStage
  - Processors: Parallel document extraction via Flow
  - Batchers: Batch documents for Oban job processing
  - Oban Jobs: PDF download, text extraction, Meilisearch indexing
  """

  use Broadway
  require Logger

  alias Flow
  alias PrismaticCrawler.{HttpClient, InfodeskaJusticeProducer}

  @producer_module InfodeskaJusticeProducer
  @base_url "https://infodeska.justice.cz"

  def start_link(opts) do
    Broadway.start_link(__MODULE__,
      name: __MODULE__,
      producer: [
        module: {@producer_module, opts},
        concurrency: 2  # Two producer processes for parallelism
      ],
      processors: [
        default: [
          concurrency: 8,    # 8 parallel processors
          min_demand: 5,     # Process in small batches
          max_demand: 25     # Buffer for efficiency
        ]
      ],
      batchers: [
        pdf_jobs: [
          concurrency: 2,
          batch_size: 10,    # Batch 10 documents for Oban
          batch_timeout: 5_000  # 5 second timeout
        ]
      ]
    )
  end

  @impl true
  def handle_message(_processor, message, _context) do
    # Extract court from message
    %{court: court, options: options} = message.data

    Logger.info("Processing court: #{court.name} (#{court.subjkod})")

    # Use Flow for parallel document extraction
    documents = extract_documents_with_flow(court, options)

    # Transform into individual document messages for batching
    messages = Enum.map(documents, fn doc ->
      Broadway.Message.update_data(message, fn _data ->
        %{document: doc, court: court, options: options}
      end)
    end)

    # Route to pdf_jobs batcher
    messages
    |> Enum.map(&Broadway.Message.put_batcher(&1, :pdf_jobs))
  end

  @impl true
  def handle_batch(:pdf_jobs, messages, _batch_info, _context) do
    Logger.info("Batching #{length(messages)} documents for Oban processing")

    # Enqueue Oban jobs for each document
    Enum.each(messages, fn message ->
      %{document: doc, options: options} = message.data

      # Enqueue PDF download job
      %{
        "document" => doc,
        "options" => options,
        "storage_path" => build_storage_path(doc)
      }
      |> PrismaticCrawler.PdfDownloadJob.new(queue: :pdf_download)
      |> Oban.insert()

      # Enqueue indexing job (depends on PDF download)
      %{
        "document" => doc,
        "options" => options
      }
      |> PrismaticCrawler.MeilisearchIndexJob.new(queue: :indexing)
      |> Oban.insert()
    end)

    messages
  end

  # Extract documents using Flow for parallel processing
  defp extract_documents_with_flow(court, options) do
    url = "#{@base_url}/subjekt.aspx?subjkod=#{court.subjkod}"

    case HttpClient.get(url) do
      {:ok, %{status: 200, body: html}} ->
        {:ok, document} = Floki.parse_document(html)

        # Find all document rows
        rows = Floki.find(document, "table tr")

        # Use Flow for parallel extraction
        rows
        |> Flow.from_enumerable()
        |> Flow.partition()
        |> Flow.map(&extract_document_metadata(&1, court))
        |> Flow.reject(&is_nil/1)
        |> Enum.to_list()
        |> Enum.take(options.max_docs_per_court)

      {:error, reason} ->
        Logger.error("Failed to fetch court #{court.name}: #{inspect(reason)}")
        []
    end
  end

  defp extract_document_metadata(row, court) do
    cells = Floki.find(row, "td")

    case length(cells) do
      count when count >= 4 ->
        %{
          court_name: court.name,
          court_subjkod: court.subjkod,
          court_category: classify_court_category(court.name),
          date_published: extract_cell_text(cells, 0),
          document_type: extract_cell_text(cells, 1),
          case_number: extract_cell_text(cells, 2),
          agenda: extract_cell_text(cells, 3),
          pdf_url: extract_pdf_url(cells),
          file_size: extract_file_size(cells),
          discovered_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }

      _ ->
        nil
    end
  end

  defp extract_cell_text(cells, index) do
    cells
    |> Enum.at(index)
    |> Floki.text()
    |> String.trim()
  end

  defp extract_pdf_url(cells) do
    cells
    |> Enum.find_value(fn cell ->
      case Floki.find(cell, "a[href*='soubor.aspx']") do
        [] -> nil
        [link | _] -> Floki.attribute(link, "href") |> List.first()
      end
    end)
    |> case do
      nil -> nil
      href -> "#{@base_url}/#{href}"
    end
  end

  defp extract_file_size(cells) do
    cells
    |> Enum.find_value(fn cell ->
      text = Floki.text(cell)

      case Regex.run(~r/\(([\d,]+)\s*KB\)/, text) do
        [_, size] -> size
        _ -> nil
      end
    end)
  end

  defp classify_court_category(court_name) do
    name_lower = String.downcase(court_name)

    cond do
      String.contains?(name_lower, "nejvyšší") -> "supreme"
      String.contains?(name_lower, "vrchní") -> "appellate"
      String.contains?(name_lower, "krajský") -> "regional"
      String.contains?(name_lower, "okresní") -> "district"
      String.contains?(name_lower, "městský") -> "municipal"
      String.contains?(name_lower, "obvodní") -> "circuit"
      true -> "other"
    end
  end

  defp build_storage_path(document) do
    # Use project-specific temp storage: ./tmp/infodeska_justice_cz/
    base_path = Path.join([File.cwd!(), "tmp", "infodeska_justice_cz"])

    # Hierarchical structure: {category}/{court_name}/{year}/{month}/
    {:ok, date} = parse_czech_date_for_path(document.date_published)

    category = classify_court_category(document.court_name)
    court_safe = sanitize_filename(document.court_name)
    year = date.year
    month = date.month |> Integer.to_string() |> String.pad_leading(2, "0")

    Path.join([base_path, category, court_safe, to_string(year), month])
  end

  defp parse_czech_date_for_path(date_string) do
    # Parse "18.11.2025" format
    case Regex.run(~r/(\d{1,2})\.(\d{1,2})\.(\d{4})/, date_string) do
      [_, day, month, year] ->
        Date.new(String.to_integer(year), String.to_integer(month), String.to_integer(day))

      _ ->
        # Fallback to current date
        {:ok, Date.utc_today()}
    end
  end

  defp sanitize_filename(name) do
    name
    |> String.replace(~r/[^\w\s-]/, "")
    |> String.replace(~r/\s+/, "_")
    |> String.slice(0, 50)
  end
end
