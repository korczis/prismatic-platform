# Legacy MCP Tools - Complete Reference

**Version**: 2.0.0  
**Status**: Production Ready (Gateway Infrastructure)  
**Coverage**: Blackboard, Epistemic, SEADF, Reload, and Coordination Tools  

---

## Overview

Legacy MCP tools provide advanced coordination, infrastructure management, and distributed computing capabilities. These tools are production-grade and have been powering multi-instance coordination for the Prismatic Platform ecosystem.

**Key Categories**:
- 🧠 **Blackboard Tools** - Shared memory coordination and state management
- 🔬 **Epistemic Tools** - Knowledge graph operations and reasoning
- 🔄 **SEADF Tools** - Self-Evolving Autonomous Development Framework
- ⚡ **Reload Tools** - Hot reloading and system refresh capabilities
- 🤝 **Coordination Tools** - Multi-instance coordination and synchronization

**Architecture**: Built on robust ETS-based storage, Phoenix PubSub coordination, and proven OTP patterns.

---

## Blackboard Tools (12 tools)

The Blackboard system provides shared memory coordination between multiple Claude Code instances and agents, enabling sophisticated state sharing and coordination patterns.

### Core Concepts

- **Frames** - Named containers for related data (e.g., "session", "investigation", "coordination")
- **Keys** - Unique identifiers within frames
- **Values** - Any JSON-serializable data with metadata
- **TTL** - Time-to-live for automatic cleanup
- **Audit Trail** - Complete history of changes with attribution

### Tool List

| Tool | Purpose | Mutating |
|------|---------|----------|
| `blackboard_put` | Store value in frame | Yes |
| `blackboard_get` | Retrieve value from frame | No |
| `blackboard_query` | Query frame with filters | No |
| `blackboard_delete` | Remove value from frame | Yes |
| `blackboard_list_frames` | List all active frames | No |
| `blackboard_frame_stats` | Get frame statistics | No |
| `blackboard_clear_frame` | Clear entire frame | Yes |
| `blackboard_subscribe` | Subscribe to frame changes | No |
| `blackboard_unsubscribe` | Unsubscribe from changes | No |
| `blackboard_history` | Get change history | No |
| `blackboard_export` | Export frame data | No |
| `blackboard_import` | Import frame data | Yes |

### blackboard_put

Store value in frame with metadata and optional TTL.

**Parameters**:
```json
{
  "frame": "string (required)",
  "key": "string (required)", 
  "value": "any (required)",
  "ttl_seconds": "integer (optional)",
  "metadata": "object (optional)",
  "merge_strategy": "string (optional): replace|merge|append"
}
```

**Example**:
```bash
# Store investigation findings
mcp call blackboard_put '{
  "frame": "investigation_cez_REDACTED",
  "key": "financial_analysis",
  "value": {
    "transaction_amount": "EUR 846.5M",
    "closing_date": "2024-08-29",
    "ownership_percentage": 55.21,
    "regulatory_approval": "cleared",
    "confidence_score": 0.92
  },
  "metadata": {
    "source": "czech_osint_specialist",
    "validation_status": "verified",
    "last_updated": "2026-05-23T15:30:00Z"
  },
  "ttl_seconds": 86400
}'
```

**Response**:
```json
{
  "status": "success",
  "frame": "investigation_cez_REDACTED",
  "key": "financial_analysis",
  "previous_value": null,
  "operation": "create",
  "expires_at": "2026-05-24T15:30:00Z",
  "metadata": {
    "created_by": "claude_instance_1",
    "created_at": "2026-05-23T15:30:00Z",
    "version": 1
  }
}
```

### blackboard_query

Query frame with filters, sorting, and pagination.

**Parameters**:
```json
{
  "frame": "string (required)",
  "filter": "object (optional)",
  "sort_by": "string (optional): created_at|updated_at|key|value",
  "sort_order": "string (optional): asc|desc",
  "limit": "integer (optional)",
  "offset": "integer (optional)"
}
```

