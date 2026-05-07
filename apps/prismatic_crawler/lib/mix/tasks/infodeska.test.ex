# credo:disable-for-this-file Credo.Check.Warning.IoPutsInProduction
# Why: Mix task — test/validation tooling for registry testing.
defmodule Mix.Tasks.Infodeska.Test do
  @moduledoc """
  Test task for InfodeskaJustice crawler functionality.

  Tests both legacy GenServer and new Broadway architecture.
  Verifies end-to-end pipeline: discovery → extraction → PDF download → Meilisearch indexing

  Usage:
    # Test legacy crawler (quick test)
    mix infodeska.test --legacy --courts 2 --docs 5

    # Test new Broadway pipeline (full test)
    mix infodeska.test --broadway --courts 3 --docs 10

    # Test Meilisearch connection only
    mix infodeska.test --meilisearch-only
  """

  use Mix.Task
  require Logger

  alias PrismaticCrawler.HttpClient
  alias PrismaticCrawler.{InfodeskaJusticeCrawler, InfodeskaJusticeCrawlerV2}

  @shortdoc "Test InfodeskaJustice crawler functionality"

  defp ensure_state_manager_started do
    case Process.whereis(PrismaticCrawler.StateManager) do
      nil ->
        # Start StateManager manually for mix tasks
        case GenServer.start_link(PrismaticCrawler.StateManager, [], name: PrismaticCrawler.StateManager) do
          {:ok, _pid} ->
            IO.puts("   StateManager started successfully")
            :ok
          {:error, {:already_started, _pid}} ->
            :ok
          {:error, reason} ->
            IO.puts("   Warning: Failed to start StateManager: #{inspect(reason)}")
            :ok
        end

      _pid ->
        :ok  # Already started
    end
  end

  defp ensure_registry_started do
    case Process.whereis(PrismaticCrawler.SessionRegistry) do
      nil ->
        # Start SessionRegistry manually for mix tasks
        case Registry.start_link(keys: :unique, name: PrismaticCrawler.SessionRegistry) do
          {:ok, _pid} ->
            IO.puts("   SessionRegistry started successfully")
            :ok
          {:error, {:already_started, _pid}} ->
            :ok
          {:error, reason} ->
            IO.puts("   Warning: Failed to start SessionRegistry: #{inspect(reason)}")
            :ok
        end

      _pid ->
        :ok  # Already started
    end
  end

  defp ensure_finch_started do
    case Process.whereis(PrismaticCrawler.Finch) do
      nil ->
        # Start Finch pool manually for mix tasks
        finch_config = [
          name: PrismaticCrawler.Finch,
          pools: %{
            :default => [
              size: 10,
              count: 2,
              conn_opts: [
                timeout: 30_000,
                receive_timeout: 30_000
              ]
            ]
          }
        ]

        case Finch.start_link(finch_config) do
          {:ok, _pid} ->
            IO.puts("   Finch HTTP client started successfully")
            :ok
          {:error, {:already_started, _pid}} ->
            :ok
          {:error, reason} ->
            IO.puts("   Warning: Failed to start Finch: #{inspect(reason)}")
            :ok
        end

      _pid ->
        :ok  # Already started
    end
  end

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    # Ensure all required applications are started in correct order
    Application.ensure_all_started(:telemetry)
    Application.ensure_all_started(:finch)
    Application.ensure_all_started(:ex_rated)
    Application.ensure_all_started(:prismatic_crawler)

    # Start required services for mix tasks
    ensure_finch_started()
    ensure_registry_started()
    ensure_state_manager_started()

    {opts, _args, _invalid} = OptionParser.parse(args,
      switches: [
        legacy: :boolean,
        broadway: :boolean,
        meilisearch_only: :boolean,
        courts: :integer,
        docs: :integer,
        storage: :string,
        verbose: :boolean
      ],
      aliases: [
        l: :legacy,
        b: :broadway,
        m: :meilisearch_only,
        c: :courts,
        d: :docs,
        v: :verbose
      ]
    )

    # Configure logging
    if Keyword.get(opts, :verbose) do
      Logger.configure(level: :debug)
    end

    # Run tests
    cond do
      Keyword.get(opts, :meilisearch_only) ->
        test_meilisearch_connection()

      Keyword.get(opts, :broadway) ->
        test_broadway_pipeline(opts)

      true ->
        # Default to legacy crawler if no other mode specified
        test_legacy_crawler(opts)
    end
  end

  defp test_meilisearch_connection do
    IO.puts("\n🔍 Testing Meilisearch connection at http://localhost:7700...")

    case HttpClient.get("http://localhost:7700/health") do
      {:ok, %{status: 200, body: body}} ->
        IO.puts("✅ Meilisearch is running")

        # Only print response if it's printable text
        if String.printable?(body) and String.length(body) < 200 do
          IO.puts("   Response: #{body}")
        else
          IO.puts("   Response: [#{byte_size(body)} bytes received]")
        end

        # Test index creation
        test_index_creation()

      {:error, reason} ->
        IO.puts("❌ Meilisearch connection failed: #{inspect(reason)}")
        IO.puts("   Make sure Meilisearch is running on localhost:7700")
        IO.puts("   Run: docker run -it --rm -p 7700:7700 getmeili/meilisearch")

        System.halt(1)
    end
  end

  defp test_index_creation do
    IO.puts("\n📊 Testing index creation...")

    index_config = %{
      uid: "test_infodeska",
      primaryKey: "id"
    }

    case HttpClient.post(
      "http://localhost:7700/indexes",
      Jason.encode!(index_config),
      [{"Content-Type", "application/json"}]
    ) do
      {:ok, %{status: status}} when status in [201, 202] ->
        IO.puts("✅ Index creation successful")

        # Test document indexing
        test_document = %{
          id: "test_doc_#{:os.system_time(:seconds)}",
          court_name: "Test Court",
          case_number: "TEST-123/2025",
          pdf_text: "This is a test document for InfodeskaJustice crawler."
        }

        case HttpClient.post(
          "http://localhost:7700/indexes/test_infodeska/documents",
          Jason.encode!([test_document]),
          [{"Content-Type", "application/json"}]
        ) do
          {:ok, %{status: 202}} ->
            IO.puts("✅ Document indexing successful")
            IO.puts("   Test document indexed successfully")

          {:error, reason} ->
            IO.puts("⚠️  Document indexing failed: #{inspect(reason)}")
        end

      {:ok, %{status: 400, body: body}} ->
        case Jason.decode(body) do
          {:ok, %{"code" => "index_already_exists"}} ->
            IO.puts("✅ Index already exists (OK)")
          _ ->
            IO.puts("⚠️  Index creation issue: #{body}")
        end

      {:error, reason} ->
        IO.puts("❌ Index creation failed: #{inspect(reason)}")
    end
  end

  defp test_legacy_crawler(opts) do
    max_courts = Keyword.get(opts, :courts, 2)
    max_docs = Keyword.get(opts, :docs, 5)
    storage_path = Keyword.get(opts, :storage, "./tmp/test_legacy")

    IO.puts("\n🚀 Testing Legacy GenServer Crawler")
    IO.puts("   Max courts: #{max_courts}")
    IO.puts("   Max docs per court: #{max_docs}")
    IO.puts("   Storage: #{storage_path}")

    # Ensure Meilisearch is available
    test_meilisearch_connection()

    # Start crawler
    {:ok, session_id} = InfodeskaJusticeCrawler.start_crawl(
      max_courts: max_courts,
      max_docs_per_court: max_docs,
      download_pdfs: true,
      index_to_meilisearch: true,
      storage_path: storage_path
    )

    IO.puts("   Session ID: #{session_id}")

    # Monitor progress
    monitor_crawler_progress(session_id, :legacy)
  end

  defp test_broadway_pipeline(opts) do
    max_courts = Keyword.get(opts, :courts, 3)
    max_docs = Keyword.get(opts, :docs, 10)
    storage_path = Keyword.get(opts, :storage, "./tmp/test_broadway")

    IO.puts("\n🎭 Testing Broadway Pipeline Crawler")
    IO.puts("   Max courts: #{max_courts}")
    IO.puts("   Max docs per court: #{max_docs}")
    IO.puts("   Storage: #{storage_path}")

    # Ensure Meilisearch is available
    test_meilisearch_connection()

    # Start Broadway crawler
    {:ok, session_id} = InfodeskaJusticeCrawlerV2.start_crawl(
      max_courts: max_courts,
      max_docs_per_court: max_docs,
      meilisearch_url: "http://localhost:7700",
      storage_path: storage_path
    )

    IO.puts("   Session ID: #{session_id}")

    # Monitor progress
    monitor_crawler_progress(session_id, :broadway)
  end

  defp monitor_crawler_progress(session_id, type) do
    IO.puts("\n📊 Monitoring crawler progress...")

    monitor_loop(session_id, type, 0)
  end

  defp monitor_loop(session_id, type, iteration) do
    if iteration > 30 do  # Max 5 minutes
      IO.puts("\n⏰ Monitoring timeout (5 minutes)")
      :timeout
    else
      progress = case type do
        :legacy -> InfodeskaJusticeCrawler.get_progress(session_id)
        :broadway -> InfodeskaJusticeCrawlerV2.get_progress(session_id)
      end

      handle_progress_response(progress, session_id, type, iteration)
    end
  end

  defp handle_progress_response(progress, session_id, type, iteration) do
    case progress do
      {:error, :not_found} ->
        IO.puts("❌ Session not found")

      %{status: :completed} ->
        IO.puts("\n✅ Crawler completed successfully!")
        print_final_stats(session_id, type)

      %{status: :failed} ->
        IO.puts("\n❌ Crawler failed")

      %{status: status} = progress ->
        print_progress_update(progress, iteration)

        if status in [:running, :in_progress, :crawling] do
          # ARCHER SUPREME: Replace blocking sleep with async receive pattern
          Process.send_after(self(), :continue_monitoring, 10_000)

          receive do
            :continue_monitoring ->
              monitor_loop(session_id, type, iteration + 1)
          after
            15_000 ->  # Safety timeout (10s + 5s buffer)
              IO.puts("\n⚠️  Monitoring timeout after 15 seconds")
              monitor_loop(session_id, type, iteration + 1)
          end
        else
          IO.puts("\n✅ Crawler finished with status: #{status}")
          print_final_stats(session_id, type)
        end
    end
  end

  defp print_progress_update(progress, iteration) do
    courts = Map.get(progress, :courts, %{})
    total = Map.get(courts, :total, 0)
    processed = Map.get(courts, :processed, 0)

    IO.write("\r[#{iteration * 10}s] Courts: #{processed}/#{total} | Status: #{Map.get(progress, :status)}")
    # Note: IO.flush/0 is not available in this Elixir version
  end

  defp print_final_stats(session_id, type) do
    IO.puts("\n\n📈 Final Statistics:")

    case type do
      :legacy ->
        case InfodeskaJusticeCrawler.get_progress(session_id) do
          progress when is_map(progress) ->
            print_legacy_stats(progress)
          _ ->
            IO.puts("   Could not retrieve final stats")
        end

      :broadway ->
        case InfodeskaJusticeCrawlerV2.get_statistics(session_id) do
          stats when is_map(stats) ->
            print_broadway_stats(stats)
          _ ->
            IO.puts("   Could not retrieve final stats")
        end
    end

    # Check storage
    check_storage_results()

    # Check Meilisearch
    check_meilisearch_results()
  end

  defp print_legacy_stats(progress) do
    courts = Map.get(progress, :courts, %{})
    documents = Map.get(progress, :documents, %{})

    IO.puts("   Courts processed: #{Map.get(courts, :processed, 0)}/#{Map.get(courts, :total, 0)}")
    IO.puts("   Documents found: #{Map.get(documents, :total, 0)}")
    IO.puts("   Documents downloaded: #{Map.get(documents, :downloaded, 0)}")
    IO.puts("   Documents indexed: #{Map.get(documents, :indexed, 0)}")
    IO.puts("   Elapsed: #{Map.get(progress, :elapsed_seconds, 0)}s")
  end

  defp print_broadway_stats(stats) do
    config = Map.get(stats, :configuration, %{})
    storage = Map.get(stats, :storage_stats, %{})

    IO.puts("   Max courts configured: #{Map.get(config, :max_courts, "unlimited")}")
    IO.puts("   Storage path: #{Map.get(config, :storage_path)}")
    IO.puts("   Files created: #{Map.get(storage, :total_files, 0)}")
    IO.puts("   PDF files: #{Map.get(storage, :pdf_files, 0)}")
    IO.puts("   JSON files: #{Map.get(storage, :json_files, 0)}")
    IO.puts("   Storage size: #{Map.get(storage, :total_size_mb, 0)} MB")
    IO.puts("   Runtime: #{Map.get(stats, :uptime_seconds, 0)}s")
  end

  defp check_storage_results do
    IO.puts("\n📁 Storage Results:")

    for path <- ["./tmp/test_legacy", "./tmp/test_broadway", "./tmp/infodeska_justice_cz"] do
      if File.exists?(path) do
        file_count = count_files(path)
        size_mb = calculate_size_mb(path)

        IO.puts("   #{path}: #{file_count} files, #{size_mb} MB")
      end
    end
  end

  defp check_meilisearch_results do
    IO.puts("\n🔍 Meilisearch Results:")

    case HttpClient.get("http://localhost:7700/indexes/infodeska_justice_cz/stats") do
      {:ok, %{status: 200, body: body}} ->
        case Jason.decode(body) do
          {:ok, stats} ->
            doc_count = Map.get(stats, "numberOfDocuments", 0)
            IO.puts("   Index: infodeska_justice_cz")
            IO.puts("   Documents indexed: #{doc_count}")

          _ ->
            IO.puts("   Could not parse Meilisearch stats")
        end

      {:error, reason} ->
        IO.puts("   Meilisearch check failed: #{inspect(reason)}")
    end
  end

  defp count_files(path) do
    path
    |> Path.join("**/*")
    |> Path.wildcard()
    |> Enum.count(fn p -> File.regular?(p) end)
  rescue
    _ -> 0
  end

  defp calculate_size_mb(path) do
    size = path
    |> Path.join("**/*")
    |> Path.wildcard()
    |> Enum.reduce(0, fn file_path, acc ->
      case File.stat(file_path) do
        {:ok, %{size: size}} -> acc + size
        _ -> acc
      end
    end)

    div(size, 1024 * 1024)
  rescue
    _ -> 0
  end
end
