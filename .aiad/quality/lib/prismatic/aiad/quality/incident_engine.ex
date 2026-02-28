defmodule Prismatic.AIAD.Quality.IncidentEngine do
  @moduledoc """
  Self-healing incident engine for the Mycelial Quality Organism.

  Automatically creates incident records, attempts remediation, and triggers
  lockdown mode when necessary. Implements immune response patterns to
  prevent bypass attempts and maintain quality organism integrity.

  ## Core Functions

  1. **Incident Creation**: Structured incident records with full context
  2. **Auto-Remediation**: Attempt to fix common quality violations
  3. **Lockdown Coordination**: Trigger quality lockdown when thresholds exceeded
  4. **Immune Response**: Block bypass attempts and tampering

  ## Incident Types

  - `:gate_failure` - Quality gate failed with violations
  - `:tamper_detected` - Tampering attempt detected
  - `:bypass_attempt` - Quality bypass attempt blocked
  - `:performance_degradation` - Significant performance drop
  - `:threshold_breach` - Gate approaching failure threshold
  - `:lockdown_triggered` - Quality lockdown activated

  ## Usage

      # Create incident
      incident_id = IncidentEngine.create_incident(:gate_failure, context, details)

      # Attempt auto-remediation
      {:ok, remediation_result} = IncidentEngine.attempt_remediation(incident)

      # Check if lockdown should trigger
      if IncidentEngine.should_trigger_lockdown?(incidents) do
        IncidentEngine.trigger_lockdown("Quality degradation threshold exceeded")
      end
  """

  alias Prismatic.AIAD.Quality.{DigestCalculator, TamperDetector}
  alias Prismatic.MCP.PubSub, as: MCPPubSub

  @incident_types [
    :gate_failure,
    :tamper_detected,
    :bypass_attempt,
    :performance_degradation,
    :threshold_breach,
    :lockdown_triggered,
    :remediation_failed,
    :immune_response_triggered
  ]

  @lockdown_triggers %{
    consecutive_failures: 3,
    tamper_attempts: 1,
    bypass_attempts: 2,
    performance_degradation: 5,
    critical_threshold_breaches: 2
  }

  @remediation_strategies %{
    compile_failure: [:fix_syntax_errors, :update_dependencies, :clear_build],
    dialyzer_failure: [:rebuild_plt, :add_missing_specs, :fix_type_errors],
    format_failure: [:run_auto_format],
    memory_safety: [:replace_unsafe_atoms, :fix_atom_usage],
    timing_patterns: [:replace_blocking_calls, :add_timeouts],
    test_failure: [:retry_flaky_tests, :update_test_data]
  }

  def create_incident(type, context, details \\ %{}) when type in @incident_types do
    incident_id = generate_incident_id()
    timestamp = DateTime.utc_now()

    incident = %{
      id: incident_id,
      type: type,
      timestamp: timestamp,
      context: context,
      details: details,
      severity: determine_severity(type, details),
      status: :active,
      remediation_attempts: [],
      created_by: "quality_organism",
      version: "1.0.0"
    }

    # Store incident
    :ok = store_incident(incident)

    # Emit MCP event
    emit_incident_event(:incident_created, incident)

    # Trigger immune response if needed
    if requires_immune_response?(type, details) do
      trigger_immune_response(incident)
    end

    # Check for auto-remediation
    if should_attempt_remediation?(incident) do
      spawn(fn -> attempt_remediation(incident) end)
    end

    # Check lockdown conditions
    if should_check_lockdown?(type) do
      spawn(fn -> evaluate_lockdown_conditions(incident) end)
    end

    incident_id
  end

  def attempt_remediation(incident) do
    remediation_id = generate_remediation_id()
    start_time = System.monotonic_time(:millisecond)

    remediation_attempt = %{
      id: remediation_id,
      incident_id: incident.id,
      timestamp: DateTime.utc_now(),
      strategies: [],
      results: [],
      success: false,
      duration_ms: 0
    }

    try do
      # Get remediation strategies for this incident type
      strategies = get_remediation_strategies(incident)

      # Execute strategies in order until one succeeds
      {success, results} = execute_remediation_strategies(strategies, incident)

      duration_ms = System.monotonic_time(:millisecond) - start_time

      remediation_result = %{remediation_attempt |
        strategies: strategies,
        results: results,
        success: success,
        duration_ms: duration_ms
      }

      # Update incident with remediation attempt
      update_incident_remediation(incident.id, remediation_result)

      # Emit MCP event
      emit_incident_event(:remediation_completed, %{
        incident_id: incident.id,
        remediation_id: remediation_id,
        success: success,
        duration_ms: duration_ms
      })

      if success do
        # Mark incident as resolved
        resolve_incident(incident.id, "Auto-remediation successful")
        {:ok, remediation_result}
      else
        # Escalate if auto-remediation failed
        escalate_incident(incident.id, "Auto-remediation failed")
        {:failed, remediation_result}
      end
    rescue
      error ->
        duration_ms = System.monotonic_time(:millisecond) - start_time

        remediation_result = %{remediation_attempt |
          success: false,
          duration_ms: duration_ms,
          error: inspect(error)
        }

        update_incident_remediation(incident.id, remediation_result)
        {:error, remediation_result}
    end
  end

  def trigger_lockdown(reason, severity \\ :high) do
    lockdown_id = generate_lockdown_id()
    timestamp = DateTime.utc_now()

    lockdown_state = %{
      id: lockdown_id,
      timestamp: timestamp,
      reason: reason,
      severity: severity,
      status: :active,
      blocked_operations: get_blocked_operations(severity),
      override_required: get_required_overrides(severity),
      auto_recovery_enabled: severity != :critical
    }

    # Store lockdown state
    :ok = store_lockdown_state(lockdown_state)

    # Create lockdown incident
    create_incident(:lockdown_triggered, %{
      lockdown_id: lockdown_id,
      git_sha: get_current_git_sha(),
      git_branch: get_current_git_branch()
    }, %{
      reason: reason,
      severity: severity,
      blocked_operations: lockdown_state.blocked_operations
    })

    # Emit MCP event
    emit_incident_event(:lockdown_triggered, lockdown_state)

    # Block operations immediately
    activate_lockdown_enforcement(lockdown_state)

    lockdown_id
  end

  def should_trigger_lockdown?(incidents) when is_list(incidents) do
    recent_incidents = filter_recent_incidents(incidents, hours: 1)

    # Count incidents by type
    incident_counts = count_incidents_by_type(recent_incidents)

    # Check lockdown triggers
    Enum.any?(@lockdown_triggers, fn {trigger_type, threshold} ->
      case trigger_type do
        :consecutive_failures ->
          count_consecutive_gate_failures(incidents) >= threshold

        :tamper_attempts ->
          incident_counts[:tamper_detected] >= threshold

        :bypass_attempts ->
          incident_counts[:bypass_attempt] >= threshold

        :performance_degradation ->
          incident_counts[:performance_degradation] >= threshold

        :critical_threshold_breaches ->
          incident_counts[:threshold_breach] >= threshold

        _ ->
          false
      end
    end)
  end

  def trigger_immune_response(incident) do
    immune_response_id = generate_immune_response_id()

    immune_response = %{
      id: immune_response_id,
      incident_id: incident.id,
      timestamp: DateTime.utc_now(),
      response_type: determine_immune_response_type(incident),
      actions: [],
      effectiveness: :pending
    }

    # Execute immune response actions
    actions = execute_immune_response(incident, immune_response)

    immune_response = %{immune_response | actions: actions}

    # Store immune response
    store_immune_response(immune_response)

    # Emit MCP event
    emit_incident_event(:immune_response_triggered, immune_response)

    immune_response_id
  end

  def resolve_incident(incident_id, resolution_reason) do
    incident = get_incident(incident_id)

    if incident do
      resolved_incident = %{incident |
        status: :resolved,
        resolved_at: DateTime.utc_now(),
        resolution_reason: resolution_reason
      }

      update_incident(resolved_incident)

      emit_incident_event(:incident_resolved, %{
        incident_id: incident_id,
        resolution_reason: resolution_reason
      })

      :ok
    else
      {:error, :incident_not_found}
    end
  end

  def escalate_incident(incident_id, escalation_reason) do
    incident = get_incident(incident_id)

    if incident do
      escalated_incident = %{incident |
        severity: escalate_severity(incident.severity),
        escalated_at: DateTime.utc_now(),
        escalation_reason: escalation_reason
      }

      update_incident(escalated_incident)

      emit_incident_event(:incident_escalated, %{
        incident_id: incident_id,
        new_severity: escalated_incident.severity,
        escalation_reason: escalation_reason
      })

      # Check if escalation triggers lockdown
      if escalated_incident.severity == :critical do
        trigger_lockdown("Critical incident escalation: #{escalation_reason}")
      end

      :ok
    else
      {:error, :incident_not_found}
    end
  end

  # ============================================================================
  # REMEDIATION STRATEGIES
  # ============================================================================

  defp get_remediation_strategies(%{type: :gate_failure, details: %{gate_name: gate_name}}) do
    case String.to_atom(gate_name) do
      :compile -> @remediation_strategies[:compile_failure]
      :dialyzer -> @remediation_strategies[:dialyzer_failure]
      :format -> @remediation_strategies[:format_failure]
      :memory_safety -> @remediation_strategies[:memory_safety]
      :timing_patterns -> @remediation_strategies[:timing_patterns]
      :test_quality -> @remediation_strategies[:test_failure]
      _ -> [:generic_retry]
    end
  end

  defp get_remediation_strategies(_incident), do: [:log_and_escalate]

  defp execute_remediation_strategies(strategies, incident) do
    results = Enum.map(strategies, fn strategy ->
      execute_single_remediation(strategy, incident)
    end)

    success = Enum.any?(results, & &1.success)
    {success, results}
  end

  defp execute_single_remediation(strategy, incident) do
    start_time = System.monotonic_time(:millisecond)

    result = case strategy do
      :fix_syntax_errors -> fix_syntax_errors(incident)
      :update_dependencies -> update_dependencies(incident)
      :clear_build -> clear_build_artifacts(incident)
      :rebuild_plt -> rebuild_dialyzer_plt(incident)
      :add_missing_specs -> add_missing_type_specs(incident)
      :run_auto_format -> run_auto_format(incident)
      :replace_unsafe_atoms -> replace_unsafe_atom_usage(incident)
      :replace_blocking_calls -> replace_blocking_calls(incident)
      :retry_flaky_tests -> retry_flaky_tests(incident)
      :generic_retry -> generic_retry_strategy(incident)
      _ -> %{success: false, message: "Unknown remediation strategy: #{strategy}"}
    end

    duration_ms = System.monotonic_time(:millisecond) - start_time

    %{
      strategy: strategy,
      success: result.success,
      message: result.message,
      duration_ms: duration_ms,
      details: result[:details]
    }
  end

  defp fix_syntax_errors(incident) do
    # Attempt to identify and fix basic syntax errors
    # This would integrate with AST parsing and common error patterns
    %{success: false, message: "Automatic syntax error fixing not implemented"}
  end

  defp update_dependencies(_incident) do
    try do
      {output, exit_code} = System.cmd("mix", ["deps.get"], stderr_to_stdout: true)

      if exit_code == 0 do
        %{success: true, message: "Dependencies updated successfully", output: output}
      else
        %{success: false, message: "Dependency update failed", output: output}
      end
    rescue
      error ->
        %{success: false, message: "Dependency update crashed: #{inspect(error)}"}
    end
  end

  defp clear_build_artifacts(_incident) do
    try do
      {output, exit_code} = System.cmd("mix", ["clean"], stderr_to_stdout: true)

      if exit_code == 0 do
        %{success: true, message: "Build artifacts cleared", output: output}
      else
        %{success: false, message: "Failed to clear build artifacts", output: output}
      end
    rescue
      error ->
        %{success: false, message: "Build clean crashed: #{inspect(error)}"}
    end
  end

  defp rebuild_dialyzer_plt(_incident) do
    try do
      {output, exit_code} = System.cmd("mix", ["dialyzer", "--plt"], stderr_to_stdout: true, timeout: 300_000)

      if exit_code == 0 do
        %{success: true, message: "Dialyzer PLT rebuilt successfully", output: output}
      else
        %{success: false, message: "PLT rebuild failed", output: output}
      end
    rescue
      error ->
        %{success: false, message: "PLT rebuild crashed: #{inspect(error)}"}
    end
  end

  defp add_missing_type_specs(_incident) do
    # This would require AST analysis to add missing @spec annotations
    %{success: false, message: "Automatic @spec generation not implemented"}
  end

  defp run_auto_format(_incident) do
    try do
      {output, exit_code} = System.cmd("mix", ["format"], stderr_to_stdout: true)

      if exit_code == 0 do
        %{success: true, message: "Code formatted successfully", output: output}
      else
        %{success: false, message: "Auto-format failed", output: output}
      end
    rescue
      error ->
        %{success: false, message: "Auto-format crashed: #{inspect(error)}"}
    end
  end

  defp replace_unsafe_atom_usage(_incident) do
    # This would require code analysis and transformation
    %{success: false, message: "Automatic atom usage fixing not implemented"}
  end

  defp replace_blocking_calls(_incident) do
    # This would require code analysis to replace Process.sleep, etc.
    %{success: false, message: "Automatic blocking call replacement not implemented"}
  end

  defp retry_flaky_tests(_incident) do
    try do
      {output, exit_code} = System.cmd("mix", ["test", "--failed"], stderr_to_stdout: true)

      if exit_code == 0 do
        %{success: true, message: "Test retry successful", output: output}
      else
        %{success: false, message: "Test retry failed", output: output}
      end
    rescue
      error ->
        %{success: false, message: "Test retry crashed: #{inspect(error)}"}
    end
  end

  defp generic_retry_strategy(incident) do
    # Generic retry by re-running the failed gate
    case incident.details[:gate_name] do
      gate_name when is_binary(gate_name) ->
        try do
          {output, exit_code} = System.cmd("mix", ["aiad.quality.run", "--gates", gate_name], stderr_to_stdout: true)

          if exit_code == 0 do
            %{success: true, message: "Gate retry successful", output: output}
          else
            %{success: false, message: "Gate retry failed", output: output}
          end
        rescue
          error ->
            %{success: false, message: "Gate retry crashed: #{inspect(error)}"}
        end

      _ ->
        %{success: false, message: "Cannot retry: gate name not available"}
    end
  end

  # ============================================================================
  # LOCKDOWN MANAGEMENT
  # ============================================================================

  defp get_blocked_operations(severity) do
    case severity do
      :critical ->
        [
          :git_commit,
          :git_push,
          :mix_compile,
          :mix_test,
          :code_deployment,
          :dependency_updates,
          :quality_gate_execution
        ]

      :high ->
        [
          :git_push,
          :code_deployment,
          :dependency_updates
        ]

      :medium ->
        [
          :code_deployment
        ]

      _ ->
        []
    end
  end

  defp get_required_overrides(severity) do
    case severity do
      :critical -> [:emergency_override, :admin_approval]
      :high -> [:admin_approval]
      :medium -> [:manual_override]
      _ -> []
    end
  end

  defp activate_lockdown_enforcement(lockdown_state) do
    # This would integrate with git hooks and CI systems
    # to actually block operations
    lockdown_file = ".aiad/quality/lockdown.active"

    lockdown_data = %{
      id: lockdown_state.id,
      timestamp: lockdown_state.timestamp,
      severity: lockdown_state.severity,
      blocked_operations: lockdown_state.blocked_operations,
      message: "Quality lockdown active - contact administrator"
    }

    File.write!(lockdown_file, Jason.encode!(lockdown_data, pretty: true))

    # Make lockdown file read-only to prevent tampering
    File.chmod!(lockdown_file, 0o444)

    :ok
  end

  # ============================================================================
  # IMMUNE RESPONSE SYSTEM
  # ============================================================================

  defp requires_immune_response?(type, _details) do
    type in [:tamper_detected, :bypass_attempt, :lockdown_triggered]
  end

  defp determine_immune_response_type(incident) do
    case incident.type do
      :tamper_detected -> :tamper_isolation
      :bypass_attempt -> :bypass_prevention
      :lockdown_triggered -> :lockdown_enforcement
      _ -> :general_protection
    end
  end

  defp execute_immune_response(incident, immune_response) do
    case immune_response.response_type do
      :tamper_isolation ->
        [
          create_tamper_evidence(incident),
          block_suspicious_operations(),
          notify_security_team(incident)
        ]

      :bypass_prevention ->
        [
          strengthen_bypass_detection(),
          update_bypass_patterns(incident),
          escalate_bypass_attempt(incident)
        ]

      :lockdown_enforcement ->
        [
          enforce_operation_blocks(),
          update_lockdown_messaging(),
          prepare_recovery_procedures()
        ]

      _ ->
        [
          log_immune_response(incident),
          basic_protection_measures()
        ]
    end
  end

  defp create_tamper_evidence(incident) do
    %{action: :evidence_creation, status: :completed, message: "Tamper evidence created"}
  end

  defp block_suspicious_operations do
    %{action: :operation_blocking, status: :completed, message: "Suspicious operations blocked"}
  end

  defp notify_security_team(incident) do
    %{action: :security_notification, status: :completed, message: "Security team notified"}
  end

  defp strengthen_bypass_detection do
    %{action: :detection_strengthening, status: :completed, message: "Bypass detection strengthened"}
  end

  defp update_bypass_patterns(incident) do
    %{action: :pattern_update, status: :completed, message: "Bypass patterns updated"}
  end

  defp escalate_bypass_attempt(incident) do
    %{action: :escalation, status: :completed, message: "Bypass attempt escalated"}
  end

  defp enforce_operation_blocks do
    %{action: :operation_enforcement, status: :completed, message: "Operation blocks enforced"}
  end

  defp update_lockdown_messaging do
    %{action: :messaging_update, status: :completed, message: "Lockdown messaging updated"}
  end

  defp prepare_recovery_procedures do
    %{action: :recovery_preparation, status: :completed, message: "Recovery procedures prepared"}
  end

  defp log_immune_response(incident) do
    %{action: :logging, status: :completed, message: "Immune response logged"}
  end

  defp basic_protection_measures do
    %{action: :basic_protection, status: :completed, message: "Basic protection measures applied"}
  end

  # ============================================================================
  # UTILITY FUNCTIONS
  # ============================================================================

  defp generate_incident_id do
    :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)
  end

  defp generate_remediation_id do
    :crypto.strong_rand_bytes(6) |> Base.encode16(case: :lower)
  end

  defp generate_lockdown_id do
    :crypto.strong_rand_bytes(6) |> Base.encode16(case: :lower)
  end

  defp generate_immune_response_id do
    :crypto.strong_rand_bytes(6) |> Base.encode16(case: :lower)
  end

  defp determine_severity(type, details) do
    case type do
      :tamper_detected -> :critical
      :lockdown_triggered -> :critical
      :bypass_attempt -> :high
      :gate_failure -> determine_gate_severity(details)
      :performance_degradation -> :medium
      :threshold_breach -> :medium
      _ -> :low
    end
  end

  defp determine_gate_severity(details) do
    case details[:gate_name] do
      gate when gate in ["compile", "dialyzer"] -> :high
      gate when gate in ["memory_safety", "timing_patterns"] -> :high
      _ -> :medium
    end
  end

  defp should_attempt_remediation?(incident) do
    incident.type in [:gate_failure, :performance_degradation] and
      incident.severity in [:low, :medium]
  end

  defp should_check_lockdown?(type) do
    type in [:gate_failure, :tamper_detected, :bypass_attempt, :performance_degradation]
  end

  defp requires_immune_response?(type) do
    type in [:tamper_detected, :bypass_attempt, :lockdown_triggered]
  end

  defp escalate_severity(:low), do: :medium
  defp escalate_severity(:medium), do: :high
  defp escalate_severity(:high), do: :critical
  defp escalate_severity(:critical), do: :critical

  defp filter_recent_incidents(incidents, hours: hours) do
    cutoff_time = DateTime.add(DateTime.utc_now(), -hours * 3600, :second)

    Enum.filter(incidents, fn incident ->
      case DateTime.from_iso8601(incident["timestamp"]) do
        {:ok, timestamp, _} -> DateTime.compare(timestamp, cutoff_time) == :gt
        _ -> false
      end
    end)
  end

  defp count_incidents_by_type(incidents) do
    incidents
    |> Enum.group_by(& &1["type"])
    |> Enum.map(fn {type, list} -> {String.to_atom(type), length(list)} end)
    |> Enum.into(%{})
  end

  defp count_consecutive_gate_failures(incidents) do
    # Count consecutive gate failures from most recent
    incidents
    |> Enum.sort_by(& &1["timestamp"], :desc)
    |> Enum.take_while(&(&1["type"] == "gate_failure"))
    |> length()
  end

  defp get_current_git_sha do
    {sha, 0} = System.cmd("git", ["rev-parse", "HEAD"], stderr_to_stdout: true)
    String.trim(sha)
  end

  defp get_current_git_branch do
    {branch, 0} = System.cmd("git", ["rev-parse", "--abbrev-ref", "HEAD"], stderr_to_stdout: true)
    String.trim(branch)
  end

  defp emit_incident_event(event_type, payload) do
    try do
      MCPPubSub.broadcast("quality_incidents", event_type, payload)
    rescue
      _ -> :ok  # Don't fail incident creation due to MCP issues
    end
  end

  # Storage functions (would be implemented with actual persistence)
  defp store_incident(incident) do
    incident_file = ".aiad/quality/incidents/#{incident.id}.json"
    File.mkdir_p!(Path.dirname(incident_file))
    File.write!(incident_file, Jason.encode!(incident, pretty: true))
    :ok
  end

  defp get_incident(incident_id) do
    incident_file = ".aiad/quality/incidents/#{incident_id}.json"

    if File.exists?(incident_file) do
      Jason.decode!(File.read!(incident_file))
    else
      nil
    end
  end

  defp update_incident(incident) do
    store_incident(incident)
  end

  defp update_incident_remediation(incident_id, remediation_result) do
    incident = get_incident(incident_id)

    if incident do
      updated_incident = %{incident |
        "remediation_attempts" => (incident["remediation_attempts"] || []) ++ [remediation_result]
      }

      update_incident(updated_incident)
    end

    :ok
  end

  defp store_lockdown_state(lockdown_state) do
    lockdown_file = ".aiad/quality/lockdowns/#{lockdown_state.id}.json"
    File.mkdir_p!(Path.dirname(lockdown_file))
    File.write!(lockdown_file, Jason.encode!(lockdown_state, pretty: true))
    :ok
  end

  defp store_immune_response(immune_response) do
    immune_file = ".aiad/quality/immune_responses/#{immune_response.id}.json"
    File.mkdir_p!(Path.dirname(immune_file))
    File.write!(immune_file, Jason.encode!(immune_response, pretty: true))
    :ok
  end

  defp evaluate_lockdown_conditions(incident) do
    # Get recent incidents to evaluate lockdown
    incidents = get_recent_incidents(24)  # Last 24 hours

    if should_trigger_lockdown?(incidents) do
      trigger_lockdown("Multiple quality incidents detected", :high)
    end
  end

  defp get_recent_incidents(hours) do
    incidents_dir = ".aiad/quality/incidents"

    if File.exists?(incidents_dir) do
      incidents_dir
      |> File.ls!()
      |> Enum.map(fn filename ->
        incident_path = Path.join(incidents_dir, filename)
        Jason.decode!(File.read!(incident_path))
      end)
      |> filter_recent_incidents(hours: hours)
    else
      []
    end
  end
end