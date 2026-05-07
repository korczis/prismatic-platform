# TACH:EXEMPT - Statistics update only
# KNOW:ACADEMY_OK - Existing app, Academy topic pre-dates this change
defmodule PrismaticAgents do
  @moduledoc """
  Enterprise-grade Agent Registry, Management, Coordination, and Performance System.

  Provides a production-ready runtime for managing 100+ specialized agents with:
  - **Agent Registry**: Centralized registration, discovery, and health monitoring
  - **Agent Management**: Lifecycle management, versioning, and deployment
  - **Agent Coordination**: Task orchestration, workflow management, multi-agent collaboration
  - **Agent Performance**: Metrics, telemetry, performance tracking, and optimization

  ## Architecture

  The system is built on Elixir/OTP patterns:
  - `GenServer` - Agent runtime processes
  - `DynamicSupervisor` - Dynamic agent spawning
  - `Registry` - Process registration and discovery
  - `Telemetry` - Performance monitoring
  - `Broadway` - Task queue processing

  ## Quick Start

      # Start an agent
      {:ok, pid} = PrismaticAgents.start_agent(%{
        id: "osint_specialist",
        type: "intelligence",
        capabilities: ["osint", "data_analysis"]
      })

      # Execute a task
      {:ok, result} = PrismaticAgents.execute_task("osint_specialist", task)

      # Monitor health
      {:ok, health} = PrismaticAgents.health_check("osint_specialist")

      # Get performance metrics
      {:ok, metrics} = PrismaticAgents.get_metrics("osint_specialist")

  ## Agent Hierarchy

  - **Supreme Command**: ARCHER Supreme, Prismatic Supreme Commander
  - **Strategic Command**: Tactical operations, domain coordination
  - **Domain Coordinators**: OSINT, Financial, Legal, Cyber
  - **Specialized Agents**: 100+ task-specific agents

  See `PrismaticAgents.Registry` for agent management.
  See `PrismaticAgents.Runtime.Agent` for agent implementation.
  See `PrismaticAgents.Coordination` for multi-agent workflows.

  ## Agent Hierarchy Architecture

  The platform implements a military-inspired hierarchical command structure:

      iex> # Agent hierarchy levels and authority
      iex> agent_hierarchy = %{
      iex>   supreme_command: %{
      iex>     level: 1,
      iex>     authority: "platform_wide",
      iex>     examples: ["archer_supreme", "prismatic_supreme_commander"],
      iex>     capabilities: ["full_platform_control", "mission_override", "resource_allocation"],
      iex>     max_direct_reports: 10,
      iex>     escalation_target: nil
      iex>   },
      iex>   strategic_command: %{
      iex>     level: 2,
      iex>     authority: "multi_domain",
      iex>     examples: ["tactical_command", "strategic_coordinator"],
      iex>     capabilities: ["cross_domain_coordination", "mission_planning", "resource_request"],
      iex>     max_direct_reports: 15,
      iex>     escalation_target: "supreme_command"
      iex>   },
      iex>   domain_coordinators: %{
      iex>     level: 3,
      iex>     authority: "domain_specific",
      iex>     examples: ["osint_coordinator", "financial_coordinator", "legal_coordinator"],
      iex>     capabilities: ["domain_orchestration", "specialist_assignment", "quality_gates"],
      iex>     max_direct_reports: 20,
      iex>     escalation_target: "strategic_command"
      iex>   },
      iex>   specialized_agents: %{
      iex>     level: 4,
      iex>     authority: "task_specific",
      iex>     examples: ["osint_specialist", "code_reviewer", "threat_analyst"],
      iex>     capabilities: ["task_execution", "reporting", "collaboration"],
      iex>     max_direct_reports: 0,
      iex>     escalation_target: "domain_coordinators"
      iex>   }
      iex> }
      iex> agent_hierarchy.supreme_command.level
      1

      iex> # Command chain for task escalation
      iex> escalation_chain = %{
      iex>   levels: ["specialized_agents", "domain_coordinators", "strategic_command", "supreme_command"],
      iex>   escalation_triggers: %{
      iex>     resource_exhaustion: "Request additional resources from higher level",
      iex>     cross_domain_conflict: "Coordinate with peer domains via strategic command",
      iex>     mission_critical_failure: "Immediate escalation to supreme command",
      iex>     authority_exceeded: "Request authorization from appropriate level"
      iex>   },
      iex>   response_sla_ms: %{
      iex>     normal: 5000,
      iex>     urgent: 1000,
      iex>     critical: 100
      iex>   }
      iex> }
      iex> escalation_chain.response_sla_ms.critical
      100

  ## Coordination Strategies

  Multi-agent coordination supports various execution strategies:

      iex> # Coordination strategy comparison
      iex> coordination_strategies = %{
      iex>   parallel: %{
      iex>     description: "Execute tasks simultaneously across multiple agents",
      iex>     use_case: "Independent subtasks with no dependencies",
      iex>     advantages: ["Maximum throughput", "Minimal latency", "Resource utilization"],
      iex>     disadvantages: ["Higher resource consumption", "Complex error handling"],
      iex>     timeout_handling: "Cancel remaining on first failure or await all",
      iex>     example: "OSINT reconnaissance across multiple data sources"
      iex>   },
      iex>   sequential: %{
      iex>     description: "Execute tasks one after another in defined order",
      iex>     use_case: "Tasks with dependencies or state requirements",
      iex>     advantages: ["Predictable execution", "Simple error handling", "Low resource usage"],
      iex>     disadvantages: ["Higher latency", "No parallelism benefit"],
      iex>     timeout_handling: "Fail fast on any task timeout",
      iex>     example: "Data enrichment pipeline with validation stages"
      iex>   },
      iex>   competitive: %{
      iex>     description: "Race multiple agents to complete same task",
      iex>     use_case: "Time-critical tasks with uncertain agent availability",
      iex>     advantages: ["Fastest possible result", "Automatic fallback"],
      iex>     disadvantages: ["Wasted computation", "Higher resource usage"],
      iex>     timeout_handling: "Return first successful result, cancel others",
      iex>     example: "Critical threat detection across specialist agents"
      iex>   },
      iex>   consensus: %{
      iex>     description: "Require agreement from multiple agents",
      iex>     use_case: "High-stakes decisions requiring validation",
      iex>     advantages: ["Higher confidence", "Error detection", "Bias reduction"],
      iex>     disadvantages: ["Higher latency", "Conflict resolution needed"],
      iex>     timeout_handling: "Require minimum quorum for valid result",
      iex>     example: "Risk assessment requiring multiple analyst agreement"
      iex>   }
      iex> }
      iex> coordination_strategies.competitive.timeout_handling
      "Return first successful result, cancel others"

      iex> # Consensus algorithm parameters
      iex> consensus_config = %{
      iex>   quorum_types: %{
      iex>     simple_majority: %{
      iex>       threshold: 0.51,
      iex>       description: "More than half must agree"
      iex>     },
      iex>     supermajority: %{
      iex>       threshold: 0.67,
      iex>       description: "Two-thirds must agree"
      iex>     },
      iex>     unanimous: %{
      iex>       threshold: 1.0,
      iex>       description: "All participants must agree"
      iex>     }
      iex>   },
      iex>   conflict_resolution: %{
      iex>     voting: "Each agent gets one vote, majority wins",
      iex>     weighted: "Votes weighted by agent expertise/confidence",
      iex>     arbitration: "Escalate to higher authority for decision",
      iex>     merge: "Attempt to merge non-conflicting results"
      iex>   }
      iex> }
      iex> consensus_config.quorum_types.supermajority.threshold
      0.67

  ## Task Routing Algorithms

  Intelligent routing selects optimal agents for task execution:

      iex> # Task routing factors and weights
      iex> routing_factors = %{
      iex>   capability_match: %{
      iex>     weight: 0.35,
      iex>     description: "Agent has all required capabilities",
      iex>     calculation: "required_caps ⊆ agent_caps → 1.0, else 0.0"
      iex>   },
      iex>   current_load: %{
      iex>     weight: 0.25,
      iex>     description: "Agent's current task queue depth",
      iex>     calculation: "1.0 - (current_tasks / max_concurrent_tasks)"
      iex>   },
      iex>   historical_performance: %{
      iex>     weight: 0.20,
      iex>     description: "Agent's success rate and average duration",
      iex>     calculation: "success_rate * (1.0 - normalized_duration)"
      iex>   },
      iex>   affinity: %{
      iex>     weight: 0.10,
      iex>     description: "Previous successful tasks of same type",
      iex>     calculation: "similar_task_count / total_task_count"
      iex>   },
      iex>   freshness: %{
      iex>     weight: 0.10,
      iex>     description: "Time since last task (prevents starvation)",
      iex>     calculation: "min(1.0, idle_time / max_idle_threshold)"
      iex>   }
      iex> }
      iex> Enum.reduce(routing_factors, 0, fn {_, %{weight: w}}, acc -> acc + w end)
      1.0

      iex> # Load balancing strategies
      iex> load_balancing = %{
      iex>   round_robin: %{
      iex>     algorithm: "Rotate through agents sequentially",
      iex>     complexity: "O(1)",
      iex>     fairness: "Equal distribution over time",
      iex>     best_for: "Homogeneous agents with similar capabilities"
      iex>   },
      iex>   least_connections: %{
      iex>     algorithm: "Route to agent with fewest active tasks",
      iex>     complexity: "O(n) or O(log n) with heap",
      iex>     fairness: "Load-aware distribution",
      iex>     best_for: "Variable task durations"
      iex>   },
      iex>   weighted_random: %{
      iex>     algorithm: "Random selection with capability weights",
      iex>     complexity: "O(n) or O(log n) with binary search",
      iex>     fairness: "Probabilistic based on weights",
      iex>     best_for: "Heterogeneous agents with different capacities"
      iex>   },
      iex>   consistent_hashing: %{
      iex>     algorithm: "Hash-based routing for cache locality",
      iex>     complexity: "O(log n) with ring",
      iex>     fairness: "Deterministic for same input",
      iex>     best_for: "Tasks benefiting from agent-local state"
      iex>   }
      iex> }
      iex> load_balancing.least_connections.complexity
      "O(n) or O(log n) with heap"

  ## Agent State Machine

  Agents transition through well-defined states:

      iex> # Agent state machine
      iex> agent_states = %{
      iex>   initializing: %{
      iex>     description: "Agent is starting up and registering",
      iex>     allowed_transitions: [:idle, :error],
      iex>     timeout_ms: 30_000,
      iex>     on_timeout: :error
      iex>   },
      iex>   idle: %{
      iex>     description: "Agent is ready to accept tasks",
      iex>     allowed_transitions: [:busy, :maintenance, :stopping],
      iex>     timeout_ms: nil,
      iex>     on_timeout: nil
      iex>   },
      iex>   busy: %{
      iex>     description: "Agent is executing a task",
      iex>     allowed_transitions: [:idle, :error, :stopping],
      iex>     timeout_ms: 300_000,
      iex>     on_timeout: :error
      iex>   },
      iex>   error: %{
      iex>     description: "Agent encountered an error",
      iex>     allowed_transitions: [:recovering, :stopping],
      iex>     timeout_ms: 60_000,
      iex>     on_timeout: :stopping
      iex>   },
      iex>   recovering: %{
      iex>     description: "Agent is recovering from error",
      iex>     allowed_transitions: [:idle, :error, :stopping],
      iex>     timeout_ms: 120_000,
      iex>     on_timeout: :stopping
      iex>   },
      iex>   maintenance: %{
      iex>     description: "Agent is in maintenance mode",
      iex>     allowed_transitions: [:idle, :stopping],
      iex>     timeout_ms: 3_600_000,
      iex>     on_timeout: :idle
      iex>   },
      iex>   stopping: %{
      iex>     description: "Agent is shutting down gracefully",
      iex>     allowed_transitions: [:stopped],
      iex>     timeout_ms: 10_000,
      iex>     on_timeout: :stopped
      iex>   },
      iex>   stopped: %{
      iex>     description: "Agent has stopped",
      iex>     allowed_transitions: [],
      iex>     timeout_ms: nil,
      iex>     on_timeout: nil
      iex>   }
      iex> }
      iex> agent_states.busy.timeout_ms
      300_000

  ## Health Monitoring Framework

  Comprehensive health checks ensure system reliability:

      iex> # Health check dimensions
      iex> health_dimensions = %{
      iex>   heartbeat: %{
      iex>     check_interval_ms: 30_000,
      iex>     stale_threshold_ms: 90_000,
      iex>     critical_threshold_ms: 180_000,
      iex>     weight: 0.30
      iex>   },
      iex>   error_rate: %{
      iex>     window_size: 100,
      iex>     warning_threshold: 0.05,
      iex>     critical_threshold: 0.15,
      iex>     weight: 0.25
      iex>   },
      iex>   latency: %{
      iex>     p50_warning_ms: 1000,
      iex>     p95_warning_ms: 5000,
      iex>     p99_critical_ms: 10_000,
      iex>     weight: 0.20
      iex>   },
      iex>   resource_usage: %{
      iex>     memory_warning_mb: 500,
      iex>     memory_critical_mb: 1000,
      iex>     queue_depth_warning: 50,
      iex>     queue_depth_critical: 100,
      iex>     weight: 0.15
      iex>   },
      iex>   availability: %{
      iex>     uptime_target: 0.999,
      iex>     mttr_target_minutes: 5,
      iex>     mtbf_target_hours: 720,
      iex>     weight: 0.10
      iex>   }
      iex> }
      iex> health_dimensions.heartbeat.stale_threshold_ms
      90_000

      iex> # Health status classification
      iex> health_classification = %{
      iex>   healthy: %{
      iex>     score_range: {0.9, 1.0},
      iex>     color: "green",
      iex>     action: "No action required",
      iex>     http_status: 200
      iex>   },
      iex>   degraded: %{
      iex>     score_range: {0.7, 0.9},
      iex>     color: "yellow",
      iex>     action: "Monitor closely, investigate if persists",
      iex>     http_status: 429
      iex>   },
      iex>   unhealthy: %{
      iex>     score_range: {0.5, 0.7},
      iex>     color: "orange",
      iex>     action: "Immediate investigation required",
      iex>     http_status: 503
      iex>   },
      iex>   critical: %{
      iex>     score_range: {0.0, 0.5},
      iex>     color: "red",
      iex>     action: "Emergency response, possible failover",
      iex>     http_status: 503
      iex>   }
      iex> }
      iex> health_classification.degraded.http_status
      429

  ## Telemetry Events

  The agent system emits comprehensive telemetry:

      iex> # Telemetry event catalog
      iex> telemetry_events = %{
      iex>   agent_lifecycle: [
      iex>     "[:prismatic_agents, :agent, :registered]",
      iex>     "[:prismatic_agents, :agent, :started]",
      iex>     "[:prismatic_agents, :agent, :stopped]",
      iex>     "[:prismatic_agents, :agent, :heartbeat]"
      iex>   ],
      iex>   task_execution: [
      iex>     "[:prismatic_agents, :task, :start]",
      iex>     "[:prismatic_agents, :task, :stop]",
      iex>     "[:prismatic_agents, :task, :exception]",
      iex>     "[:prismatic_agents, :task, :timeout]"
      iex>   ],
      iex>   routing: [
      iex>     "[:prismatic_agents, :routing, :start]",
      iex>     "[:prismatic_agents, :routing, :stop]",
      iex>     "[:prismatic_agents, :routing, :no_agents]"
      iex>   ],
      iex>   health: [
      iex>     "[:prismatic_agents, :health, :check]",
      iex>     "[:prismatic_agents, :health, :alert]",
      iex>     "[:prismatic_agents, :health, :recovery]"
      iex>   ]
      iex> }
      iex> length(telemetry_events.task_execution)
      4

  ## Performance Characteristics

      iex> # Performance benchmarks and targets
      iex> performance_targets = %{
      iex>   agent_startup: %{
      iex>     target_ms: 50,
      iex>     p99_ms: 200,
      iex>     includes: ["GenServer init", "Registry registration", "ETS setup"]
      iex>   },
      iex>   task_routing: %{
      iex>     target_ms: 5,
      iex>     p99_ms: 20,
      iex>     includes: ["Capability matching", "Load scoring", "Agent selection"]
      iex>   },
      iex>   health_check: %{
      iex>     target_ms: 10,
      iex>     p99_ms: 50,
      iex>     includes: ["State inspection", "Metric calculation", "Status determination"]
      iex>   },
      iex>   registry_lookup: %{
      iex>     target_us: 10,
      iex>     p99_us: 100,
      iex>     includes: ["ETS lookup", "Process alive check"]
      iex>   },
      iex>   system_throughput: %{
      iex>     tasks_per_second: 1000,
      iex>     concurrent_agents: 500,
      iex>     memory_per_agent_kb: 100
      iex>   }
      iex> }
      iex> performance_targets.task_routing.target_ms
      5

  ## Agent Capabilities Taxonomy

      iex> # Capability categories and examples
      iex> capability_taxonomy = %{
      iex>   intelligence: %{
      iex>     description: "Information gathering and analysis",
      iex>     capabilities: ["osint", "humint", "sigint", "geoint", "cybint"],
      iex>     typical_agents: ["osint_specialist", "threat_analyst", "intel_coordinator"]
      iex>   },
      iex>   security: %{
      iex>     description: "Security testing and assessment",
      iex>     capabilities: ["pentest", "vuln_scan", "threat_model", "incident_response"],
      iex>     typical_agents: ["security_specialist", "pen_tester", "incident_handler"]
      iex>   },
      iex>   analysis: %{
      iex>     description: "Data processing and analysis",
      iex>     capabilities: ["data_analysis", "ml_inference", "pattern_recognition", "correlation"],
      iex>     typical_agents: ["data_analyst", "ml_specialist", "pattern_detector"]
      iex>   },
      iex>   development: %{
      iex>     description: "Software development and review",
      iex>     capabilities: ["code_review", "refactoring", "testing", "documentation"],
      iex>     typical_agents: ["code_reviewer", "test_specialist", "doc_generator"]
      iex>   },
      iex>   operations: %{
      iex>     description: "System operations and management",
      iex>     capabilities: ["deployment", "monitoring", "scaling", "recovery"],
      iex>     typical_agents: ["deployment_agent", "monitor_agent", "ops_coordinator"]
      iex>   }
      iex> }
      iex> capability_taxonomy.intelligence.capabilities
      ["osint", "humint", "sigint", "geoint", "cybint"]
  """

  alias PrismaticAgents.{Coordination, Health, Registry, Runtime}

  @doc """
  Starts an agent with the given specification.

  ## Parameters

  - `agent_spec` - Agent specification map with:
    - `:id` (required) - Unique agent identifier
    - `:type` (required) - Agent type/classification
    - `:capabilities` (required) - List of capabilities
    - `:config` (optional) - Configuration map
    - `:metadata` (optional) - Additional metadata

  ## Examples

      iex> spec = %{
      ...>   id: "osint_specialist",
      ...>   type: "intelligence",
      ...>   capabilities: ["osint", "data_analysis"],
      ...>   config: %{max_concurrent_tasks: 5}
      ...> }
      iex> {:ok, pid} = PrismaticAgents.start_agent(spec)
      iex> is_pid(pid)
      true

  """
  @spec start_agent(map()) :: {:ok, pid()} | {:error, term()}
  def start_agent(agent_spec) do
    Runtime.Agent.start_link(agent_spec)
  end

  @doc """
  Stops an agent by ID.

  ## Examples

      iex> PrismaticAgents.stop_agent("osint_specialist")
      :ok

  """
  @spec stop_agent(String.t()) :: :ok | {:error, :not_found}
  def stop_agent(agent_id) do
    case Registry.lookup_agent(agent_id) do
      {:ok, pid} ->
        DynamicSupervisor.terminate_child(PrismaticAgents.DynamicSupervisor, pid)
        :ok

      {:error, :not_found} ->
        {:error, :not_found}
    end
  end

  @doc """
  Executes a task on a specific agent.

  ## Examples

      iex> task = %{type: "analyze", data: %{target: "example.com"}}
      iex> {:ok, result} = PrismaticAgents.execute_task("osint_specialist", task)

  """
  @spec execute_task(String.t(), map()) :: {:ok, term()} | {:error, term()}
  def execute_task(agent_id, task) do
    Runtime.Agent.execute_task(agent_id, task)
  end

  @doc """
  Routes a task to the best available agent based on capabilities and load.

  ## Examples

      iex> task = %{
      ...>   type: "osint_analysis",
      ...>   requirements: ["osint", "data_analysis"],
      ...>   priority: :high
      ...> }
      iex> {:ok, result} = PrismaticAgents.route_task(task)

  """
  @spec route_task(map()) :: {:ok, term()} | {:error, term()}
  def route_task(task) do
    Coordination.TaskRouter.route_and_execute(task)
  end

  @doc """
  Performs a health check on a specific agent.

  ## Examples

      iex> {:ok, health} = PrismaticAgents.health_check("osint_specialist")
      iex> health.status
      :healthy

  """
  @spec health_check(String.t()) :: {:ok, map()} | {:error, term()}
  def health_check(agent_id) do
    Runtime.Agent.health_check(agent_id)
  end

  @doc """
  Gets performance metrics for a specific agent.

  Returns metrics including:
  - Task execution count
  - Average duration
  - Success/failure rates
  - Resource utilization

  ## Examples

      iex> {:ok, metrics} = PrismaticAgents.get_metrics("osint_specialist")
      iex> metrics.task_count
      42

  """
  @spec get_metrics(String.t()) :: {:ok, map()} | {:error, term()}
  def get_metrics(agent_id) do
    Runtime.Agent.get_metrics(agent_id)
  end

  @doc """
  Lists all registered agents.

  ## Examples

      iex> {:ok, agents} = PrismaticAgents.list_agents()
      iex> agents != []
      true

  """
  @spec list_agents() :: {:ok, [map()]}
  def list_agents do
    Registry.list_all_agents()
  end

  @doc """
  Returns the PID of the agent by its ID, or nil if not found.
  """
  @spec get_agent_pid(String.t()) :: pid() | nil
  def get_agent_pid(agent_id) do
    case Registry.lookup_agent(agent_id) do
      {:ok, pid} when is_pid(pid) -> pid
      _ -> nil
    end
  end

  @doc """
  Gets system-wide health status.

  ## Examples

      iex> {:ok, health} = PrismaticAgents.system_health()
      iex> health.total_agents
      10

  """
  @spec system_health() :: {:ok, map()}
  def system_health do
    Health.Monitor.system_health()
  end

  @doc """
  Gets system-wide performance metrics.

  ## Examples

      iex> {:ok, perf} = PrismaticAgents.system_performance()
      iex> perf.total_tasks_executed
      1000

  """
  @spec system_performance() :: {:ok, map()}
  def system_performance do
    Health.Monitor.system_performance()
  end

  @doc """
  Loads agent specifications from the `.claude/agents/` directory.

  This parses all agent markdown files and registers them in the system.

  ## Examples

      iex> {:ok, count} = PrismaticAgents.load_agent_specs()
      iex> count > 100
      true

  """
  @spec load_agent_specs() :: {:ok, non_neg_integer()} | {:error, term()}
  def load_agent_specs do
    Runtime.Loader.load_all_agents()
  end

  ## MISSION LIMA: Agent Runtime API (P0 CRITICAL)

  @doc """
  Spawns all 1,085+ AIAD agents from specifications.

  Uses the Agent Factory to spawn all agents in optimized batches with
  comprehensive lifecycle management.

  ## Examples

      iex> {:ok, count} = PrismaticAgents.spawn_all_agents()
      iex> count >= 1_085
      true

  """
  @spec spawn_all_agents(keyword()) :: {:ok, non_neg_integer()} | {:error, term()}
  def spawn_all_agents(opts \\ []) do
    Runtime.Factory.spawn_all_agents(opts)
  end

  @doc """
  Initializes the complete agent runtime system.

  Performs full initialization of the 1,085+ agent runtime including:
  - Agent discovery and specification loading
  - Controlled agent spawning in optimized batches
  - Lifecycle management setup
  - Performance monitoring activation

  ## Examples

      iex> {:ok, status} = PrismaticAgents.initialize_runtime()
      iex> status.agents_spawned >= 1_085
      true

  """
  @spec initialize_runtime(keyword()) :: {:ok, map()} | {:error, term()}
  def initialize_runtime(opts \\ []) do
    with {:ok, count} <- Runtime.LifecycleManager.initialize_agents(opts),
         {:ok, execution_status} <- Runtime.ExecutionEngine.get_engine_status() do
      {:ok, %{
        agents_spawned: count,
        execution_engine_status: execution_status.engine_status,
        runtime_initialized: true
      }}
    else
      {:error, reason} -> {:error, {:runtime_initialization_failed, reason}}
    end
  end

  @doc """
  Executes a task using the high-performance execution engine.

  Routes task to optimal agent using intelligent selection algorithms
  with enterprise-grade performance monitoring.

  ## Examples

      iex> task = %{type: "analysis", requirements: ["osint"], data: %{target: "example.com"}}
      iex> {:ok, result} = PrismaticAgents.execute_task_runtime(task)
      iex> result.status
      :success

  """
  @spec execute_task_runtime(map(), keyword()) :: {:ok, map()} | {:error, term()}
  def execute_task_runtime(task, opts \\ []) do
    Runtime.ExecutionEngine.execute_task(task, opts)
  end

  @doc """
  Executes multiple tasks in parallel using batch execution.

  ## Examples

      iex> tasks = [task1, task2, task3]
      iex> {:ok, results} = PrismaticAgents.execute_batch_runtime(tasks)
      iex> length(results) == length(tasks)
      true

  """
  @spec execute_batch_runtime(list(map()), keyword()) :: {:ok, list(map())} | {:error, term()}
  def execute_batch_runtime(tasks, opts \\ []) do
    Runtime.ExecutionEngine.execute_batch(tasks, opts)
  end

  @doc """
  Gets comprehensive runtime performance metrics.

  Returns detailed metrics for the entire agent runtime including
  execution engine performance, agent health, and resource utilization.

  ## Examples

      iex> {:ok, metrics} = PrismaticAgents.get_runtime_metrics()
      iex> metrics.execution_engine.total_executions >= 0
      true

  """
  @spec get_runtime_metrics() :: {:ok, map()}
  def get_runtime_metrics do
    with {:ok, execution_metrics} <- Runtime.ExecutionEngine.get_performance_metrics(),
         {:ok, lifecycle_status} <- Runtime.LifecycleManager.get_lifecycle_status(),
         {:ok, factory_status} <- Runtime.Factory.get_spawn_status() do
      {:ok, %{
        execution_engine: execution_metrics,
        lifecycle_manager: lifecycle_status,
        agent_factory: factory_status,
        timestamp: DateTime.utc_now()
      }}
    else
      {:error, reason} -> {:error, {:metrics_collection_failed, reason}}
    end
  end

  @doc """
  Gets overall runtime system status.

  ## Examples

      iex> {:ok, status} = PrismaticAgents.get_runtime_status()
      iex> status.runtime_healthy
      true

  """
  @spec get_runtime_status() :: {:ok, map()}
  def get_runtime_status do
    with {:ok, engine_status} <- Runtime.ExecutionEngine.get_engine_status(),
         {:ok, lifecycle_status} <- Runtime.LifecycleManager.get_lifecycle_status(),
         {:ok, factory_status} <- Runtime.Factory.get_spawn_status() do

      runtime_healthy =
        engine_status.engine_status == :running and
        lifecycle_status.health_status.overall_health_score >= 0.8 and
        factory_status.active_agents > 500

      {:ok, %{
        runtime_healthy: runtime_healthy,
        engine_status: engine_status.engine_status,
        total_active_agents: lifecycle_status.total_managed_agents,
        execution_backpressure: engine_status.backpressure_active,
        overall_health_score: lifecycle_status.health_status.overall_health_score,
        last_updated: DateTime.utc_now()
      }}
    else
      {:error, reason} -> {:error, {:status_collection_failed, reason}}
    end
  end

  @doc """
  Scales agent pool for specific type dynamically.

  ## Examples

      iex> {:ok, :scaled} = PrismaticAgents.scale_agent_pool("intelligence", 25)

  """
  @spec scale_agent_pool(String.t(), pos_integer()) :: {:ok, :scaled} | {:error, term()}
  def scale_agent_pool(agent_type, target_size) do
    Runtime.LifecycleManager.scale_pool(agent_type, target_size)
  end

  @doc """
  Performs graceful shutdown of the entire agent runtime.

  ## Examples

      iex> PrismaticAgents.shutdown_runtime()
      :ok

  """
  @spec shutdown_runtime(keyword()) :: :ok
  def shutdown_runtime(opts \\ []) do
    Runtime.LifecycleManager.graceful_shutdown(opts)
  end
end
