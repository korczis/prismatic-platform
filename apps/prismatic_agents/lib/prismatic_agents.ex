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
  """

  alias PrismaticAgents.{Registry, Runtime, Health, Coordination}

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
      iex> length(agents) > 0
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
end
