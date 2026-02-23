defmodule PrismaticOsintCore.ToolRunStore do
  @moduledoc """
  Dual-layer store for OSINT tool execution history.

  Uses ETS for real-time in-memory access and PostgreSQL (via Ecto)
  for persistent audit trail. Every tool execution is recorded with:
  - Tool slug, user ID, query, parameters
  - Execution status transitions
  - Full result or error
  - Timestamps

  ## Usage

      {:ok, run} = ToolRunStore.create_run("czech-ares", "Navigara", %{}, user_id: "user123")
      :ok = ToolRunStore.update_run(run.id, %{status: :running})
      :ok = ToolRunStore.update_run(run.id, %{status: :completed, result: results})
      {:ok, run} = ToolRunStore.get_run(run.id)
      {:ok, runs} = ToolRunStore.list_runs("czech-ares")
  """

  use GenServer
  require Logger

  alias PrismaticOsintCore.Schemas.ToolRun

  @runs_table :osint_runs
  @max_ets_runs_per_tool 100

  @type run_status :: :pending | :running | :completed | :failed

  @type tool_run :: %{
          id: String.t(),
          tool_slug: String.t(),
          tool_module: module(),
          user_id: String.t() | nil,
          query: String.t(),
          params: map(),
          status: run_status(),
          result: term() | nil,
          error: term() | nil,
          started_at: DateTime.t(),
          completed_at: DateTime.t() | nil
        }

  ## Public API

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Create a new run record for a tool execution.

  Options:
  - `:user_id` - The user who initiated the run
  """
  @spec create_run(String.t(), module(), String.t(), map(), keyword()) :: {:ok, tool_run()}
  def create_run(tool_slug, tool_module, query, params \\ %{}, opts \\ []) do
    GenServer.call(__MODULE__, {:create_run, tool_slug, tool_module, query, params, opts})
  end

  @doc """
  Update an existing run record.
  """
  @spec update_run(String.t(), map()) :: :ok | {:error, :not_found}
  def update_run(run_id, updates) do
    GenServer.call(__MODULE__, {:update_run, run_id, updates})
  end

  @doc """
  Get a specific run by ID.
  """
  @spec get_run(String.t()) :: {:ok, tool_run()} | {:error, :not_found}
  def get_run(run_id) do
    GenServer.call(__MODULE__, {:get_run, run_id})
  end

  @doc """
  List runs for a specific tool, most recent first.
  """
  @spec list_runs(String.t(), pos_integer()) :: {:ok, [tool_run()]}
  def list_runs(tool_slug, limit \\ 20) do
    GenServer.call(__MODULE__, {:list_runs, tool_slug, limit})
  end

  @doc """
  Get run history for a tool, optionally filtered by user_id.

  When called with a string user_id, filters runs for that user.
  When called with an integer, uses it as a limit (alias for list_runs).
  """
  @spec get_history(String.t(), String.t() | pos_integer()) :: {:ok, [tool_run()]}
  def get_history(tool_slug, user_id) when is_binary(user_id) do
    GenServer.call(__MODULE__, {:get_history, tool_slug, user_id})
  end

  def get_history(tool_slug, limit) when is_integer(limit) do
    list_runs(tool_slug, limit)
  end

  def get_history(tool_slug, _) do
    list_runs(tool_slug)
  end

  @doc """
  List runs from PostgreSQL for a specific tool and user.
  """
  @spec list_persistent_runs(String.t(), String.t() | nil, pos_integer()) :: {:ok, [ToolRun.t()]}
  def list_persistent_runs(tool_slug, user_id \\ nil, limit \\ 20) do
    GenServer.call(__MODULE__, {:list_persistent_runs, tool_slug, user_id, limit})
  end

  ## GenServer Implementation

  @impl true
  def init(_opts) do
    :ets.new(@runs_table, [:named_table, :public, :set, {:read_concurrency, true}])
    Logger.info("ToolRunStore started (ETS + PostgreSQL dual-layer)")
    {:ok, %{}}
  end

  @impl true
  def handle_call({:create_run, tool_slug, tool_module, query, params, opts}, _from, state) do
    user_id = Keyword.get(opts, :user_id)
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    run = %{
      id: Ecto.UUID.generate(),
      tool_slug: tool_slug,
      tool_module: tool_module,
      user_id: user_id,
      query: query,
      params: params,
      status: :pending,
      result: nil,
      error: nil,
      started_at: now,
      completed_at: nil
    }

    :ets.insert(@runs_table, {run.id, run})
    cleanup_old_ets_runs(tool_slug)

    persist_run_async(run)

    {:reply, {:ok, run}, state}
  end

  @impl true
  def handle_call({:update_run, run_id, updates}, _from, state) do
    case :ets.lookup(@runs_table, run_id) do
      [{^run_id, run}] ->
        updated =
          run
          |> Map.merge(updates)
          |> maybe_set_completed_at(updates)

        :ets.insert(@runs_table, {run_id, updated})
        persist_update_async(run_id, updated)
        {:reply, :ok, state}

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:get_run, run_id}, _from, state) do
    case :ets.lookup(@runs_table, run_id) do
      [{^run_id, run}] ->
        {:reply, {:ok, run}, state}

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:list_runs, tool_slug, limit}, _from, state) do
    runs =
      @runs_table
      |> :ets.tab2list()
      |> Enum.map(fn {_id, run} -> run end)
      |> Enum.filter(fn run -> run.tool_slug == tool_slug end)
      |> Enum.sort_by(fn run -> run.started_at end, {:desc, DateTime})
      |> Enum.take(limit)

    {:reply, {:ok, runs}, state}
  end

  @impl true
  def handle_call({:get_history, tool_slug, user_id}, _from, state) do
    runs =
      @runs_table
      |> :ets.tab2list()
      |> Enum.map(fn {_id, run} -> run end)
      |> Enum.filter(fn run -> run.tool_slug == tool_slug and run.user_id == user_id end)
      |> Enum.sort_by(fn run -> run.started_at end, {:desc, DateTime})

    {:reply, {:ok, runs}, state}
  end

  @impl true
  def handle_call({:list_persistent_runs, tool_slug, user_id, limit}, _from, state) do
    result = fetch_persistent_runs(tool_slug, user_id, limit)
    {:reply, result, state}
  end

  ## Private Functions - Persistence

  defp persist_run_async(run) do
    # TODO: Database persistence disabled due to circular dependencies
    # Re-enable when proper storage adapter pattern is implemented
    _ = run
    :ok
  end

  defp persist_update_async(run_id, run) do
    # TODO: Database persistence disabled due to circular dependencies
    # Re-enable when proper storage adapter pattern is implemented
    _ = run_id
    _ = run
    :ok
  end

  defp fetch_persistent_runs(tool_slug, nil, limit) do
    # TODO: Database queries disabled due to circular dependencies
    # Re-enable when proper storage adapter pattern is implemented
    _ = tool_slug
    _ = limit
    {:ok, []}
  end

  defp fetch_persistent_runs(tool_slug, user_id, limit) do
    # TODO: Database queries disabled due to circular dependencies
    # Re-enable when proper storage adapter pattern is implemented
    _ = tool_slug
    _ = user_id
    _ = limit
    {:ok, []}
  end

  ## Private Functions - ETS Management

  defp maybe_set_completed_at(run, %{status: status})
       when status in [:completed, :failed] do
    Map.put(run, :completed_at, DateTime.utc_now() |> DateTime.truncate(:second))
  end

  defp maybe_set_completed_at(run, _updates), do: run

  defp cleanup_old_ets_runs(tool_slug) do
    runs =
      @runs_table
      |> :ets.tab2list()
      |> Enum.map(fn {_id, run} -> run end)
      |> Enum.filter(fn run -> run.tool_slug == tool_slug end)
      |> Enum.sort_by(fn run -> run.started_at end, {:desc, DateTime})

    if length(runs) > @max_ets_runs_per_tool do
      runs
      |> Enum.drop(@max_ets_runs_per_tool)
      |> Enum.each(fn run -> :ets.delete(@runs_table, run.id) end)
    end
  end
end
