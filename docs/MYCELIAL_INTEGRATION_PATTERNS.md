# Mycelial Integration Patterns

**Status**: Production-Ready | **Version**: 1.0.0 | **Date**: 2025-11-01

## Overview

This document describes the **9 integration patterns** used to connect orchestrators to the mycelial event spine in the Prismatic Platform. All 17 orchestrators have been integrated following these patterns, achieving **100% platform-wide observability**.

**Mycelial Event Spine**: A unified observability layer that connects all orchestrators via standardized event emission, enabling real-time metrics, debugging, and workflow replay.

## Quick Reference

| Pattern | Use Case | Event Frequency | Complexity |
|---------|----------|-----------------|------------|
| Agent-Based | Dynamic agent instances | High | Medium |
| Society-Type | Multi-agent hierarchies | Medium | High |
| Provider-Based | Provider-specific routing | Medium | Medium |
| Constant | Single orchestrator type | Low | Low |
| Workflow | Multi-step workflows | High | High |
| API Gateway | Stateless requests | Very High | Low |
| Meta-Aggregator | Metrics aggregation | Very High (1Hz) | Medium |
| Durable Queue | Postgres-backed queue | Medium | Medium |
| Leader Election | Distributed coordination | Low | High |

## Pattern 1: Agent-Based

**Use Case**: Orchestrators that manage **dynamic agent instances** where each agent has a unique ID and lifecycle.

**Characteristics**:
- Each agent instance is uniquely identifiable
- Agent lifecycle (create, start, stop, destroy) is tracked
- Multiple agents can run concurrently
- Agent state is isolated per instance

**Event Emission Strategy**:
```elixir
# Use agent_id as unique identifier
run_id = "agent-#{agent_id}-#{:rand.uniform(10000)}"
step_id = "step-#{agent_id}-#{:rand.uniform(10000)}"

RuntimeAdapter.step_enqueued(run_id, step_id, agent_module, agent_id, context)
```

### Example: PrismaticAgents.Orchestrator

**File**: `apps/prismatic_agents/lib/prismatic_agents/orchestrator.ex`

**Integration Points**: 5 events

```elixir
defmodule PrismaticAgents.Orchestrator do
  alias Prismatic.Runtime.Adapter, as: RuntimeAdapter

  def handle_call({:submit_task, task}, _from, state) do
    task_id = UUID.uuid4()
    agent_id = task.agent_id

    # Emit step_enqueued
    RuntimeAdapter.step_enqueued(
      state.run_id,
      task_id,
      :agent_orchestrator,
      agent_id,
      %{
        task_type: task.type,
        priority: task.priority
      }
    )

    # ... execute task
  end

  defp start_task_execution(task, state) do
    # Emit step_started
    RuntimeAdapter.step_started(
      state.run_id,
      task.id,
      :agent_orchestrator,
      task.agent_id,
      %{started_at: DateTime.utc_now()}
    )

    # ... start execution
  end

  def handle_info({:task_completed, task, result}, state) do
    duration_ms = DateTime.diff(DateTime.utc_now(), task.started_at, :millisecond)

    # Emit step_finished
    RuntimeAdapter.step_finished(
      state.run_id,
      task.id,
      "ok",
      result,
      duration_ms,
      :agent_orchestrator,
      task.agent_id
    )

    # ... update state
  end
end
```

**Key Characteristics**:
- `agent_id` uniquely identifies each agent instance
- `run_id` tracks the orchestrator session
- `step_id` tracks individual task executions
- Duration calculated from task start time

**When to Use**:
- Dynamic agent creation and destruction
- Per-agent metrics needed
- Agent-specific debugging required
- Concurrent agent execution

## Pattern 2: Society-Type

**Use Case**: **Multi-agent societies** with hierarchical organization and inter-agent relationships.

**Characteristics**:
- Multiple agents organized into societies
- Hierarchical tracking (society → agents → tasks)
- Complex coordination between agents
- Society-level and agent-level metrics

**Event Emission Strategy**:
```elixir
# Society-level run
run_id = "society-#{society_id}-#{:rand.uniform(10000)}"

# Agent-level steps within society
step_id = "agent-#{agent_id}-in-society-#{society_id}"
RuntimeAdapter.step_started(run_id, step_id, society_module, society_id, context)
```

