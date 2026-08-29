---
title: Prismatic Agents - Development Guide
application: prismatic_agents
category: Agent Runtime & Coordination
version: 0.1.0
status: production
---

# Prismatic Agents - Development Guide

Enterprise-grade agent registry, runtime, coordination, and performance monitoring system for managing 100+ specialized AI agents across hierarchical command structures.

## Table of Contents

- [Architecture Overview](#architecture-overview)
- [Runtime API Reference](#runtime-api-reference)
- [Agent Lifecycle Management](#agent-lifecycle-management)
- [Coordination Patterns](#coordination-patterns)
- [Health Monitoring](#health-monitoring)
- [Telemetry Integration](#telemetry-integration)
- [Creating Custom Agents](#creating-custom-agents)
- [Performance Tuning](#performance-tuning)
- [Production Deployment](#production-deployment)

## Architecture Overview

### Core Components

```
prismatic_agents/
├── lib/
│   ├── prismatic_agents.ex              # Main API module
│   ├── prismatic_agents/
│   │   ├── application.ex               # OTP Application supervisor
│   │   ├── registry.ex                  # Agent registration & discovery
│   │   ├── runtime/
│   │   │   ├── agent.ex                 # Base GenServer agent implementation
│   │   │   └── loader.ex                # Agent spec loader (.claude/agents/)
│   │   ├── coordination/
│   │   │   └── task_router.ex           # Intelligent task routing
│   │   └── health/
│   │       └── monitor.ex               # System-wide health monitoring
│   └── ...
├── test/                                # Comprehensive test suite
└── ...
```

### OTP Supervision Tree

```elixir
defmodule PrismaticAgents.Application do
  use Application

  @impl true
  def start(_type, _args) do
    children = [
      # Agent Registry (Elixir Registry + ETS)
      {Registry, keys: :unique, name: PrismaticAgents.Registry},

      # Dynamic Supervisor for agent processes
      {DynamicSupervisor, strategy: :one_for_one, name: PrismaticAgents.DynamicSupervisor},

      # Task Router for intelligent agent selection
      PrismaticAgents.Coordination.TaskRouter,

      # Health Monitor for system-wide health checks
      PrismaticAgents.Health.Monitor
    ]

    opts = [strategy: :one_for_one, name: PrismaticAgents.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
```

### Agent State Machine

```elixir
# Agent State Structure
%{
  id: "osint_specialist",              # Unique identifier
  type: "intelligence",                # Agent classification
  capabilities: ["osint", "analysis"], # What agent can do
  config: %{max_concurrent_tasks: 5},  # Agent-specific configuration
  metadata: %{},                       # Additional metadata
  status: :idle,                       # Current status (:idle | :busy | :error | :stopped)
  task_count: 42,                      # Total tasks executed
  total_duration: 125000,              # Total execution time (ms)
  success_count: 40,                   # Successful task count
  error_count: 2,                      # Failed task count
  current_task: nil,                   # Currently executing task
  started_at: ~U[2025-09-30 12:00:00Z],
  last_task_at: ~U[2025-09-30 14:30:00Z]
}
```

## Runtime API Reference

### PrismaticAgents Module

#### start_agent/1

Starts an agent with the given specification.

```elixir
@spec start_agent(map()) :: {:ok, pid()} | {:error, term()}

# Example
spec = %{
  id: "osint_specialist",
  type: "intelligence",
  capabilities: ["osint", "data_analysis", "web_scraping"],
  config: %{
    max_concurrent_tasks: 5,
    timeout: 300_000,  # 5 minutes
    retry_attempts: 3
  },
  metadata: %{
    description: "Expert OSINT analyst for open source intelligence",
    version: "1.0.0"
  }
}

{:ok, pid} = PrismaticAgents.start_agent(spec)
```

**Parameters:**
- `:id` (required) - Unique agent identifier
- `:type` (required) - Agent type/classification
- `:capabilities` (required) - List of agent capabilities
- `:config` (optional) - Configuration map
- `:metadata` (optional) - Additional metadata

**Returns:**
- `{:ok, pid}` - Successfully started agent process
- `{:error, reason}` - Startup failed

#### stop_agent/1

Stops an agent by ID.

```elixir
@spec stop_agent(String.t()) :: :ok | {:error, :not_found}

PrismaticAgents.stop_agent("osint_specialist")
# => :ok
```

#### execute_task/2

Executes a task on a specific agent.

```elixir
@spec execute_task(String.t(), map()) :: {:ok, term()} | {:error, term()}

task = %{
  type: "domain_analysis",
  data: %{
    target: "example.com",
    depth: 3,
    include_subdomains: true
  }
}

{:ok, result} = PrismaticAgents.execute_task("osint_specialist", task)

# Result structure
%{
  status: :success,
  data: %{
    domain: "example.com",
    subdomains: ["www.example.com", "api.example.com"],
    technologies: ["nginx", "react"],
    security_headers: %{...}
  },
  duration: 1523,  # milliseconds
  agent_id: "osint_specialist",
  timestamp: ~U[2025-09-30 14:35:22Z]
}
```

**Task Specification:**
- `:type` (required) - Task type identifier
- `:data` (required) - Task-specific data payload
- `:priority` (optional) - Task priority (`:low`, `:normal`, `:high`, `:critical`)
- `:timeout` (optional) - Task-specific timeout override

#### route_task/1

Routes a task to the best available agent based on capabilities and load.

```elixir
@spec route_task(map()) :: {:ok, term()} | {:error, term()}

task = %{
  type: "osint_analysis",
  requirements: ["osint", "data_analysis"],  # Required capabilities
  priority: :high,
  data: %{target: "example.com"}
}

{:ok, result} = PrismaticAgents.route_task(task)
```

**Routing Strategy Selection:**
1. **Capability Match** - Find agents with all required capabilities
2. **Load Balancing** - Select least-loaded agent among capable agents
3. **Priority** - High-priority tasks get preference
4. **Affinity** - Route similar tasks to same agent (cache locality)

#### health_check/1

Performs a health check on a specific agent.

```elixir
@spec health_check(String.t()) :: {:ok, map()} | {:error, term()}

{:ok, health} = PrismaticAgents.health_check("osint_specialist")

# Health response structure
%{
  status: :healthy,  # :healthy | :degraded | :unhealthy | :stale
  last_heartbeat: ~U[2025-09-30 14:35:00Z],
  heartbeat_age_ms: 1523,
  task_count: 42,
  success_rate: 0.952,  # 95.2%
  avg_duration_ms: 2976,
  current_load: 0.6,  # 60% capacity
  memory_mb: 45.2
}
```

#### get_metrics/1

Gets performance metrics for a specific agent.

```elixir
@spec get_metrics(String.t()) :: {:ok, map()} | {:error, term()}

{:ok, metrics} = PrismaticAgents.get_metrics("osint_specialist")

# Metrics structure
%{
  task_count: 42,
  total_duration: 125000,  # milliseconds
  avg_duration: 2976.19,   # milliseconds
  min_duration: 234,
  max_duration: 15234,
  success_count: 40,
  error_count: 2,
  success_rate: 0.952,
  tasks_per_minute: 3.2,
  uptime_seconds: 86400
}
```

#### list_agents/0

Lists all registered agents.

```elixir
@spec list_agents() :: {:ok, [map()]}

{:ok, agents} = PrismaticAgents.list_agents()

# Returns list of agent metadata
[
  %{
    id: "osint_specialist",
    type: "intelligence",
    capabilities: ["osint", "data_analysis"],
    status: :idle,
    registered_at: ~U[...],
    last_heartbeat: ~U[...],
    task_count: 42
  },
  # ... more agents
]
```

#### system_health/0

Gets system-wide health status.

```elixir
@spec system_health() :: {:ok, map()}

{:ok, health} = PrismaticAgents.system_health()

# System health structure
%{
  total_agents: 105,
  healthy: 102,
  degraded: 2,
  unhealthy: 1,
  stale: 0,
  overall_status: :degraded,  # :healthy | :degraded | :critical
  last_check: ~U[2025-09-30 14:35:00Z]
}
```

#### system_performance/0

Gets system-wide performance metrics.

```elixir
@spec system_performance() :: {:ok, map()}

{:ok, perf} = PrismaticAgents.system_performance()

# Performance metrics
%{
  total_tasks_executed: 15234,
  total_duration: 45234567,
  avg_task_duration: 2968.42,
  tasks_per_second: 12.5,
  success_rate: 0.985,
  active_agents: 98,
  idle_agents: 4,
  busy_agents: 3,
  cpu_usage_percent: 45.2,
  memory_usage_mb: 2345.6
}
```

#### load_agent_specs/0

Loads agent specifications from `.claude/agents/` directory.

```elixir
@spec load_agent_specs() :: {:ok, non_neg_integer()} | {:error, term()}

{:ok, count} = PrismaticAgents.load_agent_specs()
# => {:ok, 105}
```

## Agent Lifecycle Management

### Agent Initialization

```elixir
defmodule PrismaticAgents.Runtime.Agent do
  use GenServer

  @impl true
  def init(agent_spec) do
    # Validate required fields
    with :ok <- validate_agent_spec(agent_spec) do
      # Register with Registry
      Registry.register_agent(self(), agent_spec)

      # Initialize state
      state = %{
        id: agent_spec.id,
        type: agent_spec.type,
        capabilities: agent_spec.capabilities,
        config: Map.get(agent_spec, :config, %{}),
        metadata: Map.get(agent_spec, :metadata, %{}),
        status: :idle,
        task_count: 0,
        # ... more state fields
      }

      # Schedule first heartbeat
      schedule_heartbeat()

      # Emit telemetry
      :telemetry.execute(
        [:prismatic_agents, :agent, :started],
        %{count: 1},
        %{agent_id: agent_spec.id, type: agent_spec.type}
      )

      {:ok, state}
    else
      {:error, reason} ->
        {:stop, reason}
    end
  end
end
```

### Task Execution

```elixir
@impl true
def handle_call({:execute_task, task}, _from, state) do
  # Update status to busy
  Registry.update_metadata(state.id, %{status: :busy})

  start_time = System.monotonic_time(:millisecond)

  # Emit task start telemetry
  :telemetry.execute(
    [:prismatic_agents, :task, :start],
    %{system_time: System.system_time()},
    %{agent_id: state.id, task_type: Map.get(task, :type)}
  )

  # Execute the task
  result =
    try do
      execute_task_impl(task, state)
    rescue
      error ->
        Logger.error("Task execution failed: #{inspect(error)}")
        {:error, {:execution_failed, error}}
    end

  # Calculate duration
  duration = System.monotonic_time(:millisecond) - start_time

  # Update state and metrics
  new_state =
    case result do
      {:ok, _result} ->
        %{
          state
          | task_count: state.task_count + 1,
            total_duration: state.total_duration + duration,
            success_count: state.success_count + 1,
            last_task_at: DateTime.utc_now(),
            status: :idle,
            current_task: nil
        }

      {:error, _reason} ->
        %{
          state
          | task_count: state.task_count + 1,
            total_duration: state.total_duration + duration,
            error_count: state.error_count + 1,
            last_task_at: DateTime.utc_now(),
            status: :idle,
            current_task: nil
        }
    end

  # Update Registry metadata
  Registry.update_metadata(state.id, %{
    status: :idle,
    task_count: new_state.task_count,
    last_heartbeat: DateTime.utc_now()
  })

  # Emit task completion telemetry
  :telemetry.execute(
    [:prismatic_agents, :task, :stop],
    %{duration: duration},
    %{agent_id: state.id, result: elem(result, 0)}
  )

  {:reply, result, new_state}
end
```

### Heartbeat System

```elixir
@heartbeat_interval :timer.seconds(30)

defp schedule_heartbeat do
  Process.send_after(self(), :heartbeat, @heartbeat_interval)
end

@impl true
def handle_info(:heartbeat, state) do
  # Update last heartbeat timestamp
  Registry.update_metadata(state.id, %{
    last_heartbeat: DateTime.utc_now()
  })

  # Emit heartbeat telemetry
  :telemetry.execute(
    [:prismatic_agents, :agent, :heartbeat],
    %{count: 1},
    %{agent_id: state.id}
  )

  # Schedule next heartbeat
  schedule_heartbeat()

  {:noreply, state}
end
```

### Graceful Shutdown

```elixir
@impl true
def terminate(reason, state) do
  Logger.info("Agent #{state.id} shutting down: #{inspect(reason)}")

  # Emit telemetry
  :telemetry.execute(
    [:prismatic_agents, :agent, :stopped],
    %{count: 1},
    %{agent_id: state.id, reason: reason}
  )

  # Cleanup performed automatically by Registry
  :ok
end
```

## Coordination Patterns

### Task Router - Intelligent Agent Selection

```elixir
defmodule PrismaticAgents.Coordination.TaskRouter do
  @doc """
  Routes task to best available agent using multi-factor scoring.
  """
  def route_and_execute(task, opts \\ []) do
    strategy = Keyword.get(opts, :strategy, :capability_and_load)

    with {:ok, agent_id} <- select_agent(task, strategy),
         {:ok, result} <- execute_with_retry(agent_id, task, opts) do
      {:ok, result}
    else
      {:error, :no_capable_agents} ->
        {:error, {:no_agents_available, task.requirements}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp select_agent(task, :capability_and_load) do
    task
    |> find_capable_agents()
    |> score_agents_by_load()
    |> select_best_agent()
  end

  defp find_capable_agents(task) do
    required_capabilities = Map.get(task, :requirements, [])

    Registry.list_all_agents()
    |> elem(1)
    |> Enum.filter(fn agent ->
      has_all_capabilities?(agent, required_capabilities)
    end)
  end

  defp score_agents_by_load(agents) do
    Enum.map(agents, fn agent ->
      load_score = calculate_load_score(agent)
      {agent, load_score}
    end)
    |> Enum.sort_by(fn {_agent, score} -> score end)
  end

  defp calculate_load_score(agent) do
    # Lower score = better choice
    current_load = agent.task_count / max(agent.metadata[:max_concurrent_tasks] || 5, 1)
    avg_duration = agent.total_duration / max(agent.task_count, 1)
    error_rate = agent.error_count / max(agent.task_count, 1)

    current_load * 0.6 + (avg_duration / 10000) * 0.3 + error_rate * 0.1
  end
end
```

### Multi-Agent Workflow

```elixir
defmodule MyApp.Workflows.IntelligenceGathering do
  @doc """
  Coordinates multiple agents for comprehensive intelligence gathering.
  """
  def gather_intelligence(target) do
    # Phase 1: Parallel reconnaissance
    recon_tasks = [
      Task.async(fn -> gather_osint(target) end),
      Task.async(fn -> gather_technical(target) end),
      Task.async(fn -> gather_social(target) end)
    ]

    recon_results = Task.await_many(recon_tasks, :timer.minutes(5))

    # Phase 2: Correlation and analysis
    correlation_task = %{
      type: "correlate_intelligence",
      requirements: ["analysis", "correlation"],
      data: %{sources: recon_results}
    }

    {:ok, correlation} = PrismaticAgents.route_task(correlation_task)

    # Phase 3: Threat assessment
    assessment_task = %{
      type: "threat_assessment",
      requirements: ["security_analysis", "risk_assessment"],
      data: %{correlation_result: correlation}
    }

    {:ok, assessment} = PrismaticAgents.route_task(assessment_task)

    # Return comprehensive intelligence report
    %{
      target: target,
      recon: recon_results,
      correlation: correlation,
      assessment: assessment,
      timestamp: DateTime.utc_now()
    }
  end

  defp gather_osint(target) do
    task = %{
      type: "osint_gathering",
      requirements: ["osint"],
      data: %{target: target}
    }

    PrismaticAgents.route_task(task)
  end
end
```

## Health Monitoring

### Health Monitor Implementation

```elixir
defmodule PrismaticAgents.Health.Monitor do
  use GenServer

  @health_check_interval :timer.seconds(60)
  @stale_threshold :timer.seconds(90)

  @impl true
  def init(:ok) do
    # Schedule first health check
    schedule_health_check()

    state = %{
      last_check: DateTime.utc_now(),
      health_history: []
    }

    {:ok, state}
  end

  @impl true
  def handle_info(:health_check, state) do
    # Get all registered agents
    {:ok, agents} = Registry.list_all_agents()

    # Check health of each agent
    health_statuses =
      Enum.map(agents, fn agent ->
        check_agent_health(agent)
      end)

    # Calculate system-wide health
    system_health = calculate_system_health(health_statuses)

    # Emit telemetry
    :telemetry.execute(
      [:prismatic_agents, :health, :check],
      %{
        total_agents: length(agents),
        healthy: system_health.healthy,
        unhealthy: system_health.unhealthy
      },
      %{}
    )

    # Alert if critical
    if system_health.overall_status == :critical do
      alert_critical_health(system_health)
    end

    # Schedule next check
    schedule_health_check()

    new_state = %{
      state
      | last_check: DateTime.utc_now(),
        health_history: [system_health | Enum.take(state.health_history, 99)]
    }

    {:noreply, new_state}
  end

  defp check_agent_health(agent) do
    now = DateTime.utc_now()
    heartbeat_age = DateTime.diff(now, agent.last_heartbeat, :millisecond)

    status =
      cond do
        heartbeat_age > @stale_threshold ->
          :stale

        agent.error_count / max(agent.task_count, 1) > 0.1 ->
          :degraded

        agent.status == :error ->
          :unhealthy

        true ->
          :healthy
      end

    %{
      agent_id: agent.id,
      status: status,
      heartbeat_age_ms: heartbeat_age,
      task_count: agent.task_count,
      error_rate: agent.error_count / max(agent.task_count, 1)
    }
  end
end
```

### Health Check Endpoints

```elixir
# Phoenix controller for health checks
defmodule PrismaticWeb.HealthController do
  use PrismaticWeb, :controller

  def index(conn, _params) do
    {:ok, system_health} = PrismaticAgents.system_health()

    conn
    |> put_status(health_to_status(system_health.overall_status))
    |> json(system_health)
  end

  def agent(conn, %{"agent_id" => agent_id}) do
    case PrismaticAgents.health_check(agent_id) do
      {:ok, health} ->
        json(conn, health)

      {:error, :not_found} ->
        conn
        |> put_status(:not_found)
        |> json(%{error: "Agent not found"})
    end
  end

  defp health_to_status(:healthy), do: :ok
  defp health_to_status(:degraded), do: 429  # Too Many Requests
  defp health_to_status(:critical), do: 503  # Service Unavailable
end
```

## Telemetry Integration

### Telemetry Events

```elixir
# Agent lifecycle events
[:prismatic_agents, :agent, :registered]  # %{count: 1}, %{agent_id, type}
[:prismatic_agents, :agent, :started]     # %{count: 1}, %{agent_id, type}
[:prismatic_agents, :agent, :stopped]     # %{count: 1}, %{agent_id, reason}
[:prismatic_agents, :agent, :heartbeat]   # %{count: 1}, %{agent_id}

# Task execution events
[:prismatic_agents, :task, :start]        # %{system_time}, %{agent_id, task_type}
[:prismatic_agents, :task, :stop]         # %{duration}, %{agent_id, result}
[:prismatic_agents, :task, :exception]    # %{duration}, %{agent_id, kind, reason}

# Health monitoring events
[:prismatic_agents, :health, :check]      # %{total_agents, healthy, unhealthy}, %{}
[:prismatic_agents, :health, :alert]      # %{severity}, %{agent_id, status}

# Routing events
[:prismatic_agents, :routing, :start]     # %{}, %{task_type, requirements}
[:prismatic_agents, :routing, :stop]      # %{duration}, %{agent_id, strategy}
```

### Telemetry Handler Setup

```elixir
defmodule MyApp.Telemetry do
  use Supervisor
  require Logger

  def start_link(arg) do
    Supervisor.start_link(__MODULE__, arg, name: __MODULE__)
  end

  @impl true
  def init(_arg) do
    children = [
      # Telemetry metrics supervisor
      {Telemetry.Metrics.ConsoleReporter,
       metrics: metrics(),
       interval: :timer.seconds(10)}
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end

  def metrics do
    [
      # Agent metrics
      Telemetry.Metrics.counter("prismatic_agents.agent.registered.count"),
      Telemetry.Metrics.counter("prismatic_agents.agent.started.count"),
      Telemetry.Metrics.counter("prismatic_agents.agent.stopped.count"),

      # Task metrics
      Telemetry.Metrics.counter("prismatic_agents.task.start.count"),
      Telemetry.Metrics.counter("prismatic_agents.task.stop.count"),
      Telemetry.Metrics.distribution("prismatic_agents.task.stop.duration",
        unit: {:native, :millisecond},
        reporter_options: [buckets: [100, 500, 1000, 5000, 10000]]
      ),

      # Health metrics
      Telemetry.Metrics.last_value("prismatic_agents.health.check.total_agents"),
      Telemetry.Metrics.last_value("prismatic_agents.health.check.healthy"),
      Telemetry.Metrics.last_value("prismatic_agents.health.check.unhealthy")
    ]
  end

  # Attach custom handlers
  def attach_handlers do
    :telemetry.attach(
      "prismatic-agents-task-handler",
      [:prismatic_agents, :task, :stop],
      &handle_task_stop/4,
      nil
    )
  end

  defp handle_task_stop(_event_name, measurements, metadata, _config) do
    Logger.info(
      "Task completed: agent=#{metadata.agent_id} duration=#{measurements.duration}ms result=#{metadata.result}"
    )
  end
end
```

### Prometheus Integration

```elixir
# Add to dependencies
{:telemetry_metrics_prometheus, "~> 1.0"}

# Prometheus reporter setup
defmodule MyApp.PromExporter do
  use Prometheus.PlugExporter

  def setup do
    :telemetry_metrics_prometheus.init([
      core_metrics: metrics(),
      prometheus: [path: "/metrics"]
    ])
  end

  defp metrics do
    [
      # Counters
      counter("prismatic_agents.tasks.total",
        event_name: [:prismatic_agents, :task, :stop],
        tags: [:agent_id, :result]
      ),

      # Histograms
      distribution("prismatic_agents.task.duration.milliseconds",
        event_name: [:prismatic_agents, :task, :stop],
        measurement: :duration,
        unit: {:native, :millisecond},
        buckets: [10, 50, 100, 500, 1000, 5000, 10000],
        tags: [:agent_id]
      ),

      # Gauges
      last_value("prismatic_agents.agents.active",
        event_name: [:prismatic_agents, :health, :check],
        measurement: :healthy
      )
    ]
  end
end
```

## Creating Custom Agents

### Agent Specification File

Create `.claude/agents/my_custom_agent.md`:

```markdown
---
id: my_custom_agent
type: custom_processor
capabilities: [data_processing, analysis, reporting]
config:
  max_concurrent_tasks: 10
  timeout: 60000
  retry_attempts: 3
metadata:
  description: Custom data processing and analysis agent
  version: 1.0.0
  author: Your Name
---

# My Custom Agent

Expert agent for custom data processing workflows.

## Capabilities

- **Data Processing**: High-throughput data transformation
- **Analysis**: Advanced statistical analysis
- **Reporting**: Automated report generation

## Task Types

### process_data

Processes raw data through transformation pipeline.

**Input:**
```json
{
  "type": "process_data",
  "data": {
    "source": "data.csv",
    "transformations": ["clean", "normalize", "aggregate"]
  }
}
```

**Output:**
```json
{
  "status": "success",
  "data": {
    "processed_rows": 10000,
    "output_file": "processed_data.csv"
  }
}
```

## Configuration

- `max_concurrent_tasks`: Maximum parallel tasks (default: 10)
- `timeout`: Task execution timeout in ms (default: 60000)
- `retry_attempts`: Number of retry attempts on failure (default: 3)
```

### Custom Agent Implementation

```elixir
defmodule MyApp.Agents.CustomAgent do
  @moduledoc """
  Custom agent implementation with specialized task execution logic.
  """

  use PrismaticAgents.Runtime.Agent

  @impl true
  def execute_task_impl(task, state) do
    case task.type do
      "process_data" ->
        process_data(task.data, state)

      "analyze" ->
        analyze_data(task.data, state)

      "generate_report" ->
        generate_report(task.data, state)

      unknown_type ->
        {:error, {:unknown_task_type, unknown_type}}
    end
  end

  defp process_data(data, state) do
    # Custom processing logic
    source = data.source
    transformations = data.transformations

    result =
      source
      |> load_data()
      |> apply_transformations(transformations)
      |> save_results()

    {:ok, result}
  rescue
    error ->
      {:error, {:processing_failed, error}}
  end

  defp analyze_data(data, state) do
    # Custom analysis logic
    {:ok, %{analysis_result: "..."}}
  end

  defp generate_report(data, state) do
    # Custom reporting logic
    {:ok, %{report_path: "/tmp/report.pdf"}}
  end
end
```

### Registering Custom Agents

```elixir
# In application.ex
def start(_type, _args) do
  children = [
    # ... existing children

    # Start custom agents after agent system initializes
    {Task, fn -> start_custom_agents() end}
  ]

  Supervisor.start_link(children, strategy: :one_for_one)
end

defp start_custom_agents do
  # Wait for agent system to be ready
  Process.sleep(1000)

  # Start custom agent
  spec = %{
    id: "my_custom_agent",
    type: "custom_processor",
    capabilities: ["data_processing", "analysis", "reporting"],
    config: %{
      max_concurrent_tasks: 10,
      timeout: 60_000
    }
  }

  case PrismaticAgents.start_agent(spec) do
    {:ok, _pid} ->
      Logger.info("Custom agent started successfully")

    {:error, reason} ->
      Logger.error("Failed to start custom agent: #{inspect(reason)}")
  end
end
```

## Performance Tuning

### Agent Pool Sizing

```elixir
# Calculate optimal agent pool size
defmodule MyApp.AgentPoolSizing do
  def calculate_optimal_pool_size do
    cpu_cores = System.schedulers_online()
    expected_avg_task_duration_ms = 1000
    target_throughput_per_second = 100

    # Pool size = (throughput * duration) / 1000
    pool_size = (target_throughput_per_second * expected_avg_task_duration_ms) / 1000

    # Ensure minimum based on CPU cores
    max(pool_size, cpu_cores * 2) |> round()
  end
end
```

### ETS Table Optimization

```elixir
# Optimize agent metadata table
defp ensure_metadata_table do
  if :ets.whereis(@metadata_table) == :undefined do
    :ets.new(@metadata_table, [
      :set,                    # Key-value storage
      :public,                 # Public access
      :named_table,            # Named for easy access
      read_concurrency: true,  # Optimize for concurrent reads
      write_concurrency: true  # Optimize for concurrent writes
    ])
  end
end
```

### Task Queue Optimization

```elixir
# Use Broadway for high-throughput task processing
defmodule MyApp.AgentTaskProcessor do
  use Broadway

  def start_link(_opts) do
    Broadway.start_link(__MODULE__,
      name: __MODULE__,
      producer: [
        module: {BroadwayRabbitMQ.Producer, queue: "agent_tasks"},
        concurrency: 2
      ],
      processors: [
        default: [concurrency: System.schedulers_online() * 2]
      ],
      batchers: [
        default: [
          concurrency: 4,
          batch_size: 10,
          batch_timeout: 1000
        ]
      ]
    )
  end

  @impl true
  def handle_message(_processor, %Broadway.Message{data: task} = message, _context) do
    case PrismaticAgents.route_task(task) do
      {:ok, result} ->
        message
        |> Broadway.Message.put_data(result)
        |> Broadway.Message.put_batcher(:default)

      {:error, reason} ->
        Broadway.Message.failed(message, reason)
    end
  end

  @impl true
  def handle_batch(_batcher, messages, _batch_info, _context) do
    # Batch processing logic
    messages
  end
end
```

## Production Deployment

### Deployment Checklist

- [ ] **Agent Pool Configuration**
  - [ ] Calculated optimal pool sizes for expected load
  - [ ] Configured agent-specific resource limits
  - [ ] Set appropriate timeouts and retry policies

- [ ] **Monitoring Setup**
  - [ ] Telemetry handlers attached
  - [ ] Prometheus metrics exported
  - [ ] Health check endpoints configured
  - [ ] Alerting configured for critical issues

- [ ] **Resource Limits**
  - [ ] VM memory allocation configured
  - [ ] Process limits set appropriately
  - [ ] ETS table size limits defined
  - [ ] File descriptor limits increased

- [ ] **Resilience**
  - [ ] Supervisor restart strategies configured
  - [ ] Circuit breakers implemented for external services
  - [ ] Graceful shutdown handlers implemented
  - [ ] Backup agents configured for critical operations

- [ ] **Security**
  - [ ] Agent authentication/authorization implemented
  - [ ] Task payload validation implemented
  - [ ] Rate limiting configured
  - [ ] Audit logging enabled

### Production Configuration

```elixir
# config/prod.exs
config :prismatic_agents,
  # Agent pool settings
  max_agents: 500,
  default_agent_timeout: 300_000,  # 5 minutes
  default_retry_attempts: 3,

  # Health monitoring
  health_check_interval: 60_000,   # 1 minute
  stale_threshold: 90_000,          # 90 seconds
  metrics_collection_interval: 30_000,

  # Task routing
  routing_strategy: :capability_and_load,
  max_queue_size: 10_000,
  task_timeout: 600_000,  # 10 minutes

  # Performance tuning
  ets_read_concurrency: true,
  ets_write_concurrency: true,
  registry_partitions: System.schedulers_online(),

  # Alerting
  alert_on_critical_health: true,
  alert_on_high_error_rate: true,
  error_rate_threshold: 0.05  # 5%
```

### Scaling Strategy

```elixir
# Horizontal scaling with distributed agents
defmodule MyApp.DistributedAgents do
  @doc """
  Configure agent distribution across cluster nodes.
  """
  def configure_distribution do
    # Use Horde for distributed agent registry
    children = [
      {Horde.Registry,
       name: MyApp.AgentRegistry,
       keys: :unique,
       members: :auto},

      {Horde.DynamicSupervisor,
       name: MyApp.AgentSupervisor,
       strategy: :one_for_one,
       members: :auto,
       distribution_strategy: Horde.UniformDistribution}
    ]

    Supervisor.start_link(children, strategy: :one_for_one)
  end

  @doc """
  Start agent with automatic distribution.
  """
  def start_distributed_agent(spec) do
    Horde.DynamicSupervisor.start_child(
      MyApp.AgentSupervisor,
      {PrismaticAgents.Runtime.Agent, spec}
    )
  end
end
```

## Related Documentation

- **[README.md](./README.md)** - User-facing overview and quick start
- **[AGENTS.md](./AGENTS.md)** - Complete agent registry and specifications
- **[Root Documentation](../../CLAUDE.md)** - Platform-wide documentation
- **[Agent Registry](../../.claude/AGENT_REGISTRY.md)** - Hierarchical structure
- **[Agent Specifications](../../.claude/agents/)** - Individual agent markdown files

## References

- [OTP Design Principles](https://www.erlang.org/doc/design_principles/des_princ.html)
- [GenServer Documentation](https://hexdocs.pm/elixir/GenServer.html)
- [Registry Documentation](https://hexdocs.pm/elixir/Registry.html)
- [Telemetry Guide](https://hexdocs.pm/telemetry/readme.html)
- [Broadway Documentation](https://hexdocs.pm/broadway/Broadway.html)

---

**Part of the [Prismatic Platform](../../README.md)** - Enterprise-grade unified storage abstraction and intelligence operations platform.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
