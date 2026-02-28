# Cross-Domain PubSub Integration Patterns - Prismatic Platform

**Phase 9 Synthesis Report**
**Date**: 2025-10-13
**Scope**: Complete platform-wide PubSub architecture analysis

---

## Executive Summary

The prismatic-platform implements a sophisticated multi-layered PubSub architecture with **4 distinct PubSub systems**, **150+ unique topics**, and **26 application integrations**. This document provides comprehensive documentation of all cross-domain coordination patterns, message routing strategies, and integration dependencies discovered across the entire platform.

## 1. Complete PubSub System Inventory

### 1.1 Primary PubSub Systems

| PubSub System | Application | Purpose | Topic Count |
|---------------|-------------|---------|-------------|
| **Prismatic.PubSub** | prismatic_web | Main web application coordination | 80+ |
| **Prismatic.AgentPubSub** | prismatic_agents | Multi-agent coordination | 15+ |
| **PrismaticKernel.PubSub** | prismatic_kernel | AI platform coordination | 20+ |
| **Prismatic.PubSub** | Cross-platform | General platform coordination | 50+ |

### 1.2 Complete Topic Inventory by Domain

#### **Web Application Domain (Prismatic.PubSub)**

**Core System Topics:**
```
system:health
system:*
kernel:health
kernel:operations
kernel:diagnostics
kernel:diagnostics_enhanced
kernel:anomaly_detection
kernel:predictive_health
kernel:enhanced
kernel:predictive
kernel:learning
kernel:adr
```

**Operations & Monitoring Topics:**
```
ops:operations
ops:executions
ops:metrics
ops:system_health
ops:incidents
ops:queue
ops:resources
ops:audit_events
ops:commands
ops:system
ops:black_ops
ops:cognitive_ops
```

**Application Management Topics:**
```
apps:registry
apps:health
apps:metrics
apps:app:{app_id}
apps:telemetry:{app_id}
```

**Real-time Analytics Topics:**
```
analytics:*
telemetry:*
observability_metrics
observability_alerts
```

**OSINT & Investigation Topics:**
```
investigations
osint_updates
osint:investigation:{investigation_id}
osint_reports
osint_graph_updates
entity_updates
```

**Enterprise Intelligence Topics:**
```
enterprise_intelligence
enterprise_consolidation
enterprise_analytics
enterprise_{target_name}
```

**Social Intelligence Topics:**
```
social_intelligence
darkweb_threats
threat_intelligence
credential_leaks
facebook_intelligence
```

#### **MCP Domain (Prismatic.PubSub)**

**MCP Coordination Topics:**
```
mcp:broadcast
mcp:system
mcp:coordination
mcp:agents
mcp:artifacts
mcp:blackboard
mcp:chat
mcp:events
mcp:room:{society_id}
mcp:tool:{tool_name}
```

**Blackboard Integration Topics:**
```
blackboard:*
blackboard:frames
blackboard:activations
blackboard:system
```

#### **Agent Coordination Domain (Prismatic.AgentPubSub)**

**Agent Management Topics:**
```
agent:updates
agents:{agent_id}
modalities:agent:{agent_id}:*
```

**Society Coordination Topics:**
```
societies:{society_id}
societies:{society_id}:*
societies:{society_id}:investigations
societies:{society_id}:progress
```

#### **Kernel AI Platform Domain (PrismaticKernel.PubSub)**

**AI Platform Topics:**
```
ai_platform:*
ai_platform:status
ai_platform:emergency
ai_platform:metrics
kernel:ai_integration
```

**Health & Operations Topics:**
```
kernel:health
kernel:operations
kernel:state
```

### 1.3 Storage Adapter PubSub Patterns

#### **Redis Pub/Sub Integration**
```elixir
# Direct Redis pub/sub for distributed caching
PrismaticStorageRedis.subscribe(adapter, "user_events", callback)
PrismaticStorageRedis.publish_event(adapter, "channel", "event", data)
```

**Storage Event Topics:**
```
cache:invalidated
storage:health
adapter:performance
metrics:storage
```

## 2. Cross-Application Coordination Patterns

### 2.1 Web → Agent Coordination

**Pattern**: Web UI subscribes to agent execution updates
```elixir
# In LiveView
Phoenix.PubSub.subscribe(Prismatic.AgentPubSub, "agent:updates")
Phoenix.PubSub.subscribe(Prismatic.PubSub, "agents:#{agent_id}")

# Agent broadcasts completion
Phoenix.PubSub.broadcast(Prismatic.AgentPubSub, "agent:updates", {:task_completed, result})
```

### 2.2 Kernel → Web Coordination

