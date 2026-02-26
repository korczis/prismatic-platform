defmodule PrismaticTalentAcquisition.CandidateStore do
  @moduledoc """
  ETS-backed store for candidate data management.

  Provides high-performance in-memory storage for candidate profiles,
  search results, and assessment data with concurrent access.
  """

  use GenServer

  @table_name :talent_acquisition_candidates

  @doc """
  Start the CandidateStore GenServer.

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
  Store candidate data.

  ## Parameters
  - `candidate_id` - Unique identifier for the candidate
  - `data` - Candidate data to store

  ## Returns
  - `:ok` - Data stored successfully
  """
  @spec put(String.t(), map()) :: :ok
  def put(candidate_id, data) do
    GenServer.call(__MODULE__, {:put, candidate_id, data})
  end

  @doc """
  Retrieve candidate data.

  ## Parameters
  - `candidate_id` - Unique identifier for the candidate

  ## Returns
  - `{:ok, data}` - Candidate data retrieved successfully
  - `{:error, :not_found}` - Candidate not found
  """
  @spec get(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get(candidate_id) do
    GenServer.call(__MODULE__, {:get, candidate_id})
  end

  @doc """
  Delete candidate data.

  ## Parameters
  - `candidate_id` - Unique identifier for the candidate

  ## Returns
  - `:ok` - Data deleted successfully
  """
  @spec delete(String.t()) :: :ok
  def delete(candidate_id) do
    GenServer.call(__MODULE__, {:delete, candidate_id})
  end

  # GenServer implementation

  @impl true
  def init(_opts) do
    table = :ets.new(@table_name, [:set, :public, :named_table, {:read_concurrency, true}])
    {:ok, %{table: table}}
  end

  @impl true
  def handle_call({:put, candidate_id, data}, _from, state) do
    :ets.insert(@table_name, {candidate_id, data})
    {:reply, :ok, state}
  end

  @impl true
  def handle_call({:get, candidate_id}, _from, state) do
    case :ets.lookup(@table_name, candidate_id) do
      [{^candidate_id, data}] -> {:reply, {:ok, data}, state}
      [] -> {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:delete, candidate_id}, _from, state) do
    :ets.delete(@table_name, candidate_id)
    {:reply, :ok, state}
  end
end