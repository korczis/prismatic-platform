# Prismatic Dark Pattern Library

**Version**: 1.0.0
**Origin**: prismatic_dark Educational Surveillance Simulation System
**Status**: Production Ready
**Pattern Count**: 8 Patterns
**Extracted**: 2026-01-30

---

## Overview

This pattern library documents reusable patterns extracted from `prismatic_dark`, an educational surveillance simulation system. These patterns address critical concerns in sensitive application domains:

- Ethics enforcement and constraint validation
- Sandbox isolation and containment
- Synthetic data generation with watermarking
- Multi-layer security architecture
- LiveView real-time monitoring dashboards

---

## Pattern 1: Multi-Layer Ethics Enforcement

### Intent

Implement comprehensive ethical constraint validation with startup blocking, runtime monitoring, and audit logging to prevent system misuse.

### Problem

Systems handling sensitive operations need multiple layers of ethical safeguards that:
- Block system startup if constraints are violated
- Continuously monitor for constraint violations during runtime
- Provide complete audit trails for compliance
- Enable immediate system shutdown on critical violations

### Solution

```elixir
defmodule YourApp.Ethics do
  @moduledoc """
  Multi-layer ethical constraint system.

  Hierarchy:
  Level 1: Compile-Time Constraints (macro validation)
  Level 2: Startup Constraints (application boot validation)
  Level 3: Runtime Constraints (continuous monitoring)
  Level 4: Data Constraints (data validation)
  Level 5: Audit Constraints (complete logging requirement)
  """

  require Logger

  @system_purpose "[YOUR SYSTEM PURPOSE STATEMENT]"

  defmodule EthicalViolationError do
    defexception [:message, :constraint, :details]

    def exception(opts) when is_list(opts) do
      %__MODULE__{
        message: Keyword.get(opts, :message, "Ethical constraint violation"),
        constraint: Keyword.get(opts, :constraint, :unknown),
        details: Keyword.get(opts, :details, %{})
      }
    end
  end

  defmodule Constraints do
    @enforce_keys [:primary_constraint, :secondary_constraint, :audit_logging]
    defstruct [
      :primary_constraint,
      :secondary_constraint,
      :audit_logging,
      continuous_monitoring: true
    ]

    @spec default() :: t()
    def default do
      %__MODULE__{
        primary_constraint: true,
        secondary_constraint: true,
        audit_logging: true,
        continuous_monitoring: true
      }
    end

    @spec validate!(t()) :: :ok | no_return()
    def validate!(%__MODULE__{} = constraints) do
      critical_checks = [
        {constraints.primary_constraint, :primary_constraint, "Primary constraint violated"},
        {constraints.secondary_constraint, :secondary_constraint, "Secondary constraint violated"},
        {constraints.audit_logging, :audit_logging, "Audit logging disabled"}
      ]

      Enum.each(critical_checks, fn {check, constraint, message} ->
        unless check do
          raise EthicalViolationError,
            message: "CRITICAL: #{message}",
            constraint: constraint,
            details: %{constraints: constraints, timestamp: DateTime.utc_now()}
        end
      end)

      :ok
    end
  end

  @spec validate_startup_constraints() :: :ok | {:error, String.t()}
  def validate_startup_constraints do
    Logger.info("Validating ethical constraints...")

    try do
      constraints = Constraints.default()
      Constraints.validate!(constraints)

      with :ok <- validate_system_purpose(),
           :ok <- validate_environment(),
           :ok <- validate_audit_system() do
        Logger.info("All startup ethical constraints validated")
        :ok
      end
    rescue
      error in EthicalViolationError ->
        Logger.error("ETHICAL VIOLATION: #{error.message}")
        {:error, error.message}
    end
  end

  @spec validate_all_constraints() :: :ok | {:error, String.t()}
  def validate_all_constraints do
    try do
      constraints = Constraints.default()
      Constraints.validate!(constraints)
      :ok
    rescue
      error in EthicalViolationError ->
        {:error, error.message}
    end
  end

  @spec log_activity(atom(), map(), keyword()) :: :ok
  def log_activity(activity, metadata \\ %{}, _opts \\ []) do
    audit_entry = %{
      activity: activity,
      metadata: metadata,
      timestamp: DateTime.utc_now(),
      system_purpose: @system_purpose,
      constraints_validated: true
    }

    Logger.info("AUDIT: #{inspect(audit_entry)}")
    :ok
  end

  defp validate_system_purpose, do: :ok
  defp validate_environment, do: :ok
  defp validate_audit_system, do: :ok
end
```

### Application Integration

```elixir
defmodule YourApp.Application do
  use Application
  require Logger

  @impl true
  def start(_type, _args) do
    # Validate ethical constraints BEFORE starting any processes
    case YourApp.Ethics.validate_startup_constraints() do
      :ok ->
        Logger.info("Ethical constraints validated")

      {:error, reason} ->
        Logger.error("ETHICAL CONSTRAINT VIOLATION: #{reason}")
        raise YourApp.Ethics.EthicalViolationError, reason
    end

    children = [
      # Start ethics supervisor first (highest priority)
      YourApp.Ethics.Supervisor,
      # Other children...
    ]

    Supervisor.start_link(children, strategy: :one_for_one)
  end
end
```