**Example**:
```bash
# Find high-confidence findings
mcp call blackboard_query '{
  "frame": "investigation_cez_REDACTED",
  "filter": {
    "value.confidence_score": {"$gte": 0.8},
    "metadata.validation_status": "verified"
  },
  "sort_by": "value.confidence_score",
  "sort_order": "desc",
  "limit": 10
}'
```

**Response**:
```json
{
  "frame": "investigation_cez_REDACTED",
  "results": [
    {
      "key": "financial_analysis",
      "value": {
        "transaction_amount": "EUR 846.5M",
        "confidence_score": 0.92
      },
      "metadata": {
        "created_by": "czech_osint_specialist",
        "validation_status": "verified"
      },
      "created_at": "2026-05-23T15:30:00Z"
    }
  ],
  "total": 1,
  "has_more": false
}
```

### blackboard_frame_stats

Get comprehensive frame statistics and health.

**Parameters**:
```json
{
  "frame": "string (required)",
  "include_size_breakdown": "boolean (optional)"
}
```

**Example**:
```bash
mcp call blackboard_frame_stats '{
  "frame": "investigation_cez_REDACTED",
  "include_size_breakdown": true
}'
```

**Response**:
```json
{
  "frame": "investigation_cez_REDACTED",
  "stats": {
    "total_entries": 47,
    "total_size_bytes": 125840,
    "avg_entry_size": 2677,
    "created_at": "2026-05-23T14:15:00Z",
    "last_activity": "2026-05-23T15:35:00Z",
    "active_subscribers": 3,
    "entries_with_ttl": 12,
    "expired_entries": 2
  },
  "size_breakdown": {
    "metadata": 15420,
    "values": 98230,
    "indices": 12190
  },
  "top_contributors": [
    {"user_id": "czech_osint_specialist", "entries": 23},
    {"user_id": "financial_analyst", "entries": 15}
  ]
}
```

---

## Epistemic Tools (5 tools)

Epistemic tools provide knowledge graph operations, logical reasoning, and truth maintenance capabilities for complex analysis scenarios.

### Core Concepts

- **Assertions** - Knowledge statements with evidence and confidence
- **Retractions** - Removal of knowledge with audit trail
- **Queries** - Logical queries against the knowledge base
- **Reasoning** - Inference and deduction operations
- **Explanations** - Justification for conclusions

### Tool List

| Tool | Purpose | Mutating |
|------|---------|----------|
| `epistemic_assert` | Assert knowledge statement | Yes |
| `epistemic_query` | Query knowledge graph | No |
| `epistemic_retract` | Retract knowledge | Yes |
| `epistemic_reason` | Apply reasoning rules | No |
| `epistemic_explain` | Generate explanations | No |

### epistemic_assert

Assert knowledge statement with evidence and confidence.

**Parameters**:
```json
{
  "subject": "string (required)",
  "predicate": "string (required)",
  "object": "any (required)",
  "confidence": "number (required): 0.0-1.0",
  "evidence": "array (optional)",
  "source": "string (optional)",
  "namespace": "string (optional)"
}
```

**Example**:
```bash
# Assert ownership relationship
mcp call epistemic_assert '{
  "subject": "ČEZ_a.s.",
  "predicate": "owns_percentage",
  "object": {"entity": "REDACTED_s.r.o.", "percentage": 55.21},
  "confidence": 0.95,
  "evidence": [
    {"type": "regulatory_filing", "id": "M.11538", "date": "2024-08-29"},
    {"type": "press_release", "source": "ČEZ", "date": "2024-08-30"},
    {"type": "market_analysis", "source": "czech_business_intel", "confidence": 0.92}
  ],
  "source": "czech_ma_specialist",
  "namespace": "cez_REDACTED_acquisition"
}'
```

### epistemic_query

Query knowledge graph with logical expressions.

**Parameters**:
```json
{
  "query": "string (required)",
  "namespace": "string (optional)",
  "min_confidence": "number (optional)",
  "max_results": "integer (optional)",
  "include_reasoning": "boolean (optional)"
}
```

**Example**:
```bash
# Query ownership relationships
mcp call epistemic_query '{
  "query": "(?subject owns_percentage ?object) AND (?object.percentage > 50)",
  "namespace": "cez_REDACTED_acquisition",
  "min_confidence": 0.8,
  "include_reasoning": true
}'
```

