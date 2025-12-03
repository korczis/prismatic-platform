defmodule Prismatic.LinkAnalysis.CaseStore.DevImpl do
  @moduledoc """
  Development implementation of the CaseStore for link analysis.

  This module provides a simple in-memory storage implementation for development
  and testing purposes. In production, this would be replaced with a persistent
  storage implementation.
  """

  use GenServer

  @doc """
  Starts the development case store implementation.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, [], opts)
  end

  @doc """
  Retrieves a case by ID.
  """
  @spec get_case(term()) :: {:ok, term()} | {:error, term()}
  def get_case(case_id) do
    GenServer.call(__MODULE__, {:get_case, case_id}, 30_000)
  end

  @doc """
  Stores a case.
  """
  @spec put_case(term(), term()) :: term()
  def put_case(case_id, case_data) do
    GenServer.call(__MODULE__, {:put_case, case_id, case_data}, 30_000)
  end

  @doc """
  Lists all cases.
  """
  @spec list_cases() :: list()
  def list_cases do
    GenServer.call(__MODULE__, :list_cases, 30_000)
  end

  @doc """
  Deletes a case by ID.
  """
  @spec delete_case(term()) :: :ok | {:error, term()}
  def delete_case(case_id) do
    GenServer.call(__MODULE__, {:delete_case, case_id}, 30_000)
  end

  # GenServer callbacks

  @impl true
  @spec init(term()) :: {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  @impl true
  def init([]) do
    {:ok, %{}}
  end

  @impl true
  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  @impl true
  def handle_call({:get_case, case_id}, _from, state) do
    case Map.get(state, case_id) do
      nil -> {:reply, {:error, :not_found}, state}
      case_data -> {:reply, {:ok, case_data}, state}
    end
  end

  @impl true
  def handle_call({:put_case, case_id, case_data}, _from, state) do
    new_state = Map.put(state, case_id, case_data)
    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call(:list_cases, _from, state) do
    cases = Enum.map(state, fn {id, data} -> Map.put(data, :id, id) end)
    {:reply, {:ok, cases}, state}
  end

  @impl true
  def handle_call({:delete_case, case_id}, _from, state) do
    new_state = Map.delete(state, case_id)
    {:reply, :ok, new_state}
  end
end
