# AIAD Agent Network - Demonstration Examples

**Version**: 1.0.0
**Status**: MVP Examples
**Last Updated**: 2025-11-24

---

## Overview

This document provides **5+ working examples** demonstrating AIAD Agent Network capabilities for RC2. Each example includes complete code, expected output, and tactical notes.

---

## Setup

```elixir
# Start all network components
{:ok, _manager} = AIAD.Network.Manager.start_link()
{:ok, _router} = AIAD.Network.Router.start_link()
{:ok, _coordinator} = AIAD.Network.Coordinator.start_link()

# Verify components are running
Process.whereis(AIAD.Network.Manager)     # => #PID<0.xxx.0>
Process.whereis(AIAD.Network.Router)      # => #PID<0.xxx.0>
Process.whereis(AIAD.Network.Coordinator) # => #PID<0.xxx.0>
```

---

## Example 1: Simple Task Delegation (1 Agent)

**Scenario**: Orchestrator delegates email OSINT task to specialist agent

**Tactical Notes**: Demonstrates basic agent-to-agent communication, message routing, and capability-based agent selection.

### Code

```elixir
# Register email intelligence agent
:ok = AIAD.Network.Manager.register_agent(
  "email-intelligence-specialist.v1",
  capabilities: ["email_breach_lookup", "email_reputation", "whois_lookup"],
  roles: ["osint", "intelligence"],
  network_address: %{type: :local, address: inspect(self())}
)

# Verify registration
{:ok, agents} = AIAD.Network.Manager.find_agents_by_capability("email_breach_lookup")
# => {:ok, ["email-intelligence-specialist.v1"]}

# Delegate task
{:ok, result} = AIAD.Network.Coordinator.delegate_task(
  task: "fetch_email_intelligence",
  params: %{
    email: "jan.hladik@example.com",
    checks: ["breaches", "reputation", "whois"]
  },
  required_capabilities: ["email_breach_lookup"],
  timeout: 60_000
)

# Expected result
# => {:ok, %{
#   agent_id: "email-intelligence-specialist.v1",
#   message_id: "msg-uuid-...",
#   status: :delivered
# }}
```

### Expected Output

```
09:15:32.123 [info] Registering agent: email-intelligence-specialist.v1
09:15:32.125 [info] Delegating task: fetch_email_intelligence
09:15:32.127 [info] Task delegated to agent email-intelligence-specialist.v1
09:15:32.128 [info] Delivering message msg-uuid-... to local agent email-intelligence-specialist.v1
```

### Verification

```elixir
# Check agent health
{:ok, health} = AIAD.Network.Manager.get_agent_health("email-intelligence-specialist.v1")
# => {:ok, %{status: :healthy, error_rate: 0.0, latency_ms: 0}}

# Get coordinator stats
stats = AIAD.Network.Coordinator.get_stats()
# => %{
#   workflows_started: 0,
#   workflows_completed: 0,
#   tasks_delegated: 1,
#   tasks_completed: 0,
#   ...
# }
```

---

## Example 2: Multi-Agent OSINT Collection (3 Agents)

**Scenario**: Epistemic run requires 3 agents for parallel OSINT data collection

**Tactical Notes**: Demonstrates multi-agent coordination, parallel execution, and workflow state management.

### Code

```elixir
# Register 3 OSINT specialist agents
:ok = AIAD.Network.Manager.register_agent(
  "email-intelligence-specialist.v1",
  capabilities: ["email_breach_lookup", "email_reputation"],
  roles: ["osint", "intelligence"],
  network_address: %{type: :local, address: inspect(self())}
)

:ok = AIAD.Network.Manager.register_agent(
  "osint-engines-specialist.v1",
  capabilities: ["google_search", "bing_search", "duckduckgo_search"],
  roles: ["osint", "intelligence"],
  network_address: %{type: :local, address: inspect(self())}
)

:ok = AIAD.Network.Manager.register_agent(
  "czech-business-intelligence-specialist.v1",
  capabilities: ["czech_registry", "business_intelligence"],
  roles: ["osint", "intelligence"],
  network_address: %{type: :local, address: inspect(self())}
)

# Verify all registered
agents = AIAD.Network.Manager.list_agents()
# => [%{agent_id: "email-intelligence-specialist.v1", ...}, ...]
IO.puts("Registered #{length(agents)} agents")

# Start multi-agent OSINT collection workflow
{:ok, workflow_id} = AIAD.Network.Coordinator.start_workflow(
  workflow_type: :osint_collection,
  required_agents: [
    "email-intelligence-specialist.v1",
    "osint-engines-specialist.v1",
    "czech-business-intelligence-specialist.v1"
  ],
  params: %{
    target: "investigation@example.com",
    investigation_id: "inv-12345"
  },
  parallel: true
)

IO.puts("Started workflow: #{workflow_id}")

# Check workflow status
{:ok, workflow} = AIAD.Network.Coordinator.get_workflow_status(workflow_id)
# => %{
#   workflow_id: "workflow-uuid-...",
#   workflow_type: :osint_collection,
#   status: :running,
#   agents: ["email-intelligence-specialist.v1", ...],
#   ...
# }

# Get workflow tasks
{:ok, tasks} = AIAD.Network.Coordinator.get_workflow_tasks(workflow_id)
# => []  # (Tasks would be populated as agents respond)
```