### Example: Prismatic.Societies.Orchestrator

**File**: `apps/prismatic/lib/prismatic/societies/orchestrator.ex`

**Integration Points**: 7 events

```elixir
defmodule Prismatic.Societies.Orchestrator do
  alias Prismatic.Runtime.Adapter, as: RuntimeAdapter

  def execute_society(society_id, society_type, agents) do
    run_id = "society-#{society_id}-#{System.unique_integer([:positive])}"

    # Society-level run start
    RuntimeAdapter.run_started(run_id, society_id, %{
      society_type: society_type,
      agent_count: length(agents),
      coordination_strategy: :parallel
    })

    # Execute each agent in society
    results = Enum.map(agents, fn agent ->
      step_id = "agent-#{agent.id}-#{run_id}"

      RuntimeAdapter.step_enqueued(run_id, step_id, :society_agent, agent.id, %{
        role: agent.role,
        society_id: society_id
      })

      result = execute_agent(agent, society_id)

      RuntimeAdapter.step_finished(
        run_id,
        step_id,
        "ok",
        result,
        result.duration_ms,
        :society_agent,
        agent.id
      )

      result
    end)

    # Society-level run finish
    RuntimeAdapter.run_finished(run_id, "ok", %{
      results_count: length(results),
      successful: count_successful(results)
    })
  end
end
```

**Key Characteristics**:
- Two-level tracking: society + agents
- `society_id` as parent identifier
- `agent.id` for individual agents within society
- Society-level run events wrap agent-level step events

**When to Use**:
- Multi-agent coordination
- Hierarchical organization
- Society-level metrics needed
- Inter-agent communication tracking

## Pattern 3: Provider-Based

**Use Case**: **Provider-specific routing** for external services (LLM providers, APIs, cloud services).

**Characteristics**:
- Multiple providers for same functionality
- Provider-specific configuration and routing
- Fallback and retry logic across providers
- Provider-level performance tracking

**Event Emission Strategy**:
```elixir
# Provider-specific identifier
run_id = "llm-#{provider}-#{request_id}"
agent_id = "#{provider}-#{model}"

RuntimeAdapter.step_started(run_id, step_id, :llm_orchestrator, agent_id, %{
  provider: provider,
  model: model
})
```

### Example: PrismaticWeb.LLM.Orchestrator

**File**: `apps/prismatic_web/lib/prismatic_web/llm/orchestrator.ex`

**Integration Points**: 5 events

```elixir
defmodule PrismaticWeb.LLM.Orchestrator do
  alias Prismatic.Runtime.Adapter, as: RuntimeAdapter

  def handle_request(request, provider, model) do
    request_id = UUID.uuid4()
    run_id = "llm-#{provider}-#{request_id}"
    agent_id = "#{provider}-#{model}"

    # Emit step_enqueued
    RuntimeAdapter.step_enqueued(run_id, request_id, :llm_orchestrator, agent_id, %{
      provider: provider,
      model: model,
      prompt_length: String.length(request.prompt)
    })

    # Emit step_started
    RuntimeAdapter.step_started(run_id, request_id, :llm_orchestrator, agent_id, %{})

    # Execute with provider
    start_time = System.monotonic_time(:millisecond)

    case execute_llm_request(provider, model, request) do
      {:ok, response} ->
        duration_ms = System.monotonic_time(:millisecond) - start_time

        RuntimeAdapter.step_finished(
          run_id,
          request_id,
          "ok",
          %{
            response_length: String.length(response),
            tokens: response.tokens
          },
          duration_ms,
          :llm_orchestrator,
          agent_id
        )

        {:ok, response}

      {:error, reason} ->
        RuntimeAdapter.step_failed(run_id, request_id, inspect(reason), %{
          provider: provider,
          model: model
        }, :llm_orchestrator, agent_id)

        {:error, reason}
    end
  end
end
```

**Key Characteristics**:
- `provider` identifies external service (OpenAI, Anthropic, Ollama)
- `model` specifies model variant
- `agent_id` combines provider + model for unique tracking
- Latency tracking per provider for comparison

