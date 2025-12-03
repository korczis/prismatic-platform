defmodule Prismatic.OSINT.SourcesInitializer do
  @moduledoc """
  CORE BUSINESS LOGIC: GenServer that initializes OSINT sources at application startup.

  **Architecture**: This module belongs in the Prismatic CORE app (business logic layer).
  It starts with the Prismatic.Application supervision tree, not PrismaticWeb.

  ## Responsibilities

  1. Start automatically with Prismatic.Application
  2. Load 27,332 OSINT source files from filesystem
  3. Index into isolated Meilisearch `osint_sources` index
  4. Provide health checks and status monitoring

  ## Supervision

  Added to Prismatic.Application (NOT PrismaticWeb):

      children = [
        Prismatic.Repo,
        {Phoenix.PubSub, name: Prismatic.PubSub},
        Prismatic.OSINT.SourcesInitializer,  # ← CORE BUSINESS LOGIC
        # ... other children
      ]

  ## Configuration

  Configure in `:prismatic` app (NOT `:prismatic_web`):

      config :prismatic, Prismatic.OSINT.SourcesInitializer,
        auto_load: true,
        force_reload: false,
        batch_size: 100,
        startup_delay: 2000

      config :prismatic, :meilisearch,
        host: "http://localhost:7700",
        api_key: System.get_env("MEILISEARCH_MASTER_KEY")

  ## Runtime Control

      # Check status
      Prismatic.OSINT.SourcesInitializer.status()

      # Force reload
      Prismatic.OSINT.SourcesInitializer.reload()

      # Get statistics
      Prismatic.OSINT.SourcesInitializer.get_stats()
  """

  use GenServer
  require Logger

  alias Prismatic.OSINT.SourcesLoader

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

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Gets current initialization status.

  ## Returns

  - `%{state: :loading, started_at: ...}` - Currently loading
  - `%{state: :loaded, sources: 27332, ...}` - Successfully loaded
  - `%{state: :error, reason: ...}` - Failed
  - `%{state: :idle}` - Not started
  """
  @spec status() :: map()
  def status do
    GenServer.call(__MODULE__, :status, 30_000)
  end

  @doc """
  Forces reload of all OSINT sources.

  Re-indexes all sources from filesystem even if already loaded.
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
  @spec init(term()) ::
          {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  def init(opts) do
    config = Keyword.merge(@default_config, opts)

    state = %__MODULE__{
      state: :idle,
      config: config,
      started_at: nil,
      completed_at: nil,
      load_result: nil
    }

    if Keyword.get(config, :auto_load, true) do
      delay = Keyword.get(config, :startup_delay, 2000)
      Process.send_after(self(), :load_sources, delay)
      Logger.info("[OSINT Initializer] Scheduled source loading in #{delay}ms")
    end

    {:ok, state}
  end

  @impl true
  @spec handle_info(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  def handle_info(:load_sources, state) do
    Logger.info("[OSINT Initializer] Starting OSINT sources initialization...")

    new_state = %{
      state
      | state: :loading,
        started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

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
    completed_at = DateTime.utc_now() |> DateTime.truncate(:second)

    Logger.info("""
    [OSINT Initializer] Successfully initialized OSINT sources
    - Total: #{load_result.total_sources}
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
        completed_at: DateTime.utc_now() |> DateTime.truncate(:second),
        load_result: %{error: reason}
    }

    {:noreply, new_state}
  end

  @impl true
  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  def handle_call(:status, _from, state) do
    status = build_status(state)
    {:reply, status, state}
  end

  @impl true
  @spec handle_cast(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  def handle_cast(:reload, state) do
    Logger.info("[OSINT Initializer] Manual reload requested")
    send(self(), :load_sources)

    new_state = %{state | config: Keyword.put(state.config, :force_reload, true)}
    {:noreply, new_state}
  end

  # Private Functions

  defp build_status(%{state: :idle}) do
    %{
      state: :idle,
      message: "Initialization not started"
    }
  end

  defp build_status(%{state: :loading, started_at: started_at}) do
    elapsed =
      DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), started_at, :millisecond)

    %{
      state: :loading,
      message: "Loading OSINT sources from filesystem",
      started_at: started_at,
      elapsed_ms: elapsed
    }
  end

  defp build_status(%{
         state: :loaded,
         load_result: result,
         started_at: started_at,
         completed_at: completed_at
       }) do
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

  defp build_status(%{state: :error, load_result: result, completed_at: completed_at}) do
    %{
      state: :error,
      message: "Failed to load OSINT sources",
      error: result.error,
      completed_at: completed_at
    }
  end
end