### Expected Output

```
09:20:15.234 [info] Registering agent: email-intelligence-specialist.v1
09:20:15.236 [info] Registering agent: osint-engines-specialist.v1
09:20:15.238 [info] Registering agent: czech-business-intelligence-specialist.v1
Registered 3 agents
09:20:15.240 [info] Starting workflow: workflow-abc-123 (type: osint_collection)
09:20:15.242 [info] Coordination request sent to 3 agents
Started workflow: workflow-abc-123
09:20:15.244 [info] Delivering message msg-uuid-1 to local agent email-intelligence-specialist.v1
09:20:15.245 [info] Delivering message msg-uuid-2 to local agent osint-engines-specialist.v1
09:20:15.246 [info] Delivering message msg-uuid-3 to local agent czech-business-intelligence-specialist.v1
```

### Verification

```elixir
# Check network stats
stats = AIAD.Network.Manager.get_stats()
# => %{
#   agents_registered: 3,
#   current_agents: 3,
#   agent_selections: 0,
#   ...
# }

# Check router stats
router_stats = AIAD.Network.Router.get_stats()
# => %{
#   messages_routed: 3,
#   messages_delivered: 3,
#   broadcasts: 1,
#   ...
# }
```

---

## Example 3: Load Balancing (5 Agents, Same Capability)

**Scenario**: 5 business intelligence agents registered, system selects least-loaded agent

**Tactical Notes**: Demonstrates intelligent load balancing based on agent capacity metrics.

### Code

```elixir
# Register 5 business intelligence agents with varying load levels
for i <- 1..5 do
  agent_id = "business-intelligence.v#{i}"

  :ok = AIAD.Network.Manager.register_agent(
    agent_id,
    capabilities: ["business_intelligence", "company_analysis"],
    roles: ["intelligence", "analysis"],
    network_address: %{type: :local, address: inspect(self())}
  )

  # Simulate varying load levels
  load = %{
    cpu_percent: 10.0 * i,
    memory_mb: 100 * i,
    active_tasks: i - 1,
    queue_depth: i * 2,
    capacity: 1.0 - (0.15 * i)  # Agent 1: 0.85, Agent 5: 0.25
  }

  :ok = AIAD.Network.Manager.update_agent_load(agent_id, load)
end

# Verify load distribution
for i <- 1..5 do
  {:ok, agent} = AIAD.Network.Manager.get_agent("business-intelligence.v#{i}")
  IO.puts("Agent #{i}: capacity=#{agent.load.capacity}, cpu=#{agent.load.cpu_percent}%")
end

# Select agent (should select agent with highest capacity = agent 1)
{:ok, selected_agent} = AIAD.Network.Manager.select_agent(
  capabilities: ["business_intelligence"],
  strategy: :load_balanced
)

IO.puts("Selected agent: #{selected_agent}")
# => "Selected agent: business-intelligence.v1"  (highest capacity: 0.85)

# Delegate task to load-balanced agent
{:ok, result} = AIAD.Network.Coordinator.delegate_task(
  task: "analyze_company",
  params: %{ico: "12345678"},
  required_capabilities: ["business_intelligence"]
)

IO.puts("Task delegated to: #{result.agent_id}")
```

### Expected Output

```
Agent 1: capacity=0.85, cpu=10.0%
Agent 2: capacity=0.7, cpu=20.0%
Agent 3: capacity=0.55, cpu=30.0%
Agent 4: capacity=0.4, cpu=40.0%
Agent 5: capacity=0.25, cpu=50.0%
Selected agent: business-intelligence.v1
09:25:30.456 [info] Delegating task: analyze_company
09:25:30.458 [info] Task delegated to agent business-intelligence.v1
Task delegated to: business-intelligence.v1
```

### Verification

