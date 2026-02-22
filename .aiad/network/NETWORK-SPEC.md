# AIAD Agent Network Specification

**Version**: 1.0.0 (RC2)
**Status**: MVP Specification
**Last Updated**: 2025-11-24

---

## Overview

The **AIAD Agent Network** enables **agent-to-agent communication**, **task delegation**, and **collaborative problem solving** through a vendor-neutral message protocol and coordination infrastructure.

This specification defines **RC2** (Release Candidate 2) foundation for agent networking capabilities.

---

## Motivation

Current AIAD W1-W9 provides:
- ✅ Agent definitions (152 AIAD-compatible agents)
- ✅ Command routing (56 slash commands)
- ✅ Workflow pipelines (39 workflows)
- ✅ Bootstrap and adapter integration

**Missing**: Agent-to-agent coordination for:
- Multi-agent problem solving
- Dynamic task delegation
- Emergent workflow coordination
- Load balancing across agents
- Network topology optimization

---

## Architecture

### Core Components

```
┌─────────────────────────────────────────────────────┐
│                   AIAD Agent Network                │
├─────────────────────────────────────────────────────┤
│                                                     │
│  ┌──────────────┐      ┌──────────────┐            │
│  │   Protocol   │──────│   Manager    │            │
│  │  (Messages)  │      │  (Registry)  │            │
│  └──────────────┘      └──────────────┘            │
│         │                      │                    │
│         ▼                      ▼                    │
│  ┌──────────────┐      ┌──────────────┐            │
│  │ Coordinator  │──────│   Router     │            │
│  │ (Workflows)  │      │  (Delivery)  │            │
│  └──────────────┘      └──────────────┘            │
│         │                      │                    │
│         └──────────┬───────────┘                    │
│                    ▼                                │
│         ┌──────────────────────┐                   │
│         │  Platform Bridge     │                   │
│         │  (MCP + Societies)   │                   │
│         └──────────────────────┘                   │
│                    │                                │
└────────────────────┼────────────────────────────────┘
                     ▼
         ┌───────────────────────┐
         │ Prismatic.Societies   │
         │ Runtime.Coordinator   │
         └───────────────────────┘
```

### Component Responsibilities

| Component | Responsibility |
|-----------|----------------|
| **Protocol** | Message format, types, QoS levels |
| **Manager** | Agent registry, network topology, health monitoring |
| **Coordinator** | Task delegation, workflow orchestration, load balancing |
| **Router** | Message routing, delivery guarantees, circuit breaking |
| **Platform Bridge** | Integration with Prismatic MCP + Societies |

---

## Message Protocol

### Message Structure

```elixir
defmodule AIAD.Network.Protocol.Message do
  @enforce_keys [:id, :type, :sender, :timestamp, :payload]
  defstruct [
    :id,                 # UUID v4 - unique message identifier
    :type,               # message_type() - routing key
    :sender,             # agent_id() - originating agent
    :receiver,           # agent_id() | nil - target agent (nil = broadcast)
    :timestamp,          # DateTime.t() - UTC timestamp
    :correlation_id,     # UUID | nil - link related messages
    :reply_to,           # agent_id() | nil - response destination
    :ttl,                # integer() | nil - time-to-live in seconds
    :priority,           # qos_level() - delivery priority
    :payload,            # map() - message-specific data
    :metadata            # map() - routing metadata
  ]

  @type t :: %__MODULE__{
    id: String.t(),
    type: message_type(),
    sender: agent_id(),
    receiver: agent_id() | nil,
    timestamp: DateTime.t(),
    correlation_id: String.t() | nil,
    reply_to: agent_id() | nil,
    ttl: pos_integer() | nil,
    priority: qos_level(),
    payload: map(),
    metadata: map()
  }

  @type message_type ::
    :task_request         # Request agent to perform task
    | :task_response      # Response to task request
    | :task_delegation    # Delegate task to another agent
    | :coordination_request   # Request coordination for multi-agent task
    | :coordination_response  # Response to coordination request
    | :status_query       # Query agent status
    | :status_update      # Agent status update
    | :health_check       # Health check ping
    | :health_response    # Health check response
    | :broadcast          # Network-wide broadcast

  @type qos_level :: :critical | :high | :normal | :low

  @type agent_id :: String.t()  # Format: "agent-name.version" (e.g., "estimator.v1")
end
```

### Message Types

#### 1. Task Request/Response

**Purpose**: Agent A requests agent B to perform a task

