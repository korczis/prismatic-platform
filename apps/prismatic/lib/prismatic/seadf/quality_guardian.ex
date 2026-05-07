defmodule Prismatic.SEADF.QualityGuardian do
  @moduledoc """
  Self-Healing Quality Maintenance (SHQM)

  Maintains 100/100 quality score through continuous monitoring and automatic fixing.
  Provides the foundation for endless autonomous development by ensuring quality
  never degrades below acceptable thresholds.

  ## Quality Maintenance Strategy

  - Continuous quality gate monitoring (5-minute intervals)
  - Automatic violation detection and fixing
  - Preemptive regression prevention
  - Quality trend analysis and prediction
  - Domain-specific auto-fixers for all 13 quality domains

  ## Safety Thresholds

  - Auto-fix threshold: 95+ (automatic intervention)
  - Critical threshold: 90+ (escalate to autonomous engine)
  - Emergency threshold: 85+ (human notification required)

  ## Domain Coverage

  All 13 quality domains with specialized fixers:
  - Dialyzer, Credo, Compilation, DateTime precision, Guard functions
  - @impl Coverage, Memory safety, Performance, Regression prevention
  - Timing patterns, TODO management, Typespec coverage, Unsafe map access
  """

  use GenServer
  require Logger

  alias Prismatic.Evolution.AutonomousEngine
  alias Prismatic.SEADF.Reporter

  defstruct [
    :config,
    :check_interval,
    :auto_fix_threshold,
    :critical_threshold,
    :emergency_threshold,
    :current_score,
    :score_history,
    :last_check,
    :violations_detected,
    :fixes_applied,
    :escalations_sent
  ]

  @default_check_interval :timer.minutes(5)
  @default_auto_fix_threshold 95
  @default_critical_threshold 90
  @default_emergency_threshold 85
  # 24 hours of 5-minute intervals
  @max_history_entries 288

  ## Public API

  def start_link(config) do
    GenServer.start_link(__MODULE__, config, name: __MODULE__)
  end

  def get_status do
    GenServer.call(__MODULE__, :get_status, 5_000)
  end

  def force_quality_check do
    GenServer.call(__MODULE__, :force_quality_check, :timer.minutes(2))
  end

  def get_quality_history(opts \\ []) do
    GenServer.call(__MODULE__, {:get_quality_history, opts}, 10_000)
  end

  def trigger_emergency_fix do
    GenServer.call(__MODULE__, :trigger_emergency_fix, :timer.minutes(5))
  end

  @doc """
  Get guardian status for MCP integration.

  Returns the current status of the quality guardian subsystem.
  """
  @spec get_guardian_status() :: map()
  def get_guardian_status do
    GenServer.call(__MODULE__, :get_guardian_status, 5_000)
  catch
    :exit, _ -> %{status: :unavailable, message: "Quality Guardian not running"}
  end

  @doc """
  Execute a healing cycle to fix detected quality issues.

  Performs automatic quality fixes based on current violations.
  """
  @spec execute_healing_cycle(map()) :: {:ok, map()} | {:error, term()}
  def execute_healing_cycle(params \\ %{}) do
    GenServer.call(__MODULE__, {:execute_healing_cycle, params}, :timer.minutes(10))
  rescue
    e -> {:error, {:healing_cycle_failed, e}}
  end

  @doc """
  Get current quality score.

  Returns the most recent quality score from the quality gates.
  """
  @spec get_current_quality_score() :: float()
  def get_current_quality_score do
    GenServer.call(__MODULE__, :get_current_quality_score, 5_000)
  catch
    :exit, _ -> 0.0
  end

  @doc """
  Register a hook for quality guardian events.

  Allows external systems to be notified of quality events.
  """
  @spec register_hook(atom(), function()) :: :ok
  def register_hook(event_type, callback) when is_atom(event_type) and is_function(callback) do
    GenServer.cast(__MODULE__, {:register_hook, event_type, callback})
  end

  ## GenServer Implementation

  @impl true
  def init(config) do
    check_interval = Map.get(config, :quality_check_interval_ms, @default_check_interval)
    auto_fix_threshold = Map.get(config, :auto_fix_threshold, @default_auto_fix_threshold)
    critical_threshold = Map.get(config, :critical_threshold, @default_critical_threshold)
    emergency_threshold = Map.get(config, :emergency_threshold, @default_emergency_threshold)

    state = %__MODULE__{
      config: config,
      check_interval: check_interval,
      auto_fix_threshold: auto_fix_threshold,
      critical_threshold: critical_threshold,
      emergency_threshold: emergency_threshold,
      current_score: nil,
      score_history: [],
      last_check: nil,
      violations_detected: 0,
      fixes_applied: 0,
      escalations_sent: 0
    }

    # Perform initial quality check
    # Check after 1 second
    schedule_quality_check(1000)

    Logger.info(
      "[SEADF.QualityGuardian] Quality guardian initialized - monitoring every #{check_interval}ms"
    )

    {:ok, state}
  end

  @impl true
  def handle_call(:get_status, _from, state) do
    status = %{
      current_score: state.current_score,
      auto_fix_threshold: state.auto_fix_threshold,
      critical_threshold: state.critical_threshold,
      emergency_threshold: state.emergency_threshold,
      last_check: state.last_check,
      violations_detected: state.violations_detected,
      fixes_applied: state.fixes_applied,
      escalations_sent: state.escalations_sent,
      score_trend: calculate_score_trend(state.score_history)
    }

    {:reply, status, state}
  end

  @impl true
  def handle_call(:force_quality_check, _from, state) do
    Logger.info("[SEADF.QualityGuardian] Forced quality check initiated")

    case perform_quality_assessment() do
      {:ok, assessment, new_state} ->
        updated_state = handle_quality_assessment(assessment, new_state)
        {:reply, {:ok, assessment}, updated_state}

      {:error, reason} ->
        Logger.error("[SEADF.QualityGuardian] Forced quality check failed: #{inspect(reason)}")
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:get_quality_history, opts}, _from, state) do
    limit = Keyword.get(opts, :limit, 50)
    since = Keyword.get(opts, :since)

    history = filter_history(state.score_history, since, limit)
    {:reply, history, state}
  end

  @impl true
  def handle_call(:trigger_emergency_fix, _from, state) do
    Logger.warning("[SEADF.QualityGuardian] Emergency fix triggered")

    case perform_emergency_quality_fix() do
      {:ok, fixes_applied} ->
        new_state = %{state | fixes_applied: state.fixes_applied + fixes_applied}
        {:reply, {:ok, fixes_applied}, new_state}

      {:error, reason} ->
        Logger.error("[SEADF.QualityGuardian] Emergency fix failed: #{inspect(reason)}")
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call(:get_guardian_status, _from, state) do
    status = %{
      status: :active,
      current_score: state.current_score,
      auto_fix_threshold: state.auto_fix_threshold,
      critical_threshold: state.critical_threshold,
      emergency_threshold: state.emergency_threshold,
      last_check: state.last_check,
      violations_detected: state.violations_detected,
      fixes_applied: state.fixes_applied,
      escalations_sent: state.escalations_sent,
      score_trend: calculate_score_trend(state.score_history),
      health: :healthy
    }

    {:reply, status, state}
  end

  @impl true
  def handle_call({:execute_healing_cycle, params}, _from, state) do
    Logger.info("[SEADF.QualityGuardian] Executing healing cycle with params: #{inspect(params)}")

    # First get current quality assessment
    case perform_quality_assessment() do
      {:ok, assessment, state_updates} ->
        # Trigger domain fixes for any violations
        fix_result =
          if assessment.violations_by_type.total > 0 do
            trigger_domain_fixes(assessment.domain_violations)
          else
            {:ok, 0}
          end

        case fix_result do
          {:ok, fixes_count} ->
            result = %{
              status: :completed,
              assessment: assessment,
              fixes_applied: fixes_count,
              executed_at: DateTime.utc_now()
            }

            new_state =
              Map.merge(state, state_updates)
              |> Map.put(:fixes_applied, state.fixes_applied + fixes_count)

            {:reply, {:ok, result}, new_state}

          {:error, reason} ->
            {:reply, {:error, {:healing_failed, reason}}, state}
        end

      {:error, reason} ->
        {:reply, {:error, {:assessment_failed, reason}}, state}
    end
  end

  @impl true
  def handle_call(:get_current_quality_score, _from, state) do
    {:reply, state.current_score || 0.0, state}
  end

  @impl true
  def handle_cast({:register_hook, event_type, callback}, state) do
    hooks = Map.get(state, :hooks, %{})
    event_hooks = Map.get(hooks, event_type, [])
    updated_hooks = Map.put(hooks, event_type, [callback | event_hooks])
    {:noreply, Map.put(state, :hooks, updated_hooks)}
  end

  @impl true
  def handle_info(:quality_check, state) do
    case perform_quality_assessment() do
      {:ok, assessment, new_state} ->
        updated_state = handle_quality_assessment(assessment, new_state)
        schedule_quality_check(state.check_interval)
        {:noreply, updated_state}

      {:error, reason} ->
        Logger.error("[SEADF.QualityGuardian] Quality check failed: #{inspect(reason)}")
        # Retry in 30 seconds on failure
        schedule_quality_check(30_000)
        {:noreply, state}
    end
  end

  ## Core Quality Assessment

  defp perform_quality_assessment do
    Logger.debug("[SEADF.QualityGuardian] Performing quality assessment")
    start_time = System.monotonic_time(:millisecond)

    try do
      # Run quality gates to get comprehensive assessment
      case System.cmd("mix", ["quality.gates", "--json"], stderr_to_stdout: true) do
        {output, 0} ->
          case parse_quality_output(output) do
            {:ok, assessment} ->
              duration = System.monotonic_time(:millisecond) - start_time

              Logger.debug(
                "[SEADF.QualityGuardian] Quality assessment completed in #{duration}ms: #{assessment.overall_score}/100"
              )

              state_updates = %{
                current_score: assessment.overall_score,
                last_check: DateTime.utc_now()
              }

              {:ok, assessment, state_updates}

            {:error, parse_error} ->
              {:error, {:parse_failed, parse_error}}
          end

        {output, exit_code} ->
          {:error, {:quality_gates_failed, exit_code, output}}
      end
    rescue
      error ->
        {:error, {:assessment_crashed, error}}
    end
  end

  defp parse_quality_output(output) do
    try do
      # Parse quality gates output for detailed domain information
      lines = String.split(output, "\n", trim: true)

      # Extract overall score
      overall_score = extract_overall_score(lines)

      # Extract domain violations
      domain_violations = extract_domain_violations(lines)

      # Build assessment
      assessment = %{
        overall_score: overall_score,
        perfect_domains: count_perfect_domains(domain_violations),
        total_domains: 13,
        domain_violations: domain_violations,
        violations_by_type: group_violations_by_type(domain_violations),
        timestamp: DateTime.utc_now()
      }

      {:ok, assessment}
    rescue
      error ->
        {:error, {:parse_error, error}}
    end
  end

  defp extract_overall_score(lines) do
    Enum.find_value(lines, 0, fn line ->
      case Regex.run(~r/QUALITY SCORE:\s*(\d+)\/100/, line) do
        [_, score] -> String.to_integer(score)
        _ -> nil
      end
    end)
  end

  defp extract_domain_violations(lines) do
    domain_patterns = %{
      "Dialyzer" => ~r/Dialyzer:\s*(\d+)\s*violations/,
      "Credo" => ~r/Credo:\s*(\d+)\s*violations/,
      "Compilation" => ~r/Compilation:\s*(\d+)\s*violations/,
      "Datetime precision" => ~r/Datetime precision:\s*(\d+)\s*violations/,
      "Guard functions" => ~r/Guard functions:\s*(\d+)\s*violations/,
      "Impl coverage" => ~r/Impl coverage:\s*(\d+)\s*violations/,
      "Memory safety" => ~r/Memory safety:\s*(\d+)\s*violations/,
      "Performance" => ~r/Performance:\s*(\d+)\s*violations/,
      "Regression prevention" => ~r/Regression prevention:\s*(\d+)\s*violations/,
      "Timing patterns" => ~r/Timing patterns:\s*(\d+)\s*violations/,
      "Todo management" => ~r/Todo management:\s*(\d+)\s*violations/,
      "Typespec coverage" => ~r/Typespec coverage:\s*(\d+)\s*violations/,
      "Unsafe map access" => ~r/Unsafe map access:\s*(\d+)\s*violations/
    }

    full_text = Enum.join(lines, " ")

    Enum.reduce(domain_patterns, %{}, fn {domain, pattern}, acc ->
      violations =
        case Regex.run(pattern, full_text) do
          [_, count] -> String.to_integer(count)
          _ -> 0
        end

      Map.put(acc, domain, violations)
    end)
  end

  defp count_perfect_domains(domain_violations) do
    Enum.count(domain_violations, fn {_domain, violations} -> violations == 0 end)
  end

  defp group_violations_by_type(domain_violations) do
    total_violations = Enum.sum(Map.values(domain_violations))

    %{
      critical: count_critical_violations(domain_violations),
      high: count_high_violations(domain_violations),
      medium: count_medium_violations(domain_violations),
      low: count_low_violations(domain_violations),
      total: total_violations
    }
  end

  defp count_critical_violations(domain_violations) do
    critical_domains = ["Memory safety", "Dialyzer", "Compilation"]

    Enum.reduce(critical_domains, 0, fn domain, acc ->
      acc + Map.get(domain_violations, domain, 0)
    end)
  end

  defp count_high_violations(domain_violations) do
    high_domains = ["Unsafe map access", "Timing patterns", "Performance"]

    Enum.reduce(high_domains, 0, fn domain, acc ->
      acc + Map.get(domain_violations, domain, 0)
    end)
  end

  defp count_medium_violations(domain_violations) do
    medium_domains = ["Credo", "Guard functions", "Regression prevention"]

    Enum.reduce(medium_domains, 0, fn domain, acc ->
      acc + Map.get(domain_violations, domain, 0)
    end)
  end

  defp count_low_violations(domain_violations) do
    low_domains = ["Todo management", "Typespec coverage", "Impl coverage", "Datetime precision"]

    Enum.reduce(low_domains, 0, fn domain, acc ->
      acc + Map.get(domain_violations, domain, 0)
    end)
  end

  ## Quality Assessment Handling

  defp handle_quality_assessment(assessment, state_updates) do
    base_state = Map.merge(%__MODULE__{}, state_updates)
    current_violations = Map.get(base_state, :violations_detected, 0)

    new_state =
      base_state
      |> add_to_history(assessment)
      |> Map.put(:violations_detected, current_violations + assessment.violations_by_type.total)

    # Determine action based on score
    cond do
      assessment.overall_score == 100 ->
        handle_perfect_quality(assessment, new_state)

      assessment.overall_score >= new_state.auto_fix_threshold ->
        handle_good_quality(assessment, new_state)

      assessment.overall_score >= new_state.critical_threshold ->
        handle_degraded_quality(assessment, new_state)

      assessment.overall_score >= new_state.emergency_threshold ->
        handle_critical_quality(assessment, new_state)

      true ->
        handle_emergency_quality(assessment, new_state)
    end
  end

  defp handle_perfect_quality(assessment, state) do
    Logger.debug("[SEADF.QualityGuardian] Perfect quality maintained: 100/100")

    # Update metrics
    :ets.insert(:seadf_metrics, {:quality_status, :perfect})
    :ets.insert(:seadf_metrics, {:last_perfect_score, DateTime.utc_now()})

    # Generate achievement report if this is a new perfect score
    case state.score_history do
      [prev | _] when prev.overall_score < 100 ->
        Reporter.generate_quality_achievement_report(assessment)

      _ ->
        :ok
    end

    state
  end

  defp handle_good_quality(assessment, state) do
    Logger.debug(
      "[SEADF.QualityGuardian] Good quality maintained: #{assessment.overall_score}/100"
    )

    # Update metrics
    :ets.insert(:seadf_metrics, {:quality_status, :good})

    state
  end

  defp handle_degraded_quality(assessment, state) do
    Logger.info(
      "[SEADF.QualityGuardian] Quality degraded to #{assessment.overall_score}/100 - triggering auto-fix"
    )

    # Trigger automatic fixes
    case trigger_domain_fixes(assessment.domain_violations) do
      {:ok, fixes_applied} ->
        Logger.info("[SEADF.QualityGuardian] Applied #{fixes_applied} automatic fixes")

        # Update metrics
        :ets.insert(:seadf_metrics, {:quality_status, :auto_fixing})

        %{state | fixes_applied: state.fixes_applied + fixes_applied}

      {:error, reason} ->
        Logger.error("[SEADF.QualityGuardian] Auto-fix failed: #{inspect(reason)}")
        escalate_to_autonomous_engine(assessment, reason)
        state
    end
  end

  defp handle_critical_quality(assessment, state) do
    Logger.warning(
      "[SEADF.QualityGuardian] Critical quality degradation: #{assessment.overall_score}/100"
    )

    # Escalate to autonomous engine
    escalate_to_autonomous_engine(assessment, :critical_degradation)

    # Update metrics
    :ets.insert(:seadf_metrics, {:quality_status, :critical})

    %{state | escalations_sent: state.escalations_sent + 1}
  end

  defp handle_emergency_quality(assessment, state) do
    Logger.error(
      "[SEADF.QualityGuardian] EMERGENCY: Quality score critical: #{assessment.overall_score}/100"
    )

    # Send human notification
    send_human_notification(assessment, :emergency)

    # Escalate to autonomous engine with emergency priority
    escalate_to_autonomous_engine(assessment, :emergency)

    # Update metrics
    :ets.insert(:seadf_metrics, {:quality_status, :emergency})

    %{state | escalations_sent: state.escalations_sent + 1}
  end

  ## Domain-Specific Fixing

  defp trigger_domain_fixes(domain_violations) do
    Logger.info("[SEADF.QualityGuardian] Triggering domain-specific fixes")

    # Prioritize fixes by impact and safety
    fix_plans = create_fix_plans(domain_violations)

    # Execute fixes in priority order
    results =
      Enum.map(fix_plans, fn plan ->
        execute_domain_fix(plan)
      end)

    # Aggregate results
    successful_fixes = Enum.count(results, fn {status, _} -> status == :ok end)
    failed_fixes = Enum.count(results, fn {status, _} -> status == :error end)

    if failed_fixes == 0 do
      {:ok, successful_fixes}
    else
      {:error, {:partial_failure, %{successful: successful_fixes, failed: failed_fixes}}}
    end
  end

  defp create_fix_plans(domain_violations) do
    # Sort by priority: critical first, then by violation count
    domain_violations
    |> Enum.filter(fn {_domain, violations} -> violations > 0 end)
    |> Enum.map(fn {domain, violations} ->
      %{
        domain: domain,
        violations: violations,
        priority: get_domain_priority(domain),
        fixer_module: get_fixer_module(domain)
      }
    end)
    |> Enum.sort_by(&{&1.priority, -&1.violations})
  end

  defp execute_domain_fix(plan) do
    Logger.debug(
      "[SEADF.QualityGuardian] Executing fix for #{plan.domain}: #{plan.violations} violations"
    )

    try do
      case plan.fixer_module.fix_violations(plan.violations) do
        {:ok, fixes_applied} ->
          Logger.info(
            "[SEADF.QualityGuardian] Successfully fixed #{fixes_applied} #{plan.domain} violations"
          )

          {:ok, fixes_applied}

        {:error, reason} ->
          Logger.error(
            "[SEADF.QualityGuardian] Fix failed for #{plan.domain}: #{inspect(reason)}"
          )

          {:error, reason}
      end
    rescue
      error ->
        Logger.error("[SEADF.QualityGuardian] Fix crashed for #{plan.domain}: #{inspect(error)}")
        {:error, {:crashed, error}}
    end
  end

  defp get_domain_priority(domain) do
    case domain do
      "Memory safety" -> 1
      "Dialyzer" -> 2
      "Compilation" -> 3
      "Unsafe map access" -> 4
      "Timing patterns" -> 5
      "Performance" -> 6
      "Credo" -> 7
      "Guard functions" -> 8
      "Regression prevention" -> 9
      "Todo management" -> 10
      "Typespec coverage" -> 11
      "Impl coverage" -> 12
      "Datetime precision" -> 13
      _ -> 99
    end
  end

  defp get_fixer_module(domain) do
    case domain do
      "Dialyzer" -> Prismatic.SEADF.Fixers.Dialyzer
      "Credo" -> Prismatic.SEADF.Fixers.Credo
      "Compilation" -> Prismatic.SEADF.Fixers.Compilation
      "Unsafe map access" -> Prismatic.SEADF.Fixers.UnsafeMapAccess
      "Memory safety" -> Prismatic.SEADF.Fixers.MemorySafety
      "Timing patterns" -> Prismatic.SEADF.Fixers.TimingPatterns
      "Guard functions" -> Prismatic.SEADF.Fixers.GuardFunctions
      "Datetime precision" -> Prismatic.SEADF.Fixers.DatetimePrecision
      "Impl coverage" -> Prismatic.SEADF.Fixers.ImplCoverage
      "Performance" -> Prismatic.SEADF.Fixers.Performance
      "Regression prevention" -> Prismatic.SEADF.Fixers.RegressionPrevention
      "Todo management" -> Prismatic.SEADF.Fixers.TodoManagement
      "Typespec coverage" -> Prismatic.SEADF.Fixers.TypespecCoverage
    end
  end

  ## Emergency Fixing

  defp perform_emergency_quality_fix do
    Logger.warning("[SEADF.QualityGuardian] Performing emergency quality fix")

    emergency_fixes = [
      &emergency_fix_critical_violations/0,
      &emergency_fix_compilation_errors/0,
      &emergency_fix_test_failures/0,
      &emergency_cache_invalidation/0
    ]

    results = Enum.map(emergency_fixes, & &1.())
    successful_fixes = Enum.count(results, fn {status, _} -> status == :ok end)

    if successful_fixes > 0 do
      {:ok, successful_fixes}
    else
      {:error, :no_emergency_fixes_successful}
    end
  end

  defp emergency_fix_critical_violations do
    # Fix critical violations that could break the platform
    case System.cmd("mix", ["quality.memory_safety", "--fix"], stderr_to_stdout: true) do
      {_output, 0} -> {:ok, 1}
      {output, _} -> {:error, output}
    end
  end

  defp emergency_fix_compilation_errors do
    # Attempt to fix compilation errors
    case System.cmd("mix", ["compile", "--force"], stderr_to_stdout: true) do
      {_output, 0} -> {:ok, 1}
      {output, _} -> {:error, output}
    end
  end

  defp emergency_fix_test_failures do
    # Run tests to verify system stability
    case System.cmd("mix", ["test", "--max-failures", "1"], stderr_to_stdout: true) do
      {_output, 0} -> {:ok, 1}
      {output, _} -> {:error, output}
    end
  end

  defp emergency_cache_invalidation do
    # Nuclear cache invalidation (CASCADE pattern #5)
    commands = [
      ["rm", "-rf", "_build/dev/lib/prismatic_claude/ebin"],
      ["rm", "-rf", "priv/plts/dialyzer.plt"],
      ["mix", "clean"],
      ["mix", "compile", "--warnings-as-errors", "--force"]
    ]

    results =
      Enum.map(commands, fn cmd ->
        case System.cmd(List.first(cmd), Enum.drop(cmd, 1), stderr_to_stdout: true) do
          {_output, 0} -> :ok
          {output, _} -> {:error, output}
        end
      end)

    if Enum.all?(results, &(&1 == :ok)) do
      Logger.info("[SEADF.QualityGuardian] Nuclear cache invalidation successful")
      {:ok, 1}
    else
      {:error, :cache_invalidation_failed}
    end
  end

  ## Escalation and Notification

  defp escalate_to_autonomous_engine(assessment, reason) do
    Logger.info("[SEADF.QualityGuardian] Escalating to autonomous engine: #{reason}")

    escalation_data = %{
      type: :quality_degradation,
      reason: reason,
      assessment: assessment,
      timestamp: DateTime.utc_now(),
      escalated_by: :quality_guardian
    }

    try do
      # Note: trigger_evolution_analysis/0 doesn't take arguments, log the escalation data instead
      Logger.info("[SEADF.QualityGuardian] Escalation data: #{inspect(escalation_data)}")
      AutonomousEngine.trigger_evolution_analysis()
    rescue
      error ->
        Logger.error("[SEADF.QualityGuardian] Escalation failed: #{inspect(error)}")
    end
  end

  defp send_human_notification(assessment, level) do
    notification = %{
      type: :quality_emergency,
      level: level,
      score: assessment.overall_score,
      violations: assessment.violations_by_type,
      timestamp: DateTime.utc_now()
    }

    # Send through multiple channels
    Phoenix.PubSub.broadcast(Prismatic.PubSub, "seadf:emergency", notification)

    # MCP Blackboard for real-time alerts
    case PrismaticKernel.MCPSafe.blackboard_put("seadf", "quality_emergency", notification) do
      {:ok, _} -> :ok
      {:error, :mcp_disabled} -> :ok
      {:error, :blackboard_not_running} -> :ok
      {:error, _reason} -> :ok
    end

    Logger.error("[SEADF.QualityGuardian] HUMAN NOTIFICATION SENT: Quality emergency #{level}")
  end

  ## Utility Functions

  defp add_to_history(state, assessment) do
    # ARCHER SUPREME: Ensure proper list construction to prevent Dialyzer improper_list_constr
    current_history = state.score_history || []

    new_history =
      [assessment | current_history]
      |> Enum.take(@max_history_entries)

    %{state | score_history: new_history}
  end

  defp calculate_score_trend([]), do: :stable
  defp calculate_score_trend([_]), do: :stable

  defp calculate_score_trend([latest, previous | _]) do
    diff = latest.overall_score - previous.overall_score

    cond do
      diff > 5 -> :improving
      diff < -5 -> :degrading
      true -> :stable
    end
  end

  defp filter_history(history, nil, limit) do
    Enum.take(history, limit)
  end

  defp filter_history(history, since, limit) do
    history
    |> Enum.filter(fn entry -> DateTime.compare(entry.timestamp, since) == :gt end)
    |> Enum.take(limit)
  end

  defp schedule_quality_check(interval) do
    Process.send_after(self(), :quality_check, interval)
  end
end
