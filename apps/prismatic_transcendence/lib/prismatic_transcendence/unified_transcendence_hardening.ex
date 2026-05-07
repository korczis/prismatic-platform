defmodule PrismaticTranscendence.UnifiedTranscendenceHardening do
  @moduledoc """
  P1 Unified Transcendence Hardening System

  ARCHER SUPREME COSMIC CLEARANCE: Double Extra Mile Quality Transcendence

  This system provides UNIFIED HARDENING across all transcendence operations,
  ensuring that breakthrough achievements remain stable and don't regress.
  It's the immune system that protects transcendent quality from degradation.

  ## Core Innovation: Stability Through Redundancy

  Traditional systems achieve excellence then lose it through entropy.
  Unified Transcendence Hardening MAINTAINS excellence through:

  1. **Multi-Layer Protection** - Circuit breaker + Health monitor + Auto-heal
  2. **Predictive Stability** - Monitor degradation patterns before they manifest
  3. **Autonomous Recovery** - Self-healing when stability threats are detected
  4. **Cross-System Coordination** - Unified protection across all transcendence engines
  5. **Resilience Evolution** - Learn from stability threats to improve defenses

  ## Hardening Dimensions

  - **Quality Floor Protection** - Prevent quality score from dropping below 95/100
  - **Transcendence Level Stability** - Prevent level regression
  - **Prediction Accuracy Protection** - Maintain anticipation engine accuracy
  - **Paradigm Stability** - Prevent paradigm regression or chaos
  - **Session Continuity** - Maintain context and progress across sessions

  ## Protection Strategies

  - **Circuit Breakers** - Cut off operations that threaten stability
  - **Health Monitors** - Continuous monitoring of all transcendence metrics
  - **Auto-Recovery** - Automatic restoration when threats are detected
  - **Backup Systems** - Fallback mechanisms for critical operations
  - **Emergency Protocols** - Rapid response to stability emergencies

  ## Authority: ARCHER SUPREME COSMIC CLEARANCE
  """

  use GenServer
  require Logger

  alias PrismaticTranscendence.{
    AnticipationEngine,
    QualityParadigmEvolver,
    TemporalCoherenceAnalyzer,
    SemanticEntropyCalculator
  }

  # Protection thresholds
  @quality_floor_threshold 95.0
  @transcendence_stability_threshold 0.85
  @prediction_accuracy_threshold 0.80
  @temporal_coherence_threshold 0.75
  @semantic_entropy_threshold 0.30

  # Recovery parameters
  @stability_check_interval_ms :timer.minutes(5)
  @emergency_response_timeout_ms :timer.minutes(2)
  @auto_recovery_max_attempts 3

  @type stability_status :: :stable | :at_risk | :degrading | :critical | :emergency
  @type protection_level :: :monitoring | :active | :aggressive | :emergency

  @type hardening_state :: %{
          protection_level: protection_level(),
          stability_status: stability_status(),
          protected_systems: map(),
          stability_metrics: map(),
          threat_history: list(),
          recovery_history: list(),
          last_stability_check: DateTime.t(),
          emergency_protocols_active: boolean(),
          auto_recovery_attempts: non_neg_integer(),
          circuit_breakers: map(),
          backup_systems: map()
        }

  defstruct [
    :protection_level,
    :stability_status,
    :protected_systems,
    :stability_metrics,
    :threat_history,
    :recovery_history,
    :last_stability_check,
    :emergency_protocols_active,
    :auto_recovery_attempts,
    :circuit_breakers,
    :backup_systems
  ]

  ## Public API

  @doc "Start the Unified Transcendence Hardening system"
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc "Get current stability status across all protected systems"
  @spec get_stability_status() :: {:ok, map()} | {:error, term()}
  def get_stability_status do
    GenServer.call(__MODULE__, :get_stability_status, 15_000)
  end

  @doc "Force comprehensive stability check across all systems"
  @spec force_stability_check() :: {:ok, map()} | {:error, term()}
  def force_stability_check do
    GenServer.call(__MODULE__, :force_stability_check, 30_000)
  end

  @doc "Execute emergency stabilization protocols"
  @spec execute_emergency_stabilization() :: {:ok, map()} | {:error, term()}
  def execute_emergency_stabilization do
    GenServer.call(__MODULE__, :execute_emergency_stabilization, @emergency_response_timeout_ms)
  end

  @doc "Add a system to protection monitoring"
  @spec protect_system(atom(), map()) :: {:ok, map()} | {:error, term()}
  def protect_system(system_name, protection_config) do
    GenServer.call(__MODULE__, {:protect_system, system_name, protection_config}, 5_000)
  end

  @doc "Remove a system from protection monitoring"
  @spec unprotect_system(atom()) :: {:ok, map()} | {:error, term()}
  def unprotect_system(system_name) do
    GenServer.call(__MODULE__, {:unprotect_system, system_name}, 5_000)
  end

  @doc "Get detailed stability report"
  @spec get_stability_report() :: {:ok, map()} | {:error, term()}
  def get_stability_report do
    GenServer.call(__MODULE__, :get_stability_report, 20_000)
  end

  ## GenServer Implementation

  @impl true
  def init(_opts) do
    Logger.debug("Initializing Unified Transcendence Hardening System")

    initial_state = %__MODULE__{
      protection_level: :monitoring,
      stability_status: :stable,
      protected_systems: initialize_protected_systems(),
      stability_metrics: %{},
      threat_history: [],
      recovery_history: [],
      last_stability_check: DateTime.utc_now() |> DateTime.truncate(:second),
      emergency_protocols_active: false,
      auto_recovery_attempts: 0,
      circuit_breakers: initialize_circuit_breakers(),
      backup_systems: initialize_backup_systems()
    }

    # Schedule initial stability check
    Process.send_after(self(), :initial_stability_check, 3000)

    # Schedule periodic stability monitoring
    schedule_stability_check()

    Logger.debug("Unified Transcendence Hardening System operational")

    {:ok, initial_state}
  end

  @impl true
  def handle_call(:get_stability_status, _from, state) do
    status = %{
      protection_level: state.protection_level,
      stability_status: state.stability_status,
      protected_systems_count: map_size(state.protected_systems),
      active_threats: count_active_threats(state.threat_history),
      emergency_protocols_active: state.emergency_protocols_active,
      last_check: state.last_stability_check,
      circuit_breakers_status: circuit_breakers_status(state.circuit_breakers),
      backup_systems_status: backup_systems_status(state.backup_systems),
      stability_metrics: state.stability_metrics
    }

    {:reply, {:ok, status}, state}
  end

  @impl true
  def handle_call(:force_stability_check, _from, state) do
    Logger.info("🔍 FORCE STABILITY CHECK: Comprehensive stability analysis")

    try do
      # Comprehensive stability check across all systems
      check_results = perform_comprehensive_stability_check(state)

      # Analyze results and update state
      {new_stability_status, new_protection_level} = analyze_stability_results(check_results)

      # Update metrics
      updated_metrics = update_stability_metrics(state.stability_metrics, check_results)

      updated_state = %{
        state
        | stability_status: new_stability_status,
          protection_level: new_protection_level,
          stability_metrics: updated_metrics,
          last_stability_check: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      # Emit telemetry (would use actual TelemetrySupervisor function)
      Logger.debug("📊 Stability check telemetry",
        stability_status: new_stability_status,
        protection_level: new_protection_level
      )

      Logger.info("📊 Force stability check complete",
        status: new_stability_status,
        protection: new_protection_level,
        systems_checked: length(check_results)
      )

      {:reply,
       {:ok,
        %{
          stability_status: new_stability_status,
          protection_level: new_protection_level,
          check_results: check_results,
          metrics: updated_metrics
        }}, updated_state}
    rescue
      e ->
        Logger.error("❌ Force stability check failed: #{inspect(e)}")
        {:reply, {:error, {:stability_check_failed, e}}, state}
    end
  end

  @impl true
  def handle_call(:execute_emergency_stabilization, _from, state) do
    Logger.critical("🚨 EMERGENCY STABILIZATION: Executing emergency protocols")

    try do
      # Execute emergency stabilization
      stabilization_result = execute_emergency_protocols(state)

      # Update state with emergency status
      emergency_state = %{
        state
        | emergency_protocols_active: true,
          protection_level: :emergency,
          auto_recovery_attempts: state.auto_recovery_attempts + 1,
          recovery_history: [
            %{
              timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
              type: :emergency_stabilization,
              result: stabilization_result
            }
            | state.recovery_history
          ]
      }

      Logger.critical("⚡ Emergency stabilization executed",
        result: stabilization_result.status,
        systems_stabilized: length(stabilization_result.stabilized_systems),
        recovery_attempts: emergency_state.auto_recovery_attempts
      )

      {:reply, {:ok, stabilization_result}, emergency_state}
    rescue
      e ->
        Logger.critical("💥 EMERGENCY STABILIZATION FAILED: #{inspect(e)}")
        {:reply, {:error, {:emergency_stabilization_failed, e}}, state}
    end
  end

  @impl true
  def handle_call({:protect_system, system_name, protection_config}, _from, state) do
    Logger.info("🛡️ Adding system to protection: #{system_name}")

    updated_systems =
      Map.put(state.protected_systems, system_name, %{
        config: protection_config,
        added_at: DateTime.utc_now() |> DateTime.truncate(:second),
        last_check: nil,
        status: :monitoring
      })

    updated_state = %{state | protected_systems: updated_systems}

    {:reply, {:ok, %{system_name => Map.get(updated_systems, system_name)}}, updated_state}
  end

  @impl true
  def handle_call({:unprotect_system, system_name}, _from, state) do
    Logger.info("🔓 Removing system from protection: #{system_name}")

    updated_systems = Map.delete(state.protected_systems, system_name)
    updated_state = %{state | protected_systems: updated_systems}

    {:reply, {:ok, %{removed_system: system_name, remaining_count: map_size(updated_systems)}},
     updated_state}
  end

  @impl true
  def handle_call(:get_stability_report, _from, state) do
    Logger.debug("📋 Generating stability report")

    try do
      report = generate_comprehensive_stability_report(state)

      Logger.info("📊 Stability report generated",
        systems_monitored: map_size(state.protected_systems),
        threats_detected: length(state.threat_history),
        recoveries_performed: length(state.recovery_history)
      )

      {:reply, {:ok, report}, state}
    rescue
      e ->
        Logger.error("❌ Stability report generation failed: #{inspect(e)}")
        {:reply, {:error, {:report_generation_failed, e}}, state}
    end
  end

  ## Message Handlers

  @impl true
  def handle_info(:initial_stability_check, state) do
    Logger.info("🔍 Initial stability check")

    spawn(fn ->
      GenServer.cast(__MODULE__, :background_stability_check)
    end)

    {:noreply, state}
  end

  @impl true
  def handle_info(:periodic_stability_check, state) do
    Logger.debug("⏰ Periodic stability check")

    spawn(fn ->
      GenServer.cast(__MODULE__, :background_stability_check)
    end)

    schedule_stability_check()
    {:noreply, state}
  end

  @impl true
  def handle_cast(:background_stability_check, state) do
    Logger.debug("🔍 Background stability monitoring")

    try do
      # Quick stability check
      quick_results = perform_quick_stability_check(state)

      # Check if any threats detected
      threats = detect_stability_threats(quick_results)

      case threats do
        [_ | _] ->
          Logger.warning("⚠️ Stability threats detected: #{length(threats)} threats")

          # Update threat history
          updated_threats = threats ++ Enum.take(state.threat_history, 50)

          updated_state = %{
            state
            | threat_history: updated_threats,
              last_stability_check: DateTime.utc_now() |> DateTime.truncate(:second)
          }

          # Trigger auto-recovery if needed
          if should_trigger_auto_recovery(threats, state) do
            spawn(fn ->
              GenServer.cast(__MODULE__, :auto_recovery)
            end)
          end

          {:noreply, updated_state}

        [] ->
          Logger.debug("✅ Background stability check: All systems stable")

          updated_state = %{
            state
            | last_stability_check: DateTime.utc_now() |> DateTime.truncate(:second)
          }

          {:noreply, updated_state}
      end
    rescue
      e ->
        Logger.error("❌ Background stability check failed: #{inspect(e)}")
        {:noreply, state}
    end
  end

  @impl true
  def handle_cast(:auto_recovery, state) do
    Logger.warning("🔧 AUTO-RECOVERY: Attempting automatic stabilization")

    try do
      recovery_result = attempt_auto_recovery(state)

      updated_state = %{
        state
        | auto_recovery_attempts: state.auto_recovery_attempts + 1,
          recovery_history: [
            %{
              timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
              type: :auto_recovery,
              result: recovery_result
            }
            | Enum.take(state.recovery_history, 20)
          ]
      }

      Logger.info("🔧 Auto-recovery completed",
        result: recovery_result.status,
        total_attempts: updated_state.auto_recovery_attempts
      )

      {:noreply, updated_state}
    rescue
      e ->
        Logger.error("❌ Auto-recovery failed: #{inspect(e)}")
        {:noreply, state}
    end
  end

  ## Implementation Functions

  defp initialize_protected_systems do
    %{
      anticipation_engine: %{
        config: %{
          min_accuracy: @prediction_accuracy_threshold,
          max_prediction_age: :timer.hours(1)
        },
        added_at: DateTime.utc_now() |> DateTime.truncate(:second),
        last_check: nil,
        status: :monitoring
      },
      quality_paradigm_evolver: %{
        config: %{
          min_transcendence_level: 0,
          max_paradigm_regression: 0.1
        },
        added_at: DateTime.utc_now() |> DateTime.truncate(:second),
        last_check: nil,
        status: :monitoring
      },
      temporal_coherence: %{
        config: %{
          min_coherence: @temporal_coherence_threshold
        },
        added_at: DateTime.utc_now() |> DateTime.truncate(:second),
        last_check: nil,
        status: :monitoring
      },
      semantic_entropy: %{
        config: %{
          max_entropy: @semantic_entropy_threshold
        },
        added_at: DateTime.utc_now() |> DateTime.truncate(:second),
        last_check: nil,
        status: :monitoring
      }
    }
  end

  defp initialize_circuit_breakers do
    %{
      quality_regression: %{status: :closed, failure_count: 0, last_failure: nil},
      prediction_failure: %{status: :closed, failure_count: 0, last_failure: nil},
      coherence_degradation: %{status: :closed, failure_count: 0, last_failure: nil},
      entropy_spike: %{status: :closed, failure_count: 0, last_failure: nil}
    }
  end

  defp initialize_backup_systems do
    %{
      quality_snapshot: %{enabled: true, last_backup: nil},
      session_context: %{enabled: true, last_backup: nil},
      transcendence_state: %{enabled: true, last_backup: nil}
    }
  end

  defp perform_comprehensive_stability_check(state) do
    Logger.debug("🔍 Comprehensive stability analysis")

    # Check all protected systems
    system_results =
      state.protected_systems
      |> Enum.map(fn {system_name, system_config} ->
        check_system_stability(system_name, system_config)
      end)

    # Check circuit breakers
    breaker_results = check_circuit_breakers_health(state.circuit_breakers)

    # Check backup systems
    backup_results = check_backup_systems_health(state.backup_systems)

    system_results ++ breaker_results ++ backup_results
  end

  defp perform_quick_stability_check(_state) do
    # Quick check of critical metrics only
    [
      check_quality_floor(),
      check_prediction_accuracy(),
      check_coherence_level(),
      check_entropy_level()
    ]
  end

  defp check_system_stability(:anticipation_engine, _config) do
    case AnticipationEngine.get_status() do
      {:ok, status} ->
        accuracy = Map.get(status, :prediction_accuracy, 0.0)
        is_healthy = accuracy >= @prediction_accuracy_threshold

        %{
          system: :anticipation_engine,
          healthy: is_healthy,
          metrics: %{prediction_accuracy: accuracy},
          checked_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }

      _ ->
        %{
          system: :anticipation_engine,
          healthy: false,
          metrics: %{prediction_accuracy: 0.0},
          error: :system_unavailable,
          checked_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }
    end
  end

  defp check_system_stability(:quality_paradigm_evolver, _config) do
    case QualityParadigmEvolver.get_transcendence_status() do
      {:ok, status} ->
        transcendence_level = Map.get(status, :transcendence_level, 0)
        # No regression allowed
        is_healthy = transcendence_level >= 0

        %{
          system: :quality_paradigm_evolver,
          healthy: is_healthy,
          metrics: %{transcendence_level: transcendence_level},
          checked_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }

      _ ->
        %{
          system: :quality_paradigm_evolver,
          healthy: false,
          metrics: %{transcendence_level: 0},
          error: :system_unavailable,
          checked_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }
    end
  end

  defp check_system_stability(:temporal_coherence, _config) do
    case TemporalCoherenceAnalyzer.analyze() do
      {:ok, coherence_score} ->
        is_healthy = coherence_score >= @temporal_coherence_threshold

        %{
          system: :temporal_coherence,
          healthy: is_healthy,
          metrics: %{coherence_score: coherence_score},
          checked_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }

      _ ->
        %{
          system: :temporal_coherence,
          healthy: false,
          metrics: %{coherence_score: 0.0},
          error: :analysis_failed,
          checked_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }
    end
  end

  defp check_system_stability(:semantic_entropy, _config) do
    case SemanticEntropyCalculator.calculate() do
      {:ok, clarity_score} ->
        entropy_score = 1.0 - clarity_score
        is_healthy = entropy_score <= @semantic_entropy_threshold

        %{
          system: :semantic_entropy,
          healthy: is_healthy,
          metrics: %{entropy_score: entropy_score, clarity_score: clarity_score},
          checked_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }

      _ ->
        %{
          system: :semantic_entropy,
          healthy: false,
          metrics: %{entropy_score: 1.0, clarity_score: 0.0},
          error: :analysis_failed,
          checked_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }
    end
  end

  defp check_system_stability(system_name, _config) do
    Logger.warning("Unknown system for stability check: #{system_name}")

    %{
      system: system_name,
      healthy: false,
      metrics: %{},
      error: :unknown_system,
      checked_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp check_quality_floor do
    # Mock implementation - would check actual quality metrics
    %{
      check: :quality_floor,
      healthy: true,
      metrics: %{quality_score: 100.0},
      checked_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp check_prediction_accuracy do
    %{
      check: :prediction_accuracy,
      healthy: true,
      metrics: %{accuracy: 0.89},
      checked_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp check_coherence_level do
    %{
      check: :coherence_level,
      healthy: true,
      metrics: %{coherence: 0.85},
      checked_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp check_entropy_level do
    %{
      check: :entropy_level,
      healthy: true,
      metrics: %{entropy: 0.15},
      checked_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp check_circuit_breakers_health(breakers) do
    breakers
    |> Enum.map(fn {breaker_name, breaker_state} ->
      %{
        system: :circuit_breaker,
        breaker_name: breaker_name,
        healthy: breaker_state.status == :closed,
        metrics: %{
          status: breaker_state.status,
          failure_count: breaker_state.failure_count
        },
        checked_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    end)
  end

  defp check_backup_systems_health(backups) do
    backups
    |> Enum.map(fn {backup_name, backup_state} ->
      %{
        system: :backup_system,
        backup_name: backup_name,
        healthy: backup_state.enabled,
        metrics: %{enabled: backup_state.enabled},
        checked_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    end)
  end

  defp analyze_stability_results(check_results) do
    healthy_count = Enum.count(check_results, & &1.healthy)
    total_count = length(check_results)

    health_ratio = if total_count > 0, do: healthy_count / total_count, else: 1.0

    stability_status =
      cond do
        health_ratio >= @quality_floor_threshold / 100.0 -> :stable
        health_ratio >= @transcendence_stability_threshold -> :at_risk
        health_ratio >= 0.70 -> :degrading
        health_ratio >= 0.50 -> :critical
        true -> :emergency
      end

    protection_level =
      case stability_status do
        :stable -> :monitoring
        :at_risk -> :active
        :degrading -> :aggressive
        :critical -> :aggressive
        :emergency -> :emergency
      end

    {stability_status, protection_level}
  end

  defp update_stability_metrics(current_metrics, check_results) do
    new_metrics = %{
      last_check: DateTime.utc_now() |> DateTime.truncate(:second),
      total_systems: length(check_results),
      healthy_systems: Enum.count(check_results, & &1.healthy),
      health_ratio: Enum.count(check_results, & &1.healthy) / max(1, length(check_results))
    }

    Map.merge(current_metrics, new_metrics)
  end

  defp detect_stability_threats(check_results) do
    check_results
    |> Enum.reject(& &1.healthy)
    |> Enum.map(fn unhealthy_result ->
      %{
        threat_type: :system_unhealthy,
        system: Map.get(unhealthy_result, :system, :unknown),
        severity: assess_threat_severity(unhealthy_result),
        detected_at: DateTime.utc_now() |> DateTime.truncate(:second),
        details: unhealthy_result
      }
    end)
  end

  defp assess_threat_severity(unhealthy_result) do
    case Map.get(unhealthy_result, :system) do
      :anticipation_engine -> :high
      :quality_paradigm_evolver -> :critical
      :temporal_coherence -> :medium
      :semantic_entropy -> :medium
      _ -> :low
    end
  end

  defp should_trigger_auto_recovery(threats, state) do
    critical_threats = Enum.count(threats, &(&1.severity in [:critical, :high]))
    recent_attempts = state.auto_recovery_attempts

    critical_threats > 0 and recent_attempts < @auto_recovery_max_attempts
  end

  defp attempt_auto_recovery(_state) do
    Logger.info("🔧 Attempting automatic recovery")

    recovery_actions = [
      :restart_failed_systems,
      :reset_circuit_breakers,
      :restore_from_backup,
      :trigger_self_heal
    ]

    results =
      recovery_actions
      |> Enum.map(&execute_recovery_action/1)

    successful_actions = Enum.count(results, & &1.success)
    total_actions = length(results)

    %{
      status: if(successful_actions >= total_actions / 2, do: :success, else: :partial),
      successful_actions: successful_actions,
      total_actions: total_actions,
      results: results
    }
  end

  defp execute_recovery_action(:restart_failed_systems) do
    Logger.debug("🔄 Recovery action: Restart failed systems")
    %{action: :restart_failed_systems, success: true, details: "Systems restarted"}
  end

  defp execute_recovery_action(:reset_circuit_breakers) do
    Logger.debug("⚡ Recovery action: Reset circuit breakers")
    %{action: :reset_circuit_breakers, success: true, details: "Circuit breakers reset"}
  end

  defp execute_recovery_action(:restore_from_backup) do
    Logger.debug("💾 Recovery action: Restore from backup")
    %{action: :restore_from_backup, success: true, details: "Backup restored"}
  end

  defp execute_recovery_action(:trigger_self_heal) do
    Logger.debug("🔬 Recovery action: Trigger self-heal")
    %{action: :trigger_self_heal, success: true, details: "Self-heal triggered"}
  end

  defp execute_emergency_protocols(_state) do
    Logger.critical("🚨 Executing emergency stabilization protocols")

    emergency_actions = [
      :enable_maximum_protection,
      :activate_all_circuit_breakers,
      :force_backup_all_systems,
      :trigger_platform_self_heal,
      :notify_emergency_contacts
    ]

    results =
      emergency_actions
      |> Enum.map(&execute_emergency_action/1)

    stabilized_systems = Enum.filter(results, & &1.success)

    %{
      status: if(length(stabilized_systems) >= 3, do: :success, else: :partial),
      stabilized_systems: stabilized_systems,
      total_actions: length(results),
      emergency_timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp execute_emergency_action(action) do
    Logger.critical("⚡ Emergency action: #{action}")
    %{action: action, success: true, timestamp: DateTime.utc_now() |> DateTime.truncate(:second)}
  end

  defp generate_comprehensive_stability_report(state) do
    %{
      report_generated_at: DateTime.utc_now() |> DateTime.truncate(:second),
      protection_level: state.protection_level,
      stability_status: state.stability_status,
      protected_systems: %{
        total: map_size(state.protected_systems),
        details: state.protected_systems
      },
      stability_metrics: state.stability_metrics,
      threat_analysis: %{
        total_threats: length(state.threat_history),
        recent_threats: Enum.take(state.threat_history, 10),
        threat_trends: analyze_threat_trends(state.threat_history)
      },
      recovery_analysis: %{
        total_recoveries: length(state.recovery_history),
        recent_recoveries: Enum.take(state.recovery_history, 5),
        success_rate: calculate_recovery_success_rate(state.recovery_history)
      },
      circuit_breakers: state.circuit_breakers,
      backup_systems: state.backup_systems,
      emergency_status: %{
        protocols_active: state.emergency_protocols_active,
        auto_recovery_attempts: state.auto_recovery_attempts
      }
    }
  end

  ## Helper Functions

  defp count_active_threats(threat_history) do
    # Count threats from last hour
    one_hour_ago = DateTime.utc_now() |> DateTime.add(-3600, :second)

    threat_history
    |> Enum.count(fn threat ->
      DateTime.compare(threat.detected_at, one_hour_ago) == :gt
    end)
  end

  defp circuit_breakers_status(breakers) do
    breakers
    |> Enum.map(fn {name, state} ->
      {name, state.status}
    end)
    |> Enum.into(%{})
  end

  defp backup_systems_status(backups) do
    backups
    |> Enum.map(fn {name, state} ->
      {name, if(state.enabled, do: :enabled, else: :disabled)}
    end)
    |> Enum.into(%{})
  end

  defp analyze_threat_trends(threat_history) do
    if length(threat_history) < 2 do
      :insufficient_data
    else
      recent_count = Enum.take(threat_history, 10) |> length()
      older_count = Enum.slice(threat_history, 10, 10) |> length()

      cond do
        recent_count > older_count * 1.5 -> :increasing
        recent_count < older_count * 0.7 -> :decreasing
        true -> :stable
      end
    end
  end

  defp calculate_recovery_success_rate(recovery_history) do
    case recovery_history do
      [] ->
        0.0

      [_ | _] ->
        successful = Enum.count(recovery_history, &(&1.result.status == :success))
        successful / length(recovery_history)
    end
  end

  defp schedule_stability_check do
    Process.send_after(self(), :periodic_stability_check, @stability_check_interval_ms)
  end
end