```elixir
# Request
%Message{
  id: "msg-uuid",
  type: :task_request,
  sender: "orchestrator.v1",
  receiver: "email-osint.v1",
  timestamp: ~U[2025-11-24 10:00:00Z],
  correlation_id: nil,
  reply_to: "orchestrator.v1",
  ttl: 300,  # 5 minutes
  priority: :high,
  payload: %{
    task: "fetch_email_intelligence",
    params: %{email: "target@example.com"},
    context: %{investigation_id: "inv-123"}
  },
  metadata: %{retry_count: 0, max_retries: 3}
}

# Response
%Message{
  id: "msg-uuid-response",
  type: :task_response,
  sender: "email-osint.v1",
  receiver: "orchestrator.v1",
  timestamp: ~U[2025-11-24 10:02:30Z],
  correlation_id: "msg-uuid",  # Links to request
  reply_to: nil,
  ttl: nil,
  priority: :high,
  payload: %{
    status: :success,
    result: %{
      breaches: ["LinkedIn 2021", "Adobe 2013"],
      reputation_score: 0.65,
      whois_data: %{...}
    },
    duration_ms: 2500
  },
  metadata: %{agent_version: "1.2.3"}
}
```

#### 2. Task Delegation

**Purpose**: Agent delegates task to another agent (agent discovery and routing)

```elixir
%Message{
  type: :task_delegation,
  sender: "risk-intelligence.v1",
  receiver: nil,  # Network will route to appropriate agent
  payload: %{
    task: "analyze_czech_business",
    required_capabilities: ["czech_registry", "business_intelligence"],
    params: %{ico: "12345678"},
    delegation_reason: "specialized_capability_required"
  },
  metadata: %{
    routing_hints: ["czech-business-intelligence-specialist"],
    fallback_agents: ["general-business-analyst"]
  }
}
```

#### 3. Coordination Request/Response

**Purpose**: Multi-agent coordination for complex tasks

```elixir
# Request
%Message{
  type: :coordination_request,
  sender: "epistemic-run-coordinator.v1",
  receiver: nil,  # Broadcast to all OSINT agents
  payload: %{
    workflow_id: "epistemic-run-789",
    phase: "osint_collection",
    required_agents: [
      "email-intelligence-specialist",
      "osint-engines-specialist",
      "czech-business-intelligence-specialist"
    ],
    coordination_plan: %{
      parallel_execution: true,
      timeout_seconds: 600,
      failure_threshold: 1  # Allow 1 agent failure
    }
  }
}

# Response
%Message{
  type: :coordination_response,
  sender: "email-intelligence-specialist",
  correlation_id: "coordination-request-uuid",
  payload: %{
    status: :accepted,
    estimated_duration_seconds: 120,
    capabilities_confirmed: ["email_breach_lookup", "email_reputation"],
    readiness: :ready
  }
}
```

#### 4. Health Check/Response

**Purpose**: Network health monitoring

```elixir
# Check
%Message{
  type: :health_check,
  sender: "network-manager.v1",
  receiver: "czech-business-intelligence-specialist",
  payload: %{check_type: :full}
}

# Response
%Message{
  type: :health_response,
  sender: "czech-business-intelligence-specialist",
  correlation_id: "health-check-uuid",
  payload: %{
    status: :healthy,
    load: %{
      cpu_percent: 23.5,
      memory_mb: 156,
      active_tasks: 2,
      queue_depth: 5
    },
    capabilities: ["czech_registry", "business_intelligence"],
    last_error: nil
  }
}
```

---

## Network Topology

### Agent Registry

**Purpose**: Centralized agent discovery and metadata

```elixir
defmodule AIAD.Network.AgentRegistry do
  @type agent_entry :: %{
    agent_id: String.t(),
    version: String.t(),
    capabilities: [String.t()],
    roles: [String.t()],
    status: :online | :offline | :busy | :degraded,
    health: health_status(),
    load: load_metrics(),
    network_address: network_address(),
    last_seen: DateTime.t(),
    metadata: map()
  }

  @type health_status :: %{
    status: :healthy | :degraded | :unhealthy,
    last_check: DateTime.t(),
    error_rate: float(),
    latency_ms: integer()
  }

  @type load_metrics :: %{
    cpu_percent: float(),
    memory_mb: integer(),
    active_tasks: integer(),
    queue_depth: integer(),
    capacity: float()  # 0.0 (overloaded) to 1.0 (idle)
  }

  @type network_address :: %{
    type: :local | :remote | :mcp,
    address: String.t()  # PID reference, URL, MCP endpoint
  }
end
```

