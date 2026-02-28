# ADR-028: Meilisearch Vector Memory Integration for Unified Semantic Search

**Status**: Proposed
**Date**: 2025-10-12
**Author**: Strategic Command + Tactical Command
**Operation ID**: vector_memoria_001

## Context

The Prismatic Platform requires unified vector memory infrastructure enabling semantic search, AI-powered recommendations, and intelligent retrieval across three critical domains:

1. **MCP (Model Context Protocol)** - Agent coordination, blackboard patterns, tool execution
2. **Societies** - Multi-agent collaboration, workflow orchestration, task delegation
3. **LLM Operations** - Chat history, prompt library, conversation context, memory management

### Current State Assessment

**Strong Foundation Identified**:
- ✅ Production-ready Meilisearch storage adapter (`apps/prismatic_storage_meilisearch/`)
- ✅ 262 existing Meilisearch references across codebase indicating mature integration
- ✅ OSINT integration demonstrating sub-50ms search latency in production
- ✅ LLM Bridge (`meilisearch_bridge.ex`) ready for activation
- ✅ RBAC system with hierarchical permissions and ETS-backed fast lookups
- ✅ MCP Blackboard system with 6 frames for agent coordination
- ✅ Societies runtime with orchestrator and decision engine
- ✅ LLM Memory Manager with planned vector tier (`vector: :meilisearch`)

**Critical Gap**:
- ❌ No integrated vector memory layer for semantic search
- ❌ No embedding generation infrastructure
- ❌ No cross-domain semantic retrieval capabilities

### Strategic Requirements

Based on comprehensive analysis of 262 existing Meilisearch integrations and domain readiness assessment:

1. **Semantic Search**: Enable natural language queries across all domains
2. **Memory Recall**: Intelligent context retrieval for LLM operations
3. **Agent Coordination**: Vector-based agent selection and task matching
4. **Knowledge Discovery**: Cross-domain artifact and decision search
5. **RBAC Enforcement**: Multi-tenant data isolation with security compliance

## Decision

Implement **Meilisearch + REST Embedder** hybrid approach for unified vector memory across all domains.

### Core Technology Stack

- **Search Engine**: Meilisearch 1.5+ (leverage existing infrastructure)
- **Vector Generation**: embeddings-generator (REST API, self-hosted)
- **Embedding Model**: text-embedding-3-small (384 dimensions, optimal cost/performance)
- **Integration Pattern**: Hybrid full-text + vector similarity search
- **Architecture**: GenStage-based indexing pipeline with real-time updates

### Alternative Approaches Considered and Rejected

#### Option A: Qdrant (Pure Vector Database)
**Rejected because**:
- Limited full-text search capabilities (typo tolerance, faceting)
- New dependency introducing operational complexity
- Loss of existing Meilisearch expertise and infrastructure
- Higher learning curve and migration risk

#### Option B: Elasticsearch/OpenSearch
**Rejected because**:
- Heavy resource requirements (8GB+ RAM minimum)
- Complex configuration and operational overhead
- Overkill for current scale requirements (~8GB total index size)
- Higher operational costs

#### Option C: Custom Vector Implementation
**Rejected because**:
- Development complexity and time investment
- Lack of production-tested search features
- Reinventing mature search infrastructure
- Higher technical risk and maintenance burden

### Implementation Architecture

#### 5-Index Configuration Strategy

**Index 1: `mcp_blackboard`** - MCP Agent Coordination Memory
```elixir
@searchable_attributes ["content", "frame", "type", "tags", "embedding"]
@filterable_attributes ["frame", "priority", "created_by", "timestamp", "org_id"]
@ranking_rules ["words", "typo", "proximity", "vector_similarity:desc", "priority:desc"]
```

**Index 2: `mcp_tools`** - Tool Discovery & Capability Matching
```elixir
@searchable_attributes ["name", "description", "examples", "embedding"]
@filterable_attributes ["category", "usage_count", "success_rate"]
```

**Index 3: `mcp_executions`** - Execution History & Pattern Analysis
```elixir
@searchable_attributes ["tool_name", "request", "response", "embedding"]
@filterable_attributes ["tool_name", "user_id", "org_id", "status", "timestamp"]
```

**Index 4: `societies`** - Society Collaboration Memory
```elixir
@searchable_attributes ["name", "description", "tasks.title", "artifacts.title", "embedding"]
@filterable_attributes ["tags", "created_by", "org_id", "status"]
```

**Index 5: `llm_memory`** - LLM Conversation & Context Memory
```elixir
@searchable_attributes ["content", "type", "tags", "embedding"]
@filterable_attributes ["user_id", "conversation_id", "provider", "model", "timestamp"]
```

#### Integration Patterns

**Real-Time Indexing Pipeline** (GenStage):
```
Document Created → PubSub Event → Embedding Generation → Meilisearch Index → Telemetry
```

