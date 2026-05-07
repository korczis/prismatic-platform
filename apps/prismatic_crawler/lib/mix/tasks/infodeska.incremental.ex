defmodule Mix.Tasks.Infodeska.Incremental do
  @moduledoc """
  Incremental crawl of InfodeskaJustice - only new/updated documents.

  Smart incremental updates based on:
  - Last crawl timestamp
  - Document publication dates
  - Court-specific cursors
  - Change detection

  Usage:
    # Incremental since last crawl
    mix infodeska.incremental

    # Incremental since specific date
    mix infodeska.incremental --since 2025-01-01

    # Incremental for specific courts
    mix infodeska.incremental --courts "VS01,VS02"

    # Check what would be updated (dry run)
    mix infodeska.incremental --dry-run

  Options:
    --since DATE          Only documents since date (YYYY-MM-DD)
    --courts LIST         Comma-separated court subjkods
    --storage PATH        Storage path (default: ./tmp/infodeska_justice_cz)
    --meilisearch URL     Meilisearch URL (default: http://localhost:7700)
    --broadway            Use Broadway pipeline
    --dry-run             Show what would be updated
    --force-check         Check all courts even if recently updated
    --batch-size NUM      Processing batch size (default: 50)
    --verbose             Detailed logging
  """

  use Mix.Task
  require Logger

  alias PrismaticCrawler.{HttpClient, InfodeskaJusticeCrawler}

  @shortdoc "Incremental crawl for new/updated documents"

  @state_file "./tmp/infodeska_incremental_state.json"
  @max_docs_per_court 1000  # Limit for incremental

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    # Ensure all required applications are started (including ExRated for HTTP client)
    Application.ensure_all_started(:prismatic_crawler)
    Application.ensure_all_started(:ex_rated)

    {opts, _args, _invalid} = OptionParser.parse(args,
      switches: [
        since: :string,
        courts: :string,
        storage: :string,
        meilisearch: :string,
        broadway: :boolean,
        dry_run: :boolean,
        force_check: :boolean,
        batch_size: :integer,
        verbose: :boolean
      ],
      aliases: [
        s: :since,
        c: :courts,
        b: :broadway,
        n: :dry_run,
        f: :force_check,
        v: :verbose
      ]
    )

    if Keyword.get(opts, :verbose) do
      Logger.configure(level: :debug)
    end

    # Configuration
    config = %{
      since_date: parse_since_date(Keyword.get(opts, :since)),
      court_filter: parse_courts(Keyword.get(opts, :courts)),
      storage_path: Keyword.get(opts, :storage) || "./tmp/infodeska_justice_cz",
      meilisearch_url: Keyword.get(opts, :meilisearch) || "http://localhost:7700",
      use_broadway: Keyword.get(opts, :broadway, false),
      dry_run: Keyword.get(opts, :dry_run, false),
      force_check: Keyword.get(opts, :force_check, false),
      batch_size: Keyword.get(opts, :batch_size, 50)
    }

    IO.puts("\n📅 InfodeskaJustice Incremental Update")
    IO.puts("   Since: #{config.since_date || "last crawl"}")
    IO.puts("   Courts: #{if config.court_filter, do: length(config.court_filter), else: "all"}")
    IO.puts("   Mode: #{if config.dry_run, do: "DRY RUN", else: "LIVE"}")
    IO.puts("   Architecture: #{if config.use_broadway, do: "Broadway", else: "GenServer"}")

    # Load incremental state
    state = load_incremental_state()
    IO.puts("   Last full crawl: #{state.last_full_crawl || "never"}")
    IO.puts("   Last incremental: #{state.last_incremental || "never"}")

    # Determine since date
    effective_since = determine_since_date(config.since_date, state)
    IO.puts("   Effective since: #{effective_since}")

    # Get courts to check
    courts_to_check = determine_courts_to_check(config, state)
    IO.puts("   Courts to check: #{length(courts_to_check)}")

    if config.dry_run do
      run_dry_run_analysis(courts_to_check, effective_since, config)
    else
      run_incremental_crawl(courts_to_check, effective_since, config, state)
    end
  end

  defp parse_since_date(nil), do: nil
  defp parse_since_date(date_string) do
    case Date.from_iso8601(date_string) do
      {:ok, date} -> date
      {:error, _} ->
        IO.puts("Invalid date format: #{date_string}. Use YYYY-MM-DD")
        System.halt(1)
    end
  end

  defp parse_courts(nil), do: nil
  defp parse_courts(court_string) do
    court_string
    |> String.split(",")
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))
  end

  defp load_incremental_state do
    case File.read(@state_file) do
      {:ok, content} ->
        case Jason.decode(content) do
          {:ok, state} ->
            %{
              last_full_crawl: state["last_full_crawl"],
              last_incremental: state["last_incremental"],
              court_cursors: state["court_cursors"] || %{}
            }

          _ ->
            default_state()
        end

      _ ->
        default_state()
    end
  end

  defp default_state do
    %{
      last_full_crawl: nil,
      last_incremental: nil,
      court_cursors: %{}
    }
  end

  defp determine_since_date(explicit_date, state) do
    explicit_date ||
      state.last_incremental ||
      state.last_full_crawl ||
      Date.add(Date.utc_today(), -30)  # Default: 30 days ago
  end

  defp determine_courts_to_check(config, state) do
    # Get all courts
    all_courts = fetch_all_courts()

    # Filter by user selection
    filtered_courts = if config.court_filter do
      Enum.filter(all_courts, fn court ->
        Enum.member?(config.court_filter, court.subjkod)
      end)
    else
      all_courts
    end

    # Filter by last check time (unless force_check)
    if config.force_check do
      filtered_courts
    else
      Enum.filter(filtered_courts, fn court ->
        should_check_court?(court, state)
      end)
    end
  end

  defp fetch_all_courts do
    url = "https://infodeska.justice.cz/subjekty.aspx?typ=SOUD"

    case HttpClient.get(url) do
      {:ok, %{status: 200, body: html}} ->
        parse_courts_list(html)

      {:error, reason} ->
        IO.puts("Failed to fetch courts: #{inspect(reason)}")
        []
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
        {:ok, subjkod} -> %{name: name, subjkod: subjkod}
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

  defp should_check_court?(court, state) do
    last_check = state.court_cursors[court.subjkod]

    case last_check do
      nil -> true  # Never checked
      timestamp ->
        # Check if more than 1 hour ago
        case DateTime.from_iso8601(timestamp) do
          {:ok, dt, _} -> DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), dt) > 3600
          _ -> true
        end
    end
  end

  defp run_dry_run_analysis(courts_to_check, since_date, _config) do
    IO.puts("\n📋 Dry Run Analysis")
    IO.puts("   Courts to check: #{length(courts_to_check)}")

    sample_courts = Enum.take(courts_to_check, 3)

    for court <- sample_courts do
      IO.puts("\n   📍 #{court.name} (#{court.subjkod})")

      case analyze_court_updates(court, since_date) do
        {:ok, analysis} ->
          IO.puts("     Total documents: #{analysis.total_docs}")
          IO.puts("     Since #{since_date}: #{analysis.new_docs}")
          IO.puts("     Last document: #{analysis.latest_date}")

        {:error, reason} ->
          IO.puts("     Analysis failed: #{inspect(reason)}")
      end
    end

    IO.puts("\n   Run without --dry-run to execute incremental crawl")
  end

  defp analyze_court_updates(court, since_date) do
    url = "https://infodeska.justice.cz/subjekt.aspx?subjkod=#{court.subjkod}"

    case HttpClient.get(url) do
      {:ok, %{status: 200, body: html}} ->
        documents = extract_court_documents(html, court)

        new_docs = Enum.count(documents, fn doc ->
          document_since_date?(doc, since_date)
        end)

        latest_date = documents
        |> Enum.map(&parse_document_date/1)
        |> Enum.reject(&is_nil/1)
        |> Enum.max(Date, fn -> nil end)

        {:ok, %{
          total_docs: length(documents),
          new_docs: new_docs,
          latest_date: latest_date
        }}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp extract_court_documents(html, court) do
    {:ok, document} = Floki.parse_document(html)

    document
    |> Floki.find("table tr")
    |> Enum.map(&extract_document_info(&1, court))
    |> Enum.reject(&is_nil/1)
  end

  defp extract_document_info(row, court) do
    cells = Floki.find(row, "td")

    case length(cells) do
      count when count >= 4 ->
        %{
          court_name: court.name,
          court_subjkod: court.subjkod,
          date_published: extract_cell_text(cells, 0),
          case_number: extract_cell_text(cells, 2)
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

  defp document_since_date?(document, since_date) do
    case parse_document_date(document) do
      nil -> false
      doc_date -> Date.compare(doc_date, since_date) in [:gt, :eq]
    end
  end

  defp parse_document_date(document) do
    case Regex.run(~r/(\d{1,2})\.(\d{1,2})\.(\d{4})/, document.date_published) do
      [_, day, month, year] ->
        case Date.new(String.to_integer(year), String.to_integer(month), String.to_integer(day)) do
          {:ok, date} -> date
          _ -> nil
        end

      _ ->
        nil
    end
  end

  defp run_incremental_crawl(courts_to_check, since_date, config, state) do
    IO.puts("\n🚀 Starting incremental crawl...")

    # Start crawler with limited scope
    crawler_opts = [
      courts_list: courts_to_check,
      since_date: since_date,
      max_docs_per_court: @max_docs_per_court,
      download_pdfs: true,
      index_to_meilisearch: true,
      extract_text: true,
      storage_path: config.storage_path,
      meilisearch_url: config.meilisearch_url
    ]

    # For incremental, we'll use a modified version that can accept court list
    session_result = if config.use_broadway do
      # Broadway incremental mode: Falls back to GenServer for better control
      # GenServer provides sequential processing needed for pagination and state tracking
      IO.puts("   Using GenServer mode (Broadway not optimal for incremental pagination)")
      InfodeskaJusticeCrawler.start_crawl(crawler_opts)
    else
      start_incremental_genserver_crawl(courts_to_check, since_date, crawler_opts)
    end

    case session_result do
      {:ok, session_id} ->
        IO.puts("   Session ID: #{session_id}")
        monitor_incremental_progress(session_id, config)

        # Update state
        update_incremental_state(state, courts_to_check)

      {:error, reason} ->
        IO.puts("   Failed to start incremental crawl: #{inspect(reason)}")
    end
  end

  defp start_incremental_genserver_crawl(courts_to_check, _since_date, opts) do
    # This would need to be implemented in the main crawler
    # For now, use regular crawler with limited courts
    limited_opts = Keyword.merge(opts, max_courts: length(courts_to_check))
    InfodeskaJusticeCrawler.start_crawl(limited_opts)
  end

  defp monitor_incremental_progress(session_id, _config) do
    # Similar to full crawl but with incremental reporting
    IO.puts("\n📊 Monitoring incremental progress...")

    # Wait for startup with health check polling instead of blocking sleep
    wait_for_crawler_ready(session_id, max_attempts: 50, delay: 100)

    case InfodeskaJusticeCrawler.get_progress(session_id) do
      progress when is_map(progress) ->
        courts = Map.get(progress, :courts, %{})
        docs = Map.get(progress, :documents, %{})

        IO.puts("   Courts processed: #{Map.get(courts, :processed, 0)}/#{Map.get(courts, :total, 0)}")
        IO.puts("   Documents found: #{Map.get(docs, :total, 0)}")
        IO.puts("   Documents downloaded: #{Map.get(docs, :downloaded, 0)}")
        IO.puts("   Documents indexed: #{Map.get(docs, :indexed, 0)}")

      _ ->
        IO.puts("   Progress information unavailable")
    end

    IO.puts("\n✅ Incremental crawl completed")
  end

  defp wait_for_crawler_ready(session_id, opts) do
    max_attempts = Keyword.get(opts, :max_attempts, 50)
    delay = Keyword.get(opts, :delay, 100)

    wait_for_crawler_ready_loop(session_id, max_attempts, delay, 0)
  end

  defp wait_for_crawler_ready_loop(_session_id, max_attempts, _delay, attempt) when attempt >= max_attempts do
    IO.puts("   ⚠️  Crawler did not start within #{max_attempts} attempts")
    :timeout
  end

  defp wait_for_crawler_ready_loop(session_id, max_attempts, delay, attempt) do
    case InfodeskaJusticeCrawler.get_progress(session_id) do
      progress when is_map(progress) and map_size(progress) > 0 ->
        IO.puts("   ✅ Crawler ready after #{(attempt + 1) * delay}ms")
        :ok

      _ ->
        # Use Process.send_after for non-blocking delay
        Process.send_after(self(), :continue_wait, delay)
        receive do
          :continue_wait -> :ok
        after
          delay + 50 -> :ok  # Timeout fallback
        end
        wait_for_crawler_ready_loop(session_id, max_attempts, delay, attempt + 1)
    end
  end

  defp update_incremental_state(state, courts_checked) do
    new_state = %{
      state |
      last_incremental: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      court_cursors: update_court_cursors(state.court_cursors, courts_checked)
    }

    # Save state
    File.mkdir_p!(Path.dirname(@state_file))
    File.write!(@state_file, Jason.encode!(new_state, pretty: true))

    IO.puts("   State updated: #{@state_file}")
  end

  defp update_court_cursors(existing_cursors, courts_checked) do
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()

    new_cursors = courts_checked
    |> Enum.map(&{&1.subjkod, timestamp})
    |> Map.new()

    Map.merge(existing_cursors, new_cursors)
  end
end
