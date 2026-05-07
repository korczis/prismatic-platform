defmodule PrismaticPerimeterWeb.MemoryStore do
  @moduledoc """
  In-memory store for Phases 2-4 data.

  Provides temporary storage for discovery results and security ratings
  before database persistence (Phase 5) is enabled.
  """

  use GenServer
  require Logger

  # Client API

  @doc """
  Start the memory store.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Store a discovery result.
  """
  @spec store_discovery(String.t(), map()) :: :ok
  def store_discovery(discovery_id, data) do
    GenServer.call(__MODULE__, {:store_discovery, discovery_id, data}, 5_000)
  end

  @doc """
  Get a discovery result.
  """
  @spec get_discovery(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_discovery(discovery_id) do
    GenServer.call(__MODULE__, {:get_discovery, discovery_id}, 5_000)
  end

  @doc """
  List all discovery IDs.
  """
  @spec list_discoveries() :: [String.t()]
  def list_discoveries do
    GenServer.call(__MODULE__, :list_discoveries, 5_000)
  end

  @doc """
  Store a security rating.
  """
  @spec store_rating(String.t(), map()) :: :ok
  def store_rating(domain, rating) do
    GenServer.call(__MODULE__, {:store_rating, domain, rating}, 5_000)
  end

  @doc """
  Get a security rating.
  """
  @spec get_rating(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_rating(domain) do
    GenServer.call(__MODULE__, {:get_rating, domain}, 5_000)
  end

  @doc """
  Clear all data.
  """
  @spec clear() :: :ok
  def clear do
    GenServer.call(__MODULE__, :clear, 5_000)
  end

  @doc """
  Get store statistics.
  """
  @spec stats() :: map()
  def stats do
    GenServer.call(__MODULE__, :stats, 5_000)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    state = %{
      discoveries: %{},
      ratings: %{},
      created_at: DateTime.utc_now()
    }

    Logger.info("[MemoryStore] Initialized for Phases 2-4 data")
    {:ok, state}
  end

  @impl true
  def handle_call({:store_discovery, discovery_id, data}, _from, state) do
    discoveries = Map.put(state.discoveries, discovery_id, %{
      data: data,
      stored_at: DateTime.utc_now()
    })

    {:reply, :ok, %{state | discoveries: discoveries}}
  end

  @impl true
  def handle_call({:get_discovery, discovery_id}, _from, state) do
    case Map.get(state.discoveries, discovery_id) do
      nil -> {:reply, {:error, :not_found}, state}
      entry -> {:reply, {:ok, entry.data}, state}
    end
  end

  @impl true
  def handle_call(:list_discoveries, _from, state) do
    ids = Map.keys(state.discoveries)
    {:reply, ids, state}
  end

  @impl true
  def handle_call({:store_rating, domain, rating}, _from, state) do
    ratings = Map.put(state.ratings, domain, %{
      rating: rating,
      stored_at: DateTime.utc_now()
    })

    {:reply, :ok, %{state | ratings: ratings}}
  end

  @impl true
  def handle_call({:get_rating, domain}, _from, state) do
    case Map.get(state.ratings, domain) do
      nil -> {:reply, {:error, :not_found}, state}
      entry -> {:reply, {:ok, entry.rating}, state}
    end
  end

  @impl true
  def handle_call(:clear, _from, _state) do
    new_state = %{
      discoveries: %{},
      ratings: %{},
      created_at: DateTime.utc_now()
    }

    Logger.info("[MemoryStore] Cleared all data")
    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    stats = %{
      discovery_count: map_size(state.discoveries),
      rating_count: map_size(state.ratings),
      uptime_seconds: DateTime.diff(DateTime.utc_now(), state.created_at),
      memory_bytes: :erlang.memory(:processes_used)
    }

    {:reply, stats, state}
  end
end
