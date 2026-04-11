defmodule PrismaticPerimeterWeb.Sandbox.AuditLogger do
  @moduledoc """
  Audit logging for sandbox operations.

  Provides compliance-ready audit trails for:
  - Network access requests (allowed/denied)
  - Resource limit violations
  - Isolation status changes
  - Emergency lockdowns

  ## Features

  - Compliance-ready audit trails (NIS2, ZKB 264/2025 Sb.)
  - Telemetry event integration
  - Configurable retention policies
  - Export capabilities (JSON, CSV)
  - Time-based filtering and querying

  ## Usage

      # Log network access attempt
      AuditLogger.log_network_access("api.shodan.io", true, %{category: :osint_api})

      # Log resource check
      AuditLogger.log_resource_check(:memory, {:ok, %{used_mb: 256, limit_mb: 512}})

      # Log isolation event
      AuditLogger.log_isolation_event(:mode_change, %{from: :standard, to: :strict})

      # Log emergency lockdown
      AuditLogger.log_lockdown(:memory_exceeded)

      # Get audit trail
      {:ok, entries} = AuditLogger.get_audit_trail(since: ~U[2025-01-01 00:00:00Z])

      # Export audit trail
      {:ok, json} = AuditLogger.export_audit_trail(:json, since: ~U[2025-01-01 00:00:00Z])
  """

  use GenServer

  require Logger

  @max_entries 10_000
  @default_retention_hours 168

  @type entry_type :: :network_access | :resource_check | :isolation_event | :lockdown
  @type export_format :: :json | :csv

  @type audit_entry :: %{
          id: String.t(),
          timestamp: DateTime.t(),
          type: entry_type(),
          action: atom(),
          result: :allowed | :denied | :ok | :error | :warning,
          metadata: map(),
          correlation_id: String.t() | nil
        }

  @type state :: %{
          entries: :queue.queue(audit_entry()),
          entry_count: non_neg_integer(),
          max_entries: non_neg_integer(),
          retention_hours: non_neg_integer(),
          started_at: DateTime.t(),
          stats: %{
            network_access_allowed: non_neg_integer(),
            network_access_denied: non_neg_integer(),
            resource_checks_ok: non_neg_integer(),
            resource_checks_error: non_neg_integer(),
            isolation_events: non_neg_integer(),
            lockdowns: non_neg_integer()
          }
        }

  # Client API

  @doc "Starts the AuditLogger GenServer"
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Logs a network access attempt.

  ## Parameters

  - `host` - The host being accessed
  - `allowed?` - Whether the access was allowed
  - `metadata` - Additional context (category, reason, etc.)

  ## Examples

      AuditLogger.log_network_access("api.shodan.io", true, %{category: :osint_api})
      AuditLogger.log_network_access("malicious.com", false, %{reason: :not_whitelisted})
  """
  @spec log_network_access(String.t(), boolean(), map()) :: :ok
  def log_network_access(host, allowed?, metadata \\ %{}) when is_binary(host) and is_boolean(allowed?) do
    entry =
      build_entry(
        :network_access,
        :check,
        if(allowed?, do: :allowed, else: :denied),
        %{
          host: host,
          allowed: allowed?
        }
        |> Map.merge(metadata)
      )

    GenServer.cast(__MODULE__, {:log, entry})
    emit_telemetry(:network_access, entry)
    :ok
  catch
    :exit, _ -> :ok
  end

  @doc """
  Logs a resource check result.

  ## Parameters

  - `check_type` - Type of check (:memory, :cpu, :operations, :execution_time)
  - `result` - The check result (:ok or {:error, reason})

  ## Examples

      AuditLogger.log_resource_check(:memory, :ok)
      AuditLogger.log_resource_check(:operations, {:error, :max_operations_exceeded})
  """
  @spec log_resource_check(atom(), :ok | {:error, atom()}) :: :ok
  def log_resource_check(check_type, result) when is_atom(check_type) do
    {status, metadata} =
      case result do
        :ok -> {:ok, %{}}
        {:error, reason} -> {:error, %{reason: reason}}
      end

    entry = build_entry(:resource_check, check_type, status, metadata)
    GenServer.cast(__MODULE__, {:log, entry})
    emit_telemetry(:resource_check, entry)
    :ok
  catch
    :exit, _ -> :ok
  end

  @doc """
  Logs an isolation event.

  ## Parameters

  - `event_type` - Type of event (:mode_change, :whitelist_update, :rate_limit_hit, :initialization)
  - `details` - Event details map

  ## Examples

      AuditLogger.log_isolation_event(:mode_change, %{from: :standard, to: :strict})
      AuditLogger.log_isolation_event(:whitelist_update, %{category: :osint_api, host: "new-api.com"})
  """
  @spec log_isolation_event(atom(), map()) :: :ok
  def log_isolation_event(event_type, details \\ %{}) when is_atom(event_type) and is_map(details) do
    entry = build_entry(:isolation_event, event_type, :ok, details)
    GenServer.cast(__MODULE__, {:log, entry})
    emit_telemetry(:isolation_event, entry)
    :ok
  catch
    :exit, _ -> :ok
  end

  @doc """
  Logs an emergency lockdown event.

  ## Parameters

  - `reason` - Reason for lockdown (:memory_exceeded, :security_breach, :manual, etc.)

  ## Examples

      AuditLogger.log_lockdown(:memory_exceeded)
      AuditLogger.log_lockdown(:security_breach)
  """
  @spec log_lockdown(atom()) :: :ok
  def log_lockdown(reason) when is_atom(reason) do
    entry = build_entry(:lockdown, :emergency, :warning, %{reason: reason})
    GenServer.cast(__MODULE__, {:log, entry})
    emit_telemetry(:lockdown, entry)
    Logger.error("[AuditLogger] LOCKDOWN recorded: #{reason}")
    :ok
  catch
    :exit, _ -> :ok
  end

  @doc """
  Retrieves the audit trail with optional filtering.

  ## Options

  - `:since` - Filter entries after this DateTime
  - `:until` - Filter entries before this DateTime
  - `:type` - Filter by entry type (:network_access, :resource_check, :isolation_event, :lockdown)
  - `:result` - Filter by result (:allowed, :denied, :ok, :error, :warning)
  - `:limit` - Maximum number of entries to return (default: 1000)

  ## Examples

      {:ok, entries} = AuditLogger.get_audit_trail()
      {:ok, entries} = AuditLogger.get_audit_trail(since: ~U[2025-01-01 00:00:00Z], type: :network_access)
      {:ok, entries} = AuditLogger.get_audit_trail(result: :denied, limit: 100)
  """
  @spec get_audit_trail(keyword()) :: {:ok, list(audit_entry())}
  def get_audit_trail(opts \\ []) do
    GenServer.call(__MODULE__, {:get_audit_trail, opts}, 15_000)
  catch
    :exit, _ -> {:ok, []}
  end

  @doc """
  Exports the audit trail in the specified format.

  ## Parameters

  - `format` - Export format (:json or :csv)
  - `opts` - Filtering options (same as get_audit_trail/1)

  ## Examples

      {:ok, json} = AuditLogger.export_audit_trail(:json)
      {:ok, csv} = AuditLogger.export_audit_trail(:csv, since: ~U[2025-01-01 00:00:00Z])
  """
  @spec export_audit_trail(export_format(), keyword()) :: {:ok, String.t()} | {:error, atom()}
  def export_audit_trail(format, opts \\ []) when format in [:json, :csv] do
    GenServer.call(__MODULE__, {:export_audit_trail, format, opts}, 15_000)
  catch
    :exit, _ -> {:error, :not_running}
  end

  @doc """
  Clears entries older than the specified DateTime or duration.

  ## Parameters

  - `older_than` - DateTime or integer (hours) to clear entries before

  ## Examples

      AuditLogger.clear_old_entries(~U[2025-01-01 00:00:00Z])
      AuditLogger.clear_old_entries(24)  # Clear entries older than 24 hours
  """
  @spec clear_old_entries(DateTime.t() | non_neg_integer()) :: {:ok, non_neg_integer()}
  def clear_old_entries(older_than) do
    GenServer.call(__MODULE__, {:clear_old_entries, older_than}, 15_000)
  catch
    :exit, _ -> {:ok, 0}
  end

  @doc "Gets current audit logger statistics"
  @spec get_stats() :: map()
  def get_stats do
    GenServer.call(__MODULE__, :get_stats, 15_000)
  catch
    :exit, _ -> %{}
  end

  @doc "Resets all audit entries and statistics"
  @spec reset() :: :ok
  def reset do
    GenServer.call(__MODULE__, :reset, 15_000)
  catch
    :exit, _ -> :ok
  end

  # Server Callbacks

  @impl true
  def init(opts) do
    max_entries = Keyword.get(opts, :max_entries, @max_entries)
    retention_hours = Keyword.get(opts, :retention_hours, @default_retention_hours)

    state = %{
      entries: :queue.new(),
      entry_count: 0,
      max_entries: max_entries,
      retention_hours: retention_hours,
      started_at: DateTime.utc_now(),
      stats: %{
        network_access_allowed: 0,
        network_access_denied: 0,
        resource_checks_ok: 0,
        resource_checks_error: 0,
        isolation_events: 0,
        lockdowns: 0
      }
    }

    # Schedule periodic cleanup
    schedule_cleanup()

    Logger.info("[AuditLogger] Started with max_entries=#{max_entries}, retention_hours=#{retention_hours}")
    {:ok, state}
  end

  @impl true
  def handle_cast({:log, entry}, state) do
    new_state = add_entry(state, entry)
    {:noreply, new_state}
  end

  @impl true
  def handle_call({:get_audit_trail, opts}, _from, state) do
    entries = filter_entries(state.entries, opts)
    {:reply, {:ok, entries}, state}
  end

  @impl true
  def handle_call({:export_audit_trail, format, opts}, _from, state) do
    entries = filter_entries(state.entries, opts)
    result = format_entries(entries, format)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:clear_old_entries, older_than}, _from, state) do
    cutoff = normalize_cutoff(older_than)
    {new_entries, removed_count} = remove_entries_before(state.entries, cutoff)

    new_state = %{state | entries: new_entries, entry_count: state.entry_count - removed_count}

    Logger.info("[AuditLogger] Cleared #{removed_count} entries older than #{cutoff}")
    {:reply, {:ok, removed_count}, new_state}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    stats = %{
      entry_count: state.entry_count,
      max_entries: state.max_entries,
      retention_hours: state.retention_hours,
      uptime_seconds: DateTime.diff(DateTime.utc_now(), state.started_at),
      started_at: state.started_at,
      counters: state.stats
    }

    {:reply, stats, state}
  end

  @impl true
  def handle_call(:reset, _from, state) do
    new_state = %{
      state
      | entries: :queue.new(),
        entry_count: 0,
        stats: %{
          network_access_allowed: 0,
          network_access_denied: 0,
          resource_checks_ok: 0,
          resource_checks_error: 0,
          isolation_events: 0,
          lockdowns: 0
        }
    }

    Logger.info("[AuditLogger] Reset - all entries cleared")
    {:reply, :ok, new_state}
  end

  @impl true
  def handle_info(:cleanup, state) do
    cutoff = DateTime.add(DateTime.utc_now(), -state.retention_hours, :hour)
    {new_entries, removed_count} = remove_entries_before(state.entries, cutoff)

    new_state = %{state | entries: new_entries, entry_count: state.entry_count - removed_count}

    if removed_count > 0 do
      Logger.debug("[AuditLogger] Periodic cleanup removed #{removed_count} entries")
    end

    schedule_cleanup()
    {:noreply, new_state}
  end

  # Private Functions

  defp build_entry(type, action, result, metadata) do
    %{
      id: generate_id(),
      timestamp: DateTime.utc_now(),
      type: type,
      action: action,
      result: result,
      metadata: metadata,
      correlation_id: Process.get(:correlation_id)
    }
  end

  defp generate_id do
    :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)
  end

  defp add_entry(state, entry) do
    # Update stats
    new_stats = update_stats(state.stats, entry)

    # Add to queue (at the back)
    new_entries = :queue.in(entry, state.entries)
    new_count = state.entry_count + 1

    # Trim if exceeding max
    {final_entries, final_count} =
      if new_count > state.max_entries do
        {{:value, _old}, trimmed} = :queue.out(new_entries)
        {trimmed, new_count - 1}
      else
        {new_entries, new_count}
      end

    %{state | entries: final_entries, entry_count: final_count, stats: new_stats}
  end

  defp update_stats(stats, entry) do
    case {entry.type, entry.result} do
      {:network_access, :allowed} ->
        %{stats | network_access_allowed: stats.network_access_allowed + 1}

      {:network_access, :denied} ->
        %{stats | network_access_denied: stats.network_access_denied + 1}

      {:resource_check, :ok} ->
        %{stats | resource_checks_ok: stats.resource_checks_ok + 1}

      {:resource_check, :error} ->
        %{stats | resource_checks_error: stats.resource_checks_error + 1}

      {:isolation_event, _} ->
        %{stats | isolation_events: stats.isolation_events + 1}

      {:lockdown, _} ->
        %{stats | lockdowns: stats.lockdowns + 1}

      _ ->
        stats
    end
  end

  defp filter_entries(queue, opts) do
    since = Keyword.get(opts, :since)
    until_time = Keyword.get(opts, :until)
    type = Keyword.get(opts, :type)
    result = Keyword.get(opts, :result)
    limit = Keyword.get(opts, :limit, 1000)

    queue
    |> :queue.to_list()
    |> Enum.filter(fn entry ->
      matches_since?(entry, since) and
        matches_until?(entry, until_time) and
        matches_type?(entry, type) and
        matches_result?(entry, result)
    end)
    |> Enum.take(limit)
  end

  defp matches_since?(_entry, nil), do: true
  defp matches_since?(entry, since), do: DateTime.compare(entry.timestamp, since) in [:gt, :eq]

  defp matches_until?(_entry, nil), do: true
  defp matches_until?(entry, until_time), do: DateTime.compare(entry.timestamp, until_time) in [:lt, :eq]

  defp matches_type?(_entry, nil), do: true
  defp matches_type?(entry, type), do: entry.type == type

  defp matches_result?(_entry, nil), do: true
  defp matches_result?(entry, result), do: entry.result == result

  defp format_entries(entries, :json) do
    json_entries =
      Enum.map(entries, fn entry ->
        %{
          id: entry.id,
          timestamp: DateTime.to_iso8601(entry.timestamp),
          type: Atom.to_string(entry.type),
          action: Atom.to_string(entry.action),
          result: Atom.to_string(entry.result),
          metadata: stringify_metadata(entry.metadata),
          correlation_id: entry.correlation_id
        }
      end)

    case Jason.encode(json_entries, pretty: true) do
      {:ok, json} -> {:ok, json}
      {:error, reason} -> {:error, {:json_encode_failed, reason}}
    end
  end

  defp format_entries(entries, :csv) do
    header = "id,timestamp,type,action,result,metadata,correlation_id\n"

    rows =
      Enum.map(entries, fn entry ->
        metadata_str = entry.metadata |> stringify_metadata() |> inspect()

        [
          entry.id,
          DateTime.to_iso8601(entry.timestamp),
          Atom.to_string(entry.type),
          Atom.to_string(entry.action),
          Atom.to_string(entry.result),
          "\"#{String.replace(metadata_str, "\"", "\"\"")}\"",
          entry.correlation_id || ""
        ]
        |> Enum.join(",")
      end)

    {:ok, header <> Enum.join(rows, "\n")}
  end

  defp stringify_metadata(metadata) do
    Map.new(metadata, fn
      {k, v} when is_atom(v) -> {Atom.to_string(k), Atom.to_string(v)}
      {k, v} when is_atom(k) -> {Atom.to_string(k), v}
      {k, v} -> {k, v}
    end)
  end

  defp normalize_cutoff(%DateTime{} = dt), do: dt

  defp normalize_cutoff(hours) when is_integer(hours) and hours > 0 do
    DateTime.add(DateTime.utc_now(), -hours, :hour)
  end

  defp remove_entries_before(queue, cutoff) do
    list = :queue.to_list(queue)

    filtered =
      Enum.filter(list, fn entry ->
        DateTime.compare(entry.timestamp, cutoff) in [:gt, :eq]
      end)

    removed_count = length(list) - length(filtered)
    {:queue.from_list(filtered), removed_count}
  end

  defp schedule_cleanup do
    # Run cleanup every hour
    Process.send_after(self(), :cleanup, to_timeout(hour: 1))
  end

  defp emit_telemetry(event_type, entry) do
    :telemetry.execute(
      [:prismatic_perimeter, :sandbox, :audit, event_type],
      %{count: 1},
      %{
        type: entry.type,
        action: entry.action,
        result: entry.result,
        timestamp: entry.timestamp
      }
    )
  end
end