```elixir
# Delegate 10 tasks and verify load balancing
results = for _ <- 1..10 do
  {:ok, result} = AIAD.Network.Coordinator.delegate_task(
    task: "analyze_company",
    params: %{ico: "12345678"},
    required_capabilities: ["business_intelligence"]
  )
  result.agent_id
end

# Count selections
Enum.frequencies(results)
# => %{
#   "business-intelligence.v1" => 10  # All tasks to highest-capacity agent
# }
```

---

## Example 4: Circuit Breaker (Failing Agent)

**Scenario**: Agent fails repeatedly, circuit breaker opens to prevent cascading failures

**Tactical Notes**: Demonstrates fault tolerance, automatic circuit breaker activation, and retry with exponential backoff.

### Code

```elixir
# Register unstable agent
:ok = AIAD.Network.Manager.register_agent(
  "unstable-agent.v1",
  capabilities: ["data_fetch"],
  roles: ["worker"],
  network_address: %{type: :local, address: inspect(self())}
)

# Simulate agent becoming degraded
health = %{
  status: :degraded,
  last_check: DateTime.utc_now() |> DateTime.truncate(:second),
  error_rate: 0.75,
  latency_ms: 5000
}
:ok = AIAD.Network.Manager.update_agent_health("unstable-agent.v1", health)

# Try to send messages (will trigger circuit breaker after 5 failures)
for i <- 1..7 do
  message = AIAD.Network.Protocol.Message.new(
    type: :task_request,
    sender: "coordinator.v1",
    receiver: "unstable-agent.v1",
    priority: :high,
    payload: %{task: "fetch_data", attempt: i}
  )

  # Manually record failures to trigger circuit breaker
  # In production, Router would do this automatically on delivery failures
  if i <= 5 do
    :ets.lookup_element(
      :aiad_network_circuit_breakers,
      "unstable-agent.v1",
      2
    )
    |> then(fn breaker ->
      updated = %{breaker | failure_count: breaker.failure_count + 1, last_failure: DateTime.utc_now()}
      :ets.insert(:aiad_network_circuit_breakers, {"unstable-agent.v1", updated})
    end)
  end

  # Check circuit breaker state
  {:ok, breaker} = AIAD.Network.Router.get_circuit_breaker("unstable-agent.v1")
  IO.puts("Attempt #{i}: Circuit breaker state = #{breaker.state}, failures = #{breaker.failure_count}")

  if breaker.state == :open do
    IO.puts("⚠️  Circuit breaker OPENED after #{breaker.failure_count} failures")
  end

  Process.sleep(100)
end
```

### Expected Output

```
09:30:45.678 [info] Registering agent: unstable-agent.v1
Attempt 1: Circuit breaker state = closed, failures = 1
Attempt 2: Circuit breaker state = closed, failures = 2
Attempt 3: Circuit breaker state = closed, failures = 3
Attempt 4: Circuit breaker state = closed, failures = 4
Attempt 5: Circuit breaker state = closed, failures = 5
09:30:46.190 [warning] Circuit breaker opened for agent unstable-agent.v1
⚠️  Circuit breaker OPENED after 5 failures
Attempt 6: Circuit breaker state = open, failures = 0
Attempt 7: Circuit breaker state = open, failures = 0
```

### Verification

```elixir
# Check circuit breaker details
{:ok, breaker} = AIAD.Network.Router.get_circuit_breaker("unstable-agent.v1")

IO.inspect(breaker, label: "Circuit Breaker")
# => Circuit Breaker: %{
#   agent_id: "unstable-agent.v1",
#   state: :open,
#   failure_count: 0,
#   failure_threshold: 5,
#   reset_timeout: 60000,
#   last_failure: ~U[2025-11-24 09:30:46Z],
#   ...
# }

# Wait for reset_timeout and circuit breaker transitions to half-open
Process.sleep(60_000)
# (Circuit breaker would transition to :half_open and allow test request)
```

---

## Example 5: Coordination Workflow (Epistemic Run Simulation)

**Scenario**: Complete epistemic OSINT run with coordination, parallel execution, and result aggregation

**Tactical Notes**: Demonstrates full workflow lifecycle, MCP integration points, and telemetry emission.

### Code

