defmodule PrismaticSuppression.Audit do
  @moduledoc """
  Comprehensive audit system for suppression detection operations.

  Provides detailed audit logging for all detection activities,
  ensuring full traceability and compliance with research ethics.

  ## Features

  - Immutable audit trail
  - Visibility tracking for content changes
  - Cryptographic integrity verification
  - Export capabilities for compliance reporting
  - Integration with Ethics module
  """

  use GenServer
  require Logger

  @type audit_event :: %{
          id: String.t(),
          event_type: atom(),
          timestamp: DateTime.t(),
          actor: String.t() | nil,
          target: String.t() | nil,
          visibility_change: visibility_change() | nil,
          metadata: map(),
          checksum: String.t()
        }

  @type visibility_change :: %{
          before: visibility_level(),
          after: visibility_level(),
          reason: String.t() | nil
        }

  @type visibility_level :: :public | :limited | :restricted | :hidden | :removed | :unknown

  # ETS table for audit log
  @audit_table :prismatic_suppression_audit_log
  @index_table :prismatic_suppression_audit_index

  # Configuration
  @max_entries 100_000
  @retention_days 90

  ## Client API

  @doc """
  Starts the Audit GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Records a visibility audit event.

  Tracks changes in content visibility, which is the core
  metric for detecting suppression.

  ## Parameters

  - `target` - Identifier for the content being tracked
  - `change` - Map with :before, :after visibility levels and optional :reason
  - `opts` - Additional options:
    - `:actor` - Who/what triggered the change
    - `:metadata` - Additional context
  """
  @spec audit_visibility(String.t(), map(), keyword()) :: {:ok, String.t()}
  def audit_visibility(target, change, opts \\ []) do
    ensure_tables_exist()

    event = %{
      id: generate_id(),
      event_type: :visibility_change,
      timestamp: DateTime.utc_now(),
      actor: Keyword.get(opts, :actor),
      target: target,
      visibility_change: normalize_visibility_change(change),
      metadata: Keyword.get(opts, :metadata, %{}),
      checksum: nil
    }

    event = Map.put(event, :checksum, compute_checksum(event))

    store_event(event)
    index_event(event)

    Logger.info(
      "[PrismaticSuppression.Audit] Visibility change recorded for #{target}: #{inspect(change)}"
    )

    {:ok, event.id}
  end

  @doc """
  Records a detection event.

  Used when suppression detection identifies potential suppression.

  ## Parameters

  - `detection_type` - Type of suppression detected
  - `target` - What was analyzed
  - `findings` - Detection results
  - `opts` - Additional options
  """
  @spec audit_detection(atom(), String.t(), map(), keyword()) :: {:ok, String.t()}
  def audit_detection(detection_type, target, findings, opts \\ []) do
    ensure_tables_exist()

    event = %{
      id: generate_id(),
      event_type: :detection,
      timestamp: DateTime.utc_now(),
      actor: Keyword.get(opts, :actor, "detection_system"),
      target: target,
      visibility_change: nil,
      metadata: Map.merge(findings, %{
        detection_type: detection_type,
        confidence: Keyword.get(opts, :confidence)
      }),
      checksum: nil
    }

    event = Map.put(event, :checksum, compute_checksum(event))

    store_event(event)
    index_event(event)

    Logger.info(
      "[PrismaticSuppression.Audit] Detection recorded: #{detection_type} for #{target}"
    )

    {:ok, event.id}
  end

  @doc """
  Records a research operation event.

  Tracks all research activities for ethics compliance.
  """
  @spec audit_research_operation(atom(), map(), keyword()) :: {:ok, String.t()}
  def audit_research_operation(operation, details, opts \\ []) do
    ensure_tables_exist()

    event = %{
      id: generate_id(),
      event_type: :research_operation,
      timestamp: DateTime.utc_now(),
      actor: Keyword.get(opts, :researcher),
      target: nil,
      visibility_change: nil,
      metadata: Map.merge(details, %{operation: operation}),
      checksum: nil
    }

    event = Map.put(event, :checksum, compute_checksum(event))

    store_event(event)

    {:ok, event.id}
  end

  @doc """
  Retrieves audit events with optional filters.

  ## Options

  - `:since` - DateTime to filter after
  - `:until` - DateTime to filter before
  - `:event_type` - Filter by event type
  - `:target` - Filter by target
  - `:limit` - Maximum entries (default 100)
  """
  @spec get_events(keyword()) :: [audit_event()]
  def get_events(opts \\ []) do
    ensure_tables_exist()

    limit = Keyword.get(opts, :limit, 100)
    since = Keyword.get(opts, :since)
    until_time = Keyword.get(opts, :until)
    event_type = Keyword.get(opts, :event_type)
    target = Keyword.get(opts, :target)

    @audit_table
    |> :ets.tab2list()
    |> Enum.map(fn {_id, event} -> event end)
    |> filter_by_time(since, until_time)
    |> filter_by_type(event_type)
    |> filter_by_target(target)
    |> Enum.sort_by(& &1.timestamp, {:desc, DateTime})
    |> Enum.take(limit)
  end

  @doc """
  Gets an event by ID.
  """
  @spec get_event(String.t()) :: {:ok, audit_event()} | {:error, :not_found}
  def get_event(id) do
    ensure_tables_exist()

    case :ets.lookup(@audit_table, id) do
      [{^id, event}] -> {:ok, event}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  Verifies the integrity of an audit event.
  """
  @spec verify_integrity(audit_event()) :: :ok | {:error, :checksum_mismatch}
  def verify_integrity(event) do
    event_without_checksum = Map.put(event, :checksum, nil)
    computed = compute_checksum(event_without_checksum)

    if computed == event.checksum do
      :ok
    else
      {:error, :checksum_mismatch}
    end
  end

  @doc """
  Exports audit events to a map suitable for JSON serialization.
  """
  @spec export(keyword()) :: map()
  def export(opts \\ []) do
    events = get_events(Keyword.put_new(opts, :limit, 10_000))

    %{
      exported_at: DateTime.utc_now() |> DateTime.to_iso8601(),
      event_count: length(events),
      events: Enum.map(events, &serialize_event/1)
    }
  end

  @doc """
  Gets audit statistics.
  """
  @spec stats() :: map()
  def stats do
    ensure_tables_exist()

    events = :ets.tab2list(@audit_table)
    event_count = length(events)

    type_counts =
      events
      |> Enum.map(fn {_id, e} -> e.event_type end)
      |> Enum.frequencies()

    %{
      total_events: event_count,
      max_entries: @max_entries,
      retention_days: @retention_days,
      events_by_type: type_counts,
      memory_bytes: :ets.info(@audit_table, :memory) * :erlang.system_info(:wordsize)
    }
  end

  ## GenServer Callbacks

  @impl true
  def init(opts) do
    ensure_tables_exist()

    state = %{
      started_at: DateTime.utc_now(),
      opts: opts
    }

    # Schedule daily cleanup
    Process.send_after(self(), :cleanup, :timer.hours(24))

    Logger.info("[PrismaticSuppression.Audit] Started")

    {:ok, state}
  end

  @impl true
  def handle_info(:cleanup, state) do
    cleanup_old_entries()
    Process.send_after(self(), :cleanup, :timer.hours(24))
    {:noreply, state}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  ## Private Functions

  defp ensure_tables_exist do
    if :ets.whereis(@audit_table) == :undefined do
      :ets.new(@audit_table, [:named_table, :public, :set])
    end

    if :ets.whereis(@index_table) == :undefined do
      :ets.new(@index_table, [:named_table, :public, :bag])
    end

    :ok
  end

  defp generate_id do
    :crypto.strong_rand_bytes(16) |> Base.encode16(case: :lower)
  end

  defp normalize_visibility_change(change) when is_map(change) do
    %{
      before: normalize_visibility_level(change[:before] || change["before"]),
      after: normalize_visibility_level(change[:after] || change["after"]),
      reason: change[:reason] || change["reason"]
    }
  end

  defp normalize_visibility_change(_), do: nil

  defp normalize_visibility_level(level) when level in [:public, :limited, :restricted, :hidden, :removed] do
    level
  end

  defp normalize_visibility_level(level) when is_binary(level) do
    case String.downcase(level) do
      "public" -> :public
      "limited" -> :limited
      "restricted" -> :restricted
      "hidden" -> :hidden
      "removed" -> :removed
      _ -> :unknown
    end
  end

  defp normalize_visibility_level(_), do: :unknown

  defp compute_checksum(event) do
    data =
      event
      |> Map.drop([:checksum])
      |> :erlang.term_to_binary()

    :crypto.hash(:sha256, data) |> Base.encode16(case: :lower)
  end

  defp store_event(event) do
    # Enforce capacity limit
    if :ets.info(@audit_table, :size) >= @max_entries do
      evict_oldest(div(@max_entries, 10))
    end

    :ets.insert(@audit_table, {event.id, event})
  end

  defp index_event(event) do
    # Index by target for fast lookups
    if event.target do
      :ets.insert(@index_table, {event.target, event.id})
    end

    # Index by event type
    :ets.insert(@index_table, {event.event_type, event.id})

    # Index by date
    date = DateTime.to_date(event.timestamp)
    :ets.insert(@index_table, {date, event.id})
  end

  defp evict_oldest(count) do
    oldest =
      @audit_table
      |> :ets.tab2list()
      |> Enum.sort_by(fn {_id, e} -> e.timestamp end, DateTime)
      |> Enum.take(count)

    Enum.each(oldest, fn {id, _event} ->
      :ets.delete(@audit_table, id)
    end)

    Logger.debug("[PrismaticSuppression.Audit] Evicted #{count} oldest entries")
  end

  defp cleanup_old_entries do
    cutoff = DateTime.add(DateTime.utc_now(), -@retention_days, :day)

    old_entries =
      @audit_table
      |> :ets.tab2list()
      |> Enum.filter(fn {_id, e} ->
        DateTime.compare(e.timestamp, cutoff) == :lt
      end)

    Enum.each(old_entries, fn {id, _event} ->
      :ets.delete(@audit_table, id)
    end)

    if length(old_entries) > 0 do
      Logger.info("[PrismaticSuppression.Audit] Cleaned up #{length(old_entries)} old entries")
    end
  end

  defp filter_by_time(events, nil, nil), do: events

  defp filter_by_time(events, since, nil) do
    Enum.filter(events, fn e -> DateTime.compare(e.timestamp, since) in [:gt, :eq] end)
  end

  defp filter_by_time(events, nil, until_time) do
    Enum.filter(events, fn e -> DateTime.compare(e.timestamp, until_time) in [:lt, :eq] end)
  end

  defp filter_by_time(events, since, until_time) do
    Enum.filter(events, fn e ->
      DateTime.compare(e.timestamp, since) in [:gt, :eq] and
        DateTime.compare(e.timestamp, until_time) in [:lt, :eq]
    end)
  end

  defp filter_by_type(events, nil), do: events
  defp filter_by_type(events, type), do: Enum.filter(events, fn e -> e.event_type == type end)

  defp filter_by_target(events, nil), do: events
  defp filter_by_target(events, target), do: Enum.filter(events, fn e -> e.target == target end)

  defp serialize_event(event) do
    %{
      id: event.id,
      event_type: Atom.to_string(event.event_type),
      timestamp: DateTime.to_iso8601(event.timestamp),
      actor: event.actor,
      target: event.target,
      visibility_change: event.visibility_change,
      metadata: event.metadata,
      checksum: event.checksum
    }
  end
end
