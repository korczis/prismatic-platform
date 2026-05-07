defmodule AppIde.Git.Server do
  @moduledoc """
  GenServer to manage git state for the IDE.
  """

  use GenServer

  alias AppIde.Git.Client

  require Logger

  # Client API

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  def get_status(repo_path) do
    GenServer.call(__MODULE__, {:get_status, repo_path}, 5_000)
  end

  def refresh(repo_path) do
    GenServer.cast(__MODULE__, {:refresh, repo_path})
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    # Initial state could hold cached statuses per repo path if needed
    # For now, let's keep it simple and just be a pass-through with optional caching later
    {:ok, %{}}
  end

  @impl true
  def handle_call({:get_status, repo_path}, _from, state) do
    # Fetch status directly for now
    case Client.status(repo_path) do
      {:ok, status} ->
        {:reply, {:ok, status}, state}

      error ->
        {:reply, error, state}
    end
  end

  @impl true
  def handle_cast({:refresh, _repo_path}, state) do
    # In a real implementation, we would broadcast updates here
    # For now, we rely on the LiveView to call get_status
    {:noreply, state}
  end
end