**When to Use**:
- External service integration
- Multiple providers for same functionality
- Provider-specific metrics needed
- Fallback/retry logic

## Pattern 4: Constant

**Use Case**: **Single orchestrator type** managing multiple instances of the same workflow.

**Characteristics**:
- One orchestrator module handles all instances
- Simple instance identification
- Consistent workflow across instances
- Minimal state differentiation

**Event Emission Strategy**:
```elixir
# Instance-specific run_id
run_id = "investigation-#{investigation_id}"

RuntimeAdapter.run_started(run_id, "investigation_orchestrator", %{
  investigation_id: investigation_id
})
```

### Example: Prismatic.OSINT.InvestigationOrchestrator

**File**: `apps/prismatic/lib/prismatic/osint/investigation_orchestrator.ex`

**Integration Points**: 6 events

```elixir
defmodule Prismatic.OSINT.InvestigationOrchestrator do
  alias Prismatic.Runtime.Adapter, as: RuntimeAdapter

  def start_investigation(investigation_id, target, sources) do
    run_id = "investigation-#{investigation_id}"

    # Run start
    RuntimeAdapter.run_started(run_id, "investigation_orchestrator", %{
      investigation_id: investigation_id,
      target: target,
      sources_count: length(sources)
    })

    # Enqueue steps for each source
    Enum.each(sources, fn source ->
      step_id = "#{investigation_id}-#{source.id}"

      RuntimeAdapter.step_enqueued(
        run_id,
        step_id,
        :osint_investigation,
        "investigation-#{investigation_id}",
        %{source: source.name, target: target}
      )
    end)

    # Execute investigation...
  end
end
```

**Key Characteristics**:
- Single `orchestrator_module` for all instances
- `investigation_id` uniquely identifies each instance
- Simple, consistent event structure
- Low overhead

**When to Use**:
- Single workflow type with multiple instances
- Simple instance tracking
- Consistent execution pattern
- Stateless or minimal state

## Pattern 5: Workflow

**Use Case**: **Complex multi-step workflows** with branching, conditional logic, and dependencies.

**Characteristics**:
- Multiple sequential and parallel steps
- Conditional branching based on results
- Step dependencies and ordering
- Complex state management

**Event Emission Strategy**:
```elixir
# Workflow-level run
run_id = "workflow-#{workflow_id}"

# Step-level tracking with dependencies
step_id = "step-#{workflow_id}-#{step_name}"
RuntimeAdapter.step_started(run_id, step_id, :workflow_orchestrator, workflow_id, %{
  step_name: step_name,
  dependencies: deps
})
```

### Example: Prismatic.AgentCoordination.Orchestrator

**File**: `apps/prismatic/lib/prismatic/agent_coordination/orchestrator.ex`

**Integration Points**: 6 events

```elixir
defmodule Prismatic.AgentCoordination.Orchestrator do
  alias Prismatic.Runtime.Adapter, as: RuntimeAdapter

  def execute_workflow(workflow_id, steps) do
    run_id = "workflow-#{workflow_id}"

    RuntimeAdapter.run_started(run_id, "coordination_workflow", %{
      workflow_id: workflow_id,
      step_count: length(steps),
      strategy: :sequential
    })

    # Execute steps in order
    Enum.reduce_while(steps, {:ok, []}, fn step, {:ok, results} ->
      step_id = "#{workflow_id}-#{step.name}"

      # Check dependencies
      if dependencies_satisfied?(step, results) do
        RuntimeAdapter.step_enqueued(
          run_id,
          step_id,
          :workflow_step,
          workflow_id,
          %{
            step_name: step.name,
            dependencies: step.dependencies
          }
        )

        RuntimeAdapter.step_started(run_id, step_id, :workflow_step, workflow_id, %{})

        case execute_step(step) do
          {:ok, result} ->
            RuntimeAdapter.step_finished(
              run_id,
              step_id,
              "ok",
              result,
              result.duration_ms,
              :workflow_step,
              workflow_id
            )

            {:cont, {:ok, [result | results]}}

          {:error, reason} ->
            RuntimeAdapter.step_failed(
              run_id,
              step_id,
              inspect(reason),
              %{},
              :workflow_step,
              workflow_id
            )

            {:halt, {:error, reason}}
        end
      else
        {:halt, {:error, :dependencies_not_satisfied}}
      end
    end)

    RuntimeAdapter.run_finished(run_id, "ok", %{steps_executed: length(steps)})
  end
end
```

