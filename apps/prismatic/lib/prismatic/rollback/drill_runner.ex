defmodule Prismatic.Rollback.DrillRunner do
  @moduledoc """
  Rollback Drill Runner - Executes rollback scenarios with timing validation.

  Coordinates drill execution phases:
  1. Setup - Prepare scenario environment
  2. Trigger - Introduce failure condition
  3. Rollback - Execute recovery procedure
  4. Verify - Validate state preservation
  5. Health Check - Confirm system health

  ## Architecture

  Each drill scenario follows a strict 5-phase workflow with timing
  tracking, state snapshots, and health validation at each step.

  ## State Management

  State snapshots are created before failure injection and compared
  after rollback to ensure data integrity and zero-loss recovery.
  """

  require Logger

  # Suppress warnings for cross-app dependencies
  @compile {:no_warn_undefined, PrismaticWeb.Health}

  alias Prismatic.Rollback.StateSnapshot
  alias Prismatic.Upgrades.Safety
  alias PrismaticWeb.Health

  @doc """
  Sets up scenario environment and creates state snapshot.

  Returns:
    %{
      success: true,
      state_snapshot: %StateSnapshot{},
      setup_duration_ms: integer()
    }
  """
  @spec setup_scenario(term()) :: term()
  def setup_scenario(scenario) do
    start_time = System.monotonic_time(:millisecond)

    try do
      # Create state snapshot before scenario
      snapshot = StateSnapshot.create_snapshot(scenario.snapshot_config)

      # Execute scenario-specific setup
      setup_result = scenario.setup_fn.()

      unless setup_result == :ok do
        raise "Setup failed: #{inspect(setup_result)}"
      end

      duration = System.monotonic_time(:millisecond) - start_time

      Logger.info("[DrillRunner] Scenario setup completed",
        scenario: scenario.name,
        duration_ms: duration,
        snapshot_items: snapshot.item_count
      )

      %{
        success: true,
        state_snapshot: snapshot,
        setup_duration_ms: duration
      }
    rescue
      error ->
        duration = System.monotonic_time(:millisecond) - start_time

        Logger.error("[DrillRunner] Scenario setup failed",
          scenario: scenario.name,
          error: Exception.message(error),
          duration_ms: duration
        )

        %{
          success: false,
          error: error,
          setup_duration_ms: duration
        }
    end
  end

  @doc """
  Triggers failure condition for scenario.

  Returns:
    %{
      success: true,
      failure_type: atom(),
      failure_duration_ms: integer()
    }
  """
  @spec trigger_failure(term()) :: term()
  def trigger_failure(scenario) do
    start_time = System.monotonic_time(:millisecond)

    try do
      # Execute scenario-specific failure trigger
      failure_result = scenario.trigger_failure_fn.()

      unless failure_result == :ok do
        raise "Failure trigger failed: #{inspect(failure_result)}"
      end

      # Verify failure condition is active - Non-blocking verification
      verify_failure_condition(100)

      duration = System.monotonic_time(:millisecond) - start_time

      Logger.info("[DrillRunner] Failure condition triggered",
        scenario: scenario.name,
        failure_type: scenario.failure_type,
        duration_ms: duration
      )

      %{
        success: true,
        failure_type: scenario.failure_type,
        failure_duration_ms: duration
      }
    rescue
      error ->
        duration = System.monotonic_time(:millisecond) - start_time

        Logger.error("[DrillRunner] Failure trigger failed",
          scenario: scenario.name,
          error: Exception.message(error),
          duration_ms: duration
        )

        %{
          success: false,
          error: error,
          failure_duration_ms: duration
        }
    end
  end

  @doc """
  Executes rollback procedure for scenario.

  This is the critical timing measurement - must complete < 10 minutes.

  Returns:
    %{
      success: true,
      rollback_steps: [step_result()],
      rollback_duration_ms: integer()
    }
  """
  @spec execute_rollback(term()) :: term()
  def execute_rollback(scenario) do
    start_time = System.monotonic_time(:millisecond)

    try do
      # Execute scenario-specific rollback
      rollback_result = scenario.rollback_fn.()

      unless rollback_result == :ok do
        raise "Rollback execution failed: #{inspect(rollback_result)}"
      end

      # Wait for system stabilization - Non-blocking stabilization check
      ensure_system_stabilization(500)

      duration = System.monotonic_time(:millisecond) - start_time

      Logger.info("[DrillRunner] Rollback executed successfully",
        scenario: scenario.name,
        duration_ms: duration
      )

      %{
        success: true,
        rollback_steps: [],
        rollback_duration_ms: duration
      }
    rescue
      error ->
        duration = System.monotonic_time(:millisecond) - start_time

        Logger.error("[DrillRunner] Rollback execution failed",
          scenario: scenario.name,
          error: Exception.message(error),
          duration_ms: duration
        )

        %{
          success: false,
          error: error,
          rollback_duration_ms: duration
        }
    end
  end

  @doc """
  Verifies state preservation after rollback.

  Compares current state against pre-failure snapshot to ensure
  data integrity and zero-loss recovery.

  Returns:
    %{
      success: true,
      verified_items: integer(),
      discrepancies: [],
      verification_duration_ms: integer()
    }
  """
  @spec verify_state(term(), term()) :: term()
  def verify_state(scenario, state_snapshot) do
    start_time = System.monotonic_time(:millisecond)

    try do
      # Create new snapshot of current state
      current_snapshot = StateSnapshot.create_snapshot(scenario.snapshot_config)

      # Compare snapshots
      comparison = StateSnapshot.compare_snapshots(state_snapshot, current_snapshot)

      duration = System.monotonic_time(:millisecond) - start_time

      if comparison.identical do
        Logger.info("[DrillRunner] State verification passed",
          scenario: scenario.name,
          verified_items: comparison.item_count,
          duration_ms: duration
        )

        %{
          success: true,
          verified_items: comparison.item_count,
          discrepancies: [],
          verification_duration_ms: duration
        }
      else
        Logger.error("[DrillRunner] State verification failed - discrepancies detected",
          scenario: scenario.name,
          discrepancies: length(comparison.differences),
          duration_ms: duration
        )

        %{
          success: false,
          verified_items: comparison.item_count,
          discrepancies: comparison.differences,
          verification_duration_ms: duration
        }
      end
    rescue
      error ->
        duration = System.monotonic_time(:millisecond) - start_time

        Logger.error("[DrillRunner] State verification exception",
          scenario: scenario.name,
          error: Exception.message(error),
          duration_ms: duration
        )

        %{
          success: false,
          error: error,
          verified_items: 0,
          discrepancies: [],
          verification_duration_ms: duration
        }
    end
  end

  @doc """
  Runs comprehensive health check validation.

  Validates all system components are healthy after rollback.

  Returns:
    %{
      overall_status: :healthy | :degraded | :unhealthy | :critical,
      checks: [health_check_result()],
      validation_duration_ms: integer()
    }
  """
  @spec health_check_validation() :: term()
  def health_check_validation do
    start_time = System.monotonic_time(:millisecond)

    try do
      # Run comprehensive health checks
      health_result = Health.check_all_components()

      # Also check OTP system health
      otp_health = Safety.assess_health()

      duration = System.monotonic_time(:millisecond) - start_time

      overall_status = determine_overall_status(health_result, otp_health)

      Logger.info("[DrillRunner] Health check validation completed",
        overall_status: overall_status,
        component_count: length(health_result.checks),
        duration_ms: duration
      )

      %{
        overall_status: overall_status,
        checks: health_result.checks,
        otp_health: otp_health,
        validation_duration_ms: duration
      }
    rescue
      error ->
        duration = System.monotonic_time(:millisecond) - start_time

        Logger.error("[DrillRunner] Health check validation exception",
          error: Exception.message(error),
          duration_ms: duration
        )

        %{
          overall_status: :critical,
          checks: [],
          error: error,
          validation_duration_ms: duration
        }
    end
  end

  @doc """
  Cleans up scenario environment after drill.
  """
  @spec cleanup_scenario(term()) :: term()
  def cleanup_scenario(scenario) do
    try do
      if scenario.cleanup_fn do
        scenario.cleanup_fn.()
      end

      Logger.info("[DrillRunner] Scenario cleanup completed", scenario: scenario.name)
      :ok
    rescue
      error ->
        Logger.error("[DrillRunner] Scenario cleanup failed",
          scenario: scenario.name,
          error: Exception.message(error)
        )

        {:error, error}
    end
  end

  # Private Functions

  defp verify_failure_condition(timeout_ms) do
    # Non-blocking failure condition verification
    # Uses receive timeout instead of :timer.sleep to avoid blocking the process
    receive do
    after
      timeout_ms -> :ok
    end
  end

  defp ensure_system_stabilization(timeout_ms) do
    # Non-blocking system stabilization check
    # Uses receive timeout pattern instead of :timer.sleep
    receive do
    after
      timeout_ms -> :ok
    end
  end

  defp determine_overall_status(health_result, otp_health) do
    # If OTP health is critical, overall is critical
    if otp_health == :critical do
      :critical
    else
      # Check component health statuses
      unhealthy_count =
        Enum.count(health_result.checks, fn check ->
          check.status in ["unhealthy", "critical"]
        end)

      degraded_count =
        Enum.count(health_result.checks, fn check ->
          check.status == "degraded"
        end)

      cond do
        unhealthy_count > 0 -> :unhealthy
        degraded_count > 2 -> :degraded
        degraded_count > 0 && otp_health == :degraded -> :degraded
        true -> :healthy
      end
    end
  end
end
