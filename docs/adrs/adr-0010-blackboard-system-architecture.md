# ADR-0010: Blackboard System Architecture

**Date:** 2024-12-19  
**Status:** Accepted  
**Authors:** Tomáš Korčák  
**Reviewers:** Prismatic Core Team  
**Supersedes:** N/A  
**Superseded by:** N/A

## Metadata

**Tags:** [architecture, communication, multi-agent, backbone, core]  
**Related Versions:** [0.2.0, 0.2.1, 0.2.2]  
**Changelog Impact:** high  
**User Groups Affected:** [developers, agents, system-architects]  
**Integration Points:** [agents, societies, cognitive-architecture, pubsub]

## Summary

This ADR defines the **Blackboard System Architecture** for the Sig multi-agent framework. The blackboard serves as the **communication backbone** enabling distributed, fault-tolerant information sharing between AI agents, human operators, and system components through a shared knowledge space with predictable addressing, persistent storage, and event-driven coordination.

## Context

### Problem Statement

Multi-agent systems require a reliable, scalable communication substrate that enables:

- **Coordination**: Agents must share state and coordinate activities
- **Knowledge Persistence**: Critical information must survive process restarts
- **Event Distribution**: Changes must propagate to interested subscribers
- **Access Control**: Sensitive agent states require fine-grained permissions
- **Extensibility**: The system must evolve from single-node to distributed clusters

Without a unified blackboard architecture, agents resort to ad-hoc communication patterns, state becomes fragmented across processes, and multi-agent scenarios (societies, negotiation, crisis simulations) cannot scale effectively.

### Current State

The Sig project implements a comprehensive blackboard system with:

- Behavior contracts and protocol definitions in `lib/blackboard/`
- ETS and Mnesia storage backends
- Phoenix PubSub integration for event distribution
- Hierarchical addressing scheme (`/blackboards/{id}/messages/{id}`)
- Envelope-based message wrapping with metadata

### Requirements

- **Performance**: Sub-10ms publish/subscribe latency under normal load
- **Reliability**: Self-healing under OTP supervision with 99.9% availability
- **Scalability**: Evolution from single-node to distributed multi-node clusters
- **Persistence**: Support for ephemeral (ETS), semi-persistent (Mnesia), and cached layers
- **Integration**: Seamless agent interaction through standardized protocols
- **Observability**: Comprehensive telemetry and replay integration

## Decision

### Chosen Solution

Implement a **layered blackboard architecture** built on Elixir/OTP primitives with the following design:

#### Core Architecture Components

1. **Blackboard Behavior Contract** (`Blackboard`)
   - Defines standard CRUD operations for blackboard instances
   - Ensures deterministic ID handling and envelope wrapping
   - Mandates PubSub event broadcasting for all mutations

2. **Core Orchestration Layer** (`Blackboard.Core`)
   - Manages adapter composition and dependency injection
   - Coordinates WAL → Storage → Bus sequencing
   - Provides lifecycle management and hydration hooks

3. **Protocol System**
   - `Blackboard.Identifiable`: Predictable ID generation and validation
   - `Blackboard.Encodable`: Canonical serialization contracts
   - `Blackboard.Projectable`: GraphQL/REST API projection
   - `Blackboard.Searchable`: Indexing and query optimization
   - `Blackboard.Renderable`: UI and debug visualization
   - `Blackboard.Policy`: Fine-grained access control

4. **Storage Backends**
   - **ETS**: High-performance in-memory storage for ephemeral data
   - **Mnesia**: Distributed, fault-tolerant persistent storage
   - **Nebulex**: Distributed caching layer for performance optimization

5. **Event Distribution**
   - **Phoenix PubSub**: Local and distributed event broadcasting
   - **Write-Ahead Log (WAL)**: Durability guarantees before dispatch
   - **Sink Connectors**: External system integration (Meilisearch, KuzuDB)

#### Addressing Scheme

The blackboard uses hierarchical addressing:

```
/blackboards/{BLACKBOARD_ID}/messages/{MESSAGE_ID}
```

This enables:

