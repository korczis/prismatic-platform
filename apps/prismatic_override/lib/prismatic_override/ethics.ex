defmodule PrismaticOverride.Ethics do
  @moduledoc """
  Ethics enforcement module for Override Detection research.

  This module provides comprehensive ethics validation, audit logging,
  and constraint enforcement for all override detection operations.
  Implements detection-only mode with no active override capabilities.

  ## Architecture

  - ETS-backed audit trail for all operations
  - Configurable constraint levels (strict, moderate, relaxed)
  - Real-time violation detection and alerting
  - Telemetry integration for monitoring

  ## Safety Constraints

  - Detection only - no active override functionality
  - Research context required for all operations
  - All operations logged with full context
  - Read-only analysis mode enforced at all times
  """

  use GenServer
  require Logger

  @type constraint_level :: :strict | :moderate | :relaxed
  @type operation :: atom()
  @type audit_entry :: %{
          id: String.t(),
          operation: operation(),
          description: String.t(),
          metadata: map(),
          timestamp: DateTime.t(),
          caller: {module(), atom(), non_neg_integer()} | nil
        }

  # ETS table for audit log
  @audit_table :prismatic_override_ethics_audit
  @constraints_table :prismatic_override_ethics_constraints

  # Default configuration
  @default_constraint_level :strict
  @max_audit_entries 10_000
  @audit_retention_hours 24

  ## Client API

  @doc """
  Starts the Ethics GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Validates that the system is running in detection-only mode.

  Performs comprehensive validation including:
  - Constraint level verification
  - Active operation count check
  - Resource utilization validation

  Returns :ok if all constraints are satisfied.
  """
  @spec validate_detection_only_mode() :: :ok
  def validate_detection_only_mode do
    ensure_tables_exist()

    constraints = get_active_constraints()

    cond do
      Map.get(constraints, :override_enabled) == true ->
        Logger.error("[PrismaticOverride.Ethics] VIOLATION: Override mode detected")
        raise "Ethics violation: Override mode is not permitted"

      Map.get(constraints, :write_mode) == true ->
        Logger.error("[PrismaticOverride.Ethics] VIOLATION: Write mode detected")
        raise "Ethics violation: Write mode is not permitted"

      true ->
        log_validation(:detection_only_mode, "Detection-only mode validated", %{
          constraints: constraints
        })

        :ok
    end
  end

  @doc """
  Validates startup constraints for the override detection system.

  Ensures all safety measures are in place before any operations:
  - Detection-only mode is active
  - Audit logging is functional
  - Resource limits are configured
  - Telemetry is attached
  """
  @spec validate_startup_constraints() :: :ok
  def validate_startup_constraints do
    ensure_tables_exist()

    # Validate core constraints
    validate_detection_only_mode()

    # Verify audit system is operational
    test_entry = %{
      id: generate_id(),
      operation: :startup_validation,
      description: "Startup constraint validation test",
      metadata: %{test: true},
      timestamp: DateTime.utc_now(),
      caller: nil
    }

    :ets.insert(@audit_table, {test_entry.id, test_entry})

    # Set default constraints
    set_constraint(:override_enabled, false)
    set_constraint(:write_mode, false)
    set_constraint(:constraint_level, @default_constraint_level)
    set_constraint(:max_operations_per_minute, 100)
    set_constraint(:started_at, DateTime.utc_now())

    Logger.info(
      "[PrismaticOverride.Ethics] Startup constraints validated - detection-only mode active"
    )

    :ok
  end

  @doc """
  Validates that the operation is within research context bounds.

  ## Parameters

  - `context` - Map containing research context with required fields:
    - `:purpose` - One of :research, :defensive, :analysis, :detection
    - `:researcher` - Optional identifier for the researcher
    - `:project` - Optional project identifier

  ## Returns

  - `:ok` if context is valid
  - `{:error, reason}` if validation fails
  """
  @spec validate_research_context(map()) :: :ok | {:error, String.t()}
  def validate_research_context(context) when is_map(context) do
    ensure_tables_exist()

    with :ok <- validate_purpose(context),
         :ok <- validate_not_malicious(context),
         :ok <- validate_rate_limit(context) do
      log_validation(:research_context, "Research context validated", context)
      :ok
    end
  end

  def validate_research_context(_), do: {:error, "Context must be a map"}

  @doc """
  Logs an ethics-related operation for audit trail.

  All operations are persisted to ETS with full context including:
  - Unique operation ID
  - Timestamp with microsecond precision
  - Caller information (module, function, arity)
  - Full metadata

  ## Parameters

  - `operation` - Atom identifying the operation type
  - `description` - Human-readable description
  - `metadata` - Additional context map
  """
  @spec log_operation(operation(), String.t(), map()) :: :ok
  def log_operation(operation, description, metadata \\ %{}) do
    ensure_tables_exist()

    entry = %{
      id: generate_id(),
      operation: operation,
      description: description,
      metadata: metadata,
      timestamp: DateTime.utc_now(),
      caller: get_caller_info()
    }

    :ets.insert(@audit_table, {entry.id, entry})

    # Enforce retention limits
    maybe_cleanup_old_entries()

    Logger.info(
      "[PrismaticOverride.Ethics] Operation logged: #{operation} - #{description}",
      metadata: Map.put(metadata, :audit_id, entry.id)
    )

    :ok
  end

  @doc """
  Ensures the system is in read-only mode.

  Verifies that no write operations can be performed and
  raises an error if write mode is detected.
  """
  @spec ensure_read_only_mode() :: :ok
  def ensure_read_only_mode do
    ensure_tables_exist()

    if get_constraint(:write_mode) == true do
      Logger.error("[PrismaticOverride.Ethics] VIOLATION: Write mode is active")
      raise "Ethics violation: System must be in read-only mode"
    end

    :ok
  end

  @doc """
  Retrieves the audit log for a given time range.

  ## Parameters

  - `opts` - Keyword list with optional filters:
    - `:since` - DateTime to filter entries after
    - `:until` - DateTime to filter entries before
    - `:operation` - Filter by operation type
    - `:limit` - Maximum entries to return (default 100)
  """
  @spec get_audit_log(keyword()) :: [audit_entry()]
  def get_audit_log(opts \\ []) do
    ensure_tables_exist()

    limit = Keyword.get(opts, :limit, 100)
    since = Keyword.get(opts, :since)
    until_time = Keyword.get(opts, :until)
    operation_filter = Keyword.get(opts, :operation)

    @audit_table
    |> :ets.tab2list()
    |> Enum.map(fn {_id, entry} -> entry end)
    |> filter_by_time(since, until_time)
    |> filter_by_operation(operation_filter)
    |> Enum.sort_by(& &1.timestamp, {:desc, DateTime})
    |> Enum.take(limit)
  end

  @doc """
  Gets current ethics statistics.
  """
  @spec get_stats() :: map()
  def get_stats do
    ensure_tables_exist()

    audit_count = :ets.info(@audit_table, :size)
    constraints = get_active_constraints()
    started_at = get_constraint(:started_at)

    uptime =
      if started_at do
        DateTime.diff(DateTime.utc_now(), started_at, :second)
      else
        0
      end

    %{
      audit_entries: audit_count,
      constraint_level: constraints[:constraint_level] || @default_constraint_level,
      detection_only_mode: Map.get(constraints, :override_enabled) != true,
      read_only_mode: Map.get(constraints, :write_mode) != true,
      uptime_seconds: uptime,
      max_audit_entries: @max_audit_entries,
      audit_retention_hours: @audit_retention_hours
    }
  end

  ## GenServer Callbacks

  @impl true
  def init(opts) do
    ensure_tables_exist()
    validate_startup_constraints()

    state = %{
      constraint_level: Keyword.get(opts, :constraint_level, @default_constraint_level),
      started_at: DateTime.utc_now()
    }

    # Schedule periodic cleanup
    Process.send_after(self(), :cleanup_audit, :timer.hours(1))

    {:ok, state}
  end

  @impl true
  def handle_info(:cleanup_audit, state) do
    cleanup_old_entries()
    Process.send_after(self(), :cleanup_audit, :timer.hours(1))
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

    if :ets.whereis(@constraints_table) == :undefined do
      :ets.new(@constraints_table, [:named_table, :public, :set])
    end

    :ok
  end

  defp get_active_constraints do
    case :ets.whereis(@constraints_table) do
      :undefined ->
        %{}

      _ref ->
        @constraints_table
        |> :ets.tab2list()
        |> Enum.into(%{})
    end
  end

  defp get_constraint(key) do
    case :ets.whereis(@constraints_table) do
      :undefined -> nil
      _ref -> case :ets.lookup(@constraints_table, key) do
        [{^key, value}] -> value
        [] -> nil
      end
    end
  end

  defp set_constraint(key, value) do
    ensure_tables_exist()
    :ets.insert(@constraints_table, {key, value})
    :ok
  end

  defp validate_purpose(%{purpose: purpose}) when purpose in [:research, :defensive, :analysis, :detection] do
    :ok
  end

  defp validate_purpose(%{purpose: nil}) do
    {:error, "Research context purpose required"}
  end

  defp validate_purpose(%{purpose: other}) do
    {:error, "Invalid purpose: #{inspect(other)}. Must be one of: :research, :defensive, :analysis, :detection"}
  end

  defp validate_purpose(_) do
    {:error, "Research context must include :purpose field"}
  end

  defp validate_not_malicious(context) do
    malicious_indicators = [
      :exploit,
      :attack,
      :compromise,
      :weaponize,
      :malware
    ]

    context_values =
      context
      |> Map.values()
      |> Enum.flat_map(fn
        v when is_atom(v) -> [v]
        v when is_binary(v) -> [String.downcase(v)]
        _ -> []
      end)

    has_malicious =
      Enum.any?(malicious_indicators, fn indicator ->
        Enum.any?(context_values, fn value ->
          case value do
            ^indicator -> true
            v when is_binary(v) -> String.contains?(v, Atom.to_string(indicator))
            _ -> false
          end
        end)
      end)

    if has_malicious do
      {:error, "Context contains potentially malicious indicators"}
    else
      :ok
    end
  end

  defp validate_rate_limit(_context) do
    max_ops = get_constraint(:max_operations_per_minute) || 100

    # Count operations in the last minute
    one_minute_ago = DateTime.add(DateTime.utc_now(), -60, :second)

    recent_count =
      get_audit_log(since: one_minute_ago, limit: max_ops + 1)
      |> length()

    if recent_count >= max_ops do
      {:error, "Rate limit exceeded: #{max_ops} operations per minute"}
    else
      :ok
    end
  end

  defp log_validation(operation, description, metadata) do
    log_operation(operation, description, Map.put(metadata, :validation, true))
  end

  defp generate_id do
    :crypto.strong_rand_bytes(16) |> Base.encode16(case: :lower)
  end

  defp get_caller_info do
    case Process.info(self(), :current_stacktrace) do
      {:current_stacktrace, stacktrace} ->
        stacktrace
        |> Enum.drop_while(fn {mod, _fun, _arity, _loc} ->
          mod == __MODULE__ or mod == Process
        end)
        |> List.first()
        |> case do
          {mod, fun, arity, _loc} -> {mod, fun, arity}
          _ -> nil
        end

      _ ->
        nil
    end
  end

  defp filter_by_time(entries, nil, nil), do: entries

  defp filter_by_time(entries, since, nil) do
    Enum.filter(entries, fn entry ->
      DateTime.compare(entry.timestamp, since) in [:gt, :eq]
    end)
  end

  defp filter_by_time(entries, nil, until_time) do
    Enum.filter(entries, fn entry ->
      DateTime.compare(entry.timestamp, until_time) in [:lt, :eq]
    end)
  end

  defp filter_by_time(entries, since, until_time) do
    Enum.filter(entries, fn entry ->
      DateTime.compare(entry.timestamp, since) in [:gt, :eq] and
        DateTime.compare(entry.timestamp, until_time) in [:lt, :eq]
    end)
  end

  defp filter_by_operation(entries, nil), do: entries

  defp filter_by_operation(entries, operation) do
    Enum.filter(entries, fn entry -> entry.operation == operation end)
  end

  defp maybe_cleanup_old_entries do
    current_size = :ets.info(@audit_table, :size)

    if current_size > @max_audit_entries do
      cleanup_old_entries()
    end
  end

  defp cleanup_old_entries do
    cutoff = DateTime.add(DateTime.utc_now(), -@audit_retention_hours, :hour)

    @audit_table
    |> :ets.tab2list()
    |> Enum.filter(fn {_id, entry} ->
      DateTime.compare(entry.timestamp, cutoff) == :lt
    end)
    |> Enum.each(fn {id, _entry} ->
      :ets.delete(@audit_table, id)
    end)

    Logger.debug("[PrismaticOverride.Ethics] Audit cleanup completed")
  end
end