**Pattern**: Kernel health broadcasts to web monitoring
```elixir
# Kernel broadcasts health updates
Phoenix.PubSub.broadcast(PrismaticKernel.PubSub, "kernel:health", {:health_update, metrics})

# Web subscribes with fallback
try do
  Phoenix.PubSub.subscribe(PrismaticKernel.PubSub, "kernel:health")
rescue
  _ -> Phoenix.PubSub.subscribe(Prismatic.PubSub, "kernel:health")
end
```

### 2.3 MCP → Blackboard Coordination

**Pattern**: MCP events integrated with blackboard system
```elixir
# MCP publishes coordination events
Phoenix.PubSub.broadcast(Prismatic.PubSub, "mcp:coordination", {:task_assigned, data})

# Blackboard subscribes to MCP events
Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:*")
Phoenix.PubSub.subscribe(Prismatic.PubSub, "blackboard:*")
```

## 3. Real-Time Message Routing Architecture

### 3.1 Message Flow Hierarchy

```
┌─────────────────┐
│   Client UI     │ ← LiveView Push Events
└─────────────────┘
         ↑
┌─────────────────┐
│ Phoenix PubSub  │ ← Main coordination layer
└─────────────────┘
    ↑         ↑
┌─────────┐ ┌─────────┐
│ Kernel  │ │ Agents  │ ← Specialized PubSub systems
│ PubSub  │ │ PubSub  │
└─────────┘ └─────────┘
         ↑
┌─────────────────┐
│ Storage Events  │ ← Redis pub/sub, ETS broadcasts
└─────────────────┘
```

### 3.2 Message Priority Classes

| Priority | Topics | Response Time | Examples |
|----------|--------|---------------|----------|
| **Critical** | `system:health`, `ops:incidents` | <100ms | System failures, security alerts |
| **High** | `agent:updates`, `kernel:operations` | <500ms | Agent task completion, operations |
| **Normal** | `analytics:*`, `osint:investigation:*` | <2s | Analytics updates, investigations |
| **Low** | `telemetry:*`, `metrics:*` | <5s | Performance metrics, background data |

### 3.3 Event Correlation Patterns

**Correlation ID Pattern:**
```elixir
event = %{
  type: :task_completed,
  correlation_id: "task_abc123",
  reply_to: "ops:operation:xyz789",
  data: result,
  timestamp: DateTime.utc_now()
}

Phoenix.PubSub.broadcast(Prismatic.PubSub, topic, {:coordinated_event, event})
```

## 4. JavaScript Client Integration Patterns

### 4.1 LiveView Hook Integration

**Chart Updates Pattern:**
```typescript
// Chart Hook
export const ChartHook: ChartHook = {
  mounted() {
    // Listen for real-time chart updates from PubSub
    this.handleEvent('chart_update', (payload) => {
      this.updateChart(payload.data, payload.options);
    });
  }
}
```

**Metrics Updates Pattern:**
```typescript
// Metrics Hook  
export const MetricsHook: MetricsHook = {
  mounted() {
    // Subscribe to metrics updates
    this.handleEvent('metrics_update', (payload: MetricsUpdatePayload) => {
      this.updateMetricsDisplay(payload);
    });
    
    // Request initial data
    this.pushEvent('request_metrics');
  }
}
```

### 4.2 Real-Time Dashboard Patterns

**Dashboard Hook Integration:**
```typescript
// Dashboard coordination
this.handleEvent('dashboard_update', (data) => {
  this.updateHealthIndicators(data.health);
  this.updateCharts(data.charts);
  this.updateAlerts(data.alerts);
});
```

## 5. Integration Points and Dependencies

### 5.1 PubSub System Dependencies

```mermaid
graph TD
    A[Prismatic.PubSub] --> B[Client LiveViews]
    A --> C[Real-time Dashboards]
    A --> D[System Monitoring]
    
    E[Prismatic.AgentPubSub] --> A
    E --> F[Agent Coordination]
    
    G[PrismaticKernel.PubSub] --> A
    G --> H[AI Platform Events]
    
    I[Prismatic.PubSub] --> A
    I --> J[Cross-Platform Events]
    I --> K[MCP Coordination]
    I --> L[Blackboard System]
```

### 5.2 Cross-Domain Event Flow

**Investigation Workflow:**
```
OSINT Investigation Started
├─ osint:investigation:{id} → Web UI updates
├─ agents:{agent_id} → Agent execution tracking  
├─ blackboard:frames → Knowledge integration
└─ analytics:* → Performance tracking
```

**Operations Workflow:**
```  
Operation Execution
├─ ops:operations → Operations dashboard
├─ kernel:operations → Kernel coordination
├─ agents:* → Multi-agent orchestration
└─ telemetry:* → Performance monitoring
```

## 6. Event Schemas and Message Patterns

### 6.1 Standard Event Schema