- Predictable CRUD operations and GraphQL API endpoints
- Hierarchical access control and subscription patterns
- Clear namespace isolation between blackboard instances

#### Message Envelope Structure

All blackboard entries are wrapped in `Blackboard.Envelope`:

```elixir
%Blackboard.Envelope{
  id: message_id,
  blackboard_id: blackboard_id,
  meta: %{
    schema: "agent_state",
    version: "1.0",
    revision: 1,
    created_at: DateTime.utc_now(),
    updated_at: DateTime.utc_now()
  },
  value: actual_payload
}
```

### Implementation Phases

#### Phase 1: Foundation (Completed)

- ✅ Core behavior contracts and protocols defined
- ✅ ETS-based in-memory storage implementation
- ✅ Basic PubSub event distribution
- ✅ Envelope-based message wrapping

#### Phase 2: Enhanced Persistence (Current)

- 🔄 Mnesia integration for durable storage
- 🔄 WAL implementation for consistency guarantees
- 🔄 Advanced subscription pattern matching
- 🔄 Policy-based access control framework

#### Phase 3: Distributed Coordination (Planned)

- ⏳ Multi-node clustering support
- ⏳ Distributed consensus mechanisms
- ⏳ Advanced query DSL implementation
- ⏳ Cross-node replication strategies

#### Phase 4: Advanced Integration (Future)

- ⏳ LiveView visualization dashboard
- ⏳ Meilisearch semantic indexing
- ⏳ KuzuDB graph query integration
- ⏳ Replay system integration for scenario export

## Architecture Details

### Supervision Tree Structure

```
Sig.Application
├── Blackboard.Supervisor
│   ├── Blackboard.Registry
│   ├── Blackboard.PubSub
│   └── DynamicSupervisor (per blackboard instance)
│       ├── Blackboard.Core.Server
│       ├── Blackboard.Wal.Server
│       ├── Blackboard.Storage.Server
│       └── Blackboard.Sink.Supervisor
└── Phoenix.PubSub (shared)
```

### Data Flow Patterns

1. **Write Path**: Client → Core → WAL → Storage → PubSub → Sinks
2. **Read Path**: Client → Core → Storage (with optional cache layer)
3. **Subscription Path**: Client → PubSub → Pattern Matching → Delivery

### Integration Points

#### Agent Integration

Agents interact with blackboards through standardized behaviors:

```elixir
defmodule MyAgent do
  @behaviour Sig.Agent

  def handle_blackboard_event(%{type: :message_created, payload: envelope}, state) do
    # Process blackboard change
    {:noreply, updated_state}
  end
end
```

#### Society Coordination

Multi-agent societies use blackboards for:

- Shared planning and coordination state
- Negotiation protocol message exchange
- Collective decision-making records
- Performance metrics and health monitoring

#### External System Integration

Blackboard events automatically propagate to:

- **Meilisearch**: Full-text search indexing of message content
- **KuzuDB**: Graph relationship analysis and querying
- **Replay System**: Scenario recording and playback capabilities

## Alternatives Considered

### Alternative 1: Pure Phoenix PubSub

- **Pros**: Minimal complexity, excellent performance
- **Cons**: No persistence, limited query capabilities, no access control
- **Rejected**: Insufficient for knowledge sharing and coordination requirements

### Alternative 2: Database-Centric (PostgreSQL)

- **Pros**: Strong consistency, mature query capabilities, well-understood
- **Cons**: High latency, complex clustering, over-engineered for agent coordination
- **Rejected**: Performance characteristics incompatible with real-time agent needs

### Alternative 3: External Message Brokers (RabbitMQ, Kafka)

- **Pros**: Battle-tested, excellent throughput, mature ecosystem
- **Cons**: Operational complexity, language barriers, deployment overhead
- **Rejected**: Adds infrastructure complexity without significant benefits over OTP

### Alternative 4: Actor Framework Integration (Horde, Swarm)

- **Pros**: Built-in clustering, actor discovery, location transparency
- **Cons**: Additional dependencies, learning curve, less control over semantics
- **Rejected**: Conflicts with OTP-first philosophy and adds unnecessary abstraction