**Response**:
```json
{
  "query": "(?subject owns_percentage ?object) AND (?object.percentage > 50)",
  "results": [
    {
      "bindings": {
        "subject": "ČEZ_a.s.",
        "object": {"entity": "REDACTED_s.r.o.", "percentage": 55.21}
      },
      "confidence": 0.95,
      "evidence_count": 3,
      "reasoning_chain": [
        "regulatory_filing_M.11538",
        "market_consensus_analysis",
        "cross_validation_successful"
      ]
    }
  ],
  "total": 1,
  "execution_time_ms": 45
}
```

### epistemic_reason

Apply reasoning rules to derive new knowledge.

**Parameters**:
```json
{
  "rules": "array (required)",
  "namespace": "string (optional)",
  "max_depth": "integer (optional)",
  "confidence_threshold": "number (optional)"
}
```

**Example**:
```bash
# Apply ownership control reasoning
mcp call epistemic_reason '{
  "rules": [
    {
      "name": "majority_control",
      "if": "(?company owns_percentage ?target) AND (?target.percentage > 50)",
      "then": "(?company controls ?target.entity)",
      "confidence_multiplier": 0.9
    }
  ],
  "namespace": "cez_REDACTED_acquisition",
  "max_depth": 3
}'
```

---

## SEADF Tools (8 tools)

Self-Evolving Autonomous Development Framework tools provide systematic improvement capabilities and autonomous platform evolution.

### Core Concepts

- **Evolution Cycles** - Systematic improvement iterations
- **Healing Operations** - Automatic fault detection and correction
- **Scanning** - Proactive improvement identification
- **Status Monitoring** - Framework health and progress tracking

### Tool List

| Tool | Purpose | Mutating |
|------|---------|----------|
| `seadf_status` | Get framework status and metrics | No |
| `seadf_evolve` | Trigger evolution cycle | Yes |
| `seadf_heal` | Execute healing operations | Yes |
| `seadf_scan` | Scan for improvement opportunities | No |
| `seadf_report` | Generate comprehensive report | No |
| `seadf_configure` | Update framework configuration | Yes |
| `seadf_history` | Get evolution history | No |
| `seadf_predict` | Predict evolution outcomes | No |

### seadf_status

Get comprehensive framework status and health metrics.

**Parameters**:
```json
{
  "include_metrics": "boolean (optional)",
  "include_predictions": "boolean (optional)",
  "time_window_hours": "integer (optional)"
}
```

**Example**:
```bash
mcp call seadf_status '{
  "include_metrics": true,
  "include_predictions": true,
  "time_window_hours": 24
}'
```

**Response**:
```json
{
  "framework_status": "active",
  "version": "2.1.0",
  "uptime_hours": 168,
  "last_evolution": "2026-05-23T10:30:00Z",
  "next_evolution": "2026-05-23T18:30:00Z",
  "health_score": 0.87,
  "active_subsystems": [
    "autonomous_improvement",
    "quality_monitoring", 
    "performance_optimization",
    "security_hardening"
  ],
  "metrics": {
    "evolution_cycles_completed": 47,
    "issues_resolved": 312,
    "improvements_implemented": 156,
    "average_cycle_time_hours": 8.2,
    "success_rate": 0.94
  },
  "predictions": {
    "next_cycle_confidence": 0.89,
    "estimated_improvements": 12,
    "risk_level": "low"
  }
}
```

### seadf_evolve

Trigger controlled evolution cycle with monitoring.

**Parameters**:
```json
{
  "scope": "string (required): full|targeted|emergency",
  "focus_areas": "array (optional)",
  "max_duration_hours": "integer (optional)",
  "dry_run": "boolean (optional)",
  "notification_webhook": "string (optional)"
}
```

**Example**:
```bash
# Trigger targeted evolution for performance
mcp call seadf_evolve '{
  "scope": "targeted",
  "focus_areas": ["performance", "memory_optimization"],
  "max_duration_hours": 4,
  "dry_run": false
}'
```

