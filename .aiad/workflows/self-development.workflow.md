# Self-Development Workflow

**Doctrine**: **NO MERCY, NO DOUBTS** - Execute without compromise, act with absolute confidence

**[NO MERCY | NO DOUBTS] CERTIFIED**

**Workflow Name**: Self-Development Multi-Instance Coordination
**Version**: 1.0.0
**Classification**: Multi-Instance Development Operations
**Domain**: Development Coordination
**Authority**: Platform Command
**Created**: 2025-12-11
**Source**: Migrated from .claude/workflows/SELF_DEVELOPMENT_WORKFLOW.md

## Workflow Specification

```yaml
workflow-spec:
  id: "self-development"
  name: "Self-Development Multi-Instance Coordination"
  version: "1.0.0"
  description: "Enable multiple Claude Code instances to work collaboratively on the Prismatic Platform through MCP protocol coordination, achieving 50-75% time savings on parallelizable tasks"

  agents:
    primary: "mcp-coordination-specialist"
    support:
      - "session-context-manager"
      - "parallel-execution-coordinator"
      - "artifact-sharing-specialist"

  commands:
    primary: "/coordinate"
    integration:
      - "/orchestrate"
      - "/mcp"

  phases:
    - id: "discovery"
      name: "Instance Discovery"
      duration: "30s"
      actions:
        - "discover_instances"
        - "establish_roles"

    - id: "coordination"
      name: "Task Coordination"
      duration: "2-5min"
      actions:
        - "create_session"
        - "assign_tasks"
        - "setup_monitoring"

    - id: "execution"
      name: "Parallel Execution"
      duration: "variable"
      actions:
        - "parallel_work"
        - "progress_monitoring"
        - "barrier_sync"

    - id: "integration"
      name: "Results Integration"
      duration: "5-10min"
      actions:
        - "collect_artifacts"
        - "merge_results"
        - "verification"

  triggers:
    - type: "command"
      command: "/coordinate"
    - type: "event"
      event: "multi_instance_task"

  success_criteria:
    time_savings: ">=50%"
    coordination_overhead: "<=10%"
    conflict_resolution: "automatic"
```

## Overview

This workflow enables **multiple Claude Code instances** to work collaboratively on the Prismatic Platform through **Model Context Protocol (MCP)** coordination, achieving 50-75% time savings on parallelizable tasks.

## Architecture

```
+-------------------------------------------------------------+
|                      Developer Terminal                      |
|  +------------+  +------------+  +------------+  +--------+ |
|  |  Claude-1  |  |  Claude-2  |  |  Claude-3  |  |Claude-4| |
|  |(Coordinator)|  |  (Worker)  |  |  (Worker)  |  |(Worker)| |
|  +-----+------+  +-----+------+  +-----+------+  +----+---+ |
|        |                |                |               |   |
+--------+----------------+----------------+---------------+---+
         |                |                |               |
         +----------------+----------------+---------------+
                              |
                    +---------v----------+
                    |   MCP Server API   |
                    | localhost:4000/api |
                    +---------+----------+
                              |
                    +---------v----------+
                    |  Phoenix.PubSub    |
                    |   Event Streaming  |
                    +--------------------+
```

## Prerequisites

### 1. Server Running

```bash
# Start Phoenix server (required for MCP)
cd /Users/korczis/dev/prismatic-platform
mix phx.server

# Verify MCP availability
curl http://localhost:4000/api/mcp/health
```

### 2. Multiple Claude Code Instances

Launch 2-4 Claude Code instances using tmux:

```bash
./scripts/dev/launch-multi-claude.sh
```

## Workflow Patterns

### Pattern 1: Leader-Workers (Most Common)

**Use Case**: Parallel feature development

```
User -> Claude-1 (Coordinator): "Implement user authentication with tests"

Claude-1 (Coordinator):
1. Analyze task scope
2. Create coordination session via MCP
3. Assign subtasks:
   - Self: Core auth implementation
   - Claude-2: Unit tests
   - Claude-3: Integration tests
4. Monitor progress via SSE events
5. Barrier sync when all complete
6. Review and integrate results
```

### Pattern 2: Pipeline (Sequential)

**Use Case**: Design -> Implement -> Test -> Document

```
Claude-1: Architecture design & ADR
  | (publishes artifact)
Claude-2: Implementation
  | (publishes code)
Claude-3: Test generation
  | (publishes test results)
Claude-4: Documentation generation
```

### Pattern 3: Distributed Testing

**Use Case**: Run 2000+ tests across instances

```
Claude-1 (Coordinator):
1. Discover test suites
2. Partition by app
3. Assign to workers
4. Aggregate results

Time Savings: 75% (80 min -> 20 min with 4 instances)
```

### Pattern 4: Code Review Distribution

**Use Case**: Review 50-file PR

```
Claude-1 (Coordinator):
1. Split PR files into chunks
2. Each instance reviews assigned files
3. Aggregate findings into unified review

Time Savings: 66% (150 min -> 50 min)
```

## MCP Communication Protocols

### Discovery

```bash
GET /api/mcp/describe
# Returns registered instances
```

### Task Assignment

```bash
POST /api/mcp/exec
{
  "tool": "coordination.assign_task",
  "args": {
    "session_id": "session_abc123",
    "worker_id": "claude-2",
    "task": {...}
  }
}
```

### Progress Monitoring

```bash
GET /api/mcp/events?filter=coordination
# SSE stream of events
```

## PubSub Topics

| Topic | Purpose | Events |
|-------|---------|--------|
| `mcp:system` | System health, metrics | `health_check`, `instance_joined` |
| `mcp:coordination` | Task assignments | `task_assigned`, `task_progress` |
| `mcp:artifacts` | Code sharing | `artifact_shared`, `artifact_updated` |
| `mcp:agents` | Agent lifecycle | `agent_started`, `agent_stopped` |

## Performance Metrics

| Task Type | Solo Time | 4 Instances | Speedup |
|-----------|-----------|-------------|---------|
| Feature Implementation | 120 min | 40 min | 3.0x |
| Test Suite Execution | 72 min | 18 min | 4.0x |
| Code Review (50 files) | 150 min | 45 min | 3.3x |
| Documentation Generation | 90 min | 25 min | 3.6x |

## Best Practices

1. **Instance Identification**: Always identify your role in coordination
2. **Explicit Task Boundaries**: Define clear task boundaries
3. **Progress Reporting**: Report progress regularly via PubSub
4. **Error Handling**: Gracefully handle failures
5. **Barrier Discipline**: Always respect barrier synchronization

## Integration Points

- **MCP Blackboard**: Shared state coordination
- **Session Context**: Automatic context preservation
- **Quality Gates**: Verification before integration
- **AIAD Ecosystem**: Compatible with 258+ agents

---

**Classification**: Multi-Instance Development | **Authority**: Platform Command | **Coordination**: MCP Protocol

*Enables 50-75% time savings through intelligent multi-instance coordination with comprehensive MCP protocol support.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