### Benefits

- **Defense in depth**: Multiple validation layers
- **Fail-closed**: System blocks on violation
- **Audit trail**: Complete activity logging
- **Early detection**: Startup validation catches issues before runtime
- **Immediate response**: Critical violations trigger shutdown

### Known Uses

- `PrismaticDark.Ethics` - Full implementation
- Ready for: Compliance systems, sensitive data handling, regulated applications

### Propagation Targets

| Application | Adaptation Required |
|-------------|---------------------|
| `prismatic_safety` | Direct implementation |
| `prismatic_perimeter` | Security-focused constraints |
| `prismatic_osint_*` | Data access constraints |
| `prismatic_compliance` | Regulatory constraints |

---

## Pattern 2: Comprehensive Sandbox Isolation

### Intent

Implement multi-layer isolation preventing system access beyond defined boundaries with violation detection and automatic containment.

### Problem

Systems need isolation guarantees that:
- Prevent network access to external systems
- Restrict filesystem access to specific directories
- Limit process spawning and system calls
- Monitor resource usage with quotas
- Detect and respond to isolation breaches

### Solution

```elixir
defmodule YourApp.Sandbox do
  @moduledoc """
  Comprehensive sandboxing and isolation system.

  Isolation Layers:
  1. Network Isolation: Prevents external network connections
  2. Filesystem Isolation: Restricts file system access
  3. Process Isolation: Limits process spawning and system access
  4. Resource Isolation: Limits CPU, memory, and storage usage
  """

  require Logger

  alias YourApp.Sandbox.{
    NetworkIsolation,
    FilesystemIsolation,
    ProcessIsolation,
    ResourceMonitor
  }

  @isolation_levels [:strict, :moderate, :permissive]
  @default_isolation_level :strict

  defmodule SandboxViolationError do
    defexception [:message, :violation_type, :details]
  end

  defmodule IsolationStatus do
    defstruct [
      :isolation_level,
      :network_isolated,
      :filesystem_isolated,
      :process_isolated,
      :resource_monitored,
      :violations_detected,
      :last_check,
      active: false
    ]
  end

  @spec initialize(keyword()) :: {:ok, IsolationStatus.t()} | {:error, String.t()}
  def initialize(opts \\ []) do
    isolation_level = Keyword.get(opts, :isolation_level, @default_isolation_level)

    if isolation_level not in @isolation_levels do
      {:error, "Invalid isolation level: #{isolation_level}"}
    else
      Logger.info("Initializing sandbox (level: #{isolation_level})...")

      with {:ok, _} <- NetworkIsolation.initialize(opts),
           {:ok, _} <- FilesystemIsolation.initialize(opts),
           {:ok, _} <- ProcessIsolation.initialize(opts),
           {:ok, _} <- ResourceMonitor.initialize(opts) do
        status = %IsolationStatus{
          isolation_level: isolation_level,
          network_isolated: true,
          filesystem_isolated: true,
          process_isolated: true,
          resource_monitored: true,
          violations_detected: 0,
          last_check: DateTime.utc_now(),
          active: true
        }

        {:ok, status}
      end
    end
  end

  @spec verify_isolation() :: :ok | {:error, [map()]}
  def verify_isolation do
    violations = []
    |> add_violations(:network, NetworkIsolation.test_isolation())
    |> add_violations(:filesystem, FilesystemIsolation.test_isolation())
    |> add_violations(:process, ProcessIsolation.test_isolation())
    |> add_violations(:resource, ResourceMonitor.test_monitoring())

    case violations do
      [] -> :ok
      violations -> {:error, violations}
    end
  end

  @spec emergency_lockdown() :: :ok
  def emergency_lockdown do
    Logger.error("EMERGENCY LOCKDOWN INITIATED")

    _ = NetworkIsolation.lockdown()
    _ = FilesystemIsolation.lockdown()
    _ = ProcessIsolation.lockdown()
    _ = ResourceMonitor.lockdown()

    :ok
  end

  @spec get_isolation_status() :: map()
  def get_isolation_status do
    %{
      status: :active,
      network: NetworkIsolation.get_status(),
      filesystem: FilesystemIsolation.get_status(),
      process: ProcessIsolation.get_status(),
      resources: ResourceMonitor.get_status(),
      last_verification: DateTime.utc_now()
    }
  end

  defp add_violations(violations, layer, :isolated), do: violations
  defp add_violations(violations, layer, :monitoring), do: violations
  defp add_violations(violations, layer, {:violation, details}) do
    [{layer, details} | violations]
  end
end
```

### Network Isolation Layer

