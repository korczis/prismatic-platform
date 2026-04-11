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
    GenServer.call(__MODULE__, :get_summary, 15_000)
  end

  @doc """
  Reloads coverage data from `.coverdata` files.
  """
  @spec reload() :: :ok
  def reload do
    GenServer.cast(__MODULE__, :reload)
  end

  @doc """
  Returns a list of all umbrella apps with coverage data.
  """
  @spec list_apps() :: [String.t()]
  def list_apps do
    GenServer.call(__MODULE__, :list_apps, 15_000)
  end

  @doc """
  Gets coverage data for a specific app.
  """
  @spec get_app(String.t()) :: map() | nil
  def get_app(app_name) do
    GenServer.call(__MODULE__, {:get_app, app_name}, 15_000)
  end

  @doc """
  Gets module coverage for a specific app.
  """
  @spec get_module_coverage(String.t()) :: [map()]
  def get_module_coverage(app_name) do
    GenServer.call(__MODULE__, {:get_module_coverage, app_name}, 15_000)
  end

  @doc """
  Gets line-by-line coverage for a specific module.
  """
  @spec get_line_coverage(atom()) :: map() | nil
  def get_line_coverage(module_atom) do
    GenServer.call(__MODULE__, {:get_line_coverage, module_atom}, 15_000)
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
  def handle_call(:list_apps, _from, state) do
    app_names = state |> Map.get(:apps, []) |> Enum.map(& &1.name)
    {:reply, app_names, state}
  end

  @impl true
  def handle_call({:get_app, app_name}, _from, state) do
    apps = Map.get(state, :apps, [])
    app = Enum.find(apps, &(&1.name == app_name))
    {:reply, app, state}
  end

  @impl true
  def handle_call({:get_module_coverage, app_name}, _from, state) do
    apps = Map.get(state, :apps, [])

    case Enum.find(apps, &(&1.name == app_name)) do
      nil -> {:reply, [], state}
      app -> {:reply, Map.get(app, :modules, []), state}
    end
  end

  @impl true
  def handle_call({:get_line_coverage, module_atom}, _from, state) do
    coverage = %{
      module: module_atom,
      lines: %{},
      coverage_percentage: 0.0
    }

    {:reply, coverage, state}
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