**Response**:
```json
{
  "evolution_id": "evol_2026-05-23_15-36-00",
  "status": "initiated",
  "scope": "targeted",
  "estimated_duration_hours": 3.5,
  "focus_areas": ["performance", "memory_optimization"],
  "scheduled_phases": [
    {
      "phase": "analysis",
      "estimated_duration_minutes": 45,
      "status": "pending"
    },
    {
      "phase": "implementation", 
      "estimated_duration_minutes": 150,
      "status": "pending"
    },
    {
      "phase": "validation",
      "estimated_duration_minutes": 60,
      "status": "pending"
    }
  ],
  "monitoring_url": "/admin/seadf/evol_2026-05-23_15-36-00"
}
```

---

## Reload Tools (5 tools)

Hot reloading tools provide development-time flexibility and production system refresh capabilities without downtime.

### Tool List

| Tool | Purpose | Mutating |
|------|---------|----------|
| `reload_agents` | Hot-reload agent definitions | Yes |
| `reload_commands` | Hot-reload command registry | Yes |
| `reload_all` | Full ecosystem reload | Yes |
| `reload_status` | Check reload system status | No |
| `reload_validate` | Validate before reload | No |

### reload_agents

Hot-reload agent definitions and capabilities.

**Parameters**:
```json
{
  "scope": "string (optional): all|domain|specific",
  "domain": "string (optional)",
  "agent_ids": "array (optional)",
  "validate_first": "boolean (optional)"
}
```

**Example**:
```bash
# Reload OSINT agents
mcp call reload_agents '{
  "scope": "domain",
  "domain": "osint",
  "validate_first": true
}'
```

**Response**:
```json
{
  "reload_id": "reload_agents_2026-05-23_15-36-00",
  "status": "success",
  "scope": "domain",
  "domain": "osint",
  "agents_reloaded": [
    "czech_business_intelligence_specialist",
    "supreme_osint_coordinator",
    "financial_intelligence_expert"
  ],
  "validation_results": {
    "passed": 23,
    "failed": 0,
    "warnings": 1
  },
  "reload_time_ms": 1247,
  "active_agents_after": 552
}
```

### reload_validate

Validate system state before reload operations.

**Parameters**:
```json
{
  "scope": "string (required): agents|commands|all",
  "check_dependencies": "boolean (optional)",
  "check_syntax": "boolean (optional)",
  "check_compatibility": "boolean (optional)"
}
```

**Example**:
```bash
mcp call reload_validate '{
  "scope": "all",
  "check_dependencies": true,
  "check_syntax": true,
  "check_compatibility": true
}'
```

**Response**:
```json
{
  "validation_status": "passed",
  "scope": "all",
  "checks_performed": [
    "syntax_validation",
    "dependency_resolution",
    "compatibility_matrix",
    "circular_dependency_check"
  ],
  "results": {
    "agents": {
      "total": 552,
      "valid": 551,
      "warnings": 1,
      "errors": 0
    },
    "commands": {
      "total": 228,
      "valid": 228,
      "warnings": 0,
      "errors": 0
    }
  },
  "warnings": [
    {
      "type": "deprecated_capability",
      "agent": "legacy_search_agent",
      "message": "Using deprecated search capability, consider upgrading"
    }
  ],
  "validation_time_ms": 892
}
```

---

## Coordination Tools

Multi-instance coordination tools for sophisticated distributed operations.

### Available Tools

| Tool | Purpose |
|------|---------|
| `coordination_create_session` | Create coordination session |
| `coordination_join_session` | Join existing session |
| `coordination_assign_task` | Assign task to instance |
| `coordination_report_progress` | Report task progress |
| `coordination_barrier_sync` | Synchronize at barrier |
| `coordination_get_status` | Get session status |

### coordination_create_session

Create new coordination session for distributed work.

**Parameters**:
```json
{
  "session_name": "string (required)",
  "pattern": "string (required): leader_workers|pipeline|peer_to_peer",
  "participants": "array (required)",
  "coordination_strategy": "string (optional): task_based|time_based|milestone_based",
  "timeout_minutes": "integer (optional)"
}
```

