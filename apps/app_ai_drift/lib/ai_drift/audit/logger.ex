defmodule AppAiDrift.Audit.Logger do
  @moduledoc """
  Audit logging system for AI Drift.

  Logs all API calls and significant system events to database for:
  - Compliance tracking
  - Security monitoring
  - Performance analysis
  - Debugging and troubleshooting
  """

  use GenServer
  require Logger

  # alias AppAiDrift.Repo
  # alias AppAiDrift.Audit.LogEntry

  @type event_type ::
          :api_call
          | :authentication
          | :authorization
          | :data_access
          | :configuration_change
          | :drift_detection
          | :alert_triggered

  @type severity :: :info | :warning | :error | :critical

  # GenServer state
  defstruct [:buffer, :buffer_size, :flush_interval, :max_buffer_size]

  # Default configuration
  # milliseconds
  @default_flush_interval 1000
  @default_max_buffer_size 100

  ## Client API

  @doc """
  Starts the audit logger GenServer.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Logs an API call event.
  """
  @spec log_api_call(map()) :: :ok
  def log_api_call(params) do
    log_event(:api_call, params)
  end

  @doc """
  Logs an authentication event.
  """
  @spec log_authentication(String.t(), String.t(), boolean(), map()) :: :ok
  def log_authentication(user, method, success, metadata \\ %{}) do
    log_event(:authentication, %{
      user: user,
      method: method,
      success: success,
      metadata: metadata
    })
  end

  @doc """
  Logs an authorization event.
  """
  @spec log_authorization(String.t(), String.t(), String.t(), boolean(), map()) :: :ok
  def log_authorization(user, resource, action, granted, metadata \\ %{}) do
    log_event(:authorization, %{
      user: user,
      resource: resource,
      action: action,
      granted: granted,
      metadata: metadata
    })
  end

  @doc """
  Logs a data access event.
  """
  @spec log_data_access(String.t(), String.t(), String.t(), map()) :: :ok
  def log_data_access(user, entity_type, entity_id, metadata \\ %{}) do
    log_event(:data_access, %{
      user: user,
      entity_type: entity_type,
      entity_id: entity_id,
      metadata: metadata
    })
  end

  @doc """
  Logs a configuration change event.
  """
  @spec log_configuration_change(String.t(), String.t(), term(), term(), map()) :: :ok
  def log_configuration_change(user, setting, old_value, new_value, metadata \\ %{}) do
    log_event(:configuration_change, %{
      user: user,
      setting: setting,
      old_value: sanitize_value(old_value),
      new_value: sanitize_value(new_value),
      metadata: metadata
    })
  end

  @doc """
  Logs a drift detection event.
  """
  @spec log_drift_detection(String.t(), float(), map()) :: :ok
  def log_drift_detection(system_id, magnitude, details) do
    log_event(:drift_detection, %{
      system_id: system_id,
      magnitude: magnitude,
      details: details
    })
  end

  @doc """
  Logs an alert triggered event.
  """
  @spec log_alert(String.t(), severity(), map()) :: :ok
  def log_alert(alert_type, severity, details) do
    log_event(:alert_triggered, %{
      alert_type: alert_type,
      severity: severity,
      details: details
    })
  end

  @doc """
  Generic event logging function.
  """
  @spec log_event(event_type(), map()) :: :ok
  def log_event(event_type, params) do
    GenServer.cast(__MODULE__, {:log, event_type, params})
  end

  @doc """
  Forces immediate flush of buffered log entries.
  """
  @spec flush() :: :ok
  def flush do
    GenServer.call(__MODULE__, :flush)
  end

  @doc """
  Queries audit logs with filters.
  """
  @spec query_logs(map()) :: {:ok, list()} | {:error, term()}
  def query_logs(filters \\ %{}) do
    GenServer.call(__MODULE__, {:query, filters})
  end

  ## Server Callbacks

  @impl GenServer
  def init(opts) do
    # Schedule periodic flush
    flush_interval = Keyword.get(opts, :flush_interval, @default_flush_interval)
    max_buffer_size = Keyword.get(opts, :max_buffer_size, @default_max_buffer_size)

    Process.send_after(self(), :flush, flush_interval)

    state = %__MODULE__{
      buffer: [],
      buffer_size: 0,
      flush_interval: flush_interval,
      max_buffer_size: max_buffer_size
    }

    {:ok, state}
  end

  @impl GenServer
  def handle_cast({:log, event_type, params}, state) do
    entry = build_log_entry(event_type, params)
    new_buffer = [entry | state.buffer]
    new_size = state.buffer_size + 1

    # Check if we need to flush
    if new_size >= state.max_buffer_size do
      flush_to_database(new_buffer)
      {:noreply, %{state | buffer: [], buffer_size: 0}}
    else
      {:noreply, %{state | buffer: new_buffer, buffer_size: new_size}}
    end
  end

  @impl GenServer
  def handle_call(:flush, _from, state) do
    if state.buffer_size > 0 do
      flush_to_database(state.buffer)
    end

    {:reply, :ok, %{state | buffer: [], buffer_size: 0}}
  end

  @impl GenServer
  def handle_call({:query, filters}, _from, state) do
    result = query_database(filters)
    {:reply, result, state}
  end

  @impl GenServer
  def handle_info(:flush, state) do
    # Periodic flush
    if state.buffer_size > 0 do
      flush_to_database(state.buffer)
    end

    # Schedule next flush
    Process.send_after(self(), :flush, state.flush_interval)

    {:noreply, %{state | buffer: [], buffer_size: 0}}
  end

  ## Private Functions

  @spec build_log_entry(event_type(), map()) :: map()
  defp build_log_entry(event_type, params) do
    %{
      event_type: event_type,
      timestamp: DateTime.utc_now(),
      user: Map.get(params, :user, "system"),
      tenant_id: Map.get(params, :tenant_id, "default"),
      ip_address: Map.get(params, :ip_address),
      user_agent: Map.get(params, :user_agent),
      request_id: Map.get(params, :request_id),
      session_id: Map.get(params, :session_id),
      action: Map.get(params, :action),
      resource: Map.get(params, :resource),
      result: Map.get(params, :result),
      response_code: Map.get(params, :response_code),
      response_time_ms: Map.get(params, :response_time_ms),
      metadata: Map.get(params, :metadata, %{}),
      details:
        Map.drop(params, [
          :user,
          :tenant_id,
          :ip_address,
          :user_agent,
          :request_id,
          :session_id,
          :action,
          :resource,
          :result,
          :response_code,
          :response_time_ms,
          :metadata
        ])
    }
  end

  @spec flush_to_database(list()) :: :ok | {:error, term()}
  defp flush_to_database(entries) do
    # For now, log to console and ETS
    # In production, this would insert into ai_drift_audit_logs table

    # Store in ETS for immediate query capability
    table = ensure_audit_table()

    Enum.each(entries, fn entry ->
      :ets.insert(table, {entry.timestamp, entry})
    end)

    # Log summary
    Logger.info("Flushed #{length(entries)} audit log entries",
      event_types: entries |> Enum.map(& &1.event_type) |> Enum.frequencies()
    )

    :ok
  rescue
    error ->
      Logger.error("Failed to flush audit logs: #{inspect(error)}")
      {:error, error}
  end

  @spec query_database(map()) :: {:ok, list()} | {:error, term()}
  defp query_database(filters) do
    table = ensure_audit_table()

    # Simple filtering implementation
    # In production, this would query PostgreSQL
    entries = :ets.tab2list(table)

    filtered =
      Enum.filter(entries, fn {_ts, entry} ->
        matches_filters?(entry, filters)
      end)
      |> Enum.map(fn {_ts, entry} -> entry end)
      |> Enum.sort_by(& &1.timestamp, {:desc, DateTime})

    {:ok, filtered}
  rescue
    error ->
      {:error, error}
  end

  @spec matches_filters?(map(), map()) :: boolean()
  defp matches_filters?(entry, filters) do
    Enum.all?(filters, fn {key, value} ->
      case Map.get(entry, key) do
        nil -> false
        entry_value -> entry_value == value
      end
    end)
  end

  @spec sanitize_value(term()) :: term()
  defp sanitize_value(value) when is_binary(value) do
    # Mask sensitive data
    if String.contains?(value, ["password", "token", "key", "secret"]) do
      "***REDACTED***"
    else
      value
    end
  end

  defp sanitize_value(value) when is_map(value) do
    Map.new(value, fn {k, v} -> {k, sanitize_value(v)} end)
  end

  defp sanitize_value(value) when is_list(value) do
    Enum.map(value, &sanitize_value/1)
  end

  defp sanitize_value(value), do: value

  @spec ensure_audit_table() :: atom()
  defp ensure_audit_table do
    table_name = :ai_drift_audit_logs

    case :ets.whereis(table_name) do
      :undefined ->
        :ets.new(table_name, [
          :ordered_set,
          :public,
          :named_table,
          {:read_concurrency, true}
        ])

      _tid ->
        table_name
    end
  end
end
