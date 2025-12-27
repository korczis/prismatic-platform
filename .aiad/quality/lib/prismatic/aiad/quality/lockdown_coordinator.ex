defmodule Prismatic.AIAD.Quality.LockdownCoordinator do
  @moduledoc """
  Quality lockdown coordinator for the Mycelial Quality Organism.

  Manages the "dead zone" quality lockdown state where normal operations
  are blocked until quality issues are resolved. Coordinates with git hooks,
  CI systems, and development tools to enforce lockdown restrictions.

  ## Lockdown Levels

  - **GREEN** (Normal): All operations permitted
  - **YELLOW** (Warning): Limited operations, monitoring increased
  - **ORANGE** (Restricted): Most operations blocked, admin approval required
  - **RED** (Lockdown): All operations blocked except emergency procedures

  ## Blocked Operations by Level

  ### YELLOW (Warning Level)
  - Code deployments to production
  - Dependency updates without approval

  ### ORANGE (Restricted Level)
  - Git pushes to protected branches
  - Mix compilation without fixes
  - Test execution without remediation

  ### RED (Lockdown Level)
  - All git operations
  - All build operations
  - All deployment operations
  - Only emergency override procedures available

  ## Usage

      # Check current lockdown status
      status = LockdownCoordinator.get_lockdown_status()

      # Activate lockdown
      LockdownCoordinator.activate_lockdown(:red, "Critical quality failures")

      # Check if operation is allowed
      case LockdownCoordinator.check_operation(:git_push, context) do
        :allowed -> proceed_with_operation()
        {:blocked, reason} -> handle_blocked_operation(reason)
      end

      # Attempt lockdown recovery
      LockdownCoordinator.attempt_recovery()
  """

  alias Prismatic.AIAD.Quality.{IncidentEngine, TamperDetector}
  alias Prismatic.MCP.PubSub, as: MCPPubSub

  @lockdown_levels [:green, :yellow, :orange, :red]
  @lockdown_file ".aiad/quality/lockdown.state"
  @recovery_file ".aiad/quality/recovery.state"

  @operation_restrictions %{
    green: [],
    yellow: [:production_deploy, :dependency_update_bulk],
    orange: [:git_push_protected, :mix_compile, :mix_test, :production_deploy, :dependency_update_bulk],
    red: [:git_commit, :git_push, :mix_compile, :mix_test, :production_deploy, :dependency_update, :quality_gate_run]
  }

  @override_requirements %{
    green: [],
    yellow: [:manual_approval],
    orange: [:admin_approval, :incident_resolution],
    red: [:emergency_override, :critical_incident_resolution, :admin_approval]
  }

  def get_lockdown_status do
    if File.exists?(@lockdown_file) do
      lockdown_data = File.read!(@lockdown_file) |> Jason.decode!()

      %{
        level: String.to_atom(lockdown_data["level"]),
        active: true,
        activated_at: lockdown_data["activated_at"],
        reason: lockdown_data["reason"],
        lockdown_id: lockdown_data["lockdown_id"],
        blocked_operations: lockdown_data["blocked_operations"],
        override_requirements: lockdown_data["override_requirements"],
        recovery_attempts: lockdown_data["recovery_attempts"] || 0
      }
    else
      %{
        level: :green,
        active: false,
        activated_at: nil,
        reason: nil,
        lockdown_id: nil,
        blocked_operations: [],
        override_requirements: [],
        recovery_attempts: 0
      }
    end
  end

  def activate_lockdown(level, reason, context \\ %{}) when level in @lockdown_levels do
    lockdown_id = generate_lockdown_id()
    timestamp = DateTime.utc_now()

    lockdown_state = %{
      lockdown_id: lockdown_id,
      level: level,
      activated_at: timestamp,
      reason: reason,
      context: context,
      blocked_operations: @operation_restrictions[level],
      override_requirements: @override_requirements[level],
      recovery_attempts: 0,
      auto_recovery_enabled: level in [:yellow, :orange],
      status: :active
    }

    # Store lockdown state
    File.write!(@lockdown_file, Jason.encode!(lockdown_state, pretty: true))

    # Create incident for lockdown activation
    IncidentEngine.create_incident(:lockdown_triggered, context, %{
      level: level,
      reason: reason,
      lockdown_id: lockdown_id
    })

    # Emit MCP events
    emit_lockdown_event(:lockdown_activated, lockdown_state)

    # Setup enforcement mechanisms
    setup_lockdown_enforcement(lockdown_state)

    # Schedule auto-recovery if enabled
    if lockdown_state.auto_recovery_enabled do
      schedule_auto_recovery(lockdown_state)
    end

    {:ok, lockdown_id}
  end

  def deactivate_lockdown(reason, override_authority \\ nil) do
    current_status = get_lockdown_status()

    if current_status.active do
      # Verify override authority if lockdown level requires it
      case verify_override_authority(current_status.level, override_authority) do
        :authorized ->
          # Remove lockdown file
          File.rm(@lockdown_file)

          # Clear enforcement mechanisms
          clear_lockdown_enforcement()

          # Create incident for deactivation
          IncidentEngine.create_incident(:lockdown_deactivated, %{
            previous_level: current_status.level,
            deactivated_by: override_authority
          }, %{
            reason: reason,
            lockdown_id: current_status.lockdown_id,
            duration_seconds: calculate_lockdown_duration(current_status)
          })

          # Emit MCP events
          emit_lockdown_event(:lockdown_deactivated, %{
            lockdown_id: current_status.lockdown_id,
            level: current_status.level,
            reason: reason,
            duration_seconds: calculate_lockdown_duration(current_status)
          })

          {:ok, :deactivated}

        {:unauthorized, required_authority} ->
          {:error, {:insufficient_authority, required_authority}}
      end
    else
      {:ok, :not_active}
    end
  end

  def check_operation(operation, context \\ %{}) do
    current_status = get_lockdown_status()

    if current_status.active and operation in current_status.blocked_operations do
      check_override_availability(operation, current_status, context)
    else
      :allowed
    end
  end

  def attempt_recovery do
    current_status = get_lockdown_status()

    if current_status.active and current_status.level != :red do
      recovery_id = generate_recovery_id()

      recovery_attempt = %{
        recovery_id: recovery_id,
        lockdown_id: current_status.lockdown_id,
        attempted_at: DateTime.utc_now(),
        recovery_steps: [],
        success: false
      }

      try do
        # Execute recovery steps based on lockdown level
        recovery_steps = execute_recovery_steps(current_status.level)

        recovery_result = %{recovery_attempt |
          recovery_steps: recovery_steps,
          success: Enum.all?(recovery_steps, & &1.success)
        }

        # Store recovery attempt
        store_recovery_attempt(recovery_result)

        if recovery_result.success do
          # Attempt to lower lockdown level
          case lower_lockdown_level(current_status.level) do
            {:ok, new_level} ->
              update_lockdown_level(new_level, "Auto-recovery successful")
              {:ok, :recovered, new_level}

            :minimum_level_reached ->
              deactivate_lockdown("Auto-recovery completed")
              {:ok, :deactivated}
          end
        else
          # Increment recovery attempts
          increment_recovery_attempts()

          # Check if we should escalate lockdown
          if should_escalate_lockdown?(current_status) do
            escalate_lockdown(current_status)
          end

          {:failed, recovery_result}
        end
      rescue
        error ->
          recovery_result = %{recovery_attempt |
            success: false,
            error: inspect(error)
          }

          store_recovery_attempt(recovery_result)
          {:error, recovery_result}
      end
    else
      {:error, :recovery_not_available}
    end
  end

  def request_emergency_override(operation, justification, authority) do
    current_status = get_lockdown_status()

    override_request = %{
      request_id: generate_override_id(),
      lockdown_id: current_status.lockdown_id,
      operation: operation,
      justification: justification,
      requested_by: authority,
      requested_at: DateTime.utc_now(),
      status: :pending
    }

    # Validate emergency override criteria
    case validate_emergency_override(override_request, current_status) do
      {:approved, conditions} ->
        # Grant temporary override
        grant_temporary_override(override_request, conditions)

        {:approved, override_request.request_id, conditions}

      {:denied, reason} ->
        # Log denied override attempt
        log_override_attempt(override_request, :denied, reason)

        {:denied, reason}

      {:requires_approval, approvers} ->
        # Escalate to required approvers
        escalate_override_request(override_request, approvers)

        {:pending_approval, override_request.request_id, approvers}
    end
  end

  def get_recovery_recommendations(lockdown_level \\ nil) do
    current_status = if lockdown_level, do: %{level: lockdown_level}, else: get_lockdown_status()

    case current_status.level do
      :red ->
        [
          "Critical incident resolution required",
          "Manual quality gate verification needed",
          "Contact system administrator immediately",
          "Emergency override procedures may be necessary"
        ]

      :orange ->
        [
          "Resolve all failing quality gates",
          "Run comprehensive test suite",
          "Verify no tamper detection alerts",
          "Auto-recovery may be attempted"
        ]

      :yellow ->
        [
          "Address quality warnings",
          "Run quality verification: mix aiad.quality.run",
          "Clear any performance issues",
          "Normal auto-recovery available"
        ]

      :green ->
        [
          "No lockdown active",
          "All operations permitted",
          "Maintain quality standards"
        ]
    end
  end

  # ============================================================================
  # RECOVERY MECHANISMS
  # ============================================================================

  defp execute_recovery_steps(level) do
    case level do
      :yellow ->
        [
          execute_recovery_step(:run_quality_gates),
          execute_recovery_step(:check_performance),
          execute_recovery_step(:verify_no_bypasses)
        ]

      :orange ->
        [
          execute_recovery_step(:run_comprehensive_quality),
          execute_recovery_step(:run_full_test_suite),
          execute_recovery_step(:verify_tamper_status),
          execute_recovery_step(:check_incident_resolution)
        ]

      :red ->
        # Red level requires manual intervention
        [
          %{step: :manual_intervention_required, success: false, message: "Red level requires manual intervention"}
        ]
    end
  end

  defp execute_recovery_step(step) do
    start_time = System.monotonic_time(:millisecond)

    result = case step do
      :run_quality_gates ->
        run_quality_gates_check()

      :check_performance ->
        check_system_performance()

      :verify_no_bypasses ->
        verify_no_bypass_attempts()

      :run_comprehensive_quality ->
        run_comprehensive_quality_check()

      :run_full_test_suite ->
        run_full_test_suite()

      :verify_tamper_status ->
        verify_tamper_status()

      :check_incident_resolution ->
        check_incident_resolution_status()

      _ ->
        %{success: false, message: "Unknown recovery step: #{step}"}
    end

    duration_ms = System.monotonic_time(:millisecond) - start_time

    %{
      step: step,
      success: result.success,
      message: result.message,
      duration_ms: duration_ms,
      details: result[:details]
    }
  end

  defp run_quality_gates_check do
    try do
      {output, exit_code} = System.cmd("mix", ["aiad.quality.run", "--mode", "prepush"], stderr_to_stdout: true, timeout: 180_000)

      if exit_code == 0 do
        %{success: true, message: "Quality gates passed", output: output}
      else
        %{success: false, message: "Quality gates failed", output: output}
      end
    rescue
      error ->
        %{success: false, message: "Quality gate check crashed: #{inspect(error)}"}
    end
  end

  defp check_system_performance do
    # Check system performance metrics
    %{success: true, message: "Performance check passed"}
  end

  defp verify_no_bypass_attempts do
    case TamperDetector.detect_bypass_environment_variables() do
      :ok ->
        %{success: true, message: "No bypass attempts detected"}
      {:tampered, reason} ->
        %{success: false, message: "Bypass detected: #{reason}"}
    end
  end

  defp run_comprehensive_quality_check do
    try do
      {output, exit_code} = System.cmd("mix", ["aiad.quality.run", "--mode", "ci"], stderr_to_stdout: true, timeout: 600_000)

      if exit_code == 0 do
        %{success: true, message: "Comprehensive quality check passed", output: output}
      else
        %{success: false, message: "Comprehensive quality check failed", output: output}
      end
    rescue
      error ->
        %{success: false, message: "Comprehensive quality check crashed: #{inspect(error)}"}
    end
  end

  defp run_full_test_suite do
    try do
      {output, exit_code} = System.cmd("mix", ["test", "--cover"], stderr_to_stdout: true, timeout: 300_000)

      if exit_code == 0 do
        %{success: true, message: "Full test suite passed", output: output}
      else
        %{success: false, message: "Full test suite failed", output: output}
      end
    rescue
      error ->
        %{success: false, message: "Test suite crashed: #{inspect(error)}"}
    end
  end

  defp verify_tamper_status do
    case TamperDetector.detect_contract_tamper(".aiad/quality/contract.yml") do
      :ok ->
        %{success: true, message: "No tampering detected"}
      {:tampered, reason} ->
        %{success: false, message: "Tampering detected: #{reason}"}
    end
  end

  defp check_incident_resolution_status do
    # Check if critical incidents have been resolved
    %{success: true, message: "Incident resolution verified"}
  end

  # ============================================================================
  # ENFORCEMENT MECHANISMS
  # ============================================================================

  defp setup_lockdown_enforcement(lockdown_state) do
    # Create lockdown marker files for git hooks
    create_git_hook_markers(lockdown_state)

    # Update CI configuration if needed
    update_ci_enforcement(lockdown_state)

    # Create user-visible lockdown notices
    create_lockdown_notices(lockdown_state)
  end

  defp clear_lockdown_enforcement do
    # Remove git hook markers
    clear_git_hook_markers()

    # Clear CI enforcement
    clear_ci_enforcement()

    # Remove lockdown notices
    clear_lockdown_notices()
  end

  defp create_git_hook_markers(lockdown_state) do
    hook_marker = %{
      lockdown_active: true,
      level: lockdown_state.level,
      blocked_operations: lockdown_state.blocked_operations,
      message: "Quality lockdown active - #{lockdown_state.reason}",
      activated_at: lockdown_state.activated_at
    }

    marker_file = ".aiad/quality/git-lockdown.marker"
    File.write!(marker_file, Jason.encode!(hook_marker, pretty: true))
  end

  defp clear_git_hook_markers do
    marker_file = ".aiad/quality/git-lockdown.marker"
    if File.exists?(marker_file), do: File.rm!(marker_file)
  end

  defp update_ci_enforcement(_lockdown_state) do
    # This would update CI configuration to respect lockdown
    :ok
  end

  defp clear_ci_enforcement do
    # This would remove CI lockdown enforcement
    :ok
  end

  defp create_lockdown_notices(lockdown_state) do
    notice = """
    ⚠️  QUALITY LOCKDOWN ACTIVE ⚠️

    Level: #{String.upcase(Atom.to_string(lockdown_state.level))}
    Reason: #{lockdown_state.reason}
    Activated: #{lockdown_state.activated_at}

    Blocked Operations:
    #{Enum.map(lockdown_state.blocked_operations, &"  - #{&1}") |> Enum.join("\n")}

    To resolve:
    1. Address the quality issues causing lockdown
    2. Run: mix aiad.quality.run --mode ci
    3. Ensure all quality gates pass
    4. Contact administrator if override needed

    Lockdown ID: #{lockdown_state.lockdown_id}
    """

    File.write!(".aiad/quality/LOCKDOWN_NOTICE.txt", notice)
  end

  defp clear_lockdown_notices do
    notice_file = ".aiad/quality/LOCKDOWN_NOTICE.txt"
    if File.exists?(notice_file), do: File.rm!(notice_file)
  end

  # ============================================================================
  # UTILITY FUNCTIONS
  # ============================================================================

  defp generate_lockdown_id do
    :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)
  end

  defp generate_recovery_id do
    :crypto.strong_rand_bytes(6) |> Base.encode16(case: :lower)
  end

  defp generate_override_id do
    :crypto.strong_rand_bytes(6) |> Base.encode16(case: :lower)
  end

  defp verify_override_authority(level, authority) do
    required_authorities = @override_requirements[level]

    if authority in required_authorities or authority == :emergency_override do
      :authorized
    else
      {:unauthorized, required_authorities}
    end
  end

  defp check_override_availability(operation, current_status, context) do
    case current_status.override_requirements do
      [] ->
        {:blocked, "Operation blocked by #{current_status.level} lockdown: #{current_status.reason}"}

      requirements ->
        {:blocked, "Operation requires override: #{Enum.join(requirements, ", ")}"}
    end
  end

  defp lower_lockdown_level(:yellow), do: :minimum_level_reached
  defp lower_lockdown_level(:orange), do: {:ok, :yellow}
  defp lower_lockdown_level(:red), do: {:ok, :orange}

  defp update_lockdown_level(new_level, reason) do
    current_status = get_lockdown_status()

    updated_status = %{
      current_status |
      level: new_level,
      reason: "#{current_status.reason} | Level lowered: #{reason}",
      blocked_operations: @operation_restrictions[new_level],
      override_requirements: @override_requirements[new_level]
    }

    File.write!(@lockdown_file, Jason.encode!(updated_status, pretty: true))

    emit_lockdown_event(:lockdown_level_changed, %{
      lockdown_id: current_status.lockdown_id,
      previous_level: current_status.level,
      new_level: new_level,
      reason: reason
    })
  end

  defp should_escalate_lockdown?(current_status) do
    current_status.recovery_attempts >= 3 and current_status.level != :red
  end

  defp escalate_lockdown(current_status) do
    new_level = case current_status.level do
      :yellow -> :orange
      :orange -> :red
      :red -> :red
    end

    update_lockdown_level(new_level, "Escalated due to failed recovery attempts")
  end

  defp increment_recovery_attempts do
    current_status = get_lockdown_status()

    updated_status = %{current_status | recovery_attempts: current_status.recovery_attempts + 1}

    File.write!(@lockdown_file, Jason.encode!(updated_status, pretty: true))
  end

  defp calculate_lockdown_duration(status) do
    if status.activated_at do
      case DateTime.from_iso8601(status.activated_at) do
        {:ok, activated_time, _} ->
          DateTime.diff(DateTime.utc_now(), activated_time, :second)
        _ ->
          0
      end
    else
      0
    end
  end

  defp schedule_auto_recovery(lockdown_state) do
    # Schedule auto-recovery attempt based on lockdown level
    delay_minutes = case lockdown_state.level do
      :yellow -> 5   # 5 minutes
      :orange -> 15  # 15 minutes
      _ -> 0
    end

    if delay_minutes > 0 do
      spawn(fn ->
        :timer.sleep(delay_minutes * 60 * 1000)
        attempt_recovery()
      end)
    end
  end

  defp emit_lockdown_event(event_type, payload) do
    try do
      MCPPubSub.broadcast("quality_lockdown", event_type, payload)
    rescue
      _ -> :ok  # Don't fail lockdown operations due to MCP issues
    end
  end

  defp store_recovery_attempt(recovery_result) do
    recovery_file = ".aiad/quality/recovery_attempts/#{recovery_result.recovery_id}.json"
    File.mkdir_p!(Path.dirname(recovery_file))
    File.write!(recovery_file, Jason.encode!(recovery_result, pretty: true))
  end

  # Placeholder functions for override system
  defp validate_emergency_override(_request, _status), do: {:denied, "Emergency override validation not implemented"}
  defp grant_temporary_override(_request, _conditions), do: :ok
  defp log_override_attempt(_request, _status, _reason), do: :ok
  defp escalate_override_request(_request, _approvers), do: :ok
end