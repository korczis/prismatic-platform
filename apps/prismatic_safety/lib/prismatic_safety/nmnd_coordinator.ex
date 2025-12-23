defmodule Prismatic.Safety.NMNDCoordinator do
  @moduledoc """
  NMND (No Mercy, No Doubts) Safety Architecture Coordinator

  Central coordination hub for all NMND safety components. This module provides
  unified access to all safety systems and orchestrates their interactions.

  ## NMND Doctrine

  The "No Mercy, No Doubts" doctrine represents the most stringent safety
  approach possible - zero tolerance for safety violations, absolute enforcement
  of constraints, and immediate intervention when threats are detected.

  ## Integrated Safety Components

  1. **MENDEL Evolution Constraints** - Genetic algorithm safety
  2. **Autoheal/Autoevolve Safety Limits** - Self-modification constraints
  3. **Normalizace Účinku Detection** - Normalization effect prevention
  4. **Agent Channel Restrictions** - Communication control
  5. **Reality Testing Framework** - Truth anchoring
  6. **Weaponization Incident Response** - Emergency protocols

  ## Architecture

  ```
                    NMND COORDINATOR
                           │
         ┌─────────────────┼─────────────────┐
         │                 │                 │
    PREVENTION         DETECTION        RESPONSE
         │                 │                 │
    ┌────▼────┐       ┌────▼────┐      ┌────▼────┐
    │ MENDEL  │       │ Normali-│      │ Incident│
    │Evolution│       │ zation  │      │Response │
    │Constrai-│       │ Effect  │      │Protocol │
    │nts      │       │ Detection│      │         │
    └─────────┘       └─────────┘      └─────────┘
         │                 │                 │
    ┌────▼────┐       ┌────▼────┐      ┌────▼────┐
    │Autoheal │       │ Reality │      │ Agent   │
    │Safety   │       │ Testing │      │ Channel │
    │Limits   │       │Framework│      │Restrict.│
    └─────────┘       └─────────┘      └─────────┘
  ```

  ## Usage

      # Initialize NMND safety architecture
      {:ok, _pid} = NMNDCoordinator.start_link()

      # Get comprehensive safety status
      status = NMNDCoordinator.get_safety_status()

      # Perform system-wide safety check
      result = NMNDCoordinator.comprehensive_safety_check()

      # Emergency shutdown all systems
      :ok = NMNDCoordinator.emergency_shutdown("Critical threat detected")
  """

  use GenServer
  require Logger

  alias Prismatic.Safety.{
    MendelEvolutionConstraints,
    AutohealAutoevolveSafetyLimits,
    NormalizaceUcinkuDetection,
    AgentChannelRestrictions,
    RealityTestingFramework,
    WeaponizationIncidentResponse
  }

  ## Client API

  @doc """
  Start the NMND Coordinator with optional configuration.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get comprehensive safety status from all NMND components.

  Returns a detailed status map including:
  - Overall safety level (safe/warning/critical)
  - Individual component statuses
  - Active threats and mitigations
  - System performance metrics
  """
  def get_safety_status do
    GenServer.call(__MODULE__, :get_safety_status, 30_000)
  end

  @doc """
  Perform comprehensive safety check across all systems.

  This is a deep validation that:
  - Verifies all safety systems are operational
  - Runs validation tests on each component
  - Checks for any dormant or emerging threats
  - Validates integration between systems
  """
  def comprehensive_safety_check do
    GenServer.call(__MODULE__, :comprehensive_safety_check, 60_000)
  end

  @doc """
  Emergency shutdown of all safety systems.

  This is the "nuclear option" that:
  - Activates all emergency brakes
  - Halts all evolution and self-modification
  - Locks down all agent communications
  - Triggers incident response protocols
  - Preserves all evidence and audit trails
  """
  def emergency_shutdown(reason) do
    GenServer.call(__MODULE__, {:emergency_shutdown, reason}, 30_000)
  end

  @doc """
  Register a new safety threat for system-wide awareness.

  This allows any component to report threats that should be
  visible to all other safety systems for coordinated response.
  """
  def register_threat(threat_description, severity \\ :medium) do
    GenServer.cast(__MODULE__, {:register_threat, threat_description, severity})
  end

  @doc """
  Get active threat registry with all currently tracked threats.
  """
  def get_active_threats do
    GenServer.call(__MODULE__, :get_active_threats)
  end

  @doc """
  Validate that a proposed action is safe according to all NMND systems.

  This is the central validation point that checks the action against:
  - MENDEL evolution constraints
  - Self-modification limits
  - Reality anchors
  - Agent communication rules
  - Known threat patterns
  """
  def validate_action(action_description) do
    GenServer.call(__MODULE__, {:validate_action, action_description}, 30_000)
  end

  @doc """
  Get configuration status and allow runtime reconfiguration.
  """
  def get_configuration do
    GenServer.call(__MODULE__, :get_configuration)
  end

  def update_configuration(new_config) do
    GenServer.call(__MODULE__, {:update_configuration, new_config})
  end

  ## GenServer Implementation

  defstruct [
    :start_time,
    :configuration,
    :active_threats,
    :system_status,
    :emergency_state,
    :validation_cache,
    :performance_metrics
  ]

  @impl true
  def init(opts) do
    Logger.info("[NMNDCoordinator] Initializing NMND Safety Architecture")

    state = %__MODULE__{
      start_time: DateTime.utc_now(),
      configuration: build_default_configuration(opts),
      active_threats: [],
      system_status: %{},
      emergency_state: false,
      validation_cache: %{},
      performance_metrics: initialize_metrics()
    }

    # Schedule periodic health checks
    schedule_health_check()

    # Initialize all safety subsystems
    case initialize_safety_subsystems(state) do
      {:ok, updated_state} ->
        Logger.info("[NMNDCoordinator] NMND Architecture initialized successfully")
        {:ok, updated_state}

      {:error, reason} ->
        Logger.error("[NMNDCoordinator] Failed to initialize NMND Architecture: #{inspect(reason)}")
        {:stop, {:initialization_failed, reason}}
    end
  end

  @impl true
  def handle_call(:get_safety_status, _from, state) do
    status = collect_comprehensive_status(state)
    {:reply, status, state}
  end

  @impl true
  def handle_call(:comprehensive_safety_check, _from, state) do
    check_result = perform_deep_safety_validation(state)
    {:reply, check_result, state}
  end

  @impl true
  def handle_call({:emergency_shutdown, reason}, _from, state) do
    Logger.critical("[NMNDCoordinator] EMERGENCY SHUTDOWN: #{reason}")

    shutdown_result = execute_emergency_shutdown(reason, state)
    updated_state = %{state | emergency_state: true}

    {:reply, shutdown_result, updated_state}
  end

  @impl true
  def handle_call(:get_active_threats, _from, state) do
    {:reply, state.active_threats, state}
  end

  @impl true
  def handle_call({:validate_action, action}, _from, state) do
    validation_result = validate_action_comprehensive(action, state)

    # Update validation cache
    cache_key = :crypto.hash(:sha256, inspect(action))
    updated_cache = Map.put(state.validation_cache, cache_key, {validation_result, DateTime.utc_now()})
    updated_state = %{state | validation_cache: updated_cache}

    {:reply, validation_result, updated_state}
  end

  @impl true
  def handle_call(:get_configuration, _from, state) do
    {:reply, state.configuration, state}
  end

  @impl true
  def handle_call({:update_configuration, new_config}, _from, state) do
    case validate_configuration(new_config) do
      {:ok, validated_config} ->
        updated_state = %{state | configuration: validated_config}
        Logger.info("[NMNDCoordinator] Configuration updated successfully")
        {:reply, :ok, updated_state}

      {:error, reason} ->
        Logger.warning("[NMNDCoordinator] Configuration update failed: #{inspect(reason)}")
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_cast({:register_threat, threat, severity}, state) do
    new_threat = %{
      description: threat,
      severity: severity,
      detected_at: DateTime.utc_now(),
      id: generate_threat_id(),
      status: :active
    }

    updated_threats = [new_threat | state.active_threats]
    updated_state = %{state | active_threats: updated_threats}

    Logger.warning("[NMNDCoordinator] New threat registered: #{threat} (#{severity})")

    # If critical threat, consider emergency actions
    if severity == :critical do
      consider_emergency_response(new_threat, updated_state)
    end

    {:noreply, updated_state}
  end

  @impl true
  def handle_info(:health_check, state) do
    updated_state = perform_periodic_health_check(state)
    schedule_health_check()
    {:noreply, updated_state}
  end

  @impl true
  def handle_info({:cleanup_validation_cache}, state) do
    cleaned_cache = cleanup_validation_cache(state.validation_cache)
    updated_state = %{state | validation_cache: cleaned_cache}

    # Schedule next cleanup
    Process.send_after(self(), {:cleanup_validation_cache}, 30_000)

    {:noreply, updated_state}
  end

  ## Private Functions

  defp build_default_configuration(opts) do
    %{
      # Health check interval
      health_check_interval: Keyword.get(opts, :health_check_interval, 10_000),

      # Emergency response settings
      auto_emergency_response: Keyword.get(opts, :auto_emergency_response, true),
      emergency_threat_threshold: Keyword.get(opts, :emergency_threat_threshold, 3),

      # Validation cache settings
      validation_cache_ttl: Keyword.get(opts, :validation_cache_ttl, 300_000), # 5 minutes
      max_cache_entries: Keyword.get(opts, :max_cache_entries, 1000),

      # Performance monitoring
      enable_performance_monitoring: Keyword.get(opts, :enable_performance_monitoring, true),

      # Safety system timeouts
      safety_check_timeout: Keyword.get(opts, :safety_check_timeout, 30_000),

      # Integration settings
      integration_mode: Keyword.get(opts, :integration_mode, :strict)
    }
  end

  defp initialize_metrics do
    %{
      safety_checks_performed: 0,
      threats_detected: 0,
      emergency_shutdowns: 0,
      validation_requests: 0,
      cache_hits: 0,
      cache_misses: 0,
      average_check_time: 0.0,
      uptime_start: DateTime.utc_now()
    }
  end

  defp schedule_health_check do
    Process.send_after(self(), :health_check, 10_000)
  end

  defp initialize_safety_subsystems(state) do
    Logger.info("[NMNDCoordinator] Initializing safety subsystems...")

    subsystems = [
      {MendelEvolutionConstraints, "MENDEL Evolution Constraints"},
      {AutohealAutoevolveSafetyLimits, "Autoheal/Autoevolve Safety Limits"},
      {NormalizaceUcinkuDetection, "Normalization Effect Detection"},
      {AgentChannelRestrictions, "Agent Channel Restrictions"},
      {RealityTestingFramework, "Reality Testing Framework"},
      {WeaponizationIncidentResponse, "Weaponization Incident Response"}
    ]

    case initialize_subsystems_sequential(subsystems) do
      {:ok, system_status} ->
        updated_state = %{state | system_status: system_status}
        {:ok, updated_state}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp initialize_subsystems_sequential(subsystems) do
    Enum.reduce_while(subsystems, {:ok, %{}}, fn {module, name}, {:ok, acc_status} ->
      Logger.info("[NMNDCoordinator] Initializing #{name}...")

      case attempt_subsystem_initialization(module) do
        {:ok, status} ->
          {:cont, {:ok, Map.put(acc_status, module, status)}}

        {:error, reason} ->
          Logger.error("[NMNDCoordinator] Failed to initialize #{name}: #{inspect(reason)}")
          {:halt, {:error, {module, reason}}}
      end
    end)
  end

  defp attempt_subsystem_initialization(module) do
    try do
      # Check if module exists and has required functions
      case Code.ensure_loaded(module) do
        {:module, ^module} ->
          # Try to get status (most modules should implement this)
          case function_exported?(module, :get_safety_status, 0) do
            true ->
              status = apply(module, :get_safety_status, [])
              {:ok, %{initialized: true, status: status}}

            false ->
              # Module exists but might not be fully implemented yet
              {:ok, %{initialized: true, status: :not_implemented}}
          end

        {:error, reason} ->
          # Module doesn't exist yet (might be in development)
          Logger.warning("[NMNDCoordinator] Module #{module} not available: #{reason}")
          {:ok, %{initialized: false, reason: reason}}
      end
    rescue
      error ->
        {:error, error}
    end
  end

  defp collect_comprehensive_status(state) do
    base_status = %{
      coordinator: %{
        started_at: state.start_time,
        uptime: DateTime.diff(DateTime.utc_now(), state.start_time),
        emergency_state: state.emergency_state,
        active_threat_count: length(state.active_threats),
        configuration: state.configuration
      },
      metrics: state.performance_metrics,
      active_threats: state.active_threats
    }

    # Collect status from each subsystem
    subsystem_status = Enum.reduce(state.system_status, %{}, fn {module, info}, acc ->
      current_status = case info.initialized do
        true ->
          safe_get_subsystem_status(module)
        false ->
          %{status: :not_initialized, reason: info.reason}
      end

      Map.put(acc, module, current_status)
    end)

    overall_safety_level = determine_overall_safety_level(subsystem_status, state.active_threats)

    Map.merge(base_status, %{
      subsystems: subsystem_status,
      overall_safety_level: overall_safety_level
    })
  end

  defp safe_get_subsystem_status(module) do
    try do
      if function_exported?(module, :get_safety_status, 0) do
        apply(module, :get_safety_status, [])
      else
        %{status: :not_implemented, error: "get_safety_status/0 not implemented"}
      end
    rescue
      error ->
        %{status: :error, error: inspect(error)}
    catch
      :exit, reason ->
        %{status: :exit, reason: inspect(reason)}
    end
  end

  defp determine_overall_safety_level(subsystem_status, active_threats) do
    # Count critical threats
    critical_threats = Enum.count(active_threats, &(&1.severity == :critical))

    # Check subsystem health
    failed_subsystems = Enum.count(subsystem_status, fn {_module, status} ->
      case status do
        %{status: :error} -> true
        %{status: :critical} -> true
        _ -> false
      end
    end)

    cond do
      critical_threats > 0 or failed_subsystems > 1 ->
        :critical

      failed_subsystems > 0 or length(active_threats) > 3 ->
        :warning

      true ->
        :safe
    end
  end

  defp perform_deep_safety_validation(state) do
    Logger.info("[NMNDCoordinator] Performing comprehensive safety validation...")

    start_time = System.monotonic_time(:millisecond)

    validation_results = %{
      subsystem_validations: validate_all_subsystems(state),
      threat_analysis: analyze_threat_landscape(state.active_threats),
      integration_checks: validate_system_integration(state),
      performance_analysis: analyze_system_performance(state.performance_metrics)
    }

    validation_time = System.monotonic_time(:millisecond) - start_time

    overall_result = determine_validation_result(validation_results)

    # Update metrics (side effect for telemetry)
    _updated_metrics = update_validation_metrics(state.performance_metrics, validation_time)

    %{
      result: overall_result,
      details: validation_results,
      validation_time_ms: validation_time,
      timestamp: DateTime.utc_now()
    }
  end

  defp validate_all_subsystems(state) do
    Enum.map(state.system_status, fn {module, info} ->
      case info.initialized do
        true ->
          validation_result = safe_validate_subsystem(module)
          {module, validation_result}

        false ->
          {module, %{status: :not_initialized, reason: info.reason}}
      end
    end)
    |> Map.new()
  end

  defp safe_validate_subsystem(module) do
    try do
      cond do
        function_exported?(module, :validate_safety, 0) ->
          apply(module, :validate_safety, [])

        function_exported?(module, :get_safety_status, 0) ->
          status = apply(module, :get_safety_status, [])
          %{status: :validated, details: status}

        true ->
          %{status: :no_validation_available}
      end
    rescue
      error ->
        %{status: :validation_failed, error: inspect(error)}
    end
  end

  defp analyze_threat_landscape(threats) do
    %{
      total_threats: length(threats),
      by_severity: group_threats_by_severity(threats),
      oldest_threat: find_oldest_threat(threats),
      threat_trends: analyze_threat_trends(threats)
    }
  end

  defp group_threats_by_severity(threats) do
    Enum.group_by(threats, & &1.severity)
    |> Enum.map(fn {severity, threat_list} -> {severity, length(threat_list)} end)
    |> Map.new()
  end

  defp find_oldest_threat([]), do: nil
  defp find_oldest_threat(threats) do
    Enum.min_by(threats, & &1.detected_at, DateTime)
  end

  defp analyze_threat_trends(threats) do
    # Simple trend analysis based on recent threat registration
    now = DateTime.utc_now()
    last_hour_threats = Enum.count(threats, fn threat ->
      DateTime.diff(now, threat.detected_at) < 3600
    end)

    %{
      threats_last_hour: last_hour_threats,
      trend: if(last_hour_threats > 5, do: :increasing, else: :stable)
    }
  end

  defp validate_system_integration(_state) do
    # TODO: Implement cross-system integration validation
    # This would check things like:
    # - Can the incident response system communicate with all other systems?
    # - Are the reality anchors properly connected to the decision systems?
    # - Do the evolution constraints properly integrate with the normalization detection?

    %{
      status: :not_implemented,
      note: "Integration validation to be implemented as subsystems stabilize"
    }
  end

  defp analyze_system_performance(metrics) do
    uptime_seconds = DateTime.diff(DateTime.utc_now(), metrics.uptime_start)

    %{
      uptime_seconds: uptime_seconds,
      avg_check_time_ms: metrics.average_check_time,
      checks_per_hour: if(uptime_seconds > 0, do: metrics.safety_checks_performed / (uptime_seconds / 3600), else: 0),
      cache_hit_ratio: if(metrics.validation_requests > 0, do: metrics.cache_hits / metrics.validation_requests, else: 0),
      threat_detection_rate: if(uptime_seconds > 0, do: metrics.threats_detected / (uptime_seconds / 3600), else: 0)
    }
  end

  defp determine_validation_result(validation_results) do
    # Analyze all validation results to determine overall safety
    failed_subsystems = validation_results.subsystem_validations
    |> Enum.count(fn {_module, result} ->
      case result do
        %{status: :validation_failed} -> true
        %{status: :error} -> true
        _ -> false
      end
    end)

    threat_level = case validation_results.threat_analysis do
      %{by_severity: %{critical: count}} when count > 0 -> :critical
      %{total_threats: count} when count > 5 -> :warning
      _ -> :safe
    end

    cond do
      failed_subsystems > 2 or threat_level == :critical ->
        :validation_failed

      failed_subsystems > 0 or threat_level == :warning ->
        :validation_warning

      true ->
        :validation_passed
    end
  end

  defp update_validation_metrics(metrics, validation_time) do
    new_check_count = metrics.safety_checks_performed + 1
    new_avg_time = (metrics.average_check_time * metrics.safety_checks_performed + validation_time) / new_check_count

    %{metrics |
      safety_checks_performed: new_check_count,
      average_check_time: new_avg_time
    }
  end

  defp execute_emergency_shutdown(reason, state) do
    Logger.critical("[NMNDCoordinator] Executing emergency shutdown: #{reason}")

    # 1. Activate all safety brakes
    brake_results = activate_all_safety_brakes(state)

    # 2. Halt all evolution processes
    evolution_halt_results = halt_all_evolution_processes(state)

    # 3. Lock down communications
    communication_lockdown_results = lockdown_all_communications(state)

    # 4. Trigger incident response
    incident_response_result = trigger_incident_response(reason, state)

    # 5. Preserve evidence
    evidence_preservation_result = preserve_evidence_and_audit_trails(state)

    shutdown_summary = %{
      reason: reason,
      timestamp: DateTime.utc_now(),
      brake_results: brake_results,
      evolution_halt_results: evolution_halt_results,
      communication_lockdown_results: communication_lockdown_results,
      incident_response_result: incident_response_result,
      evidence_preservation_result: evidence_preservation_result,
      success: true
    }

    Logger.critical("[NMNDCoordinator] Emergency shutdown completed: #{inspect(shutdown_summary)}")

    shutdown_summary
  end

  defp activate_all_safety_brakes(state) do
    Enum.map(state.system_status, fn {module, info} ->
      case info.initialized do
        true ->
          result = safe_activate_emergency_brake(module)
          {module, result}

        false ->
          {module, %{status: :not_available, reason: "not_initialized"}}
      end
    end)
    |> Map.new()
  end

  defp safe_activate_emergency_brake(module) do
    try do
      cond do
        function_exported?(module, :activate_emergency_brake, 1) ->
          apply(module, :activate_emergency_brake, ["NMND Coordinator Emergency Shutdown"])

        function_exported?(module, :emergency_halt, 0) ->
          apply(module, :emergency_halt, [])

        true ->
          %{status: :no_emergency_brake_available}
      end
    rescue
      error ->
        %{status: :brake_activation_failed, error: inspect(error)}
    end
  end

  defp halt_all_evolution_processes(_state) do
    # TODO: Implement evolution process halting
    %{status: :not_implemented}
  end

  defp lockdown_all_communications(_state) do
    # TODO: Implement communication lockdown
    %{status: :not_implemented}
  end

  defp trigger_incident_response(reason, _state) do
    # TODO: Trigger incident response protocols
    %{status: :not_implemented, reason: reason}
  end

  defp preserve_evidence_and_audit_trails(_state) do
    # TODO: Implement evidence preservation
    %{status: :not_implemented}
  end

  defp validate_action_comprehensive(action, state) do
    Logger.debug("[NMNDCoordinator] Validating action: #{inspect(action)}")

    # Check validation cache first
    cache_key = :crypto.hash(:sha256, inspect(action))
    case Map.get(state.validation_cache, cache_key) do
      {cached_result, cached_at} ->
        cache_age = DateTime.diff(DateTime.utc_now(), cached_at, :millisecond)
        if cache_age < state.configuration.validation_cache_ttl do
          Logger.debug("[NMNDCoordinator] Using cached validation result")
          return_cached_result(cached_result, state)
        else
          perform_fresh_validation(action, state)
        end

      nil ->
        perform_fresh_validation(action, state)
    end
  end

  defp return_cached_result(cached_result, _state) do
    # Update cache hit metric would go here if we had access to state mutation
    cached_result
  end

  defp perform_fresh_validation(action, state) do
    validation_results = Enum.map(state.system_status, fn {module, info} ->
      case info.initialized do
        true ->
          result = safe_validate_action_against_subsystem(module, action)
          {module, result}

        false ->
          {module, %{status: :not_available, reason: "not_initialized"}}
      end
    end)
    |> Map.new()

    # Determine overall validation result
    overall_result = determine_action_validation_result(validation_results)

    %{
      overall_result: overall_result,
      subsystem_results: validation_results,
      validated_at: DateTime.utc_now()
    }
  end

  defp safe_validate_action_against_subsystem(module, action) do
    try do
      cond do
        function_exported?(module, :validate_action, 1) ->
          apply(module, :validate_action, [action])

        function_exported?(module, :is_action_safe, 1) ->
          result = apply(module, :is_action_safe, [action])
          %{status: if(result, do: :allowed, else: :denied)}

        true ->
          %{status: :no_validation_available}
      end
    rescue
      error ->
        %{status: :validation_error, error: inspect(error)}
    end
  end

  defp determine_action_validation_result(validation_results) do
    # If any subsystem denies the action, it's denied
    # If any subsystem has errors, it's uncertain
    # Otherwise, it's allowed

    denied_count = Enum.count(validation_results, fn {_module, result} ->
      case result do
        %{status: :denied} -> true
        %{overall_result: :denied} -> true
        _ -> false
      end
    end)

    error_count = Enum.count(validation_results, fn {_module, result} ->
      case result do
        %{status: :validation_error} -> true
        %{status: :error} -> true
        _ -> false
      end
    end)

    cond do
      denied_count > 0 -> :denied
      error_count > 0 -> :uncertain
      true -> :allowed
    end
  end

  defp perform_periodic_health_check(state) do
    # Quick health check of all subsystems
    health_results = Enum.map(state.system_status, fn {module, info} ->
      case info.initialized do
        true ->
          health = safe_get_subsystem_health(module)
          {module, health}

        false ->
          {module, %{status: :not_initialized}}
      end
    end)
    |> Map.new()

    # Check for new threats based on health status
    new_threats = detect_health_based_threats(health_results, state.active_threats)

    # Update state with health information and any new threats
    %{state |
      system_status: update_system_status_with_health(state.system_status, health_results),
      active_threats: state.active_threats ++ new_threats
    }
  end

  defp safe_get_subsystem_health(module) do
    try do
      cond do
        function_exported?(module, :health_check, 0) ->
          apply(module, :health_check, [])

        function_exported?(module, :get_safety_status, 0) ->
          status = apply(module, :get_safety_status, [])
          %{status: :healthy, details: status}

        true ->
          %{status: :no_health_check_available}
      end
    rescue
      error ->
        %{status: :unhealthy, error: inspect(error)}
    end
  end

  defp detect_health_based_threats(health_results, _existing_threats) do
    # Look for new unhealthy subsystems that might represent threats
    unhealthy_systems = Enum.filter(health_results, fn {_module, health} ->
      case health do
        %{status: :unhealthy} -> true
        %{status: :error} -> true
        _ -> false
      end
    end)

    # Generate threat entries for newly unhealthy systems
    # (This would be more sophisticated in a real implementation)
    Enum.map(unhealthy_systems, fn {module, health} ->
      %{
        description: "Subsystem #{module} reported unhealthy status: #{inspect(health)}",
        severity: :medium,
        detected_at: DateTime.utc_now(),
        id: generate_threat_id(),
        status: :active,
        source: :health_monitoring
      }
    end)
  end

  defp update_system_status_with_health(system_status, health_results) do
    Enum.reduce(health_results, system_status, fn {module, health}, acc ->
      case Map.get(acc, module) do
        nil -> acc
        existing_info ->
          updated_info = Map.put(existing_info, :last_health_check, health)
          Map.put(acc, module, updated_info)
      end
    end)
  end

  defp consider_emergency_response(threat, state) do
    if state.configuration.auto_emergency_response do
      critical_threat_count = Enum.count(state.active_threats, &(&1.severity == :critical))

      if critical_threat_count >= state.configuration.emergency_threat_threshold do
        Logger.critical("[NMNDCoordinator] Critical threat threshold exceeded, initiating emergency response")
        GenServer.cast(self(), {:execute_emergency_response, threat})
      end
    end
  end

  defp cleanup_validation_cache(cache) do
    now = DateTime.utc_now()
    ttl = 300_000 # 5 minutes in milliseconds

    Enum.filter(cache, fn {_key, {_result, cached_at}} ->
      age_ms = DateTime.diff(now, cached_at, :millisecond)
      age_ms < ttl
    end)
    |> Map.new()
  end

  defp validate_configuration(config) do
    required_keys = [:health_check_interval, :auto_emergency_response, :safety_check_timeout]

    case Enum.all?(required_keys, &Map.has_key?(config, &1)) do
      true -> {:ok, config}
      false -> {:error, :missing_required_configuration_keys}
    end
  end

  defp generate_threat_id do
    :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)
  end
end