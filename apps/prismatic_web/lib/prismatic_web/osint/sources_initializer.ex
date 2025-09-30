defmodule PrismaticWeb.OSINT.SourcesInitializer do
  @moduledoc """
  GenServer that initializes OSINT sources at application startup.

  This module:
  1. Starts automatically with the application supervision tree
  2. Loads all 27,332 OSINT source files from filesystem
  3. Indexes them into isolated Meilisearch index `osint_sources`
  4. Provides health checks and status monitoring

  ## Supervision

  Added to PrismaticWeb.Application supervision tree:

      children = [
        # ... other children
        PrismaticWeb.OSINT.SourcesInitializer
      ]

  ## Configuration

      config :prismatic_web, PrismaticWeb.OSINT.SourcesInitializer,
        auto_load: true,           # Load at startup (default: true)
        force_reload: false,       # Force reload even if exists (default: false)
        batch_size: 100,          # Batch size for indexing (default: 100)
        startup_delay: 2000       # Delay before loading (ms, default: 2000)

  ## Runtime Control

      # Check status
      SourcesInitializer.status()
      # => %{state: :loaded, sources: 27332, duration_ms: 45000, ...}

      # Force reload
      SourcesInitializer.reload()

      # Get statistics
      SourcesInitializer.get_stats()
  """

  use GenServer
  require Logger

  alias PrismaticWeb.OSINT.SourcesLoader

  @default_config [
    auto_load: true,
    force_reload: false,
    batch_size: 100,
    startup_delay: 2000
  ]

  defstruct [
    :state,
    :load_result,
    :started_at,
    :completed_at,
    :config
  ]

  # Client API

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Gets current initialization status.

  ## Returns

  - `%{state: :loading, started_at: ...}` - Currently loading
  - `%{state: :loaded, sources: 27332, duration_ms: 45000, ...}` - Successfully loaded
  - `%{state: :error, reason: ...}` - Failed to load
  - `%{state: :idle}` - Not yet started
  """
  @spec status() :: map()
  def status do
    GenServer.call(__MODULE__, :status)
  end

  @doc """
  Forces a reload of all OSINT sources.

  This will re-index all sources from filesystem, even if already loaded.
  """
  @spec reload() :: :ok
  def reload do
    GenServer.cast(__MODULE__, :reload)
  end

  @doc """
  Gets Meilisearch index statistics.
  """
  @spec get_stats() :: {:ok, map()} | {:error, term()}
  def get_stats do
    SourcesLoader.get_stats()
  end

  # Server Callbacks

  @impl true
  def init(opts) do
    config = Keyword.merge(@default_config, opts)

    state = %__MODULE__{
      state: :idle,
      config: config,
      started_at: nil,
      completed_at: nil,
      load_result: nil
    }

    # Schedule automatic loading if configured
    if Keyword.get(config, :auto_load, true) do
      delay = Keyword.get(config, :startup_delay, 2000)
      Process.send_after(self(), :load_sources, delay)
      Logger.info("[OSINT Initializer] Scheduled source loading in #{delay}ms")
    end

    {:ok, state}
  end

  @impl true
  def handle_info(:load_sources, state) do
    Logger.info("[OSINT Initializer] Starting OSINT sources initialization...")

    new_state = %{state | state: :loading, started_at: DateTime.utc_now()}

    # Load sources asynchronously
    Task.start(fn ->
      result =
        SourcesLoader.load_all_sources(
          force_reload: Keyword.get(state.config, :force_reload, false),
          batch_size: Keyword.get(state.config, :batch_size, 100),
          progress: true
        )

      send(self(), {:load_complete, result})
    end)

    {:noreply, new_state}
  end

  @impl true
  def handle_info({:load_complete, {:ok, load_result}}, state) do
    completed_at = DateTime.utc_now()

    Logger.info("""
    [OSINT Initializer] Successfully initialized OSINT sources
    - Total Sources: #{load_result.total_sources}
    - Indexed: #{load_result.indexed}
    - Failed: #{load_result.failed}
    - Duration: #{load_result.duration_ms}ms
    - Rate: #{load_result.sources_per_second} sources/sec
    """)

    new_state = %{
      state
      | state: :loaded,
        completed_at: completed_at,
        load_result: load_result
    }

    {:noreply, new_state}
  end

  @impl true
  def handle_info({:load_complete, {:error, reason}}, state) do
    Logger.error("[OSINT Initializer] Failed to load OSINT sources: #{inspect(reason)}")

    new_state = %{
      state
      | state: :error,
        completed_at: DateTime.utc_now(),
        load_result: %{error: reason}
    }

    {:noreply, new_state}
  end

  @impl true
  def handle_call(:status, _from, state) do
    status = build_status(state)
    {:reply, status, state}
  end

  @impl true
  def handle_cast(:reload, state) do
    Logger.info("[OSINT Initializer] Manual reload requested")
    send(self(), :load_sources)

    new_state = %{state | config: Keyword.put(state.config, :force_reload, true)}
    {:noreply, new_state}
  end

  # Private Functions

  defp build_status(%{state: :idle} = _state) do
    %{
      state: :idle,
      message: "Initialization not started"
    }
  end

  defp build_status(%{state: :loading, started_at: started_at} = _state) do
    elapsed = DateTime.diff(DateTime.utc_now(), started_at, :millisecond)

    %{
      state: :loading,
      message: "Loading OSINT sources from filesystem",
      started_at: started_at,
      elapsed_ms: elapsed
    }
  end

  defp build_status(%{state: :loaded, load_result: result, started_at: started_at, completed_at: completed_at} = _state) do
    %{
      state: :loaded,
      message: "OSINT sources successfully loaded",
      total_sources: result.total_sources,
      indexed: result.indexed,
      failed: result.failed,
      duration_ms: result.duration_ms,
      sources_per_second: result.sources_per_second,
      started_at: started_at,
      completed_at: completed_at
    }
  end

  defp build_status(%{state: :error, load_result: result, completed_at: completed_at} = _state) do
    %{
      state: :error,
      message: "Failed to load OSINT sources",
      error: result.error,
      completed_at: completed_at
    }
  end
end
