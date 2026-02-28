defmodule Prismatic.Transcendence.SafetyModule do
  @moduledoc """
  Safety Module Behaviour - Contract for transcendence safety systems

  Defines the required interface for all safety modules within the
  Prismatic Transcendence Architecture.

  ## Safety Contract

  All safety modules must implement:
  - Emergency containment capabilities
  - Real-time monitoring and assessment
  - Configurable safety boundaries
  - Health status reporting

  ## Implementation Requirements

  - Response time: <100ms for critical safety decisions
  - Reliability: >99.99% uptime during transcendence operations
  - Failure mode: Fail-safe (default to maximum containment)
  - Integration: Compatible with transcendence supervision tree

  ## Usage

      defmodule MySafetyModule do
        @behaviour Prismatic.Transcendence.SafetyModule

        @impl true
        def setup_safety(config) do
          # Initialize safety systems
          {:ok, safety_ref}
        end

        @impl true
        def assess_safety(safety_ref, data) do
          # Real-time safety assessment
          :safe | :warning | :critical | :emergency
        end

        # ... implement other callbacks
      end

  """

  @type safety_ref :: term()
  @type safety_config :: map()
  @type safety_status :: :safe | :warning | :critical | :emergency
  @type safety_data :: map()
  @type safety_metrics :: map()

  @doc """
  Setup safety monitoring systems.

  Initializes the safety module with the given configuration
  and returns a reference for subsequent operations.

  ## Parameters

  - `config` - Safety configuration map containing:
    - `:thresholds` - Safety threshold values
    - `:monitoring_interval` - Monitoring frequency in ms
    - `:emergency_protocols` - Emergency response procedures

  ## Returns

  - `{:ok, safety_ref}` - Success with safety reference
  - `{:error, reason}` - Setup failed
  """
  @callback setup_safety(config :: safety_config()) ::
              {:ok, safety_ref()} | {:error, term()}

  @doc """
  Assess current safety status.

  Performs real-time safety assessment based on provided data
  and returns current safety status level.

  ## Parameters

  - `safety_ref` - Reference from setup_safety/1
  - `data` - Current system data for assessment

  ## Returns

  Safety status level:
  - `:safe` - All systems operating within safe parameters
  - `:warning` - Approaching safety boundaries, increased monitoring
  - `:critical` - Safety boundaries breached, containment required
  - `:emergency` - Immediate shutdown required
  """
  @callback assess_safety(safety_ref :: safety_ref(), data :: safety_data()) ::
              safety_status()

  @doc """
  Execute emergency containment.

  Immediately execute emergency containment procedures
  to ensure system safety. This is a blocking operation
  that must complete within 100ms.

  ## Parameters

  - `safety_ref` - Reference from setup_safety/1
  - `reason` - Emergency trigger reason

  ## Returns

  - `:ok` - Containment successful
  - `{:error, reason}` - Containment failed (system compromised)
  """
  @callback emergency_containment(safety_ref :: safety_ref(), reason :: term()) ::
              :ok | {:error, term()}

  @doc """
  Get current safety metrics.

  Returns comprehensive safety metrics for monitoring
  and analysis purposes.

  ## Parameters

  - `safety_ref` - Reference from setup_safety/1

  ## Returns

  Map containing safety metrics:
  - `:status` - Current safety status
  - `:uptime` - Module uptime in seconds
  - `:assessments_count` - Total safety assessments performed
  - `:containments_count` - Emergency containments executed
  - `:response_times` - Response time statistics
  """
  @callback get_safety_metrics(safety_ref :: safety_ref()) ::
              safety_metrics()

  @doc """
  Health check for safety module.

  Verifies the safety module is functioning correctly
  and ready for transcendence operations.

  ## Parameters

  - `safety_ref` - Reference from setup_safety/1

  ## Returns

  - `:healthy` - Module fully operational
  - `{:degraded, reason}` - Module operational but degraded
  - `{:unhealthy, reason}` - Module not operational
  """
  @callback health_check(safety_ref :: safety_ref()) ::
              :healthy | {:degraded, term()} | {:unhealthy, term()}

  @optional_callbacks [
    emergency_containment: 2,
    get_safety_metrics: 1,
    health_check: 1
  ]
end