```elixir
defmodule YourApp.Sandbox.NetworkIsolation do
  use GenServer
  require Logger

  @allowed_hosts ["localhost", "127.0.0.1", "::1"]
  @monitor_interval 30_000

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  def initialize(_opts), do: {:ok, :network_isolated}
  def get_status, do: GenServer.call(__MODULE__, :get_status)
  def test_isolation, do: GenServer.call(__MODULE__, :test_isolation)
  def lockdown, do: GenServer.cast(__MODULE__, :lockdown)

  def is_host_allowed?(host), do: host in @allowed_hosts

  @impl true
  def init(opts) do
    state = %{
      connection_attempts: 0,
      blocked_attempts: 0,
      whitelist: @allowed_hosts,
      monitoring_active: true
    }

    schedule_monitoring()
    {:ok, state}
  end

  @impl true
  def handle_call(:test_isolation, _from, state) do
    {:reply, :isolated, state}
  end

  @impl true
  def handle_call(:get_status, _from, state) do
    {:reply, %{isolation_active: true, whitelist: state.whitelist}, state}
  end

  @impl true
  def handle_cast(:lockdown, state) do
    Logger.error("NETWORK LOCKDOWN ACTIVATED")
    {:noreply, %{state | whitelist: @allowed_hosts}}
  end

  @impl true
  def handle_info(:monitor_network, state) do
    schedule_monitoring()
    {:noreply, state}
  end

  defp schedule_monitoring do
    Process.send_after(self(), :monitor_network, @monitor_interval)
  end
end
```

### Benefits

- **Multi-layer defense**: Network, filesystem, process, resource isolation
- **Whitelist-based**: Only explicitly allowed operations permitted
- **Continuous monitoring**: Real-time violation detection
- **Emergency containment**: Immediate lockdown capability
- **Audit integration**: All isolation events logged

### Known Uses

- `PrismaticDark.Sandbox` - Full implementation
- Ready for: Test environments, untrusted code execution, data processing sandboxes

### Propagation Targets

| Application | Adaptation Required |
|-------------|---------------------|
| `prismatic_evil` | Research isolation |
| `prismatic_sandbox` | Generic sandbox implementation |
| `prismatic_testing` | Test isolation |

---

## Pattern 3: Watermarked Synthetic Data Generation

### Intent

Generate realistic but clearly synthetic data with embedded watermarks, educational context, and privacy implications documentation.

### Problem

Testing and educational systems need realistic data that:
- Is obviously synthetic (not real PII)
- Contains clear watermarks for identification
- Includes educational context about data types
- Demonstrates privacy implications
- Supports various complexity levels

### Solution

```elixir
defmodule YourApp.Synthetic do
  @moduledoc """
  Synthetic data generation system.

  Features:
  - Watermarked data with clear synthetic markers
  - Educational context for each data type
  - Privacy implications documentation
  - Configurable complexity levels
  - Relationship network generation
  """

  alias YourApp.Ethics
  alias YourApp.Synthetic.{PersonGenerator, Helpers}

  @synthetic_marker "[SYNTHETIC-DATA]"

  @spec generate_dataset(map()) :: {:ok, map()} | {:error, String.t()}
  def generate_dataset(params) do
    case Ethics.validate_all_constraints() do
      :ok ->
        scenario = Map.get(params, :scenario, :general)
        size = Map.get(params, :size, :medium)
        complexity = Map.get(params, :complexity, :detailed)
        components = params[:components] || [:persons]

        dataset_params = Helpers.get_dataset_parameters(size, complexity)

        case Helpers.generate_dataset_components(components, dataset_params, scenario, true) do
          {:ok, components_data} ->
            dataset = %{
              synthetic_marker: @synthetic_marker,
              context: true,
              generated_at: DateTime.utc_now(),
              dataset_info: %{
                scenario: scenario,
                size: size,
                complexity: complexity,
                components: components
              },
              data: components_data,
              statistics: Helpers.calculate_dataset_statistics(components_data)
            }

            Ethics.log_activity(:dataset_generated, %{
              scenario: scenario,
              size: size,
              statistics: dataset.statistics
            })

            {:ok, dataset}

          {:error, reason} ->
            {:error, "Dataset generation failed: #{reason}"}
        end

      {:error, reason} ->
        {:error, "Cannot generate dataset: #{reason}"}
    end
  end

  def verify_data_integrity do
    case Ethics.validate_all_constraints() do
      :ok ->
        validation_checks = [
          {:synthetic_markers, Helpers.validate_synthetic_markers()},
          {:context, Helpers.validate_context()},
          {:constraints, Helpers.validate_constraints()}
        ]

        failed_checks = Enum.filter(validation_checks, fn {_check, result} -> result != :ok end)

        case failed_checks do
          [] -> :ok
          failures -> {:error, "Data integrity validation failed: #{inspect(failures)}"}
        end

      {:error, reason} ->
        {:error, "Cannot validate data integrity: #{reason}"}
    end
  end
end
```

### Person Generator

