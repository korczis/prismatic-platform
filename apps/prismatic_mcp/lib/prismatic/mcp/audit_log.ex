defmodule Prismatic.MCP.AuditLog do
  @moduledoc """
  Bounded ETS-backed audit log for MCP tool executions.

  Stores the most recent N execution records in an ETS table for
  runtime introspection and diagnostics. This complements Logger-based
  audit output with a queryable in-memory store.

  ## Capacity

  The log is bounded to `@max_entries` (default 1000). When full,
  the oldest entries are pruned on each insert. This keeps memory
  usage bounded regardless of execution volume.

  ## Usage

      # Record an execution (called by Executor automatically)
      AuditLog.record(%{audit_id: "exec_abc", tool: "platform.describe", ...})

      # Query recent executions
      AuditLog.recent(10)

      # Query by tool name
      AuditLog.by_tool("platform.describe", 5)

      # Get summary stats
      AuditLog.stats()

  """

  use GenServer
  require Logger

  @max_entries 1000
  @table_name :mcp_audit_log

  @type audit_entry :: %{
          audit_id: String.t(),
          tool: String.t(),
          success: boolean(),
          duration_ms: non_neg_integer(),
          source: atom(),
          timestamp: DateTime.t(),
          caller: term()
        }

  # ---------------------------------------------------------------------------
  # Client API
  # ---------------------------------------------------------------------------

  @doc "Start the audit log GenServer."
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Record an execution in the audit log.

  This is a cast (async) to avoid slowing down the execution pipeline.
  Also available as `log_execution/1` for backward compatibility.
  """
  @spec record(map()) :: :ok
  @spec log_execution(map()) :: :ok
  def log_execution(entry), do: record(entry)

  def record(entry) when is_map(entry) do
    if GenServer.whereis(__MODULE__) do
      GenServer.cast(__MODULE__, {:record, entry})
    end

    :ok
  end

  @doc """
  Get the N most recent audit entries.

  ## Examples

      iex> entries = Prismatic.MCP.AuditLog.recent(5)
      iex> is_list(entries)
      true

  """
  @spec recent(pos_integer()) :: [audit_entry()]
  def recent(limit \\ 10) do
    if :ets.whereis(@table_name) != :undefined do
      @table_name
      |> :ets.tab2list()
      |> Enum.sort_by(fn {_id, entry} -> entry.timestamp end, {:desc, DateTime})
      |> Enum.take(limit)
      |> Enum.map(fn {_id, entry} -> entry end)
    else
      []
    end
  end

  @doc """
  Get recent audit entries for a specific tool.
  """
  @spec by_tool(String.t(), pos_integer()) :: [audit_entry()]
  def by_tool(tool_name, limit \\ 10) do
    recent(@max_entries)
    |> Enum.filter(&(&1.tool == tool_name))
    |> Enum.take(limit)
  end

  @doc """
  Get summary statistics from the audit log.

  Returns total count, success/failure breakdown, and top tools by invocation count.
  """
  @spec stats() :: map()
  @spec get_stats() :: map()
  def get_stats, do: stats()

  def stats do
    if :ets.whereis(@table_name) != :undefined do
      entries = :ets.tab2list(@table_name) |> Enum.map(fn {_id, entry} -> entry end)
      total = length(entries)
      successes = Enum.count(entries, &(Map.get(&1, :success, false) == true))

      top_tools =
        entries
        |> Enum.frequencies_by(&Map.get(&1, :tool, "unknown"))
        |> Enum.sort_by(fn {_tool, count} -> count end, :desc)
        |> Enum.take(10)
        |> Map.new()

      %{
        total: total,
        successes: successes,
        failures: total - successes,
        success_rate: if(total > 0, do: Float.round(successes / total * 100, 1), else: 0.0),
        top_tools: top_tools,
        capacity: @max_entries
      }
    else
      %{
        total: 0,
        successes: 0,
        failures: 0,
        success_rate: 0.0,
        top_tools: %{},
        capacity: @max_entries
      }
    end
  end

  # ---------------------------------------------------------------------------
  # GenServer callbacks
  # ---------------------------------------------------------------------------

  @impl true
  def init(_opts) do
    table = :ets.new(@table_name, [:named_table, :set, :public, read_concurrency: true])
    {:ok, %{table: table, count: 0}}
  end

  @impl true
  def handle_cast({:record, entry}, state) do
    # Insert with audit_id as key
    audit_id = Map.get(entry, :audit_id, "unknown")
    :ets.insert(@table_name, {audit_id, entry})

    new_count = state.count + 1

    # Prune if over capacity
    new_state =
      if new_count > @max_entries do
        prune_oldest()
        %{state | count: :ets.info(@table_name, :size)}
      else
        %{state | count: new_count}
      end

    {:noreply, new_state}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # ---------------------------------------------------------------------------
  # Private
  # ---------------------------------------------------------------------------

  defp prune_oldest do
    entries =
      @table_name
      |> :ets.tab2list()
      |> Enum.sort_by(fn {_id, entry} -> entry.timestamp end, {:asc, DateTime})

    # Keep only the most recent @max_entries * 0.8 entries (prune 20% at a time)
    keep_count = trunc(@max_entries * 0.8)
    to_delete = Enum.drop(entries, -keep_count)

    Enum.each(to_delete, fn {id, _entry} ->
      :ets.delete(@table_name, id)
    end)
  end
end