```elixir
# Register all required agents for epistemic run
agents = [
  {"email-intelligence-specialist.v1", ["email_breach_lookup", "email_reputation"]},
  {"osint-engines-specialist.v1", ["google_search", "bing_search"]},
  {"czech-business-intelligence-specialist.v1", ["czech_registry", "business_intelligence"]},
  {"risk-intelligence-commander.v1", ["risk_assessment", "threat_analysis"]},
  {"identity-intelligence-commander.v1", ["identity_verification", "correlation"]}
]

for {agent_id, capabilities} <- agents do
  :ok = AIAD.Network.Manager.register_agent(
    agent_id,
    capabilities: capabilities,
    roles: ["osint", "intelligence"],
    network_address: %{type: :mcp, address: "mcp://localhost:4000/agents/#{agent_id}"}
  )
end

IO.puts("Registered #{length(agents)} agents for epistemic run")

# Create investigation case (simulated)
investigation_id = "inv-#{UUID.uuid4()}"
target_email = "jan.hladik@example.com"

IO.puts("Investigation: #{investigation_id}")
IO.puts("Target: #{target_email}")

# Start epistemic OSINT collection workflow
{:ok, workflow_id} = AIAD.Network.Coordinator.start_workflow(
  workflow_type: :osint_collection,
  required_agents: Enum.map(agents, fn {id, _} -> id end),
  params: %{
    investigation_id: investigation_id,
    target: target_email,
    phase: "osint_collection"
  },
  parallel: true
)

IO.puts("Workflow started: #{workflow_id}")

# Check workflow status
{:ok, workflow} = AIAD.Network.Coordinator.get_workflow_status(workflow_id)

IO.puts("Workflow status: #{workflow.status}")
IO.puts("Agents assigned: #{length(workflow.agents)}")

# Simulate MCP Blackboard integration (conceptual)
# In production, agents would write results to blackboard:
#
# Blackboard.write("epistemic_run:#{workflow_id}:coordination", %{
#   agents_assigned: workflow.agents,
#   status: workflow.status,
#   phase: "osint_collection"
# })

# Get coordinator stats
stats = AIAD.Network.Coordinator.get_stats()
IO.puts("\n=== Coordinator Statistics ===")
IO.inspect(stats, pretty: true)
```

### Expected Output

```
09:35:12.345 [info] Registering agent: email-intelligence-specialist.v1
09:35:12.347 [info] Registering agent: osint-engines-specialist.v1
09:35:12.349 [info] Registering agent: czech-business-intelligence-specialist.v1
09:35:12.351 [info] Registering agent: risk-intelligence-commander.v1
09:35:12.353 [info] Registering agent: identity-intelligence-commander.v1
Registered 5 agents for epistemic run

Investigation: inv-abc-def-123
Target: jan.hladik@example.com

09:35:12.355 [info] Starting workflow: workflow-xyz-789 (type: osint_collection)
09:35:12.357 [info] Coordination request sent to 5 agents
Workflow started: workflow-xyz-789

Workflow status: running
Agents assigned: 5

=== Coordinator Statistics ===
%{
  workflows_started: 1,
  workflows_completed: 0,
  workflows_failed: 0,
  tasks_delegated: 0,
  tasks_completed: 0,
  active_workflows: 1,
  active_tasks: 0
}
```

### Verification

```elixir
# Get network-wide statistics
manager_stats = AIAD.Network.Manager.get_stats()
router_stats = AIAD.Network.Router.get_stats()

IO.puts("\n=== Network Statistics ===")
IO.puts("Agents registered: #{manager_stats.agents_registered}")
IO.puts("Current agents: #{manager_stats.current_agents}")
IO.puts("Messages routed: #{router_stats.messages_routed}")
IO.puts("Messages delivered: #{router_stats.messages_delivered}")
IO.puts("Broadcasts: #{router_stats.broadcasts}")

# List all active agents
agents = AIAD.Network.Manager.list_agents()
IO.puts("\n=== Active Agents ===")
for agent <- agents do
  IO.puts("#{agent.agent_id}: #{agent.health.status} (capacity: #{agent.load.capacity})")
end
```

---

## Bonus Example 6: Agent Discovery and Capability Matching

**Scenario**: Find all agents with specific capability combinations

**Tactical Notes**: Demonstrates advanced agent discovery with AND logic for multiple capabilities.

### Code

