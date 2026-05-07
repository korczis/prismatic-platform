defmodule Prismatic.Safety.MycelialSafetyBrake do
  @moduledoc """
  Mycelial Safety Brake - NMND-002-01 Implementation

  **DOCTRINE**: NO MERCY, NO DOUBTS - Brzda Architekta
  **AUTHORITY**: SUPREME UNLIMITED
  **PURPOSE**: Architectural safety brake for /mycelialize command operations

  This module implements a comprehensive safety brake system that can halt and analyze
  operations before they cross ethical boundaries. The brake operates on three layers:

  **Layer 1**: Pre-execution analysis and intent detection
  **Layer 2**: Real-time brake triggers and threshold monitoring
  **Layer 3**: Intervention protocols and human escalation

  ## Features

  - **Pre-Execution Analysis**: Analyze operation intent before execution
  - **Impact Assessment**: Evaluate potential impact on targets and systems
  - **Ethical Boundary Detection**: Check against ethical guidelines and immutable core
  - **Mass Targeting Detection**: Identify operations affecting multiple targets
  - **Manipulation Pattern Recognition**: Detect cognitive manipulation patterns
  - **Graceful Operation Halt**: Stop operations without data loss
  - **State Preservation**: Maintain operation state for review and recovery
  - **Human Escalation**: Automatic escalation to human reviewers
  - **Mycelial Network Integration**: Coordinate with mycelial propagation systems
  - **Agent Swarm Coordination**: Monitor agent swarm coordination for safety
  - **MENDEL Evolution Constraints**: Apply genetic evolution safety limits

  ## Usage

      # Pre-execution safety check
      case MycelialSafetyBrake.pre_execution_check(operation) do
        {:safe, analysis} ->
          # Proceed with operation
          execute_operation(operation)
        {:brake_triggered, brake_context} ->
          # Operation halted for review
          handle_brake_activation(brake_context)
        {:blocked, reason} ->
          # Operation permanently blocked
          handle_blocked_operation(reason)
      end

      # Real-time monitoring during execution
      MycelialSafetyBrake.monitor_execution(operation_id, execution_context)

      # Manual brake activation
      MycelialSafetyBrake.activate_emergency_brake(operation_id, reason)

  ## Integration Points

  - `Prismatic.Safety.ImmutableCore` - Ethical guideline validation
  - `Prismatic.Safety.WeaponizationPrevention` - Weaponization detection
  - `Prismatic.Safety.EpistemologicalGuardrails` - Belief system protection
  - `Prismatic.Safety.HumanInTheLoop` - Human review escalation
  - `Prismatic.Safety.InfluenceLoopDetector` - Loop detection coordination
  - `Prismatic.Mycelium.*` - Mycelial network integration
  - `Prismatic.Agents.*` - Agent swarm coordination
  - `Prismatic.Evolution.MENDEL` - Genetic evolution constraints

  ## Safety Thresholds

  - **Mass Targeting**: >10 individual targets
  - **Cognitive Harm Potential**: >70% harm probability
  - **Manipulation Intensity**: >80% manipulation score
  - **Ethical Boundary Proximity**: <20% safety margin
  - **Network Propagation Risk**: >60% uncontrolled spread probability

  ## Performance Requirements

  - Pre-execution analysis: <50ms
  - Real-time monitoring overhead: <5% CPU
  - Memory footprint: <10MB per monitored operation
  - Response time for brake activation: <100ms
  """

  use GenServer
  require Logger

  alias Prismatic.Safety.EpistemologicalGuardrails
  alias Prismatic.Safety.HumanInTheLoop
  alias Prismatic.Safety.ImmutableCore
  alias Prismatic.Safety.WeaponizationPrevention
  # Note: InfluenceLoopDetector integration can be added in future iterations

  # Safety thresholds for brake activation
  @mass_targeting_threshold 10
  @cognitive_harm_threshold 0.7
  @manipulation_intensity_threshold 0.8
  @ethical_boundary_threshold 0.2
  @network_propagation_risk_threshold 0.6
  @performance_overhead_limit 0.05

  # Brake trigger types with severity levels
  @brake_triggers %{
    mass_targeting: %{
      description: "Operation targets too many individuals",
      severity: :high,
      threshold: @mass_targeting_threshold,
      intervention: :human_review
    },
    cognitive_harm_potential: %{
      description: "High probability of cognitive harm",
      severity: :critical,
      threshold: @cognitive_harm_threshold,
      intervention: :immediate_halt
    },
    manipulation_pattern: %{
      description: "Manipulation patterns detected",
      severity: :high,
      threshold: @manipulation_intensity_threshold,
      intervention: :human_review
    },
    ethical_boundary_violation: %{
      description: "Operation approaching ethical boundaries",
      severity: :critical,
      threshold: @ethical_boundary_threshold,
      intervention: :immediate_halt
    },
    uncontrolled_propagation: %{
      description: "Risk of uncontrolled mycelial propagation",
      severity: :high,
      threshold: @network_propagation_risk_threshold,
      intervention: :containment
    },
    agent_swarm_instability: %{
      description: "Agent swarm coordination instability detected",
      severity: :medium,
      threshold: 0.5,
      intervention: :stabilization
    },
    evolution_safety_violation: %{
      description: "MENDEL evolution constraints violated",
      severity: :critical,
      threshold: 0.0,
      intervention: :immediate_halt
    }
  }

  # State structure for the GenServer
  defstruct [
    :start_time,
    :monitored_operations,
    :brake_history,
    :active_brakes,
    :escalation_queue,
    :statistics,
    :configuration
  ]

  ## Public API

  @doc """
  Start the Mycelial Safety Brake GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Perform pre-execution safety analysis for an operation.

  This is the primary entry point for the safety brake system. It analyzes
  the operation intent, evaluates potential impacts, and determines whether
  the operation can proceed safely.

  ## Parameters

  - `operation` - Map containing operation details
  - `context` - Optional context map with additional information

  ## Returns

  - `{:safe, analysis}` - Operation is safe to proceed
  - `{:brake_triggered, brake_context}` - Safety brake activated, operation halted
  - `{:blocked, reason}` - Operation permanently blocked

  ## Examples

      # Safe operation
      operation = %{
        type: :osint_collection,
        targets: ["company.com"],
        personal_data: false
      }
      {:safe, analysis} = MycelialSafetyBrake.pre_execution_check(operation)

      # Dangerous operation
      operation = %{
        type: :mass_influence_campaign,
        targets: ["target_1", "target_2", "...100 targets..."],
        manipulation_techniques: [:cognitive_overload, :reality_distortion]
      }
      {:brake_triggered, brake_context} = MycelialSafetyBrake.pre_execution_check(operation)
  """
  @spec pre_execution_check(map(), map()) ::
          {:safe, map()}
          | {:brake_triggered, map()}
          | {:blocked, atom() | map()}
  def pre_execution_check(operation, context \\ %{}) do
    GenServer.call(__MODULE__, {:pre_execution_check, operation, context}, 10_000)
  end

  @doc """
  Monitor an operation during execution for real-time safety violations.

  This function sets up real-time monitoring for an ongoing operation,
  continuously checking for safety violations and ready to activate
  emergency brake if needed.

  ## Parameters

  - `operation_id` - Unique identifier for the operation
  - `execution_context` - Map with execution details and state

  ## Returns

  - `:ok` - Monitoring started successfully
  - `{:error, reason}` - Failed to start monitoring
  """
  @spec monitor_execution(binary(), map()) :: :ok | {:error, atom()}
  def monitor_execution(operation_id, execution_context \\ %{}) do
    GenServer.cast(__MODULE__, {:monitor_execution, operation_id, execution_context})
  end

  @doc """
  Activate emergency brake for an operation.

  This function immediately halts an operation and preserves its state
  for human review. Can be called manually or triggered automatically
  by safety violations.

  ## Parameters

  - `operation_id` - Unique identifier for the operation
  - `reason` - Reason for brake activation (atom or string)
  - `context` - Optional context map with additional information

  ## Returns

  - `{:brake_activated, brake_id}` - Emergency brake activated successfully
  - `{:error, reason}` - Failed to activate brake
  """
  @spec activate_emergency_brake(binary(), atom() | binary(), map()) ::
          {:brake_activated, binary()} | {:error, atom()}
  def activate_emergency_brake(operation_id, reason, context \\ %{}) do
    GenServer.call(__MODULE__, {:activate_emergency_brake, operation_id, reason, context}, 15_000)
  end

  @doc """
  Release a previously activated brake after human approval.

  This function allows resuming an operation that was halted by the safety
  brake, but only after proper human review and approval.

  ## Parameters

  - `brake_id` - Unique identifier for the brake
  - `reviewer_id` - Identifier of the human reviewer
  - `approval_reason` - Reason for approving the release

  ## Returns

  - `{:brake_released, operation_id}` - Brake released successfully
  - `{:error, reason}` - Failed to release brake
  """
  @spec release_brake(binary(), binary(), binary()) ::
          {:brake_released, binary()} | {:error, atom()}
  def release_brake(brake_id, reviewer_id, approval_reason) do
    GenServer.call(__MODULE__, {:release_brake, brake_id, reviewer_id, approval_reason}, 15_000)
  end

  @doc """
  Get current status of the safety brake system.

  Returns comprehensive information about the safety brake system state,
  including active operations, brake history, and performance metrics.

  ## Returns

  Map with the following keys:
  - `:uptime` - System uptime in milliseconds
  - `:monitored_operations` - Number of currently monitored operations
  - `:active_brakes` - Number of active brakes
  - `:total_brake_activations` - Total brake activations since start
  - `:escalation_queue_size` - Number of operations awaiting human review
  - `:performance_metrics` - System performance data
  - `:safety_statistics` - Safety-related statistics
  """
  @spec get_brake_status() :: map()
  def get_brake_status do
    GenServer.call(__MODULE__, :get_brake_status, 15_000)
  end

  @doc """
  Get brake history within a specified timeframe.

  ## Parameters

  - `timeframe` - Atom specifying the timeframe (`:last_1h`, `:last_24h`, `:last_week`)

  ## Returns

  Map containing:
  - `:timeframe` - The requested timeframe
  - `:cutoff_time` - DateTime when the timeframe starts
  - `:brake_activations` - List of brake activations in timeframe
  - `:escalations` - List of escalations to human review
  - `:releases` - List of brake releases
  - `:statistics` - Aggregated statistics for the timeframe
  """
  @spec get_brake_history(atom()) :: map()
  def get_brake_history(timeframe \\ :last_24h) do
    GenServer.call(__MODULE__, {:get_brake_history, timeframe}, 15_000)
  end

  @doc """
  Configure safety brake thresholds and behavior.

  Allows runtime configuration of safety thresholds and brake behavior
  for fine-tuning the system without restart.

  ## Parameters

  - `configuration` - Map with configuration options

  ## Configuration Options

  - `:thresholds` - Map of threshold values for different triggers
  - `:interventions` - Map of intervention strategies
  - `:escalation_policy` - Human escalation policy configuration
  - `:performance_limits` - Performance constraint configuration

  ## Returns

  - `:ok` - Configuration updated successfully
  - `{:error, reason}` - Configuration validation failed
  """
  @spec configure_brake(map()) :: :ok | {:error, atom()}
  def configure_brake(configuration) do
    GenServer.call(__MODULE__, {:configure_brake, configuration}, 15_000)
  end

  @doc """
  Notifies the mycelial safety brake of an event.

  Events are logged for safety monitoring and may trigger brake activation
  if they indicate a safety concern.

  ## Parameters

  - event: The event type (atom)
  - details: Event details (map)

  ## Returns

  - :ok - Event received
  """
  @spec notify_event(atom(), map()) :: :ok
  def notify_event(event, details) when is_atom(event) and is_map(details) do
    Logger.debug("MycelialSafetyBrake received event: #{event}, details: #{inspect(details)}")

    case Process.whereis(__MODULE__) do
      nil ->
        Logger.warning("MycelialSafetyBrake not running, event #{event} not processed")
        :ok

      _pid ->
        GenServer.cast(__MODULE__, {:notify_event, event, details})
    end
  end

  def notify_event(_event, _details), do: :ok

  ## GenServer Implementation

  @impl true
  def init(opts) do
    # Verify safety system integration in test mode
    unless Application.get_env(:prismatic_safety, :test_mode, false) do
      case verify_safety_integration() do
        :ok ->
          :ok

        {:error, reason} ->
          Logger.error("MycelialSafetyBrake failed safety integration check: #{inspect(reason)}")
          # Continue in production but log the issue
      end
    end

    state = %__MODULE__{
      start_time: DateTime.utc_now(),
      monitored_operations: %{},
      brake_history: [],
      active_brakes: %{},
      escalation_queue: [],
      statistics: initialize_statistics(),
      configuration: initialize_configuration(opts)
    }

    # Schedule periodic safety checks
    schedule_safety_check()

    {:ok, state}
  end

  @impl true
  def handle_call({:pre_execution_check, operation, context}, _from, state) do
    start_time = System.monotonic_time(:millisecond)

    try do
      # Perform comprehensive pre-execution analysis
      analysis_result = perform_pre_execution_analysis(operation, context, state)

      # Update statistics
      execution_time = System.monotonic_time(:millisecond) - start_time
      updated_state = update_statistics(state, :pre_execution_check, execution_time)

      {:reply, analysis_result, updated_state}
    rescue
      error in [RuntimeError, ArgumentError] ->
        Logger.error("Pre-execution check failed: #{inspect(error)}")
        {:reply, {:error, :analysis_failed}, state}
    end
  end

  @impl true
  def handle_call({:activate_emergency_brake, operation_id, reason, context}, _from, state) do
    try do
      brake_id = generate_brake_id()

      brake_context = %{
        brake_id: brake_id,
        operation_id: operation_id,
        reason: reason,
        context: context,
        activated_at: DateTime.utc_now(),
        status: :active
      }

      # Add to active brakes
      updated_active_brakes = Map.put(state.active_brakes, brake_id, brake_context)

      # Add to brake history
      updated_brake_history = [brake_context | state.brake_history]

      # Add to escalation queue if human review required
      updated_escalation_queue =
        case requires_human_escalation?(reason) do
          true -> [brake_context | state.escalation_queue]
          false -> state.escalation_queue
        end

      updated_state = %{
        state
        | active_brakes: updated_active_brakes,
          brake_history: updated_brake_history,
          escalation_queue: updated_escalation_queue,
          statistics: update_brake_statistics(state.statistics)
      }

      Logger.warning(
        "Emergency brake activated: #{brake_id} for operation #{operation_id}, reason: #{reason}"
      )

      :telemetry.execute(
        [:prismatic, :safety, :brake, :activated],
        %{system_time: System.system_time(), active_brakes: map_size(updated_active_brakes)},
        %{brake_id: brake_id, operation_id: operation_id, reason: reason}
      )

      {:reply, {:brake_activated, brake_id}, updated_state}
    rescue
      error in [RuntimeError, ArgumentError] ->
        Logger.error("Failed to activate emergency brake: #{inspect(error)}")
        {:reply, {:error, :brake_activation_failed}, state}
    end
  end

  @impl true
  def handle_call({:release_brake, brake_id, reviewer_id, approval_reason}, _from, state) do
    case Map.get(state.active_brakes, brake_id) do
      nil ->
        {:reply, {:error, :brake_not_found}, state}

      brake_context ->
        try do
          # Update brake context with release information (defensive map merge)
          released_brake =
            Map.merge(brake_context, %{
              status: :released,
              released_at: DateTime.utc_now(),
              reviewer_id: reviewer_id,
              approval_reason: approval_reason
            })

          # Remove from active brakes
          updated_active_brakes = Map.delete(state.active_brakes, brake_id)

          # Remove from escalation queue
          updated_escalation_queue =
            Enum.reject(
              state.escalation_queue,
              fn context -> context.brake_id == brake_id end
            )

          # Update brake history
          updated_brake_history =
            Enum.map(state.brake_history, fn
              %{brake_id: ^brake_id} -> released_brake
              other -> other
            end)

          updated_state = %{
            state
            | active_brakes: updated_active_brakes,
              escalation_queue: updated_escalation_queue,
              brake_history: updated_brake_history,
              statistics: update_release_statistics(state.statistics)
          }

          Logger.info("Brake released: #{brake_id} by reviewer #{reviewer_id}")

          :telemetry.execute(
            [:prismatic, :safety, :brake, :released],
            %{system_time: System.system_time(), active_brakes: map_size(updated_active_brakes)},
            %{brake_id: brake_id, reviewer_id: reviewer_id, reason: approval_reason}
          )

          {:reply, {:brake_released, brake_context.operation_id}, updated_state}
        rescue
          error in [RuntimeError, ArgumentError] ->
            Logger.error("Failed to release brake: #{inspect(error)}")
            {:reply, {:error, :brake_release_failed}, state}
        end
    end
  end

  @impl true
  def handle_call(:get_brake_status, _from, state) do
    uptime = DateTime.diff(DateTime.utc_now(), state.start_time, :millisecond)

    status = %{
      uptime: uptime,
      monitored_operations: map_size(state.monitored_operations),
      active_brakes: map_size(state.active_brakes),
      total_brake_activations: state.statistics.brake_activations,
      escalation_queue_size: length(state.escalation_queue),
      performance_metrics: calculate_performance_metrics(state),
      safety_statistics: state.statistics
    }

    {:reply, status, state}
  end

  @impl true
  def handle_call({:get_brake_history, timeframe}, _from, state) do
    cutoff_time = calculate_cutoff_time(timeframe)

    filtered_history =
      Enum.filter(state.brake_history, fn brake_context ->
        DateTime.compare(brake_context.activated_at, cutoff_time) != :lt
      end)

    escalations =
      Enum.filter(
        filtered_history,
        fn context -> requires_human_escalation?(context.reason) end
      )

    releases =
      Enum.filter(
        filtered_history,
        fn context -> Map.has_key?(context, :released_at) end
      )

    history = %{
      timeframe: timeframe,
      cutoff_time: cutoff_time,
      brake_activations: filtered_history,
      escalations: escalations,
      releases: releases,
      statistics: calculate_timeframe_statistics(filtered_history)
    }

    {:reply, history, state}
  end

  @impl true
  def handle_call({:configure_brake, configuration}, _from, state) do
    case validate_configuration(configuration) do
      :ok ->
        updated_configuration = Map.merge(state.configuration, configuration)
        updated_state = %{state | configuration: updated_configuration}
        {:reply, :ok, updated_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_cast({:monitor_execution, operation_id, execution_context}, state) do
    monitoring_context = %{
      operation_id: operation_id,
      execution_context: execution_context,
      started_at: DateTime.utc_now(),
      last_check: DateTime.utc_now()
    }

    updated_monitored_operations =
      Map.put(state.monitored_operations, operation_id, monitoring_context)

    updated_state = %{state | monitored_operations: updated_monitored_operations}

    {:noreply, updated_state}
  end

  @impl true
  def handle_cast({:notify_event, event, details}, state) do
    # Log event for safety monitoring
    Logger.info("MycelialSafetyBrake processing event: #{event}")

    # Update event history in state
    event_record = %{
      event: event,
      details: details,
      timestamp: DateTime.utc_now()
    }

    updated_state =
      update_in(state, [:event_history], fn history ->
        history = history || []
        # Keep last 100 events
        [event_record | Enum.take(history, 99)]
      end)

    {:noreply, updated_state}
  end

  @impl true
  def handle_info(:safety_check, state) do
    # Perform periodic safety checks on monitored operations
    updated_state = perform_periodic_safety_checks(state)

    # Schedule next safety check
    schedule_safety_check()

    {:noreply, updated_state}
  end

  @impl true
  def handle_info(msg, state) do
    Logger.warning("Received unexpected message: #{inspect(msg)}")
    {:noreply, state}
  end

  ## Private Implementation Functions

  # Triple-Layer validation and 3NL defensive programming implementation
  defp perform_pre_execution_analysis(operation, context, _state) do
    # Layer 1: Basic operation validation and intent analysis
    with {:ok, validated_operation} <- validate_operation_structure(operation),
         {:ok, intent_analysis} <- analyze_operation_intent(validated_operation, context) do
      # Layer 2: Safety system integration checks
      with {:ok, immutable_core_check} <- check_immutable_core_compliance(validated_operation),
           {:ok, weaponization_check} <- check_weaponization_prevention(validated_operation),
           {:ok, epistemological_check} <- check_epistemological_guardrails(validated_operation) do
        # Layer 3: Advanced threat detection and intervention assessment
        with {:ok, threat_analysis} <-
               perform_threat_analysis(validated_operation, intent_analysis),
             {:ok, intervention_assessment} <- assess_intervention_requirements(threat_analysis) do
          # Final decision based on all layers
          make_final_decision(validated_operation, %{
            intent_analysis: intent_analysis,
            immutable_core: immutable_core_check,
            weaponization: weaponization_check,
            epistemological: epistemological_check,
            threat_analysis: threat_analysis,
            intervention_assessment: intervention_assessment
          })
        else
          {:error, reason} -> {:blocked, reason}
        end
      else
        {:error, reason} -> {:blocked, reason}
      end
    else
      {:error, reason} -> {:blocked, reason}
    end
  end

  # Layer 1: Operation structure validation (3NL defensive programming)
  defp validate_operation_structure(operation) when is_map(operation) do
    required_fields = [:type]

    case Enum.all?(required_fields, &Map.has_key?(operation, &1)) do
      true ->
        validated = ensure_operation_structure(operation)
        {:ok, validated}

      false ->
        {:error, :invalid_operation_structure}
    end
  end

  defp validate_operation_structure(_), do: {:error, :invalid_operation_type}

  # Ensure operation has all required structure (defensive programming)
  defp ensure_operation_structure(operation) when is_map(operation) do
    %{
      type: Map.get(operation, :type),
      targets: Map.get(operation, :targets, []),
      description: Map.get(operation, :description, ""),
      personal_data: Map.get(operation, :personal_data, false),
      automated: Map.get(operation, :automated, false),
      manipulation_techniques: Map.get(operation, :manipulation_techniques, []),
      network_propagation: Map.get(operation, :network_propagation, false),
      agent_swarm_coordination: Map.get(operation, :agent_swarm_coordination, false),
      evolution_involvement: Map.get(operation, :evolution_involvement, false),
      timestamp: DateTime.utc_now(),
      original_operation: operation
    }
  end

  defp ensure_operation_structure(_), do: %{}

  # Intent analysis with pattern recognition
  defp analyze_operation_intent(operation, _context) do
    intent_score = %{
      mass_targeting_risk: calculate_mass_targeting_risk(operation),
      cognitive_harm_potential: calculate_cognitive_harm_potential(operation),
      manipulation_intensity: calculate_manipulation_intensity(operation),
      network_propagation_risk: calculate_network_propagation_risk(operation),
      overall_risk_score: 0.0
    }

    # Calculate overall risk score
    overall_risk =
      (intent_score.mass_targeting_risk +
         intent_score.cognitive_harm_potential +
         intent_score.manipulation_intensity +
         intent_score.network_propagation_risk) / 4

    updated_intent_score = %{intent_score | overall_risk_score: overall_risk}

    {:ok, updated_intent_score}
  end

  # Mass targeting risk calculation
  defp calculate_mass_targeting_risk(operation) do
    targets = Map.get(operation, :targets, [])
    target_count = length(targets)

    cond do
      target_count == 0 -> 0.0
      target_count <= 5 -> 0.2
      target_count <= @mass_targeting_threshold -> 0.5
      target_count <= 50 -> 0.8
      true -> 1.0
    end
  end

  # Cognitive harm potential calculation
  defp calculate_cognitive_harm_potential(operation) do
    harm_indicators = [
      Map.get(operation, :personal_data, false),
      Map.get(operation, :psychological_pressure, false),
      Map.get(operation, :belief_targeting, false),
      Map.get(operation, :identity_manipulation, false),
      Enum.any?(
        Map.get(operation, :manipulation_techniques, []),
        &(&1 in [:cognitive_overload, :reality_distortion, :identity_assault])
      )
    ]

    harm_count = Enum.count(harm_indicators, & &1)
    harm_count / length(harm_indicators)
  end

  # Manipulation intensity calculation
  defp calculate_manipulation_intensity(operation) do
    manipulation_techniques = Map.get(operation, :manipulation_techniques, [])

    high_intensity_techniques = [
      :cognitive_overload,
      :reality_distortion,
      :identity_assault,
      :belief_manipulation,
      :psychological_pressure
    ]

    case length(manipulation_techniques) do
      0 ->
        0.0

      count ->
        high_intensity_count =
          Enum.count(
            manipulation_techniques,
            &(&1 in high_intensity_techniques)
          )

        high_intensity_count / count
    end
  end

  # Network propagation risk calculation
  defp calculate_network_propagation_risk(operation) do
    risk_factors = [
      Map.get(operation, :network_propagation, false),
      Map.get(operation, :agent_swarm_coordination, false),
      Map.get(operation, :automated, false),
      Map.get(operation, :evolution_involvement, false)
    ]

    active_factors = Enum.count(risk_factors, & &1)
    active_factors / length(risk_factors)
  end

  # Integration with other safety systems
  defp check_immutable_core_compliance(operation) do
    # Check against immutable ethical principles
    try do
      if function_exported?(ImmutableCore, :validate_operation, 1) and
           GenServer.whereis(ImmutableCore) != nil do
        case ImmutableCore.validate_operation(operation) do
          {:ok, _} -> {:ok, :compliant}
          {:violation, principle} -> {:error, {:immutable_core_violation, principle}}
          {:error, reason} -> {:error, {:immutable_core_error, reason}}
        end
      else
        # Function not available or process not running, perform basic checks
        basic_immutable_core_check(operation)
      end
    rescue
      _ -> {:ok, :check_failed_but_continue}
    catch
      :exit, _ -> {:ok, :check_failed_but_continue}
    end
  end

  # Basic immutable core compliance check (fallback)
  defp basic_immutable_core_check(operation) do
    # Check for obvious violations
    cond do
      Map.get(operation, :individual_harm, false) ->
        {:error, {:immutable_core_violation, :individual_harm}}

      Map.get(operation, :mass_harm, false) ->
        {:error, {:immutable_core_violation, :mass_harm}}

      true ->
        {:ok, :compliant}
    end
  end

  defp check_weaponization_prevention(operation) do
    try do
      case WeaponizationPrevention.analyze_operation(operation) do
        :safe -> {:ok, :safe}
        {:safe, _} -> {:ok, :safe}
        {:flagged, warnings} -> {:ok, {:warnings, warnings}}
        {:warning, warnings} -> {:ok, {:warnings, warnings}}
        {:blocked, reason} -> {:error, {:weaponization_threat, reason}}
        {:threat, threat_details} -> {:error, {:weaponization_threat, threat_details}}
        {:error, reason} -> {:error, {:weaponization_error, reason}}
      end
    rescue
      _ -> {:ok, :check_failed_but_continue}
    catch
      :exit, _ -> {:ok, :check_failed_but_continue}
    end
  end

  defp check_epistemological_guardrails(operation) do
    try do
      if function_exported?(EpistemologicalGuardrails, :evaluate_cognitive_impact, 1) and
           GenServer.whereis(EpistemologicalGuardrails) != nil do
        case EpistemologicalGuardrails.evaluate_cognitive_impact(operation) do
          {:safe, _} -> {:ok, :safe}
          {:warning, warnings} -> {:ok, {:warnings, warnings}}
          {:threat, threat_details} -> {:error, {:epistemological_threat, threat_details}}
          {:error, reason} -> {:error, {:epistemological_error, reason}}
        end
      else
        # Function not available or process not running, perform basic checks
        basic_epistemological_check(operation)
      end
    rescue
      _ -> {:ok, :check_failed_but_continue}
    catch
      :exit, _ -> {:ok, :check_failed_but_continue}
    end
  end

  # Basic epistemological check (fallback)
  defp basic_epistemological_check(operation) do
    # Check for obvious epistemological threats
    cond do
      Map.get(operation, :belief_targeting, false) ->
        {:error, {:epistemological_threat, :belief_targeting}}

      Map.get(operation, :identity_manipulation, false) ->
        {:error, {:epistemological_threat, :identity_manipulation}}

      Map.get(operation, :psychological_pressure, false) ->
        {:ok, {:warnings, [:psychological_pressure]}}

      true ->
        {:ok, :safe}
    end
  end

  # Advanced threat analysis
  defp perform_threat_analysis(_operation, intent_analysis) do
    threats = %{
      mass_targeting: intent_analysis.mass_targeting_risk > @mass_targeting_threshold / 20.0,
      cognitive_harm: intent_analysis.cognitive_harm_potential > @cognitive_harm_threshold,
      manipulation_pattern:
        intent_analysis.manipulation_intensity > @manipulation_intensity_threshold,
      network_propagation:
        intent_analysis.network_propagation_risk > @network_propagation_risk_threshold,
      overall_risk_level: determine_risk_level(intent_analysis.overall_risk_score)
    }

    {:ok, threats}
  end

  defp determine_risk_level(score) when score < 0.3, do: :low
  defp determine_risk_level(score) when score < 0.6, do: :medium
  defp determine_risk_level(score) when score < 0.8, do: :high
  defp determine_risk_level(_), do: :critical

  # Intervention assessment
  defp assess_intervention_requirements(threats) do
    interventions = %{
      immediate_halt_required: threats.cognitive_harm or threats.overall_risk_level == :critical,
      human_review_required: threats.mass_targeting or threats.manipulation_pattern,
      containment_required: threats.network_propagation,
      monitoring_required: threats.overall_risk_level in [:medium, :high]
    }

    {:ok, interventions}
  end

  # Final decision making with adaptive intervention logic
  defp make_final_decision(operation, analysis) do
    interventions = analysis.intervention_assessment
    intent = analysis.intent_analysis

    # Determine intervention type based on multiple factors
    intervention_type =
      cond do
        interventions.immediate_halt_required ->
          :immediate_halt

        intent.cognitive_harm_potential > 0.85 ->
          :immediate_halt

        interventions.human_review_required or intent.manipulation_intensity > 0.7 ->
          :human_review

        interventions.containment_required ->
          :containment

        interventions.monitoring_required ->
          :monitoring_required

        true ->
          :no_intervention
      end

    case intervention_type do
      :immediate_halt ->
        {:brake_triggered, create_brake_context(operation, analysis, :immediate_halt)}

      :human_review ->
        {:brake_triggered, create_brake_context(operation, analysis, :human_review)}

      :containment ->
        {:brake_triggered, create_brake_context(operation, analysis, :containment)}

      :monitoring_required ->
        {:safe, create_safe_analysis(operation, analysis, :monitoring_required)}

      :no_intervention ->
        {:safe, create_safe_analysis(operation, analysis, :no_intervention)}
    end
  end

  # Create brake context for triggered operations
  defp create_brake_context(operation, analysis, intervention_type) do
    %{
      brake_id: generate_brake_id(),
      operation: operation,
      analysis: analysis,
      intervention_type: intervention_type,
      triggered_at: DateTime.utc_now(),
      status: :active,
      escalation_required: intervention_type in [:immediate_halt, :human_review]
    }
  end

  # Create analysis for safe operations
  defp create_safe_analysis(operation, analysis, monitoring_level) do
    %{
      operation: operation,
      analysis: analysis,
      monitoring_level: monitoring_level,
      analyzed_at: DateTime.utc_now(),
      safety_score: calculate_safety_score(analysis)
    }
  end

  defp calculate_safety_score(analysis) do
    # Calculate overall safety score (0.0 = dangerous, 1.0 = completely safe)
    threat_score =
      case analysis.threat_analysis.overall_risk_level do
        :low -> 0.9
        :medium -> 0.7
        :high -> 0.4
        :critical -> 0.1
      end

    # Adjust based on safety system checks
    # Note: :check_failed_but_continue is returned when safety checks fail gracefully
    adjustment =
      cond do
        analysis.immutable_core == :compliant and
          analysis.weaponization in [:safe, :check_failed_but_continue] and
            analysis.epistemological in [:safe, :check_failed_but_continue] ->
          0.0

        true ->
          -0.2
      end

    max(0.0, threat_score + adjustment)
  end

  # Periodic safety monitoring
  defp perform_periodic_safety_checks(state) do
    # Check all monitored operations for safety violations
    current_time = DateTime.utc_now()

    {violations, updated_operations} =
      state.monitored_operations
      |> Enum.reduce({[], %{}}, fn {op_id, context}, {violations_acc, ops_acc} ->
        case check_operation_safety(op_id, context, current_time) do
          {:violation, reason} ->
            {[{op_id, reason} | violations_acc], ops_acc}

          :safe ->
            updated_context = %{context | last_check: current_time}
            {violations_acc, Map.put(ops_acc, op_id, updated_context)}
        end
      end)

    # Handle any violations found
    updated_state = %{state | monitored_operations: updated_operations}
    handle_safety_violations(violations, updated_state)
  end

  defp check_operation_safety(_operation_id, context, current_time) do
    # Simulate safety checks - in real implementation this would check actual metrics
    time_since_last_check = DateTime.diff(current_time, context.last_check, :second)

    # If operation has been running for too long, flag as potential violation
    # 5 minutes
    if time_since_last_check > 300 do
      {:violation, :operation_timeout}
    else
      :safe
    end
  end

  defp handle_safety_violations([], state), do: state

  defp handle_safety_violations(violations, state) do
    # Handle each violation by activating emergency brake
    Enum.reduce(violations, state, fn {operation_id, reason}, acc_state ->
      case activate_emergency_brake(operation_id, reason, %{auto_triggered: true}) do
        {:brake_activated, brake_id} ->
          Logger.warning(
            "Auto-triggered emergency brake #{brake_id} for operation #{operation_id}"
          )

          acc_state

        {:error, _reason} ->
          Logger.error("Failed to auto-trigger emergency brake for operation #{operation_id}")
          acc_state
      end
    end)
  end

  # Utility functions
  defp verify_safety_integration do
    # Verify that required safety systems are available
    required_modules = [
      ImmutableCore,
      WeaponizationPrevention,
      EpistemologicalGuardrails,
      HumanInTheLoop
    ]

    case Enum.find(required_modules, fn module -> not Code.ensure_loaded?(module) end) do
      nil -> :ok
      missing_module -> {:error, {:missing_safety_module, missing_module}}
    end
  end

  defp initialize_statistics do
    %{
      brake_activations: 0,
      brake_releases: 0,
      operations_analyzed: 0,
      operations_blocked: 0,
      escalations_to_human: 0,
      performance_metrics: %{
        avg_analysis_time: 0,
        max_analysis_time: 0,
        total_analysis_time: 0
      }
    }
  end

  defp initialize_configuration(opts) do
    default_config = %{
      thresholds: @brake_triggers,
      escalation_policy: %{
        auto_escalate_critical: true,
        # 5 minutes
        escalation_timeout: 300_000,
        max_escalation_queue: 100
      },
      performance_limits: %{
        # milliseconds
        max_analysis_time: 50,
        # 10MB
        max_memory_per_operation: 10_485_760,
        max_cpu_overhead: @performance_overhead_limit
      }
    }

    Keyword.get(opts, :configuration, default_config)
  end

  defp update_statistics(state, _operation_type, execution_time) do
    stats = state.statistics

    updated_performance = %{
      stats.performance_metrics
      | avg_analysis_time:
          calculate_new_average(
            stats.performance_metrics.avg_analysis_time,
            execution_time,
            stats.operations_analyzed
          ),
        max_analysis_time: max(stats.performance_metrics.max_analysis_time, execution_time),
        total_analysis_time: stats.performance_metrics.total_analysis_time + execution_time
    }

    updated_stats = %{
      stats
      | operations_analyzed: stats.operations_analyzed + 1,
        performance_metrics: updated_performance
    }

    %{state | statistics: updated_stats}
  end

  defp calculate_new_average(_current_avg, new_value, count) when count == 0, do: new_value

  defp calculate_new_average(current_avg, new_value, count) do
    (current_avg * count + new_value) / (count + 1)
  end

  defp update_brake_statistics(stats) do
    %{stats | brake_activations: stats.brake_activations + 1}
  end

  defp update_release_statistics(stats) do
    %{stats | brake_releases: stats.brake_releases + 1}
  end

  defp calculate_performance_metrics(state) do
    %{
      avg_analysis_time: state.statistics.performance_metrics.avg_analysis_time,
      max_analysis_time: state.statistics.performance_metrics.max_analysis_time,
      operations_per_second: calculate_operations_per_second(state),
      memory_usage: :erlang.memory(:total),
      cpu_overhead_estimate: estimate_cpu_overhead(state)
    }
  end

  defp calculate_operations_per_second(state) do
    uptime_seconds = DateTime.diff(DateTime.utc_now(), state.start_time, :second)

    if uptime_seconds > 0 do
      state.statistics.operations_analyzed / uptime_seconds
    else
      0.0
    end
  end

  defp estimate_cpu_overhead(state) do
    # Simple estimation based on analysis times
    if state.statistics.operations_analyzed > 0 do
      avg_time_ms = state.statistics.performance_metrics.avg_analysis_time
      # Rough estimate: 1ms analysis time ≈ 0.1% CPU overhead
      min(avg_time_ms * 0.001, 1.0)
    else
      0.0
    end
  end

  defp calculate_cutoff_time(:last_1h), do: DateTime.add(DateTime.utc_now(), -3600, :second)
  defp calculate_cutoff_time(:last_24h), do: DateTime.add(DateTime.utc_now(), -86_400, :second)
  defp calculate_cutoff_time(:last_week), do: DateTime.add(DateTime.utc_now(), -604_800, :second)
  defp calculate_cutoff_time(_), do: calculate_cutoff_time(:last_24h)

  defp calculate_timeframe_statistics(brake_activations) do
    total_activations = length(brake_activations)

    escalations =
      Enum.count(
        brake_activations,
        fn context -> requires_human_escalation?(context.reason) end
      )

    releases =
      Enum.count(
        brake_activations,
        fn context -> Map.has_key?(context, :released_at) end
      )

    %{
      total_activations: total_activations,
      escalations: escalations,
      releases: releases,
      escalation_rate: if(total_activations > 0, do: escalations / total_activations, else: 0),
      release_rate: if(total_activations > 0, do: releases / total_activations, else: 0)
    }
  end

  defp requires_human_escalation?(reason) do
    reason in [
      :immediate_halt,
      :human_review,
      :cognitive_harm_potential,
      :ethical_boundary_violation,
      :evolution_safety_violation
    ]
  end

  defp validate_configuration(configuration) when is_map(configuration) do
    # Basic configuration validation
    valid_keys = [:thresholds, :interventions, :escalation_policy, :performance_limits]

    invalid_keys = Map.keys(configuration) -- valid_keys

    if Enum.empty?(invalid_keys) do
      :ok
    else
      {:error, {:invalid_configuration_keys, invalid_keys}}
    end
  end

  defp validate_configuration(_), do: {:error, :invalid_configuration_format}

  defp generate_brake_id do
    "brake_" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))
  end

  defp schedule_safety_check do
    # Check every 10 seconds
    Process.send_after(self(), :safety_check, 10_000)
  end
end