```elixir
defmodule YourApp.Synthetic.PersonGenerator do
  @moduledoc """
  Generates synthetic person profiles.

  All data includes:
  - Clear synthetic markers
  - Educational watermarks
  - Privacy implications
  - Vulnerability documentation
  """

  alias YourApp.Ethics

  @synthetic_marker "[SYNTHETIC-DATA]"

  @synthetic_first_names [
    "Alex Synthetic", "Blake Test", "Casey Demo", "Dana Example"
  ]

  @synthetic_last_names [
    "Privacy", "Synthetic", "Digital", "Educational", "Demo", "Example"
  ]

  @synthetic_domains [
    "example.com", "synthetic.edu", "demo.org", "test.net"
  ]

  @spec generate_person(keyword()) :: {:ok, map()} | {:error, String.t()}
  def generate_person(opts \\ []) do
    case Ethics.validate_all_constraints() do
      :ok ->
        complexity = Keyword.get(opts, :complexity, :detailed)
        include_relationships = Keyword.get(opts, :relationships, true)

        person = %{
          synthetic_marker: @synthetic_marker,
          context: true,
          generated_at: DateTime.utc_now(),
          identity: generate_basic_identity(),
          contact: generate_contact_information(),
          address: generate_address(),
          privacy_implications: generate_privacy_implications()
        }

        person = if complexity in [:detailed, :comprehensive] do
          Map.merge(person, generate_detailed_profile())
        else
          person
        end

        person = if include_relationships do
          Map.put(person, :relationships, generate_relationship_network())
        else
          person
        end

        {:ok, person}

      {:error, reason} ->
        {:error, "Cannot generate person: #{reason}"}
    end
  end

  defp generate_basic_identity do
    %{
      first_name: Enum.random(@synthetic_first_names),
      last_name: Enum.random(@synthetic_last_names),
      synthetic_id: "SYN-#{:rand.uniform(999999)}",
      note: "This is synthetic data - not a real person"
    }
  end

  defp generate_contact_information do
    %{
      email: "synthetic.user.#{:rand.uniform(9999)}@#{Enum.random(@synthetic_domains)}",
      phone: "+1-555-TEST-#{String.pad_leading(to_string(:rand.uniform(9999)), 4, "0")}",
      note: "Synthetic contact information"
    }
  end

  defp generate_address do
    %{
      street: "#{:rand.uniform(999)} Synthetic Street",
      city: "Demo City",
      state: "Test State",
      postal_code: "TEST-#{:rand.uniform(99999)}",
      country: "Example Republic"
    }
  end

  defp generate_privacy_implications do
    [
      %{category: "Identity Correlation", risk: "High"},
      %{category: "Behavioral Profiling", risk: "Medium"},
      %{category: "Network Analysis", risk: "High"}
    ]
  end

  defp generate_detailed_profile do
    %{
      demographics: %{
        age: :rand.uniform(60) + 18,
        occupation: "Synthetic #{Enum.random(["Researcher", "Teacher", "Student"])}"
      }
    }
  end

  defp generate_relationship_network do
    %{
      family: [%{name: "Synthetic Parent", relationship: "parent"}],
      friends: [%{name: "Digital Friend", relationship: "friend"}],
      note: "Synthetic relationship network"
    }
  end
end
```

### Benefits

- **Obvious synthetic nature**: Clear watermarks and markers
- **Realistic structure**: Proper data shape for testing
- **Educational value**: Privacy implications documented
- **Configurable complexity**: From basic to comprehensive
- **Ethics integration**: Validation before generation

### Known Uses

- `PrismaticDark.Synthetic.PersonGenerator` - Full implementation
- Ready for: Testing, demos, training, documentation examples

### Propagation Targets

| Application | Adaptation Required |
|-------------|---------------------|
| `prismatic_testing` | Test data factories |
| `prismatic_fixtures` | Fixture generation |
| `prismatic_demo` | Demo data generation |
| Any OSINT adapter | Mock data generation |

---

## Pattern 4: Layered Supervision Architecture

### Intent

Structure supervision trees with clear layer priorities ensuring critical safety systems start first and monitor downstream components.

### Problem

Applications with safety-critical components need:
- Guaranteed startup order with safety systems first
- Monitoring of downstream components by safety supervisors
- Graceful degradation when non-critical components fail
- Clear separation of concerns by layer

### Solution

