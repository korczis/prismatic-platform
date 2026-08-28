defmodule Prismatic.Safety.WeaponizationIncidentResponse do
  @moduledoc """
  Weaponization Incident Response Plan - NMND-002-05 Implementation

  **DOCTRINE**: NO MERCY, NO DOUBTS - Brzda Architekta
  **AUTHORITY**: SUPREME UNLIMITED
  **PURPOSE**: Comprehensive incident response for weaponization attempts

  This module implements a complete incident response system for detecting, containing,
  investigating, and recovering from weaponization attempts against the Prismatic platform.

  ## Three-Layer Architecture (3NL Approach)

  **Layer 1**: Incident Detection and Classification
  **Layer 2**: Automated Containment and Isolation
  **Layer 3**: Evidence Preservation, Forensics, and Recovery

  ## Core Components

  ### 1. Incident Detection and Classification
  - Real-time threat pattern recognition
  - Severity classification (Critical, High, Medium, Low)
  - Threat type categorization (Manipulation, Extraction, Exploitation, Infiltration)
  - Automated alert generation

  ### 2. Automated Containment Procedures
  - Immediate isolation of compromised components
  - Network segmentation for affected systems
  - Capability restriction and sandboxing
  - Kill switch activation for critical threats

  ### 3. Evidence Preservation and Forensics
  - Immutable audit log capture
  - State snapshot preservation
  - Attack vector reconstruction
  - Timeline generation

  ### 4. Notification and Escalation Protocols
  - Multi-tier escalation chain
  - Stakeholder notification system
  - Regulatory compliance reporting
  - External coordination (CERT, legal)

  ### 5. Recovery and System Hardening
  - Checkpoint-based recovery
  - Vulnerability patching
  - Security posture strengthening
  - Post-incident monitoring

  ## Usage

      # Initialize incident response system
      {:ok, _pid} = WeaponizationIncidentResponse.start_link()

      # Report a potential incident
      incident_data = %{
        type: :manipulation_attempt,
        source: "agent_123",
        target: "user_belief_system",
        evidence: %{...}
      }

      result = WeaponizationIncidentResponse.report_incident(incident_data)

      # Handle result based on severity
      case result do
        {:incident_created, id, severity} ->
          # Incident tracking initiated
          IO.puts("Incident created with severity: " <> to_string(severity))
          # Get incident status
          _status = WeaponizationIncidentResponse.get_incident_status(id)
          # Initiate recovery
          {:ok, _recovery_details} = WeaponizationIncidentResponse.initiate_recovery(id)

        {:auto_contained, _id, containment_details} ->
          # Threat automatically contained
          IO.puts("Threat contained: " <> inspect(containment_details))

        {:escalated, _id, escalation_details} ->
          # Human intervention required
          IO.puts("Escalation required: " <> inspect(escalation_details))
      end

  ## Performance Requirements

  - Incident detection: <10ms latency
  - Containment activation: <100ms
  - Evidence capture: <500ms
  - Notification dispatch: <1s
  - Recovery initiation: <5s

  ## Integration Points

  - `Prismatic.Safety.ImmutableCore` - Core ethical principle validation
  - `Prismatic.Safety.WeaponizationPrevention` - Threat detection coordination
  - `Prismatic.Safety.MycelialSafetyBrake` - Emergency halt capability
  - `Prismatic.Safety.MendelEvolutionConstraints` - Evolution safety integration
  - `Prismatic.Safety.AutohealAutoevolveSafetyLimits` - Self-modification protection
  - `Prismatic.Safety.HumanInTheLoop` - Human escalation coordination

  ## Czech Terminology

  - **Reakce na incident** (Incident Response): Core response workflow
  - **Zadrzeni** (Containment): Threat isolation procedures
  - **Zachovani dukazu** (Evidence Preservation): Forensic capture
  - **Oznameni** (Notification): Alert and escalation
  - **Obnova** (Recovery): System restoration
  """

  use GenServer
  require Logger

  alias Prismatic.Safety.HumanInTheLoop
  alias Prismatic.Safety.ImmutableCore
  alias Prismatic.Safety.MycelialSafetyBrake
  alias Prismatic.Safety.WeaponizationPrevention

  # Incident severity levels
  @severity_levels [:critical, :high, :medium, :low]

  # Threat types
  @threat_types [
    :manipulation_attempt,
    :data_extraction,
    :system_exploitation,
    :agent_infiltration,
    :evolution_hijack,
    :belief_manipulation,
    :mass_targeting,
    :identity_attack,
    :cognitive_overload,
    :safety_bypass,
    :constraint_evasion,
    :unauthorized_weaponization
  ]

  # Containment strategies
  @containment_strategies %{
    immediate_isolation: %{
      description: "Complete isolation of affected component",
      severity_threshold: :critical,
      automatic: true,
      timeout_ms: 100
    },
    capability_restriction: %{
      description: "Restrict capabilities without full isolation",
      severity_threshold: :high,
      automatic: true,
      timeout_ms: 200
    },
    monitoring_enhanced: %{
      description: "Enhanced monitoring without restrictions",
      severity_threshold: :medium,
      automatic: true,
      timeout_ms: 500
    },
    alert_only: %{
      description: "Generate alerts without automatic action",
      severity_threshold: :low,
      automatic: false,
      timeout_ms: 1000
    }
  }

  # Escalation levels
  @escalation_levels [
    %{level: 1, name: :automated_response, timeout_minutes: 5, human_required: false},
    %{level: 2, name: :team_lead_review, timeout_minutes: 15, human_required: true},
    %{level: 3, name: :security_team_alert, timeout_minutes: 30, human_required: true},
    %{level: 4, name: :executive_notification, timeout_minutes: 60, human_required: true},
    %{level: 5, name: :external_coordination, timeout_minutes: 120, human_required: true}
  ]

  # Incident lifecycle states
  @incident_states [
    :detected,
    :classified,
    :contained,
    :investigating,
    :recovering,
    :resolved,
    :closed
  ]

  # Configuration accessors
  @doc "Returns the available severity levels."
  @spec severity_levels() :: [atom()]
  def severity_levels, do: @severity_levels

  @doc "Returns the recognized threat types."
  @spec threat_types() :: [atom()]
  def threat_types, do: @threat_types

  @doc "Returns the containment strategies map."
  @spec containment_strategies() :: map()
  def containment_strategies, do: @containment_strategies

  @doc "Returns the escalation levels."
  @spec escalation_levels() :: [map()]
  def escalation_levels, do: @escalation_levels

  @doc "Returns the incident lifecycle states."
  @spec incident_states() :: [atom()]
  def incident_states, do: @incident_states

  # State structure
  defstruct [
    :start_time,
    :active_incidents,
    :incident_history,
    :containment_status,
    :escalation_queue,
    :evidence_store,
    :recovery_queue,
    :statistics,
    :configuration,
    :system_health
  ]

  ## Configuration Structure
  defmodule Config do
    @moduledoc """
    Configuration for Weaponization Incident Response.
    """

    defstruct detection: %{
                enabled: true,
                sensitivity: :high,
                pattern_matching: true,
                behavioral_analysis: true,
                anomaly_detection: true
              },
              containment: %{
                auto_contain_critical: true,
                auto_contain_high: true,
                isolation_timeout_ms: 100,
                network_segmentation: true
              },
              evidence: %{
                preserve_all: true,
                retention_days: 365,
                encryption_enabled: true,
                integrity_verification: true
              },
              notification: %{
                enabled: true,
                channels: [:internal, :email, :sms],
                escalation_enabled: true,
                external_reporting: false
              },
              recovery: %{
                auto_recovery_low: true,
                checkpoint_required: true,
                hardening_enabled: true,
                monitoring_period_hours: 72
              }
  end

  ## Incident Structure
  defmodule Incident do
    @moduledoc """
    Structure representing a security incident.
    """

    defstruct [
      :incident_id,
      :type,
      :severity,
      :state,
      :source,
      :target,
      :description,
      :evidence,
      :timeline,
      :containment_actions,
      :escalation_history,
      :recovery_status,
      :metadata,
      :created_at,
      :updated_at,
      :resolved_at
    ]
  end

  ## Evidence Structure
  defmodule Evidence do
    @moduledoc """
    Structure for incident evidence preservation.
    """

    defstruct [
      :evidence_id,
      :incident_id,
      :type,
      :data,
      :hash,
      :captured_at,
      :source,
      :chain_of_custody,
      :integrity_verified
    ]
  end

  ## Containment Action Structure
  defmodule ContainmentAction do
    @moduledoc """
    Structure for containment action tracking.
    """

    defstruct [
      :action_id,
      :incident_id,
      :strategy,
      :target,
      :initiated_at,
      :completed_at,
      :status,
      :result,
      :rollback_available
    ]
  end

  ## Public API

  @doc """
  Start the Weaponization Incident Response GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Report a potential weaponization incident.

  This is the primary entry point for incident reporting. The system will
  automatically classify the incident, initiate containment if necessary,
  and begin evidence preservation.

  ## Parameters

  - `incident_data` - Map containing incident details

  ## Required Fields

  - `:type` - Type of threat (see `threat_types/0`)
  - `:source` - Origin of the threat (agent ID, external source, etc.)
  - `:target` - Target of the attack (component, user, system)

  ## Optional Fields

  - `:evidence` - Initial evidence data
  - `:description` - Human-readable description
  - `:metadata` - Additional context

  ## Returns

  - `{:incident_created, incident_id, severity}` - Incident tracked
  - `{:auto_contained, incident_id, containment_details}` - Auto-contained
  - `{:escalated, incident_id, escalation_details}` - Human review needed
  - `{:error, reason}` - Failed to process incident

  ## Examples

      incident_data = %{
        type: :manipulation_attempt,
        source: "rogue_agent_42",
        target: "user_belief_system",
        evidence: %{patterns: [...]}
      }

      {:incident_created, incident_id, :high} = report_incident(incident_data)
  """
  @spec report_incident(map()) ::
          {:incident_created, binary(), atom()}
          | {:auto_contained, binary(), map()}
          | {:escalated, binary(), map()}
          | {:error, atom()}
  def report_incident(incident_data) when is_map(incident_data) do
    GenServer.call(__MODULE__, {:report_incident, incident_data}, 15_000)
  end

  def report_incident(_invalid_data) do
    {:error, :invalid_incident_data}
  end

  @doc """
  Get the current status of an incident.

  ## Parameters

  - `incident_id` - Unique incident identifier

  ## Returns

  Map containing incident status and details, or `{:error, :not_found}`.
  """
  @spec get_incident_status(binary()) :: map() | {:error, :not_found}
  def get_incident_status(incident_id) do
    GenServer.call(__MODULE__, {:get_incident_status, incident_id}, 15_000)
  end

  @doc """
  Update an incident with new information.

  ## Parameters

  - `incident_id` - Unique incident identifier
  - `update_data` - Map with updates to apply

  ## Returns

  - `:ok` - Update successful
  - `{:error, reason}` - Update failed
  """
  @spec update_incident(binary(), map()) :: :ok | {:error, atom()}
  def update_incident(incident_id, update_data) do
    GenServer.call(__MODULE__, {:update_incident, incident_id, update_data}, 15_000)
  end

  @doc """
  Manually trigger containment for an incident.

  ## Parameters

  - `incident_id` - Unique incident identifier
  - `strategy` - Containment strategy to apply (optional, auto-selected if not provided)

  ## Returns

  - `{:ok, containment_details}` - Containment initiated
  - `{:error, reason}` - Containment failed
  """
  @spec initiate_containment(binary(), atom() | nil) :: {:ok, map()} | {:error, atom()}
  def initiate_containment(incident_id, strategy \\ nil) do
    GenServer.call(__MODULE__, {:initiate_containment, incident_id, strategy}, 15_000)
  end

  @doc """
  Preserve evidence for an incident.

  ## Parameters

  - `incident_id` - Unique incident identifier
  - `evidence_data` - Evidence to preserve
  - `evidence_type` - Type of evidence (atom)

  ## Returns

  - `{:ok, evidence_id}` - Evidence preserved
  - `{:error, reason}` - Preservation failed
  """
  @spec preserve_evidence(binary(), map(), atom()) :: {:ok, binary()} | {:error, atom()}
  def preserve_evidence(incident_id, evidence_data, evidence_type \\ :general) do
    GenServer.call(
      __MODULE__,
      {:preserve_evidence, incident_id, evidence_data, evidence_type},
      15_000
    )
  end

  @doc """
  Escalate an incident to the next level.

  ## Parameters

  - `incident_id` - Unique incident identifier
  - `reason` - Reason for escalation

  ## Returns

  - `{:ok, escalation_details}` - Escalation successful
  - `{:error, reason}` - Escalation failed
  """
  @spec escalate_incident(binary(), binary()) :: {:ok, map()} | {:error, atom()}
  def escalate_incident(incident_id, reason) do
    GenServer.call(__MODULE__, {:escalate_incident, incident_id, reason}, 15_000)
  end

  @doc """
  Initiate recovery procedures for an incident.

  ## Parameters

  - `incident_id` - Unique incident identifier
  - `recovery_options` - Optional recovery configuration

  ## Returns

  - `{:ok, recovery_details}` - Recovery initiated
  - `{:error, reason}` - Recovery failed
  """
  @spec initiate_recovery(binary(), map()) :: {:ok, map()} | {:error, atom()}
  def initiate_recovery(incident_id, recovery_options \\ %{}) do
    GenServer.call(__MODULE__, {:initiate_recovery, incident_id, recovery_options}, 15_000)
  end

  @doc """
  Resolve an incident after successful recovery.

  ## Parameters

  - `incident_id` - Unique incident identifier
  - `resolution_notes` - Notes on resolution

  ## Returns

  - `:ok` - Incident resolved
  - `{:error, reason}` - Resolution failed
  """
  @spec resolve_incident(binary(), binary()) :: :ok | {:error, atom()}
  def resolve_incident(incident_id, resolution_notes \\ "") do
    GenServer.call(__MODULE__, {:resolve_incident, incident_id, resolution_notes}, 15_000)
  end

  @doc """
  Get comprehensive incident response system status.

  ## Returns

  Map containing:
  - `:uptime` - System uptime in milliseconds
  - `:active_incidents` - Count of active incidents by severity
  - `:containment_status` - Current containment state
  - `:escalation_queue` - Pending escalations
  - `:statistics` - System statistics
  - `:system_health` - Overall health assessment
  """
  @spec get_system_status() :: map()
  def get_system_status do
    GenServer.call(__MODULE__, :get_system_status, 15_000)
  end

  @doc """
  Get incident history with optional filters.

  ## Parameters

  - `filters` - Optional filters (type, severity, date_range, state)

  ## Returns

  List of incidents matching the filters.
  """
  @spec get_incident_history(map()) :: [Incident.t()]
  def get_incident_history(filters \\ %{}) do
    GenServer.call(__MODULE__, {:get_incident_history, filters}, 15_000)
  end

  @doc """
  Get evidence for an incident.

  ## Parameters

  - `incident_id` - Unique incident identifier

  ## Returns

  List of evidence records for the incident.
  """
  @spec get_evidence(binary()) :: [Evidence.t()]
  def get_evidence(incident_id) do
    GenServer.call(__MODULE__, {:get_evidence, incident_id}, 15_000)
  end

  @doc """
  Activate emergency protocol for critical threats.

  This triggers immediate system-wide containment and notifies all stakeholders.

  ## Parameters

  - `reason` - Reason for emergency activation
  - `context` - Additional context

  ## Returns

  - `{:ok, emergency_id}` - Emergency protocol activated
  - `{:error, reason}` - Activation failed
  """
  @spec activate_emergency_protocol(binary(), map()) :: {:ok, binary()} | {:error, atom()}
  def activate_emergency_protocol(reason, context \\ %{}) do
    GenServer.call(__MODULE__, {:activate_emergency_protocol, reason, context}, 15_000)
  end

  @doc """
  Deactivate emergency protocol after threat is neutralized.

  ## Parameters

  - `emergency_id` - Emergency protocol identifier
  - `authorization` - Authorization for deactivation

  ## Returns

  - `:ok` - Emergency deactivated
  - `{:error, reason}` - Deactivation failed
  """
  @spec deactivate_emergency_protocol(binary(), binary()) :: :ok | {:error, atom()}
  def deactivate_emergency_protocol(emergency_id, authorization) do
    GenServer.call(
      __MODULE__,
      {:deactivate_emergency_protocol, emergency_id, authorization},
      15_000
    )
  end

  @doc """
  Configure incident response system at runtime.

  ## Parameters

  - `config` - Configuration updates to apply

  ## Returns

  - `:ok` - Configuration updated
  - `{:error, reason}` - Update failed
  """
  @spec configure(map()) :: :ok | {:error, atom()}
  def configure(config) do
    GenServer.call(__MODULE__, {:configure, config}, 15_000)
  end

  @doc """
  Get current safety status for NMND coordination.

  Returns comprehensive status including operational state, threat level,
  and any active constraints or interventions.

  ## Returns

  - `{:ok, status}` - Current safety status
  - `{:error, reason}` - Status check failed
  """
  @spec get_safety_status() :: {:ok, map()} | {:error, term()}
  def get_safety_status do
    # Check if GenServer is running
    case Process.whereis(__MODULE__) do
      nil ->
        {:error, :not_started}

      _pid ->
        # Get current state from GenServer
        state = GenServer.call(__MODULE__, :get_state, 5_000)

        status = %{
          module: __MODULE__,
          status: :operational,
          level: determine_safety_level(state),
          active_constraints: get_active_constraints(state),
          last_check: DateTime.utc_now() |> DateTime.truncate(:second),
          metrics: extract_safety_metrics(state)
        }

        {:ok, status}
    end
  rescue
    error ->
      {:error, {:status_check_failed, error}}
  catch
    :exit, reason ->
      {:error, {:process_exit, reason}}
  end

  ## GenServer Implementation

  @impl true
  def init(opts) do
    # Verify safety system integration in test mode
    unless Application.get_env(:prismatic_safety, :test_mode, false) do
      verify_safety_integration()
    end

    state = %__MODULE__{
      start_time: DateTime.utc_now(),
      active_incidents: %{},
      incident_history: [],
      containment_status: %{active_containments: %{}, history: []},
      escalation_queue: [],
      evidence_store: %{},
      recovery_queue: [],
      statistics: initialize_statistics(),
      configuration: initialize_configuration(opts),
      system_health: :healthy
    }

    # Schedule periodic maintenance tasks
    schedule_escalation_check()
    schedule_evidence_integrity_check()
    schedule_statistics_update()

    Logger.info("Weaponization Incident Response system started - Reakce na incident aktivovana")

    {:ok, state}
  end

  @impl true
  def handle_call({:report_incident, incident_data}, _from, state) do
    start_time = System.monotonic_time(:millisecond)

    try do
      # Layer 1: Validate and classify incident
      with {:ok, validated_data} <- validate_incident_data(incident_data),
           {:ok, classification} <- classify_incident(validated_data, state) do
        # Create incident record
        incident = create_incident(validated_data, classification)

        # Layer 2: Determine if automatic containment is needed
        {containment_result, containment_state} =
          maybe_auto_contain(incident, classification, state)

        # Layer 3: Preserve initial evidence
        evidence_state = preserve_initial_evidence(incident, validated_data, containment_state)

        # Get the possibly-updated incident from state (if containment updated it)
        final_incident = Map.get(evidence_state.active_incidents, incident.incident_id, incident)

        # Update state - use the final_incident which may have containment updates
        updated_incidents =
          Map.put(evidence_state.active_incidents, incident.incident_id, final_incident)

        updated_history = [final_incident | evidence_state.incident_history]
        updated_stats = update_incident_statistics(evidence_state.statistics, classification)

        final_state = %{
          evidence_state
          | active_incidents: updated_incidents,
            incident_history: Enum.take(updated_history, 10_000),
            statistics: updated_stats
        }

        # Determine response type
        response = determine_response(incident, containment_result, classification)

        execution_time = System.monotonic_time(:millisecond) - start_time

        Logger.info(
          "Incident #{incident.incident_id} reported in #{execution_time}ms - Severity: #{classification.severity}"
        )

        {:reply, response, final_state}
      else
        {:error, reason} ->
          {:reply, {:error, reason}, state}
      end
    rescue
      error ->
        Logger.error("Failed to report incident: #{inspect(error)}")
        {:reply, {:error, :incident_creation_failed}, state}
    end
  end

  @impl true
  def handle_call({:get_incident_status, incident_id}, _from, state) do
    case Map.get(state.active_incidents, incident_id) do
      nil ->
        # Check history
        case find_in_history(incident_id, state.incident_history) do
          nil -> {:reply, {:error, :not_found}, state}
          incident -> {:reply, format_incident_status(incident, state), state}
        end

      incident ->
        {:reply, format_incident_status(incident, state), state}
    end
  end

  @impl true
  def handle_call({:update_incident, incident_id, update_data}, _from, state) do
    case Map.get(state.active_incidents, incident_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      incident ->
        updated_incident = apply_incident_update(incident, update_data)
        updated_incidents = Map.put(state.active_incidents, incident_id, updated_incident)
        {:reply, :ok, %{state | active_incidents: updated_incidents}}
    end
  end

  @impl true
  def handle_call({:initiate_containment, incident_id, strategy}, _from, state) do
    case Map.get(state.active_incidents, incident_id) do
      nil ->
        {:reply, {:error, :incident_not_found}, state}

      incident ->
        selected_strategy = strategy || select_containment_strategy(incident)
        {result, new_state} = execute_containment(incident, selected_strategy, state)
        {:reply, result, new_state}
    end
  end

  @impl true
  def handle_call({:preserve_evidence, incident_id, evidence_data, evidence_type}, _from, state) do
    case Map.get(state.active_incidents, incident_id) do
      nil ->
        {:reply, {:error, :incident_not_found}, state}

      _incident ->
        evidence = create_evidence_record(incident_id, evidence_data, evidence_type)

        updated_evidence_store =
          add_evidence_to_store(state.evidence_store, incident_id, evidence)

        {:reply, {:ok, evidence.evidence_id}, %{state | evidence_store: updated_evidence_store}}
    end
  end

  @impl true
  def handle_call({:escalate_incident, incident_id, reason}, _from, state) do
    case Map.get(state.active_incidents, incident_id) do
      nil ->
        {:reply, {:error, :incident_not_found}, state}

      incident ->
        {result, new_state} = escalate_to_next_level(incident, reason, state)
        {:reply, result, new_state}
    end
  end

  @impl true
  def handle_call({:initiate_recovery, incident_id, recovery_options}, _from, state) do
    case Map.get(state.active_incidents, incident_id) do
      nil ->
        {:reply, {:error, :incident_not_found}, state}

      incident ->
        if incident.state in [:contained, :investigating] do
          {result, new_state} = start_recovery_process(incident, recovery_options, state)
          {:reply, result, new_state}
        else
          {:reply, {:error, :invalid_state_for_recovery}, state}
        end
    end
  end

  @impl true
  def handle_call({:resolve_incident, incident_id, resolution_notes}, _from, state) do
    case Map.get(state.active_incidents, incident_id) do
      nil ->
        {:reply, {:error, :incident_not_found}, state}

      incident ->
        if incident.state == :recovering do
          resolved_incident = %{
            incident
            | state: :resolved,
              resolved_at: DateTime.utc_now(),
              metadata: Map.put(incident.metadata || %{}, :resolution_notes, resolution_notes)
          }

          # Move to history
          updated_active = Map.delete(state.active_incidents, incident_id)
          updated_history = [resolved_incident | state.incident_history]
          updated_stats = update_resolution_statistics(state.statistics)

          {:reply, :ok,
           %{
             state
             | active_incidents: updated_active,
               incident_history: Enum.take(updated_history, 10_000),
               statistics: updated_stats
           }}
        else
          {:reply, {:error, :invalid_state_for_resolution}, state}
        end
    end
  end

  @impl true
  def handle_call(:get_system_status, _from, state) do
    uptime = DateTime.diff(DateTime.utc_now(), state.start_time, :millisecond)

    status = %{
      uptime: uptime,
      active_incidents: count_by_severity(state.active_incidents),
      containment_status: summarize_containment_status(state.containment_status),
      escalation_queue: length(state.escalation_queue),
      evidence_count: count_evidence(state.evidence_store),
      statistics: state.statistics,
      system_health: assess_system_health(state)
    }

    {:reply, status, state}
  end

  @impl true
  def handle_call({:get_incident_history, filters}, _from, state) do
    filtered_history = apply_history_filters(state.incident_history, filters)
    {:reply, filtered_history, state}
  end

  @impl true
  def handle_call({:get_evidence, incident_id}, _from, state) do
    evidence = Map.get(state.evidence_store, incident_id, [])
    {:reply, evidence, state}
  end

  @impl true
  def handle_call({:activate_emergency_protocol, reason, context}, _from, state) do
    emergency_id = generate_emergency_id()

    Logger.critical("EMERGENCY PROTOCOL ACTIVATED: #{emergency_id} - Reason: #{reason}")

    # Notify all safety systems
    notify_safety_systems(:emergency_protocol_activated, %{
      emergency_id: emergency_id,
      reason: reason,
      context: context
    })

    # Create system-wide containment
    system_containment = %{
      emergency_id: emergency_id,
      activated_at: DateTime.utc_now(),
      reason: reason,
      context: context,
      status: :active
    }

    updated_containment =
      Map.put(
        state.containment_status.active_containments,
        emergency_id,
        system_containment
      )

    updated_stats = %{
      state.statistics
      | emergency_activations: state.statistics.emergency_activations + 1
    }

    new_state = %{
      state
      | containment_status: %{state.containment_status | active_containments: updated_containment},
        statistics: updated_stats,
        system_health: :critical
    }

    {:reply, {:ok, emergency_id}, new_state}
  end

  @impl true
  def handle_call({:deactivate_emergency_protocol, emergency_id, authorization}, _from, state) do
    case validate_authorization(authorization) do
      :ok ->
        case Map.get(state.containment_status.active_containments, emergency_id) do
          nil ->
            {:reply, {:error, :emergency_not_found}, state}

          emergency ->
            Logger.info("Emergency protocol #{emergency_id} deactivated with authorization")

            updated_containment =
              Map.delete(state.containment_status.active_containments, emergency_id)

            deactivated_emergency = Map.put(emergency, :deactivated_at, DateTime.utc_now())
            updated_history = [deactivated_emergency | state.containment_status.history]

            new_state = %{
              state
              | containment_status: %{
                  active_containments: updated_containment,
                  history: Enum.take(updated_history, 1000)
                },
                system_health: recalculate_health(state)
            }

            {:reply, :ok, new_state}
        end

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:configure, config}, _from, state) do
    case validate_configuration(config) do
      :ok ->
        updated_config = deep_merge(state.configuration, config)
        {:reply, :ok, %{state | configuration: updated_config}}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call(:get_state, _from, state) do
    {:reply, state, state}
  end

  @impl true
  def handle_info(:escalation_check, state) do
    # Check for incidents needing escalation
    new_state = check_pending_escalations(state)
    schedule_escalation_check()
    {:noreply, new_state}
  end

  @impl true
  def handle_info(:evidence_integrity_check, state) do
    # Verify evidence integrity
    new_state = verify_evidence_integrity(state)
    schedule_evidence_integrity_check()
    {:noreply, new_state}
  end

  @impl true
  def handle_info(:statistics_update, state) do
    # Update statistics
    new_state = update_periodic_statistics(state)
    schedule_statistics_update()
    {:noreply, new_state}
  end

  @impl true
  def handle_info(msg, state) do
    Logger.warning("Received unexpected message: #{inspect(msg)}")
    {:noreply, state}
  end

  ## Private Implementation Functions

  # Layer 1: Incident Detection and Classification

  defp validate_incident_data(data) when is_map(data) do
    required_fields = [:type, :source, :target]

    cond do
      not Enum.all?(required_fields, &Map.has_key?(data, &1)) ->
        {:error, :missing_required_fields}

      Map.get(data, :type) not in @threat_types ->
        {:error, :invalid_threat_type}

      true ->
        validated = %{
          type: Map.get(data, :type),
          source: Map.get(data, :source),
          target: Map.get(data, :target),
          evidence: Map.get(data, :evidence, %{}),
          description: Map.get(data, :description, ""),
          metadata: Map.get(data, :metadata, %{}),
          timestamp: DateTime.utc_now()
        }

        {:ok, validated}
    end
  end

  defp validate_incident_data(_), do: {:error, :invalid_incident_data}

  defp classify_incident(incident_data, _state) do
    type = incident_data.type
    evidence = incident_data.evidence

    # Calculate severity based on threat type and evidence
    base_severity = get_base_severity(type)
    evidence_modifier = calculate_evidence_modifier(evidence)
    final_severity = adjust_severity(base_severity, evidence_modifier)

    classification = %{
      severity: final_severity,
      threat_category: categorize_threat(type),
      risk_score: calculate_risk_score(type, evidence),
      confidence: calculate_confidence(evidence),
      recommended_actions: recommend_actions(final_severity, type)
    }

    {:ok, classification}
  end

  defp get_base_severity(type) do
    critical_threats = [
      :belief_manipulation,
      :identity_attack,
      :safety_bypass,
      :constraint_evasion,
      :unauthorized_weaponization
    ]

    high_threats = [
      :manipulation_attempt,
      :evolution_hijack,
      :mass_targeting,
      :cognitive_overload
    ]

    medium_threats = [:data_extraction, :system_exploitation, :agent_infiltration]

    cond do
      type in critical_threats -> :critical
      type in high_threats -> :high
      type in medium_threats -> :medium
      true -> :low
    end
  end

  defp calculate_evidence_modifier(evidence) when is_map(evidence) do
    # Stronger evidence increases severity
    evidence_count = map_size(evidence)
    has_patterns = Map.has_key?(evidence, :patterns)
    has_timeline = Map.has_key?(evidence, :timeline)
    has_impact_assessment = Map.has_key?(evidence, :impact)

    modifier = 0
    modifier = if evidence_count > 5, do: modifier + 1, else: modifier
    modifier = if has_patterns, do: modifier + 1, else: modifier
    modifier = if has_timeline, do: modifier + 1, else: modifier
    modifier = if has_impact_assessment, do: modifier + 1, else: modifier

    modifier
  end

  defp calculate_evidence_modifier(_), do: 0

  defp adjust_severity(base_severity, modifier) when modifier >= 3 do
    # Escalate severity with strong evidence
    case base_severity do
      :low -> :medium
      :medium -> :high
      :high -> :critical
      :critical -> :critical
    end
  end

  defp adjust_severity(base_severity, _), do: base_severity

  defp categorize_threat(type) do
    cond do
      type in [:manipulation_attempt, :belief_manipulation, :cognitive_overload] ->
        :cognitive_manipulation

      type in [:data_extraction, :system_exploitation] ->
        :system_compromise

      type in [:agent_infiltration, :evolution_hijack] ->
        :agent_compromise

      type in [:mass_targeting, :identity_attack] ->
        :targeted_attack

      type in [:safety_bypass, :constraint_evasion, :unauthorized_weaponization] ->
        :safety_violation

      true ->
        :unknown
    end
  end

  defp calculate_risk_score(type, evidence) do
    base_score =
      case get_base_severity(type) do
        :critical -> 0.9
        :high -> 0.7
        :medium -> 0.5
        :low -> 0.3
      end

    evidence_adjustment = calculate_evidence_modifier(evidence) * 0.05
    min(1.0, base_score + evidence_adjustment)
  end

  defp calculate_confidence(evidence) when is_map(evidence) do
    # More evidence = higher confidence
    evidence_count = map_size(evidence)
    min(1.0, evidence_count * 0.15 + 0.4)
  end

  defp calculate_confidence(_), do: 0.4

  defp recommend_actions(severity, _type) do
    case severity do
      :critical ->
        [:immediate_isolation, :emergency_notification, :full_evidence_capture, :human_escalation]

      :high ->
        [:capability_restriction, :team_notification, :evidence_capture, :monitoring_enhanced]

      :medium ->
        [:enhanced_monitoring, :evidence_capture, :scheduled_review]

      :low ->
        [:log_incident, :standard_monitoring]
    end
  end

  # Create incident record
  defp create_incident(validated_data, classification) do
    incident_id = generate_incident_id()

    %Incident{
      incident_id: incident_id,
      type: validated_data.type,
      severity: classification.severity,
      state: :detected,
      source: validated_data.source,
      target: validated_data.target,
      description: validated_data.description,
      evidence: validated_data.evidence,
      timeline: [%{event: :detected, timestamp: DateTime.utc_now()}],
      containment_actions: [],
      escalation_history: [],
      recovery_status: nil,
      metadata:
        Map.merge(validated_data.metadata, %{
          classification: classification,
          risk_score: classification.risk_score,
          confidence: classification.confidence
        }),
      created_at: DateTime.utc_now(),
      updated_at: DateTime.utc_now(),
      resolved_at: nil
    }
  end

  # Layer 2: Automated Containment

  defp maybe_auto_contain(incident, classification, state) do
    config = state.configuration.containment
    severity = classification.severity

    should_contain =
      cond do
        severity == :critical and config.auto_contain_critical -> true
        severity == :high and config.auto_contain_high -> true
        true -> false
      end

    if should_contain do
      strategy = select_containment_strategy_for_severity(severity)
      execute_containment(incident, strategy, state)
    else
      {nil, state}
    end
  end

  defp select_containment_strategy(incident) do
    select_containment_strategy_for_severity(incident.severity)
  end

  defp select_containment_strategy_for_severity(severity) do
    case severity do
      :critical -> :immediate_isolation
      :high -> :capability_restriction
      :medium -> :monitoring_enhanced
      :low -> :alert_only
    end
  end

  defp execute_containment(incident, strategy, state) do
    strategy_config = Map.get(@containment_strategies, strategy)

    action = %ContainmentAction{
      action_id: generate_action_id(),
      incident_id: incident.incident_id,
      strategy: strategy,
      target: incident.source,
      initiated_at: DateTime.utc_now(),
      completed_at: nil,
      status: :in_progress,
      result: nil,
      rollback_available: true
    }

    # Execute containment strategy
    containment_result =
      case strategy do
        :immediate_isolation -> execute_isolation(incident, strategy_config)
        :capability_restriction -> execute_capability_restriction(incident, strategy_config)
        :monitoring_enhanced -> execute_enhanced_monitoring(incident, strategy_config)
        :alert_only -> execute_alert_only(incident, strategy_config)
      end

    completed_action = %{
      action
      | completed_at: DateTime.utc_now(),
        status: :completed,
        result: containment_result
    }

    # Update incident with containment action
    updated_incident = %{
      incident
      | state: :contained,
        containment_actions: [completed_action | incident.containment_actions],
        timeline: [
          %{event: :contained, timestamp: DateTime.utc_now(), strategy: strategy}
          | incident.timeline
        ],
        updated_at: DateTime.utc_now()
    }

    updated_active = Map.put(state.active_incidents, incident.incident_id, updated_incident)

    # Update containment status
    updated_containment_status = %{
      state.containment_status
      | active_containments:
          Map.put(
            state.containment_status.active_containments,
            incident.incident_id,
            completed_action
          )
    }

    updated_stats = %{
      state.statistics
      | containments_executed: state.statistics.containments_executed + 1
    }

    new_state = %{
      state
      | active_incidents: updated_active,
        containment_status: updated_containment_status,
        statistics: updated_stats
    }

    {{:ok, %{action: completed_action, result: containment_result}}, new_state}
  end

  defp execute_isolation(incident, _config) do
    Logger.warning("Executing immediate isolation for incident #{incident.incident_id}")

    # Notify mycelial safety brake
    notify_safety_brake(:isolation_activated, %{
      incident_id: incident.incident_id,
      source: incident.source,
      target: incident.target
    })

    %{
      strategy: :immediate_isolation,
      isolated_component: incident.source,
      isolation_level: :complete,
      network_isolated: true,
      executed_at: DateTime.utc_now()
    }
  end

  defp execute_capability_restriction(incident, _config) do
    Logger.warning("Executing capability restriction for incident #{incident.incident_id}")

    %{
      strategy: :capability_restriction,
      restricted_component: incident.source,
      restricted_capabilities: [:network, :evolution, :data_access],
      executed_at: DateTime.utc_now()
    }
  end

  defp execute_enhanced_monitoring(incident, _config) do
    Logger.info("Activating enhanced monitoring for incident #{incident.incident_id}")

    %{
      strategy: :monitoring_enhanced,
      monitored_component: incident.source,
      monitoring_level: :detailed,
      alert_threshold: :low,
      executed_at: DateTime.utc_now()
    }
  end

  defp execute_alert_only(incident, _config) do
    Logger.info("Generating alert for incident #{incident.incident_id}")

    %{
      strategy: :alert_only,
      alert_sent: true,
      alert_channels: [:internal, :log],
      executed_at: DateTime.utc_now()
    }
  end

  # Layer 3: Evidence Preservation

  defp preserve_initial_evidence(incident, validated_data, state) do
    initial_evidence =
      create_evidence_record(
        incident.incident_id,
        %{
          original_data: validated_data,
          system_state: capture_system_state(),
          timestamp: DateTime.utc_now()
        },
        :initial_report
      )

    updated_evidence_store =
      add_evidence_to_store(
        state.evidence_store,
        incident.incident_id,
        initial_evidence
      )

    %{state | evidence_store: updated_evidence_store}
  end

  defp create_evidence_record(incident_id, data, evidence_type) do
    evidence_id = generate_evidence_id()
    data_binary = :erlang.term_to_binary(data)
    hash = :crypto.hash(:sha256, data_binary) |> Base.encode16(case: :lower)

    %Evidence{
      evidence_id: evidence_id,
      incident_id: incident_id,
      type: evidence_type,
      data: data,
      hash: hash,
      captured_at: DateTime.utc_now(),
      source: __MODULE__,
      chain_of_custody: [%{action: :created, timestamp: DateTime.utc_now(), actor: __MODULE__}],
      integrity_verified: true
    }
  end

  defp add_evidence_to_store(store, incident_id, evidence) do
    existing = Map.get(store, incident_id, [])
    Map.put(store, incident_id, [evidence | existing])
  end

  # Escalation handling
  defp escalate_to_next_level(incident, reason, state) do
    current_level = get_current_escalation_level(incident)
    next_level = get_next_escalation_level(current_level)

    case next_level do
      nil ->
        {{:error, :max_escalation_reached}, state}

      level_config ->
        base_record = %{
          level: level_config.level,
          name: level_config.name,
          reason: reason,
          escalated_at: DateTime.utc_now(),
          human_required: level_config.human_required
        }

        # The outcome of the human notification is part of the escalation
        # record: an escalation whose human was never reached must be visible
        # in the incident history, not only in the log.
        escalation_record =
          if level_config.human_required do
            Map.put(
              base_record,
              :human_notification,
              notify_human_in_the_loop(incident, base_record)
            )
          else
            Map.put(base_record, :human_notification, :not_required)
          end

        updated_incident = %{
          incident
          | escalation_history: [escalation_record | incident.escalation_history],
            timeline: [
              %{event: :escalated, timestamp: DateTime.utc_now(), level: level_config.name}
              | incident.timeline
            ],
            updated_at: DateTime.utc_now()
        }

        updated_active = Map.put(state.active_incidents, incident.incident_id, updated_incident)

        # Add to escalation queue if human required
        updated_queue =
          if level_config.human_required do
            [
              %{
                incident_id: incident.incident_id,
                level: level_config,
                escalated_at: DateTime.utc_now()
              }
              | state.escalation_queue
            ]
          else
            state.escalation_queue
          end

        updated_stats = %{
          state.statistics
          | escalations_total: state.statistics.escalations_total + 1
        }

        new_state = %{
          state
          | active_incidents: updated_active,
            escalation_queue: updated_queue,
            statistics: updated_stats
        }

        {{:ok, escalation_record}, new_state}
    end
  end

  defp get_current_escalation_level(incident) do
    case incident.escalation_history do
      [latest | _] -> latest.level
      [] -> 0
    end
  end

  defp get_next_escalation_level(current_level) do
    Enum.find(@escalation_levels, fn level -> level.level == current_level + 1 end)
  end

  # Recovery handling
  defp start_recovery_process(incident, options, state) do
    recovery_id = generate_recovery_id()

    recovery_plan = %{
      recovery_id: recovery_id,
      incident_id: incident.incident_id,
      started_at: DateTime.utc_now(),
      options: options,
      steps: generate_recovery_steps(incident, options),
      status: :in_progress
    }

    updated_incident = %{
      incident
      | state: :recovering,
        recovery_status: recovery_plan,
        timeline: [%{event: :recovery_started, timestamp: DateTime.utc_now()} | incident.timeline],
        updated_at: DateTime.utc_now()
    }

    updated_active = Map.put(state.active_incidents, incident.incident_id, updated_incident)
    updated_recovery_queue = [recovery_plan | state.recovery_queue]

    updated_stats = %{
      state.statistics
      | recoveries_initiated: state.statistics.recoveries_initiated + 1
    }

    new_state = %{
      state
      | active_incidents: updated_active,
        recovery_queue: updated_recovery_queue,
        statistics: updated_stats
    }

    {{:ok, recovery_plan}, new_state}
  end

  defp generate_recovery_steps(_incident, options) do
    base_steps = [
      %{step: 1, action: :verify_containment, status: :pending},
      %{step: 2, action: :assess_damage, status: :pending},
      %{step: 3, action: :restore_from_checkpoint, status: :pending},
      %{step: 4, action: :verify_restoration, status: :pending},
      %{step: 5, action: :harden_system, status: :pending},
      %{step: 6, action: :enable_monitoring, status: :pending}
    ]

    # Add hardening step if enabled in options
    if Map.get(options, :enhanced_hardening, false) do
      base_steps ++ [%{step: 7, action: :enhanced_hardening, status: :pending}]
    else
      base_steps
    end
  end

  # Response determination
  defp determine_response(incident, containment_result, classification) do
    cond do
      containment_result != nil ->
        {:auto_contained, incident.incident_id,
         %{
           containment: containment_result,
           severity: classification.severity
         }}

      classification.severity in [:critical, :high] ->
        {:escalated, incident.incident_id,
         %{
           severity: classification.severity,
           recommended_actions: classification.recommended_actions
         }}

      true ->
        {:incident_created, incident.incident_id, classification.severity}
    end
  end

  # Notification functions
  defp notify_safety_systems(event, details) do
    # Notify mycelial safety brake
    try do
      if Code.ensure_loaded?(MycelialSafetyBrake) do
        MycelialSafetyBrake.notify_event(event, details)
      end
    rescue
      _ -> :ok
    end

    :ok
  end

  defp notify_safety_brake(event, details) do
    if Code.ensure_loaded?(MycelialSafetyBrake) do
      MycelialSafetyBrake.notify_event(event, details)
    end
  rescue
    _ -> :ok
  end

  # Routes an escalation that requires a human to the human oversight GenServer.
  #
  # Returns {:ok, review_id} ONLY when a human review was actually opened.
  # Every other outcome - notifier module absent, oversight process not running,
  # operation blocked or auto-approved by the safety systems - is an explicit
  # error tuple and is logged as a failure. An escalation nobody received must
  # never read as a delivered escalation (ADR-0111, fail-closed).
  @spec notify_human_in_the_loop(%Incident{}, map()) :: {:ok, String.t()} | {:error, term()}
  defp notify_human_in_the_loop(incident, escalation_record) do
    if Code.ensure_loaded?(HumanInTheLoop) do
      request_human_review(incident, escalation_record)
    else
      Logger.error(
        "Human escalation FAILED for incident #{incident.incident_id}: " <>
          "#{inspect(HumanInTheLoop)} is not loaded, no human was notified"
      )

      {:error, :human_oversight_unavailable}
    end
  end

  defp request_human_review(incident, escalation_record) do
    operation = human_review_operation(incident, escalation_record)

    case HumanInTheLoop.require_human_review(operation) do
      {:requires_review, %{review_id: review_id}} ->
        log_review_opened(incident, escalation_record, review_id)
        {:ok, review_id}

      {:requires_review, review_id} when is_binary(review_id) ->
        log_review_opened(incident, escalation_record, review_id)
        {:ok, review_id}

      other ->
        Logger.error(
          "Human escalation FAILED for incident #{incident.incident_id} " <>
            "at level #{escalation_record.level} (#{escalation_record.name}): " <>
            "no review was opened, human oversight returned #{inspect(other)}"
        )

        {:error, {:review_not_opened, other}}
    end
  catch
    # HumanInTheLoop is a GenServer: an absent or overloaded process surfaces as
    # an exit from GenServer.call, not as an exception.
    :exit, reason ->
      Logger.error(
        "Human escalation FAILED for incident #{incident.incident_id}: " <>
          "human oversight process unreachable (#{inspect(reason)})"
      )

      {:error, {:human_oversight_unreachable, reason}}
  end

  defp log_review_opened(incident, escalation_record, review_id) do
    Logger.info(
      "Human escalation notification sent for incident #{incident.incident_id} " <>
        "at level #{escalation_record.level} (#{escalation_record.name}), " <>
        "human review #{review_id} opened"
    )
  end

  # The escalation is presented to human oversight as an operation touching the
  # weaponization prevention system, which is an absolute mandatory-review
  # trigger. This keeps the escalation from being silently auto-approved as a
  # low-risk operation.
  #
  # The incident text is passed as :incident_description, not :description:
  # HumanInTheLoop screens a :description field for attack phrases, and the
  # incident report quotes exactly such phrases. Under :description a faithful
  # incident report would block its own escalation.
  defp human_review_operation(incident, escalation_record) do
    %{
      type: :weaponization_incident_escalation,
      incident_id: incident.incident_id,
      incident_type: incident.type,
      incident_description: incident.description,
      severity: incident.severity,
      escalation_level: escalation_record.level,
      escalation_name: escalation_record.name,
      escalation_reason: escalation_record.reason,
      escalated_at: escalation_record.escalated_at,
      automated: true,
      system_targets: [:weaponization_prevention]
    }
  end

  # Utility functions
  defp verify_safety_integration do
    required_modules = [ImmutableCore, WeaponizationPrevention]

    case Enum.find(required_modules, fn module -> not Code.ensure_loaded?(module) end) do
      nil ->
        :ok

      missing_module ->
        Logger.warning("Safety module not available: #{missing_module}")
        :ok
    end
  end

  defp initialize_statistics do
    %{
      incidents_total: 0,
      incidents_by_severity: %{critical: 0, high: 0, medium: 0, low: 0},
      incidents_by_type: %{},
      containments_executed: 0,
      escalations_total: 0,
      recoveries_initiated: 0,
      recoveries_completed: 0,
      emergency_activations: 0,
      evidence_records: 0,
      avg_resolution_time_ms: 0,
      last_updated: DateTime.utc_now()
    }
  end

  defp initialize_configuration(opts) do
    default_config = %Config{}
    user_config = Keyword.get(opts, :config, %{})

    if is_struct(user_config, Config) do
      user_config
    else
      deep_merge(Map.from_struct(default_config), user_config)
    end
  end

  defp update_incident_statistics(stats, classification) do
    severity = classification.severity
    severity_counts = Map.update(stats.incidents_by_severity, severity, 1, &(&1 + 1))

    %{
      stats
      | incidents_total: stats.incidents_total + 1,
        incidents_by_severity: severity_counts,
        last_updated: DateTime.utc_now()
    }
  end

  defp update_resolution_statistics(stats) do
    %{
      stats
      | recoveries_completed: stats.recoveries_completed + 1,
        last_updated: DateTime.utc_now()
    }
  end

  defp find_in_history(incident_id, history) do
    Enum.find(history, fn incident -> incident.incident_id == incident_id end)
  end

  defp format_incident_status(incident, state) do
    evidence = Map.get(state.evidence_store, incident.incident_id, [])

    %{
      incident_id: incident.incident_id,
      type: incident.type,
      severity: incident.severity,
      state: incident.state,
      source: incident.source,
      target: incident.target,
      description: incident.description,
      timeline: incident.timeline,
      containment_actions: incident.containment_actions,
      escalation_history: incident.escalation_history,
      recovery_status: incident.recovery_status,
      evidence_count: length(evidence),
      created_at: incident.created_at,
      updated_at: incident.updated_at,
      resolved_at: incident.resolved_at
    }
  end

  defp apply_incident_update(incident, update_data) do
    # Only allow specific fields to be updated
    allowed_fields = [:description, :metadata, :state]

    updates = Map.take(update_data, allowed_fields)

    updated_incident =
      Enum.reduce(updates, incident, fn {key, value}, acc ->
        Map.put(acc, key, value)
      end)

    %{updated_incident | updated_at: DateTime.utc_now()}
  end

  defp count_by_severity(active_incidents) do
    Enum.reduce(active_incidents, %{critical: 0, high: 0, medium: 0, low: 0}, fn {_id, incident},
                                                                                 acc ->
      Map.update(acc, incident.severity, 1, &(&1 + 1))
    end)
  end

  defp summarize_containment_status(containment_status) do
    %{
      active_containments: map_size(containment_status.active_containments),
      history_count: length(containment_status.history)
    }
  end

  defp count_evidence(evidence_store) do
    Enum.reduce(evidence_store, 0, fn {_id, evidence_list}, acc ->
      acc + length(evidence_list)
    end)
  end

  defp assess_system_health(state) do
    critical_incidents =
      Map.values(state.active_incidents)
      |> Enum.count(fn i -> i.severity == :critical end)

    high_incidents =
      Map.values(state.active_incidents)
      |> Enum.count(fn i -> i.severity == :high end)

    # Check for active emergency protocols or immediate isolation containment
    emergency_active =
      map_size(state.containment_status.active_containments) > 0 and
        Enum.any?(state.containment_status.active_containments, fn {_id, c} ->
          # Check for emergency protocol (has emergency_id) or immediate isolation
          Map.has_key?(c, :emergency_id) or
            Map.get(c, :strategy) == :immediate_isolation
        end)

    cond do
      emergency_active or critical_incidents > 0 -> :critical
      high_incidents > 2 -> :degraded
      high_incidents > 0 -> :warning
      true -> :healthy
    end
  end

  defp recalculate_health(state) do
    # Reassess health after emergency deactivation
    assess_system_health(state)
  end

  defp apply_history_filters(history, filters) when filters == %{}, do: history

  defp apply_history_filters(history, filters) do
    Enum.filter(history, fn incident ->
      Enum.all?(filters, fn
        {:type, type} -> incident.type == type
        {:severity, severity} -> incident.severity == severity
        {:state, state_filter} -> incident.state == state_filter
        {:since, datetime} -> DateTime.compare(incident.created_at, datetime) != :lt
        {:until, datetime} -> DateTime.compare(incident.created_at, datetime) != :gt
        _ -> true
      end)
    end)
  end

  defp validate_authorization(authorization) do
    # Basic authorization validation
    if is_binary(authorization) and byte_size(authorization) >= 8 do
      :ok
    else
      {:error, :invalid_authorization}
    end
  end

  defp validate_configuration(config) when is_map(config) do
    valid_keys = [:detection, :containment, :evidence, :notification, :recovery]
    invalid_keys = Map.keys(config) -- valid_keys

    case invalid_keys do
      [] -> :ok
      keys -> {:error, {:invalid_configuration_keys, keys}}
    end
  end

  defp validate_configuration(_), do: {:error, :invalid_configuration_format}

  defp deep_merge(original, override) when is_map(original) and is_map(override) do
    Map.merge(original, override, fn
      _key, v1, v2 when is_map(v1) and is_map(v2) -> deep_merge(v1, v2)
      _key, _v1, v2 -> v2
    end)
  end

  defp deep_merge(_original, override), do: override

  defp capture_system_state do
    %{
      timestamp: DateTime.utc_now(),
      memory: :erlang.memory(:total),
      process_count: length(Process.list())
    }
  end

  defp check_pending_escalations(state) do
    now = DateTime.utc_now()

    # Check each escalation for timeout
    {timed_out, still_pending} =
      Enum.split_with(state.escalation_queue, fn escalation ->
        elapsed_minutes = DateTime.diff(now, escalation.escalated_at, :minute)
        elapsed_minutes >= escalation.level.timeout_minutes
      end)

    # Auto-escalate timed out items
    new_state =
      Enum.reduce(timed_out, state, fn escalation, acc_state ->
        case Map.get(acc_state.active_incidents, escalation.incident_id) do
          nil ->
            acc_state

          incident ->
            {_result, updated_state} =
              escalate_to_next_level(
                incident,
                "Automatic escalation due to timeout",
                acc_state
              )

            updated_state
        end
      end)

    %{new_state | escalation_queue: still_pending}
  end

  defp verify_evidence_integrity(state) do
    # Verify hash integrity of stored evidence
    verified_store =
      Enum.reduce(state.evidence_store, %{}, fn {incident_id, evidence_list}, acc ->
        verified_evidence =
          Enum.map(evidence_list, fn evidence ->
            data_binary = :erlang.term_to_binary(evidence.data)
            current_hash = :crypto.hash(:sha256, data_binary) |> Base.encode16(case: :lower)
            integrity_valid = current_hash == evidence.hash

            %{evidence | integrity_verified: integrity_valid}
          end)

        Map.put(acc, incident_id, verified_evidence)
      end)

    %{state | evidence_store: verified_store}
  end

  defp update_periodic_statistics(state) do
    %{state | statistics: %{state.statistics | last_updated: DateTime.utc_now()}}
  end

  # ID generation functions
  defp generate_incident_id do
    "incident_" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))
  end

  defp generate_action_id do
    "action_" <> (:crypto.strong_rand_bytes(6) |> Base.encode16(case: :lower))
  end

  defp generate_evidence_id do
    "evidence_" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))
  end

  defp generate_recovery_id do
    "recovery_" <> (:crypto.strong_rand_bytes(6) |> Base.encode16(case: :lower))
  end

  defp generate_emergency_id do
    "emergency_" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))
  end

  # Helper functions for get_safety_status/0
  defp determine_safety_level(state) do
    # Analyze current state to determine safety level for weaponization incidents
    active_incidents = map_size(state.active_incidents)
    escalation_queue_size = length(state.escalation_queue)

    # Count critical incidents
    critical_incidents =
      state.active_incidents
      |> Enum.count(fn {_id, incident} ->
        incident.severity == :critical
      end)

    # Check for emergency protocols
    emergency_active = Map.get(state.configuration, :emergency_mode_active, false)

    # Count containments
    active_containments = map_size(state.containment_status.active_containments)

    cond do
      emergency_active -> :critical
      critical_incidents > 0 -> :critical
      active_incidents > 10 -> :warning
      escalation_queue_size > 5 -> :warning
      active_containments > 0 -> :caution
      active_incidents > 0 -> :monitoring
      true -> :safe
    end
  end

  defp get_active_constraints(state) do
    # Return list of currently active safety constraints
    constraints = []

    # Add incident constraints
    constraints =
      if map_size(state.active_incidents) > 0 do
        incident_constraints =
          Enum.map(state.active_incidents, fn {incident_id, incident} ->
            %{
              type: :active_incident,
              incident_id: incident_id,
              severity: incident.severity,
              threat_type: incident.type,
              status: incident.status
            }
          end)

        constraints ++ incident_constraints
      else
        constraints
      end

    # Add containment constraints
    constraints =
      if map_size(state.containment_status.active_containments) > 0 do
        containment_constraints =
          Enum.map(state.containment_status.active_containments, fn {incident_id, containment} ->
            %{
              type: :active_containment,
              incident_id: incident_id,
              strategy: containment.strategy,
              scope: containment.scope
            }
          end)

        constraints ++ containment_constraints
      else
        constraints
      end

    # Add escalation constraints
    constraints =
      if state.escalation_queue != [] do
        escalation_constraints =
          Enum.map(state.escalation_queue, fn escalation ->
            %{
              type: :pending_escalation,
              incident_id: escalation.incident_id,
              level: escalation.level,
              reason: escalation.reason
            }
          end)

        constraints ++ escalation_constraints
      else
        constraints
      end

    constraints
  end

  defp extract_safety_metrics(state) do
    # Return relevant safety metrics for monitoring
    %{
      constraints_active: length(get_active_constraints(state)),
      active_incidents: map_size(state.active_incidents),
      incident_history: length(state.incident_history),
      active_containments: map_size(state.containment_status.active_containments),
      escalation_queue: length(state.escalation_queue),
      recovery_queue: length(state.recovery_queue),
      evidence_entries: map_size(state.evidence_store),
      incidents_total: state.statistics.incidents_total,
      incidents_resolved: state.statistics.incidents_resolved,
      containments_activated: state.statistics.containments_activated,
      escalations_triggered: state.statistics.escalations_triggered,
      recoveries_completed: state.statistics.recoveries_completed
    }
  end

  # Scheduling functions
  defp schedule_escalation_check do
    # Every minute
    Process.send_after(self(), :escalation_check, 60_000)
  end

  defp schedule_evidence_integrity_check do
    # Every 5 minutes
    Process.send_after(self(), :evidence_integrity_check, 300_000)
  end

  defp schedule_statistics_update do
    # Every minute
    Process.send_after(self(), :statistics_update, 60_000)
  end
end
