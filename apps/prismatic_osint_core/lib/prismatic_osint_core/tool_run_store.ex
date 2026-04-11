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

      {:ok, run} = ToolRunStore.create_run("czech-ares", TestModule, "Navigara", %{}, user_id: "user123")
      {:ok, updated} = ToolRunStore.update_run(run.id, %{status: :running})
      {:ok, updated} = ToolRunStore.update_run(run.id, %{status: :completed, result: results})
      {:ok, run} = ToolRunStore.get_run(run.id)
      {:ok, runs} = ToolRunStore.list_runs(tool_slug: "czech-ares")
  """

  use GenServer
  require Logger

  alias PrismaticOsintCore.Schemas.ToolRun

  @runs_table :osint_runs
  @max_ets_runs_per_tool 100
  @valid_statuses [:pending, :running, :completed, :failed]

  @type run_status :: :pending | :running | :completed | :failed

  @type tool_run :: %{
          id: String.t(),
          tool_slug: String.t(),
          tool_module: String.t(),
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
    GenServer.call(__MODULE__, {:create_run, tool_slug, tool_module, query, params, opts}, 15_000)
  end

  @doc """
  Update an existing run record.

  Returns `{:ok, updated_run}` on success, `{:error, reason}` on failure.
  """
  @spec update_run(String.t(), map()) ::
          {:ok, tool_run()} | {:error, :not_found | :invalid_update}
  def update_run(run_id, updates) do
    GenServer.call(__MODULE__, {:update_run, run_id, updates}, 15_000)
  end

  @doc """
  Get a specific run by ID.
  """
  @spec get_run(String.t() | nil) :: {:ok, tool_run()} | {:error, :not_found}
  def get_run(nil), do: {:error, :not_found}

  def get_run(run_id) do
    GenServer.call(__MODULE__, {:get_run, run_id}, 15_000)
  end

  @doc """
  List runs with optional filtering.

  Options:
  - `:tool_slug` - Filter by tool slug
  - `:user_id` - Filter by user ID
  - `:status` - Filter by run status
  - `:limit` - Maximum number of results (default: 20)
  """
  @spec list_runs(keyword()) :: {:ok, [tool_run()]}
  def list_runs(opts \\ []) do
    GenServer.call(__MODULE__, {:list_runs, opts}, 15_000)
  end

  @doc """
  Get run history for a tool, filtered by user_id.

  Options:
  - `:limit` - Maximum number of results
  """
  @spec get_history(String.t(), String.t(), keyword()) :: {:ok, [tool_run()]}
  def get_history(tool_slug, user_id, opts \\ []) when is_binary(user_id) do
    GenServer.call(__MODULE__, {:get_history, tool_slug, user_id, opts}, 15_000)
  end

  @doc """
  List runs from PostgreSQL for a specific tool and user.
  """
  @spec list_persistent_runs(String.t(), String.t() | nil, pos_integer()) :: {:ok, [ToolRun.t()]}
  def list_persistent_runs(tool_slug, user_id \\ nil, limit \\ 20) do
    GenServer.call(__MODULE__, {:list_persistent_runs, tool_slug, user_id, limit}, 15_000)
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
    entity_id = Keyword.get(opts, :entity_id)
    dd_case_id = Keyword.get(opts, :dd_case_id)
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    run = %{
      id: Ecto.UUID.generate(),
      tool_slug: tool_slug,
      tool_module: Atom.to_string(tool_module),
      user_id: user_id,
      entity_id: entity_id,
      dd_case_id: dd_case_id,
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
    case validate_updates(updates) do
      :ok ->
        case :ets.lookup(@runs_table, run_id) do
          [{^run_id, run}] ->
            # Filter out immutable fields that should not be changed after creation
            mutable_updates =
              Map.drop(updates, [:id, :tool_slug, :tool_module, :query, :started_at])

            updated =
              run
              |> Map.merge(mutable_updates)
              |> maybe_set_completed_at(updates)

            :ets.insert(@runs_table, {run_id, updated})
            persist_update_async(run_id, updated)
            {:reply, {:ok, updated}, state}

          [] ->
            {:reply, {:error, :not_found}, state}
        end

      {:error, _} = error ->
        {:reply, error, state}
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
  def handle_call({:list_runs, opts}, _from, state) do
    limit = Keyword.get(opts, :limit, 20)
    tool_slug = Keyword.get(opts, :tool_slug)
    user_id = Keyword.get(opts, :user_id)
    status = Keyword.get(opts, :status)

    runs =
      @runs_table
      |> :ets.tab2list()
      |> Enum.map(fn {_id, run} -> run end)
      |> maybe_filter(:tool_slug, tool_slug)
      |> maybe_filter(:user_id, user_id)
      |> maybe_filter(:status, status)
      |> Enum.sort_by(fn run -> run.started_at end, {:desc, DateTime})
      |> Enum.take(limit)

    {:reply, {:ok, runs}, state}
  end

  @impl true
  def handle_call({:get_history, tool_slug, user_id, opts}, _from, state) do
    limit = Keyword.get(opts, :limit, 1000)

    runs =
      @runs_table
      |> :ets.tab2list()
      |> Enum.map(fn {_id, run} -> run end)
      |> Enum.filter(fn run -> run.tool_slug == tool_slug and run.user_id == user_id end)
      |> Enum.sort_by(fn run -> run.started_at end, {:desc, DateTime})
      |> Enum.take(limit)

    {:reply, {:ok, runs}, state}
  end

  @impl true
  def handle_call({:list_persistent_runs, tool_slug, user_id, limit}, _from, state) do
    result = fetch_persistent_runs(tool_slug, user_id, limit)
    {:reply, result, state}
  end

  ## Private Functions - Filtering

  defp maybe_filter(runs, _field, nil), do: runs

  defp maybe_filter(runs, field, value) do
    Enum.filter(runs, fn run -> Map.get(run, field) == value end)
  end

  ## Private Functions - Validation

  defp validate_updates(%{status: status}) when status not in @valid_statuses do
    {:error, :invalid_update}
  end

  defp validate_updates(_updates), do: :ok

  ## Private Functions - Persistence
  #
  # Uses runtime Repo resolution via Application.get_env to avoid compile-time
  # circular dependencies between prismatic_osint_core and prismatic_web.

  defp get_repo do
    Application.get_env(:prismatic_osint_core, :repo)
  end

  defp persist_run_async(run) do
    case get_repo() do
      nil ->
        :ok

      repo ->
        case Process.whereis(PrismaticOsintCore.TaskSupervisor) do
          nil ->
            :ok

          _pid ->
            Task.Supervisor.start_child(
              PrismaticOsintCore.TaskSupervisor,
              fn ->
                attrs = %{
                  id: run.id,
                  tool_slug: run.tool_slug,
                  tool_module: run.tool_module,
                  user_id: run.user_id,
                  entity_id: run.entity_id,
                  dd_case_id: run.dd_case_id,
                  query: run.query,
                  params: run.params,
                  status: to_string(run.status),
                  result: run.result,
                  error: run.error,
                  started_at: run.started_at,
                  completed_at: run.completed_at
                }

                %ToolRun{}
                |> ToolRun.changeset(attrs)
                |> repo.insert(on_conflict: :nothing)
                |> case do
                  {:ok, _} ->
                    :ok

                  {:error, reason} ->
                    Logger.warning("Failed to persist OSINT run: #{inspect(reason)}")
                end
              end
            )
        end

        :ok
    end
  end

  defp persist_update_async(run_id, run) do
    case get_repo() do
      nil ->
        :ok

      repo ->
        case Process.whereis(PrismaticOsintCore.TaskSupervisor) do
          nil ->
            :ok

          _pid ->
            Task.Supervisor.start_child(
              PrismaticOsintCore.TaskSupervisor,
              fn ->
                case repo.get(ToolRun, run_id) do
                  nil ->
                    :ok

                  existing ->
                    attrs = %{
                      status: to_string(run.status),
                      result: run.result,
                      error: run.error,
                      completed_at: run.completed_at
                    }

                    existing
                    |> ToolRun.changeset(attrs)
                    |> repo.update()
                    |> case do
                      {:ok, _} ->
                        :ok

                      {:error, reason} ->
                        Logger.warning("Failed to update OSINT run: #{inspect(reason)}")
                    end
                end
              end
            )
        end

        :ok
    end
  end

  defp fetch_persistent_runs(tool_slug, nil, limit) do
    case get_repo() do
      nil ->
        {:ok, []}

      repo ->
        import Ecto.Query

        query =
          from(r in ToolRun,
            where: r.tool_slug == ^tool_slug,
            order_by: [desc: r.started_at],
            limit: ^limit
          )

        {:ok, repo.all(query)}
    end
  end

  defp fetch_persistent_runs(tool_slug, user_id, limit) do
    case get_repo() do
      nil ->
        {:ok, []}

      repo ->
        query = ToolRun.recent_for_tool_and_user(tool_slug, user_id, limit)
        {:ok, repo.all(query)}
    end
  end

  ## Private Functions - ETS Management

  defp maybe_set_completed_at(run, %{status: status} = updates)
       when status in [:completed, :failed] do
    if Map.has_key?(updates, :completed_at) do
      run
    else
      Map.put(run, :completed_at, DateTime.utc_now() |> DateTime.truncate(:second))
    end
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
