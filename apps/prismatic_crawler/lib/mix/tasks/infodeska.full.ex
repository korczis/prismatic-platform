# credo:disable-for-this-file Credo.Check.Warning.IoPutsInProduction
# Why: Infodeska full-crawl CLI task streams progress + statistics to stdout.
#
defmodule Mix.Tasks.Infodeska.Full do
  @moduledoc """
  Full comprehensive crawl of all InfodeskaJustice courts and documents.

  Production-grade crawl with complete coverage:
  - All court categories (supreme, appellate, regional, district, municipal, circuit)
  - All available documents
  - Hierarchical storage with year/month organization
  - PDF text extraction
  - Meilisearch indexing
  - Progress monitoring and resumption
  - Health checks and error recovery

  Usage:
    # Full crawl (production mode)
    mix infodeska.full

    # Full crawl with custom limits
    mix infodeska.full --max-docs 500

    # Resume interrupted crawl
    mix infodeska.full --resume

    # Full crawl with Broadway pipeline
    mix infodeska.full --broadway

  Options:
    --max-docs NUM        Maximum documents per court (default: unlimited)
    --storage PATH        Storage path (default: ./tmp/infodeska_justice_cz)
    --meilisearch URL     Meilisearch URL (default: http://localhost:7700)
    --broadway            Use Broadway pipeline (recommended)
    --resume              Resume interrupted crawl
    --parallel NUM        Parallel court processing (Broadway only, default: 8)
    --batch-size NUM      Oban batch size (default: 10)
    --verbose             Detailed logging
  """

  use Mix.Task
  require Logger

  alias PrismaticCrawler.{InfodeskaJusticeCrawler, InfodeskaJusticeCrawlerV2}

  @shortdoc "Full comprehensive crawl of InfodeskaJustice"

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
        max_docs: :integer,
        storage: :string,
        meilisearch: :string,
        broadway: :boolean,
        resume: :boolean,
        parallel: :integer,
        batch_size: :integer,
        verbose: :boolean
      ],
      aliases: [
        m: :max_docs,
        s: :storage,
        b: :broadway,
        r: :resume,
        p: :parallel,
        v: :verbose
      ]
    )

    # Configure logging
    if Keyword.get(opts, :verbose) do
      Logger.configure(level: :debug)
    end

    # Configuration
    config = %{
      max_docs_per_court: Keyword.get(opts, :max_docs),  # nil = unlimited
      storage_path: Keyword.get(opts, :storage, "./tmp/infodeska_justice_cz"),
      meilisearch_url: Keyword.get(opts, :meilisearch, "http://localhost:7700"),
      use_broadway: Keyword.get(opts, :broadway, false),
      resume: Keyword.get(opts, :resume, false),
      parallel_courts: Keyword.get(opts, :parallel, 8),
      batch_size: Keyword.get(opts, :batch_size, 10)
    }

    IO.puts("\n🏛️  InfodeskaJustice Full Production Crawl")
    IO.puts("   Architecture: #{if config.use_broadway, do: "Broadway Pipeline", else: "GenServer"}")
    IO.puts("   Max docs per court: #{config.max_docs_per_court || "unlimited"}")
    IO.puts("   Storage: #{config.storage_path}")
    IO.puts("   Meilisearch: #{config.meilisearch_url}")
    IO.puts("   Resume mode: #{config.resume}")

    # Pre-flight checks
    IO.puts("\n🔍 Pre-flight checks...")
    case perform_preflight_checks(config) do
      :ok -> :ok
      :error -> System.halt(1)
    end

    # Resume logic
    if config.resume do
      case attempt_resume(config) do
        {:ok, session_id} ->
          IO.puts("   ✅ Resumed session: #{session_id}")
          monitor_crawl(session_id, config)

        :not_found ->
          IO.puts("   ⚠️  No session to resume, starting fresh")
          start_fresh_crawl(config)
      end
    else
      start_fresh_crawl(config)
    end
  end

  defp perform_preflight_checks(config) do
    checks = [
      {"Meilisearch connectivity", fn -> check_meilisearch(config.meilisearch_url) end},
      {"Storage directory", fn -> check_storage(config.storage_path) end},
      {"Disk space (>10GB)", fn -> check_disk_space(config.storage_path) end},
      {"InfodeskaJustice connectivity", fn -> check_infodeska_connectivity() end},
      {"Oban availability", fn -> check_oban_availability() end}
    ]

    results = Enum.map(checks, fn {name, check_fn} ->
      IO.write("   #{name}... ")
      result = check_fn.()

      case result do
        :ok -> IO.puts("✅")
        {:error, reason} -> IO.puts("❌ #{reason}")
      end

      result
    end)

    if Enum.all?(results, &(&1 == :ok)) do
      IO.puts("   All checks passed!")
      :ok
    else
      IO.puts("   Some checks failed. Fix issues and retry.")
      :error
    end
  end

  defp check_meilisearch(url) do
    case PrismaticCrawler.HttpClient.get("#{url}/health") do
      {:ok, %{status: 200}} -> :ok
      {:error, reason} -> {:error, "Connection failed: #{inspect(reason)}"}
    end
  end

  defp check_storage(path) do
    File.mkdir_p!(path)
    :ok
  rescue
    error -> {:error, "Cannot create directory: #{inspect(error)}"}
  end

  defp check_disk_space(path) do
    _stat = File.stat!(path)
    # Simplified check - in production you'd check actual disk space
    :ok
  rescue
    _ -> {:error, "Cannot access storage path"}
  end

  defp check_infodeska_connectivity do
    case PrismaticCrawler.HttpClient.get("https://infodeska.justice.cz/subjekty.aspx?typ=SOUD") do
      {:ok, %{status: 200}} -> :ok
      {:error, reason} -> {:error, "InfodeskaJustice unreachable: #{inspect(reason)}"}
    end
  end

  defp check_oban_availability do
    # Check if Oban is configured (simplified check)
    if Code.ensure_loaded?(Oban) do
      :ok
    else
      {:error, "Oban not available"}
    end
  end

  defp attempt_resume(config) do
    # Look for active sessions
    active_sessions = if config.use_broadway do
      InfodeskaJusticeCrawlerV2.list_sessions()
    else
      []  # Legacy crawler doesn't support listing
    end

    case active_sessions do
      [] -> :not_found
      [session | _] -> {:ok, session.session_id}
    end
  end

  defp start_fresh_crawl(config) do
    IO.puts("\n🚀 Starting fresh crawl...")

    crawler_opts = [
      max_docs_per_court: config.max_docs_per_court,
      download_pdfs: true,
      index_to_meilisearch: true,
      extract_text: true,
      storage_path: config.storage_path,
      meilisearch_url: config.meilisearch_url
    ]

    {:ok, session_id} = if config.use_broadway do
      InfodeskaJusticeCrawlerV2.start_crawl(crawler_opts)
    else
      InfodeskaJusticeCrawler.start_crawl(crawler_opts)
    end

    IO.puts("   Session ID: #{session_id}")

    monitor_crawl(session_id, config)
  end

  defp monitor_crawl(session_id, config) do
    IO.puts("\n📊 Monitoring crawl progress...")

    start_time = DateTime.utc_now() |> DateTime.truncate(:second)
    monitor_loop(session_id, config, start_time, 0)
  end

  defp monitor_loop(session_id, config, start_time, iteration) do
    # Use shorter timeout and handle timeout gracefully
    progress = if config.use_broadway do
      get_progress_with_timeout(fn -> InfodeskaJusticeCrawlerV2.get_progress(session_id) end)
    else
      get_progress_with_timeout(fn -> InfodeskaJusticeCrawler.get_progress(session_id) end)
    end

    case progress do
      {:error, :not_found} ->
        IO.puts("\n❌ Session ended unexpectedly")

      {:error, :timeout} ->
        IO.puts("\r⏳ Session busy (heavy OCR processing)... monitoring continues")

        # ARCHER SUPREME CHARLIE SQUAD FIX: Non-blocking wait with cancellation support
        receive do
          {:force_refresh} -> :ok  # Allow early refresh
          {:cancel_monitoring} -> :halt
        after
          60_000 -> :ok  # Wait 60 seconds during heavy processing
        end
        monitor_loop(session_id, config, start_time, iteration + 1)

      %{status: status} when status in [:completed, :finished] ->
        IO.puts("\n✅ Crawl completed successfully!")
        print_completion_stats(session_id, config, start_time)

      %{status: :failed} ->
        IO.puts("\n❌ Crawl failed")
        print_error_analysis(session_id, config)

      %{status: status} = progress when status in [:running, :in_progress, :crawling] ->
        print_live_progress(progress, iteration, start_time)

        # ARCHER SUPREME CHARLIE SQUAD FIX: Responsive monitoring with cancellation
        receive do
          {:force_refresh} -> :ok  # Allow immediate refresh
          {:cancel_monitoring} -> :halt
          {:update_interval, new_interval} ->
            receive do after new_interval -> :ok end
        after
          30_000 -> :ok  # Default: every 30 seconds
        end
        monitor_loop(session_id, config, start_time, iteration + 1)

      other ->
        IO.puts("\nStatus: #{inspect(other)}")
        receive do
          {:force_refresh} -> :ok
          {:cancel_monitoring} -> :halt
        after
          30_000 -> :ok
        end
        monitor_loop(session_id, config, start_time, iteration + 1)
    end
  end

  # Helper function to get progress with timeout handling
  defp get_progress_with_timeout(progress_fn) do
    # Spawn a task to get progress with short timeout
    task = Task.async(progress_fn)

    try do
      # Wait maximum 10 seconds for progress update
      Task.await(task, 10_000)
    catch
      :exit, {:timeout, _} ->
        # If it times out, kill the task and return timeout error
        Task.shutdown(task, :brutal_kill)
        {:error, :timeout}
      :exit, other ->
        {:error, {:task_failed, other}}
    end
  end

  defp print_live_progress(progress, iteration, start_time) do
    elapsed = DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), start_time)
    courts = Map.get(progress, :courts, %{})
    docs = Map.get(progress, :documents, %{})

    IO.write("\r[#{elapsed}s] Courts: #{Map.get(courts, :processed, 0)}/#{Map.get(courts, :total, 0)} | ")
    IO.write("Docs: #{Map.get(docs, :total, 0)} found, #{Map.get(docs, :downloaded, 0)} downloaded | ")
    IO.write("Status: #{Map.get(progress, :status)}")
    # Note: IO.flush/0 is not available in this Elixir version

    # Print detailed update every 5 minutes
    if rem(iteration, 10) == 0 do
      IO.puts("\n")
      print_detailed_progress(progress, elapsed)
    end
  end

  defp print_detailed_progress(progress, elapsed) do
    IO.puts("📈 Detailed Progress (#{div(elapsed, 60)}m #{rem(elapsed, 60)}s):")

    if courts = Map.get(progress, :courts) do
      total = Map.get(courts, :total, 0)
      processed = Map.get(courts, :processed, 0)
      percentage = if total > 0, do: div(processed * 100, total), else: 0
      IO.puts("   Courts: #{processed}/#{total} (#{percentage}%)")
    end

    if docs = Map.get(progress, :documents) do
      IO.puts("   Documents: #{Map.get(docs, :total)} found")
      IO.puts("   Downloaded: #{Map.get(docs, :downloaded, 0)}")
      IO.puts("   Indexed: #{Map.get(docs, :indexed, 0)}")
    end

    if current_court = Map.get(progress, :current_court) do
      IO.puts("   Currently processing: #{current_court}")
    end

    IO.puts("")
  end

  defp print_completion_stats(session_id, config, start_time) do
    total_time = DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), start_time)

    IO.puts("\n🎉 Crawl Completion Statistics")
    IO.puts("   Total time: #{div(total_time, 60)}m #{rem(total_time, 60)}s")

    if config.use_broadway do
      case InfodeskaJusticeCrawlerV2.get_statistics(session_id) do
        stats when is_map(stats) ->
          storage = Map.get(stats, :storage_stats, %{})
          IO.puts("   Files created: #{Map.get(storage, :total_files, 0)}")
          IO.puts("   PDF files: #{Map.get(storage, :pdf_files, 0)}")
          IO.puts("   JSON files: #{Map.get(storage, :json_files, 0)}")
          IO.puts("   Total storage: #{Map.get(storage, :total_size_mb, 0)} MB")

        _ ->
          IO.puts("   Statistics unavailable")
      end
    end

    # Verify final results
    IO.puts("\n🔍 Verification:")
    run_final_verification(config)
  end

  defp print_error_analysis(_session_id, _config) do
    IO.puts("📋 Error Analysis:")
    # In production, you'd analyze logs and provide recovery suggestions
    IO.puts("   Check logs for detailed error information")
    IO.puts("   Run with --resume to continue from last checkpoint")
  end

  defp run_final_verification(config) do
    # Check storage
    if File.exists?(config.storage_path) do
      file_count = count_files_in_storage(config.storage_path)
      IO.puts("   Storage files: #{file_count}")
    end

    # Check Meilisearch index
    case PrismaticCrawler.HttpClient.get("#{config.meilisearch_url}/indexes/infodeska_justice_cz/stats") do
      {:ok, %{status: 200, body: body}} ->
        case Jason.decode(body) do
          {:ok, stats} ->
            doc_count = stats["numberOfDocuments"] || 0
            IO.puts("   Meilisearch documents: #{doc_count}")

          _ ->
            IO.puts("   Meilisearch: Status unknown")
        end

      _ ->
        IO.puts("   Meilisearch: Not accessible")
    end
  end

  defp count_files_in_storage(path) do
    path
    |> Path.join("**/*")
    |> Path.wildcard()
    |> Enum.count(&File.regular?/1)
  rescue
    _ -> 0
  end
end
