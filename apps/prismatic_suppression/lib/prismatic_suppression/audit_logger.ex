defmodule PrismaticSuppression.AuditLogger do
  @moduledoc """
  Audit logger for PrismaticSuppression operations.

  Maintains an immutable audit trail of all detection activities,
  ensuring accountability and transparency in research operations.

  ## Security Requirements

  - All operations must be logged
  - Logs are append-only
  - Timestamps are mandatory
  - Context is preserved for all entries
  """

  use GenServer
  require Logger

  @ets_table :suppression_audit_log

  # ============================================================================
  # Client API
  # ============================================================================

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Logs an audit event.

  ## Parameters

  - `event_type` - Type of event (e.g., :detection, :analysis, :query)
  - `details` - Map of event details
  - `context` - Optional context map

  ## Examples

      AuditLogger.log(:detection, %{pattern: "erasure", confidence: 0.85})
  """
  @spec log(atom(), map(), map()) :: :ok
  def log(event_type, details, context \\ %{}) do
    GenServer.cast(__MODULE__, {:log, event_type, details, context})
  end

  @doc """
  Gets recent audit entries.

  ## Parameters

  - `limit` - Maximum number of entries to return (default: 100)

  ## Returns

  List of audit entries, most recent first.
  """
  @spec get_recent(non_neg_integer()) :: [map()]
  def get_recent(limit \\ 100) do
    GenServer.call(__MODULE__, {:get_recent, limit})
  end

  @doc """
  Gets audit entries by type.
  """
  @spec get_by_type(atom()) :: [map()]
  def get_by_type(event_type) do
    GenServer.call(__MODULE__, {:get_by_type, event_type})
  end

  @doc """
  Generates an audit summary.
  """
  @spec summary() :: map()
  def summary do
    GenServer.call(__MODULE__, :summary)
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl true
  def init(_opts) do
    :ets.new(@ets_table, [
      :named_table,
      :ordered_set,
      :public,
      read_concurrency: true
    ])

    Logger.info("[AuditLogger] Started - all operations will be logged")

    {:ok, %{entry_count: 0}}
  end

  @impl true
  def handle_cast({:log, event_type, details, context}, state) do
    entry = %{
      id: state.entry_count + 1,
      timestamp: DateTime.utc_now(),
      event_type: event_type,
      details: details,
      context: context
    }

    :ets.insert(@ets_table, {entry.id, entry})

    {:noreply, %{state | entry_count: state.entry_count + 1}}
  end

  @impl true
  def handle_call({:get_recent, limit}, _from, state) do
    entries =
      :ets.tab2list(@ets_table)
      |> Enum.sort_by(fn {id, _} -> -id end)
      |> Enum.take(limit)
      |> Enum.map(fn {_, entry} -> entry end)

    {:reply, entries, state}
  end

  @impl true
  def handle_call({:get_by_type, event_type}, _from, state) do
    entries =
      :ets.tab2list(@ets_table)
      |> Enum.filter(fn {_, entry} -> entry.event_type == event_type end)
      |> Enum.map(fn {_, entry} -> entry end)

    {:reply, entries, state}
  end

  @impl true
  def handle_call(:summary, _from, state) do
    entries = :ets.tab2list(@ets_table) |> Enum.map(fn {_, entry} -> entry end)

    by_type =
      entries
      |> Enum.group_by(& &1.event_type)
      |> Enum.map(fn {type, type_entries} -> {type, length(type_entries)} end)
      |> Map.new()

    summary = %{
      total_entries: state.entry_count,
      by_type: by_type,
      oldest: entries |> Enum.min_by(& &1.timestamp, DateTime, fn -> nil end),
      newest: entries |> Enum.max_by(& &1.timestamp, DateTime, fn -> nil end)
    }

    {:reply, summary, state}
  end
end