**Key Characteristics**:
- Workflow-level `run_id`
- Step-level tracking with dependencies
- Conditional branching support
- Sequential or parallel execution
- Early termination on failure

**When to Use**:
- Complex multi-step processes
- Step dependencies
- Conditional execution
- Parallel execution with coordination

## Pattern 6: API Gateway

**Use Case**: **Stateless request processing** through a gateway or proxy.

**Characteristics**:
- High request volume
- Stateless processing
- Simple request/response pattern
- Minimal overhead

**Event Emission Strategy**:
```elixir
# Request-specific tracking
run_id = "api-#{request_id}"

RuntimeAdapter.step_enqueued(run_id, request_id, :api_gateway, "gateway", %{
  method: method,
  path: path
})
```

### Example: Prismatic.API.RequestOrchestrator

**File**: `apps/prismatic_web/lib/prismatic_web/contexts/api/request_orchestrator.ex`

**Integration Points**: 5 events

```elixir
defmodule Prismatic.API.RequestOrchestrator do
  alias Prismatic.Runtime.Adapter, as: RuntimeAdapter

  def handle_request(request) do
    request_id = UUID.uuid4()
    run_id = "api-#{request_id}"

    RuntimeAdapter.step_enqueued(run_id, request_id, :api_gateway, "gateway", %{
      method: request.method,
      path: request.path,
      headers_count: map_size(request.headers)
    })

    RuntimeAdapter.step_started(run_id, request_id, :api_gateway, "gateway", %{})

    start_time = System.monotonic_time(:millisecond)

    case process_request(request) do
      {:ok, response} ->
        duration_ms = System.monotonic_time(:millisecond) - start_time

        RuntimeAdapter.step_finished(
          run_id,
          request_id,
          "ok",
          %{status_code: response.status, response_size: byte_size(response.body)},
          duration_ms,
          :api_gateway,
          "gateway"
        )

        {:ok, response}

      {:error, reason} ->
        RuntimeAdapter.step_failed(
          run_id,
          request_id,
          inspect(reason),
          %{},
          :api_gateway,
          "gateway"
        )

        {:error, reason}
    end
  end
end
```

**Key Characteristics**:
- Lightweight event emission
- Request-level tracking only
- No complex state
- High throughput support

**When to Use**:
- Stateless request/response
- High volume traffic
- Simple processing pipeline
- API gateway or proxy

## Pattern 7: Meta-Aggregator

**Use Case**: **Central metrics aggregation** with periodic heartbeat and system-wide visibility.

**Characteristics**:
- Aggregates events from all orchestrators
- Periodic heartbeat emission (1Hz)
- System-wide metrics
- Real-time monitoring

**Event Emission Strategy**:
```elixir
# Periodic heartbeat with aggregated metrics
:timer.send_interval(1000, self(), :emit_heartbeat)

def handle_info(:emit_heartbeat, state) do
  Event.heartbeat(%{
    inflight: count_inflight(state),
    ok: state.metrics.ok,
    failed: state.metrics.failed,
    avg_latency_ms: calculate_avg_latency(state),
    agents: get_agent_summary(state)
  })
end
```

### Example: Prismatic.Runtime.Coordinator

**File**: `apps/prismatic/lib/prismatic/runtime/coordinator.ex`

**Integration Points**: 1 periodic event (1Hz)