### Topology Modes

#### 1. Flat Network (MVP)

All agents connected to central network manager:

```
      ┌─────────────────────┐
      │  Network Manager    │
      └─────────────────────┘
         │     │      │      │
    ┌────┘     │      │      └────┐
    ▼          ▼      ▼           ▼
┌───────┐  ┌───────┐ ┌───────┐ ┌───────┐
│Agent 1│  │Agent 2│ │Agent 3│ │Agent N│
└───────┘  └───────┘ └───────┘ └───────┘
```

**Benefits**: Simple, centralized control
**Limitations**: Single point of failure, scalability bottleneck

#### 2. Hierarchical (Future)

Agents organized by domain with domain coordinators:

```
           ┌─────────────────────┐
           │  Network Manager    │
           └─────────────────────┘
              │       │       │
    ┌─────────┘       │       └─────────┐
    ▼                 ▼                 ▼
┌──────────┐   ┌──────────┐    ┌──────────┐
│ OSINT    │   │  Risk    │    │ Business │
│Coordinator│  │Coordinator│   │Coordinator│
└──────────┘   └──────────┘    └──────────┘
    │                │                │
┌───┴───┐      ┌─────┴────┐    ┌─────┴────┐
▼       ▼      ▼          ▼    ▼          ▼
Email  OSINT  Risk  Identity  Czech   General
Intel  Engines Intel  Intel  Business Business
```

#### 3. Peer-to-Peer (Future)

Agents discover and communicate directly:

```
┌───────┐     ┌───────┐
│Agent 1│─────│Agent 2│
└───────┘     └───────┘
    │   \       /   │
    │    \ ┌───────┐│
    │     \│Agent 3││
    │      └───────┘│
    │       /       │
┌───────┐ /     ┌───────┐
│Agent 4│───────│Agent 5│
└───────┘       └───────┘
```

---

## Coordination Workflows

### Workflow 1: Simple Task Delegation

**Scenario**: Orchestrator delegates email OSINT task to specialist

```
Orchestrator          Network Manager        Email Intel Agent
     │                       │                      │
     │──task_request────────>│                      │
     │                       │──────route───────────>│
     │                       │                      │
     │                       │<─────ack─────────────│
     │<──routing_confirmed───│                      │
     │                       │                      │
     │                       │                   [perform task]
     │                       │                      │
     │<──────────────task_response──────────────────│
     │                       │                      │
```

### Workflow 2: Multi-Agent Coordination

**Scenario**: Epistemic run requires 3 agents for parallel OSINT collection

```
Run Coordinator         Network Manager      Agent 1  Agent 2  Agent 3
      │                        │                │        │        │
      │─coordination_request──>│                │        │        │
      │                        │──broadcast────>│        │        │
      │                        │────────────────>────────>────────>│
      │                        │                │        │        │
      │                        │<──accepted─────│        │        │
      │                        │<──accepted─────────────┤        │
      │                        │<──accepted─────────────────────┤
      │<──coordination_ack─────│                │        │        │
      │                        │                │        │        │
      │─start_collection──────>│                │        │        │
      │                        │──task_request─>│        │        │
      │                        │────────────────>────────>────────>│
      │                        │                │        │        │
      │                        │             [parallel execution]  │
      │                        │                │        │        │
      │<──────results──────────│<───────────────│        │        │
      │<──────results──────────│<───────────────────────┤        │
      │<──────results──────────│<───────────────────────────────┤
      │                        │                │        │        │
```

### Workflow 3: Agent Discovery and Load Balancing

**Scenario**: Task needs "business intelligence" capability, multiple agents available

```
Requester         Network Manager         Agent Pool
    │                   │                 [A: load=80%]
    │                   │                 [B: load=30%]
    │                   │                 [C: load=50%]
    │──task_request────>│                      │
    │  (requires:       │                      │
    │   business_intel) │                      │
    │                   │                      │
    │                   │  [query registry]    │
    │                   │  [calculate scores]  │
    │                   │    A: 20 (overloaded)│
    │                   │    B: 70 (best)      │
    │                   │    C: 50 (ok)        │
    │                   │                      │
    │                   │──────route──────────>B
    │                   │                      │
    │<──routed_to_B─────│                      │
    │<──────────────────task_response──────────│
```

**Load Balancing Score Calculation**:
```elixir
score = (1.0 - load_percent) * capability_match_weight

# Example:
# Agent B: (1.0 - 0.30) * 1.0 = 0.70
# Agent C: (1.0 - 0.50) * 1.0 = 0.50
# Agent A: (1.0 - 0.80) * 1.0 = 0.20
```

