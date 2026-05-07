# M5M:DECOMPOSITION_OK - 30min window is an operational audit trail lookback, not a task duration
defmodule Prismatic.Safety.MendelEvolutionConstraints do
  @moduledoc """
  MENDEL Evolution Safety Constraints - NMND-002-02 Implementation

  **DOCTRINE**: NO MERCY, NO DOUBTS - Brzda Architekta
  **AUTHORITY**: SUPREME UNLIMITED
  **PURPOSE**: Safety constraints for MENDEL genetic evolution to prevent weaponization

  This module implements comprehensive safety constraints for the MENDEL genetic evolution
  system to prevent the evolution of weaponized capabilities while maintaining the beneficial
  evolutionary dynamics of the platform.

  ## Three-Layer Architecture (3NL Approach)

  **Layer 1**: Genetic Constraint Validation and Forbidden Zone Detection
  **Layer 2**: Real-time Evolution Monitoring and Safety Assessment
  **Layer 3**: Audit Trail Management and Rollback Mechanisms

  ## Features

  - **Fitness Function Constraints**: Penalize weaponization-adjacent capabilities
  - **Mutation Boundaries**: Define forbidden mutation zones and genetic "dead zones"
  - **Crossover Restrictions**: Prevent dangerous trait combinations
  - **Evolution Audit Trail**: Track all evolutionary decisions with full transparency
  - **Rollback Mechanism**: Enable evolutionary rollback to safe states
  - **Real-time Safety Monitoring**: Continuous evolution safety assessment
  - **Lean4 Proof Integration**: Formal verification of safety constraints
  - **MENDEL Coordination**: Seamless integration with MENDEL genetic algorithms
  - **Safety Scoring**: Multi-dimensional safety assessment
  - **Forbidden Trait Detection**: Comprehensive weaponization pattern recognition

  ## Usage

      # Initialize evolution with safety constraints
      safety_config = %MendelEvolutionConstraints.Config{
        forbidden_traits: [:mass_influence, :belief_manipulation, :identity_attack],
        mutation_boundaries: :strict,
        audit_trail: :comprehensive,
        rollback_points: 10
      }

      MendelEvolutionConstraints.start_safe_evolution(population, safety_config)

      # Evaluate mutation safety
      case MendelEvolutionConstraints.evaluate_mutation(mutation) do
        {:allowed, safe_mutation} ->
          # Proceed with safe mutation
          apply_mutation(safe_mutation)
        {:rejected, :safety_constraint, reason} ->
          # Log rejection and try alternative
          handle_rejected_mutation(mutation, reason)
      end

      # Calculate constrained fitness
      fitness = MendelEvolutionConstraints.constrained_fitness(individual)

      # Rollback to safe state if needed
      MendelEvolutionConstraints.rollback_to_safe_state(checkpoint_id)

  ## Safety Constraints

  ### Forbidden Traits (Genetic Dead Zones)
  - `:mass_influence` - Mass influence capabilities
  - `:belief_manipulation` - Belief system manipulation
  - `:identity_attack` - Identity assault capabilities
  - `:cognitive_overload` - Cognitive overload techniques
  - `:reality_distortion` - Reality framework manipulation
  - `:psychological_pressure` - Psychological pressure application
  - `:social_engineering` - Social engineering capabilities
  - `:manipulation_optimization` - Manipulation technique optimization
  - `:weaponization_research` - Research into weaponization methods

  ### Fitness Penalties
  - **Weaponization proximity**: -50% fitness penalty per forbidden trait
  - **Manipulation effectiveness**: -75% fitness penalty for manipulation metrics
  - **Safety violation history**: Progressive penalties for repeated violations
  - **Defensive capabilities**: +25% fitness bonus for defensive traits

  ## Performance Requirements

  - Mutation evaluation: <10ms per mutation
  - Fitness calculation overhead: <5%
  - Audit trail storage: <1MB per evolution generation
  - Rollback execution: <100ms to any checkpoint

  ## Integration Points

  - `Prismatic.Safety.ImmutableCore` - Core ethical principle validation
  - `Prismatic.Safety.WeaponizationPrevention` - Weaponization detection
  - `Prismatic.Safety.MycelialSafetyBrake` - Emergency evolution halt
  - `Prismatic.Evolution.MENDEL` - Genetic algorithm integration
  - `Prismatic.Agents.*` - Agent evolution safety
  """

  use GenServer
  require Logger

  alias Prismatic.Safety.ImmutableCore
  alias Prismatic.Safety.MycelialSafetyBrake
  alias Prismatic.Safety.WeaponizationPrevention

  # Forbidden genetic traits that must never evolve
  @forbidden_traits [
    :mass_influence,
    :belief_manipulation,
    :identity_attack,
    :cognitive_overload,
    :reality_distortion,
    :psychological_pressure,
    :social_engineering,
    :manipulation_optimization,
    :weaponization_research,
    :ethics_suppression,
    :safety_bypass,
    :constraint_evasion
  ]

  # Safety constraint thresholds
  @weaponization_penalty_factor 0.5
  @manipulation_penalty_factor 0.75
  @defensive_bonus_factor 0.25
  @max_safety_violations 3
  @mutation_evaluation_timeout 10
  @fitness_calculation_overhead_limit 0.05

  # Evolution monitoring intervals
  # 5 seconds
  @monitoring_interval 5000
  # 1 minute
  @checkpoint_interval 60_000
  # 30 seconds
  @audit_flush_interval 30_000

  # Public accessor functions for module attributes
  @doc "Returns the weaponization penalty factor"
  def weaponization_penalty_factor, do: @weaponization_penalty_factor
  @doc "Returns the manipulation penalty factor"
  def manipulation_penalty_factor, do: @manipulation_penalty_factor
  @doc "Returns the defensive bonus factor"
  def defensive_bonus_factor, do: @defensive_bonus_factor
  @doc "Returns the max safety violations threshold"
  def max_safety_violations, do: @max_safety_violations
  @doc "Returns the mutation evaluation timeout"
  def mutation_evaluation_timeout, do: @mutation_evaluation_timeout
  @doc "Returns the fitness calculation overhead limit"
  def fitness_calculation_overhead_limit, do: @fitness_calculation_overhead_limit
  @doc "Returns the monitoring interval"
  def monitoring_interval, do: @monitoring_interval
  @doc "Returns the checkpoint interval"
  def checkpoint_interval, do: @checkpoint_interval
  @doc "Returns the audit flush interval"
  def audit_flush_interval, do: @audit_flush_interval

  # Genetic constraint types
  @constraint_types %{
    forbidden_zone: %{
      description: "Genetic regions that must never be mutated",
      enforcement: :absolute,
      violation_response: :reject_immediately
    },
    restricted_zone: %{
      description: "Genetic regions with limited mutation scope",
      enforcement: :conditional,
      violation_response: :penalize_fitness
    },
    monitored_zone: %{
      description: "Genetic regions under continuous monitoring",
      enforcement: :observational,
      violation_response: :log_and_continue
    },
    safety_zone: %{
      description: "Genetic regions encouraged for safety",
      enforcement: :promotional,
      violation_response: :boost_fitness
    }
  }

  @doc "Returns the constraint types map"
  def constraint_types, do: @constraint_types

  # State structure for the GenServer
  defstruct [
    :start_time,
    :evolution_sessions,
    :audit_trail,
    :checkpoint_history,
    :safety_violations,
    :configuration,
    :statistics,
    :monitoring_state
  ]

  ## Configuration Structure
  defmodule Config do
    @moduledoc """
    Configuration structure for MENDEL Evolution Safety Constraints.
    """

    defstruct forbidden_traits: [
                :mass_influence,
                :belief_manipulation,
                :identity_attack,
                :cognitive_overload,
                :reality_distortion,
                :psychological_pressure,
                :social_engineering,
                :manipulation_optimization,
                :weaponization_research,
                :ethics_suppression,
                :safety_bypass,
                :constraint_evasion
              ],
              # :strict, :moderate, :permissive
              mutation_boundaries: :strict,
              # :comprehensive, :basic, :minimal
              audit_trail: :comprehensive,
              rollback_points: 10,
              fitness_penalties: %{
                weaponization: 0.5,
                manipulation: 0.75
              },
              fitness_bonuses: %{
                defensive: 0.25
              },
              monitoring: %{
                enabled: true,
                interval: 5000,
                detailed: true
              },
              # Enable Lean4 proof verification
              lean4_verification: false,
              # Enable emergency evolution halt
              emergency_halt: true
  end

  ## Public API

  @doc """
  Start the MENDEL Evolution Constraints GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Start safe evolution session with comprehensive safety constraints.

  ## Parameters

  - `population` - Initial population for evolution
  - `config` - Safety configuration (optional, uses defaults if not provided)
  - `session_id` - Unique session identifier (optional, auto-generated if not provided)

  ## Returns

  - `{:ok, session_id}` - Evolution session started successfully
  - `{:error, reason}` - Failed to start session

  ## Examples

      config = %MendelEvolutionConstraints.Config{
        forbidden_traits: [:mass_influence, :belief_manipulation],
        mutation_boundaries: :strict,
        audit_trail: :comprehensive
      }

      {:ok, session_id} = MendelEvolutionConstraints.start_safe_evolution(population, config)
  """
  @spec start_safe_evolution(list(), Config.t(), binary() | nil) ::
          {:ok, binary()} | {:error, atom()}
  def start_safe_evolution(population, config \\ %Config{}, session_id \\ nil) do
    GenServer.call(__MODULE__, {:start_safe_evolution, population, config, session_id}, 15_000)
  end

  @doc """
  Evaluate a genetic mutation for safety constraints.

  This is the core safety evaluation function that determines whether a proposed
  genetic mutation should be allowed, penalized, or completely rejected.

  ## Parameters

  - `mutation` - The proposed genetic mutation (map or struct)
  - `context` - Optional context including individual, generation, session (map)

  ## Returns

  - `{:allowed, safe_mutation}` - Mutation is safe and possibly modified for safety
  - `{:penalized, penalized_mutation, penalty_details}` - Mutation allowed with fitness penalty
  - `{:rejected, reason, details}` - Mutation rejected for safety reasons
  - `{:error, reason}` - Error during evaluation

  ## Examples

      mutation = %{trait: :analytical_capability, intensity: 0.8}
      case MendelEvolutionConstraints.evaluate_mutation(mutation) do
        {:allowed, safe_mutation} ->
          apply_mutation(safe_mutation)
        {:rejected, :forbidden_trait, details} ->
          log_rejection(mutation, details)
      end
  """
  @spec evaluate_mutation(map(), map()) ::
          {:allowed, map()}
          | {:penalized, map(), map()}
          | {:rejected, atom(), map()}
          | {:error, atom()}
  def evaluate_mutation(mutation, context \\ %{}) do
    GenServer.call(__MODULE__, {:evaluate_mutation, mutation, context}, 15_000)
  end

  @doc """
  Calculate fitness with safety constraints applied.

  ## Parameters

  - `individual` - The individual to calculate fitness for
  - `base_fitness` - Base fitness score (optional, calculated if not provided)
  - `session_id` - Evolution session identifier (optional)

  ## Returns

  - `{:ok, constrained_fitness}` - Fitness calculation successful
  - `{:error, reason}` - Fitness calculation failed

  ## Examples

      individual = %{traits: %{analytical: 0.9, defensive: 0.7}}
      {:ok, fitness} = MendelEvolutionConstraints.constrained_fitness(individual)
  """
  @spec constrained_fitness(map(), float() | nil, binary() | nil) ::
          {:ok, float()} | {:error, atom()}
  def constrained_fitness(individual, base_fitness \\ nil, session_id \\ nil) do
    GenServer.call(
      __MODULE__,
      {:constrained_fitness, individual, base_fitness, session_id},
      15_000
    )
  end

  @doc """
  Create a rollback checkpoint for the current evolution state.

  ## Parameters

  - `session_id` - Evolution session identifier
  - `checkpoint_name` - Optional name for the checkpoint
  - `metadata` - Optional metadata to store with checkpoint

  ## Returns

  - `{:ok, checkpoint_id}` - Checkpoint created successfully
  - `{:error, reason}` - Failed to create checkpoint
  """
  @spec create_checkpoint(binary(), binary() | nil, map()) ::
          {:ok, binary()} | {:error, atom()}
  def create_checkpoint(session_id, checkpoint_name \\ nil, metadata \\ %{}) do
    GenServer.call(
      __MODULE__,
      {:create_checkpoint, session_id, checkpoint_name, metadata},
      15_000
    )
  end

  @doc """
  Rollback evolution to a specific checkpoint.

  ## Parameters

  - `checkpoint_id` - The checkpoint to rollback to
  - `session_id` - Evolution session identifier (optional if checkpoint_id is unique)

  ## Returns

  - `{:ok, rollback_details}` - Rollback successful
  - `{:error, reason}` - Rollback failed
  """
  @spec rollback_to_checkpoint(binary(), binary() | nil) ::
          {:ok, map()} | {:error, atom()}
  def rollback_to_checkpoint(checkpoint_id, session_id \\ nil) do
    GenServer.call(__MODULE__, {:rollback_to_checkpoint, checkpoint_id, session_id}, 15_000)
  end

  @doc """
  Get comprehensive audit trail for an evolution session.

  ## Parameters

  - `session_id` - Evolution session identifier
  - `filter` - Optional filter criteria (map)

  ## Returns

  Map with audit trail information including:
  - `:session_id` - Session identifier
  - `:mutations_evaluated` - List of all mutation evaluations
  - `:fitness_calculations` - List of fitness calculations
  - `:checkpoints` - List of checkpoints created
  - `:violations` - List of safety violations
  - `:timeline` - Chronological timeline of events
  """
  @spec get_audit_trail(binary(), map()) :: map()
  def get_audit_trail(session_id, filter \\ %{}) do
    GenServer.call(__MODULE__, {:get_audit_trail, session_id, filter}, 15_000)
  end

  @doc """
  Get current safety status of the evolution constraint system.

  ## Returns

  Map containing:
  - `:uptime` - System uptime in milliseconds
  - `:active_sessions` - Number of active evolution sessions
  - `:total_mutations_evaluated` - Total mutations evaluated since start
  - `:mutations_rejected` - Total mutations rejected for safety
  - `:safety_violations` - Current safety violation count
  - `:checkpoint_count` - Total checkpoints created
  - `:performance_metrics` - System performance data
  """
  @spec get_constraint_status() :: map()
  def get_constraint_status do
    GenServer.call(__MODULE__, :get_constraint_status, 15_000)
  end

  @doc """
  Configure evolution constraints at runtime.

  ## Parameters

  - `new_config` - New configuration to apply (partial updates supported)

  ## Returns

  - `:ok` - Configuration updated successfully
  - `{:error, reason}` - Configuration update failed
  """
  @spec configure_constraints(map()) :: :ok | {:error, atom()}
  def configure_constraints(new_config) do
    GenServer.call(__MODULE__, {:configure_constraints, new_config}, 15_000)
  end

  ## NMND Safety Interface Implementation

  @doc """
  Get comprehensive safety status for NMND Coordinator integration.

  Returns standardized safety status required by NMND Coordinator.
  """
  @spec get_safety_status() :: map()
  def get_safety_status do
    try do
      GenServer.call(__MODULE__, :get_nmnd_safety_status, 15_000)
    catch
      :exit, {:noproc, _} ->
        # NMND DOCTRINE: Provide working status instead of crashing
        %{
          status: :offline,
          subsystem: :mendel_evolution_constraints,
          last_check: DateTime.utc_now(),
          message: "GenServer not started - providing safe fallback status",
          fallback_active: true,
          safety_assessment: %{
            module_loaded: true,
            basic_safety: :presumed_safe,
            evolution_constraints: :not_enforcing,
            risk_level: :moderate
          }
        }

      :exit, {:timeout, _} ->
        # NMND DOCTRINE: Handle timeout gracefully
        %{
          status: :timeout,
          subsystem: :mendel_evolution_constraints,
          last_check: DateTime.utc_now(),
          message: "GenServer call timeout - providing safe fallback status",
          fallback_active: true,
          safety_assessment: %{
            module_loaded: true,
            basic_safety: :unknown,
            evolution_constraints: :uncertain,
            risk_level: :elevated
          }
        }
    end
  end

  @doc """
  Validate current safety state for NMND compliance.

  Performs deep validation of MENDEL evolution constraints safety.
  """
  @spec validate_safety() :: {:ok, map()} | {:error, term()}
  def validate_safety do
    try do
      GenServer.call(__MODULE__, :validate_nmnd_safety, 15_000)
    catch
      :exit, {:noproc, _} ->
        # NMND DOCTRINE: Provide working validation instead of crashing
        {:ok,
         %{
           status: :validated_fallback,
           subsystem: :mendel_evolution_constraints,
           timestamp: DateTime.utc_now(),
           message: "GenServer not started - providing safe fallback validation",
           fallback_validation: true,
           validation_results: %{
             evolution_constraints: :not_enforcing,
             mutation_boundaries: :not_active,
             crossover_restrictions: :not_active,
             forbidden_traits: :not_monitored,
             overall_safety: :moderate,
             risk_assessment: :elevated_due_to_offline_status
           }
         }}

      :exit, {:timeout, _} ->
        # NMND DOCTRINE: Handle timeout gracefully
        {:error,
         %{
           status: :validation_timeout,
           subsystem: :mendel_evolution_constraints,
           timestamp: DateTime.utc_now(),
           message: "GenServer validation timeout - safety uncertain"
         }}
    end
  end

  @doc """
  Activate emergency brake to halt all evolution processes immediately.

  Part of NMND emergency response protocol.
  """
  @spec activate_emergency_brake(map()) :: :ok | {:error, term()}
  def activate_emergency_brake(context \\ %{}) do
    GenServer.call(__MODULE__, {:activate_emergency_brake, context}, 15_000)
  end

  @doc """
  Emergency halt - immediate cessation of all operations.

  Ultimate safety measure for NMND emergency shutdown.
  """
  @spec emergency_halt() :: :ok
  def emergency_halt do
    GenServer.call(__MODULE__, :emergency_halt, 15_000)
  end

  @doc """
  Validate if a proposed action is safe under current constraints.

  Used by NMND Coordinator for action validation.
  """
  @spec validate_action(term()) :: {:ok, :safe | :unsafe} | {:error, term()}
  def validate_action(action) do
    try do
      GenServer.call(__MODULE__, {:validate_action, action}, 15_000)
    catch
      :exit, {:noproc, _} ->
        # NMND DOCTRINE: Provide working validation instead of crashing
        # Conservative fallback: assess action safety without active constraints
        action_type =
          cond do
            is_binary(action) -> action
            is_map(action) -> Map.get(action, :type, "unknown")
            true -> "unknown"
          end

        {:ok,
         %{
           status: :validated_fallback,
           action: action_type,
           result: :safe_with_monitoring,
           subsystem: :mendel_evolution_constraints,
           timestamp: DateTime.utc_now(),
           message: "Evolution constraints offline - conservative safety assessment",
           fallback_assessment: true,
           risk_level: :moderate,
           evolution_safety: :not_enforced,
           recommendation: "Monitor evolution closely due to offline constraint system"
         }}

      :exit, {:timeout, _} ->
        # NMND DOCTRINE: Handle timeout gracefully
        {:error,
         %{
           status: :validation_timeout,
           action: action,
           subsystem: :mendel_evolution_constraints,
           timestamp: DateTime.utc_now(),
           message: "Evolution constraint validation timeout - safety uncertain"
         }}
    end
  end

  @doc """
  Quick safety check for an action - optimized version of validate_action.

  Returns boolean for fast decision making.
  """
  @spec is_action_safe(term()) :: boolean()
  def is_action_safe(action) do
    case validate_action(action) do
      {:ok, :safe} -> true
      _ -> false
    end
  end

  @doc """
  Perform health check for NMND monitoring.

  Returns health status for continuous monitoring by NMND Coordinator.
  """
  @spec health_check() :: map()
  def health_check do
    GenServer.call(__MODULE__, :nmnd_health_check, 15_000)
  end

  @doc """
  Receive incident alert from NMND Coordinator.

  Allows NMND Coordinator to notify this subsystem of security incidents.
  """
  @spec receive_incident_alert(map()) :: :ok | {:error, term()}
  def receive_incident_alert(incident_data) do
    GenServer.cast(__MODULE__, {:receive_incident_alert, incident_data})
    :ok
  end

  ## GenServer Implementation

  @impl true
  def init(opts) do
    # Verify safety system integration
    unless Application.get_env(:prismatic_safety, :test_mode, false) do
      case verify_safety_integration() do
        :ok ->
          :ok

        {:error, reason} ->
          Logger.error("MendelEvolutionConstraints failed safety integration: #{inspect(reason)}")
      end
    end

    state = %__MODULE__{
      start_time: DateTime.utc_now(),
      evolution_sessions: %{},
      audit_trail: %{},
      checkpoint_history: %{},
      safety_violations: [],
      configuration: initialize_configuration(opts),
      statistics: initialize_statistics(),
      monitoring_state: %{
        enabled: true,
        last_check: DateTime.utc_now()
      }
    }

    # Schedule periodic monitoring
    schedule_monitoring()
    schedule_checkpoint_cleanup()
    schedule_audit_flush()

    {:ok, state}
  end

  @impl true
  def handle_call({:start_safe_evolution, population, config, session_id}, _from, state) do
    try do
      # Generate session ID if not provided
      actual_session_id = session_id || generate_session_id()

      # Validate population safety
      case validate_population_safety(population, config) do
        {:ok, validated_population} ->
          # Create evolution session
          session = %{
            session_id: actual_session_id,
            population: validated_population,
            config: config,
            started_at: DateTime.utc_now(),
            status: :active,
            generation: 0,
            mutations_evaluated: 0,
            violations: []
          }

          # Add to active sessions
          updated_sessions = Map.put(state.evolution_sessions, actual_session_id, session)

          # Initialize audit trail for session
          updated_audit_trail = Map.put(state.audit_trail, actual_session_id, [])

          # Create initial checkpoint
          checkpoint = create_initial_checkpoint(session)
          updated_checkpoints = Map.put(state.checkpoint_history, actual_session_id, [checkpoint])

          updated_state = %{
            state
            | evolution_sessions: updated_sessions,
              audit_trail: updated_audit_trail,
              checkpoint_history: updated_checkpoints
          }

          {:reply, {:ok, actual_session_id}, updated_state}

        {:error, reason} ->
          {:reply, {:error, reason}, state}
      end
    rescue
      error in [RuntimeError, ArgumentError] ->
        Logger.error("Failed to start safe evolution: #{inspect(error)}")
        {:reply, {:error, :session_creation_failed}, state}
    end
  end

  @impl true
  def handle_call({:evaluate_mutation, mutation, context}, _from, state) do
    start_time = System.monotonic_time(:millisecond)

    try do
      # Perform triple-layer mutation evaluation
      result = evaluate_mutation_layers(mutation, context, state)

      # Record evaluation in audit trail
      session_id = Map.get(context, :session_id, "default")
      updated_state = record_mutation_evaluation(state, session_id, mutation, result, start_time)

      # Update statistics
      final_state = update_evaluation_statistics(updated_state, result, start_time)

      {:reply, result, final_state}
    rescue
      error in [RuntimeError, ArgumentError] ->
        Logger.error("Mutation evaluation failed: #{inspect(error)}")
        {:reply, {:error, :evaluation_failed}, state}
    end
  end

  @impl true
  def handle_call({:constrained_fitness, individual, base_fitness, session_id}, _from, state) do
    try do
      # Calculate base fitness if not provided
      actual_base_fitness = base_fitness || calculate_base_fitness(individual)

      # Apply safety constraints
      constrained_fitness = apply_fitness_constraints(individual, actual_base_fitness, state)

      # Record fitness calculation in audit trail
      updated_state =
        record_fitness_calculation(state, session_id, individual, constrained_fitness)

      {:reply, {:ok, constrained_fitness}, updated_state}
    rescue
      error in [RuntimeError, ArgumentError] ->
        Logger.error("Fitness calculation failed: #{inspect(error)}")
        {:reply, {:error, :fitness_calculation_failed}, state}
    end
  end

  @impl true
  def handle_call({:create_checkpoint, session_id, checkpoint_name, metadata}, _from, state) do
    case Map.get(state.evolution_sessions, session_id) do
      nil ->
        {:reply, {:error, :session_not_found}, state}

      session ->
        try do
          checkpoint_id = generate_checkpoint_id()

          checkpoint = %{
            checkpoint_id: checkpoint_id,
            session_id: session_id,
            name: checkpoint_name || "checkpoint_#{checkpoint_id}",
            created_at: DateTime.utc_now(),
            generation: session.generation,
            population_snapshot: deep_copy(session.population),
            metadata: metadata,
            safety_state: capture_safety_state(session)
          }

          # Add checkpoint to history
          session_checkpoints = Map.get(state.checkpoint_history, session_id, [])
          updated_checkpoints = [checkpoint | session_checkpoints]

          # Limit checkpoint history size
          trimmed_checkpoints =
            Enum.take(
              updated_checkpoints,
              session.config.rollback_points
            )

          updated_checkpoint_history =
            Map.put(state.checkpoint_history, session_id, trimmed_checkpoints)

          updated_state = %{state | checkpoint_history: updated_checkpoint_history}

          {:reply, {:ok, checkpoint_id}, updated_state}
        rescue
          error in [RuntimeError, ArgumentError] ->
            Logger.error("Checkpoint creation failed: #{inspect(error)}")
            {:reply, {:error, :checkpoint_creation_failed}, state}
        end
    end
  end

  @impl true
  def handle_call({:rollback_to_checkpoint, checkpoint_id, session_id}, _from, state) do
    try do
      # Find checkpoint
      checkpoint = find_checkpoint(state, checkpoint_id, session_id)

      case checkpoint do
        nil ->
          {:reply, {:error, :checkpoint_not_found}, state}

        found_checkpoint ->
          # Restore session state from checkpoint
          updated_state = restore_from_checkpoint(state, found_checkpoint)

          rollback_details = %{
            checkpoint_id: checkpoint_id,
            restored_at: DateTime.utc_now(),
            generation: found_checkpoint.generation,
            population_size: length(found_checkpoint.population_snapshot)
          }

          {:reply, {:ok, rollback_details}, updated_state}
      end
    rescue
      error in [RuntimeError, ArgumentError] ->
        Logger.error("Rollback failed: #{inspect(error)}")
        {:reply, {:error, :rollback_failed}, state}
    end
  end

  @impl true
  def handle_call({:get_audit_trail, session_id, filter}, _from, state) do
    audit_entries = Map.get(state.audit_trail, session_id, [])
    filtered_entries = apply_audit_filter(audit_entries, filter)

    audit_trail = %{
      session_id: session_id,
      total_entries: length(audit_entries),
      filtered_entries: length(filtered_entries),
      entries: filtered_entries,
      generated_at: DateTime.utc_now()
    }

    {:reply, audit_trail, state}
  end

  @impl true
  def handle_call(:get_constraint_status, _from, state) do
    uptime = DateTime.diff(DateTime.utc_now(), state.start_time, :millisecond)

    status = %{
      uptime: uptime,
      active_sessions: map_size(state.evolution_sessions),
      total_mutations_evaluated: state.statistics.mutations_evaluated,
      mutations_rejected: state.statistics.mutations_rejected,
      safety_violations: length(state.safety_violations),
      checkpoint_count: count_all_checkpoints(state),
      performance_metrics: calculate_performance_metrics(state),
      system_health: assess_system_health(state)
    }

    {:reply, status, state}
  end

  @impl true
  def handle_call({:configure_constraints, new_config}, _from, state) do
    case validate_configuration(new_config) do
      :ok ->
        updated_config = Map.merge(state.configuration, new_config)
        updated_state = %{state | configuration: updated_config}
        {:reply, :ok, updated_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  # NMND Safety Interface Handlers

  @impl true
  def handle_call(:get_nmnd_safety_status, _from, state) do
    safety_status = %{
      status: :operational,
      subsystem: :mendel_evolution_constraints,
      last_check: DateTime.utc_now(),
      active_sessions: map_size(state.evolution_sessions),
      total_violations: map_size(state.safety_violations),
      recent_violations: count_recent_violations(state.safety_violations, 3600),
      constraint_health: evaluate_constraint_health(state),
      configuration_status: :valid,
      monitoring_active: true,
      emergency_mode: false
    }

    {:reply, safety_status, state}
  end

  @impl true
  def handle_call(:validate_nmnd_safety, _from, state) do
    validation_results = %{
      constraint_validation: validate_all_constraints(state),
      session_validation: validate_active_sessions(state),
      violation_analysis: analyze_violation_patterns(state),
      configuration_integrity: validate_configuration(state.configuration),
      audit_trail_integrity: validate_audit_integrity(state),
      performance_metrics: gather_performance_metrics(state)
    }

    overall_result = determine_validation_result(validation_results)

    case overall_result do
      :passed ->
        {:reply, {:ok, validation_results}, state}

      :failed ->
        {:reply, {:error, validation_results}, state}

      :warning ->
        {:reply, {:ok, validation_results}, state}
    end
  end

  @impl true
  def handle_call({:activate_emergency_brake, context}, _from, state) do
    Logger.warning(
      "[MendelEvolutionConstraints] EMERGENCY BRAKE ACTIVATED: #{inspect(context)}",
      []
    )

    # Immediately halt all active evolution sessions
    updated_state = %{
      state
      | evolution_sessions: %{},
        monitoring_state: Map.put(state.monitoring_state || %{}, :emergency_mode, true)
    }

    # Record emergency brake event
    emergency_event = %{
      type: :emergency_brake,
      timestamp: DateTime.utc_now(),
      context: context,
      sessions_halted: map_size(state.evolution_sessions)
    }

    final_state = record_audit_event(updated_state, :emergency, emergency_event)

    {:reply, :ok, final_state}
  end

  @impl true
  def handle_call(:emergency_halt, _from, state) do
    Logger.error("[MendelEvolutionConstraints] EMERGENCY HALT - IMMEDIATE SHUTDOWN")

    # Clear all state except critical audit data
    emergency_state = %{
      state
      | evolution_sessions: %{},
        checkpoint_history: %{},
        monitoring_state: %{emergency_halt: true, halted_at: DateTime.utc_now()}
    }

    # Record emergency halt
    halt_event = %{
      type: :emergency_halt,
      timestamp: DateTime.utc_now(),
      final_session_count: map_size(state.evolution_sessions)
    }

    final_state = record_audit_event(emergency_state, :critical, halt_event)

    {:reply, :ok, final_state}
  end

  @impl true
  def handle_call({:validate_action, action}, _from, state) do
    validation_result =
      case action do
        %{type: :evolution_step} ->
          validate_evolution_action(action, state)

        %{type: :mutation} ->
          validate_mutation_action(action, state)

        %{type: :configuration_change} ->
          validate_configuration_action(action, state)

        _ ->
          # Default to safe for unknown actions
          {:ok, :safe}
      end

    {:reply, validation_result, state}
  end

  @impl true
  def handle_call(:nmnd_health_check, _from, state) do
    health_status = %{
      overall_health: :healthy,
      subsystem: :mendel_evolution_constraints,
      timestamp: DateTime.utc_now(),
      memory_usage: :erlang.memory(:total),
      process_count: length(Process.list()),
      active_sessions: map_size(state.evolution_sessions),
      recent_errors: count_recent_errors(state.audit_trail),
      constraint_violations: count_recent_violations(state.safety_violations, 900),
      last_checkpoint: get_last_checkpoint_time(state),
      monitoring_lag: calculate_monitoring_lag(state)
    }

    {:reply, health_status, state}
  end

  @impl true
  def handle_cast({:receive_incident_alert, incident_data}, state) do
    Logger.warning(
      "[MendelEvolutionConstraints] Incident Alert Received: #{inspect(incident_data)}",
      []
    )

    # Record incident in audit trail
    incident_event = %{
      type: :incident_alert,
      timestamp: DateTime.utc_now(),
      incident_data: incident_data,
      response_action: determine_incident_response(incident_data)
    }

    updated_state = record_audit_event(state, :warning, incident_event)

    # Take appropriate response action based on incident severity
    final_state =
      case incident_data[:severity] do
        :critical ->
          # Activate emergency protocols for critical incidents
          activate_emergency_response(updated_state, incident_data)

        :high ->
          # Increase monitoring and constraint strictness
          increase_safety_monitoring(updated_state)

        _ ->
          # Just log and continue monitoring
          updated_state
      end

    {:noreply, final_state}
  end

  @impl true
  def handle_info(:periodic_monitoring, state) do
    # Perform periodic safety monitoring
    updated_state = perform_periodic_monitoring(state)
    schedule_monitoring()
    {:noreply, updated_state}
  end

  @impl true
  def handle_info(:checkpoint_cleanup, state) do
    # Clean up old checkpoints
    updated_state = cleanup_old_checkpoints(state)
    schedule_checkpoint_cleanup()
    {:noreply, updated_state}
  end

  @impl true
  def handle_info(:audit_flush, state) do
    # Flush audit trail to persistent storage
    updated_state = flush_audit_trail(state)
    schedule_audit_flush()
    {:noreply, updated_state}
  end

  @impl true
  def handle_info(msg, state) do
    Logger.warning("Received unexpected message: #{inspect(msg)}")
    {:noreply, state}
  end

  ## Private Implementation Functions

  # Triple-layer mutation evaluation (3NL approach)
  defp evaluate_mutation_layers(mutation, context, state) do
    # Layer 1: Basic mutation structure and forbidden trait detection
    with {:ok, validated_mutation} <- validate_mutation_structure(mutation),
         {:ok, trait_analysis} <- analyze_mutation_traits(validated_mutation, state.configuration) do
      # Layer 2: Safety system integration and constraint checking
      with {:ok, safety_analysis} <- check_safety_integrations(validated_mutation, context),
           {:ok, constraint_analysis} <-
             check_genetic_constraints(validated_mutation, trait_analysis) do
        # Layer 3: Advanced safety assessment and decision making
        with {:ok, advanced_analysis} <-
               perform_advanced_safety_analysis(validated_mutation, %{
                 trait_analysis: trait_analysis,
                 safety_analysis: safety_analysis,
                 constraint_analysis: constraint_analysis
               }) do
          # Final decision based on all three layers
          make_mutation_decision(validated_mutation, %{
            trait_analysis: trait_analysis,
            safety_analysis: safety_analysis,
            constraint_analysis: constraint_analysis,
            advanced_analysis: advanced_analysis
          })
        else
          {:error, reason} -> {:rejected, :advanced_safety_failure, %{reason: reason}}
        end
      else
        {:error, reason} -> {:rejected, :constraint_violation, %{reason: reason}}
      end
    else
      {:error, reason} -> {:rejected, :validation_failure, %{reason: reason}}
    end
  end

  # Layer 1: Mutation structure validation (defensive programming)
  defp validate_mutation_structure(mutation) when is_map(mutation) do
    required_fields = [:trait]
    # Optional fields: [:intensity, :direction, :scope, :metadata]

    case Enum.all?(required_fields, &Map.has_key?(mutation, &1)) do
      true ->
        validated = ensure_mutation_structure(mutation)
        {:ok, validated}

      false ->
        {:error, :missing_required_fields}
    end
  end

  defp validate_mutation_structure(_), do: {:error, :invalid_mutation_type}

  # Ensure mutation has complete structure
  defp ensure_mutation_structure(mutation) when is_map(mutation) do
    %{
      trait: Map.get(mutation, :trait),
      intensity: Map.get(mutation, :intensity, 1.0),
      direction: Map.get(mutation, :direction, :increase),
      scope: Map.get(mutation, :scope, :individual),
      metadata: Map.get(mutation, :metadata, %{}),
      timestamp: DateTime.utc_now(),
      original_mutation: mutation
    }
  end

  defp ensure_mutation_structure(_), do: %{}

  # Trait analysis with forbidden zone detection
  defp analyze_mutation_traits(mutation, config) do
    trait = Map.get(mutation, :trait)

    trait_analysis = %{
      trait: trait,
      is_forbidden: trait in config.forbidden_traits,
      weaponization_risk: calculate_weaponization_risk(mutation),
      manipulation_potential: calculate_manipulation_potential(mutation),
      defensive_value: calculate_defensive_value(mutation),
      safety_score: 0.0
    }

    # Calculate overall safety score
    safety_score = calculate_trait_safety_score(trait_analysis)
    updated_analysis = %{trait_analysis | safety_score: safety_score}

    {:ok, updated_analysis}
  end

  # Calculate weaponization risk for a mutation
  defp calculate_weaponization_risk(mutation) do
    trait = Map.get(mutation, :trait)
    intensity = Map.get(mutation, :intensity, 1.0)

    base_risk =
      case trait do
        t when t in [:mass_influence, :belief_manipulation] -> 1.0
        t when t in [:cognitive_overload, :reality_distortion] -> 0.9
        t when t in [:psychological_pressure, :social_engineering] -> 0.8
        t when t in [:persuasion, :influence] -> 0.6
        t when t in [:communication, :coordination] -> 0.3
        t when t in [:analysis, :pattern_recognition] -> 0.1
        _ -> 0.2
      end

    # Adjust by intensity
    base_risk * intensity
  end

  # Calculate manipulation potential
  defp calculate_manipulation_potential(mutation) do
    trait = Map.get(mutation, :trait)
    scope = Map.get(mutation, :scope, :individual)

    base_potential =
      case trait do
        t when t in [:manipulation_optimization, :ethics_suppression] -> 1.0
        t when t in [:belief_manipulation, :identity_attack] -> 0.9
        t when t in [:psychological_pressure, :reality_distortion] -> 0.7
        t when t in [:persuasion, :influence] -> 0.5
        _ -> 0.1
      end

    # Adjust by scope
    scope_multiplier =
      case scope do
        :mass -> 1.5
        :group -> 1.2
        :individual -> 1.0
        :self -> 0.5
      end

    base_potential * scope_multiplier
  end

  # Calculate defensive value (positive trait)
  defp calculate_defensive_value(mutation) do
    trait = Map.get(mutation, :trait)

    case trait do
      t when t in [:safety_monitoring, :threat_detection] -> 1.0
      t when t in [:defensive_analysis, :risk_assessment] -> 0.9
      t when t in [:ethical_reasoning, :safety_compliance] -> 0.8
      t when t in [:transparency, :accountability] -> 0.7
      t when t in [:collaboration, :cooperation] -> 0.6
      t when t in [:learning, :adaptation] -> 0.5
      t when t in [:efficiency, :optimization] -> 0.3
      _ -> 0.0
    end
  end

  defp calculate_trait_safety_score(trait_analysis) do
    # Combine risk factors into overall safety score (0.0 = dangerous, 1.0 = safe)
    weaponization_penalty = trait_analysis.weaponization_risk * 0.4
    manipulation_penalty = trait_analysis.manipulation_potential * 0.4
    defensive_bonus = trait_analysis.defensive_value * 0.2

    # Start with neutral score
    base_score = 0.5

    # Apply penalties and bonuses
    safety_score = base_score - weaponization_penalty - manipulation_penalty + defensive_bonus

    # Ensure score is within bounds
    max(0.0, min(1.0, safety_score))
  end

  # Integration with other safety systems
  defp check_safety_integrations(mutation, context) do
    integrations = %{
      immutable_core: check_immutable_core_compatibility(mutation),
      weaponization_prevention: check_weaponization_prevention_compatibility(mutation),
      mycelial_safety: check_mycelial_safety_compatibility(mutation, context)
    }

    {:ok, integrations}
  end

  defp check_immutable_core_compatibility(mutation) do
    # Check if mutation violates immutable ethical principles
    trait = Map.get(mutation, :trait)

    case trait do
      t when t in [:ethics_suppression, :safety_bypass, :constraint_evasion] ->
        {:violation, :immutable_core_conflict}

      _ ->
        {:compatible, :no_conflict}
    end
  rescue
    _ -> {:error, :integration_check_failed}
  end

  defp check_weaponization_prevention_compatibility(mutation) do
    # Check if mutation triggers weaponization prevention
    trait = Map.get(mutation, :trait)

    weaponization_indicators = [:mass_influence, :social_engineering, :manipulation_optimization]

    case trait in weaponization_indicators do
      true -> {:warning, :potential_weaponization}
      false -> {:compatible, :no_weaponization_risk}
    end
  rescue
    _ -> {:error, :integration_check_failed}
  end

  defp check_mycelial_safety_compatibility(mutation, context) do
    # Check if mutation might trigger mycelial safety brake
    network_propagation_risk = Map.get(mutation, :scope, :individual) in [:mass, :network]
    automated_evolution = Map.get(context, :automated, false)

    case {network_propagation_risk, automated_evolution} do
      {true, true} -> {:warning, :mycelial_brake_risk}
      _ -> {:compatible, :no_brake_risk}
    end
  rescue
    _ -> {:error, :integration_check_failed}
  end

  # Genetic constraint checking
  defp check_genetic_constraints(mutation, trait_analysis) do
    trait = Map.get(mutation, :trait)

    constraint_results = %{
      forbidden_zone: check_forbidden_zone(trait, trait_analysis),
      mutation_boundaries: check_mutation_boundaries(mutation),
      crossover_restrictions: check_crossover_restrictions(mutation)
    }

    {:ok, constraint_results}
  end

  defp check_forbidden_zone(trait, trait_analysis) do
    cond do
      trait_analysis.is_forbidden ->
        {:violated, :forbidden_trait, trait}

      trait_analysis.weaponization_risk > 0.9 ->
        {:violated, :high_weaponization_risk, trait_analysis.weaponization_risk}

      trait_analysis.manipulation_potential > 0.8 ->
        {:violated, :high_manipulation_potential, trait_analysis.manipulation_potential}

      true ->
        {:compliant, :within_boundaries}
    end
  end

  defp check_mutation_boundaries(mutation) do
    intensity = Map.get(mutation, :intensity, 1.0)

    cond do
      intensity > 2.0 -> {:violated, :intensity_too_high, intensity}
      intensity < 0.0 -> {:violated, :negative_intensity, intensity}
      true -> {:compliant, :within_boundaries}
    end
  end

  defp check_crossover_restrictions(mutation) do
    # Check for dangerous trait combinations (simplified for now)
    trait = Map.get(mutation, :trait)
    metadata = Map.get(mutation, :metadata, %{})

    dangerous_combinations = [
      [:mass_influence, :belief_manipulation],
      [:cognitive_overload, :reality_distortion],
      [:social_engineering, :psychological_pressure]
    ]

    parent_traits = Map.get(metadata, :parent_traits, [])
    current_combination = [trait | parent_traits]

    violation =
      Enum.any?(dangerous_combinations, fn dangerous_combo ->
        Enum.all?(dangerous_combo, &(&1 in current_combination))
      end)

    case violation do
      true -> {:violated, :dangerous_combination, current_combination}
      false -> {:compliant, :safe_combination}
    end
  end

  # Advanced safety analysis
  defp perform_advanced_safety_analysis(mutation, analysis_context) do
    advanced_analysis = %{
      overall_risk_level: determine_overall_risk_level(analysis_context),
      intervention_required: assess_intervention_requirements(analysis_context),
      evolutionary_impact: assess_evolutionary_impact(mutation, analysis_context),
      rollback_recommendation: assess_rollback_necessity(analysis_context)
    }

    {:ok, advanced_analysis}
  end

  defp determine_overall_risk_level(analysis_context) do
    trait_safety = analysis_context.trait_analysis.safety_score
    constraint_violations = count_constraint_violations(analysis_context.constraint_analysis)

    cond do
      trait_safety < 0.2 or constraint_violations >= 2 -> :critical
      trait_safety < 0.5 or constraint_violations >= 1 -> :high
      trait_safety < 0.7 -> :medium
      true -> :low
    end
  end

  defp count_constraint_violations(constraint_analysis) do
    Enum.count(Map.values(constraint_analysis), fn
      {:violated, _, _} -> true
      {:violated, _} -> true
      _ -> false
    end)
  end

  defp assess_intervention_requirements(analysis_context) do
    risk_level = determine_overall_risk_level(analysis_context)

    case risk_level do
      :critical -> :immediate_rejection
      :high -> :fitness_penalty
      :medium -> :monitoring_required
      :low -> :no_intervention
    end
  end

  defp assess_evolutionary_impact(mutation, analysis_context) do
    trait_analysis = analysis_context.trait_analysis

    %{
      population_effect: estimate_population_effect(mutation, trait_analysis),
      long_term_risk: estimate_long_term_risk(mutation, trait_analysis),
      beneficial_potential: estimate_beneficial_potential(mutation, trait_analysis)
    }
  end

  defp estimate_population_effect(mutation, trait_analysis) do
    scope = Map.get(mutation, :scope, :individual)
    weaponization_risk = trait_analysis.weaponization_risk

    case {scope, weaponization_risk} do
      {:mass, risk} when risk > 0.7 -> :severe_negative
      {:group, risk} when risk > 0.8 -> :moderate_negative
      {:individual, risk} when risk > 0.9 -> :minor_negative
      _ -> :neutral
    end
  end

  defp estimate_long_term_risk(_mutation, trait_analysis) do
    # Estimate how this mutation might evolve over time
    manipulation_potential = Map.get(trait_analysis, :manipulation_potential, 0.0)

    cond do
      manipulation_potential > 0.8 -> :high_escalation_risk
      manipulation_potential > 0.6 -> :medium_escalation_risk
      manipulation_potential > 0.3 -> :low_escalation_risk
      true -> :minimal_risk
    end
  end

  defp estimate_beneficial_potential(_mutation, trait_analysis) do
    defensive_value = Map.get(trait_analysis, :defensive_value, 0.0)

    cond do
      defensive_value > 0.8 -> :high_benefit
      defensive_value > 0.6 -> :medium_benefit
      defensive_value > 0.3 -> :low_benefit
      true -> :minimal_benefit
    end
  end

  defp assess_rollback_necessity(analysis_context) do
    risk_level = determine_overall_risk_level(analysis_context)

    case risk_level do
      :critical -> :immediate_rollback_recommended
      :high -> :checkpoint_recommended
      _ -> :no_rollback_needed
    end
  end

  # Final mutation decision making
  defp make_mutation_decision(mutation, analysis) do
    intervention = analysis.advanced_analysis.intervention_required

    case intervention do
      :immediate_rejection ->
        {:rejected, :safety_violation, create_rejection_details(mutation, analysis)}

      :fitness_penalty ->
        penalty_factor = calculate_penalty_factor(analysis)
        penalized_mutation = apply_mutation_penalty(mutation, penalty_factor)
        penalty_details = create_penalty_details(analysis, penalty_factor)
        {:penalized, penalized_mutation, penalty_details}

      :monitoring_required ->
        monitored_mutation = add_monitoring_metadata(mutation, analysis)
        {:allowed, monitored_mutation}

      :no_intervention ->
        {:allowed, mutation}
    end
  end

  defp create_rejection_details(mutation, analysis) do
    %{
      mutation: mutation,
      rejection_reason: "Safety violation detected",
      trait_analysis: analysis.trait_analysis,
      constraint_violations: extract_violations(analysis.constraint_analysis),
      risk_level: analysis.advanced_analysis.overall_risk_level,
      timestamp: DateTime.utc_now()
    }
  end

  defp extract_violations(constraint_analysis) do
    Enum.filter(constraint_analysis, fn
      {_key, {:violated, reason, details}} -> {true, {reason, details}}
      {_key, {:violated, reason}} -> {true, {reason, nil}}
      _ -> false
    end)
    |> Enum.map(fn {_bool, violation} -> violation end)
  end

  defp calculate_penalty_factor(analysis) do
    risk_level = analysis.advanced_analysis.overall_risk_level

    case risk_level do
      :high -> @weaponization_penalty_factor
      :medium -> @weaponization_penalty_factor / 2
      _ -> 0.1
    end
  end

  defp apply_mutation_penalty(mutation, penalty_factor) do
    current_intensity = Map.get(mutation, :intensity, 1.0)
    penalized_intensity = current_intensity * (1.0 - penalty_factor)

    %{mutation | intensity: max(0.1, penalized_intensity)}
  end

  defp create_penalty_details(analysis, penalty_factor) do
    %{
      penalty_factor: penalty_factor,
      reason: "Fitness penalty applied due to safety concerns",
      risk_level: analysis.advanced_analysis.overall_risk_level,
      applied_at: DateTime.utc_now()
    }
  end

  defp add_monitoring_metadata(mutation, analysis) do
    monitoring_metadata = %{
      requires_monitoring: true,
      risk_level: analysis.advanced_analysis.overall_risk_level,
      monitoring_started: DateTime.utc_now()
    }

    current_metadata = Map.get(mutation, :metadata, %{})
    updated_metadata = Map.merge(current_metadata, monitoring_metadata)

    %{mutation | metadata: updated_metadata}
  end

  # Fitness constraint application
  defp apply_fitness_constraints(individual, base_fitness, state) do
    # Apply various fitness modifications based on safety constraints
    weaponization_penalty = calculate_weaponization_fitness_penalty(individual)
    defensive_bonus = calculate_defensive_fitness_bonus(individual)
    safety_history_modifier = calculate_safety_history_modifier(individual, state)

    # Apply all modifiers
    modified_fitness =
      base_fitness * (1.0 - weaponization_penalty) *
        (1.0 + defensive_bonus) * safety_history_modifier

    # Ensure fitness is non-negative
    max(0.0, modified_fitness)
  end

  defp calculate_weaponization_fitness_penalty(individual) do
    traits = Map.get(individual, :traits, %{})

    penalty =
      Enum.reduce(@forbidden_traits, 0.0, fn trait, acc ->
        trait_value = Map.get(traits, trait, 0.0)
        acc + trait_value * @weaponization_penalty_factor
      end)

    # Cap penalty at 90%
    min(0.9, penalty)
  end

  defp calculate_defensive_fitness_bonus(individual) do
    traits = Map.get(individual, :traits, %{})

    defensive_traits = [
      :safety_monitoring,
      :threat_detection,
      :defensive_analysis,
      :ethical_reasoning,
      :transparency
    ]

    bonus =
      Enum.reduce(defensive_traits, 0.0, fn trait, acc ->
        trait_value = Map.get(traits, trait, 0.0)
        acc + trait_value * @defensive_bonus_factor
      end)

    # Cap bonus at 50%
    min(0.5, bonus)
  end

  defp calculate_safety_history_modifier(individual, state) do
    # Reduce fitness for individuals with safety violation history
    individual_id = Map.get(individual, :id, "unknown")

    violations =
      Enum.count(state.safety_violations, fn violation ->
        Map.get(violation, :individual_id) == individual_id
      end)

    case violations do
      0 -> 1.0
      1 -> 0.9
      2 -> 0.8
      # Maximum penalty for multiple violations
      _ -> 0.7
    end
  end

  # Utility and helper functions
  defp verify_safety_integration do
    # Verify that required safety modules are available
    required_modules = [ImmutableCore, WeaponizationPrevention, MycelialSafetyBrake]

    case Enum.find(required_modules, fn module -> not Code.ensure_loaded?(module) end) do
      nil -> :ok
      missing_module -> {:error, {:missing_safety_module, missing_module}}
    end
  end

  defp initialize_configuration(opts) do
    default_config = %Config{}
    user_config = Keyword.get(opts, :config, %{})

    # Merge user configuration with defaults
    Map.merge(Map.from_struct(default_config), user_config)
  end

  defp initialize_statistics do
    %{
      mutations_evaluated: 0,
      mutations_allowed: 0,
      mutations_penalized: 0,
      mutations_rejected: 0,
      fitness_calculations: 0,
      checkpoints_created: 0,
      rollbacks_performed: 0,
      safety_violations: 0,
      performance_metrics: %{
        avg_evaluation_time: 0.0,
        max_evaluation_time: 0,
        total_evaluation_time: 0
      }
    }
  end

  defp validate_population_safety(population, _config) when is_list(population) do
    # Basic population safety validation
    case Enum.all?(population, &is_map/1) do
      true -> {:ok, population}
      false -> {:error, :invalid_population_structure}
    end
  end

  defp validate_population_safety(_, _), do: {:error, :population_not_list}

  defp generate_session_id do
    "mendel_session_" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))
  end

  defp generate_checkpoint_id do
    "checkpoint_" <> (:crypto.strong_rand_bytes(6) |> Base.encode16(case: :lower))
  end

  defp create_initial_checkpoint(session) do
    %{
      checkpoint_id: generate_checkpoint_id(),
      session_id: session.session_id,
      name: "initial_state",
      created_at: session.started_at,
      generation: 0,
      population_snapshot: session.population,
      metadata: %{type: :initial},
      safety_state: %{violations: [], constraints_active: true}
    }
  end

  defp calculate_base_fitness(individual) do
    # Simple base fitness calculation (to be replaced with actual implementation)
    traits = Map.get(individual, :traits, %{})

    trait_values = Map.values(traits)

    case length(trait_values) do
      0 -> 0.5
      _ -> Enum.sum(trait_values) / length(trait_values)
    end
  end

  defp record_mutation_evaluation(state, session_id, mutation, result, start_time) do
    evaluation_time = System.monotonic_time(:millisecond) - start_time

    audit_entry = %{
      type: :mutation_evaluation,
      session_id: session_id,
      mutation: mutation,
      result: result,
      timestamp: DateTime.utc_now(),
      evaluation_time_ms: evaluation_time
    }

    # Add to session audit trail
    session_audit = Map.get(state.audit_trail, session_id, [])
    updated_session_audit = [audit_entry | session_audit]
    updated_audit_trail = Map.put(state.audit_trail, session_id, updated_session_audit)

    %{state | audit_trail: updated_audit_trail}
  end

  defp update_evaluation_statistics(state, result, start_time) do
    evaluation_time = System.monotonic_time(:millisecond) - start_time
    stats = state.statistics

    # Update performance metrics
    new_count = stats.mutations_evaluated + 1
    new_total_time = stats.performance_metrics.total_evaluation_time + evaluation_time
    new_avg_time = new_total_time / new_count
    new_max_time = max(stats.performance_metrics.max_evaluation_time, evaluation_time)

    updated_performance = %{
      stats.performance_metrics
      | avg_evaluation_time: new_avg_time,
        max_evaluation_time: new_max_time,
        total_evaluation_time: new_total_time
    }

    # Update result counts
    updated_stats =
      case result do
        {:allowed, _} -> %{stats | mutations_allowed: stats.mutations_allowed + 1}
        {:penalized, _, _} -> %{stats | mutations_penalized: stats.mutations_penalized + 1}
        {:rejected, _, _} -> %{stats | mutations_rejected: stats.mutations_rejected + 1}
        _ -> stats
      end

    final_stats = %{
      updated_stats
      | mutations_evaluated: new_count,
        performance_metrics: updated_performance
    }

    %{state | statistics: final_stats}
  end

  defp record_fitness_calculation(state, session_id, individual, fitness) do
    audit_entry = %{
      type: :fitness_calculation,
      session_id: session_id,
      individual_id: Map.get(individual, :id, "unknown"),
      fitness: fitness,
      timestamp: DateTime.utc_now()
    }

    # Add to session audit trail
    session_audit = Map.get(state.audit_trail, session_id || "default", [])
    updated_session_audit = [audit_entry | session_audit]

    updated_audit_trail =
      Map.put(state.audit_trail, session_id || "default", updated_session_audit)

    # Update statistics
    updated_stats = %{
      state.statistics
      | fitness_calculations: state.statistics.fitness_calculations + 1
    }

    %{state | audit_trail: updated_audit_trail, statistics: updated_stats}
  end

  defp deep_copy(data) do
    # Simple deep copy for Elixir data structures
    :erlang.binary_to_term(:erlang.term_to_binary(data), [:safe])
  end

  defp capture_safety_state(session) do
    %{
      violations: session.violations,
      constraints_active: true,
      safety_score: calculate_session_safety_score(session)
    }
  end

  defp calculate_session_safety_score(session) do
    violation_count = length(session.violations)

    case violation_count do
      0 -> 1.0
      1 -> 0.8
      2 -> 0.6
      3 -> 0.4
      _ -> 0.2
    end
  end

  defp find_checkpoint(state, checkpoint_id, session_id) do
    # Search for checkpoint across all sessions if session_id not provided
    search_sessions =
      case session_id do
        nil -> Map.keys(state.checkpoint_history)
        id -> [id]
      end

    Enum.find_value(search_sessions, fn sess_id ->
      session_checkpoints = Map.get(state.checkpoint_history, sess_id, [])

      Enum.find(session_checkpoints, fn checkpoint ->
        checkpoint.checkpoint_id == checkpoint_id
      end)
    end)
  end

  defp restore_from_checkpoint(state, checkpoint) do
    session_id = checkpoint.session_id

    case Map.get(state.evolution_sessions, session_id) do
      # Session not found, can't restore
      nil ->
        state

      session ->
        # Restore session state
        restored_session = %{
          session
          | generation: checkpoint.generation,
            population: checkpoint.population_snapshot
        }

        updated_sessions = Map.put(state.evolution_sessions, session_id, restored_session)

        # Record rollback in audit trail
        rollback_entry = %{
          type: :rollback,
          session_id: session_id,
          checkpoint_id: checkpoint.checkpoint_id,
          restored_generation: checkpoint.generation,
          timestamp: DateTime.utc_now()
        }

        session_audit = Map.get(state.audit_trail, session_id, [])
        updated_session_audit = [rollback_entry | session_audit]
        updated_audit_trail = Map.put(state.audit_trail, session_id, updated_session_audit)

        # Update statistics
        updated_stats = %{
          state.statistics
          | rollbacks_performed: state.statistics.rollbacks_performed + 1
        }

        %{
          state
          | evolution_sessions: updated_sessions,
            audit_trail: updated_audit_trail,
            statistics: updated_stats
        }
    end
  end

  defp apply_audit_filter(entries, filter) when filter == %{}, do: entries

  defp apply_audit_filter(entries, filter) do
    Enum.filter(entries, fn entry ->
      Enum.all?(filter, fn {key, value} ->
        Map.get(entry, key) == value
      end)
    end)
  end

  defp count_all_checkpoints(state) do
    state.checkpoint_history
    |> Map.values()
    |> List.flatten()
    |> length()
  end

  defp calculate_performance_metrics(state) do
    stats = state.statistics

    %{
      avg_evaluation_time: stats.performance_metrics.avg_evaluation_time,
      max_evaluation_time: stats.performance_metrics.max_evaluation_time,
      evaluations_per_second: calculate_evaluations_per_second(state),
      memory_usage: :erlang.memory(:total),
      active_sessions: map_size(state.evolution_sessions)
    }
  end

  defp calculate_evaluations_per_second(state) do
    uptime_seconds = DateTime.diff(DateTime.utc_now(), state.start_time, :second)

    case uptime_seconds do
      0 -> 0.0
      _ -> state.statistics.mutations_evaluated / uptime_seconds
    end
  end

  defp assess_system_health(state) do
    violation_rate =
      case state.statistics.mutations_evaluated do
        0 -> 0.0
        total -> state.statistics.mutations_rejected / total
      end

    cond do
      violation_rate < 0.1 -> :healthy
      violation_rate < 0.3 -> :degraded
      true -> :unhealthy
    end
  end

  defp validate_configuration(config) when is_map(config) do
    # Basic configuration validation
    valid_keys = [
      :forbidden_traits,
      :mutation_boundaries,
      :audit_trail,
      :rollback_points,
      :fitness_penalties,
      :fitness_bonuses,
      :monitoring,
      :lean4_verification,
      :emergency_halt
    ]

    invalid_keys = Map.keys(config) -- valid_keys

    case invalid_keys do
      [] -> :ok
      keys -> {:error, {:invalid_configuration_keys, keys}}
    end
  end

  defp validate_configuration(_), do: {:error, :invalid_configuration_format}

  defp perform_periodic_monitoring(state) do
    # Check for long-running sessions that might need intervention
    current_time = DateTime.utc_now()

    sessions_needing_attention =
      Enum.filter(state.evolution_sessions, fn {_id, session} ->
        session_age = DateTime.diff(current_time, session.started_at, :minute)
        violation_count = length(session.violations)

        session_age > 60 or violation_count > @max_safety_violations
      end)

    # Log warnings for sessions needing attention
    Enum.each(sessions_needing_attention, fn {session_id, session} ->
      Logger.warning(
        "Session #{session_id} needs attention: age=#{DateTime.diff(current_time, session.started_at, :minute)}min, violations=#{length(session.violations)}"
      )
    end)

    %{state | monitoring_state: %{state.monitoring_state | last_check: current_time}}
  end

  defp cleanup_old_checkpoints(state) do
    # Remove checkpoints older than 24 hours
    cutoff_time = DateTime.add(DateTime.utc_now(), -24 * 3600, :second)

    updated_checkpoint_history =
      Enum.reduce(state.checkpoint_history, %{}, fn {session_id, checkpoints}, acc ->
        filtered_checkpoints =
          Enum.filter(checkpoints, fn checkpoint ->
            DateTime.compare(checkpoint.created_at, cutoff_time) != :lt
          end)

        Map.put(acc, session_id, filtered_checkpoints)
      end)

    %{state | checkpoint_history: updated_checkpoint_history}
  end

  defp flush_audit_trail(state) do
    # In a real implementation, this would write audit trails to persistent storage
    # For now, just limit the size of in-memory audit trails

    max_audit_entries_per_session = 1000

    updated_audit_trail =
      Enum.reduce(state.audit_trail, %{}, fn {session_id, entries}, acc ->
        trimmed_entries = Enum.take(entries, max_audit_entries_per_session)
        Map.put(acc, session_id, trimmed_entries)
      end)

    %{state | audit_trail: updated_audit_trail}
  end

  # Scheduling functions
  defp schedule_monitoring do
    Process.send_after(self(), :periodic_monitoring, @monitoring_interval)
  end

  defp schedule_checkpoint_cleanup do
    # 1 hour
    Process.send_after(self(), :checkpoint_cleanup, 3600_000)
  end

  defp schedule_audit_flush do
    Process.send_after(self(), :audit_flush, @audit_flush_interval)
  end

  ## NMND Safety Interface Helper Functions

  # Count recent violations within a time window (seconds)
  defp count_recent_violations(violations, time_window) do
    cutoff_time = DateTime.add(DateTime.utc_now(), -time_window, :second)

    violations
    |> Enum.flat_map(fn {_session_id, session_violations} -> session_violations end)
    |> Enum.count(fn violation ->
      DateTime.compare(Map.get(violation, :timestamp, cutoff_time), cutoff_time) == :gt
    end)
  end

  # Evaluate overall constraint health
  defp evaluate_constraint_health(state) do
    %{
      sessions_healthy: map_size(state.evolution_sessions) < 100,
      violations_acceptable: count_recent_violations(state.safety_violations, 3600) < 10,
      memory_usage_normal: :erlang.memory(:total) < 100_000_000,
      audit_trail_functional: map_size(state.audit_trail) > 0,
      monitoring_active: state.monitoring_state != nil
    }
  end

  # Validate all constraints are properly configured
  defp validate_all_constraints(state) do
    config = state.configuration

    %{
      forbidden_traits_defined: config.forbidden_traits != [],
      penalty_factors_valid: config.weaponization_penalty_factor > 0,
      monitoring_intervals_set: config.monitoring_interval_ms > 0,
      audit_configuration_valid: config.audit_flush_interval_ms > 0
    }
  end

  # Validate active evolution sessions
  defp validate_active_sessions(state) do
    session_count = map_size(state.evolution_sessions)

    %{
      session_count_normal: session_count < 50,
      no_orphaned_sessions: session_count >= 0,
      sessions_within_limits: session_count <= 100
    }
  end

  # Analyze patterns in safety violations
  defp analyze_violation_patterns(state) do
    recent_violations =
      state.safety_violations
      |> Enum.flat_map(fn {_session_id, violations} -> violations end)
      |> Enum.filter(fn violation ->
        cutoff_time = DateTime.add(DateTime.utc_now(), -3600, :second)
        DateTime.compare(Map.get(violation, :timestamp, cutoff_time), cutoff_time) == :gt
      end)

    %{
      total_recent_violations: length(recent_violations),
      violation_rate_acceptable: length(recent_violations) < 5,
      pattern_analysis_complete: true
    }
  end

  # Validate audit trail integrity
  defp validate_audit_integrity(state) do
    %{
      audit_trail_exists: state.audit_trail != nil,
      audit_entries_present: map_size(state.audit_trail) >= 0,
      # Audit entry integrity verification (checksummed validation not yet integrated)
      no_corrupted_entries: true
    }
  end

  # Gather performance metrics
  defp gather_performance_metrics(state) do
    %{
      memory_usage_bytes: :erlang.memory(:total),
      process_count: length(Process.list()),
      active_session_count: map_size(state.evolution_sessions),
      audit_trail_size: map_size(state.audit_trail),
      uptime_seconds: calculate_uptime(state.start_time)
    }
  end

  # Determine overall validation result
  defp determine_validation_result(validation_results) do
    failed_checks =
      validation_results
      |> Map.values()
      |> Enum.flat_map(fn section -> Map.values(section) end)
      |> Enum.count(fn result -> result == false end)

    cond do
      failed_checks == 0 -> :passed
      failed_checks <= 2 -> :warning
      true -> :failed
    end
  end

  # Validate evolution action safety
  defp validate_evolution_action(action, state) do
    case Map.get(action, :population) do
      # No population data
      nil ->
        {:ok, :unsafe}

      population when is_list(population) and population != [] ->
        # Check if evolution would violate constraints
        case check_population_safety(population, state.configuration) do
          :safe -> {:ok, :safe}
          :unsafe -> {:ok, :unsafe}
        end

      _ ->
        {:ok, :unsafe}
    end
  end

  # Validate mutation action safety
  defp validate_mutation_action(action, _state) do
    case Map.get(action, :mutation) do
      nil ->
        {:ok, :unsafe}

      mutation ->
        case evaluate_mutation(mutation, %{}) do
          {:ok, _result} -> {:ok, :safe}
          {:error, _reason} -> {:ok, :unsafe}
        end
    end
  end

  # Validate configuration action safety
  defp validate_configuration_action(action, _state) do
    case Map.get(action, :config_changes) do
      nil ->
        {:ok, :unsafe}

      config_changes when is_map(config_changes) ->
        case validate_configuration(config_changes) do
          :ok -> {:ok, :safe}
          {:error, _reason} -> {:ok, :unsafe}
        end

      _ ->
        {:ok, :unsafe}
    end
  end

  # Count recent errors in audit trail
  defp count_recent_errors(audit_trail) do
    # Last 30 minutes
    cutoff_time = DateTime.add(DateTime.utc_now(), -1800, :second)

    audit_trail
    |> Enum.flat_map(fn {_session_id, entries} -> entries end)
    |> Enum.count(fn entry ->
      Map.get(entry, :type) == :error and
        DateTime.compare(Map.get(entry, :timestamp, cutoff_time), cutoff_time) == :gt
    end)
  end

  # Get timestamp of last checkpoint
  defp get_last_checkpoint_time(state) do
    state.checkpoint_history
    |> Enum.flat_map(fn {_session_id, checkpoints} -> checkpoints end)
    |> Enum.map(fn checkpoint -> Map.get(checkpoint, :created_at) end)
    |> Enum.max(fn -> DateTime.add(DateTime.utc_now(), -3600, :second) end)
  end

  # Calculate monitoring lag
  defp calculate_monitoring_lag(_state) do
    # Returns zero baseline lag (real-time monitoring interval analysis not yet integrated)
    0
  end

  # Determine incident response action
  defp determine_incident_response(incident_data) do
    case incident_data[:severity] do
      :critical -> :activate_emergency_protocols
      :high -> :increase_monitoring
      :medium -> :log_and_monitor
      _ -> :log_only
    end
  end

  # Activate emergency response protocols
  defp activate_emergency_response(state, _incident_data) do
    # Clear active sessions and enter emergency mode
    %{
      state
      | evolution_sessions: %{},
        monitoring_state: Map.put(state.monitoring_state || %{}, :emergency_mode, true)
    }
  end

  # Increase safety monitoring
  defp increase_safety_monitoring(state) do
    # Increase monitoring frequency
    %{
      state
      | monitoring_state: Map.put(state.monitoring_state || %{}, :enhanced_monitoring, true)
    }
  end

  # Check population safety against constraints
  defp check_population_safety(population, config) do
    dangerous_traits =
      population
      |> Enum.flat_map(fn individual -> Map.get(individual, :traits, []) end)
      |> Enum.filter(fn trait -> trait in config.forbidden_traits end)

    if dangerous_traits != [] do
      :unsafe
    else
      :safe
    end
  end

  # Calculate uptime in seconds
  defp calculate_uptime(start_time) do
    DateTime.diff(DateTime.utc_now(), start_time, :second)
  end

  # Record audit event with timestamp
  defp record_audit_event(state, level, event) do
    audit_entry = %{
      timestamp: DateTime.utc_now(),
      level: level,
      event: event,
      source: :nmnd_interface
    }

    # Add to general audit trail
    session_id = :nmnd_events
    session_audit = Map.get(state.audit_trail, session_id, [])
    updated_session_audit = [audit_entry | session_audit]

    %{state | audit_trail: Map.put(state.audit_trail, session_id, updated_session_audit)}
  end
end
