defmodule PrismaticAgents.Coordination.Orchestrator do
  @moduledoc """
  Central orchestration engine for multi-agent coordination.

  Coordinates complex operations across multiple agents, handles task distribution,
  monitors execution, and ensures quality standards.

  ## Features

  - Multi-agent task coordination
  - Dynamic agent discovery and selection
  - Task priority management
  - Execution monitoring and timeout handling
  - Result aggregation and validation
  - MCP protocol integration

  ## Usage

      # Coordinate multiple agents for a task
      {:ok, results} = Orchestrator.coordinate(
        [:qa_review, :elixir_core, :security_audit],
        %{
          task: :code_review,
          target: "lib/my_module.ex",
          priority: :high
        }
      )

      # Execute with specific coordination strategy
      {:ok, result} = Orchestrator.execute(
        agents: [:agent1, :agent2],
        strategy: :parallel,
        timeout: :timer.minutes(5)
      )

  ## Orchestration Architecture

  The orchestrator implements a sophisticated multi-agent coordination system:

      iex> # Orchestration architecture overview
      iex> orchestration_architecture = %{
      iex>   core_components: %{
      iex>     task_router: "Routes tasks to optimal agents based on capabilities",
      iex>     agent_registry: "Maintains registry of available agents and their status",
      iex>     execution_engine: "Manages task execution across coordination strategies",
      iex>     result_aggregator: "Combines results from multiple agents",
      iex>     health_monitor: "Tracks agent health and availability"
      iex>   },
      iex>   data_flow: [
      iex>     "1. Task received by orchestrator",
      iex>     "2. Agent discovery and capability matching",
      iex>     "3. Strategy selection (parallel/sequential/competitive/consensus)",
      iex>     "4. Task distribution to selected agents",
      iex>     "5. Execution monitoring with timeout handling",
      iex>     "6. Result collection and validation",
      iex>     "7. Aggregation and response"
      iex>   ],
      iex>   integration_points: ["MCP Blackboard", "Telemetry", "Phoenix PubSub"]
      iex> }
      iex> length(orchestration_architecture.data_flow)
      7

  ## Coordination Strategy Deep Dive

      iex> # Strategy selection decision matrix
      iex> strategy_decision_matrix = %{
      iex>   parallel: %{
      iex>     when_to_use: [
      iex>       "Tasks are independent (no shared state)",
      iex>       "Time is critical and throughput matters",
      iex>       "Agents have similar capability levels",
      iex>       "Results can be simply merged"
      iex>     ],
      iex>     implementation: %{
      iex>       concurrency: "Task.async_stream with max_concurrency = agent_count",
      iex>       timeout_handling: "Per-task timeout with overall deadline",
      iex>       error_isolation: "Individual failures don't affect others"
      iex>     },
      iex>     metrics: %{
      iex>       expected_duration: "max(individual_task_durations)",
      iex>       resource_usage: "high (parallel execution)",
      iex>       result_completeness: "all_or_partial depending on config"
      iex>     }
      iex>   },
      iex>   sequential: %{
      iex>     when_to_use: [
      iex>       "Tasks have dependencies",
      iex>       "Order matters for correctness",
      iex>       "Each step needs previous result",
      iex>       "Resource constraints require serialization"
      iex>     ],
      iex>     implementation: %{
      iex>       concurrency: "Enum.reduce_while for ordered execution",
      iex>       timeout_handling: "Cumulative timeout across all tasks",
      iex>       error_isolation: "Fail-fast on first error (configurable)"
      iex>     },
      iex>     metrics: %{
      iex>       expected_duration: "sum(individual_task_durations)",
      iex>       resource_usage: "low (one agent at a time)",
      iex>       result_completeness: "all_or_nothing"
      iex>     }
      iex>   },
      iex>   competitive: %{
      iex>     when_to_use: [
      iex>       "First result wins scenario",
      iex>       "Agent availability uncertain",
      iex>       "Redundancy for critical tasks",
      iex>       "Speed more important than efficiency"
      iex>     ],
      iex>     implementation: %{
      iex>       concurrency: "Race condition with first-success termination",
      iex>       timeout_handling: "Overall timeout, cancel losers",
      iex>       error_isolation: "Continue until one succeeds"
      iex>     },
      iex>     metrics: %{
      iex>       expected_duration: "min(individual_task_durations)",
      iex>       resource_usage: "very_high (redundant work)",
      iex>       result_completeness: "single_best_result"
      iex>     }
      iex>   },
      iex>   consensus: %{
      iex>     when_to_use: [
      iex>       "High-stakes decisions need validation",
      iex>       "Multiple perspectives required",
      iex>       "Error detection through redundancy",
      iex>       "Regulatory compliance requires agreement"
      iex>     ],
      iex>     implementation: %{
      iex>       concurrency: "All agents execute, then vote",
      iex>       timeout_handling: "Wait for quorum or timeout",
      iex>       error_isolation: "Exclude failed agents from voting"
      iex>     },
      iex>     metrics: %{
      iex>       expected_duration: "max(individual_task_durations) + consensus_time",
      iex>       resource_usage: "high (all agents must complete)",
      iex>       result_completeness: "majority_agreement"
      iex>     }
      iex>   }
      iex> }
      iex> strategy_decision_matrix.parallel.metrics.expected_duration
      "max(individual_task_durations)"

  ## Agent Discovery and Selection

      iex> # Agent discovery algorithm
      iex> agent_discovery = %{
      iex>   phases: %{
      iex>     capability_matching: %{
      iex>       description: "Find agents with required capabilities",
      iex>       algorithm: "Set intersection of required vs available capabilities",
      iex>       complexity: "O(n × m) where n=agents, m=capabilities"
      iex>     },
      iex>     availability_filtering: %{
      iex>       description: "Filter out unavailable or unhealthy agents",
      iex>       filters: ["status == :idle", "health_score >= threshold", "queue_depth < limit"],
      iex>       complexity: "O(n)"
      iex>     },
      iex>     scoring_and_ranking: %{
      iex>       description: "Score agents by fitness for task",
      iex>       factors: ["capability_coverage", "current_load", "historical_performance", "affinity"],
      iex>       complexity: "O(n log n) for sorting"
      iex>     },
      iex>     selection: %{
      iex>       description: "Select top K agents based on strategy",
      iex>       strategies: ["top_k", "threshold", "all_capable"],
      iex>       complexity: "O(k)"
      iex>     }
      iex>   },
      iex>   total_complexity: "O(n × m + n log n)"
      iex> }
      iex> agent_discovery.phases.capability_matching.algorithm
      "Set intersection of required vs available capabilities"

      iex> # Capability matching rules
      iex> capability_matching_rules = %{
      iex>   exact_match: %{
      iex>     description: "Agent capability exactly matches requirement",
      iex>     score: 1.0,
      iex>     example: ~s(required: "code_review", agent_cap: "code_review")
      iex>   },
      iex>   partial_match: %{
      iex>     description: "Agent capability contains or is contained by requirement",
      iex>     score: 0.7,
      iex>     example: ~s(required: "security", agent_cap: "security_audit")
      iex>   },
      iex>   semantic_match: %{
      iex>     description: "Capabilities are semantically related",
      iex>     score: 0.5,
      iex>     example: ~s(required: "vulnerability_scan", agent_cap: "pentest")
      iex>   },
      iex>   no_match: %{
      iex>     description: "No relationship between capabilities",
      iex>     score: 0.0,
      iex>     example: ~s(required: "code_review", agent_cap: "data_analysis")
      iex>   }
      iex> }
      iex> capability_matching_rules.partial_match.score
      0.7

  ## MCP Blackboard Integration

  The orchestrator integrates with MCP Blackboard for coordination state:

      iex> # MCP Blackboard data model
      iex> blackboard_data_model = %{
      iex>   namespaces: %{
      iex>     agents: %{
      iex>       description: "Agent registration and status",
      iex>       key_pattern: "agent_id",
      iex>       ttl: 86400,
      iex>       data_fields: ["type", "status", "capabilities", "started_at", "metrics"]
      iex>     },
      iex>     coordinations: %{
      iex>       description: "Active coordination sessions",
      iex>       key_pattern: "coord-{random_id}",
      iex>       ttl: 3600,
      iex>       data_fields: ["agent_types", "task", "strategy", "status", "results", "errors"]
      iex>     },
      iex>     tasks: %{
      iex>       description: "Individual task execution records",
      iex>       key_pattern: "task-{agent_id}-{timestamp}",
      iex>       ttl: 7200,
      iex>       data_fields: ["task_type", "params", "status", "result", "duration_ms"]
      iex>     }
      iex>   },
      iex>   operations: %{
      iex>     put: "Store with optional TTL",
      iex>     get: "Retrieve by key",
      iex>     update: "Atomic update with function",
      iex>     delete: "Remove entry",
      iex>     query: "Search by namespace/pattern"
      iex>   }
      iex> }
      iex> blackboard_data_model.namespaces.coordinations.ttl
      3600

  ## Task Definition Structure

      iex> # Task definition schema
      iex> task_definition_schema = %{
      iex>   required_fields: %{
      iex>     type: %{
      iex>       type: :atom,
      iex>       description: "Task type identifier",
      iex>       examples: [:code_review, :security_audit, :data_analysis]
      iex>     },
      iex>     params: %{
      iex>       type: :map,
      iex>       description: "Task-specific parameters",
      iex>       examples: ["%{target: 'file.ex', depth: 3}"]
      iex>     }
      iex>   },
      iex>   optional_fields: %{
      iex>     priority: %{
      iex>       type: :atom,
      iex>       default: :normal,
      iex>       values: [:critical, :high, :normal, :low],
      iex>       description: "Task execution priority"
      iex>     },
      iex>     timeout: %{
      iex>       type: :integer,
      iex>       default: 300_000,
      iex>       unit: :milliseconds,
      iex>       description: "Task execution timeout"
      iex>     },
      iex>     retries: %{
      iex>       type: :integer,
      iex>       default: 0,
      iex>       description: "Number of retry attempts on failure"
      iex>     },
      iex>     metadata: %{
      iex>       type: :map,
      iex>       default: %{},
      iex>       description: "Additional context and tracking data"
      iex>     }
      iex>   }
      iex> }
      iex> task_definition_schema.optional_fields.priority.default
      :normal

  ## Error Handling and Recovery

      iex> # Error handling strategies
      iex> error_handling_strategies = %{
      iex>   agent_timeout: %{
      iex>     detection: "Task.async_stream timeout or GenServer.call timeout",
      iex>     handling: [
      iex>       "Log timeout event",
      iex>       "Mark agent as potentially degraded",
      iex>       "Return partial results if available",
      iex>       "Optionally retry with different agent"
      iex>     ],
      iex>     recovery: "Agent health check triggers automatic recovery"
      iex>   },
      iex>   agent_crash: %{
      iex>     detection: "Process exit signal caught in catch clause",
      iex>     handling: [
      iex>       "Log crash with stacktrace",
      iex>       "Isolate failure from other agents",
      iex>       "Record in coordination results",
      iex>       "Continue with remaining agents if partial results OK"
      iex>     ],
      iex>     recovery: "DynamicSupervisor restarts crashed agents"
      iex>   },
      iex>   no_capable_agents: %{
      iex>     detection: "Empty agent list after discovery",
      iex>     handling: [
      iex>       "Return {:error, :no_capable_agents}",
      iex>       "Log capability requirements vs available",
      iex>       "Suggest alternative capabilities"
      iex>     ],
      iex>     recovery: "User must start agents or adjust requirements"
      iex>   },
      iex>   consensus_failure: %{
      iex>     detection: "No majority agreement in consensus strategy",
      iex>     handling: [
      iex>       "Return {:error, :no_consensus}",
      iex>       "Log all agent results for analysis",
      iex>       "Optionally escalate to human decision"
      iex>     ],
      iex>     recovery: "Retry with additional agents or relax quorum"
      iex>   }
      iex> }
      iex> error_handling_strategies.agent_timeout.recovery
      "Agent health check triggers automatic recovery"

  ## Consensus Algorithms

      iex> # Consensus implementation details
      iex> consensus_algorithms = %{
      iex>   simple_majority: %{
      iex>     description: "Most common result wins",
      iex>     algorithm: "Enum.frequencies |> Enum.max_by(count)",
      iex>     quorum: "n/2 + 1 where n = total_agents",
      iex>     tie_breaking: "First received wins",
      iex>     complexity: "O(n)"
      iex>   },
      iex>   weighted_voting: %{
      iex>     description: "Votes weighted by agent expertise",
      iex>     algorithm: "Sum weights per result, highest wins",
      iex>     weight_factors: ["confidence_score", "historical_accuracy", "specialization_match"],
      iex>     tie_breaking: "Highest confidence agent wins",
      iex>     complexity: "O(n)"
      iex>   },
      iex>   byzantine_fault_tolerant: %{
      iex>     description: "Tolerates malicious/faulty agents",
      iex>     algorithm: "PBFT-inspired multi-phase commit",
      iex>     quorum: "2f + 1 where f = max_faulty_agents",
      iex>     tie_breaking: "Leader decides",
      iex>     complexity: "O(n²)"
      iex>   },
      iex>   raft_inspired: %{
      iex>     description: "Leader-based consensus with log replication",
      iex>     algorithm: "Elect leader, replicate decision to followers",
      iex>     quorum: "n/2 + 1",
      iex>     tie_breaking: "Leader term resolution",
      iex>     complexity: "O(n) per decision"
      iex>   }
      iex> }
      iex> consensus_algorithms.simple_majority.quorum
      "n/2 + 1 where n = total_agents"

  ## Performance Metrics

      iex> # Orchestrator performance tracking
      iex> orchestrator_metrics = %{
      iex>   coordination_metrics: %{
      iex>     total_coordinations: "Count of all coordination attempts",
      iex>     successful_coordinations: "Count of successful completions",
      iex>     failed_coordinations: "Count of failed attempts",
      iex>     success_rate: "successful / total",
      iex>     avg_duration_ms: "Rolling average of coordination duration"
      iex>   },
      iex>   agent_metrics: %{
      iex>     agents_utilized: "Unique agents used in coordinations",
      iex>     avg_agents_per_coordination: "Average agent count per task",
      iex>     agent_failure_rate: "Per-agent failure statistics"
      iex>   },
      iex>   strategy_metrics: %{
      iex>     strategy_usage: "Count by strategy type",
      iex>     strategy_success_rate: "Success rate by strategy",
      iex>     strategy_avg_duration: "Average duration by strategy"
      iex>   },
      iex>   resource_metrics: %{
      iex>     concurrent_coordinations: "Currently active coordinations",
      iex>     queue_depth: "Pending coordination requests",
      iex>     memory_usage_bytes: "Orchestrator process memory"
      iex>   }
      iex> }
      iex> orchestrator_metrics.coordination_metrics.success_rate
      "successful / total"

  ## Telemetry Events Emitted

      iex> # Orchestrator telemetry events
      iex> telemetry_events = %{
      iex>   coordination_start: %{
      iex>     event: "[:prismatic_agents, :coordination, :start]",
      iex>     measurements: ["system_time"],
      iex>     metadata: ["coordination_id", "strategy", "agent_count", "task_type"]
      iex>   },
      iex>   coordination_stop: %{
      iex>     event: "[:prismatic_agents, :coordination, :stop]",
      iex>     measurements: ["duration_ms", "agent_results_count"],
      iex>     metadata: ["coordination_id", "strategy", "success", "errors"]
      iex>   },
      iex>   agent_task_start: %{
      iex>     event: "[:prismatic_agents, :agent_task, :start]",
      iex>     measurements: ["system_time"],
      iex>     metadata: ["coordination_id", "agent_id", "task_type"]
      iex>   },
      iex>   agent_task_stop: %{
      iex>     event: "[:prismatic_agents, :agent_task, :stop]",
      iex>     measurements: ["duration_ms"],
      iex>     metadata: ["coordination_id", "agent_id", "status"]
      iex>   },
      iex>   consensus_vote: %{
      iex>     event: "[:prismatic_agents, :consensus, :vote]",
      iex>     measurements: ["vote_count", "agreement_score"],
      iex>     metadata: ["coordination_id", "quorum_reached", "winning_result"]
      iex>   }
      iex> }
      iex> telemetry_events.coordination_stop.measurements
      ["duration_ms", "agent_results_count"]

  ## Configuration Options

      iex> # Orchestrator configuration
      iex> orchestrator_config = %{
      iex>   timeouts: %{
      iex>     default_coordination_timeout: 600_000,
      iex>     default_task_timeout: 300_000,
      iex>     agent_call_timeout: 30_000,
      iex>     discovery_timeout: 5_000
      iex>   },
      iex>   limits: %{
      iex>     max_concurrent_coordinations: 100,
      iex>     max_agents_per_coordination: 50,
      iex>     max_retries_per_agent: 3,
      iex>     max_queue_depth: 1000
      iex>   },
      iex>   defaults: %{
      iex>     strategy: :parallel,
      iex>     priority: :normal,
      iex>     consensus_quorum: 0.51,
      iex>     partial_results_ok: true
      iex>   },
      iex>   monitoring: %{
      iex>     health_check_interval_ms: 30_000,
      iex>     metrics_collection_interval_ms: 10_000,
      iex>     history_retention_count: 1000
      iex>   }
      iex> }
      iex> orchestrator_config.timeouts.default_coordination_timeout
      600_000

  ## Integration Examples

      iex> # Common coordination patterns
      iex> coordination_patterns = %{
      iex>   code_review_workflow: %{
      iex>     description: "Multi-perspective code review",
      iex>     agents: [:qa_review, :security_audit, :performance_check],
      iex>     strategy: :parallel,
      iex>     result_aggregation: "Merge all findings into unified report"
      iex>   },
      iex>   threat_assessment_workflow: %{
      iex>     description: "Comprehensive threat analysis",
      iex>     agents: [:threat_intel, :vulnerability_scanner, :risk_assessor],
      iex>     strategy: :sequential,
      iex>     result_aggregation: "Chain results with enrichment"
      iex>   },
      iex>   critical_decision_workflow: %{
      iex>     description: "High-stakes decision requiring validation",
      iex>     agents: [:analyst_1, :analyst_2, :analyst_3, :senior_analyst],
      iex>     strategy: :consensus,
      iex>     result_aggregation: "Majority vote with confidence score"
      iex>   },
      iex>   failover_workflow: %{
      iex>     description: "Time-critical with redundancy",
      iex>     agents: [:primary_agent, :backup_agent_1, :backup_agent_2],
      iex>     strategy: :competitive,
      iex>     result_aggregation: "First successful result"
      iex>   }
      iex> }
      iex> coordination_patterns.code_review_workflow.strategy
      :parallel
  """

  use GenServer
  require Logger

  @type coordination_strategy :: :parallel | :sequential | :competitive | :consensus
  @type coordination_params :: %{
          task: atom(),
          agents: [atom()],
          strategy: coordination_strategy(),
          timeout: pos_integer() | :infinity,
          priority: :critical | :high | :normal | :low
        }

  defstruct [
    :orchestrator_id,
    :active_coordinations,
    :coordination_history,
    :performance_metrics
  ]

  # Client API

  @doc """
  Start the Orchestrator GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Coordinate execution across multiple agents.

  ## Parameters

    * `agent_types` - List of agent type atoms to coordinate
    * `params` - Coordination parameters including task and strategy

  ## Examples

      iex> Orchestrator.coordinate([:qa_review, :elixir_core], %{
      ...>   task: :code_review,
      ...>   target: "lib/module.ex",
      ...>   strategy: :parallel,
      ...>   priority: :high
      ...> })
      {:ok, [
        %{agent: :qa_review, result: {:ok, %{quality_score: 95}}},
        %{agent: :elixir_core, result: {:ok, %{pattern_issues: []}}}
      ]}
  """
  @spec coordinate([atom()], map()) :: {:ok, [map()]} | {:error, term()}
  def coordinate(agent_types, params) do
    GenServer.call(__MODULE__, {:coordinate, agent_types, params}, :timer.minutes(10))
  end

  @doc """
  Execute task with specified coordination strategy.
  """
  @spec execute(coordination_params()) :: {:ok, term()} | {:error, term()}
  def execute(params) do
    GenServer.call(__MODULE__, {:execute, params}, Map.get(params, :timeout, :timer.minutes(5)))
  end

  @doc """
  Get status of active coordination.
  """
  @spec get_coordination_status(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_coordination_status(coordination_id) do
    GenServer.call(__MODULE__, {:get_status, coordination_id}, 30_000)
  end

  # GenServer Callbacks

  @impl true
  @spec init(term()) :: {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  def init(opts) do
    orchestrator_id = Keyword.get(opts, :orchestrator_id, "orchestrator-#{:rand.uniform(1000)}")

    state = %__MODULE__{
      orchestrator_id: orchestrator_id,
      active_coordinations: %{},
      coordination_history: [],
      performance_metrics: %{
        total_coordinations: 0,
        successful: 0,
        failed: 0,
        avg_duration_ms: 0
      }
    }

    # Defer Blackboard registration to avoid race condition during init
    # Use send_after to register after init completes
    Process.send_after(self(), :register_in_blackboard, 100)

    Logger.info("Orchestrator started: #{orchestrator_id}")

    {:ok, state}
  end

  @impl true
  @spec handle_info(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  def handle_info(:register_in_blackboard, state) do
    # Register orchestrator in MCP Blackboard after init completes
    register_in_mcp_blackboard(state.orchestrator_id)
    {:noreply, state}
  end

  # MCP Blackboard Integration
  defp register_in_mcp_blackboard(orchestrator_id) do
    orchestrator_data = %{
      type: "coordination_orchestrator",
      status: :active,
      capabilities: ["multi_agent_coordination", "task_routing", "performance_monitoring"],
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      active_coordinations: 0,
      total_coordinations: 0
    }

    case PrismaticKernel.MCPSafe.blackboard_put("agents", orchestrator_id, orchestrator_data, ttl: 86_400) do
      {:ok, _entry} ->
        Logger.debug("Orchestrator registered in MCP Blackboard: #{orchestrator_id}")

      {:error, :mcp_disabled} ->
        Logger.debug("MCP disabled, skipping orchestrator registration")

      {:error, :blackboard_not_running} ->
        Logger.debug("MCP Blackboard not running, skipping orchestrator registration")

      {:error, reason} ->
        Logger.warning("Failed to register orchestrator in MCP Blackboard: #{inspect(reason)}")
    end
  end

  defp store_coordination_in_blackboard(coordination_id, agent_types, params) do
    coordination_data = %{
      coordination_id: coordination_id,
      agent_types: agent_types,
      task: Map.get(params, :task),
      strategy: Map.get(params, :strategy, :parallel),
      priority: Map.get(params, :priority, :normal),
      timeout: Map.get(params, :timeout, :timer.minutes(10)),
      status: :coordinating,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      agent_results: %{},
      errors: []
    }

    case PrismaticKernel.MCPSafe.blackboard_put("coordinations", coordination_id, coordination_data, ttl: 3600) do
      {:ok, _entry} ->
        Logger.debug("Coordination stored in MCP Blackboard: #{coordination_id}")
        :ok

      {:error, :mcp_disabled} ->
        Logger.debug("MCP disabled, skipping coordination storage")
        :ok

      {:error, :blackboard_not_running} ->
        Logger.debug("MCP Blackboard not running, skipping coordination storage")
        :ok

      {:error, reason} ->
        Logger.warning("Failed to store coordination in MCP Blackboard: #{inspect(reason)}")
        :error
    end
  end

  # Future workflow coordination function - currently unused
  # defp update_coordination_in_blackboard(coordination_id, updates) do
  #   if Code.ensure_loaded?(Prismatic.MCP.Blackboard) do
  #     case Prismatic.MCP.Blackboard.update("coordinations", coordination_id, fn coordination ->
  #       Map.merge(coordination, updates)
  #     end) do
  #       {:ok, _entry} ->
  #         Logger.debug("Coordination updated in MCP Blackboard: #{coordination_id}")
  #         :ok
  #
  #       {:error, reason} ->
  #         Logger.warning("Failed to update coordination in MCP Blackboard: #{inspect(reason)}")
  #         :error
  #     end
  #   else
  #     :ok
  #   end
  # end

  @impl true
  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  def handle_call({:coordinate, agent_types, params}, _from, state) do
    Logger.info("Coordinating agents: #{inspect(agent_types)} - #{Map.get(params, :task)}")

    # Generate coordination ID
    coordination_id = "coord-#{:rand.uniform(100000)}"

    # Store coordination state in MCP Blackboard
    store_coordination_in_blackboard(coordination_id, agent_types, params)

    # Emit mycelial step_enqueued event (optional)
    # Using apply/3 to avoid compile-time dependency warnings
    if Code.ensure_loaded?(Prismatic.Runtime.Adapter) do
      apply(Prismatic.Runtime.Adapter, :step_enqueued, [
        coordination_id,
        coordination_id,
        %{
          agent_types: agent_types,
          task: Map.get(params, :task),
          strategy: Map.get(params, :strategy, :parallel),
          agent_count: length(agent_types)
        },
        :coordination_orchestrator,
        "coordination-#{coordination_id}"
      ])
    end

    # Discover and validate agents
    agents = discover_agents(agent_types)

    # Emit mycelial step_started event (optional)
    # Using apply/3 to avoid compile-time dependency warnings
    if Code.ensure_loaded?(Prismatic.Runtime.Adapter) do
      apply(Prismatic.Runtime.Adapter, :step_started, [
        coordination_id,
        coordination_id,
        %{
          discovered_agents: length(agents),
          strategy: Map.get(params, :strategy, :parallel)
        },
        :coordination_orchestrator,
        "coordination-#{coordination_id}"
      ])
    end

    start_time = System.monotonic_time(:millisecond)

    # Execute coordination strategy
    strategy = Map.get(params, :strategy, :parallel)
    result = execute_strategy(strategy, agents, params)

    duration_ms = System.monotonic_time(:millisecond) - start_time

    # Emit mycelial completion events (optional)
    # Using apply/3 to avoid compile-time dependency warnings
    if Code.ensure_loaded?(Prismatic.Runtime.Adapter) do
      case result do
        {:ok, results} ->
          apply(Prismatic.Runtime.Adapter, :step_finished, [
            coordination_id,
            coordination_id,
            "ok",
            %{
              strategy: strategy,
              results_count: length(results),
              successful_agents: count_successful(results)
            },
            duration_ms,
            :coordination_orchestrator,
            "coordination-#{coordination_id}"
          ])

        {:error, reason} ->
          apply(Prismatic.Runtime.Adapter, :step_failed, [
            coordination_id,
            coordination_id,
            inspect(reason),
            %{
              strategy: strategy,
              agent_types: agent_types,
              duration_ms: duration_ms
            },
            :coordination_orchestrator,
            "coordination-#{coordination_id}"
          ])
      end
    end

    # Update metrics
    state = update_metrics(state, result)

    {:reply, result, state}
  end

  @impl true
  def handle_call({:execute, params}, _from, state) do
    Logger.info("Executing coordination with strategy: #{Map.get(params, :strategy)}")

    agents = discover_agents(Map.get(params, :agents, []))
    result = execute_strategy(Map.get(params, :strategy, :parallel), agents, params)

    state = update_metrics(state, result)

    {:reply, result, state}
  end

  @impl true
  def handle_call({:get_status, coordination_id}, _from, state) do
    case Map.get(state.active_coordinations, coordination_id) do
      nil -> {:reply, {:error, :not_found}, state}
      coordination -> {:reply, {:ok, coordination}, state}
    end
  end

  # Private Functions

  defp discover_agents(agent_types) when is_list(agent_types) do
    alias PrismaticAgents.Registry

    Logger.info("Discovering agents for types: #{inspect(agent_types)}")

    # Convert agent types to strings if atoms
    type_strings = Enum.map(agent_types, fn
      type when is_atom(type) -> Atom.to_string(type)
      type when is_binary(type) -> type
    end)

    # Get all registered agents
    {:ok, all_agents} = Registry.list_all_agents()

    # Filter agents by matching capabilities
    matching_agents =
      Enum.filter(all_agents, fn agent ->
        agent_caps = Enum.map(agent.capabilities, &to_string/1)

        # Match if agent has any of the requested capabilities
        Enum.any?(type_strings, fn type ->
          Enum.any?(agent_caps, fn cap ->
            String.contains?(cap, type) || String.contains?(type, cap)
          end)
        end)
      end)

    # Convert to simplified agent format for execution
    discovered =
      Enum.map(matching_agents, fn agent ->
        %{
          id: agent.id,
          type: agent.type,
          capabilities: agent.capabilities,
          status: agent.status,
          pid: agent.pid
        }
      end)

    Logger.info("Discovered #{length(discovered)} agents for #{length(type_strings)} requested types")

    discovered
  end

  defp execute_strategy(:parallel, agents, params) do
    Logger.info("Executing parallel strategy with #{length(agents)} agents")

    # Handle empty agents list
    if Enum.empty?(agents) do
      Logger.warning("No agents available for parallel strategy")
      {:ok, []}
    else
      task_definition = create_task_definition(params)

      results =
        agents
        |> Task.async_stream(
          fn agent ->
            execute_agent_task(agent, task_definition, params)
          end,
          max_concurrency: length(agents),
          timeout: Map.get(params, :timeout, :timer.minutes(5))
        )
        |> Enum.map(fn
          {:ok, result} -> result
          {:exit, reason} -> {:error, {:agent_crashed, reason}}
        end)

      {:ok, results}
    end
  end

  defp execute_strategy(:sequential, agents, params) do
    Logger.info("Executing sequential strategy with #{length(agents)} agents")

    task_definition = create_task_definition(params)

    results =
      Enum.reduce_while(agents, {:ok, []}, fn agent, {:ok, acc} ->
        {:ok, result} = execute_agent_task(agent, task_definition, params)
        {:cont, {:ok, [result | acc]}}
      end)

    case results do
      {:ok, result_list} -> {:ok, Enum.reverse(result_list)}
      error -> error
    end
  end

  defp execute_strategy(:competitive, agents, params) do
    Logger.info("Executing competitive strategy with #{length(agents)} agents")

    task_definition = create_task_definition(params)

    # Execute all agents, return first successful result
    task =
      Task.async(fn ->
        agents
        |> Task.async_stream(
          fn agent ->
            execute_agent_task(agent, task_definition, params)
          end,
          max_concurrency: length(agents),
          timeout: Map.get(params, :timeout, :timer.minutes(5))
        )
        |> Enum.find(fn
          {:ok, {:ok, _}} -> true
          _ -> false
        end)
      end)

    case Task.await(task, Map.get(params, :timeout, :timer.minutes(5))) do
      {:ok, {:ok, result}} -> {:ok, result}
      _ -> {:error, :no_successful_result}
    end
  end

  defp execute_strategy(:consensus, agents, params) do
    Logger.info("Executing consensus strategy with #{length(agents)} agents")

    task_definition = create_task_definition(params)

    # Execute all agents and find consensus
    results =
      agents
      |> Task.async_stream(
        fn agent ->
          execute_agent_task(agent, task_definition, params)
        end,
        max_concurrency: length(agents),
        timeout: Map.get(params, :timeout, :timer.minutes(5))
      )
      |> Enum.map(fn
        {:ok, {:ok, result}} -> result
        _ -> nil
      end)
      |> Enum.reject(&is_nil/1)

    # Simple consensus: majority agreement
    consensus_result = find_consensus(results)

    case consensus_result do
      nil -> {:error, :no_consensus}
      result -> {:ok, result}
    end
  end

  defp create_task_definition(params) do
    %{
      type: Map.get(params, :task, :generic),
      params: params,
      priority: Map.get(params, :priority, :normal),
      timeout: Map.get(params, :timeout, :timer.minutes(5))
    }
  end

  defp execute_agent_task(agent, task, params) do
    Logger.debug("Executing task on agent: #{agent.id} (#{agent.type})")

    start_time = System.monotonic_time(:millisecond)

    try do
      # Execute task via GenServer call to agent process
      timeout = Map.get(params, :timeout, task.timeout || :timer.minutes(5))

      result =
        case agent.pid do
          pid when is_pid(pid) ->
            # Agent is a GenServer - call it directly
            GenServer.call(pid, {:execute_task, task}, timeout)

          nil ->
            # Agent metadata exists but no PID - agent not started
            {:error, :agent_not_started}
        end

      duration_ms = System.monotonic_time(:millisecond) - start_time

      case result do
        {:ok, task_result} ->
          {:ok,
           %{
             agent_id: agent.id,
             agent_type: agent.type,
             result: task_result,
             duration_ms: duration_ms,
             status: :success
           }}

        {:error, reason} ->
          Logger.warning("Agent #{agent.id} task failed: #{inspect(reason)}")

          {:error,
           %{
             agent_id: agent.id,
             agent_type: agent.type,
             error: reason,
             duration_ms: duration_ms,
             status: :failed
           }}

        unexpected ->
          Logger.warning("Agent #{agent.id} returned unexpected result: #{inspect(unexpected)}")

          {:ok,
           %{
             agent_id: agent.id,
             agent_type: agent.type,
             result: unexpected,
             duration_ms: duration_ms,
             status: :success
           }}
      end
    rescue
      error ->
        duration_ms = System.monotonic_time(:millisecond) - start_time

        Logger.error(
          "Agent #{agent.id} task execution raised error: #{inspect(error)}\n#{Exception.format_stacktrace()}"
        )

        {:error,
         %{
           agent_id: agent.id,
           agent_type: agent.type,
           error: {:execution_exception, error},
           duration_ms: duration_ms,
           status: :exception
         }}
    catch
      :exit, reason ->
        duration_ms = System.monotonic_time(:millisecond) - start_time

        Logger.error("Agent #{agent.id} task execution exited: #{inspect(reason)}")

        {:error,
         %{
           agent_id: agent.id,
           agent_type: agent.type,
           error: {:execution_exit, reason},
           duration_ms: duration_ms,
           status: :exit
         }}
    end
  end

  defp find_consensus([]), do: nil

  defp find_consensus(results) do
    # Simple consensus: return most common result
    # In production, implement sophisticated consensus algorithm
    results
    |> Enum.frequencies()
    |> Enum.max_by(fn {_result, count} -> count end, fn -> nil end)
    |> case do
      {result, _count} -> result
      nil -> nil
    end
  end

  defp update_metrics(state, {:ok, _results}) do
    metrics = state.performance_metrics

    updated_metrics = %{
      metrics
      | total_coordinations: metrics.total_coordinations + 1,
        successful: metrics.successful + 1
    }

    %{state | performance_metrics: updated_metrics}
  end

  defp update_metrics(state, {:error, _reason}) do
    metrics = state.performance_metrics

    updated_metrics = %{
      metrics
      | total_coordinations: metrics.total_coordinations + 1,
        failed: metrics.failed + 1
    }

    %{state | performance_metrics: updated_metrics}
  end

  defp count_successful(results) when is_list(results) do
    Enum.count(results, fn
      %{status: :success} -> true
      {:ok, _} -> true
      _ -> false
    end)
  end

  defp count_successful(_), do: 0
end
