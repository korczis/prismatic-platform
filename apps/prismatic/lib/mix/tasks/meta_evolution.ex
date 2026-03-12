defmodule Mix.Tasks.MetaEvolution do
  @moduledoc """
  Meta-Evolution Control - CLI interface for Generation 20 Meta-Evolution.

  This Mix task provides command-line interface for controlling the
  ARCHER SUPREME COSMIC CLEARANCE - GENERATION 20 META-EVOLUTION system.

  ## Commands

  ### Evolution Operations
  - `mix meta_evolution.analyze` - Analyze current platform state
  - `mix meta_evolution.evolve` - Trigger autonomous evolution
  - `mix meta_evolution.evolve --target quality` - Targeted evolution
  - `mix meta_evolution.status` - Get evolution status
  - `mix meta_evolution.emergency_stop` - Emergency stop all evolution

  ### Continuous Evolution
  - `mix meta_evolution.continuous --enable` - Enable continuous evolution
  - `mix meta_evolution.continuous --disable` - Disable continuous evolution

  ### Safety & Validation
  - `mix meta_evolution.validate --target performance` - Validate evolution
  - `mix meta_evolution.safety_status` - Get safety status
  - `mix meta_evolution.trinity_status` - Get Trinity Gate status

  ### Monitoring & Metrics
  - `mix meta_evolution.metrics` - Show evolution metrics
  - `mix meta_evolution.history` - Show evolution history
  - `mix meta_evolution.predictions` - Show quality predictions

  ## Examples

      # Analyze current platform state
      mix meta_evolution.analyze

      # Trigger autonomous evolution
      mix meta_evolution.evolve

      # Targeted quality improvement
      mix meta_evolution.evolve --target quality

      # Validate performance evolution
      mix meta_evolution.validate --target performance

      # Enable continuous evolution with 6-hour interval
      mix meta_evolution.continuous --enable --interval 21600

      # Get comprehensive status
      mix meta_evolution.status

      # Emergency stop
      mix meta_evolution.emergency_stop

  ## Authority & Safety

  This system operates with ARCHER SUPREME COSMIC CLEARANCE and
  implements comprehensive safety guarantees including:
  - Trinity Gate validation for all changes
  - Emergency stop capabilities
  - Automatic rollback on failures
  - Complete audit trail
  """

  use Mix.Task

  alias Prismatic.MetaEvolution.EvolutionEngine
  alias Prismatic.MetaEvolution.TrinityGateEvolution
  alias Prismatic.MetaEvolution.PredictiveQuality
  alias Prismatic.MetaEvolution.SafetyArchitecture

  @shortdoc "Control the Meta-Evolution system"

  @switches [
    target: :string,
    enable: :boolean,
    disable: :boolean,
    interval: :integer,
    force: :boolean,
    verbose: :boolean,
    json: :boolean
  ]

  @aliases [
    t: :target,
    e: :enable,
    d: :disable,
    i: :interval,
    f: :force,
    v: :verbose,
    j: :json
  ]

  def run(["analyze" | args]) do
    {opts, _args, _invalid} = OptionParser.parse(args, switches: @switches, aliases: @aliases)
    ensure_started()

    Mix.shell().info("🔍 ARCHER SUPREME - Analyzing Platform State...")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")

    case EvolutionEngine.analyze_platform() do
      {:ok, analysis} ->
        display_platform_analysis(analysis, opts)
        Mix.shell().info("\n✅ Platform analysis completed successfully")

      {:error, reason} ->
        Mix.shell().error("❌ Platform analysis failed: #{inspect(reason)}")
        System.halt(1)
    end
  end

  def run(["evolve" | args]) do
    {opts, _args, _invalid} = OptionParser.parse(args, switches: @switches, aliases: @aliases)
    ensure_started()

    target = opts[:target]

    if target do
      Mix.shell().info("🚀 ARCHER SUPREME - Targeted Evolution (#{target})...")
      trigger_targeted_evolution(target, opts)
    else
      Mix.shell().info("🚀 ARCHER SUPREME - Autonomous Evolution...")
      trigger_autonomous_evolution(opts)
    end
  end

  def run(["status" | args]) do
    {opts, _args, _invalid} = OptionParser.parse(args, switches: @switches, aliases: @aliases)
    ensure_started()

    Mix.shell().info("📊 ARCHER SUPREME - Meta-Evolution Status")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")

    display_evolution_status(opts)
  end

  def run(["emergency_stop" | _args]) do
    ensure_started()

    Mix.shell().info("🚨 ARCHER SUPREME - EMERGENCY STOP")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")

    if Mix.shell().yes?(
         "⚠️  Are you sure you want to trigger EMERGENCY STOP? This will halt ALL evolution activities."
       ) do
      :ok = EvolutionEngine.emergency_stop()
      Mix.shell().info("🛑 EMERGENCY STOP activated successfully")
    else
      Mix.shell().info("Emergency stop cancelled")
    end
  end

  def run(["continuous" | args]) do
    {opts, _args, _invalid} = OptionParser.parse(args, switches: @switches, aliases: @aliases)
    ensure_started()

    cond do
      opts[:enable] ->
        enable_continuous_evolution(opts)

      opts[:disable] ->
        disable_continuous_evolution(opts)

      true ->
        display_continuous_status()
    end
  end

  def run(["validate" | args]) do
    {opts, _args, _invalid} = OptionParser.parse(args, switches: @switches, aliases: @aliases)
    ensure_started()

    target = opts[:target] || "comprehensive"
    target_atom = safe_target_atom(target)

    Mix.shell().info("🔍 ARCHER SUPREME - Evolution Validation (#{target})...")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")

    case EvolutionEngine.validate_evolution(target_atom, []) do
      {:ok, validation} ->
        display_validation_results(validation, opts)
        Mix.shell().info("\n✅ Evolution validation completed")

      {:error, reason} ->
        Mix.shell().error("❌ Evolution validation failed: #{inspect(reason)}")
        System.halt(1)
    end
  end

  def run(["safety_status" | args]) do
    {opts, _args, _invalid} = OptionParser.parse(args, switches: @switches, aliases: @aliases)
    ensure_started()

    Mix.shell().info("🛡️  ARCHER SUPREME - Safety Status")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")

    safety_status = SafetyArchitecture.get_safety_status()
    display_safety_status(safety_status, opts)
  end

  def run(["trinity_status" | args]) do
    {opts, _args, _invalid} = OptionParser.parse(args, switches: @switches, aliases: @aliases)
    ensure_started()

    Mix.shell().info("🔺 ARCHER SUPREME - Trinity Gate Status")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")

    gate_status = TrinityGateEvolution.get_gate_status()
    display_trinity_status(gate_status, opts)
  end

  def run(["metrics" | args]) do
    {opts, _args, _invalid} = OptionParser.parse(args, switches: @switches, aliases: @aliases)
    ensure_started()

    Mix.shell().info("📈 ARCHER SUPREME - Evolution Metrics")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")

    metrics = EvolutionEngine.get_metrics()
    display_evolution_metrics(metrics, opts)
  end

  def run(["history" | args]) do
    {_opts, _args, _invalid} = OptionParser.parse(args, switches: @switches, aliases: @aliases)
    ensure_started()

    Mix.shell().info("📚 ARCHER SUPREME - Evolution History")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")

    # Get evolution history would be implemented
    Mix.shell().info("Evolution history display not yet implemented")
  end

  def run(["predictions" | args]) do
    {opts, _args, _invalid} = OptionParser.parse(args, switches: @switches, aliases: @aliases)
    ensure_started()

    Mix.shell().info("🔮 ARCHER SUPREME - Quality Predictions")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")

    system_status = PredictiveQuality.get_system_status()
    display_prediction_status(system_status, opts)
  end

  def run([]) do
    display_help()
  end

  def run([command | _]) do
    Mix.shell().error("Unknown command: #{command}")
    display_help()
    System.halt(1)
  end

  # === Private Functions - Core Operations ===

  defp trigger_autonomous_evolution(opts) do
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")

    unless opts[:force] do
      if not Mix.shell().yes?("⚠️  This will trigger autonomous platform evolution. Continue?") do
        Mix.shell().info("Evolution cancelled")
        :ok
      end
    end

    Mix.shell().info("🚀 Starting autonomous evolution...")

    case EvolutionEngine.evolve_autonomous(safety_level: :high) do
      {:ok, result} ->
        display_evolution_result(result, opts)
        Mix.shell().info("\n✅ Autonomous evolution completed successfully")

      {:error, :evolution_in_progress} ->
        Mix.shell().error("❌ Evolution already in progress")
        System.halt(1)

      {:error, reason} ->
        Mix.shell().error("❌ Autonomous evolution failed: #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp trigger_targeted_evolution(target, opts) do
    target_atom = safe_target_atom(target)

    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")

    unless opts[:force] do
      if not Mix.shell().yes?("⚠️  This will trigger targeted #{target} evolution. Continue?") do
        Mix.shell().info("Evolution cancelled")
        :ok
      end
    end

    Mix.shell().info("🎯 Starting targeted evolution for: #{target}")

    case EvolutionEngine.evolve_targeted(target_atom, safety_level: :high) do
      {:ok, result} ->
        display_evolution_result(result, opts)
        Mix.shell().info("\n✅ Targeted evolution completed successfully")

      {:error, :evolution_in_progress} ->
        Mix.shell().error("❌ Evolution already in progress")
        System.halt(1)

      {:error, reason} ->
        Mix.shell().error("❌ Targeted evolution failed: #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp enable_continuous_evolution(opts) do
    # 6 hours default
    interval = opts[:interval] || 21600

    Mix.shell().info("🔄 ARCHER SUPREME - Enable Continuous Evolution")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("Interval: #{interval} seconds (#{div(interval, 3600)} hours)")

    unless opts[:force] do
      if not Mix.shell().yes?("⚠️  This will enable continuous autonomous evolution. Continue?") do
        Mix.shell().info("Continuous evolution setup cancelled")
        :ok
      end
    end

    :ok = EvolutionEngine.enable_continuous_evolution(interval: interval * 1000)
    Mix.shell().info("✅ Continuous evolution enabled")
  end

  defp disable_continuous_evolution(opts) do
    Mix.shell().info("⏹️  ARCHER SUPREME - Disable Continuous Evolution")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")

    unless opts[:force] do
      if not Mix.shell().yes?("Disable continuous evolution?") do
        Mix.shell().info("Operation cancelled")
        :ok
      end
    end

    :ok = EvolutionEngine.disable_continuous_evolution()
    Mix.shell().info("✅ Continuous evolution disabled")
  end

  # === Private Functions - Display Functions ===

  defp display_platform_analysis(analysis, opts) do
    if opts[:json] do
      Mix.shell().info(Jason.encode!(analysis, pretty: true))
      :ok
    end

    Mix.shell().info("🔍 Platform Analysis Results:")
    Mix.shell().info("")

    # Current State
    Mix.shell().info("📊 Current State:")
    Mix.shell().info("  • Quality Score: #{format_score(analysis.current_quality)}")
    Mix.shell().info("  • Technical Debt: #{format_score(analysis.technical_debt_score)}")
    Mix.shell().info("  • Dependency Health: #{format_score(analysis.dependency_health)}")

    Mix.shell().info(
      "  • Architecture Integrity: #{format_score(analysis.architecture_integrity)}"
    )

    Mix.shell().info("  • Security Posture: #{format_score(analysis.security_posture)}")
    Mix.shell().info("  • Performance Baseline: #{format_score(analysis.performance_baseline)}")

    Mix.shell().info("")

    # Evolution Potential
    Mix.shell().info("🚀 Evolution Potential:")
    Mix.shell().info("  • Potential Score: #{format_score(analysis.evolution_potential)}")

    potential_level =
      cond do
        analysis.evolution_potential > 0.20 -> "🟢 HIGH"
        analysis.evolution_potential > 0.10 -> "🟡 MEDIUM"
        analysis.evolution_potential > 0.05 -> "🟠 LOW"
        true -> "🔴 MINIMAL"
      end

    Mix.shell().info("  • Potential Level: #{potential_level}")

    # Recommendations
    if length(analysis.recommendations) > 0 do
      Mix.shell().info("")
      Mix.shell().info("💡 Recommendations:")

      Enum.each(analysis.recommendations, fn rec ->
        Mix.shell().info("  • #{rec}")
      end)
    end

    # Risk Assessment
    if Map.has_key?(analysis, :risk_assessment) do
      Mix.shell().info("")
      Mix.shell().info("⚠️  Risk Assessment:")
      Mix.shell().info("  • Risk Level: #{analysis.risk_assessment.risk_level}")
    end
  end

  defp display_evolution_result(result, opts) do
    if opts[:json] do
      Mix.shell().info(Jason.encode!(result, pretty: true))
      :ok
    end

    Mix.shell().info("")
    Mix.shell().info("🎉 Evolution Results:")
    Mix.shell().info("")

    # Status
    status_indicator =
      case result.status do
        :completed -> "✅ COMPLETED"
        :partial -> "⚠️  PARTIAL"
        :failed -> "❌ FAILED"
        _ -> "🔄 #{String.upcase(to_string(result.status))}"
      end

    Mix.shell().info("📊 Status: #{status_indicator}")

    # Improvements
    Mix.shell().info("🔧 Improvements Applied: #{length(result.improvements)}")

    # Metrics
    Mix.shell().info("📈 Quality Delta: #{format_delta(result.quality_delta)}")
    Mix.shell().info("⚡ Performance Delta: #{format_delta(result.performance_delta)}")

    Mix.shell().info(
      "🧹 Technical Debt Reduction: #{format_delta(result.technical_debt_reduction)}"
    )

    # Safety
    Mix.shell().info("🛡️  Safety Score: #{format_score(result.safety_score)}")

    # Trinity Validation
    if Map.has_key?(result, :trinity_validation) do
      trinity_status =
        case result.trinity_validation.overall_status do
          :passed -> "✅ PASSED"
          :failed -> "❌ FAILED"
          :warning -> "⚠️  WARNING"
        end

      Mix.shell().info("🔺 Trinity Gate: #{trinity_status}")
    end

    # Duration
    duration_seconds = div(result.duration_ms, 1000)
    Mix.shell().info("⏱️  Duration: #{duration_seconds}s")
  end

  defp display_evolution_status(opts) do
    status = EvolutionEngine.get_evolution_status()

    if opts[:json] do
      Mix.shell().info(Jason.encode!(status, pretty: true))
      :ok
    end

    # Current Status
    status_indicator =
      case status.status do
        :idle -> "💤 IDLE"
        :analyzing -> "🔍 ANALYZING"
        :evolving -> "🚀 EVOLVING"
        :validating -> "🔍 VALIDATING"
        :completed -> "✅ COMPLETED"
        :emergency_stopped -> "🚨 EMERGENCY STOPPED"
        _ -> "❓ #{String.upcase(to_string(status.status))}"
      end

    Mix.shell().info("🏛️  Engine Status: #{status_indicator}")
    Mix.shell().info("🧬 Generation: #{status.generation}")

    Mix.shell().info(
      "🔄 Continuous Mode: #{if status.continuous_mode, do: "✅ ENABLED", else: "❌ DISABLED"}"
    )

    Mix.shell().info(
      "🚨 Emergency Stop: #{if status.emergency_stop_active, do: "🟡 ACTIVE", else: "✅ INACTIVE"}"
    )

    # Current Evolution
    if status.current_evolution do
      Mix.shell().info("")
      Mix.shell().info("🔄 Current Evolution:")
      Mix.shell().info("  • Type: #{status.current_evolution.type}")

      if Map.has_key?(status.current_evolution, :target) do
        Mix.shell().info("  • Target: #{status.current_evolution.target}")
      end

      Mix.shell().info("  • Started: #{format_timestamp(status.current_evolution.started_at)}")
    end

    # Last Analysis
    if status.last_analysis_timestamp do
      Mix.shell().info("")
      Mix.shell().info("🔍 Last Analysis: #{format_timestamp(status.last_analysis_timestamp)}")
    end

    # Uptime
    hours = div(status.uptime_seconds, 3600)
    minutes = div(rem(status.uptime_seconds, 3600), 60)
    Mix.shell().info("⏱️  Uptime: #{hours}h #{minutes}m")

    # Subsystems
    if Map.has_key?(status, :subsystem_status) do
      Mix.shell().info("")
      Mix.shell().info("🔧 Subsystem Status:")

      Enum.each(status.subsystem_status, fn {subsystem, status} ->
        status_icon =
          case status do
            :available -> "✅"
            :unavailable -> "❌"
            _ -> "❓"
          end

        Mix.shell().info("  • #{subsystem}: #{status_icon}")
      end)
    end
  end

  defp display_continuous_status do
    status = EvolutionEngine.get_evolution_status()

    Mix.shell().info("🔄 ARCHER SUPREME - Continuous Evolution Status")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")

    if status.continuous_mode do
      Mix.shell().info("Status: ✅ ENABLED")
    else
      Mix.shell().info("Status: ❌ DISABLED")
    end
  end

  defp display_validation_results(validation, opts) do
    if opts[:json] do
      Mix.shell().info(Jason.encode!(validation, pretty: true))
      :ok
    end

    Mix.shell().info("🔍 Validation Results:")
    Mix.shell().info("")

    # Overall Recommendation
    recommended_icon = if validation.recommended, do: "✅ RECOMMENDED", else: "❌ NOT RECOMMENDED"
    Mix.shell().info("📋 Overall: #{recommended_icon}")

    # Safety Validation
    if Map.has_key?(validation, :safety_validation) do
      safety = validation.safety_validation
      safety_icon = if safety.constraints_passed, do: "✅ PASSED", else: "❌ FAILED"
      Mix.shell().info("🛡️  Safety: #{safety_icon} (Score: #{format_score(safety.safety_score)})")
    end

    # Trinity Validation
    if Map.has_key?(validation, :trinity_validation) do
      trinity = validation.trinity_validation

      trinity_icon =
        case trinity.overall_status do
          :passed -> "✅ PASSED"
          :failed -> "❌ FAILED"
          :warning -> "⚠️  WARNING"
        end

      Mix.shell().info("🔺 Trinity Gate: #{trinity_icon}")
    end

    # Quality Prediction
    if Map.has_key?(validation, :quality_prediction) do
      quality = validation.quality_prediction
      Mix.shell().info("📈 Quality Prediction:")
      Mix.shell().info("  • Expected Improvement: #{format_delta(quality.expected_improvement)}")
      Mix.shell().info("  • Confidence: #{format_score(quality.confidence)}")
    end

    # Estimated Impact
    if Map.has_key?(validation, :estimated_impact) do
      impact = validation.estimated_impact

      impact_icon =
        case impact.overall do
          :positive -> "✅ POSITIVE"
          :negative -> "❌ NEGATIVE"
          :neutral -> "🟡 NEUTRAL"
          _ -> "❓ UNKNOWN"
        end

      Mix.shell().info("📊 Estimated Impact: #{impact_icon}")
    end
  end

  defp display_safety_status(safety_status, opts) do
    if opts[:json] do
      Mix.shell().info(Jason.encode!(safety_status, pretty: true))
      :ok
    end

    # Safety Level
    level_indicator =
      case safety_status.level do
        :safe -> "✅ SAFE"
        :warning -> "🟡 WARNING"
        :caution -> "🟠 CAUTION"
        :critical -> "🔴 CRITICAL"
        :emergency -> "🚨 EMERGENCY"
      end

    Mix.shell().info("🛡️  Safety Level: #{level_indicator}")

    # Containment
    Mix.shell().info("🏗️  Containment Level: #{safety_status.containment_level}/5")

    Mix.shell().info(
      "📦 Containment Active: #{if safety_status.containment_active, do: "✅ YES", else: "❌ NO"}"
    )

    # Monitoring
    Mix.shell().info(
      "👁️  Monitoring: #{if safety_status.monitoring_active, do: "✅ ACTIVE", else: "❌ INACTIVE"}"
    )

    Mix.shell().info(
      "🚨 Emergency Protocols: #{if safety_status.emergency_protocols_active, do: "🟡 ACTIVE", else: "✅ INACTIVE"}"
    )

    # Rollback
    Mix.shell().info(
      "↩️  Rollback Ready: #{if safety_status.rollback_ready, do: "✅ YES", else: "❌ NO"}"
    )

    # Violations
    if length(safety_status.violations) > 0 do
      Mix.shell().info("")
      Mix.shell().info("⚠️  Active Violations: #{length(safety_status.violations)}")

      Enum.take(safety_status.violations, 3)
      |> Enum.each(fn violation ->
        severity_icon =
          case violation.severity do
            :critical -> "🔴"
            :high -> "🟠"
            :medium -> "🟡"
            :low -> "🟢"
          end

        Mix.shell().info("  #{severity_icon} #{violation.description}")
      end)

      if length(safety_status.violations) > 3 do
        Mix.shell().info("  ... and #{length(safety_status.violations) - 3} more")
      end
    end

    # Metrics
    Mix.shell().info("")
    Mix.shell().info("📊 Safety Metrics:")
    Mix.shell().info("  • Checks Performed: #{safety_status.metrics.safety_checks_performed}")
    Mix.shell().info("  • Violations Detected: #{safety_status.metrics.violations_detected}")
    Mix.shell().info("  • Rollbacks Executed: #{safety_status.metrics.rollbacks_executed}")
    Mix.shell().info("  • Emergency Stops: #{safety_status.metrics.emergency_stops}")
  end

  defp display_trinity_status(gate_status, opts) do
    if opts[:json] do
      Mix.shell().info(Jason.encode!(gate_status, pretty: true))
      :ok
    end

    # Individual Gates
    gates = [:structural, :logical, :formal, :evolution]

    Mix.shell().info("🔺 Trinity Gate Status:")
    Mix.shell().info("")

    Enum.each(gates, fn gate ->
      if Map.has_key?(gate_status, gate) do
        status = gate_status[gate]

        status_icon =
          case status.status do
            :passed -> "✅"
            :failed -> "❌"
            :warning -> "⚠️"
            :not_tested -> "❓"
            _ -> "❓"
          end

        Mix.shell().info("#{status_icon} #{String.capitalize(to_string(gate))} Gate")

        if status.last_check do
          Mix.shell().info("    Last Check: #{format_timestamp(status.last_check)}")
        end
      end
    end)

    # Continuous Validation
    Mix.shell().info("")

    Mix.shell().info(
      "🔄 Continuous Validation: #{if gate_status.continuous_validation, do: "✅ ENABLED", else: "❌ DISABLED"}"
    )

    # Metrics
    if Map.has_key?(gate_status, :metrics) do
      metrics = gate_status.metrics
      Mix.shell().info("")
      Mix.shell().info("📊 Trinity Metrics:")
      Mix.shell().info("  • Total Validations: #{metrics.total_validations}")
      Mix.shell().info("  • Successful: #{metrics.successful_validations}")
      Mix.shell().info("  • Failed: #{metrics.failed_validations}")
      Mix.shell().info("  • Rollbacks Triggered: #{metrics.rollbacks_triggered}")
    end
  end

  defp display_evolution_metrics(metrics, opts) do
    if opts[:json] do
      Mix.shell().info(Jason.encode!(metrics, pretty: true))
      :ok
    end

    Mix.shell().info("📈 Evolution Performance:")
    Mix.shell().info("  • Total Evolutions: #{metrics.total_evolutions}")
    Mix.shell().info("  • Successful: #{metrics.successful_evolutions}")
    Mix.shell().info("  • Success Rate: #{format_percentage(metrics.success_rate)}")

    if metrics.total_evolutions > 0 do
      Mix.shell().info(
        "  • Avg Quality Improvement: #{format_delta(metrics.average_quality_improvement)}"
      )
    end

    Mix.shell().info("")
    Mix.shell().info("🚨 Safety Metrics:")
    Mix.shell().info("  • Emergency Stops: #{metrics.emergency_stops}")

    Mix.shell().info("")
    Mix.shell().info("📊 Cumulative Impact:")

    Mix.shell().info(
      "  • Total Quality Improvements: #{format_delta(metrics.quality_improvements_total)}"
    )

    Mix.shell().info(
      "  • Total Performance Improvements: #{format_delta(metrics.performance_improvements_total)}"
    )

    Mix.shell().info(
      "  • Technical Debt Reduced: #{format_delta(metrics.technical_debt_reduced)}"
    )

    # Uptime
    hours = div(metrics.uptime_seconds, 3600)
    days = div(hours, 24)
    remaining_hours = rem(hours, 24)
    Mix.shell().info("")
    Mix.shell().info("⏱️  System Uptime: #{days}d #{remaining_hours}h")
  end

  defp display_prediction_status(system_status, opts) do
    if opts[:json] do
      Mix.shell().info(Jason.encode!(system_status, pretty: true))
      :ok
    end

    Mix.shell().info("🔮 Prediction System:")

    Mix.shell().info(
      "  • Continuous Monitoring: #{if system_status.continuous_monitoring, do: "✅ ENABLED", else: "❌ DISABLED"}"
    )

    Mix.shell().info("  • Active Predictions: #{system_status.active_predictions}")
    Mix.shell().info("  • Alerts Count: #{system_status.alerts_count}")

    # Model Performance
    if Map.has_key?(system_status, :model_performance) and
         map_size(system_status.model_performance) > 0 do
      Mix.shell().info("")
      Mix.shell().info("🤖 Model Performance:")

      Enum.each(system_status.model_performance, fn {model, accuracy} ->
        Mix.shell().info("  • #{model}: #{format_percentage(accuracy)}")
      end)
    end

    # Metrics
    if Map.has_key?(system_status, :metrics) do
      metrics = system_status.metrics
      Mix.shell().info("")
      Mix.shell().info("📊 Prediction Metrics:")
      Mix.shell().info("  • Predictions Made: #{metrics.predictions_made}")
      Mix.shell().info("  • Models Trained: #{metrics.models_trained}")
      Mix.shell().info("  • Issues Prevented: #{metrics.proactive_issues_prevented}")
    end
  end

  defp display_help do
    Mix.shell().info("""
    🏛️  ARCHER SUPREME COSMIC CLEARANCE - Generation 20 Meta-Evolution

    USAGE:
        mix meta_evolution <command> [options]

    COMMANDS:
        analyze                     Analyze current platform state
        evolve                     Trigger autonomous evolution
        evolve --target <target>   Trigger targeted evolution
        status                     Show evolution status
        emergency_stop             Emergency stop all evolution
        continuous --enable        Enable continuous evolution
        continuous --disable       Disable continuous evolution
        validate --target <target> Validate evolution plan
        safety_status              Show safety status
        trinity_status             Show Trinity Gate status
        metrics                    Show evolution metrics
        history                    Show evolution history
        predictions                Show quality predictions

    TARGETS:
        quality                    Code quality improvements
        performance               Performance optimizations
        security                  Security enhancements
        architecture              Architecture improvements
        dependencies              Dependency updates
        comprehensive             Full-spectrum evolution

    OPTIONS:
        --target, -t              Evolution target
        --enable, -e              Enable operation
        --disable, -d             Disable operation
        --interval, -i            Time interval in seconds
        --force, -f               Force operation without confirmation
        --verbose, -v             Verbose output
        --json, -j                JSON output format

    EXAMPLES:
        mix meta_evolution.analyze
        mix meta_evolution.evolve --target quality
        mix meta_evolution.continuous --enable --interval 21600
        mix meta_evolution.validate --target performance
        mix meta_evolution.status

    SAFETY:
        All operations include Trinity Gate validation, safety monitoring,
        and automatic rollback capabilities. Emergency stop is available
        at any time.

    AUTHORITY:
        ARCHER SUPREME COSMIC CLEARANCE
        Generation 20 Meta-Evolution System
        NO MERCY, NO DOUBTS + NO WAY BACK Doctrine
    """)
  end

  # === Private Functions - Utilities ===

  # Safe target atom conversion with exhaustive whitelist to prevent atom table exhaustion
  @valid_targets ~w(quality performance security architecture dependencies comprehensive)
  defp safe_target_atom(target) when is_binary(target) do
    if target in @valid_targets do
      String.to_existing_atom(target)
    else
      Mix.shell().error(
        "Invalid target: #{target}. Valid targets: #{Enum.join(@valid_targets, ", ")}"
      )

      System.halt(1)
    end
  end

  defp ensure_started do
    Application.ensure_all_started(:prismatic)
  end

  defp format_score(score) when is_float(score) do
    percentage = Float.round(score * 100, 1)
    "#{percentage}%"
  end

  defp format_score(score) when is_integer(score) do
    "#{score}%"
  end

  defp format_score(_score), do: "N/A"

  defp format_delta(delta) when is_float(delta) do
    sign = if delta >= 0, do: "+", else: ""
    percentage = Float.round(delta * 100, 2)
    "#{sign}#{percentage}%"
  end

  defp format_delta(_delta), do: "N/A"

  defp format_percentage(percentage) when is_float(percentage) do
    "#{Float.round(percentage * 100, 1)}%"
  end

  defp format_percentage(_percentage), do: "N/A"

  defp format_timestamp(timestamp) do
    case timestamp do
      %DateTime{} ->
        Calendar.strftime(timestamp, "%Y-%m-%d %H:%M:%S UTC")

      _ ->
        "N/A"
    end
  end
end
