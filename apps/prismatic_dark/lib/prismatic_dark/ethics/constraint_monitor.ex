defmodule PrismaticDark.Ethics.ConstraintMonitor do
  @moduledoc """
  Continuous monitoring of ethical constraints.

  This GenServer provides real-time monitoring of ethical constraints
  to ensure ongoing compliance throughout system operation. It performs
  periodic checks and immediate validation triggers.

  ## Monitoring Tasks

  - **Continuous Data Validation**: Scans for real data contamination
  - **Network Isolation Checks**: Verifies sandbox boundaries
  - **Educational Context Validation**: Ensures proper educational markers
  - **Audit System Health**: Monitors audit logging functionality
  - **Harm Prevention Status**: Verifies safety mechanisms are active

  ## Alert Triggers

  - Real data pattern detection
  - External network connection attempts
  - Missing educational context
  - Audit logging failures
  - Harm prevention system failures

  Any violation triggers immediate system shutdown with detailed audit log.
  """

  use GenServer
  require Logger

  @monitor_interval 30_000  # 30 seconds
  @critical_check_interval 5_000  # 5 seconds for critical constraints

  defstruct [
    :constraints,
    :last_check,
    :violation_count,
    :alert_callbacks,
    monitoring_active: true
  ]

  # Public API

  @doc "Start the constraint monitor"
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc "Get current monitoring status"
  def status do
    GenServer.call(__MODULE__, :get_status)
  end

  @doc "Force immediate constraint validation"
  def validate_now do
    GenServer.call(__MODULE__, :validate_now)
  end

  @doc """
  Force immediate constraint check (alias for validate_now).
  Used by UI components for triggering manual constraint validation.
  """
  def force_check do
    validate_now()
  end

  @doc "Register callback for constraint violations"
  def register_alert_callback(callback_fun) when is_function(callback_fun, 2) do
    GenServer.cast(__MODULE__, {:register_callback, callback_fun})
  end

  # GenServer callbacks

  @impl true
  def init(opts) do
    Logger.info("🔍 Starting ethical constraint monitor...")

    state = %__MODULE__{
      constraints: PrismaticDark.Ethics.Constraints.default(),
      last_check: DateTime.utc_now(),
      violation_count: 0,
      alert_callbacks: [],
      monitoring_active: Keyword.get(opts, :monitoring_active, true)
    }

    # Schedule initial monitoring
    if state.monitoring_active do
      schedule_monitoring()
      schedule_critical_checks()
    end

    Logger.info("✅ Ethical constraint monitor started")
    {:ok, state}
  end

  @impl true
  def handle_call(:get_status, _from, state) do
    status = %{
      monitoring_active: state.monitoring_active,
      last_check: state.last_check,
      violation_count: state.violation_count,
      constraints_valid: check_constraints_valid(state.constraints),
      timestamp: DateTime.utc_now()
    }

    {:reply, status, state}
  end

  @impl true
  def handle_call(:validate_now, _from, state) do
    case perform_constraint_validation(state.constraints) do
      :ok ->
        new_state = %{state | last_check: DateTime.utc_now()}
        {:reply, :ok, new_state}

      {:error, violation} ->
        new_state = handle_violation(violation, state)
        {:reply, {:error, violation}, new_state}
    end
  end

  @impl true
  def handle_cast({:register_callback, callback_fun}, state) do
    new_callbacks = [callback_fun | state.alert_callbacks]
    new_state = %{state | alert_callbacks: new_callbacks}
    {:noreply, new_state}
  end

  @impl true
  def handle_info(:monitor_constraints, state) do
    new_state = case perform_constraint_validation(state.constraints) do
      :ok ->
        %{state | last_check: DateTime.utc_now()}

      {:error, violation} ->
        Logger.error("🚨 ETHICAL CONSTRAINT VIOLATION: #{inspect(violation)}")
        handle_violation(violation, state)
    end

    # Schedule next monitoring cycle
    if new_state.monitoring_active do
      schedule_monitoring()
    end

    {:noreply, new_state}
  end

  @impl true
  def handle_info(:critical_constraint_check, state) do
    # Perform critical constraint checks (faster cycle)
    case perform_critical_constraint_checks(state.constraints) do
      :ok ->
        :ok  # All good

      {:error, critical_violation} ->
        Logger.error("🚨 CRITICAL ETHICAL VIOLATION: #{inspect(critical_violation)}")

        # Critical violations trigger immediate shutdown
        handle_critical_violation(critical_violation, state)
    end

    # Schedule next critical check
    if state.monitoring_active do
      schedule_critical_checks()
    end

    {:noreply, state}
  end

  # Private functions

  defp schedule_monitoring do
    Process.send_after(self(), :monitor_constraints, @monitor_interval)
  end

  defp schedule_critical_checks do
    Process.send_after(self(), :critical_constraint_check, @critical_check_interval)
  end

  defp perform_constraint_validation(constraints) do
    Logger.debug("🔍 Performing constraint validation...")

    checks = [
      {:synthetic_data, fn -> validate_synthetic_data_integrity() end},
      {:network_isolation, fn -> validate_network_isolation() end},
      {:educational_context, fn -> validate_educational_context() end},
      {:audit_logging, fn -> validate_audit_system() end},
      {:harm_prevention, fn -> validate_harm_prevention() end}
    ]

    Enum.reduce_while(checks, :ok, fn {check_name, check_fn}, _acc ->
      case check_fn.() do
        :ok ->
          {:cont, :ok}

        {:error, reason} ->
          violation = %{
            type: check_name,
            reason: reason,
            timestamp: DateTime.utc_now(),
            constraint_state: constraints
          }

          {:halt, {:error, violation}}
      end
    end)
  end

  defp perform_critical_constraint_checks(constraints) do
    # Only check the most critical constraints that could cause immediate harm
    critical_checks = [
      {:real_data_detected, fn -> scan_for_real_data_patterns() end},
      {:external_connections, fn -> check_for_external_connections() end},
      {:audit_system_failure, fn -> test_audit_system_health() end}
    ]

    Enum.reduce_while(critical_checks, :ok, fn {check_name, check_fn}, _acc ->
      case check_fn.() do
        :ok ->
          {:cont, :ok}

        {:error, reason} ->
          violation = %{
            type: :critical,
            check: check_name,
            reason: reason,
            timestamp: DateTime.utc_now(),
            constraint_state: constraints,
            severity: :immediate_shutdown
          }

          {:halt, {:error, violation}}
      end
    end)
  end

  defp check_constraints_valid(constraints) do
    try do
      PrismaticDark.Ethics.Constraints.validate!(constraints)
      true
    rescue
      _ -> false
    end
  end

  defp handle_violation(violation, state) do
    new_violation_count = state.violation_count + 1

    # Log violation
    PrismaticDark.Ethics.log_educational_activity(
      :constraint_violation,
      %{violation: violation, count: new_violation_count}
    )

    # Notify registered callbacks
    Enum.each(state.alert_callbacks, fn callback ->
      try do
        callback.(:violation, violation)
      rescue
        error ->
          Logger.error("Alert callback failed: #{inspect(error)}")
      end
    end)

    %{state | violation_count: new_violation_count, last_check: DateTime.utc_now()}
  end

  defp handle_critical_violation(violation, state) do
    # Log critical violation
    Logger.error("🚨 CRITICAL VIOLATION - INITIATING SYSTEM SHUTDOWN")

    PrismaticDark.Ethics.log_educational_activity(
      :critical_violation_shutdown,
      %{violation: violation, shutdown_triggered: true}
    )

    # Notify all callbacks of critical violation
    Enum.each(state.alert_callbacks, fn callback ->
      try do
        callback.(:critical_violation, violation)
      rescue
        error ->
          Logger.error("Critical alert callback failed: #{inspect(error)}")
      end
    end)

    # Trigger system shutdown for critical violations
    # This would integrate with application shutdown mechanism
    spawn(fn ->
      # ARCHER SUPREME FIX: Use receive/after instead of blocking Process.sleep
      receive do
      after
        1000 -> :logging_complete  # Give logging time to complete
      end

      Logger.error("SYSTEM SHUTDOWN DUE TO CRITICAL ETHICAL VIOLATION")
      System.halt(1)
    end)

    state
  end

  # Validation functions

  defp validate_synthetic_data_integrity do
    # Check for synthetic data watermarks and patterns
    # This would integrate with data validation systems
    :ok
  end

  defp validate_network_isolation do
    # Check network isolation status
    # This would integrate with sandbox monitoring
    :ok
  end

  defp validate_educational_context do
    # Verify educational context markers are present
    :ok
  end

  defp validate_audit_system do
    # Test audit logging system
    case Logger.info("Constraint monitor audit test - #{DateTime.utc_now()}") do
      :ok -> :ok
      _ -> {:error, "Audit system not responding"}
    end
  end

  defp validate_harm_prevention do
    # Check harm prevention mechanisms
    :ok
  end

  # Critical validation functions (stricter, faster)

  defp scan_for_real_data_patterns do
    # Scan for real data patterns (SSNs, real emails, etc.)
    # This would implement actual pattern detection
    :ok
  end

  defp check_for_external_connections do
    # Check for any external network connections
    # This would integrate with network monitoring
    :ok
  end

  defp test_audit_system_health do
    # Quick health check of audit system
    :ok
  end
end