**Example**:
```bash
# Create parallel development session
mcp call coordination_create_session '{
  "session_name": "parallel_auth_implementation",
  "pattern": "leader_workers",
  "participants": [
    "claude_instance_1",
    "claude_instance_2", 
    "claude_instance_3"
  ],
  "coordination_strategy": "task_based",
  "timeout_minutes": 120
}'
```

**Response**:
```json
{
  "session_id": "coord_2026-05-23_15-36-00",
  "session_name": "parallel_auth_implementation",
  "status": "created",
  "leader": "claude_instance_1",
  "participants": [
    {
      "instance_id": "claude_instance_1",
      "role": "leader",
      "status": "active"
    },
    {
      "instance_id": "claude_instance_2",
      "role": "worker",
      "status": "pending_join"
    },
    {
      "instance_id": "claude_instance_3", 
      "role": "worker",
      "status": "pending_join"
    }
  ],
  "coordination_url": "/admin/coordination/coord_2026-05-23_15-36-00"
}
```

---

## Performance Characteristics

### Tool Categories Performance

| Category | Average Latency | Throughput | Memory Usage |
|----------|----------------|------------|--------------|
| **Blackboard** | 5-50ms | 1000+ ops/sec | ~10MB base |
| **Epistemic** | 10-500ms | 100+ ops/sec | ~50MB base |
| **SEADF** | 100ms-hours | Variable | ~25MB base |
| **Reload** | 500ms-5s | 10 ops/min | Variable |
| **Coordination** | 10-100ms | 500+ ops/sec | ~15MB base |

### Optimization Guidelines

1. **Blackboard**: Use TTL for temporary data, batch queries when possible
2. **Epistemic**: Limit reasoning depth, cache query results
3. **SEADF**: Schedule evolution during low-traffic periods
4. **Reload**: Validate before reload, use targeted scope
5. **Coordination**: Minimize barrier synchronization points

---

## Common Usage Patterns

### Multi-Instance Development
```bash
# 1. Create coordination session
mcp call coordination_create_session '{
  "session_name": "feature_development",
  "pattern": "leader_workers",
  "participants": ["claude_1", "claude_2", "claude_3"]
}'

# 2. Store shared context
mcp call blackboard_put '{
  "frame": "feature_development",
  "key": "requirements",
  "value": {"feature": "authentication", "deadline": "2026-05-25"}
}'

# 3. Assert knowledge
mcp call epistemic_assert '{
  "subject": "authentication_feature",
  "predicate": "requires",
  "object": ["JWT", "bcrypt", "rate_limiting"],
  "confidence": 0.9
}'
```

### Investigation Coordination
```bash
# 1. Initialize investigation frame
mcp call blackboard_put '{
  "frame": "investigation_target_company",
  "key": "metadata",
  "value": {"started": "2026-05-23", "investigators": 3}
}'

# 2. Store findings
mcp call blackboard_put '{
  "frame": "investigation_target_company", 
  "key": "financial_status",
  "value": {"revenue_2023": "€125M", "growth": 15.2}
}'

# 3. Query related findings
mcp call blackboard_query '{
  "frame": "investigation_target_company",
  "filter": {"value.confidence": {"$gte": 0.8}}
}'
```

---

## Error Handling

### Common Error Patterns

```json
{
  "error": {
    "type": "blackboard_error",
    "code": "FRAME_NOT_FOUND",
    "message": "Frame 'nonexistent' not found",
    "frame": "nonexistent"
  }
}
```

```json
{
  "error": {
    "type": "epistemic_error",
    "code": "INVALID_QUERY",
    "message": "Query syntax error at position 15",
    "query": "(?subject invalidpredicate ?object)",
    "position": 15
  }
}
```

### Error Recovery Strategies

1. **Frame Operations** - Check frame exists before operations
2. **Query Validation** - Validate epistemic queries syntax
3. **Evolution Safety** - Use dry_run mode for SEADF operations
4. **Coordination Timeouts** - Set appropriate session timeouts
5. **Reload Validation** - Always validate before reload operations

---

*Complete Legacy MCP Tools Reference | Version 2.0.0 | Production Infrastructure*
*Distributed Coordination | Knowledge Management | Autonomous Evolution*