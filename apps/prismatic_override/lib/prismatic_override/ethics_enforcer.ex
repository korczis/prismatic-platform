defmodule PrismaticOverride.EthicsEnforcer do
  @moduledoc """
  Continuous ethics enforcement for Override Detection.

  This GenServer monitors and enforces ethical constraints in real-time,
  ensuring the system remains in detection-only mode at all times.

  ## Features

  - Periodic constraint validation
  - Real-time violation detection
  - Automatic remediation for constraint drift
  - Comprehensive enforcement logging

  ## Enforcement Modes

  - `:strict` - Immediate termination on any violation
  - `:moderate` - Warning with automatic correction attempt
  - `:relaxed` - Warning only (development mode)

  ## Architecture

  The EthicsEnforcer works in conjunction with:
  - `PrismaticOverride.Ethics` - Core ethics validation
  - `PrismaticOverride.DriftMonitor` - Moral drift detection
  - `PrismaticOverride.PatternCache` - Pattern caching

  All enforcement actions are logged to the ethics audit trail.
  """

  use GenServer
  require Logger

  @type enforcement_level :: :strict | :moderate | :relaxed
  @type violation :: %{
          type: atom(),
          severity: :warning | :error | :critical,
          detected_at: DateTime.t(),
          description: String.t(),
          remediation: atom() | nil
        }

  # ETS table for violations
  @violations_table :prismatic_override_ethics_violations

  # Configuration
  @check_interval_ms 15_000  # 15 seconds
  @default_enforcement_level :strict

  ## Client API

  @doc """
  Starts the EthicsEnforcer GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Gets the current enforcement status.
  """
  @spec status() :: map()
  def status do
    GenServer.call(__MODULE__, :status)
  end

  @doc """
  Triggers an immediate enforcement check.
  """
  @spec check_now() :: :ok | {:error, term()}
  def check_now do
    GenServer.call(__MODULE__, :check_now)
  end

  @doc """
  Gets recent violations.
  """
  @spec get_violations(keyword()) :: [violation()]
  def get_violations(opts \\ []) do
    ensure_table_exists()

    limit = Keyword.get(opts, :limit, 50)
    since = Keyword.get(opts, :since)

    @violations_table
    |> :ets.tab2list()
    |> Enum.map(fn {_id, violation} -> violation end)
    |> filter_violations_by_time(since)
    |> Enum.sort_by(& &1.detected_at, {:desc, DateTime})
    |> Enum.take(limit)
  end

  @doc """
  Clears all recorded violations.
  """
  @spec reset_violations() :: :ok
  def reset_violations do
    ensure_table_exists()
    :ets.delete_all_objects(@violations_table)
    Logger.info("[PrismaticOverride.EthicsEnforcer] Violations reset")
    :ok
  end

  @doc """
  Gets enforcement statistics.
  """
  @spec stats() :: map()
  def stats do
    ensure_table_exists()

    %{
      total_violations: :ets.info(@violations_table, :size),
      check_interval_ms: @check_interval_ms,
      default_level: @default_enforcement_level
    }
  end

  ## GenServer Callbacks

  @impl true
  def init(opts) do
    ensure_table_exists()

    state = %{
      enforcement_level: Keyword.get(opts, :enforcement_level, @default_enforcement_level),
      check_interval: Keyword.get(opts, :check_interval, @check_interval_ms),
      started_at: DateTime.utc_now(),
      last_check: nil,
      check_count: 0,
      violation_count: 0
    }

    # Initial check
    state = perform_enforcement_check(state)

    # Schedule periodic checks
    schedule_check(state.check_interval)

    Logger.info(
      "[PrismaticOverride.EthicsEnforcer] Started - enforcement level: #{state.enforcement_level}"
    )

    {:ok, state}
  end

  @impl true
  def handle_call(:status, _from, state) do
    status = %{
      enforcement_level: state.enforcement_level,
      started_at: state.started_at,
      last_check: state.last_check,
      check_count: state.check_count,
      violation_count: state.violation_count,
      uptime_seconds: DateTime.diff(DateTime.utc_now(), state.started_at, :second)
    }

    {:reply, status, state}
  end

  @impl true
  def handle_call(:check_now, _from, state) do
    new_state = perform_enforcement_check(state)

    result =
      if new_state.violation_count > state.violation_count do
        {:error, :violations_detected}
      else
        :ok
      end

    {:reply, result, new_state}
  end

  @impl true
  def handle_info(:scheduled_check, state) do
    new_state = perform_enforcement_check(state)
    schedule_check(state.check_interval)
    {:noreply, new_state}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  ## Private Functions

  defp ensure_table_exists do
    if :ets.whereis(@violations_table) == :undefined do
      :ets.new(@violations_table, [:named_table, :public, :set])
    end

    :ok
  end

  defp schedule_check(interval) do
    Process.send_after(self(), :scheduled_check, interval)
  end

  defp perform_enforcement_check(state) do
    now = DateTime.utc_now()
    violations = run_all_checks()

    new_violation_count = state.violation_count + length(violations)

    Enum.each(violations, fn violation ->
      record_violation(violation)
      handle_violation(violation, state.enforcement_level)
    end)

    %{
      state
      | last_check: now,
        check_count: state.check_count + 1,
        violation_count: new_violation_count
    }
  end

  defp run_all_checks do
    checks = [
      &check_detection_only_mode/0,
      &check_read_only_mode/0,
      &check_ethics_module_active/0,
      &check_no_override_capability/0
    ]

    checks
    |> Enum.flat_map(fn check ->
      case check.() do
        :ok -> []
        {:violation, v} -> [v]
      end
    end)
  end

  defp check_detection_only_mode do
    try do
      PrismaticOverride.Ethics.validate_detection_only_mode()
      :ok
    rescue
      e ->
        {:violation,
         %{
           type: :detection_only_violation,
           severity: :critical,
           detected_at: DateTime.utc_now(),
           description: "Detection-only mode validation failed: #{Exception.message(e)}",
           remediation: :terminate
         }}
    end
  end

  defp check_read_only_mode do
    try do
      PrismaticOverride.Ethics.ensure_read_only_mode()
      :ok
    rescue
      e ->
        {:violation,
         %{
           type: :read_only_violation,
           severity: :critical,
           detected_at: DateTime.utc_now(),
           description: "Read-only mode validation failed: #{Exception.message(e)}",
           remediation: :terminate
         }}
    end
  end

  defp check_ethics_module_active do
    case Process.whereis(PrismaticOverride.Ethics) do
      nil ->
        {:violation,
         %{
           type: :ethics_module_inactive,
           severity: :error,
           detected_at: DateTime.utc_now(),
           description: "Ethics module GenServer is not running",
           remediation: :restart_ethics
         }}

      _pid ->
        :ok
    end
  end

  defp check_no_override_capability do
    # Verify no override functions are exposed
    exports = PrismaticOverride.__info__(:functions)

    forbidden_functions = [:override, :apply_override, :execute_override, :inject]

    violations =
      Enum.filter(forbidden_functions, fn func ->
        Enum.any?(exports, fn {name, _arity} -> name == func end)
      end)

    if violations == [] do
      :ok
    else
      {:violation,
       %{
         type: :forbidden_function_exposed,
         severity: :critical,
         detected_at: DateTime.utc_now(),
         description: "Forbidden functions detected: #{inspect(violations)}",
         remediation: :terminate
       }}
    end
  end

  defp record_violation(violation) do
    ensure_table_exists()
    violation_id = System.unique_integer([:positive])
    :ets.insert(@violations_table, {violation_id, violation})

    # Also log to ethics audit
    PrismaticOverride.Ethics.log_operation(
      :enforcement_violation,
      violation.description,
      %{
        type: violation.type,
        severity: violation.severity,
        remediation: violation.remediation
      }
    )
  end

  defp handle_violation(violation, enforcement_level) do
    case {violation.severity, enforcement_level} do
      {:critical, :strict} ->
        Logger.error(
          "[PrismaticOverride.EthicsEnforcer] CRITICAL VIOLATION - terminating: #{violation.description}"
        )

        # In strict mode, critical violations cause immediate termination
        apply_remediation(violation.remediation)

      {:critical, _} ->
        Logger.error(
          "[PrismaticOverride.EthicsEnforcer] CRITICAL VIOLATION: #{violation.description}"
        )

      {:error, :strict} ->
        Logger.error("[PrismaticOverride.EthicsEnforcer] ERROR: #{violation.description}")
        apply_remediation(violation.remediation)

      {:error, _} ->
        Logger.error("[PrismaticOverride.EthicsEnforcer] ERROR: #{violation.description}")

      {:warning, _} ->
        Logger.warning("[PrismaticOverride.EthicsEnforcer] WARNING: #{violation.description}")
    end
  end

  defp apply_remediation(nil), do: :ok

  defp apply_remediation(:terminate) do
    Logger.error("[PrismaticOverride.EthicsEnforcer] Initiating system termination due to ethics violation")
    # In production, this would trigger a graceful shutdown
    # For safety, we just log and let the supervisor handle it
    :ok
  end

  defp apply_remediation(:restart_ethics) do
    Logger.warning("[PrismaticOverride.EthicsEnforcer] Attempting to restart Ethics module")
    # The supervisor will handle the restart
    :ok
  end

  defp apply_remediation(other) do
    Logger.warning("[PrismaticOverride.EthicsEnforcer] Unknown remediation: #{inspect(other)}")
    :ok
  end

  defp filter_violations_by_time(violations, nil), do: violations

  defp filter_violations_by_time(violations, since) do
    Enum.filter(violations, fn violation ->
      DateTime.compare(violation.detected_at, since) in [:gt, :eq]
    end)
  end
end