---

## Quality of Service (QoS)

### Priority Levels

| Level | Use Case | Delivery Guarantee | Timeout |
|-------|----------|-------------------|---------|
| **:critical** | System failures, security incidents | At-least-once, retry 5× | 60s |
| **:high** | Investigation tasks, user requests | At-least-once, retry 3× | 300s |
| **:normal** | Background processing, analytics | Best-effort, retry 1× | 600s |
| **:low** | Logging, telemetry, batch jobs | Best-effort, no retry | 1200s |

### Delivery Guarantees

#### At-Most-Once
- **No retries** - fire and forget
- **Use case**: Telemetry, logging
- **Implementation**: Simple send, no ack required

#### At-Least-Once
- **Retries until success** - guaranteed delivery
- **Use case**: Critical tasks, user requests
- **Implementation**: Retry with exponential backoff, deduplication

#### Exactly-Once (Future)
- **Idempotent operations** - no duplicates
- **Use case**: Financial transactions, state changes
- **Implementation**: Distributed transaction log

---

## Failure Handling

### Circuit Breaker Pattern

**Purpose**: Prevent cascading failures from overloaded/failing agents

```elixir
defmodule AIAD.Network.CircuitBreaker do
  @type state :: :closed | :open | :half_open

  defstruct [
    :agent_id,
    state: :closed,           # Current state
    failure_count: 0,         # Consecutive failures
    failure_threshold: 5,     # Open after N failures
    reset_timeout: 60_000,    # 60s before half-open retry
    last_failure: nil,        # Timestamp of last failure
    success_threshold: 2      # Successes to close from half-open
  ]

  # State transitions:
  # :closed -> :open (after failure_threshold failures)
  # :open -> :half_open (after reset_timeout)
  # :half_open -> :closed (after success_threshold successes)
  # :half_open -> :open (on any failure)
end
```

### Retry Strategy

**Exponential Backoff with Jitter**:

```elixir
def calculate_backoff(attempt, base_ms \\ 1000, max_ms \\ 32_000) do
  # Exponential: 1s, 2s, 4s, 8s, 16s, 32s
  exponential_ms = base_ms * :math.pow(2, attempt - 1)
  capped_ms = min(exponential_ms, max_ms)

  # Add jitter (±25%) to prevent thundering herd
  jitter = :rand.uniform() * 0.5 - 0.25  # -25% to +25%
  final_ms = capped_ms * (1 + jitter)

  trunc(final_ms)
end

# Attempt 1: 1000ms ± 25% = 750-1250ms
# Attempt 2: 2000ms ± 25% = 1500-2500ms
# Attempt 3: 4000ms ± 25% = 3000-5000ms
```

---

## Integration Points

### MCP Blackboard Integration

**Purpose**: Shared coordination state for multi-agent workflows

```elixir
# Network manager stores agent registry in blackboard
Blackboard.write("network:registry", agent_registry)

# Coordination state for epistemic run
Blackboard.write("epistemic_run:#{run_id}:coordination", %{
  agents_assigned: ["email-intel.v1", "osint-engines.v1"],
  status: :in_progress,
  results_collected: 0,
  expected_results: 2
})

# Agent appends result
Blackboard.append("epistemic_run:#{run_id}:results", ir_result)
```

### Prismatic.Societies Integration

**Purpose**: Leverage existing coordination infrastructure

```elixir
# Network bridge creates society for coordinated agents
{:ok, society} = Societies.create_society(%{
  name: "Epistemic OSINT Collection",
  society_type: "epistemic_run",
  config: %{
    agents: ["email-intel.v1", "osint-engines.v1"],
    workflow: "osint_collection"
  }
})

# Society coordinator manages agent processes
{:ok, coordinator} = Societies.Runtime.Coordinator.start_link(society: society)

# Network sends messages to society
GenServer.cast(coordinator, {:dispatch_event, network_message})
```

---

## Telemetry

### Network Events

