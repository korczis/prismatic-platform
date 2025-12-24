defmodule PrismaticCrawler.InfodeskaJusticeCrawlerV2 do
  @moduledoc """
  Modern InfodeskaJustice crawler using Broadway+GenStage+Flow+Oban architecture.

  Streamlined API with robust parallel processing:
  - Broadway pipeline for document processing
  - Flow for parallel document extraction
  - Oban for background PDF processing and Meilisearch indexing
  - Project-specific temp storage in ./tmp/infodeska_justice_cz/

  ## Example Usage

      # Start crawl with modern architecture
      {:ok, session_id} = InfodeskaJusticeCrawlerV2.start_crawl(
        max_courts: 10,
        max_docs_per_court: 100,
        meilisearch_url: "http://localhost:7700"
      )

      # Monitor progress
      progress = InfodeskaJusticeCrawlerV2.get_progress(session_id)

      # Get statistics
      stats = InfodeskaJusticeCrawlerV2.get_statistics(session_id)
  """

  use GenServer
  require Logger

  alias PrismaticCrawler.{InfodeskaJusticePipeline, InfodeskaJusticeProducer}

  defstruct [
    :session_id,
    :started_at,
    :pipeline_pid,
    :producer_pid,
    :options,
    :status
  ]

  @doc """
  Start comprehensive crawl with modern architecture.

  ## Options

    * `:max_courts` - Maximum number of courts to crawl (default: all)
    * `:max_docs_per_court` - Maximum documents per court (default: 1000)
    * `:meilisearch_url` - Meilisearch endpoint (default: "http://localhost:7700")
    * `:extract_text` - Extract PDF text (default: true)
    * `:storage_path` - Base storage path (default: "./tmp/infodeska_justice_cz")

  ## Returns

    * `{:ok, session_id}` - Crawl started successfully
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
  Get crawl progress including Broadway pipeline metrics.
  """
  @spec get_progress(String.t()) :: map() | {:error, :not_found}
  def get_progress(session_id) do
    case GenServer.whereis(via_tuple(session_id)) do
      nil -> {:error, :not_found}
      pid -> GenServer.call(pid, :get_progress, 30_000)
    end
  end

  @doc """
  Get detailed crawl statistics.
  """
  @spec get_statistics(String.t()) :: map() | {:error, :not_found}
  def get_statistics(session_id) do
    case GenServer.whereis(via_tuple(session_id)) do
      nil -> {:error, :not_found}
      pid -> GenServer.call(pid, :get_statistics, 30_000)
    end
  end

  @doc """
  Stop crawl session and clean up resources.
  """
  @spec stop_crawl(String.t()) :: :ok
  def stop_crawl(session_id) do
    GenServer.stop(via_tuple(session_id), :normal)
  end

  @doc """
  List all active crawl sessions.
  """
  @spec list_sessions() :: [map()]
  def list_sessions do
    Registry.select(PrismaticCrawler.SessionRegistry, [
      {{:"$1", :"$2", :"$3"}, [], [%{session_id: :"$1", pid: :"$2"}]}
    ])
    |> Enum.map(fn %{session_id: session_id, pid: pid} ->
      try do
        GenServer.call(pid, :get_progress, 5_000)
      catch
        :exit, _ -> %{session_id: session_id, status: :dead}
      end
    end)
  end

  # GenServer Implementation

  @impl true
  def init({session_id, opts}) do
    Logger.info("Starting InfodeskaJustice crawl (v2.0) session: #{session_id}")

    options = parse_options(opts)

    state = %__MODULE__{
      session_id: session_id,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      options: options,
      status: :initializing
    }

    # Start Broadway pipeline
    send(self(), :start_pipeline)

    {:ok, state}
  end

  @impl true
  def handle_info(:start_pipeline, state) do
    Logger.info("Starting Broadway pipeline for session #{state.session_id}")

    # Start Broadway pipeline with session-specific options
    pipeline_options = Map.to_list(state.options)

    case InfodeskaJusticePipeline.start_link(pipeline_options) do
      {:ok, pipeline_pid} ->
        Logger.info("Broadway pipeline started successfully")

        new_state = %{state |
          pipeline_pid: pipeline_pid,
          status: :running
        }

        # Start monitoring pipeline health
        schedule_health_check()

        {:noreply, new_state}

      {:error, reason} ->
        Logger.error("Failed to start Broadway pipeline: #{inspect(reason)}")

        new_state = %{state | status: :failed}
        {:noreply, new_state}
    end
  end

  @impl true
  def handle_info(:health_check, state) do
    # Check if pipeline is still running
    status = if Process.alive?(state.pipeline_pid || self()) do
      :running
    else
      :stopped
    end

    new_state = %{state | status: status}

    # Schedule next health check
    if status == :running do
      schedule_health_check()
    end

    {:noreply, new_state}
  end

  @impl true
  def handle_call(:get_progress, _from, state) do
    # Get producer status
    producer_status = try do
      InfodeskaJusticeProducer.get_status()
    catch
      :exit, _ -> %{status: :unknown}
    end

    # Get Oban job statistics
    oban_stats = get_oban_statistics()

    progress = %{
      session_id: state.session_id,
      status: state.status,
      started_at: state.started_at,
      elapsed_seconds: DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), state.started_at),

      # Producer metrics
      courts: %{
        total: Map.get(producer_status, :total_courts, 0),
        processed: Map.get(producer_status, :processed_courts, 0),
        remaining: Map.get(producer_status, :remaining_courts, 0)
      },

      # Pipeline status
      pipeline_alive: Process.alive?(state.pipeline_pid || self()),

      # Oban job metrics
      pdf_jobs: oban_stats.pdf_jobs,
      indexing_jobs: oban_stats.indexing_jobs,

      # Storage info
      storage_path: state.options.storage_path
    }

    {:reply, progress, state}
  end

  @impl true
  def handle_call(:get_statistics, _from, state) do
    # Get detailed statistics
    stats = %{
      session_id: state.session_id,
      configuration: %{
        max_courts: state.options.max_courts,
        max_docs_per_court: state.options.max_docs_per_court,
        storage_path: state.options.storage_path,
        meilisearch_url: state.options.meilisearch_url
      },

      # Runtime statistics
      uptime_seconds: DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), state.started_at),
      memory_usage_mb: get_memory_usage(),

      # Storage statistics
      storage_stats: get_storage_statistics(state.options.storage_path),

      # Meilisearch statistics
      meilisearch_stats: get_meilisearch_statistics(state.options.meilisearch_url)
    }

    {:reply, stats, state}
  end

  # Private Functions

  defp generate_session_id do
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix()
    random = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
    "infodeska_v2_#{timestamp}_#{random}"
  end

  defp via_tuple(session_id) do
    {:via, Registry, {PrismaticCrawler.SessionRegistry, session_id}}
  end

  defp parse_options(opts) do
    %{
      max_courts: Keyword.get(opts, :max_courts),
      max_docs_per_court: Keyword.get(opts, :max_docs_per_court, 1000),
      meilisearch_url: Keyword.get(opts, :meilisearch_url, "http://localhost:7700"),
      extract_text: Keyword.get(opts, :extract_text, true),
      storage_path: Keyword.get(opts, :storage_path, "./tmp/infodeska_justice_cz"),
      download_pdfs: Keyword.get(opts, :download_pdfs, true),
      index_to_meilisearch: Keyword.get(opts, :index_to_meilisearch, true)
    }
  end

  defp schedule_health_check do
    Process.send_after(self(), :health_check, 30_000)  # Every 30 seconds
  end

  defp get_oban_statistics do
    # Get Oban job counts
    %{
      pdf_jobs: %{
        available: count_oban_jobs("pdf_download", "available"),
        executing: count_oban_jobs("pdf_download", "executing"),
        completed: count_oban_jobs("pdf_download", "completed"),
        retryable: count_oban_jobs("pdf_download", "retryable")
      },
      indexing_jobs: %{
        available: count_oban_jobs("indexing", "available"),
        executing: count_oban_jobs("indexing", "executing"),
        completed: count_oban_jobs("indexing", "completed"),
        retryable: count_oban_jobs("indexing", "retryable")
      }
    }
  rescue
    _ -> %{pdf_jobs: %{}, indexing_jobs: %{}}
  end

  defp count_oban_jobs(_queue, _state) do
    # This is a simplified count - in production you'd query the actual Oban tables
    0
  end

  defp get_memory_usage do
    :erlang.memory(:total) |> div(1024 * 1024)
  end

  defp get_storage_statistics(storage_path) do
    if File.exists?(storage_path) do
      {size, files} = calculate_directory_size(storage_path)

      %{
        total_size_mb: div(size, 1024 * 1024),
        total_files: files,
        pdf_files: count_files_by_extension(storage_path, ".pdf"),
        json_files: count_files_by_extension(storage_path, ".json")
      }
    else
      %{total_size_mb: 0, total_files: 0, pdf_files: 0, json_files: 0}
    end
  rescue
    _ -> %{error: "Failed to calculate storage statistics"}
  end

  defp calculate_directory_size(path) do
    # Use GitTrees O(1) pattern for directory traversal
    {:ok, files} = PrismaticCore.GitTrees.list_files(path)

    files
    |> Enum.reduce({0, 0}, fn file_path, {total_size, total_files} ->
      full_path =
        if String.starts_with?(file_path, "/") do
          file_path
        else
          Path.join(File.cwd!(), file_path)
        end

      case File.stat(full_path) do
        {:ok, %{type: :regular, size: size}} -> {total_size + size, total_files + 1}
        _ -> {total_size, total_files}
      end
    end)
  end

  defp count_files_by_extension(path, extension) do
    {:ok, files} = PrismaticCore.GitTrees.list_files(path, extension: extension)
    length(files)
  end

  defp get_meilisearch_statistics(meilisearch_url) do
    case PrismaticCrawler.HttpClient.get("#{meilisearch_url}/indexes/infodeska_justice_cz/stats") do
      {:ok, %{status: 200, body: body}} ->
        case Jason.decode(body) do
          {:ok, stats} -> Map.take(stats, ["numberOfDocuments", "isIndexing", "fieldDistribution"])
          _ -> %{error: "Failed to parse Meilisearch stats"}
        end

      {:error, reason} ->
        %{error: "Meilisearch not accessible: #{inspect(reason)}"}
    end
  rescue
    _ -> %{error: "Failed to get Meilisearch statistics"}
  end
end