```elixir
defmodule Prismatic.Runtime.Coordinator do
  alias Prismatic.Runtime.Event

  def init(_opts) do
    # Start 1Hz heartbeat
    :timer.send_interval(1000, self(), :emit_heartbeat)

    state = %{
      agents: %{},
      metrics: %{ok: 0, failed: 0, timeout: 0, avg_latency_ms: 0.0, inflight: 0},
      last_heartbeat: DateTime.utc_now()
    }

    {:ok, state}
  end

  def handle_info(:emit_heartbeat, state) do
    # Aggregate metrics from all orchestrators
    aggregated = %{
      "inflight" => count_inflight_steps(state),
      "ok" => state.metrics.ok,
      "failed" => state.metrics.failed,
      "timeout" => state.metrics.timeout,
      "avg_latency_ms" => state.metrics.avg_latency_ms,
      "agents" => state.agents
    }

    # Emit heartbeat
    Event.heartbeat(aggregated)

    {:noreply, %{state | last_heartbeat: DateTime.utc_now()}}
  end

  # Update metrics when receiving step events
  def handle_info({_, %{"event" => "finished", "latency_ms" => latency}}, state) do
    updated_metrics = update_metrics(state.metrics, :ok, latency)
    {:noreply, %{state | metrics: updated_metrics}}
  end
end
```

**Key Characteristics**:
- 1Hz heartbeat frequency
- System-wide aggregation
- Real-time metrics
- Central observability hub

**When to Use**:
- Central monitoring
- System-wide metrics
- Real-time dashboards
- Alerting and health checks

## Pattern 8: Durable Queue

**Use Case**: **Postgres-backed queue** with at-least-once delivery guarantees.

**Characteristics**:
- Persistent queue in database
- At-least-once delivery
- Retry on failure
- Poison message handling

**Event Emission Strategy**:
```elixir
# Track queue item lifecycle
run_id = "queue-item-#{item.uuid}"

RuntimeAdapter.step_enqueued(run_id, item.uuid, :queue_processor, "queue", %{
  queue: item.queue,
  priority: item.priority
})
```

### Example: Prismatic.Prompts.PromptQueue

**File**: `apps/prismatic/lib/prismatic/prompts/prompt_queue.ex`

**Integration Points**: 5 events

```elixir
defmodule Prismatic.Prompts.PromptQueue do
  alias Prismatic.Runtime.Adapter, as: RuntimeAdapter

  def dequeue_and_process do
    case fetch_next_item() do
      {:ok, item} ->
        run_id = "queue-#{item.uuid}"

        # Emit step_enqueued
        RuntimeAdapter.step_enqueued(run_id, item.uuid, :prompt_queue, "queue", %{
          queue: item.queue,
          priority: item.priority,
          attempt: item.attempt
        })

        # Emit step_started
        RuntimeAdapter.step_started(run_id, item.uuid, :prompt_queue, "queue", %{})

        start_time = System.monotonic_time(:millisecond)

        case process_item(item) do
          {:ok, result} ->
            duration_ms = System.monotonic_time(:millisecond) - start_time

            RuntimeAdapter.step_finished(
              run_id,
              item.uuid,
              "ok",
              result,
              duration_ms,
              :prompt_queue,
              "queue"
            )

            delete_item(item)

          {:error, error} ->
            if item.attempt < item.max_attempts do
              RuntimeAdapter.step_retry(
                run_id,
                item.uuid,
                item.uuid,
                item.attempt + 1,
                %{error: inspect(error)},
                :prompt_queue,
                "queue"
              )

              schedule_retry(item)
            else
              RuntimeAdapter.step_failed(
                run_id,
                item.uuid,
                inspect(error),
                %{max_attempts_reached: true},
                :prompt_queue,
                "queue"
              )

              move_to_poison(item)
            end
        end
    end
  end
end
```

**Key Characteristics**:
- Persistent queue tracking
- Retry logic with backoff
- Poison message handling
- At-least-once delivery

**When to Use**:
- Reliable message processing
- Async task queues
- Background jobs
- Retry logic required

## Pattern 9: Leader Election

**Use Case**: **Distributed coordination** with automatic failover and leader election.

**Characteristics**:
- Multiple instances competing for leadership
- Automatic failover on leader failure
- Leader-specific responsibilities
- Worker coordination

**Event Emission Strategy**:
```elixir
# Track leader election and worker assignment
run_id = "mcp-election-#{term}"

RuntimeAdapter.step_started(run_id, instance_id, :mcp_orchestrator, instance_id, %{
  role: :leader,
  term: term,
  workers: worker_count
})
```

### Example: Prismatic.MCP.Orchestrator

**File**: `apps/prismatic_mcp/lib/prismatic/mcp/orchestrator.ex`

**Integration Points**: 5 events