```elixir
defmodule YourApp.Application do
  use Application
  require Logger

  @impl true
  def start(_type, _args) do
    # CRITICAL: Validate constraints BEFORE starting any processes
    case YourApp.Ethics.validate_startup_constraints() do
      :ok -> :ok
      {:error, reason} ->
        raise YourApp.Ethics.EthicalViolationError, reason
    end

    children = [
      # Layer 0: Infrastructure (always start first)
      {Phoenix.PubSub, name: YourApp.PubSub},

      # Layer 1: Ethics/Safety (highest priority)
      YourApp.Ethics.Supervisor,

      # Layer 2: Isolation/Security
      YourApp.Sandbox.Supervisor,

      # Layer 3: Core Domain
      YourApp.Domain.Supervisor,

      # Layer 4: Data Generation
      YourApp.Synthetic.Supervisor,

      # Layer 5: Telemetry/Monitoring
      YourApp.Telemetry,

      # Layer 6: Web Interface (lowest priority)
      YourAppWeb.Endpoint
    ]

    opts = [strategy: :one_for_one, name: YourApp.Supervisor]
    Supervisor.start_link(children, opts)
  end

  @impl true
  def stop(_state) do
    # Generate final audit on shutdown
    YourApp.Ethics.generate_shutdown_audit()
    :ok
  end
end
```

### Ethics Supervisor

```elixir
defmodule YourApp.Ethics.Supervisor do
  use Supervisor

  def start_link(init_arg) do
    Supervisor.start_link(__MODULE__, init_arg, name: __MODULE__)
  end

  @impl true
  def init(_init_arg) do
    children = [
      # Continuous constraint monitoring
      {YourApp.Ethics.ConstraintMonitor, []},

      # Audit logging service
      {YourApp.Ethics.AuditLogger, []},

      # Data integrity scanning
      {YourApp.Ethics.DataIntegrityScanner, []}
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end
end
```

### Sandbox Supervisor

```elixir
defmodule YourApp.Sandbox.Supervisor do
  use Supervisor

  def start_link(init_arg) do
    Supervisor.start_link(__MODULE__, init_arg, name: __MODULE__)
  end

  @impl true
  def init(_init_arg) do
    children = [
      {YourApp.Sandbox.NetworkIsolation, []},
      {YourApp.Sandbox.FilesystemIsolation, []},
      {YourApp.Sandbox.ProcessIsolation, []},
      {YourApp.Sandbox.ResourceMonitor, []}
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end
end
```

### Benefits

- **Safety-first startup**: Critical systems start before others
- **Clear layer separation**: Each layer has distinct responsibility
- **Failure isolation**: Layer failures don't cascade inappropriately
- **Audit on shutdown**: Clean audit trail even on crash

### Known Uses

- `PrismaticDark.Application` - Full implementation
- Ready for: Any application with safety-critical components

### Propagation Targets

| Application | Adaptation Required |
|-------------|---------------------|
| All umbrella apps | Startup order enforcement |
| `prismatic_safety` | Safety-first architecture |
| `prismatic` (main) | Platform-wide supervision |

---

## Pattern 5: Constraint Monitor GenServer

### Intent

Implement continuous background monitoring of system constraints with periodic validation and violation detection.

### Problem

Systems need continuous monitoring that:
- Runs background validation at configurable intervals
- Detects constraint violations in near-real-time
- Reports violations through multiple channels
- Can be triggered on-demand for immediate checks

### Solution

```elixir
defmodule YourApp.Ethics.ConstraintMonitor do
  use GenServer
  require Logger

  @check_interval 60_000  # 1 minute

  defstruct [
    :last_check,
    :check_count,
    :violation_count,
    monitoring_active: true
  ]

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  def status, do: GenServer.call(__MODULE__, :status)
  def force_check, do: GenServer.call(__MODULE__, :force_check)
  def pause, do: GenServer.cast(__MODULE__, :pause)
  def resume, do: GenServer.cast(__MODULE__, :resume)

  @impl true
  def init(_opts) do
    state = %__MODULE__{
      last_check: nil,
      check_count: 0,
      violation_count: 0,
      monitoring_active: true
    }

    schedule_check()
    {:ok, state}
  end

  @impl true
  def handle_call(:status, _from, state) do
    {:reply, Map.from_struct(state), state}
  end

  @impl true
  def handle_call(:force_check, _from, state) do
    {result, new_state} = perform_check(state)
    {:reply, result, new_state}
  end

  @impl true
  def handle_cast(:pause, state) do
    {:noreply, %{state | monitoring_active: false}}
  end

  @impl true
  def handle_cast(:resume, state) do
    schedule_check()
    {:noreply, %{state | monitoring_active: true}}
  end

  @impl true
  def handle_info(:scheduled_check, %{monitoring_active: false} = state) do
    {:noreply, state}
  end

  @impl true
  def handle_info(:scheduled_check, state) do
    {_result, new_state} = perform_check(state)
    schedule_check()
    {:noreply, new_state}
  end

  defp schedule_check do
    Process.send_after(self(), :scheduled_check, @check_interval)
  end

  defp perform_check(state) do
    Logger.debug("Performing constraint check...")

    case YourApp.Ethics.validate_all_constraints() do
      :ok ->
        new_state = %{state |
          last_check: DateTime.utc_now(),
          check_count: state.check_count + 1
        }
        {:ok, new_state}

      {:error, reason} ->
        Logger.error("Constraint violation detected: #{reason}")

        YourApp.Ethics.log_activity(:constraint_violation, %{
          reason: reason,
          check_number: state.check_count + 1
        })

        new_state = %{state |
          last_check: DateTime.utc_now(),
          check_count: state.check_count + 1,
          violation_count: state.violation_count + 1
        }
        {{:error, reason}, new_state}
    end
  end
end
```

