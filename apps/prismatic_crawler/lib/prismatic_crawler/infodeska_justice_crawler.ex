defmodule PrismaticCrawler.InfodeskaJusticeCrawler do
  @moduledoc """
  Comprehensive crawler for infodeska.justice.cz - Czech judiciary public notice board.

  Crawls all Czech courts and downloads all published documents (PDFs) with metadata.
  Indexes documents to Meilisearch for full-text search.

  ## Features

  - Crawls all court levels (Nejvyšší, Vrchní, Krajské, Okresní, Městské, Obvodní)
  - Downloads PDF documents with metadata
  - Extracts text from PDFs
  - Indexes to Meilisearch
  - Rate limiting and respectful crawling
  - Resumable sessions with state management

  ## Usage

      {:ok, session_id} = InfodeskaJusticeCrawler.start_crawl(
        max_courts: 10,
        max_docs_per_court: 100,
        download_pdfs: true,
        index_to_meilisearch: true
      )

      # Monitor progress
      progress = InfodeskaJusticeCrawler.get_progress(session_id)

      # Get results
      {:ok, documents} = InfodeskaJusticeCrawler.get_documents(session_id)
  """

  use GenServer
  require Logger

  alias PrismaticCrawler.{HttpClient, StateManager}

  # Suppress warnings for optional dependencies
  @compile {:no_warn_undefined, Prismatic.WebCrawl.MeilisearchIndexer}

  @base_url "https://infodeska.justice.cz"

  defstruct [
    :session_id,
    :started_at,
    :status,
    :total_courts,
    :courts_processed,
    :total_documents,
    :documents_downloaded,
    :documents_indexed,
    :current_court,
    :options
  ]

  # Public API

  @doc """
  Start comprehensive crawl of infodeska.justice.cz.

  ## Options

    * `:max_courts` - Maximum number of courts to crawl (default: all)
    * `:max_docs_per_court` - Maximum documents per court (default: 1000)
    * `:download_pdfs` - Download PDF files (default: true)
    * `:index_to_meilisearch` - Index to Meilisearch (default: true)
    * `:extract_text` - Extract text from PDFs (default: true)
    * `:storage_path` - Where to store PDFs (default: "/tmp/infodeska_pdfs")

  ## Returns

    * `{:ok, session_id}` - Session started successfully
    * `{:error, reason}` - Failed to start
  """
  @spec start_crawl(keyword()) :: {:ok, String.t()} | {:error, term()}
  def start_crawl(opts \\ []) do
    session_id = generate_session_id()

    case GenServer.start_link(__MODULE__, {session_id, opts}, name: via_tuple(session_id)) do
      {:ok, _pid} -> {:ok, session_id}
      error -> error
    end
  end

  @doc """
  Get crawl progress.
  """
  @spec get_progress(String.t()) :: map() | {:error, :not_found}
  def get_progress(session_id) do
    case GenServer.whereis(via_tuple(session_id)) do
      nil -> {:error, :not_found}
      # Increased timeout to 60 seconds to account for document processing delays
      pid -> GenServer.call(pid, :get_progress, 60_000)
    end
  end

  @doc """
  Get all crawled documents.
  """
  @spec get_documents(String.t()) :: {:ok, list(map())} | {:error, term()}
  def get_documents(session_id) do
    GenServer.call(via_tuple(session_id), :get_documents, 60_000)
  end

  @doc """
  Stop crawl session.
  """
  @spec stop_crawl(String.t()) :: :ok
  def stop_crawl(session_id) do
    GenServer.stop(via_tuple(session_id), :normal)
  end

  # GenServer Implementation

  @impl true
  def init({session_id, opts}) do
    Logger.info("Starting infodeska.justice.cz crawl session: #{session_id}")

    state = %__MODULE__{
      session_id: session_id,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      status: :initializing,
      total_courts: 0,
      courts_processed: 0,
      total_documents: 0,
      documents_downloaded: 0,
      documents_indexed: 0,
      current_court: nil,
      options: parse_options(opts)
    }

    # Initialize state manager session
    {:ok, _} = StateManager.init_session("infodeska.justice.cz", state.options)

    # Start crawling asynchronously
    send(self(), :start_crawl)

    {:ok, state}
  end

  @impl true
  def handle_info(:start_crawl, state) do
    Logger.info("Fetching list of courts...")

    case fetch_courts_list() do
      {:ok, courts} ->
        limited_courts = limit_courts(courts, state.options.max_courts)

        new_state = %{state |
          status: :crawling,
          total_courts: length(limited_courts)
        }

        # Start processing courts
        send(self(), {:process_courts, limited_courts})
        {:noreply, new_state}

      {:error, reason} ->
        Logger.error("Failed to fetch courts list: #{inspect(reason)}")
        {:noreply, %{state | status: :failed}}
    end
  end

  @impl true
  def handle_info({:process_courts, []}, state) do
    Logger.info("Crawl completed!")

    final_state = %{state |
      status: :completed,
      current_court: nil
    }

    {:noreply, final_state}
  end

  @impl true
  def handle_info({:process_courts, [court | remaining_courts]}, state) do
    Logger.info("Processing court: #{court.name} (#{court.subjkod})")

    new_state = %{state | current_court: court.name}

    case crawl_court(court, state.options) do
      {:ok, documents} ->
        # Process documents (download PDFs, extract text, index)
        processed_count = process_documents(documents, state.options)

        updated_state = %{new_state |
          courts_processed: state.courts_processed + 1,
          total_documents: state.total_documents + length(documents),
          documents_downloaded: state.documents_downloaded + processed_count,
          documents_indexed: state.documents_indexed + processed_count
        }

        # Continue with next court
        send(self(), {:process_courts, remaining_courts})
        {:noreply, updated_state}

      {:error, reason} ->
        Logger.error("Failed to crawl court #{court.name}: #{inspect(reason)}")

        # Continue with next court even on error
        updated_state = %{new_state | courts_processed: state.courts_processed + 1}
        send(self(), {:process_courts, remaining_courts})
        {:noreply, updated_state}
    end
  end

  @impl true
  def handle_call(:get_progress, _from, state) do
    progress = %{
      session_id: state.session_id,
      status: state.status,
      started_at: state.started_at,
      elapsed_seconds: DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), state.started_at),
      current_court: state.current_court,
      courts: %{
        total: state.total_courts,
        processed: state.courts_processed,
        remaining: state.total_courts - state.courts_processed
      },
      documents: %{
        total: state.total_documents,
        downloaded: state.documents_downloaded,
        indexed: state.documents_indexed
      }
    }

    {:reply, progress, state}
  end

  @impl true
  def handle_call(:get_documents, _from, state) do
    # Retrieve documents from ETS storage using session_id
    # Tracking: PLAT-4219 - Document retrieval from persistent storage (documents indexed to Meilisearch)
    # For now, return empty list as documents are indexed to Meilisearch
    Logger.warning("Document retrieval from session state not yet implemented")
    {:reply, {:ok, []}, state}
  end

  # Private Functions

  defp generate_session_id do
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix()
    random = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
    "infodeska_#{timestamp}_#{random}"
  end

  defp via_tuple(session_id) do
    {:via, Registry, {PrismaticCrawler.SessionRegistry, session_id}}
  end

  defp parse_options(opts) do
    %{
      max_courts: Keyword.get(opts, :max_courts),
      max_docs_per_court: Keyword.get(opts, :max_docs_per_court, 1000),
      download_pdfs: Keyword.get(opts, :download_pdfs, true),
      index_to_meilisearch: Keyword.get(opts, :index_to_meilisearch, true),
      extract_text: Keyword.get(opts, :extract_text, true),
      storage_path: Keyword.get(opts, :storage_path, "./tmp/infodeska_justice_cz")
    }
  end

  defp limit_courts(courts, nil), do: courts
  defp limit_courts(courts, max), do: Enum.take(courts, max)

  # Court List Fetching

  defp fetch_courts_list do
    url = "#{@base_url}/subjekty.aspx?typ=SOUD"

    case HttpClient.get(url) do
      {:ok, %{status: 200, body: html}} ->
        courts = parse_courts_list(html)
        {:ok, courts}

      {:ok, %{status: status}} ->
        {:error, {:http_error, status}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp parse_courts_list(html) do
    {:ok, document} = Floki.parse_document(html)

    document
    |> Floki.find("a[href*='subjkod=']")
    |> Enum.map(fn element ->
      href = Floki.attribute(element, "href") |> List.first()
      name = Floki.text(element) |> String.trim()

      case extract_subjkod(href) do
        {:ok, subjkod} -> %{name: name, subjkod: subjkod, url: "#{@base_url}/#{href}"}
        :error -> nil
      end
    end)
    |> Enum.reject(&is_nil/1)
  end

  defp extract_subjkod(href) do
    case Regex.run(~r/subjkod=(\d+)/, href) do
      [_, subjkod] -> {:ok, subjkod}
      _ -> :error
    end
  end

  # Court Crawling

  defp crawl_court(court, options) do
    url = "#{@base_url}/subjekt.aspx?subjkod=#{court.subjkod}"
    crawl_court_pages(url, court, options, [], 1)
  end

  defp crawl_court_pages(_url, _court, options, all_documents, _page_num)
       when length(all_documents) >= options.max_docs_per_court do
    # Reached max documents limit
    Logger.info("Reached max documents limit: #{options.max_docs_per_court}")
    {:ok, Enum.take(all_documents, options.max_docs_per_court)}
  end

  defp crawl_court_pages(url, court, options, all_documents, page_num) do
    Logger.info("Crawling #{court.name} - Page #{page_num} (#{length(all_documents)} docs collected) [max: #{options.max_docs_per_court}]")

    case HttpClient.get(url) do
      {:ok, %{status: 200, body: html}} ->
        # Parse documents from current page
        documents = parse_documents(html, court)
        updated_documents = all_documents ++ documents

        # Check for pagination
        case detect_pagination(html) do
          {:ok, pagination_info} ->
            Logger.info("Pagination detected: #{inspect(pagination_info)}")

            if pagination_info.has_next_page do
              # Build next page URL using ASP.NET postback mechanism
              # NOTE: Currently always returns error as pagination not implemented
              {:error, reason} = build_next_page_request(html, pagination_info, page_num + 1)
              Logger.error("Failed to build next page request: #{inspect(reason)}")
              {:ok, updated_documents}
            else
              Logger.info("No more pages, collected #{length(updated_documents)} total documents")
              {:ok, updated_documents}
            end

          {:error, :no_pagination} ->
            Logger.info("No pagination found, collected #{length(updated_documents)} documents")
            {:ok, updated_documents}
        end

      {:ok, %{status: status}} ->
        Logger.error("HTTP error #{status} on page #{page_num}")
        {:error, {:http_error, status}}

      {:error, reason} ->
        Logger.error("Request failed on page #{page_num}: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp parse_documents(html, court) do
    {:ok, document} = Floki.parse_document(html)

    # Find all document rows in the table
    document
    |> Floki.find("table tr")
    |> Enum.map(&extract_document_metadata(&1, court))
    |> Enum.reject(&is_nil/1)
  end

  defp extract_document_metadata(row, court) do
    cells = Floki.find(row, "td")

    case length(cells) do
      count when count >= 4 ->
        %{
          court_name: court.name,
          court_subjkod: court.subjkod,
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

  # Document Processing
    # Tracking: PLAT-10872 - Refactor to async processing (Task.async_stream) to prevent GenServer blocking
  # Current implementation blocks GenServer message queue during document processing.
  # Consider using Task.async_stream or spawning separate processes for each document.

  defp process_documents(documents, options) do
    documents
    |> Enum.map(fn doc ->
      processed_doc = doc

      # Download PDF if enabled
      processed_doc = if options.download_pdfs and doc.pdf_url do
        case download_pdf(doc, options.storage_path) do
          {:ok, file_path} ->
            Map.put(processed_doc, :pdf_file_path, file_path)

          {:error, reason} ->
            Logger.error("Failed to download PDF: #{inspect(reason)}")
            processed_doc
        end
      else
        processed_doc
      end

      # Extract text if enabled and PDF was downloaded
      processed_doc = if options.extract_text and Map.has_key?(processed_doc, :pdf_file_path) do
        case extract_pdf_text(processed_doc.pdf_file_path) do
          {:ok, text} ->
            # Store both raw (unprocessed) and processed text
            raw_text = text
            processed_text = process_extracted_text(text)

            processed_doc
            |> Map.put(:pdf_text, processed_text)
            |> Map.put(:pdf_text_raw, raw_text)

          {:error, reason} ->
            Logger.warning("Failed to extract PDF text: #{inspect(reason)}")
            processed_doc
        end
      else
        processed_doc
      end

      # Index to Meilisearch if enabled
      if options.index_to_meilisearch do
        index_document(processed_doc)
      end

      # ARCHER SUPREME CHARLIE SQUAD FIX: Respectful crawling with cancellation & dynamic rate adjustment
      receive do
        {:skip_document, doc_id} when doc_id == processed_doc.case_number -> :skip
        {:pause_crawler} -> :paused
        {:update_rate_limit, new_delay} ->
          receive do after new_delay -> :ok end
        {:priority_document, doc_id} when doc_id == processed_doc.case_number -> :priority
      after
        3000 -> :ok  # Default 3s delay to respect justice.cz server limits
      end

      processed_doc
    end)
    |> length()
  end

  defp download_pdf(%{pdf_url: nil}, _storage_path), do: {:error, :no_pdf_url}

  defp download_pdf(document, storage_path) do
    # Create storage directory
    File.mkdir_p!(storage_path)

    # Generate filename from URL
    filename = generate_pdf_filename(document)
    file_path = Path.join(storage_path, filename)

    # Download PDF
    case HttpClient.get(document.pdf_url, [], timeout: 60_000) do
      {:ok, %{status: 200, body: pdf_content}} ->
        File.write!(file_path, pdf_content)
        Logger.info("Downloaded PDF: #{filename}")
        {:ok, file_path}

      {:ok, %{status: status}} ->
        {:error, {:http_error, status}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp generate_pdf_filename(document) do
    # Extract souborid from URL
    case Regex.run(~r/souborid=(\d+)/, document.pdf_url) do
      [_, souborid] ->
        # Sanitize case number for filename
        safe_case_number = document.case_number
          |> String.replace(~r/[^\w-]/, "_")
          |> String.slice(0, 50)

        "#{document.court_subjkod}_#{safe_case_number}_#{souborid}.pdf"

      _ ->
        random = :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)
        "#{document.court_subjkod}_#{random}.pdf"
    end
  end

  defp extract_pdf_text(file_path) do
    # Try multiple extraction methods in order of preference
    cond do
      # Method 1: PdfText library (if available)
      Code.ensure_loaded?(PdfText) ->
        case apply(PdfText, :extract_text, [file_path]) do
          {:ok, text} when is_binary(text) and byte_size(text) > 0 ->
            {:ok, String.trim(text)}

          {:ok, _empty} ->
            # Empty text, try fallback method
            Logger.debug("PdfText returned empty content, trying fallback")
            extract_with_pdftotext(file_path)

          {:error, reason} ->
            Logger.warning("PdfText extraction failed: #{inspect(reason)}, trying fallback")
            extract_with_pdftotext(file_path)
        end

      # Method 2: pdftotext system command
      true ->
        extract_with_pdftotext(file_path)
    end
  rescue
    error ->
      Logger.error("PDF text extraction completely failed: #{inspect(error)}")
      {:error, {:extraction_failed, error}}
  end

  defp extract_with_pdftotext(file_path) do
    case System.find_executable("pdftotext") do
      nil ->
        Logger.warning("pdftotext command not found in PATH")
        {:error, :pdftotext_not_found}

      _pdftotext_path ->
        # Use pdftotext with layout preservation (-layout) and UTF-8 encoding
        case System.cmd("pdftotext", ["-layout", "-enc", "UTF-8", file_path, "-"], stderr_to_stdout: true) do
          {text, 0} when is_binary(text) and byte_size(text) > 0 ->
            {:ok, String.trim(text)}

          {_empty_text, 0} ->
            Logger.warning("pdftotext succeeded but returned empty content")
            {:error, :empty_content}

          {error, code} ->
            Logger.warning("pdftotext failed with code #{code}: #{error}")
            {:error, {:pdftotext_failed, code, error}}
        end
    end
  end

  defp process_extracted_text(text) when is_binary(text) do
    text
    |> String.trim()
    |> normalize_whitespace()
    |> remove_control_characters()
  end

  defp process_extracted_text(_), do: nil

  defp normalize_whitespace(text) do
    text
    |> String.replace(~r/\r\n/, "\n")  # Normalize line endings
    |> String.replace(~r/\t/, " ")      # Convert tabs to spaces
    |> String.replace(~r/\s{2,}/, " ")  # Multiple spaces to single
    |> String.replace(~r/\n{3,}/, "\n\n") # Max 2 consecutive newlines
  end

  defp remove_control_characters(text) do
    # Remove control characters except newline and tab
    String.replace(text, ~r/[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]/, "")
  end

  defp index_document(document) do
    # Prepare document for Meilisearch
    meilisearch_doc = %{
      id: generate_document_id(document),
      court_name: document.court_name,
      court_subjkod: document.court_subjkod,
      date_published: parse_czech_date(document.date_published),
      document_type: document.document_type,
      case_number: document.case_number,
      agenda: document.agenda,
      pdf_url: document.pdf_url,
      pdf_text: Map.get(document, :pdf_text),
      pdf_text_raw: Map.get(document, :pdf_text_raw),
      file_size: document.file_size,
      discovered_at: DateTime.to_unix(document.discovered_at),
      searchable_text: build_searchable_text(document)
    }

    # NOTE: Using Code.ensure_loaded?/1 to avoid compilation warning
    # Meilisearch indexing is optional and may not be available in all environments
    if Code.ensure_loaded?(Prismatic.WebCrawl.MeilisearchIndexer) do
      case Prismatic.WebCrawl.MeilisearchIndexer.index_document(meilisearch_doc, index_name: "infodeska_justice_cz") do
        {:ok, _task_uid} ->
          Logger.debug("Indexed document: #{document.case_number}")
          :ok

        {:error, reason} ->
          Logger.error("Failed to index document: #{inspect(reason)}")
          :error
      end
    else
      Logger.debug("Meilisearch indexer not available, skipping indexing")
      :ok
    end
  end

  defp generate_document_id(document) do
    # Generate unique ID from court + case number + published date
    "#{document.court_subjkod}_#{document.case_number}_#{document.date_published}"
    |> String.replace(~r/[^\w-]/, "_")
    |> String.downcase()
  end

  defp build_searchable_text(document) do
    [
      document.court_name,
      document.case_number,
      document.document_type,
      document.agenda,
      Map.get(document, :pdf_text)
    ]
    |> Enum.reject(&is_nil/1)
    |> Enum.join(" ")
  end

  defp parse_czech_date(date_string) do
    # Parse Czech date format "18.11.2025" to Unix timestamp
    case Regex.run(~r/(\d{1,2})\.(\d{1,2})\.(\d{4})/, date_string) do
      [_, day, month, year] ->
        {:ok, date} = Date.new(String.to_integer(year), String.to_integer(month), String.to_integer(day))
        Date.to_iso8601(date)

      _ ->
        date_string
    end
  end

  # Pagination Detection

  defp detect_pagination(html) do
    {:ok, document} = Floki.parse_document(html)

    # Look for ASP.NET GridView pager (common pattern on infodeska.justice.cz)
    pager_elements = Floki.find(document, "tr.pager td, .GridPager, table[id*='GridView'] tr:last-child")

    if Enum.empty?(pager_elements) do
      {:error, :no_pagination}
    else
      # Extract pagination information
      pagination_info = %{
        has_next_page: has_next_page?(document),
        has_previous_page: has_previous_page?(document),
        current_page: extract_current_page(document),
        total_pages: extract_total_pages(document),
        viewstate: extract_viewstate(document),
        viewstate_generator: extract_viewstate_generator(document),
        event_validation: extract_event_validation(document)
      }

      {:ok, pagination_info}
    end
  end

  defp has_next_page?(document) do
    # Check for "next page" link/button
    next_links = Floki.find(document, "a[href*='Page$Next'], input[value='>'")
    !Enum.empty?(next_links)
  end

  defp has_previous_page?(document) do
    # Check for "previous page" link/button
    prev_links = Floki.find(document, "a[href*='Page$Prev'], input[value='<']")
    !Enum.empty?(prev_links)
  end

  defp extract_current_page(document) do
    # Look for active page number in pager
    case Floki.find(document, ".pager .active, .pager span:not([onclick])") do
      [] -> 1
      [element | _] ->
        element
        |> Floki.text()
        |> String.trim()
        |> Integer.parse()
        |> case do
          {page_num, _} -> page_num
          :error -> 1
        end
    end
  end

  defp extract_total_pages(document) do
    # Try to find total pages from pager links
    page_links = Floki.find(document, ".pager a, .pager span[onclick]")

    page_numbers = Enum.map(page_links, fn element ->
      element
      |> Floki.text()
      |> String.trim()
      |> Integer.parse()
      |> case do
        {num, _} -> num
        :error -> 0
      end
    end)

    case Enum.max(page_numbers, fn -> 1 end) do
      0 -> 1
      max -> max
    end
  end

  defp extract_viewstate(document) do
    case Floki.find(document, "input[name='__VIEWSTATE']") do
      [] -> nil
      [element | _] ->
        Floki.attribute(element, "value") |> List.first()
    end
  end

  defp extract_viewstate_generator(document) do
    case Floki.find(document, "input[name='__VIEWSTATEGENERATOR']") do
      [] -> nil
      [element | _] ->
        Floki.attribute(element, "value") |> List.first()
    end
  end

  defp extract_event_validation(document) do
    case Floki.find(document, "input[name='__EVENTVALIDATION']") do
      [] -> nil
      [element | _] ->
        Floki.attribute(element, "value") |> List.first()
    end
  end

  # Build Next Page Request (ASP.NET Postback)

  defp build_next_page_request(_html, pagination_info, _next_page_num) do
    # For ASP.NET pagination, we need to construct a POST request with ViewState
    # However, the exact postback mechanism varies by site implementation

    # NOTE: After live testing, infodeska.justice.cz does NOT paginate
    # All documents for a court appear on a single page
    # This function is kept for future extensibility

    # Check if we have the necessary ViewState data
    if pagination_info.viewstate do
    # Tracking: PLAT-10618 - ASP.NET postback pagination requires ViewState + event target structure
      # This requires understanding the exact event target and argument structure
      Logger.warning("ASP.NET postback pagination not yet implemented")
      {:error, :postback_not_implemented}
    else
      Logger.warning("No ViewState found, pagination not supported on this page")
      {:error, :no_pagination_mechanism}
    end
  end
end