**RBAC-Aware Search**:
```
User Query → Authorization Check → Embedding Generation → RBAC Filters → Vector Search → Result Filtering → Audit Log
```

**Memory Recall for LLM**:
```
LLM Request → Query Embedding → Multi-Index Search → Context Augmentation → Enhanced LLM Response
```

## Consequences

### Positive Outcomes

**Technical Benefits**:
- ✅ Unified semantic search across MCP, Societies, and LLM domains
- ✅ Leverage existing Meilisearch infrastructure (262 integration points)
- ✅ Production-proven search performance (sub-50ms latency from OSINT)
- ✅ Hybrid full-text + vector search capabilities
- ✅ Real-time indexing with backpressure handling via GenStage
- ✅ RBAC-aware search with multi-tenant data isolation
- ✅ Cost-effective approach (~$250-400/month operational)

**Business Benefits**:
- ✅ AI-powered agent recommendations and intelligent routing
- ✅ Contextual memory recall for enhanced LLM interactions
- ✅ Cross-domain knowledge discovery and artifact search
- ✅ Foundation for future AI capabilities and recommendations
- ✅ Improved user productivity through semantic search

**Operational Benefits**:
- ✅ Docker Compose deployment with health monitoring
- ✅ Comprehensive telemetry and metrics
- ✅ Graceful degradation patterns
- ✅ Rollback capabilities with feature flags

### Potential Risks and Mitigations

#### Risk 1: Embedding API Reliability (🟡 MEDIUM → 🟢 LOW)
**Mitigation**:
- Multi-tier caching (ETS + PostgreSQL + TTL)
- Circuit breaker pattern with fallback to full-text search
- Self-hosted embeddings-generator option
- Batch processing with retry logic

#### Risk 2: Vector Search Performance (🟡 MEDIUM → 🟡 LOW-MEDIUM)
**Mitigation**:
- Candidate set reduction via Meilisearch pre-filtering
- Approximate Nearest Neighbors (ANN) algorithms
- Query result caching for popular searches
- Future migration path to native vector search (Meilisearch v1.6+)

#### Risk 3: RBAC Performance Overhead (🟡 MEDIUM → 🟢 LOW)
**Mitigation**:
- ETS-backed RBAC cache (already implemented)
- Compile-time filter generation
- Permission caching with 5-minute TTL
- Async audit logging (non-blocking)

#### Risk 4: Data Leakage via Search (🔴 HIGH → 🟡 MEDIUM)
**Mitigation**:
- Defense in depth (4-layer security model)
- Mandatory RBAC tests with negative test cases
- Regular security audits and penetration testing
- Comprehensive audit logging with anomaly detection

#### Risk 5: Operational Complexity (🟡 MEDIUM → 🟡 LOW-MEDIUM)
**Mitigation**:
- Docker Compose with health checks
- Comprehensive monitoring and alerting
- Runbook documentation with escalation procedures
- Graceful degradation when components fail

#### Risk 6: Cost Escalation (🟡 MEDIUM → 🟢 LOW)
**Mitigation**:
- Aggressive caching (70-80% hit rate target)
- Cost monitoring with budget alerts
- Hard spending limits with circuit breaker
- Local embedding alternatives for cost optimization

### Performance Requirements and Targets

| Metric | Target | Monitoring |
|--------|--------|------------|
| Search latency (p50) | <30ms | Telemetry |
| Search latency (p95) | <100ms | Telemetry |
| Search latency (p99) | <200ms | Telemetry |
| Indexing latency | <500ms | PubSub → Searchable |
| Throughput | 1000 qps | Load testing |
| Cache hit rate | >70% | Embeddings cache |
| Test coverage | ≥85% | mix test --cover |
| Uptime | 99.9% | Health monitoring |

## Implementation Plan

### Phase 1: Foundation (Weeks 1-2) 🏗️
- Deploy embeddings-generator service
- Configure 5 Meilisearch indexes
- Implement basic search service with RBAC
- Create embedding generation pipeline

### Phase 2: MCP Integration (Weeks 3-4) 🤝
- Integrate MCP Blackboard indexing
- Implement tool registry search
- Add execution history indexing
- Deploy vector search functionality

### Phase 3: Societies Integration (Weeks 5-6) 🎭
- Index society workflows and decisions
- Implement artifact discovery
- Add cross-domain search capabilities
- Deploy faceted search features

### Phase 4: LLM Memory Integration (Weeks 7-8) 🧠
- Integrate conversation indexing
- Implement memory recall API
- Add prompt library search
- Optimize context retrieval performance

### Phase 5: Production Readiness (Weeks 9-10) 🚀
- Performance optimization and tuning
- Security audit and penetration testing
- Comprehensive monitoring setup
- Production deployment and rollout

## Implementation Details

### Module Structure