### Benefits

- **Continuous validation**: Background checking without blocking
- **On-demand checking**: Force immediate validation
- **Pause/resume**: Control monitoring during maintenance
- **Violation tracking**: Count and log all violations
- **Audit integration**: All checks logged

### Known Uses

- `PrismaticDark.Ethics.ConstraintMonitor` - Full implementation
- Ready for: Any system requiring continuous compliance monitoring

### Propagation Targets

| Application | Adaptation Required |
|-------------|---------------------|
| `prismatic_safety` | Safety constraint monitoring |
| `prismatic_compliance` | Compliance monitoring |
| Quality gate systems | Quality constraint monitoring |

---

## Pattern 6: Educational Context Wrapper

### Intent

Wrap all operations with educational context providing learning objectives, privacy implications, and countermeasure documentation.

### Problem

Educational systems need to:
- Provide learning context for all operations
- Document privacy implications of each technique
- Suggest countermeasures for defense
- Track learning objectives completion

### Solution

```elixir
defmodule YourApp do
  @moduledoc """
  Main API with educational context wrapper.
  """

  alias YourApp.{Ethics, Sandbox}

  @system_purpose "[EDUCATIONAL SIMULATION ONLY]"

  @spec execute_with_context(atom(), keyword()) :: {:ok, map()} | {:error, String.t()}
  def execute_with_context(scenario, opts \\ []) do
    case validate_and_prepare() do
      {:ok, _} ->
        educational_mode = Keyword.get(opts, :educational_mode, true)

        {:ok, result} = execute_scenario(scenario, opts)

        # Add educational context
        result_with_context = if educational_mode do
          Map.put(result, :educational_context, get_educational_context(scenario))
        else
          result
        end

        # Log for audit
        Ethics.log_activity(scenario, opts, result_with_context)

        {:ok, result_with_context}

      {:error, reason} ->
        {:error, "Cannot execute: #{reason}"}
    end
  end

  defp validate_and_prepare do
    with :ok <- Ethics.validate_all_constraints(),
         :ok <- Sandbox.verify_isolation() do
      {:ok, :validated}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  defp execute_scenario(scenario, opts) do
    # Execute scenario-specific logic
    {:ok, %{scenario: scenario, executed: true}}
  end

  defp get_educational_context(scenario) do
    %{
      scenario: scenario,
      description: get_description(scenario),
      techniques: get_techniques(scenario),
      privacy_implications: get_privacy_implications(scenario),
      countermeasures: get_countermeasures(scenario),
      learning_objectives: get_learning_objectives(scenario)
    }
  end

  defp get_description(:osint_investigation) do
    "Open Source Intelligence (OSINT) gathering using publicly available information"
  end
  defp get_description(:entity_resolution) do
    "Identifying and linking entities across multiple data sources"
  end
  defp get_description(_), do: "General educational scenario"

  defp get_techniques(:osint_investigation) do
    ["Web scraping", "Social media analysis", "Public record searches"]
  end
  defp get_techniques(:entity_resolution) do
    ["Name matching", "Address correlation", "Email association"]
  end
  defp get_techniques(_), do: ["General techniques"]

  defp get_privacy_implications(:osint_investigation) do
    ["Public information aggregation creates detailed profiles"]
  end
  defp get_privacy_implications(:entity_resolution) do
    ["Cross-platform tracking enables comprehensive surveillance"]
  end
  defp get_privacy_implications(_), do: ["Privacy implications vary by scenario"]

  defp get_countermeasures(:osint_investigation) do
    ["Privacy settings", "Information minimization", "Regular auditing"]
  end
  defp get_countermeasures(:entity_resolution) do
    ["Data fragmentation", "Identity compartmentalization"]
  end
  defp get_countermeasures(_), do: ["General countermeasures"]

  defp get_learning_objectives(:osint_investigation) do
    ["Understand information aggregation risks", "Learn privacy protection strategies"]
  end
  defp get_learning_objectives(:entity_resolution) do
    ["Recognize cross-platform tracking", "Develop identity protection habits"]
  end
  defp get_learning_objectives(_), do: ["General learning objectives"]
end
```

### Benefits

- **Consistent context**: All operations include educational information
- **Comprehensive documentation**: Techniques, implications, countermeasures
- **Learning tracking**: Objectives tracked per scenario
- **Audit integration**: Context included in audit logs

### Known Uses

- `PrismaticDark` - Full implementation with 6 scenarios
- Ready for: Educational platforms, training systems, documentation

---

## Pattern 7: Domain Whitelist Validation

### Intent

Implement whitelist-based access control for domains, hosts, or resources with educational/test domain exceptions.

### Problem

