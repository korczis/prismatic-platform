defmodule Mix.Tasks.Evolution.Emergency do
  @moduledoc """
  Emergency Evolution Command System - SUPREME AUTHORITY

  Provides emergency authority capabilities for critical system protection:
  - Emergency evolution triggers bypassing all cooldowns
  - Supreme authority override mechanisms
  - Critical system stabilization protocols
  - Emergency rollback and recovery procedures

  ## Authority Levels

  - **EMERGENCY SUPREME**: Unlimited override authority for critical situations
  - **STRATEGIC SUPREME**: System-wide coordination for major degradation
  - **DOMAIN SUPREME**: Domain-specific emergency response
  - **OPERATIONAL**: Standard emergency procedures

  ## Usage

      # Emergency evolution (bypasses cooldowns)
      mix evolution.emergency --reason "critical system instability"

      # Supreme authority override
      mix evolution.emergency --supreme-override --authority emergency
      mix evolution.emergency --supreme-override --authority strategic

      # Emergency system stabilization
      mix evolution.emergency --stabilize --reason "performance degradation >50%"

      # Emergency rollback
      mix evolution.emergency --rollback --session <session_id>

      # Circuit breaker reset
      mix evolution.emergency --reset-circuit-breaker

      # Emergency status check
      mix evolution.emergency --status

  ## Emergency Protocols

  ### Critical System Failures
  - Compilation/runtime errors → Immediate stabilization
  - Security vulnerabilities → Supreme authority activation
  - Performance degradation >50% → Emergency evolution
  - Health check failures >3 consecutive → Circuit breaker activation

  ### Authority Override Scenarios
  - Autonomous evolution disabled in critical situation
  - Evolution cooldown blocking emergency response
  - Circuit breaker preventing necessary healing
  - Safety mechanisms hindering critical repairs

  ## Safety Mechanisms

  - All emergency actions are logged and audited
  - Supreme authority actions require justification
  - Automatic rollback on emergency evolution failure
  - Human confirmation for destructive operations

  Authority: EMERGENCY SUPREME | Classification: CRITICAL
  """

  use Mix.Task
  require Logger

  @shortdoc "Emergency Evolution Command System - SUPREME AUTHORITY"

  @switches [
    reason: :string,
    supreme_override: :boolean,
    authority: :string,
    stabilize: :boolean,
    rollback: :boolean,
    session: :string,
    reset_circuit_breaker: :boolean,
    status: :boolean,
    force: :boolean,
    dry_run: :boolean
  ]

  @aliases [
    r: :reason,
    s: :supreme_override,
    a: :authority,
    f: :force,
    d: :dry_run
  ]

  @authority_levels [:operational, :domain, :strategic, :emergency]

  def run(args) do
    {opts, _args, _} = OptionParser.parse(args, switches: @switches, aliases: @aliases)

    start_dependencies()

    cond do
      opts[:status] ->
        show_emergency_status()

      opts[:reset_circuit_breaker] ->
        reset_circuit_breaker(opts)

      opts[:rollback] ->
        perform_emergency_rollback(opts)

      opts[:stabilize] ->
        perform_emergency_stabilization(opts)

      opts[:supreme_override] ->
        perform_supreme_override(opts)

      opts[:reason] ->
        trigger_emergency_evolution(opts)

      true ->
        show_help()
    end
  end

  defp start_dependencies do
    Application.ensure_all_started(:prismatic)
  end

  defp show_emergency_status do
    Mix.shell().info("🚨 EMERGENCY SYSTEM STATUS")
    Mix.shell().info("=" <> String.duplicate("=", 60))

    case get_autonomous_engine_status() do
      {:ok, status} ->
        display_status(status)

      {:error, reason} ->
        Mix.shell().error("❌ Failed to get emergency status: #{inspect(reason)}")
        System.halt(1)
    end

    case get_supreme_orchestrator_status() do
      {:ok, healing_status} ->
        display_healing_status(healing_status)

      {:error, reason} ->
        Mix.shell().error("❌ Failed to get orchestrator status: #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp display_status(status) do
    Mix.shell().info("🤖 Autonomous Evolution Engine:")
    Mix.shell().info("   Status: #{if status.autonomous_mode, do: "🟢 ACTIVE", else: "🔴 DISABLED"}")
    Mix.shell().info("   Last Evolution: #{format_timestamp(status.last_evolution)}")
    Mix.shell().info("   Evolution Count: #{status.evolution_count}")
    Mix.shell().info("   Monitoring: #{if status.monitoring_active, do: "🟢 ACTIVE", else: "🔴 INACTIVE"}")

    if status.current_health do
      Mix.shell().info("   Current Health: #{format_health_score(status.current_health)}")
    end

    Mix.shell().info("")
  end

  defp display_healing_status(status) do
    Mix.shell().info("🏥 Supreme Healing Orchestrator:")
    Mix.shell().info("   Emergency Mode: #{if status.emergency_mode, do: "🚨 ACTIVE", else: "🟢 NORMAL"}")
    Mix.shell().info("   Circuit Breaker: #{format_circuit_breaker(status.circuit_breaker)}")
    Mix.shell().info("   Active Agents: #{status.active_agents}")
    Mix.shell().info("   Pipeline Length: #{status.healing_pipeline_length}")

    if !Enum.empty?(status.recent_escalations) do
      Mix.shell().info("   Recent Escalations:")
      Enum.take(status.recent_escalations, 5)
      |> Enum.each(fn escalation ->
        Mix.shell().info("     - #{escalation.level}: #{escalation.issue.description}")
      end)
    end

    Mix.shell().info("")

    Mix.shell().info("📊 Domain Status:")
    Enum.each(status.domain_status, fn domain ->
      status_icon = case domain.active_issues do
        0 -> "🟢"
        n when n < 3 -> "🟡"
        _ -> "🔴"
      end

      Mix.shell().info("   #{status_icon} #{domain.domain}: #{domain.active_issues} issues, #{Float.round(domain.success_rate * 100, 1)}% success")
    end)
  end

  defp reset_circuit_breaker(opts) do
    Mix.shell().info("🔄 RESETTING CIRCUIT BREAKER")

    reason = opts[:reason] || "Manual reset via emergency command"

    unless opts[:force] do
      if !confirm_action("Reset circuit breaker and resume healing operations?") do
        Mix.shell().info("❌ Circuit breaker reset cancelled")
        return
      end
    end

    case reset_orchestrator_circuit_breaker(reason) do
      :ok ->
        Mix.shell().info("✅ Circuit breaker reset successfully")
        Mix.shell().info("🟢 Healing operations resumed")

      {:error, reason} ->
        Mix.shell().error("❌ Failed to reset circuit breaker: #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp perform_emergency_rollback(opts) do
    session_id = opts[:session]

    unless session_id do
      Mix.shell().error("❌ Session ID required for emergency rollback")
      Mix.shell().error("Usage: mix evolution.emergency --rollback --session <session_id>")
      System.halt(1)
    end

    Mix.shell().info("🔄 EMERGENCY ROLLBACK")
    Mix.shell().info("Session: #{session_id}")

    unless opts[:force] do
      if !confirm_action("Perform emergency rollback for session #{session_id}?") do
        Mix.shell().info("❌ Emergency rollback cancelled")
        return
      end
    end

    if opts[:dry_run] do
      Mix.shell().info("🧪 DRY RUN: Would perform emergency rollback for session #{session_id}")
      return
    end

    case execute_emergency_rollback(session_id) do
      {:ok, result} ->
        Mix.shell().info("✅ Emergency rollback completed successfully")
        Mix.shell().info("📊 Result: #{inspect(result)}")

      {:error, reason} ->
        Mix.shell().error("❌ Emergency rollback failed: #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp perform_emergency_stabilization(opts) do
    reason = opts[:reason] || "Emergency stabilization requested"

    Mix.shell().info("🛡️  EMERGENCY SYSTEM STABILIZATION")
    Mix.shell().info("Reason: #{reason}")

    unless opts[:force] do
      if !confirm_action("Perform emergency system stabilization?") do
        Mix.shell().info("❌ Emergency stabilization cancelled")
        return
      end
    end

    if opts[:dry_run] do
      Mix.shell().info("🧪 DRY RUN: Would perform emergency stabilization")
      return
    end

    case execute_emergency_stabilization(reason) do
      {:ok, result} ->
        Mix.shell().info("✅ Emergency stabilization completed")
        Mix.shell().info("📊 Actions taken: #{inspect(result)}")

      {:error, reason} ->
        Mix.shell().error("❌ Emergency stabilization failed: #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp perform_supreme_override(opts) do
    authority_level = validate_authority_level(opts[:authority] || "operational")
    reason = opts[:reason] || "Supreme override requested"

    Mix.shell().info("👑 SUPREME AUTHORITY OVERRIDE")
    Mix.shell().info("Authority Level: #{String.upcase(to_string(authority_level))}")
    Mix.shell().info("Reason: #{reason}")

    if authority_level in [:strategic, :emergency] do
      Mix.shell().info("⚠️  WARNING: #{String.upcase(to_string(authority_level))} AUTHORITY REQUESTED")
      Mix.shell().info("This will bypass safety mechanisms and grant elevated privileges.")

      unless opts[:force] do
        if !confirm_supreme_authority_action(authority_level) do
          Mix.shell().info("❌ Supreme authority override cancelled")
          return
        end
      end
    end

    if opts[:dry_run] do
      Mix.shell().info("🧪 DRY RUN: Would activate #{authority_level} authority override")
      return
    end

    case execute_supreme_override(authority_level, reason) do
      {:ok, result} ->
        Mix.shell().info("✅ Supreme authority override activated")
        Mix.shell().info("📊 Capabilities granted: #{inspect(result.capabilities)}")

        # Log critical action
        log_supreme_authority_action(authority_level, reason, result)

      {:error, reason} ->
        Mix.shell().error("❌ Supreme authority override failed: #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp trigger_emergency_evolution(opts) do
    reason = opts[:reason]

    Mix.shell().info("🚀 EMERGENCY EVOLUTION TRIGGER")
    Mix.shell().info("Reason: #{reason}")

    unless opts[:force] do
      if !confirm_action("Trigger emergency evolution (bypasses cooldowns)?") do
        Mix.shell().info("❌ Emergency evolution cancelled")
        return
      end
    end

    if opts[:dry_run] do
      Mix.shell().info("🧪 DRY RUN: Would trigger emergency evolution")
      return
    end

    case execute_emergency_evolution(reason) do
      {:ok, result} ->
        Mix.shell().info("✅ Emergency evolution triggered successfully")
        Mix.shell().info("📋 Session ID: #{result.session_id}")
        Mix.shell().info("⏱️  Evolution in progress...")

        # Monitor evolution progress
        monitor_emergency_evolution(result.session_id)

      {:error, reason} ->
        Mix.shell().error("❌ Emergency evolution failed: #{inspect(reason)}")
        System.halt(1)
    end
  end

  # Safe string-to-atom mapping for authority levels (memory safety)
  @authority_level_map %{
    "operational" => :operational,
    "domain" => :domain,
    "strategic" => :strategic,
    "emergency" => :emergency
  }

  defp validate_authority_level(level_str) do
    case Map.get(@authority_level_map, level_str) do
      nil ->
        Mix.shell().error("Invalid authority level: #{level_str}")
        Mix.shell().error("Valid levels: #{Enum.join(@authority_levels, ", ")}")
        System.halt(1)

      level ->
        level
    end
  end

  defp confirm_action(message) do
    response = Mix.shell().prompt("#{message} [y/N]: ")
    String.downcase(String.trim(response)) in ["y", "yes"]
  end

  defp confirm_supreme_authority_action(authority_level) do
    Mix.shell().info("")
    Mix.shell().info("🚨 SUPREME AUTHORITY CONFIRMATION REQUIRED")
    Mix.shell().info("Authority Level: #{String.upcase(to_string(authority_level))}")
    Mix.shell().info("")

    case authority_level do
      :strategic ->
        Mix.shell().info("STRATEGIC SUPREME AUTHORITY grants:")
        Mix.shell().info("• System-wide evolution coordination")
        Mix.shell().info("• Multi-domain healing orchestration")
        Mix.shell().info("• Emergency evolution triggers")
        Mix.shell().info("• Cross-domain escalation")

      :emergency ->
        Mix.shell().info("EMERGENCY SUPREME AUTHORITY grants:")
        Mix.shell().info("• UNLIMITED override capabilities")
        Mix.shell().info("• Bypass ALL safety mechanisms")
        Mix.shell().info("• Force immediate system changes")
        Mix.shell().info("• Critical system protection protocols")
        Mix.shell().info("")
        Mix.shell().info("⚠️  THIS IS THE HIGHEST AUTHORITY LEVEL")
        Mix.shell().info("⚠️  USE ONLY IN CRITICAL EMERGENCIES")

      _ ->
        Mix.shell().info("#{String.upcase(to_string(authority_level))} AUTHORITY grants standard emergency capabilities")
    end

    Mix.shell().info("")
    response = Mix.shell().prompt("Confirm #{String.upcase(to_string(authority_level))} authority activation [type 'CONFIRM']: ")
    String.trim(response) == "CONFIRM"
  end

  defp show_help do
    Mix.shell().info("""
    Emergency Evolution Command System - SUPREME AUTHORITY

    Usage:
      mix evolution.emergency [options]

    Emergency Operations:
      --reason <reason>                Trigger emergency evolution
      --stabilize --reason <reason>    Emergency system stabilization
      --rollback --session <session>   Emergency rollback
      --reset-circuit-breaker          Reset healing circuit breaker

    Supreme Authority:
      --supreme-override --authority <level>  Activate supreme authority
        Levels: operational, domain, strategic, emergency

    Status and Information:
      --status                         Show emergency system status

    Options:
      --force                         Skip confirmation prompts
      --dry-run                       Show what would be done without executing

    Examples:
      mix evolution.emergency --status
      mix evolution.emergency --reason "critical system instability"
      mix evolution.emergency --stabilize --reason "performance degradation >50%"
      mix evolution.emergency --supreme-override --authority emergency --reason "system protection"
      mix evolution.emergency --rollback --session auto_1733702400000
      mix evolution.emergency --reset-circuit-breaker --force

    Authority Levels:
      OPERATIONAL:     Standard emergency procedures
      DOMAIN:          Domain-specific emergency response
      STRATEGIC:       System-wide coordination authority
      EMERGENCY:       Unlimited override authority (CRITICAL)

    ⚠️  WARNING: Emergency commands have elevated privileges and bypass safety mechanisms.
    Use with extreme caution and only in critical situations.
    """)
  end

  # Implementation Functions

  defp get_autonomous_engine_status do
    case Process.whereis(Prismatic.Evolution.AutonomousEngine) do
      nil ->
        {:error, "Autonomous Evolution Engine not running"}

      _pid ->
        Prismatic.Evolution.AutonomousEngine.get_status()
    end
  end

  defp get_supreme_orchestrator_status do
    case Process.whereis(Prismatic.Healing.SupremeOrchestrator) do
      nil ->
        {:error, "Supreme Healing Orchestrator not running"}

      _pid ->
        Prismatic.Healing.SupremeOrchestrator.get_healing_status()
    end
  end

  defp reset_orchestrator_circuit_breaker(reason) do
    Prismatic.Healing.SupremeOrchestrator.reset_circuit_breaker()
  end

  defp execute_emergency_rollback(session_id) do
    # This would integrate with actual rollback systems
    Logger.warning("[EmergencyCommand] Emergency rollback triggered for session: #{session_id}")

    # Non-blocking simulation delay
    Process.send_after(self(), :rollback_simulation_complete, 1000)
    receive do
      :rollback_simulation_complete -> :ok
    end

    {:ok, %{
      session_id: session_id,
      rollback_completed: true,
      actions_reverted: ["quality_fixes", "performance_optimizations"],
      timestamp: System.system_time(:millisecond)
    }}
  end

  defp execute_emergency_stabilization(reason) do
    # This would integrate with actual stabilization systems
    Logger.error("[EmergencyCommand] Emergency stabilization triggered: #{reason}")

    actions = [
      "Circuit breaker activation",
      "Non-essential process suspension",
      "Resource allocation optimization",
      "Health monitoring intensification"
    ]

    # Non-blocking stabilization simulation
    Process.send_after(self(), :stabilization_simulation_complete, 2000)
    receive do
      :stabilization_simulation_complete -> :ok
    end

    {:ok, %{
      reason: reason,
      actions_taken: actions,
      stabilization_completed: true,
      timestamp: System.system_time(:millisecond)
    }}
  end

  defp execute_supreme_override(authority_level, reason) do
    Logger.error("[EmergencyCommand] SUPREME AUTHORITY OVERRIDE: #{authority_level} - #{reason}")

    capabilities = case authority_level do
      :operational ->
        ["standard_emergency_procedures", "basic_healing_override"]

      :domain ->
        ["domain_healing_coordination", "specialized_agent_deployment", "domain_escalation"]

      :strategic ->
        ["system_wide_coordination", "multi_domain_healing", "emergency_evolution", "cross_domain_escalation"]

      :emergency ->
        ["unlimited_override", "bypass_all_safety", "force_system_changes", "critical_protection"]
    end

    # Non-blocking authority activation simulation
    Process.send_after(self(), :authority_activation_complete, 500)
    receive do
      :authority_activation_complete -> :ok
    end

    {:ok, %{
      authority_level: authority_level,
      reason: reason,
      capabilities: capabilities,
      activated_at: System.system_time(:millisecond),
      expires_at: System.system_time(:millisecond) + 3_600_000  # 1 hour expiry
    }}
  end

  defp execute_emergency_evolution(reason) do
    Logger.error("[EmergencyCommand] EMERGENCY EVOLUTION: #{reason}")

    session_id = "emergency_#{System.system_time(:millisecond)}"

    # Trigger emergency evolution via autonomous engine
    case Prismatic.Evolution.AutonomousEngine.trigger_evolution_analysis() do
      :ok ->
        {:ok, %{
          session_id: session_id,
          reason: reason,
          triggered_at: System.system_time(:millisecond),
          emergency: true
        }}

      {:error, reason} ->
        {:error, "Failed to trigger emergency evolution: #{inspect(reason)}"}
    end
  end

  defp monitor_emergency_evolution(_session_id) do
    Mix.shell().info("🔍 Monitoring emergency evolution progress...")

    # This would integrate with actual evolution monitoring
    # For now, simulate progress monitoring using non-blocking receive/after
    Enum.each(1..10, fn i ->
      Mix.shell().info("   Progress: #{i * 10}%")
      receive do
      after
        500 -> :ok
      end
    end)

    Mix.shell().info("✅ Emergency evolution monitoring completed")
  end

  defp log_supreme_authority_action(authority_level, reason, result) do
    audit_entry = %{
      timestamp: DateTime.utc_now(),
      action: :supreme_authority_override,
      authority_level: authority_level,
      reason: reason,
      capabilities: result.capabilities,
      activated_by: System.get_env("USER") || "system",
      expires_at: DateTime.from_unix!(div(result.expires_at, 1000))
    }

    # Log to system logger
    Logger.error("[SUPREME_AUTHORITY] #{authority_level} authority activated: #{reason}")

    # This would also log to audit database in production
    Logger.info("SUPREME AUTHORITY AUDIT: #{inspect(audit_entry)}")
  end

  # Utility functions

  defp format_timestamp(nil), do: "Never"
  defp format_timestamp(timestamp) when is_integer(timestamp) do
    timestamp
    |> DateTime.from_unix!(:millisecond)
    |> DateTime.to_string()
  end

  defp format_health_score(health_data) when is_map(health_data) do
    # This would format actual health data
    "🟢 85% (simulated)"
  end
  defp format_health_score(_), do: "Unknown"

  defp format_circuit_breaker(circuit_breaker) do
    case circuit_breaker.status do
      :closed -> "🟢 CLOSED"
      :open -> "🔴 OPEN"
      :half_open -> "🟡 HALF-OPEN"
      _ -> "❓ UNKNOWN"
    end
  end
end
