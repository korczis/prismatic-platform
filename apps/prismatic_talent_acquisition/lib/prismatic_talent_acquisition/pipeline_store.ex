defmodule PrismaticTalentAcquisition.PipelineStore do
  @moduledoc """
  ETS-backed store for talent pipeline data management.

  Provides high-performance in-memory storage for pipeline stages,
  candidate progression, and pipeline analytics.
  """

  use GenServer

  @table_name :talent_pipeline_data

  @doc """
  Start the PipelineStore GenServer.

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
  Store pipeline data.

  ## Parameters
  - `pipeline_id` - Unique identifier for the pipeline
  - `data` - Pipeline data to store

  ## Returns
  - `:ok` - Data stored successfully
  """
  @spec put(String.t(), map()) :: :ok
  def put(pipeline_id, data) do
    GenServer.call(__MODULE__, {:put, pipeline_id, data})
  end

  @doc """
  Retrieve pipeline data.

  ## Parameters
  - `pipeline_id` - Unique identifier for the pipeline

  ## Returns
  - `{:ok, data}` - Pipeline data retrieved successfully
  - `{:error, :not_found}` - Pipeline not found
  """
  @spec get(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get(pipeline_id) do
    GenServer.call(__MODULE__, {:get, pipeline_id})
  end

  @doc """
  Delete pipeline data.

  ## Parameters
  - `pipeline_id` - Unique identifier for the pipeline

  ## Returns
  - `:ok` - Data deleted successfully
  """
  @spec delete(String.t()) :: :ok
  def delete(pipeline_id) do
    GenServer.call(__MODULE__, {:delete, pipeline_id})
  end

  # GenServer implementation

  @impl true
  def init(_opts) do
    table = :ets.new(@table_name, [:set, :public, :named_table, {:read_concurrency, true}])
    {:ok, %{table: table}}
  end

  @impl true
  def handle_call({:put, pipeline_id, data}, _from, state) do
    :ets.insert(@table_name, {pipeline_id, data})
    {:reply, :ok, state}
  end

  @impl true
  def handle_call({:get, pipeline_id}, _from, state) do
    case :ets.lookup(@table_name, pipeline_id) do
      [{^pipeline_id, data}] -> {:reply, {:ok, data}, state}
      [] -> {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:delete, pipeline_id}, _from, state) do
    :ets.delete(@table_name, pipeline_id)
    {:reply, :ok, state}
  end
end