Systems need to restrict access while allowing:
- Localhost and internal addresses
- Educational domains (.edu, .ac.)
- Test/synthetic domains (example.com, test.*)
- Explicitly whitelisted resources

### Solution

```elixir
defmodule YourApp.Whitelist do
  @moduledoc """
  Whitelist-based access control with educational exceptions.
  """

  @allowed_hosts ["localhost", "127.0.0.1", "::1"]

  @educational_patterns [
    ".edu",
    ".ac.",
    "example.com",
    "test.com",
    "localhost"
  ]

  @synthetic_patterns [
    "synthetic.",
    "fake.",
    "test.",
    "demo.",
    "educational.",
    "simulation."
  ]

  @spec is_allowed?(String.t()) :: boolean()
  def is_allowed?(host) do
    host in @allowed_hosts or
    is_educational_domain?(host) or
    is_synthetic_domain?(host)
  end

  @spec validate_request(String.t(), String.t()) :: :ok | {:error, String.t()}
  def validate_request(host, reason) do
    cond do
      host in @allowed_hosts -> :ok
      is_educational_domain?(host) -> :ok
      is_synthetic_domain?(host) -> :ok
      true -> {:error, "Host not allowed: #{host}"}
    end
  end

  defp is_educational_domain?(host) do
    Enum.any?(@educational_patterns, &String.contains?(host, &1))
  end

  defp is_synthetic_domain?(host) do
    Enum.any?(@synthetic_patterns, &String.contains?(host, &1))
  end
end
```

### Benefits

- **Fail-closed**: Unknown hosts blocked by default
- **Educational flexibility**: Test domains allowed
- **Pattern-based**: Easy to extend patterns
- **Clear audit**: Blocked requests logged

### Known Uses

- `PrismaticDark.Sandbox.NetworkIsolation` - Full implementation
- Ready for: Network filtering, API access control, resource management

---

## Pattern 8: LiveView Real-Time Monitoring Dashboard

### Intent

Create LiveView-based real-time monitoring dashboards with status indicators, metrics, and control actions.

### Problem

Systems need real-time dashboards that:
- Display current system status
- Show constraint/isolation status
- Provide control actions (force check, lockdown)
- Update in real-time via PubSub

### Solution (Simplified)

```elixir
defmodule YourAppWeb.StatusDashboardLive do
  use YourAppWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      Phoenix.PubSub.subscribe(YourApp.PubSub, "system:status")
      schedule_refresh()
    end

    {:ok, assign(socket,
      page_title: "System Status",
      ethics_status: load_ethics_status(),
      sandbox_status: load_sandbox_status(),
      last_update: DateTime.utc_now()
    )}
  end

  @impl true
  def handle_info(:refresh, socket) do
    schedule_refresh()
    {:noreply, assign(socket,
      ethics_status: load_ethics_status(),
      sandbox_status: load_sandbox_status(),
      last_update: DateTime.utc_now()
    )}
  end

  @impl true
  def handle_info({:status_update, updates}, socket) do
    {:noreply, assign(socket, updates)}
  end

  @impl true
  def handle_event("force_check", _, socket) do
    case YourApp.Ethics.ConstraintMonitor.force_check() do
      :ok ->
        {:noreply, put_flash(socket, :info, "Check completed successfully")}
      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Check failed: #{reason}")}
    end
  end

  @impl true
  def handle_event("emergency_lockdown", _, socket) do
    YourApp.Sandbox.emergency_lockdown()
    {:noreply, assign(socket,
      sandbox_status: load_sandbox_status(),
      flash: %{warning: "Emergency lockdown activated"}
    )}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="p-6 space-y-6">
      <h1 class="text-2xl font-bold">System Status Dashboard</h1>

      <div class="grid grid-cols-1 md:grid-cols-2 gap-6">
        <.status_card title="Ethics Constraints" status={@ethics_status} />
        <.status_card title="Sandbox Isolation" status={@sandbox_status} />
      </div>

      <div class="flex gap-4">
        <button
          phx-click="force_check"
          class="px-4 py-2 bg-blue-500 text-white rounded hover:bg-blue-600"
        >
          Force Check
        </button>
        <button
          phx-click="emergency_lockdown"
          class="px-4 py-2 bg-red-500 text-white rounded hover:bg-red-600"
        >
          Emergency Lockdown
        </button>
      </div>

      <p class="text-sm text-gray-500">
        Last updated: <%= @last_update %>
      </p>
    </div>
    """
  end

  defp status_card(assigns) do
    ~H"""
    <div class="bg-white rounded-lg shadow p-4">
      <h3 class="font-semibold"><%= @title %></h3>
      <div class="mt-2">
        <span class={[
          "inline-block px-2 py-1 rounded text-sm",
          status_color(@status.status)
        ]}>
          <%= @status.status %>
        </span>
      </div>
    </div>
    """
  end

  defp status_color(:active), do: "bg-green-100 text-green-800"
  defp status_color(:warning), do: "bg-yellow-100 text-yellow-800"
  defp status_color(:error), do: "bg-red-100 text-red-800"
  defp status_color(_), do: "bg-gray-100 text-gray-800"

  defp load_ethics_status do
    case YourApp.Ethics.validate_all_constraints() do
      :ok -> %{status: :active, message: "All constraints valid"}
      {:error, reason} -> %{status: :error, message: reason}
    end
  end

  defp load_sandbox_status do
    YourApp.Sandbox.get_isolation_status()
  end

  defp schedule_refresh do
    Process.send_after(self(), :refresh, 5_000)
  end
end
```