```elixir
defmodule Prismatic.MCP.Orchestrator do
  alias Prismatic.Runtime.Adapter, as: RuntimeAdapter

  def handle_leader_election(instance_id, term) do
    run_id = "mcp-election-#{term}"

    RuntimeAdapter.step_enqueued(run_id, instance_id, :mcp_orchestrator, instance_id, %{
      term: term,
      instance_id: instance_id,
      previous_leader: get_previous_leader()
    })

    RuntimeAdapter.step_started(run_id, instance_id, :mcp_orchestrator, instance_id, %{
      role: :leader,
      term: term
    })

    # Leader assumes responsibilities
    {:ok, workers} = initialize_workers()

    RuntimeAdapter.step_finished(
      run_id,
      instance_id,
      "ok",
      %{
        role: :leader,
        term: term,
        workers: length(workers)
      },
      100,
      :mcp_orchestrator,
      instance_id
    )
  end

  def assign_task_to_worker(task, worker_id) do
    task_id = task.id

    # Worker receives task assignment
    RuntimeAdapter.step_enqueued(
      task_id,
      task_id,
      :mcp_worker,
      worker_id,
      %{
        task_type: task.type,
        assigned_by: :leader,
        worker_id: worker_id
      }
    )

    # Worker executes task (worker emits started/finished)
  end
end
```

**Key Characteristics**:
- Leader election tracking
- Term-based coordination
- Worker assignment events
- Failover monitoring

**When to Use**:
- Distributed systems
- High availability required
- Leader/follower architecture
- Automatic failover

## Integration Checklist

When integrating a new orchestrator, follow this checklist:

### 1. Identify Pattern
- [ ] Determine which pattern(s) fit your orchestrator
- [ ] Review pattern examples
- [ ] Plan event emission points

### 2. Add RuntimeAdapter Alias
```elixir
defmodule YourOrchestrator do
  alias Prismatic.Runtime.Adapter, as: RuntimeAdapter
  # ...
end
```

### 3. Emit Events at Key Points

**Run Lifecycle** (optional):
- [ ] `run_started` when orchestrator begins
- [ ] `run_finished` when orchestrator completes
- [ ] `run_status` for progress updates

**Step Execution** (recommended):
- [ ] `step_enqueued` when task queued
- [ ] `step_started` when task begins
- [ ] `step_finished` when task succeeds
- [ ] `step_failed` when task fails
- [ ] `step_retry` when task retries

### 4. Choose Identifiers

- [ ] `run_id`: Unique workflow/session identifier
- [ ] `step_id`: Unique task/step identifier
- [ ] `agent_module`: Module name (atom)
- [ ] `agent_id`: Instance identifier (string)

### 5. Include Context

- [ ] Add relevant metadata to each event
- [ ] Include timing information
- [ ] Add error context for failures
- [ ] Include result summary for success

### 6. Measure Duration

```elixir
start_time = System.monotonic_time(:millisecond)
# ... execute
duration_ms = System.monotonic_time(:millisecond) - start_time

RuntimeAdapter.step_finished(run_id, step_id, "ok", result, duration_ms, module, id)
```

### 7. Test Integration

- [ ] Verify events emitted correctly
- [ ] Check event format (v=1, timestamp, etc.)
- [ ] Verify latency < 1ms overhead
- [ ] Test error paths
- [ ] Verify nil metadata handling

## Best Practices

### 1. Event Emission
- ✅ **DO** emit events asynchronously (non-blocking)
- ✅ **DO** include rich context in metadata
- ✅ **DO** use atoms for event types
- ✅ **DO** handle nil metadata gracefully
- ❌ **DON'T** emit events in tight loops
- ❌ **DON'T** block on event emission
- ❌ **DON'T** emit sensitive data (passwords, tokens)

### 2. Identifiers
- ✅ **DO** use unique, human-readable IDs
- ✅ **DO** include timestamps or monotonic counters
- ✅ **DO** use consistent naming conventions
- ❌ **DON'T** reuse IDs across runs
- ❌ **DON'T** use sequential IDs (security risk)