## Consequences

### Positive Outcomes

- **Unified Communication**: Single substrate for all agent coordination
- **Fault Tolerance**: OTP supervision ensures system resilience
- **Scalability**: Clean evolution path from single-node to distributed
- **Extensibility**: Protocol-based design enables new storage backends and integrations
- **Observability**: Comprehensive telemetry and debugging capabilities
- **Developer Experience**: Rich @moduledoc and behavior contracts for LLM agents

### Negative Consequences

- **Complexity**: Additional abstraction layer over native OTP mechanisms
- **Performance Overhead**: Envelope wrapping and protocol dispatch costs
- **Distributed Challenges**: Consensus and consistency management in multi-node setups
- **Learning Curve**: Developers must understand blackboard patterns and protocols

### Risk Mitigation Strategies

- **Complexity**: Comprehensive documentation and example implementations
- **Performance**: Benchmarking and optimization in critical paths
- **Distributed Issues**: Phased rollout with extensive property-based testing
- **Learning Curve**: Interactive tutorials and agent-powered development tools

## Success Metrics

### Technical Metrics

- **Latency**: <10ms for 95th percentile publish/subscribe operations
- **Throughput**: >1000 messages/second sustained under normal load
- **Availability**: 99.9% uptime with graceful degradation patterns
- **Memory Usage**: <50MB baseline per blackboard instance
- **Recovery Time**: <30 seconds for full system restart and hydration

### Business Metrics

- **Development Velocity**: 50% reduction in inter-agent communication boilerplate
- **System Reliability**: 90% reduction in coordination-related bugs
- **Debugging Efficiency**: 75% faster incident resolution through centralized logging
- **Feature Development**: 3x faster implementation of multi-agent scenarios

### Operational Metrics

- **MTTR**: <5 minutes for blackboard-related incidents
- **False Alert Rate**: <5% for monitoring and alerting systems
- **Documentation Coverage**: 100% of public APIs with executable examples
- **Test Coverage**: >95% line coverage with property-based validation

## Implementation Guidelines

### For Developers

1. **Always use behavior contracts**: Implement `Blackboard` behavior for custom backends
2. **Leverage protocols**: Use `Blackboard.Encodable`, `Identifiable`, etc. for type safety
3. **Follow envelope patterns**: Wrap all data in `Blackboard.Envelope` structures
4. **Emit telemetry events**: Use standardized telemetry for observability
5. **Write property-based tests**: Validate encoding roundtrips and idempotence

### For Agents (LLM Integration)

1. **Subscribe to relevant patterns**: Use pattern matching for efficient event filtering
2. **Respect access policies**: Always check permissions before blackboard operations
3. **Handle failures gracefully**: Implement retry logic and circuit breakers
4. **Maintain envelope integrity**: Preserve metadata when forwarding messages
5. **Use structured logging**: Include blackboard_id and message_id in log contexts

### For System Architects

1. **Plan blackboard topology**: Design hierarchical addressing schemes upfront
2. **Consider access patterns**: Optimize storage backends for read/write ratios
3. **Design for failure**: Implement graceful degradation and recovery strategies
4. **Monitor resource usage**: Track memory, CPU, and network utilization
5. **Validate distributed scenarios**: Test multi-node coordination extensively

## Risks and Assumptions

### Technical Assumptions

- **OTP Stability**: BEAM/OTP remains stable and performant for the use case
- **Phoenix PubSub Reliability**: PubSub continues to provide reliable message delivery
- **Mnesia Scalability**: Mnesia can handle the anticipated cluster size and throughput
- **Network Partitions**: Distributed deployments can handle temporary network issues

### Business Assumptions

- **Development Resources**: Sufficient engineering capacity for phased implementation
- **Operational Expertise**: Team can manage distributed system complexity
- **Performance Requirements**: Current latency and throughput targets remain valid
- **Integration Stability**: External systems (Meilisearch, KuzuDB) remain compatible

### Risk Assessment

#### High Impact Risks

1. **Distributed Consistency Failures**
   - _Probability_: Medium
   - _Mitigation_: Extensive property-based testing, gradual rollout, fallback mechanisms

