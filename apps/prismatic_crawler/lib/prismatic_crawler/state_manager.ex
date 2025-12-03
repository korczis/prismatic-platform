defmodule PrismaticCrawler.StateManager do
  @moduledoc """
  Manages crawler state persistence for resumable crawling sessions.

  Features:
  - Persistent state storage using ETS with disk backup
  - Progress tracking with detailed metrics
  - URL deduplication and visited tracking
  - Error tracking and retry management
  - Session resumption capabilities
  """

  use GenServer
  require Logger

  @table_name :crawler_state
  @backup_file "crawler_state.backup"

  defstruct [
    :session_id,
    :start_time,
    :last_update,
    :total_urls_discovered,
    :total_urls_processed,
    :total_urls_failed,
    :current_page,
    :max_page,
    :visited_urls,
    :failed_urls,
    :retry_queue,
    :status,
    :site_config
  ]

  ## Client API

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Initialize a new crawling session or resume an existing one.
  """
  @spec init_session(term(), term()) :: term()
  def init_session(site, config \\ %{}) do
    GenServer.call(__MODULE__, {:init_session, site, config}, 10_000)
  end

  @doc """
  Get current session state.
  """
  @spec get_state(term()) :: {:ok, term()} | {:error, term()}
  def get_state(session_id) do
    GenServer.call(__MODULE__, {:get_state, session_id}, 1_000)
  end

  @doc """
  Update session progress.
  """
  @spec update_progress(term(), term()) :: {:ok, term()} | {:error, term()}
  def update_progress(session_id, updates) do
    GenServer.cast(__MODULE__, {:update_progress, session_id, updates})
  end

  @doc """
  Mark URL as visited.
  """
  @spec mark_visited(term(), term()) :: term()
  def mark_visited(session_id, url) do
    GenServer.cast(__MODULE__, {:mark_visited, session_id, url})
  end

  @doc """
  Check if URL has been visited.
  """
  def visited?(session_id, url) do
    GenServer.call(__MODULE__, {:visited?, session_id, url}, 1_000)
  end

  @doc """
  Add URL to retry queue.
  """
  @spec add_retry(term(), term(), term(), term()) :: term()
  def add_retry(session_id, url, error, attempt) do
    GenServer.cast(__MODULE__, {:add_retry, session_id, url, error, attempt})
  end

  @doc """
  Get URLs that need retry.
  """
  @spec get_retry_queue(term()) :: {:ok, term()} | {:error, term()}
  def get_retry_queue(session_id) do
    GenServer.call(__MODULE__, {:get_retry_queue, session_id}, 5_000)
  end

  @doc """
  Save state to disk.
  """
  @spec save_state(term()) :: term()
  def save_state(session_id) do
    GenServer.call(__MODULE__, {:save_state, session_id}, 10_000)
  end

  @doc """
  List all sessions.
  """
  @spec list_sessions() :: list()
  def list_sessions do
    GenServer.call(__MODULE__, :list_sessions, 1_000)
  end

  @doc """
  Update investigation status for Czech registry investigations.
  """
  @spec update_investigation_status(term(), term()) :: {:ok, term()} | {:error, term()}
  def update_investigation_status(investigation_id, status_data) do
    GenServer.cast(__MODULE__, {:update_investigation_status, investigation_id, status_data})
  end

  @doc """
  Get investigation status for Czech registry investigations.
  """
  @spec get_investigation_status(term()) :: {:ok, term()} | {:error, term()}
  def get_investigation_status(investigation_id) do
    GenServer.call(__MODULE__, {:get_investigation_status, investigation_id}, 5_000)
  end

  @doc """
  Save investigation report for Czech registry investigations.
  """
  @spec save_investigation_report(term(), term()) :: term()
  def save_investigation_report(investigation_id, report) do
    GenServer.call(__MODULE__, {:save_investigation_report, investigation_id, report}, 10_000)
  end

  @doc """
  Get investigation report for Czech registry investigations.
  """
  @spec get_investigation_report(term()) :: {:ok, term()} | {:error, term()}
  def get_investigation_report(investigation_id) do
    GenServer.call(__MODULE__, {:get_investigation_report, investigation_id}, 5_000)
  end

  ## Server Implementation

  @impl true
@spec init(term()) :: {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  @impl true
  def init(_opts) do
    # Create ETS table for state storage
    table = :ets.new(@table_name, [
      :set,
      :public,
      :named_table,
      {:read_concurrency, true},
      {:write_concurrency, true}
    ])

    # Load state from disk if exists
    load_backup()

    {:ok, %{table: table}}
  end

  @impl true
@spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  @impl true
  def handle_call({:init_session, site, config}, _from, state) do
    session_id = generate_session_id(site)

    session_state = %__MODULE__{
      session_id: session_id,
      start_time: DateTime.utc_now() |> DateTime.truncate(:second),
      last_update: DateTime.utc_now() |> DateTime.truncate(:second),
      total_urls_discovered: 0,
      total_urls_processed: 0,
      total_urls_failed: 0,
      current_page: 1,
      max_page: nil,
      visited_urls: MapSet.new(),
      failed_urls: [],
      retry_queue: [],
      status: :active,
      site_config: Map.merge(default_config(), config)
    }

    :ets.insert(@table_name, {session_id, session_state})

    Logger.info("Initialized crawling session: #{session_id} for site: #{site}")

    {:reply, {:ok, session_id}, state}
  end

  @impl true
  def handle_call({:get_state, session_id}, _from, state) do
    case :ets.lookup(@table_name, session_id) do
      [{^session_id, session_state}] -> {:reply, {:ok, session_state}, state}
      [] -> {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:visited?, session_id, url}, _from, state) do
    case :ets.lookup(@table_name, session_id) do
      [{^session_id, session_state}] ->
        visited = MapSet.member?(session_state.visited_urls, url)
        {:reply, visited, state}
      [] ->
        {:reply, false, state}
    end
  end

  @impl true
  def handle_call({:get_retry_queue, session_id}, _from, state) do
    case :ets.lookup(@table_name, session_id) do
      [{^session_id, session_state}] ->
        {:reply, session_state.retry_queue, state}
      [] ->
        {:reply, [], state}
    end
  end

  @impl true
  def handle_call({:save_state, session_id}, _from, state) do
    result = save_backup(session_id)
    {:reply, result, state}
  end

  @impl true
  def handle_call(:list_sessions, _from, state) do
    sessions = :ets.tab2list(@table_name)
    session_summaries =
      Enum.map(sessions, fn {id, session_state} ->
        %{
          session_id: id,
          status: session_state.status,
          start_time: session_state.start_time,
          progress: calculate_progress(session_state),
          site: Map.get(session_state.site_config, :site)
        }
      end)

    {:reply, session_summaries, state}
  end

  @impl true
  def handle_call({:get_investigation_status, investigation_id}, _from, state) do
    status_key = {:investigation_status, investigation_id}

    case :ets.lookup(@table_name, status_key) do
      [{^status_key, status}] -> {:reply, {:ok, status}, state}
      [] -> {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:save_investigation_report, investigation_id, report}, _from, state) do
    report_key = {:investigation_report, investigation_id}
    report_data = %{
      investigation_id: investigation_id,
      report: report,
      saved_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    :ets.insert(@table_name, {report_key, report_data})
    save_backup(:all)

    Logger.info("Investigation report saved for #{investigation_id}")
    {:reply, :ok, state}
  end

  @impl true
  def handle_call({:get_investigation_report, investigation_id}, _from, state) do
    report_key = {:investigation_report, investigation_id}

    case :ets.lookup(@table_name, report_key) do
      [{^report_key, report_data}] -> {:reply, {:ok, report_data.report}, state}
      [] -> {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
@spec handle_cast(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  @impl true
  def handle_cast({:update_progress, session_id, updates}, state) do
    case :ets.lookup(@table_name, session_id) do
      [{^session_id, session_state}] ->
        updated_state =
          session_state
          |> Map.merge(updates)
          |> Map.put(:last_update, DateTime.utc_now() |> DateTime.truncate(:second))

        :ets.insert(@table_name, {session_id, updated_state})

        # Auto-save every 100 processed URLs
        if rem(updated_state.total_urls_processed, 100) == 0 do
          save_backup(session_id)
        end

      [] ->
        Logger.warning("Attempted to update non-existent session: #{session_id}")
    end

    {:noreply, state}
  end

  @impl true
  def handle_cast({:mark_visited, session_id, url}, state) do
    case :ets.lookup(@table_name, session_id) do
      [{^session_id, session_state}] ->
        updated_visited = MapSet.put(session_state.visited_urls, url)
        updated_state =
          session_state
          |> Map.put(:visited_urls, updated_visited)
          |> Map.put(:last_update, DateTime.utc_now() |> DateTime.truncate(:second))

        :ets.insert(@table_name, {session_id, updated_state})

      [] ->
        Logger.warning("Attempted to mark visited for non-existent session: #{session_id}")
    end

    {:noreply, state}
  end

  @impl true
  def handle_cast({:add_retry, session_id, url, error, attempt}, state) do
    case :ets.lookup(@table_name, session_id) do
      [{^session_id, session_state}] ->
        retry_entry = %{
          url: url,
          error: error,
          attempt: attempt,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        updated_retry_queue = [retry_entry | session_state.retry_queue]
        updated_state =
          session_state
          |> Map.put(:retry_queue, updated_retry_queue)
          |> Map.put(:last_update, DateTime.utc_now() |> DateTime.truncate(:second))

        :ets.insert(@table_name, {session_id, updated_state})

      [] ->
        Logger.warning("Attempted to add retry for non-existent session: #{session_id}")
    end

    {:noreply, state}
  end

  @impl true
  def handle_cast({:update_investigation_status, investigation_id, status_data}, state) do
    status_key = {:investigation_status, investigation_id}

    current_status = case :ets.lookup(@table_name, status_key) do
      [{^status_key, existing_status}] -> existing_status
      [] -> %{}
    end

    updated_status = Map.merge(current_status, status_data)
    |> Map.put(:last_update, DateTime.utc_now() |> DateTime.truncate(:second))

    :ets.insert(@table_name, {status_key, updated_status})
    Logger.debug("Updated investigation status for #{investigation_id}")

    {:noreply, state}
  end

  ## Private Functions

  defp generate_session_id(site) do
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix()
    site_hash = :crypto.hash(:md5, site) |> Base.encode16(case: :lower) |> String.slice(0..7)
    "#{site_hash}_#{timestamp}"
  end

  defp default_config do
    %{
      max_pages: 1000,
      delay_between_requests: 1000, # ms
      max_retries: 3,
      timeout: 30_000, # ms
      user_agent: "PrismaticCrawler/1.0 (+https://github.com/korczis/prismatic)",
      respect_robots: true,
      follow_redirects: true,
      max_redirects: 5
    }
  end

  defp calculate_progress(session_state) do
    total = session_state.total_urls_discovered
    processed = session_state.total_urls_processed

    if total > 0 do
      (processed / total * 100) |> Float.round(2)
    else
      0.0
    end
  end

  defp save_backup(session_id) do
    try do
      data = if session_id == :all do
        :ets.tab2list(@table_name)
      else
        case :ets.lookup(@table_name, session_id) do
          [{^session_id, session_state}] -> [{session_id, session_state}]
          [] -> []
        end
      end

      backup_content = :erlang.term_to_binary(data)
      File.write(@backup_file, backup_content)
      Logger.info("State backup saved to #{@backup_file}")
      :ok
    rescue
      error ->
        Logger.error("Failed to save state backup: #{inspect(error)}")
        {:error, error}
    end
  end

  defp load_backup do
    case File.read(@backup_file) do
      {:ok, content} ->
        try do
          data = :erlang.binary_to_term(content)
          Enum.each(data, fn {session_id, session_state} ->
            :ets.insert(@table_name, {session_id, session_state})
          end)
          Logger.info("State backup loaded from #{@backup_file}")
        rescue
          error ->
            Logger.error("Failed to load state backup: #{inspect(error)}")
        end

      {:error, :enoent} ->
        Logger.info("No backup file found, starting fresh")

      {:error, reason} ->
        Logger.error("Failed to read backup file: #{reason}")
    end
  end
end