```elixir
%{
  type: :atom,                    # Event type
  data: %{},                     # Event payload
  correlation_id: "string",       # For event correlation
  reply_to: "topic",             # Response topic
  timestamp: %DateTime{},         # Event timestamp
  metadata: %{                   # Additional context
    source: "application",
    priority: :normal,
    ttl: 30_000
  }
}
```

### 6.2 Domain-Specific Schemas

**Agent Event Schema:**
```elixir
%{
  type: :task_completed,
  agent_id: "osint_specialist",
  task_id: "investigation_123",
  result: %{},
  performance: %{
    duration_ms: 1500,
    memory_mb: 45.2,
    success: true
  }
}
```

**MCP Event Schema:**
```elixir
%{
  type: :coordination_request,
  instance_id: "mcp_abc123",
  tool_name: "blackboard.query",
  parameters: %{},
  timeout_ms: 30_000
}
```

**Operations Event Schema:**
```elixir
%{
  type: :execution_updated,
  operation_id: "op_xyz789",
  status: :running,
  progress: 65.5,
  metrics: %{
    cpu_usage: 23.4,
    memory_mb: 128.5
  }
}
```

## 7. Performance and Monitoring Integration

### 7.1 Telemetry Integration

**Telemetry Events:**
```elixir
# Performance tracking
:telemetry.execute(
  [:prismatic, :pubsub, :broadcast],
  %{count: 1, duration: duration_ms},
  %{topic: topic, event_type: event_type}
)

# Health monitoring
:telemetry.execute(
  [:prismatic, :kernel, :health_check, :stop],
  measurements,
  %{component: component, status: status}
)
```

### 7.2 Metrics Collection Patterns

**System Metrics Broadcasting:**
```elixir
# Collect comprehensive metrics
metrics = %{
  system: collect_system_metrics(),
  applications: collect_app_metrics(),
  pubsub: collect_pubsub_metrics(),
  performance: collect_performance_metrics()
}

# Broadcast to monitoring dashboards
Phoenix.PubSub.broadcast(
  Prismatic.PubSub,
  "system:metrics",
  {:metrics_update, metrics}
)
```

## 8. Implementation Recommendations

### 8.1 Topic Naming Conventions

**Follow established patterns:**
```
{domain}:{resource}:{action}      # ops:operation:created
{domain}:{resource}:{id}          # agents:osint_specialist
{domain}:*                        # analytics:* (wildcard subscriptions)
```

### 8.2 Error Handling Patterns

**Graceful Degradation:**
```elixir
try do
  Phoenix.PubSub.subscribe(PrismaticKernel.PubSub, "kernel:health")
rescue
  _ ->
    # Fallback to main PubSub
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "kernel:health")
end
```

### 8.3 Resource Management

**Subscription Cleanup:**
```elixir
def terminate(_reason, socket) do
  # Clean up subscriptions
  Phoenix.PubSub.unsubscribe(Prismatic.PubSub, "topic")
  :ok
end
```

## 9. Security and Access Control

### 9.1 Topic-Level Security

**Restricted Topics:**
- `ops:black_ops:*` - Classified operations
- `kernel:emergency:*` - Emergency shutdown commands
- `admin:*` - Administrative functions

### 9.2 Message Validation

**Input Sanitization:**
```elixir
defp validate_topic(topic) when is_binary(topic) do
  if String.starts_with?(topic, "mcp:") do
    {:ok, topic}
  else
    {:error, "Invalid topic namespace"}
  end
end
```

## 10. Future Enhancement Opportunities

### 10.1 Message Persistence

- **Event Sourcing**: Store critical events for replay
- **Dead Letter Queue**: Handle failed message processing
- **Message Replay**: Recover from system failures

### 10.2 Cross-Cluster Coordination

- **Distributed PubSub**: Multi-node event coordination
- **Geographic Distribution**: Cross-region replication
- **Federation**: Inter-platform communication

### 10.3 Advanced Analytics

- **Event Stream Processing**: Real-time analytics
- **Machine Learning**: Pattern recognition in events
- **Predictive Scaling**: Auto-scaling based on event patterns

---

## Conclusion

The prismatic-platform's PubSub architecture represents a sophisticated, multi-layered coordination system enabling real-time collaboration across 26+ applications. With 150+ unique topics across 4 PubSub systems, the platform achieves:

- **Real-time Coordination**: Sub-second event propagation
- **Cross-Domain Integration**: Seamless inter-application communication  
- **Scalable Architecture**: Efficient message routing and filtering
- **Fault Tolerance**: Graceful degradation and fallback patterns
- **Performance Monitoring**: Comprehensive telemetry and analytics

This architecture provides a solid foundation for the platform's continued growth and evolution toward advanced AI-driven intelligence operations.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
