defmodule PrismaticWeb.Ops.AuditStore do
  @moduledoc """
  Audit store for logging system events and operations.

  This module provides centralized logging for all system operations,
  security events, and administrative actions.

  ## Performance Characteristics
  - ETS-backed event storage for high-throughput logging
  - Circular buffer with automatic expiration
  - O(1) event insertion
  - Efficient filtering and aggregation
  - Memory-bounded with configurable limits
  """

  require Logger

  @ets_table :audit_store
  @max_events 10_000
  @retention_hours 72

  @doc """
  Initialize the audit store.
  Called automatically during application startup.
  """
  def init do
    case :ets.whereis(@ets_table) do
      :undefined ->
        :ets.new(@ets_table, [
          :ordered_set,
          :public,
          :named_table,
          read_concurrency: true,
          write_concurrency: true
        ])

        # Schedule periodic cleanup
        schedule_cleanup()

      _table_ref ->
        # Table already exists, do nothing
        :ok
    end

    :ok
  end

  @doc """
  Log an audit event.

  ## Examples

      iex> PrismaticWeb.Ops.AuditStore.log_event(%{action: "user_login", user_id: "123"})
      :ok
  """
  @spec log_event(term()) :: term()
  def log_event(event) when is_map(event) do
    timestamp = DateTime.truncate(DateTime.utc_now(), :second)
    event_id = generate_event_id(timestamp)

    event_record = %{
      id: event_id,
      timestamp: timestamp,
      event: event,
      severity: Map.get(event, :severity, "info")
    }

    try do
      :ets.insert(@ets_table, {event_id, event_record})
      Logger.info("Audit event: #{inspect(event)}")
      maybe_cleanup_old_events()
      :ok
    rescue
      ArgumentError ->
        # Table doesn't exist, initialize it
        init()
        :ets.insert(@ets_table, {event_id, event_record})
        :ok
    end
  end

  @doc """
  Log an audit event with event type.

  ## Examples

      iex> PrismaticWeb.Ops.AuditStore.log_event("authorization.requested", %{user_id: "123"})
      :ok

      iex> PrismaticWeb.Ops.AuditStore.log_event("command.executed", %{command_id: "cmd_123", result: "success"}, :high)
      :ok
  """
  @spec log_event(term(), term()) :: term()
  def log_event(event_type, event_data) when is_binary(event_type) and is_map(event_data) do
    event =
      event_data
      |> Map.put(:event_type, event_type)
      |> Map.put_new(:severity, "info")

    log_event(event)
  end

  @spec log_event(term(), term(), term()) :: term()
  def log_event(event_type, event_data, severity) when is_binary(event_type) and is_map(event_data) do
    event =
      event_data
      |> Map.put(:event_type, event_type)
      |> Map.put(:severity, to_string(severity))

    log_event(event)
  end

  @doc """
  Get audit events for a specific command.

  ## Examples

      iex> PrismaticWeb.Ops.AuditStore.get_events_for_command("cmd_123")
      [%{event_type: "command.created", ...}, ...]
  """
  @spec get_events_for_command(term()) :: {:ok, term()} | {:error, term()}
  def get_events_for_command(command_id) do
    @ets_table
    |> :ets.tab2list()
    |> Enum.map(fn {_id, record} -> record end)
    |> Enum.filter(fn record ->
      event = Map.get(record, :event, %{})
      Map.get(event, :command_id) == command_id
    end)
    |> Enum.sort_by(&Map.get(&1, :timestamp), {:desc, DateTime})
  rescue
    ArgumentError ->
      init()
      []
  end

  @doc """
  Get audit statistics for a given time range.

  ## Examples

      iex> PrismaticWeb.Ops.AuditStore.get_audit_stats(:last_24h)
      %{total_events: 42, events_by_type: %{"command.created" => 10}, events_by_severity: %{"info" => 30}}
  """
  @spec get_audit_stats(term()) :: {:ok, term()} | {:error, term()}
  def get_audit_stats(time_range \\ :last_24h) do
    cutoff_time = calculate_cutoff_time(time_range)

    events =
      try do
        @ets_table
        |> :ets.tab2list()
        |> Enum.map(fn {_id, record} -> record end)
        |> Enum.filter(fn record ->
          DateTime.compare(Map.get(record, :timestamp), cutoff_time) != :lt
        end)
      rescue
        ArgumentError ->
          init()
          []
      end

    %{
      total_events: length(events),
      events_by_type: aggregate_by_type(events),
      events_by_severity: aggregate_by_severity(events),
      time_range: time_range,
      cutoff_time: cutoff_time
    }
  end

  @doc """
  Create an audit bundle for a command (for export/investigation).

  ## Examples

      iex> PrismaticWeb.Ops.AuditStore.create_audit_bundle("cmd_123")
      {:ok, %{command_id: "cmd_123", events: [...], summary: %{}, bundle_id: "..."}}
  """
  @spec create_audit_bundle(term()) :: {:ok, term()} | {:error, term()}
  def create_audit_bundle(command_id) do
    events = get_events_for_command(command_id)

    bundle = %{
      bundle_id: generate_bundle_id(),
      command_id: command_id,
      events: events,
      event_count: length(events),
      summary: %{
        first_event: List.first(events),
        last_event: List.last(events),
        event_types: events |> Enum.map(&get_in(&1, [:event, :event_type])) |> Enum.uniq()
      },
      created_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }

    log_event("audit.bundle_created", %{
      command_id: command_id,
      bundle_id: bundle.bundle_id,
      event_count: bundle.event_count
    })

    {:ok, bundle}
  end

  @doc """
  Export audit events with filters and format.

  ## Parameters
    - filters: Map of filter criteria
      - :from - DateTime start (optional)
      - :to - DateTime end (optional)
      - :event_type - Filter by event type (optional)
      - :severity - Filter by severity (optional)
    - format: :csv | :xml | :json

  ## Returns
    - {:ok, data, content_type} on success
    - {:error, reason} on failure

  ## Examples

      iex> PrismaticWeb.Ops.AuditStore.export_audit_events(%{severity: "high"}, :csv)
      {:ok, "event_type,timestamp,severity\\n...", "text/csv"}
  """
  @spec export_audit_events(term(), term()) :: term()
  def export_audit_events(filters, format) do
    events =
      try do
        @ets_table
        |> :ets.tab2list()
        |> Enum.map(fn {_id, record} -> record end)
        |> apply_filters(filters)
        |> Enum.sort_by(&Map.get(&1, :timestamp), {:desc, DateTime})
      rescue
        ArgumentError ->
          init()
          []
      end

    case format do
      :csv ->
        csv_data = format_as_csv(events)
        {:ok, csv_data, "text/csv"}

      :xml ->
        xml_data = format_as_xml(events)
        {:ok, xml_data, "application/xml"}

      :json ->
        # Convert events to JSON-serializable format
        serializable_events =
          Enum.map(events, fn record ->
            %{
              id: record |> Map.get(:id) |> elem(1),
              timestamp: record |> Map.get(:timestamp) |> DateTime.to_iso8601(),
              event: Map.get(record, :event),
              severity: Map.get(record, :severity)
            }
          end)

        json_data = Jason.encode!(serializable_events, pretty: true)
        {:ok, json_data, "application/json"}

      _ ->
        {:error, :unsupported_format}
    end
  end

  # Private Functions

  defp generate_event_id(timestamp) do
    unix_micros = DateTime.to_unix(timestamp, :microsecond)
    random = 4 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)
    {unix_micros, random}
  end

  defp generate_bundle_id do
    "bundle_#{8 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)}"
  end

  defp calculate_cutoff_time(:last_hour) do
    DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-3600, :second)
  end

  defp calculate_cutoff_time(:last_24h) do
    DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-86_400, :second)
  end

  defp calculate_cutoff_time(:last_week) do
    DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-604_800, :second)
  end

  defp calculate_cutoff_time(_) do
    DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-86_400, :second)
  end

  defp aggregate_by_type(events) do
    Enum.reduce(events, %{}, fn record, acc ->
      event_type = get_in(record, [:event, :event_type]) || "unknown"
      Map.update(acc, event_type, 1, &(&1 + 1))
    end)
  end

  defp aggregate_by_severity(events) do
    Enum.reduce(events, %{}, fn record, acc ->
      severity = Map.get(record, :severity, "info")
      Map.update(acc, severity, 1, &(&1 + 1))
    end)
  end

  defp apply_filters(events, filters) do
    events
    |> maybe_filter_by_time(Map.get(filters, :from), Map.get(filters, :to))
    |> maybe_filter_by_event_type(Map.get(filters, :event_type))
    |> maybe_filter_by_severity(Map.get(filters, :severity))
  end

  defp maybe_filter_by_time(events, nil, nil), do: events

  defp maybe_filter_by_time(events, from, to) do
    Enum.filter(events, fn record ->
      timestamp = Map.get(record, :timestamp)

      from_ok = is_nil(from) or DateTime.compare(timestamp, from) != :lt
      to_ok = is_nil(to) or DateTime.compare(timestamp, to) != :gt

      from_ok and to_ok
    end)
  end

  defp maybe_filter_by_event_type(events, nil), do: events

  defp maybe_filter_by_event_type(events, event_type) do
    Enum.filter(events, fn record ->
      get_in(record, [:event, :event_type]) == event_type
    end)
  end

  defp maybe_filter_by_severity(events, nil), do: events

  defp maybe_filter_by_severity(events, severity) do
    Enum.filter(events, fn record ->
      Map.get(record, :severity) == severity
    end)
  end

  defp format_as_csv(events) do
    header = "event_id,timestamp,event_type,severity,data\n"

    rows =
      Enum.map_join(events, "\n", fn record ->
        event = Map.get(record, :event, %{})

        Enum.join(
          [
            record |> Map.get(:id) |> elem(1),
            record |> Map.get(:timestamp) |> DateTime.to_iso8601(),
            Map.get(event, :event_type, ""),
            Map.get(record, :severity, ""),
            event |> Jason.encode!() |> String.replace("\"", "\"\"")
          ],
          ","
        )
      end)

    header <> rows <> "\n"
  end

  defp format_as_xml(events) do
    xml_events =
      Enum.map_join(events, fn record ->
        event = Map.get(record, :event, %{})

        """
          <event>
            <id>#{record |> Map.get(:id) |> elem(1)}</id>
            <timestamp>#{record |> Map.get(:timestamp) |> DateTime.to_iso8601()}</timestamp>
            <event_type>#{Map.get(event, :event_type, "")}</event_type>
            <severity>#{Map.get(record, :severity, "")}</severity>
            <data>#{Jason.encode!(event)}</data>
          </event>
        """
      end)

    """
    <?xml version="1.0" encoding="UTF-8"?>
    <audit_events>
    #{xml_events}</audit_events>
    """
  end

  defp maybe_cleanup_old_events do
    count = :ets.info(@ets_table, :size)

    if count > @max_events do
      # Delete oldest 10% of events
      delete_count = div(@max_events, 10)

      @ets_table
      |> :ets.tab2list()
      |> Enum.take(delete_count)
      |> Enum.each(fn {id, _record} -> :ets.delete(@ets_table, id) end)
    end
  rescue
    _e -> :ok
  end

  defp schedule_cleanup do
    # Schedule cleanup every hour
    Process.send_after(self(), :cleanup_old_events, to_timeout(hour: 1))
  end

  @doc false
  def handle_info(:cleanup_old_events, state) do
    cutoff = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-@retention_hours * 3600, :second)

    try do
      @ets_table
      |> :ets.tab2list()
      |> Enum.filter(fn {_id, record} ->
        DateTime.before?(Map.get(record, :timestamp), cutoff)
      end)
      |> Enum.each(fn {id, _record} -> :ets.delete(@ets_table, id) end)
    rescue
      _e -> :ok
    end

    schedule_cleanup()
    {:noreply, state}
  end
end