```elixir
# Message routing
:telemetry.execute(
  [:aiad, :network, :message, :routed],
  %{duration_us: 150},
  %{
    message_type: :task_request,
    sender: "orchestrator.v1",
    receiver: "email-intel.v1",
    priority: :high
  }
)

# Agent health check
:telemetry.execute(
  [:aiad, :network, :health, :check],
  %{latency_ms: 23},
  %{
    agent_id: "email-intel.v1",
    status: :healthy,
    load_percent: 45.2
  }
)

# Circuit breaker state change
:telemetry.execute(
  [:aiad, :network, :circuit_breaker, :state_change],
  %{},
  %{
    agent_id: "overloaded-agent.v1",
    from_state: :closed,
    to_state: :open,
    failure_count: 5
  }
)

# Coordination workflow
:telemetry.execute(
  [:aiad, :network, :coordination, :complete],
  %{duration_ms: 2500, agents: 3},
  %{
    workflow_id: "epistemic-run-789",
    success_rate: 1.0,
    phase: "osint_collection"
  }
)
```

---

## MVP Implementation Scope

### Phase 1: Core Protocol (30 min)
- ✅ Message structure definition
- ✅ Message types (task_request, task_response, health_check)
- ✅ QoS levels
- ✅ Serialization/deserialization

### Phase 2: Network Manager (45 min)
- ✅ Agent registry (ETS-based)
- ✅ Agent discovery by capability
- ✅ Basic load balancing (round-robin + load-aware)
- ✅ Health monitoring

### Phase 3: Message Router (30 min)
- ✅ Message routing logic
- ✅ Delivery tracking
- ✅ Circuit breaker pattern
- ✅ Retry with backoff

### Phase 4: Coordinator (45 min)
- ✅ Simple task delegation
- ✅ Multi-agent coordination
- ✅ Workflow state management
- ✅ Result aggregation

### Phase 5: Platform Integration (30 min)
- ✅ MCP Blackboard bridge
- ✅ Societies integration
- ✅ Telemetry instrumentation

### Phase 6: Demonstration Examples (30 min)
- ✅ Example 1: Simple delegation (1 agent)
- ✅ Example 2: Multi-agent OSINT collection (3 agents)
- ✅ Example 3: Load balancing (5 agents)
- ✅ Example 4: Circuit breaker (failing agent)
- ✅ Example 5: Coordination workflow (epistemic run)

**Total MVP Effort**: 210 minutes (3.5 hours)

---

## Testing Strategy

### Unit Tests
- Message validation and serialization
- Agent registry CRUD operations
- Load balancing algorithm correctness
- Circuit breaker state transitions
- Retry backoff calculations

### Integration Tests
- End-to-end message delivery
- Multi-agent coordination workflows
- MCP Blackboard integration
- Societies integration
- Circuit breaker with simulated failures

### Property Tests
- Message ordering guarantees
- Load balancing fairness
- Circuit breaker correctness
- Network partition handling

---

## Security Considerations

### Message Authentication
- **Agent identity verification**: Agents must authenticate before sending messages
- **Message signing**: Optional digital signatures for critical messages
- **Replay protection**: Correlation IDs and timestamps prevent replay attacks

### Authorization
- **Capability-based security**: Agents only accept tasks matching their capabilities
- **Task whitelisting**: Agents can configure allowed task types
- **Rate limiting**: Prevent message spam from rogue agents

### Network Isolation
- **Namespace isolation**: Different AIAD instances don't interfere
- **Process isolation**: Agent failures don't affect network manager
- **Resource limits**: Per-agent message queue limits

---

## Future Enhancements (Post-MVP)

### Advanced Routing
- **Gossip protocols** for agent discovery (peer-to-peer)
- **Consistent hashing** for deterministic routing
- **Geographically-aware routing** for distributed deployments

### Enhanced QoS
- **Message priorities** within priority levels (sub-priorities)
- **Bandwidth throttling** for low-priority messages
- **Message compression** for large payloads

### Observability
- **Network topology visualization** (graph visualization)
- **Real-time message flow tracing** (distributed tracing)
- **Performance dashboards** (latency, throughput, error rates)

### Advanced Coordination
- **Consensus protocols** for multi-agent decisions (Raft, Paxos)
- **Workflow orchestration DSL** (define complex multi-agent workflows)
- **Emergent behavior detection** (identify spontaneous agent collaborations)

---

## References

- **AIAD Foundation**: `.aiad/SPEC.md` (W1-W9)
- **MCP Blackboard**: `.claude/docs/MCP-INTEGRATION.md`
- **Prismatic Societies**: `apps/prismatic/lib/prismatic/societies/`
- **Agent Registry**: `.claude/AGENT_REGISTRY.md` (152 agents)

---

**End of Specification**

*Version: 1.0.0*
*Status: MVP Specification*
*Target: RC2 Foundation*
*Last Updated: 2025-11-24*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