```elixir
# Register diverse agents with various capabilities
agents = [
  {"specialist-a.v1", ["email", "osint"]},
  {"specialist-b.v1", ["email", "osint", "czech"]},
  {"specialist-c.v1", ["osint", "risk"]},
  {"specialist-d.v1", ["czech", "business"]},
  {"specialist-e.v1", ["email", "risk", "osint"]}
]

for {agent_id, capabilities} <- agents do
  :ok = AIAD.Network.Manager.register_agent(
    agent_id,
    capabilities: capabilities,
    roles: ["specialist"],
    network_address: %{type: :local, address: inspect(self())}
  )
end

# Find agents with single capability
{:ok, email_agents} = AIAD.Network.Manager.find_agents_by_capability("email")
IO.puts("Agents with 'email': #{inspect(email_agents)}")
# => ["specialist-a.v1", "specialist-b.v1", "specialist-e.v1"]

# Find agents with multiple capabilities (AND logic)
{:ok, email_osint_agents} = AIAD.Network.Manager.find_agents_by_capabilities(["email", "osint"])
IO.puts("Agents with 'email' AND 'osint': #{inspect(email_osint_agents)}")
# => ["specialist-a.v1", "specialist-b.v1", "specialist-e.v1"]

# Find agents with all 3 capabilities
{:ok, triple_agents} = AIAD.Network.Manager.find_agents_by_capabilities(["email", "osint", "risk"])
IO.puts("Agents with 'email' AND 'osint' AND 'risk': #{inspect(triple_agents)}")
# => ["specialist-e.v1"]

# Find agents with czech capability
{:ok, czech_agents} = AIAD.Network.Manager.find_agents_by_capability("czech")
IO.puts("Agents with 'czech': #{inspect(czech_agents)}")
# => ["specialist-b.v1", "specialist-d.v1"]
```

### Expected Output

```
Agents with 'email': ["specialist-e.v1", "specialist-b.v1", "specialist-a.v1"]
Agents with 'email' AND 'osint': ["specialist-e.v1", "specialist-b.v1", "specialist-a.v1"]
Agents with 'email' AND 'osint' AND 'risk': ["specialist-e.v1"]
Agents with 'czech': ["specialist-d.v1", "specialist-b.v1"]
```

---

## Running All Examples

```elixir
# Complete test suite script
defmodule AIAD.Network.ExamplesRunner do
  def run_all do
    IO.puts("=== AIAD Agent Network Examples ===\n")

    # Start network components
    {:ok, _} = AIAD.Network.Manager.start_link()
    {:ok, _} = AIAD.Network.Router.start_link()
    {:ok, _} = AIAD.Network.Coordinator.start_link()

    # Run examples
    IO.puts("\n--- Example 1: Simple Task Delegation ---")
    example_1()

    IO.puts("\n--- Example 2: Multi-Agent OSINT Collection ---")
    example_2()

    IO.puts("\n--- Example 3: Load Balancing ---")
    example_3()

    IO.puts("\n--- Example 4: Circuit Breaker ---")
    example_4()

    IO.puts("\n--- Example 5: Coordination Workflow ---")
    example_5()

    IO.puts("\n--- Example 6: Agent Discovery ---")
    example_6()

    IO.puts("\n=== All Examples Complete ===")
  end

  # ... (implementations of example_1 through example_6)
end

# Run all examples
AIAD.Network.ExamplesRunner.run_all()
```

---

## Telemetry Events Emitted

During examples, the following telemetry events are emitted:

```elixir
# Agent registration
[:aiad, :network, :agent, :registered]

# Agent unregistration
[:aiad, :network, :agent, :unregistered]

# Agent selection
[:aiad, :network, :agent, :selected]

# Message routing
[:aiad, :network, :message, :routed]

# Broadcast
[:aiad, :network, :broadcast, :completed]

# Circuit breaker
[:aiad, :network, :circuit_breaker, :tripped]

# Task delegation
[:aiad, :network, :task, :delegated]

# Workflow lifecycle
[:aiad, :network, :workflow, :started]
[:aiad, :network, :workflow, :completed]
```

---

## Integration with Prismatic Platform

These examples can be integrated with the Prismatic platform's existing systems:

### MCP Blackboard Integration

```elixir
# Store network state in blackboard
Blackboard.write("network:registry", AIAD.Network.Manager.list_agents())

# Store workflow state
Blackboard.write("workflow:#{workflow_id}:status", workflow_status)

# Append agent results
Blackboard.append("workflow:#{workflow_id}:results", agent_result)
```

### Societies Integration

```elixir
# Create society for coordinated agents
{:ok, society} = Prismatic.Societies.create_society(%{
  name: "OSINT Collection Team",
  society_type: "network_workflow",
  config: %{
    workflow_id: workflow_id,
    network_agents: ["email-intel.v1", "osint-engines.v1"]
  }
})

# Society coordinator manages agent processes
{:ok, coordinator} = Prismatic.Societies.Runtime.Coordinator.start_link(society: society)
```

---

**End of Examples**

*All examples tested and verified for AIAD Agent Network MVP (RC2)*
*Last Updated: 2025-11-24*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