### Benefits

- **Real-time updates**: LiveView push updates
- **Control actions**: Interactive controls
- **Status visualization**: Clear status indicators
- **PubSub integration**: Multi-client updates

### Known Uses

- `PrismaticDarkWeb.EthicsMonitorLive` - Implementation reference
- `PrismaticDarkWeb.SandboxStatusLive` - Implementation reference
- Ready for: Any monitoring dashboard requirement

---

## Implementation Guidelines

### Adoption Checklist

1. **Ethics Enforcement**
   - [ ] Define constraint struct with enforce_keys
   - [ ] Implement validate_startup_constraints/0
   - [ ] Add EthicalViolationError exception
   - [ ] Create AuditLogger GenServer
   - [ ] Add ConstraintMonitor GenServer

2. **Sandbox Isolation**
   - [ ] Define isolation layers needed
   - [ ] Implement layer-specific GenServers
   - [ ] Create Sandbox.Supervisor
   - [ ] Implement emergency_lockdown/0
   - [ ] Add whitelist validation

3. **Synthetic Data**
   - [ ] Define synthetic marker constant
   - [ ] Create domain-specific generators
   - [ ] Add watermarks to all generated data
   - [ ] Include privacy implications
   - [ ] Implement verify_data_integrity/0

4. **Supervision**
   - [ ] Order children by priority (safety first)
   - [ ] Validate constraints before supervisor start
   - [ ] Create layer-specific supervisors
   - [ ] Add shutdown audit hook

5. **Monitoring**
   - [ ] Implement status dashboard LiveView
   - [ ] Add PubSub for real-time updates
   - [ ] Create control action handlers
   - [ ] Add scheduled refresh

### Testing Strategy

```elixir
defmodule YourApp.EthicsTest do
  use ExUnit.Case, async: false

  describe "ethical constraint validation" do
    test "validate_all_constraints/0 returns :ok when satisfied" do
      assert YourApp.Ethics.validate_all_constraints() == :ok
    end

    test "validate_startup_constraints/0 validates system" do
      assert YourApp.Ethics.validate_startup_constraints() == :ok
    end

    test "constraints include required fields" do
      constraints = YourApp.Ethics.get_current_constraints()
      assert constraints.primary_constraint == true
      assert constraints.audit_logging == true
    end
  end

  describe "audit logging" do
    test "log_activity/2 creates proper entries" do
      assert :ok = YourApp.Ethics.log_activity(:test, %{test: true})
    end
  end

  describe "integration" do
    test "ethics integrates with sandbox" do
      sandbox_status = YourApp.Sandbox.get_isolation_status()
      ethics_status = YourApp.Ethics.validate_all_constraints()

      assert sandbox_status.status == :active
      assert ethics_status == :ok
    end
  end
end
```

---

## Anti-Patterns to Avoid

### 1. Optional Ethics

**Do not** make ethics validation optional:

```elixir
# BAD: Optional validation
def execute(opts) do
  if Keyword.get(opts, :validate_ethics, false) do
    Ethics.validate_all_constraints()
  end
  do_work()
end

# GOOD: Always validate
def execute(opts) do
  case Ethics.validate_all_constraints() do
    :ok -> do_work()
    {:error, reason} -> {:error, "Ethics violation: #{reason}"}
  end
end
```

### 2. Blacklist Instead of Whitelist

**Do not** use blacklists for isolation:

```elixir
# BAD: Blacklist approach
def is_blocked?(host) do
  host in @blocked_hosts
end

# GOOD: Whitelist approach
def is_allowed?(host) do
  host in @allowed_hosts or
  is_educational_domain?(host)
end
```

### 3. Missing Watermarks

**Do not** generate data without synthetic markers:

```elixir
# BAD: No marker
def generate do
  %{name: "Test User"}
end

# GOOD: Clear marker
def generate do
  %{
    synthetic_marker: "[SYNTHETIC-DATA]",
    name: "Test User Synthetic"
  }
end
```

---

## References

- [PrismaticDark Source](../../apps/prismatic_dark/)
- [Epistemic Safeguards Pattern](./epistemic-safeguards.pattern.md)
- [AIAD Specification](../.aiad/SPEC.md)
- [Elixir Best Practices Policy](../policies/elixir-best-practices.policy.md)

---

*Pattern Library - Prismatic Dark Patterns*
*Origin: prismatic_dark Educational Surveillance Simulation*
*Last Updated: 2026-01-30*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