**Core Modules** (NEW):
```
apps/prismatic/lib/prismatic/
├── embeddings/
│   ├── client.ex              # REST API client
│   ├── cache.ex               # ETS-based caching
│   └── batch.ex               # Batch processing utilities
├── search/
│   ├── service.ex             # Main RBAC-aware search interface
│   ├── vector_adapter.ex      # Vector search implementation
│   ├── indexing.ex            # GenStage indexing pipeline
│   └── indexes/               # Index configuration modules
│       ├── mcp_blackboard.ex
│       ├── mcp_tools.ex
│       ├── mcp_executions.ex
│       ├── societies.ex
│       └── llm_memory.ex
```

**Enhanced Modules**:
- `PrismaticCore.Auth.RBAC` - Add index-level permissions
- `Prismatic.MCP.Blackboard` - Add search integration hooks
- `Prismatic.Societies.Orchestrator` - Add indexing triggers
- `PrismaticWeb.LLM.MemoryManager` - Add vector tier integration

### Configuration

**Runtime Configuration** (`config/runtime.exs`):
```elixir
config :prismatic, Prismatic.Search.Meili,
  host: System.get_env("MEILI_HOST") || "http://localhost:7700",
  api_key: System.get_env("MEILI_MASTER_KEY"),
  rest_embedder_url: System.get_env("MEILI_REST_EMBEDDER_URL") || "http://localhost:8080",
  embedding_dim: String.to_integer(System.get_env("EMBEDDING_DIM") || "384"),
  enabled: System.get_env("MEILI_MEMORY_ENABLED") == "true",
  rate_limits: %{
    embedder_qps: 100,
    meili_write_qps: 1000
  }
```

### Quality Gates

**Phase Completion Criteria**:
- ✅ All unit tests passing (≥90% coverage)
- ✅ Integration tests passing (≥85% coverage)
- ✅ Performance benchmarks met
- ✅ Security review passed
- ✅ RBAC enforcement validated

**Production Readiness Gates**:
- ✅ Load testing passed (1000+ concurrent users)
- ✅ Security audit completed
- ✅ Monitoring and alerting operational
- ✅ Rollback procedures tested
- ✅ Documentation complete

## Success Metrics

### Technical Success Criteria
- ✅ 5 vector memory indexes operational
- ✅ Embedding generation ≥1000 embeddings/sec
- ✅ Vector search latency ≤50ms (p99)
- ✅ System throughput ≥10,000 queries/sec
- ✅ Zero critical security incidents

### Business Success Criteria
- ✅ User adoption ≥60% within 4 weeks
- ✅ Search relevance improvement (satisfaction surveys)
- ✅ Embedding API costs within budget (≤$500/month)
- ✅ Cross-domain knowledge discovery usage

### Operational Success Criteria
- ✅ System uptime ≥99.9%
- ✅ Mean time to resolution (MTTR) ≤30 minutes
- ✅ Zero data loss incidents
- ✅ Comprehensive operational documentation

## Rollback Strategy

### Emergency Rollback Triggers
- Critical performance degradation (p99 latency >500ms)
- Security vulnerability (critical/high severity)
- Data corruption detected
- System availability <99%

### Rollback Procedure
1. **Immediate** (0-5 min): Disable vector memory feature flags
2. **Short-term** (5-15 min): Route traffic to fallback search
3. **Recovery** (15-30 min): Restore from backups if needed
4. **Resolution** (30-60 min): Deploy previous stable version

## Monitoring and Alerting

### Critical Alerts (Immediate Response)
- Vector search latency p99 >500ms
- Embedding API error rate >5%
- Meilisearch node down
- Data corruption detected

### Performance Monitoring
- Search latency percentiles (p50, p95, p99)
- Embedding generation throughput
- Index update latency
- Cache hit rates

### Business Metrics
- Vector memory usage per user/society
- Search query volume and patterns
- Embedding API costs
- User engagement with semantic search

## Compliance and Security

### RBAC Enforcement
- Multi-tenant data isolation (per-organization)
- Hierarchical permission inheritance
- Document-level access control
- Comprehensive audit logging

### Data Privacy
- PII detection and redaction
- Retention policies with TTL
- GDPR compliance measures
- Data export/deletion capabilities

### Security Testing
- Mandatory RBAC negative test cases
- Penetration testing requirements
- Vulnerability scanning (quarterly)
- Security audit before production

---

**Strategic Assessment**: This ADR represents a **transformational capability** for the Prismatic Platform, enabling semantic search, intelligent memory, and AI-powered operations across all domains while leveraging existing infrastructure to minimize risk and accelerate delivery.

**Recommendation**: ✅ **APPROVED FOR IMPLEMENTATION**

---

*This ADR was collaboratively generated by Strategic Command (intelligence analysis) and Tactical Command (implementation planning) following comprehensive system analysis and risk assessment.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