### 3. Metadata
- ✅ **DO** include relevant context
- ✅ **DO** use JSON-serializable types
- ✅ **DO** keep metadata concise (< 1KB recommended)
- ❌ **DON'T** include large payloads (> 10KB)
- ❌ **DON'T** include circular references
- ❌ **DON'T** include functions or PIDs

### 4. Error Handling
- ✅ **DO** emit `step_failed` for all errors
- ✅ **DO** include error reason and context
- ✅ **DO** use `step_retry` for retryable failures
- ❌ **DON'T** swallow errors silently
- ❌ **DON'T** emit `step_finished` for failures

### 5. Performance
- ✅ **DO** measure event emission overhead
- ✅ **DO** optimize hot paths
- ✅ **DO** batch events when possible
- ❌ **DON'T** emit > 1000 events/sec per orchestrator
- ❌ **DON'T** block critical paths on events

## Troubleshooting

### Events Not Appearing

**Symptom**: Events emitted but not visible in dashboard

**Checks**:
1. Verify Runtime.Coordinator is running: `Process.whereis(Prismatic.Runtime.Coordinator)`
2. Check PubSub topics: `Phoenix.PubSub.subscribers(Prismatic.PubSub, "runtime:heartbeat")`
3. Verify event emission returns `:ok`
4. Check for errors in logs

### High Event Overhead

**Symptom**: Event emission taking > 1ms

**Checks**:
1. Reduce metadata size
2. Ensure async emission
3. Check for blocking operations
4. Review event frequency

### Events Out of Order

**Symptom**: Events arriving in wrong sequence

**Checks**:
1. Verify using monotonic time for ordering
2. Check for race conditions
3. Ensure sequential execution when needed
4. Review parallel execution logic

## References

- **RuntimeAdapter API**: `apps/prismatic/lib/prismatic/runtime/adapter.ex`
- **Event Specifications**: `apps/prismatic/lib/prismatic/runtime/event.ex`
- **Coordinator**: `apps/prismatic/lib/prismatic/runtime/coordinator.ex`
- **Integration Tests**: `apps/prismatic_claude/test/integration/mycelial_orchestrator_integration_test.exs`
- **Dashboard**: `apps/prismatic_web/lib/prismatic_web/live/mycelial_dashboard_live.ex`

## Appendix: All 17 Integrated Orchestrators

| # | Orchestrator | Pattern | Events | Status |
|---|--------------|---------|--------|--------|
| 1 | PrismaticAgents.Orchestrator | Agent-Based | 5 | ✅ |
| 2 | Prismatic.Societies.Orchestrator | Society-Type | 7 | ✅ |
| 3 | PrismaticWeb.LLM.Orchestrator | Provider-Based | 5 | ✅ |
| 4 | Prismatic.OSINT.InvestigationOrchestrator | Constant | 6 | ✅ |
| 5 | Prismatic.AgentCoordination.Orchestrator | Workflow | 6 | ✅ |
| 6 | Prismatic.API.RequestOrchestrator | API Gateway | 5 | ✅ |
| 7 | Prismatic.OSINT.PersonInvestigation | Constant | 5 | ✅ |
| 8 | Prismatic.OSINT.Enrichment.Orchestrator | Constant | 6 | ✅ |
| 9 | Prismatic.CzechLegal.IntelligenceOrchestrator | Constant | 5 | ✅ |
| 10 | PrismaticWeb.CzechLegal.Orchestrator | Constant | 5 | ✅ |
| 11 | PrismaticClaude.Societies.Orchestrator | Society-Type | 4 | ✅ |
| 12 | Prismatic.Runtime.Coordinator | Meta-Aggregator | 1 | ✅ |
| 13 | Prismatic.Prompts.PromptQueue | Durable Queue | 5 | ✅ |
| 14 | Prismatic.MCP.Orchestrator | Leader Election | 5 | ✅ |
| 15 | Prismatic.Validation.Orchestrator | Workflow | 4 | ✅ |
| 16 | Prismatic.ADR.Orchestrator | Workflow | 4 | ✅ |
| 17 | PrismaticAgents.Coordination | Workflow | 4 | ✅ |

**Total**: 85 event emission points, 1,027 lines of integration code

---

**Version History**:
- **1.0.0** (2025-11-01): Initial release with 9 patterns and 17 integrated orchestrators

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
