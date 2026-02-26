defmodule PrismaticTalentAcquisition.IntelligenceStore do
  @moduledoc """
  ETS-backed store for talent intelligence data management.

  Provides high-performance in-memory storage for competitive intelligence,
  market trends, and talent analytics data.
  """

  use GenServer

  @table_name :talent_intelligence_data

  @doc """
  Start the IntelligenceStore GenServer.

  ## Parameters
  - `opts` - Optional configuration options

  ## Returns
  - `{:ok, pid}` - GenServer started successfully
  - `{:error, reason}` - Error starting GenServer
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Store intelligence data.

  ## Parameters
  - `key` - Unique identifier for the intelligence data
  - `data` - Intelligence data to store

  ## Returns
  - `:ok` - Data stored successfully
  """
  @spec put(String.t(), map()) :: :ok
  def put(key, data) do
    GenServer.call(__MODULE__, {:put, key, data})
  end

  @doc """
  Retrieve intelligence data.

  ## Parameters
  - `key` - Unique identifier for the intelligence data

  ## Returns
  - `{:ok, data}` - Intelligence data retrieved successfully
  - `{:error, :not_found}` - Data not found
  """
  @spec get(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get(key) do
    GenServer.call(__MODULE__, {:get, key})
  end

  @doc """
  Delete intelligence data.

  ## Parameters
  - `key` - Unique identifier for the intelligence data

  ## Returns
  - `:ok` - Data deleted successfully
  """
  @spec delete(String.t()) :: :ok
  def delete(key) do
    GenServer.call(__MODULE__, {:delete, key})
  end

  # GenServer implementation

  @impl true
  def init(_opts) do
    table = :ets.new(@table_name, [:set, :public, :named_table, {:read_concurrency, true}])
    {:ok, %{table: table}}
  end

  @impl true
  def handle_call({:put, key, data}, _from, state) do
    :ets.insert(@table_name, {key, data})
    {:reply, :ok, state}
  end

  @impl true
  def handle_call({:get, key}, _from, state) do
    case :ets.lookup(@table_name, key) do
      [{^key, data}] -> {:reply, {:ok, data}, state}
      [] -> {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:delete, key}, _from, state) do
    :ets.delete(@table_name, key)
    {:reply, :ok, state}
  end
end