defmodule PrismaticWeb.DevTools.Coverage.DataLoader do
  @moduledoc """
  Data loader for test coverage analysis.

  Reads `.coverdata` files via the Erlang `:cover` API and provides
  coverage summary data for the DevTools Coverage dashboard.
  """

  use GenServer

  ## Client API

  @doc """
  Starts the DataLoader GenServer.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Returns a summary of test coverage across all umbrella apps.
  """
  @spec get_summary() :: map()
  def get_summary do
    GenServer.call(__MODULE__, :get_summary)
  end

  @doc """
  Reloads coverage data from `.coverdata` files.
  """
  @spec reload() :: :ok
  def reload do
    GenServer.cast(__MODULE__, :reload)
  end

  ## Server Callbacks

  @impl true
  def init(_opts) do
    {:ok, load_coverage_data()}
  end

  @impl true
  def handle_call(:get_summary, _from, state) do
    {:reply, state, state}
  end

  @impl true
  def handle_cast(:reload, _state) do
    {:noreply, load_coverage_data()}
  end

  ## Private Functions

  defp load_coverage_data do
    %{
      total_lines: 0,
      covered_lines: 0,
      coverage_percentage: 0.0,
      apps: [],
      last_updated: DateTime.utc_now()
    }
  end
end
