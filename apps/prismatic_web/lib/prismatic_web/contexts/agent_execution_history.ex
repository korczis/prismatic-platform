defmodule PrismaticWeb.Contexts.AgentExecutionHistory do
  @moduledoc """
  ETS-backed execution history store for agent runs per investigation.

  Stores completed and failed execution results with full metadata,
  supports filtering by agent, category, status, and time range,
  and enables re-running agents with previous parameters.

  ## Storage

  Uses a named ETS table (`:agent_execution_history`) with composite keys
  `{investigation_id, execution_id}`. Each entry stores the full execution
  result map from `AgentResultsIntegrator`.

  ## Usage

      iex> AgentExecutionHistory.record(investigation_id, execution_result)
      :ok

      iex> AgentExecutionHistory.list(investigation_id)
      {:ok, [%{execution_id: "exec_123", ...}, ...]}

      iex> AgentExecutionHistory.list(investigation_id, status: :completed, agent_id: "fin-001")
      {:ok, [%{...}]}
  """

  use GenServer

  require Logger

  @table :agent_execution_history
  @max_entries_per_investigation 100

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts the AgentExecutionHistory GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Records an execution result for an investigation.
  """
  @spec record(String.t(), map()) :: :ok
  def record(investigation_id, execution_result) when is_binary(investigation_id) do
    GenServer.cast(__MODULE__, {:record, investigation_id, execution_result})
  end

  @doc """
  Lists execution history for an investigation with optional filters.

  ## Options

  - `:status` - Filter by execution status (`:completed` | `:failed`)
  - `:agent_id` - Filter by agent ID
  - `:category` - Filter by agent category atom
  - `:limit` - Maximum entries to return (default: 50)
  - `:sort` - Sort field (`:completed_at` | `:duration_ms` | `:findings_count`, default: `:completed_at`)
  - `:sort_dir` - Sort direction (`:desc` | `:asc`, default: `:desc`)
  """
  @spec list(String.t(), keyword()) :: {:ok, list(map())}
  def list(investigation_id, opts \\ []) do
    GenServer.call(__MODULE__, {:list, investigation_id, opts}, 15_000)
  end

  @doc """
  Gets a single execution result by execution_id.
  """
  @spec get(String.t(), String.t()) :: {:ok, map()} | {:error, :not_found}
  def get(investigation_id, execution_id) do
    GenServer.call(__MODULE__, {:get, investigation_id, execution_id}, 15_000)
  end

  @doc """
  Returns aggregate statistics for an investigation's execution history.
  """
  @spec stats(String.t()) :: {:ok, map()}
  def stats(investigation_id) do
    GenServer.call(__MODULE__, {:stats, investigation_id}, 15_000)
  end

  @doc """
  Records a workflow execution result for an investigation.

  Workflow entries are stored with a `"wf:"` prefixed key to distinguish them
  from individual agent execution entries.
  """
  @spec record_workflow(String.t(), map()) :: :ok
  def record_workflow(investigation_id, workflow_result) when is_binary(investigation_id) do
    GenServer.cast(__MODULE__, {:record_workflow, investigation_id, workflow_result})
  end

  @doc """
  Lists workflow execution history for an investigation.

  ## Options

  - `:status` - Filter by workflow status (`:completed` | `:failed` | `:cancelled`)
  - `:limit` - Maximum entries to return (default: 50)
  - `:sort_dir` - Sort direction (`:desc` | `:asc`, default: `:desc`)
  """
  @spec list_workflows(String.t(), keyword()) :: {:ok, list(map())}
  def list_workflows(investigation_id, opts \\ []) do
    GenServer.call(__MODULE__, {:list_workflows, investigation_id, opts}, 15_000)
  end

  @doc """
  Clears all execution history for an investigation.
  """
  @spec clear(String.t()) :: :ok
  def clear(investigation_id) do
    GenServer.cast(__MODULE__, {:clear, investigation_id})
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl true
  def init(_opts) do
    table = :ets.new(@table, [:named_table, :set, :protected, read_concurrency: true])
    {:ok, %{table: table}}
  end

  @impl true
  def handle_cast({:record, investigation_id, execution_result}, state) do
    execution_id = execution_result[:execution_id] || execution_result.execution_id
    key = {investigation_id, execution_id}

    entry = Map.put(execution_result, :recorded_at, DateTime.truncate(DateTime.utc_now(), :second))
    :ets.insert(state.table, {key, entry})

    # Enforce per-investigation limit
    enforce_investigation_limit(state.table, investigation_id)

    {:noreply, state}
  end

  @impl true
  def handle_cast({:record_workflow, investigation_id, workflow_result}, state) do
    execution_id = workflow_result[:execution_id] || workflow_result.execution_id
    key = {investigation_id, "wf:" <> execution_id}

    entry =
      workflow_result
      |> Map.put(:recorded_at, DateTime.truncate(DateTime.utc_now(), :second))
      |> Map.put(:entry_type, :workflow)

    :ets.insert(state.table, {key, entry})
    {:noreply, state}
  end

  @impl true
  def handle_cast({:clear, investigation_id}, state) do
    pattern = {{investigation_id, :_}, :_}
    :ets.match_delete(state.table, pattern)
    {:noreply, state}
  end

  @impl true
  def handle_call({:list, investigation_id, opts}, _from, state) do
    entries = fetch_entries(state.table, investigation_id)
    filtered = apply_filters(entries, opts)
    sorted = apply_sort(filtered, opts)
    limited = apply_limit(sorted, opts)
    {:reply, {:ok, limited}, state}
  end

  @impl true
  def handle_call({:get, investigation_id, execution_id}, _from, state) do
    key = {investigation_id, execution_id}

    result =
      case :ets.lookup(state.table, key) do
        [{^key, entry}] -> {:ok, entry}
        [] -> {:error, :not_found}
      end

    {:reply, result, state}
  end

  @impl true
  def handle_call({:list_workflows, investigation_id, opts}, _from, state) do
    entries = fetch_workflow_entries(state.table, investigation_id)
    filtered = maybe_filter_workflow_status(entries, Keyword.get(opts, :status))

    sorted =
      Enum.sort_by(filtered, fn entry ->
        Map.get(entry, :started_at) || Map.get(entry, :recorded_at)
      end)

    sort_dir = Keyword.get(opts, :sort_dir, :desc)
    sorted = if sort_dir == :desc, do: Enum.reverse(sorted), else: sorted
    limited = Enum.take(sorted, Keyword.get(opts, :limit, 50))
    {:reply, {:ok, limited}, state}
  end

  @impl true
  def handle_call({:stats, investigation_id}, _from, state) do
    entries = fetch_entries(state.table, investigation_id)

    stats = %{
      total_executions: length(entries),
      completed: Enum.count(entries, &(&1.status == :completed)),
      failed: Enum.count(entries, &(&1.status == :failed)),
      total_findings: entries |> Enum.map(& &1.findings_count) |> Enum.sum(),
      avg_duration_ms: avg_duration(entries),
      agents_used: entries |> Enum.map(& &1.agent_id) |> Enum.uniq() |> length(),
      categories_covered: entries |> Enum.map(& &1.agent_category) |> Enum.uniq(),
      last_execution_at: entries |> Enum.map(& &1.completed_at) |> Enum.max(DateTime, fn -> nil end)
    }

    {:reply, {:ok, stats}, state}
  end

  # ============================================================================
  # Private Helpers
  # ============================================================================

  defp fetch_entries(table, investigation_id) do
    # Use match spec to select all entries for this investigation
    pattern = {{investigation_id, :_}, :"$1"}
    table |> :ets.match(pattern) |> Enum.map(fn [entry] -> entry end)
  end

  defp apply_filters(entries, opts) do
    entries
    |> maybe_filter_status(Keyword.get(opts, :status))
    |> maybe_filter_agent(Keyword.get(opts, :agent_id))
    |> maybe_filter_category(Keyword.get(opts, :category))
  end

  defp maybe_filter_status(entries, nil), do: entries
  defp maybe_filter_status(entries, status), do: Enum.filter(entries, &(&1.status == status))

  defp maybe_filter_agent(entries, nil), do: entries
  defp maybe_filter_agent(entries, agent_id), do: Enum.filter(entries, &(&1.agent_id == agent_id))

  defp maybe_filter_category(entries, nil), do: entries
  defp maybe_filter_category(entries, category), do: Enum.filter(entries, &(&1.agent_category == category))

  defp apply_sort(entries, opts) do
    sort_field = Keyword.get(opts, :sort, :completed_at)
    sort_dir = Keyword.get(opts, :sort_dir, :desc)

    sorted =
      Enum.sort_by(entries, fn entry ->
        case sort_field do
          :completed_at -> entry.completed_at
          :duration_ms -> entry.duration_ms
          :findings_count -> entry.findings_count
          _ -> entry.completed_at
        end
      end)

    if sort_dir == :desc, do: Enum.reverse(sorted), else: sorted
  end

  defp apply_limit(entries, opts) do
    limit = Keyword.get(opts, :limit, 50)
    Enum.take(entries, limit)
  end

  defp avg_duration([]), do: 0

  defp avg_duration(entries) do
    total = entries |> Enum.map(& &1.duration_ms) |> Enum.sum()
    div(total, length(entries))
  end

  defp fetch_workflow_entries(table, investigation_id) do
    # Match entries with "wf:" prefixed keys
    pattern = {{investigation_id, :_}, :"$1"}

    table
    |> :ets.match(pattern)
    |> Enum.map(fn [entry] -> entry end)
    |> Enum.filter(fn entry -> Map.get(entry, :entry_type) == :workflow end)
  end

  defp maybe_filter_workflow_status(entries, nil), do: entries

  defp maybe_filter_workflow_status(entries, status) do
    Enum.filter(entries, &(&1.status == status))
  end

  defp enforce_investigation_limit(table, investigation_id) do
    entries = fetch_entries(table, investigation_id)

    if length(entries) > @max_entries_per_investigation do
      # Remove oldest entries
      oldest =
        entries
        |> Enum.sort_by(& &1.completed_at, {:asc, DateTime})
        |> Enum.take(length(entries) - @max_entries_per_investigation)

      Enum.each(oldest, fn entry ->
        :ets.delete(table, {investigation_id, entry.execution_id})
      end)
    end
  end
end