2. **Performance Degradation Under Load**
   - _Probability_: Medium
   - _Mitigation_: Comprehensive benchmarking, load testing, performance monitoring

#### Medium Impact Risks

3. **Protocol Evolution Compatibility**
   - _Probability_: Low
   - _Mitigation_: Version-aware protocol design, backward compatibility testing

4. **External Integration Failures**
   - _Probability_: Medium
   - _Mitigation_: Circuit breakers, retry policies, graceful degradation

## Monitoring and Observability

### Key Performance Indicators

- Message throughput (messages/second)
- Operation latency (publish, subscribe, query)
- Memory usage per blackboard instance
- Network bandwidth utilization (distributed mode)
- Error rates and failure patterns

### Telemetry Events

```elixir
[:blackboard, :operation, :start | :stop] # CRUD operations
[:blackboard, :subscription, :created | :matched] # Subscription lifecycle
[:blackboard, :storage, :read | :write] # Storage backend operations
[:blackboard, :wal, :append | :replay] # WAL operations
[:blackboard, :sink, :relay | :error] # External system integration
```

### Health Checks

- Blackboard instance responsiveness
- Storage backend connectivity
- PubSub message delivery success rates
- WAL integrity and replay capabilities
- External sink connectivity and throughput

## Future Evolution

### Planned Enhancements

- **Semantic Indexing**: AI-powered content classification and retrieval
- **Graph Reasoning**: Relationship analysis and inference capabilities
- **Temporal Queries**: Time-based message filtering and aggregation
- **Multi-Tenancy**: Isolated blackboard spaces with resource quotas
- **Edge Deployment**: Support for IoT and edge computing scenarios

### Research Areas

- **Federated Learning**: Blackboard-mediated model sharing and updates
- **Swarm Intelligence**: Collective behavior emergence through blackboard coordination
- **Causal Consistency**: Advanced consistency models for distributed coordination
- **Quantum Communication**: Exploration of quantum-safe cryptographic protocols

## Related Documentation

### Core ADRs

- [ADR-0001: Core System Instructions](adr-0001-core-system-instructions.md) - Foundational constraints and principles
- [ADR-0002: Project Instructions & Workflow](adr-0002-project-instructions-and-workflow.md) - Alpine-climbing methodology
- [ADR-0003: Traits vs Modalities](adr-0003-traits-vs-modalities.md) - Cognitive state representation
- [ADR-0004: Replay & Scoring Engine](adr-0004-replay-and-scoring-engine.md) - Event sourcing integration
- [ADR-0005: LLM Client Architecture](adr-0005-llm-client-architecture.md) - Agent communication patterns

### Implementation Documentation

- [Blackboard System README](../../lib/blackboard/README.md) - Technical implementation details
- [Agent System Documentation](../../lib/sig/agents/README.md) - Agent-blackboard integration patterns
- [Phoenix PubSub Integration](../../lib/sig_web/README.md) - Web layer event distribution

### Development Resources

- [AGENTS.md](../../AGENTS.md) - Agent development guidelines and blackboard usage
- [PLAN.md](../../PLAN.md) - Current development priorities and coordination
- [TOOLING_SUMMARY.md](../../TOOLING_SUMMARY.md) - Development and debugging tools

## Conclusion

The Blackboard System Architecture establishes a robust, scalable foundation for multi-agent communication in the Sig framework. By leveraging Elixir/OTP patterns, protocol-based design, and comprehensive observability, the system provides a reliable substrate for complex agent coordination scenarios while maintaining the flexibility to evolve with changing requirements.

The phased implementation approach ensures manageable complexity growth while delivering immediate value through basic coordination capabilities. The extensive protocol system and behavior contracts enable both human developers and LLM agents to effectively utilize and extend the blackboard system.

This architecture supports the project's vision of sophisticated multi-agent systems while maintaining the core principles of reproducibility, fault tolerance, and developer experience that guide the Sig project.

---

**Last Updated:** December 19, 2024  
**Next Review:** March 2025  
**Version:** 1.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
