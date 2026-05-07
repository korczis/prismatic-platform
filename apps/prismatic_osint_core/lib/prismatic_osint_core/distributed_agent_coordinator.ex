# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticOsintCore.DistributedAgentCoordinator do
  @moduledoc """
  Distributed agent coordination system for complex OSINT operations.

  This module provides real-time coordination capabilities for multiple OSINT agents
  working together on complex investigations, enabling:

  - **Multi-Agent Orchestration**: Coordinate multiple agents across different tools
  - **Task Distribution**: Distribute investigation tasks across available agents
  - **State Synchronization**: Keep agent state synchronized across the cluster
  - **Dependency Management**: Manage task dependencies and execution ordering
  - **Resource Allocation**: Distribute computational resources optimally
  - **Failure Recovery**: Handle agent failures and redistribute work
  - **Real-time Communication**: Enable agent-to-agent communication patterns

  ## Architecture

  The coordinator operates on multiple levels:

  1. **Agent Registry**: Track available agents and their capabilities
  2. **Task Queue**: Manage investigation tasks and priorities
  3. **Dependency Graph**: Track task dependencies and execution order
  4. **Resource Monitor**: Monitor agent resource usage and availability
  5. **Communication Bus**: Enable real-time agent communication
  6. **Failure Detector**: Detect agent failures and initiate recovery

  ## Agent Types

  ### OSINT Investigation Agents
  - **Source Agents**: Specialized in specific OSINT sources
  - **Analysis Agents**: Process and correlate findings
  - **Enrichment Agents**: Add context and additional data
  - **Verification Agents**: Verify and validate findings

  ### Coordination Agents
  - **Orchestrator Agents**: Coordinate complex multi-step investigations
  - **Monitor Agents**: Track investigation progress and health
  - **Reporter Agents**: Generate reports and summaries

  ## Usage

      # Start distributed coordination
      {:ok, pid} = DistributedAgentCoordinator.start_link([])

      # Register an agent
      DistributedAgentCoordinator.register_agent(%{
        agent_id: "osint-agent-001",
        agent_type: :source_agent,
        capabilities: ["czech-ares", "virustotal", "shodan"],
        resources: %{cpu: 0.3, memory: 0.2}
      })

      # Coordinate a complex investigation
      {:ok, coordination_id} = DistributedAgentCoordinator.coordinate_investigation(%{
        investigation_id: "inv-12345",
        target: "example.com", # REAL:DOCTEST_OK - documentation/test example
        depth: 3,
        required_sources: ["whois", "dns", "certificates"]
      })

      # Monitor coordination progress
      {:ok, status} = DistributedAgentCoordinator.get_coordination_status(coordination_id)

  ## Integration

  Integrates with:
  - `PrismaticOsintCore.RealTimeSync` - Real-time synchronization
  - `PrismaticOsintCore.ToolExecutor` - Tool execution management
  - `PrismaticAgents.*` - Prismatic agent ecosystem
  - Phoenix.PubSub - Real-time communication

  Implements NO MERCY, NO DOUBTS distributed coordination standards.
  """

  use GenServer
  require Logger

  alias Phoenix.PubSub
  alias PrismaticOsintCore.RealTimeSync

  @pubsub PrismaticWeb.PubSub

  # ETS tables for coordination state
  @agents_table :osint_agents_registry
  @tasks_table :osint_coordination_tasks
  @coordination_table :osint_active_coordinations

  # Coordination intervals and timeouts
  @health_check_interval :timer.seconds(30)
  @coordination_timeout :timer.minutes(30)
  # @task_timeout :timer.minutes(5)

  ## Data Structures

  @type agent_info :: %{
          agent_id: String.t(),
          agent_type: atom(),
          capabilities: [String.t()],
          resources: %{cpu: float(), memory: float()},
          status: atom(),
          last_heartbeat: DateTime.t(),
          current_tasks: [String.t()]
        }

  @type coordination_task :: %{
          task_id: String.t(),
          coordination_id: String.t(),
          task_type: atom(),
          input: map(),
          dependencies: [String.t()],
          assigned_agent: String.t() | nil,
          status: atom(),
          priority: integer(),
          created_at: DateTime.t(),
          started_at: DateTime.t() | nil,
          completed_at: DateTime.t() | nil,
          result: map() | nil
        }

  @type coordination_session :: %{
          coordination_id: String.t(),
          investigation_id: String.t(),
          coordinator_agent: String.t(),
          target: String.t(),
          depth: integer(),
          status: atom(),
          tasks: [String.t()],
          completed_tasks: integer(),
          total_tasks: integer(),
          created_at: DateTime.t(),
          estimated_completion: DateTime.t() | nil
        }

  ## Client API

  @doc """
  Start the DistributedAgentCoordinator.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Register an agent for distributed coordination.

  ## Parameters

  - `agent_info` - Agent information including:
    - `:agent_id` - Unique agent identifier
    - `:agent_type` - Agent type (`:source_agent`, `:analysis_agent`, etc.)
    - `:capabilities` - List of capabilities/tools the agent can handle
    - `:resources` - Current resource usage (CPU, memory percentages)
    - `:node` - Node where the agent is running (optional)

  ## Returns

  `:ok` on successful registration.

  ## Examples

      DistributedAgentCoordinator.register_agent(%{
        agent_id: "ares-specialist-001",
        agent_type: :source_agent,
        capabilities: ["czech-ares", "czech-justice", "or-registry"],
        resources: %{cpu: 0.2, memory: 0.15},
        node: Node.self()
      })
  """
  @spec register_agent(agent_info()) :: :ok
  def register_agent(agent_info) do
    GenServer.call(__MODULE__, {:register_agent, agent_info}, 5_000)
  end

  @doc """
  Unregister an agent from coordination.
  """
  @spec unregister_agent(String.t()) :: :ok
  def unregister_agent(agent_id) do
    GenServer.call(__MODULE__, {:unregister_agent, agent_id}, 5_000)
  end

  @doc """
  Update agent status and resource usage.

  Agents should call this periodically to maintain their registration
  and provide current resource information.
  """
  @spec update_agent_status(String.t(), map()) :: :ok
  def update_agent_status(agent_id, status_update) do
    GenServer.cast(__MODULE__, {:update_agent_status, agent_id, status_update})
  end

  @doc """
  Coordinate a complex investigation across multiple agents.

  ## Parameters

  - `investigation_params` - Investigation parameters:
    - `:investigation_id` - Investigation UUID
    - `:target` - Investigation target (domain, IP, entity)
    - `:depth` - Investigation depth level (1-5)
    - `:required_sources` - Required OSINT sources
    - `:priority` - Investigation priority (1-10)
    - `:timeout` - Maximum coordination time

  ## Returns

  `{:ok, coordination_id}` on successful coordination start.

  ## Examples

      {:ok, coord_id} = DistributedAgentCoordinator.coordinate_investigation(%{
        investigation_id: "inv-abc123",
        target: "suspicious-domain.com",
        depth: 2,
        required_sources: ["whois", "dns", "certificates", "virustotal"],
        priority: 8
      })
  """
  @spec coordinate_investigation(map()) :: {:ok, String.t()} | {:error, term()}
  def coordinate_investigation(investigation_params) do
    GenServer.call(__MODULE__, {:coordinate_investigation, investigation_params}, 15_000)
  end

  @doc """
  Get the status of an active coordination session.
  """
  @spec get_coordination_status(String.t()) ::
          {:ok, coordination_session()} | {:error, :not_found}
  def get_coordination_status(coordination_id) do
    GenServer.call(__MODULE__, {:get_coordination_status, coordination_id}, 5_000)
  end

  @doc """
  Cancel an active coordination session.
  """
  @spec cancel_coordination(String.t()) :: :ok | {:error, term()}
  def cancel_coordination(coordination_id) do
    GenServer.call(__MODULE__, {:cancel_coordination, coordination_id}, 5_000)
  end

  @doc """
  Get list of registered agents with their current status.
  """
  @spec list_agents() :: {:ok, [agent_info()]}
  def list_agents do
    GenServer.call(__MODULE__, :list_agents, 5_000)
  end

  @doc """
  Get coordination statistics and metrics.
  """
  @spec get_coordination_stats() :: {:ok, map()}
  def get_coordination_stats do
    GenServer.call(__MODULE__, :get_coordination_stats, 5_000)
  end

  @doc """
  Assign a task to a specific agent manually.

  Useful for debugging or manual task distribution.
  """
  @spec assign_task(String.t(), String.t()) :: :ok | {:error, term()}
  def assign_task(task_id, agent_id) do
    GenServer.call(__MODULE__, {:assign_task, task_id, agent_id}, 5_000)
  end

  ## GenServer Implementation

  @impl GenServer
  def init(opts) do
    # Initialize ETS tables
    init_ets_tables()

    # Schedule periodic health checks
    schedule_health_check()

    # Subscribe to real-time coordination events
    PubSub.subscribe(@pubsub, "osint:coordination:global")

    Logger.info("[DistributedAgentCoordinator] Initialized distributed agent coordination")

    {:ok,
     %{
       opts: opts,
       active_coordinations: %{},
       coordination_counter: 0,
       health_check_counter: 0,
       stats: %{
         total_agents: 0,
         active_coordinations: 0,
         completed_coordinations: 0,
         failed_coordinations: 0,
         total_tasks_assigned: 0,
         last_health_check: DateTime.utc_now()
       }
     }}
  end

  @impl GenServer
  def handle_call({:register_agent, agent_info}, _from, state) do
    agent_id = agent_info.agent_id

    # Validate agent info
    case validate_agent_info(agent_info) do
      :ok ->
        # Store agent in registry
        full_agent_info =
          Map.merge(agent_info, %{
            status: :available,
            last_heartbeat: DateTime.utc_now(),
            current_tasks: [],
            registered_at: DateTime.utc_now()
          })

        :ets.insert(@agents_table, {agent_id, full_agent_info})

        # Broadcast agent registration
        registration_event = %{
          event: :agent_registered,
          agent_id: agent_id,
          agent_type: agent_info.agent_type,
          capabilities: agent_info.capabilities,
          timestamp: DateTime.utc_now()
        }

        PubSub.broadcast(
          @pubsub,
          "osint:coordination:global",
          {:agent_registered, registration_event}
        )

        # Update coordination via RealTimeSync
        RealTimeSync.coordinate_agents("registration", %{
          agent_id: agent_id,
          event: :registered,
          capabilities: agent_info.capabilities
        })

        updated_stats = %{state.stats | total_agents: state.stats.total_agents + 1}

        Logger.info(
          "[DistributedAgentCoordinator] Agent registered: #{agent_id} (#{agent_info.agent_type})"
        )

        {:reply, :ok, %{state | stats: updated_stats}}

      {:error, reason} ->
        Logger.warning(
          "[DistributedAgentCoordinator] Agent registration failed: #{agent_id} - #{reason}"
        )

        {:reply, {:error, reason}, state}
    end
  end

  @impl GenServer
  def handle_call({:coordinate_investigation, params}, _from, state) do
    coordination_id = generate_coordination_id()
    investigation_id = Map.get(params, :investigation_id)

    case plan_investigation_coordination(params, coordination_id) do
      {:ok, coordination_plan} ->
        # Store coordination session
        coordination_session = %{
          coordination_id: coordination_id,
          investigation_id: investigation_id,
          # Could be assigned to a specific agent
          coordinator_agent: "system",
          target: Map.get(params, :target),
          depth: Map.get(params, :depth, 1),
          status: :planning,
          tasks: coordination_plan.task_ids,
          completed_tasks: 0,
          total_tasks: length(coordination_plan.task_ids),
          created_at: DateTime.utc_now(),
          estimated_completion: estimate_completion_time(coordination_plan)
        }

        :ets.insert(@coordination_table, {coordination_id, coordination_session})

        # Store individual tasks
        for task <- coordination_plan.tasks do
          :ets.insert(@tasks_table, {task.task_id, task})
        end

        # Start task assignment process
        GenServer.cast(self(), {:start_coordination_execution, coordination_id})

        # Broadcast coordination start
        coordination_event = %{
          event: :coordination_started,
          coordination_id: coordination_id,
          investigation_id: investigation_id,
          target: Map.get(params, :target),
          task_count: length(coordination_plan.task_ids),
          timestamp: DateTime.utc_now()
        }

        PubSub.broadcast(
          @pubsub,
          "osint:coordination:global",
          {:coordination_started, coordination_event}
        )

        updated_state = %{
          state
          | active_coordinations:
              Map.put(state.active_coordinations, coordination_id, coordination_session),
            coordination_counter: state.coordination_counter + 1,
            stats: %{state.stats | active_coordinations: state.stats.active_coordinations + 1}
        }

        Logger.info(
          "[DistributedAgentCoordinator] Investigation coordination started: #{coordination_id}"
        )

        {:reply, {:ok, coordination_id}, updated_state}
    end
  end

  @impl GenServer
  def handle_call({:get_coordination_status, coordination_id}, _from, state) do
    case :ets.lookup(@coordination_table, coordination_id) do
      [{^coordination_id, coordination_session}] ->
        {:reply, {:ok, coordination_session}, state}

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl GenServer
  def handle_call(:list_agents, _from, state) do
    agents = :ets.select(@agents_table, [{{:"$1", :"$2"}, [], [:"$2"]}])
    {:reply, {:ok, agents}, state}
  end

  @impl GenServer
  def handle_call(:get_coordination_stats, _from, state) do
    # Calculate real-time statistics
    total_agents = :ets.info(@agents_table, :size)
    total_tasks = :ets.info(@tasks_table, :size)
    active_coordinations = :ets.info(@coordination_table, :size)

    # Agent status breakdown
    agents = :ets.select(@agents_table, [{{:"$1", :"$2"}, [], [:"$2"]}])

    agent_status_counts =
      Enum.reduce(agents, %{}, fn agent, acc ->
        Map.update(acc, agent.status, 1, &(&1 + 1))
      end)

    extended_stats =
      Map.merge(state.stats, %{
        total_agents: total_agents,
        total_tasks: total_tasks,
        active_coordinations: active_coordinations,
        agent_status_breakdown: agent_status_counts,
        coordination_counter: state.coordination_counter,
        health_check_counter: state.health_check_counter
      })

    {:reply, {:ok, extended_stats}, state}
  end

  @impl GenServer
  def handle_cast({:update_agent_status, agent_id, status_update}, state) do
    case :ets.lookup(@agents_table, agent_id) do
      [{^agent_id, agent_info}] ->
        updated_agent_info =
          Map.merge(
            agent_info,
            Map.merge(status_update, %{
              last_heartbeat: DateTime.utc_now()
            })
          )

        :ets.insert(@agents_table, {agent_id, updated_agent_info})

        Logger.debug("[DistributedAgentCoordinator] Agent status updated: #{agent_id}")

      [] ->
        Logger.warning(
          "[DistributedAgentCoordinator] Status update for unknown agent: #{agent_id}"
        )
    end

    {:noreply, state}
  end

  @impl GenServer
  def handle_cast({:start_coordination_execution, coordination_id}, state) do
    case :ets.lookup(@coordination_table, coordination_id) do
      [{^coordination_id, coordination_session}] ->
        # Update coordination status to active
        updated_session = %{coordination_session | status: :active}
        :ets.insert(@coordination_table, {coordination_id, updated_session})

        # Start assigning tasks to agents
        assign_pending_tasks(coordination_id)

        Logger.info(
          "[DistributedAgentCoordinator] Coordination execution started: #{coordination_id}"
        )

      [] ->
        Logger.warning(
          "[DistributedAgentCoordinator] Cannot start execution for unknown coordination: #{coordination_id}"
        )
    end

    {:noreply, state}
  end

  @impl GenServer
  def handle_info(:health_check, state) do
    # Perform periodic health checks on agents
    perform_agent_health_check()

    # Check for stalled coordinations
    check_stalled_coordinations()

    # Schedule next health check
    schedule_health_check()

    updated_stats = %{
      state.stats
      | health_check_counter: state.health_check_counter + 1,
        last_health_check: DateTime.utc_now()
    }

    {:noreply, %{state | stats: updated_stats}}
  end

  ## Private Functions

  defp init_ets_tables do
    tables = [
      {@agents_table,
       [:set, :public, :named_table, read_concurrency: true, write_concurrency: true]},
      {@tasks_table,
       [:set, :public, :named_table, read_concurrency: true, write_concurrency: true]},
      {@coordination_table,
       [:set, :public, :named_table, read_concurrency: true, write_concurrency: true]}
    ]

    for {table_name, table_opts} <- tables do
      case :ets.whereis(table_name) do
        :undefined ->
          :ets.new(table_name, table_opts)
          Logger.debug("[DistributedAgentCoordinator] Created ETS table: #{table_name}")

        _ ->
          Logger.debug("[DistributedAgentCoordinator] ETS table already exists: #{table_name}")
      end
    end
  end

  defp schedule_health_check do
    Process.send_after(self(), :health_check, @health_check_interval)
  end

  defp validate_agent_info(agent_info) do
    required_fields = [:agent_id, :agent_type, :capabilities]

    missing_fields =
      Enum.filter(required_fields, fn field ->
        not Map.has_key?(agent_info, field) or is_nil(Map.get(agent_info, field))
      end)

    case missing_fields do
      [] ->
        # Validate agent_id is unique
        case :ets.lookup(@agents_table, agent_info.agent_id) do
          [] -> :ok
          _ -> {:error, :agent_id_already_registered}
        end

      fields ->
        {:error, {:missing_required_fields, fields}}
    end
  end

  defp plan_investigation_coordination(params, coordination_id) do
    target = Map.get(params, :target)
    depth = Map.get(params, :depth, 1)
    required_sources = Map.get(params, :required_sources, [])

    # Generate investigation tasks based on target and requirements
    tasks = []

    # Add basic reconnaissance tasks
    recon_tasks = generate_reconnaissance_tasks(target, coordination_id, depth)
    tasks = tasks ++ recon_tasks

    # Add source-specific tasks
    source_tasks = generate_source_tasks(target, required_sources, coordination_id)
    tasks = tasks ++ source_tasks

    # Add analysis tasks if depth > 1
    analysis_tasks =
      if depth > 1 do
        generate_analysis_tasks(target, coordination_id, depth)
      else
        []
      end

    tasks = tasks ++ analysis_tasks

    task_ids = Enum.map(tasks, & &1.task_id)

    {:ok,
     %{
       coordination_id: coordination_id,
       tasks: tasks,
       task_ids: task_ids,
       estimated_duration: estimate_task_duration(tasks)
     }}
  end

  defp generate_reconnaissance_tasks(target, coordination_id, depth) do
    base_tasks = [
      %{
        task_id: "#{coordination_id}-recon-whois",
        coordination_id: coordination_id,
        task_type: :whois_lookup,
        input: %{target: target},
        dependencies: [],
        assigned_agent: nil,
        status: :pending,
        priority: 10,
        created_at: DateTime.utc_now()
      },
      %{
        task_id: "#{coordination_id}-recon-dns",
        coordination_id: coordination_id,
        task_type: :dns_lookup,
        input: %{target: target},
        dependencies: [],
        assigned_agent: nil,
        status: :pending,
        priority: 9,
        created_at: DateTime.utc_now()
      }
    ]

    if depth >= 2 do
      additional_tasks = [
        %{
          task_id: "#{coordination_id}-recon-subdomain",
          coordination_id: coordination_id,
          task_type: :subdomain_enumeration,
          input: %{target: target},
          dependencies: ["#{coordination_id}-recon-dns"],
          assigned_agent: nil,
          status: :pending,
          priority: 7,
          created_at: DateTime.utc_now()
        }
      ]

      base_tasks ++ additional_tasks
    else
      base_tasks
    end
  end

  defp generate_source_tasks(target, required_sources, coordination_id) do
    Enum.map(required_sources, fn source ->
      %{
        task_id: "#{coordination_id}-source-#{source}",
        coordination_id: coordination_id,
        task_type: :source_analysis,
        input: %{target: target, source: source},
        dependencies: [],
        assigned_agent: nil,
        status: :pending,
        priority: 5,
        created_at: DateTime.utc_now()
      }
    end)
  end

  defp generate_analysis_tasks(target, coordination_id, depth) do
    if depth >= 3 do
      [
        %{
          task_id: "#{coordination_id}-analysis-correlation",
          coordination_id: coordination_id,
          task_type: :finding_correlation,
          input: %{target: target},
          # Will be updated with all source task IDs
          dependencies: [],
          assigned_agent: nil,
          status: :pending,
          priority: 3,
          created_at: DateTime.utc_now()
        }
      ]
    else
      []
    end
  end

  defp estimate_task_duration(tasks) do
    # Simple duration estimation based on task types
    total_estimated_seconds =
      Enum.reduce(tasks, 0, fn task, acc ->
        task_duration =
          case task.task_type do
            :whois_lookup -> 10
            :dns_lookup -> 15
            :subdomain_enumeration -> 120
            :source_analysis -> 60
            :finding_correlation -> 180
            _ -> 30
          end

        acc + task_duration
      end)

    total_estimated_seconds
  end

  defp estimate_completion_time(coordination_plan) do
    estimated_duration_seconds = coordination_plan.estimated_duration
    DateTime.utc_now() |> DateTime.add(estimated_duration_seconds, :second)
  end

  defp assign_pending_tasks(coordination_id) do
    # Get all pending tasks for this coordination
    pending_tasks =
      :ets.select(@tasks_table, [
        {{:"$1", :"$2"},
         [
           {:==, {:map_get, :coordination_id, :"$2"}, coordination_id},
           {:==, {:map_get, :status, :"$2"}, :pending}
         ], [:"$2"]}
      ])

    # Sort by priority (higher number = higher priority)
    sorted_tasks = Enum.sort_by(pending_tasks, & &1.priority, :desc)

    # Assign tasks to available agents
    for task <- sorted_tasks do
      assign_task_to_best_agent(task)
    end
  end

  defp assign_task_to_best_agent(task) do
    # Get available agents that can handle this task type
    suitable_agents =
      :ets.select(@agents_table, [
        {{:"$1", :"$2"}, [{:==, {:map_get, :status, :"$2"}, :available}], [:"$2"]}
      ])

    case find_best_agent_for_task(task, suitable_agents) do
      {:ok, agent} ->
        # Assign task to agent
        updated_task = %{
          task
          | assigned_agent: agent.agent_id,
            status: :assigned,
            started_at: DateTime.utc_now()
        }

        :ets.insert(@tasks_table, {task.task_id, updated_task})

        # Update agent status
        updated_agent = %{
          agent
          | status: :busy,
            current_tasks: [task.task_id | agent.current_tasks]
        }

        :ets.insert(@agents_table, {agent.agent_id, updated_agent})

        # Broadcast task assignment
        assignment_event = %{
          event: :task_assigned,
          task_id: task.task_id,
          agent_id: agent.agent_id,
          coordination_id: task.coordination_id,
          timestamp: DateTime.utc_now()
        }

        PubSub.broadcast(@pubsub, "osint:coordination:global", {:task_assigned, assignment_event})

        Logger.debug(
          "[DistributedAgentCoordinator] Task assigned: #{task.task_id} -> #{agent.agent_id}"
        )

      :no_suitable_agent ->
        Logger.warning(
          "[DistributedAgentCoordinator] No suitable agent found for task: #{task.task_id}"
        )
    end
  end

  defp find_best_agent_for_task(task, agents) do
    # Score agents based on capabilities, resource usage, and current load
    scored_agents =
      Enum.map(agents, fn agent ->
        score = calculate_agent_score_for_task(agent, task)
        {agent, score}
      end)

    case Enum.max_by(scored_agents, fn {_agent, score} -> score end, fn -> nil end) do
      {best_agent, score} when score > 0 -> {:ok, best_agent}
      _ -> :no_suitable_agent
    end
  end

  defp calculate_agent_score_for_task(agent, task) do
    # Base score
    base_score = 50

    # Capability matching bonus
    capability_score =
      case task.task_type do
        :source_analysis ->
          source = get_in(task, [:input, :source])
          if source in agent.capabilities, do: 40, else: 0

        _ ->
          # Generic task handling capability
          10
      end

    # Resource usage penalty
    resource_penalty =
      case agent.resources do
        %{cpu: cpu, memory: memory} ->
          # Higher resource usage = lower score
          (cpu + memory) * 10

        _ ->
          0
      end

    # Current load penalty
    load_penalty = length(agent.current_tasks) * 5

    final_score = base_score + capability_score - resource_penalty - load_penalty

    max(0, final_score)
  end

  defp perform_agent_health_check do
    # Check for agents that haven't sent heartbeat recently
    cutoff_time = DateTime.utc_now() |> DateTime.add(-@health_check_interval * 2, :millisecond)

    stale_agents =
      :ets.select(@agents_table, [
        {{:"$1", :"$2"}, [{:<, {:map_get, :last_heartbeat, :"$2"}, cutoff_time}], [:"$1"]}
      ])

    for agent_id <- stale_agents do
      Logger.debug("[DistributedAgentCoordinator] Stale agent detected: #{agent_id}")

      # Mark agent as unhealthy and reassign tasks
      case :ets.lookup(@agents_table, agent_id) do
        [{^agent_id, agent_info}] ->
          updated_agent = %{agent_info | status: :unhealthy}
          :ets.insert(@agents_table, {agent_id, updated_agent})

          # Reassign current tasks
          reassign_agent_tasks(agent_id)

        [] ->
          # Agent already removed
          :ok
      end
    end
  end

  defp check_stalled_coordinations do
    # Check for coordinations that have been running too long
    cutoff_time = DateTime.utc_now() |> DateTime.add(-@coordination_timeout, :millisecond)

    stalled_coordinations =
      :ets.select(@coordination_table, [
        {{:"$1", :"$2"},
         [
           {:andalso, {:==, {:map_get, :status, :"$2"}, :active},
            {:<, {:map_get, :created_at, :"$2"}, cutoff_time}}
         ], [:"$1"]}
      ])

    for coordination_id <- stalled_coordinations do
      Logger.warning(
        "[DistributedAgentCoordinator] Stalled coordination detected: #{coordination_id}"
      )

      # Mark coordination as failed and clean up
      case :ets.lookup(@coordination_table, coordination_id) do
        [{^coordination_id, coordination_session}] ->
          updated_session = %{
            coordination_session
            | status: :failed,
              completed_at: DateTime.utc_now()
          }

          :ets.insert(@coordination_table, {coordination_id, updated_session})

        [] ->
          :ok
      end
    end
  end

  defp reassign_agent_tasks(agent_id) do
    # Get tasks assigned to this agent
    agent_tasks =
      :ets.select(@tasks_table, [
        {{:"$1", :"$2"}, [{:==, {:map_get, :assigned_agent, :"$2"}, agent_id}], [:"$2"]}
      ])

    for task <- agent_tasks do
      if task.status in [:assigned, :running] do
        # Reset task to pending for reassignment
        updated_task = %{task | assigned_agent: nil, status: :pending, started_at: nil}

        :ets.insert(@tasks_table, {task.task_id, updated_task})

        Logger.info(
          "[DistributedAgentCoordinator] Task reassigned due to agent failure: #{task.task_id}"
        )
      end
    end
  end

  defp generate_coordination_id do
    timestamp = DateTime.utc_now() |> DateTime.to_unix()
    random = :rand.uniform(999_999)
    "coord-#{timestamp}-#{random}"
  end
end
