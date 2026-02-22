# Canonical Orchestrator Integration Guide

**Version**: 1.0.0
**Last Updated**: 2025-11-25

## Overview

This document explains how the Canonical Orchestrator integrates with existing Prismatic Platform systems, providing detailed integration patterns, data flow diagrams, and migration strategies.

## System Integration Map

```
┌─────────────────────────────────────────────────────────────────┐
│                   CANONICAL ORCHESTRATOR                         │
│                                                                  │
│  ┌──────────┐   ┌─────────┐   ┌──────────┐   ┌──────────┐     │
│  │ Orchestr │─→ │ IR Case │─→ │ PVM Plan │─→ │ Artifact │     │
│  └────┬─────┘   └────┬────┘   └────┬─────┘   └────┬─────┘     │
│       │              │              │              │            │
└───────┼──────────────┼──────────────┼──────────────┼────────────┘
        │              │              │              │
        ▼              ▼              ▼              ▼
┌──────────┐   ┌──────────┐   ┌──────────┐   ┌──────────┐
│ Session  │   │ IR/PVM   │   │ Workflow │   │ Storage  │
│ Module   │   │ (prismat │   │ Engine   │   │ Backends │
│          │   │ ic_ir_   │   │          │   │          │
│          │   │ pvm)     │   │ DAGExec  │   │ ETS/PG   │
└──────────┘   └──────────┘   └──────────┘   └──────────┘
```

## Integration Points

### 1. Session Module Integration

The canonical orchestrator uses the existing `Prismatic.Orchestration.Session` module for lifecycle tracking.

#### Data Flow

```
Orchestrator.run(input)
    │
    ├─→ create_session(input)
    │       │
    │       └─→ Session.start(%Session{id, status, metadata, started_at})
    │               │
    │               └─→ ETS storage [:session, session_id, session_struct]
    │
    └─→ Session used throughout pipeline for lineage tracking
```

#### Integration Pattern

**Existing Session API** (no changes required):
```elixir
# Session lifecycle
Session.start(session)        # Start new session
Session.update(session_id, updates)  # Update session
Session.complete(session_id)  # Mark complete
Session.fail(session_id, reason)    # Mark failed
Session.load(session_id)      # Load from storage
```

**Canonical Orchestrator Usage**:
```elixir
# Session creation
session = %Session{
  id: "sess-" <> Ecto.UUID.generate(),
  status: :new,
  metadata: %{
    raw_input: raw_input,
    orchestration_type: :canonical  # Tagged for tracking
  },
  started_at: DateTime.utc_now()
}

{:ok, started_session} = Session.start(session)
```

#### Session Metadata Extensions

The orchestrator adds canonical-specific metadata:

```elixir
%Session{
  metadata: %{
    orchestration_type: :canonical,
    raw_input: %{identifier: "...", identifier_type: :email},
    case_id: "ir-case-123",         # Added after IR Case build
    plan_id: "plan-456",            # Added after plan compilation
    artifacts_count: 5,             # Updated during execution
    execution_strategy: :mixed      # Added from PVM Plan
  }
}
```

**Benefits**:
- Existing Session queries work unchanged
- Session history includes canonical orchestrations
- LiveView dashboards show canonical sessions
- No database migration required

### 2. IR/PVM Integration (`prismatic_ir_pvm`)

The canonical orchestrator bridges to the existing IR/PVM infrastructure for compilation.

#### Architecture

```
IRCase (canonical)
    │
    ├─→ to_hir() ──→ HIR.Workflow (prismatic_ir_pvm)
    │                     │
    │                     └─→ HIR compilation
    │
    ├─→ to_lir() ──→ LIR.Case (prismatic_ir_pvm)
    │                     │
    │                     └─→ LIR compilation
    │
    └─→ to_workflow() ──→ CrossDomain.Workflow
                              │
                              └─→ WorkflowEngine execution
```

#### HIR Integration

**HIR.Workflow Structure** (from `prismatic_ir_pvm`):
```elixir
%HIR.Workflow{
  id: String.t(),
  goal: String.t(),
  strategy: :comprehensive | :targeted | :minimal,
  inputs: [%{name, type, value}],
  outputs: [%{name, type}],
  constraints: %{max_cost, timeout_ms, priority}
}
```

**Canonical IR Case → HIR**:
```elixir
def to_hir(%IRCase{} = ir_case) do
  hir_workflow = %{
    id: "hir-#{ir_case.case_id}",
    goal: List.first(ir_case.hypotheses) || "Investigation",
    strategy: :comprehensive,
    inputs: Enum.map(ir_case.entities, &entity_to_input/1),
    outputs: [%{name: "report", type: :epistemic_report}],
    constraints: ir_case.invariants || %{}
  }

  {:ok, hir_workflow}
end
```

#### LIR Integration

**LIR.Case Structure** (execution-ready DAG):
```elixir
%LIR.Case{
  case_id: String.t(),
  nodes: [%{id, kind, op, params, outputs}],
  edges: [%{from, to, type}]
}
```

**Canonical IR Case → LIR**:
```elixir
def to_lir(%IRCase{} = ir_case) do
  lir_case = %{
    case_id: ir_case.case_id,
    nodes: Enum.map(ir_case.tasks, &task_to_node/1),
    edges: extract_edges_from_tasks(ir_case.tasks)
  }

  {:ok, lir_case}
end
```

**Benefits**:
- Reuses existing IR/PVM compiler infrastructure
- No duplication of compilation logic
- Backward compatible with existing IR/PVM tools
- Future IR/PVM optimizations automatically benefit canonical orchestrator

### 3. WorkflowEngine Integration

The canonical orchestrator delegates sequential/parallel execution to the existing `WorkflowEngine`.

#### Data Flow

```
PVMPlan
    │
    └─→ to_workflow(plan, session_id)
            │
            ├─→ CrossDomain.Workflow struct
            │       │
            │       └─→ WorkflowEngine.start_workflow(workflow)
            │               │
            │               ├─→ Execute steps
            │               │   (sequential/parallel/mixed)
            │               │
            │               └─→ Collect results
            │
            └─→ Artifacts collected
```

#### Workflow Structure

**CrossDomain.Workflow** (existing):
```elixir
%Workflow{
  id: String.t(),
  name: String.t(),
  description: String.t(),
  steps: [%Step{}],
  context: map(),
  status: :pending | :running | :completed | :failed
}
```

**Step Structure**:
```elixir
%Step{
  id: String.t(),
  type: :agent | :storage | :web | :custom,
  domain: :intelligence | :persistence | :presentation,
  agent_requirements: [String.t()],
  data: map(),
  dependencies: [String.t()],
  status: :pending | :running | :completed | :failed
}
```

#### PVM Plan → Workflow Conversion

```elixir
def to_workflow(%PVMPlan{} = plan, session_id) do
  %Workflow{
    id: "workflow-#{plan.plan_id}",
    name: "PVM Plan Execution: #{plan.plan_id}",
    description: "Canonical orchestration workflow for case #{plan.case_id}",
    steps: Enum.map(plan.jobs, &job_to_step/1),
    context: %{
      plan_id: plan.plan_id,
      case_id: plan.case_id,
      session_id: session_id
    },
    status: :pending
  }
end

defp job_to_step(%{id: id, type: type, agent: agent, dependencies: dependencies}) do
  %Step{
    id: id,
    type: map_job_type_to_step_type(type),
    domain: map_job_type_to_domain(type),
    agent_requirements: [agent],
    data: %{job_id: id},
    dependencies: dependencies,
    status: :pending
  }
end
```

**Benefits**:
- Reuses existing WorkflowEngine execution logic
- Inherits step execution, dependency resolution, error handling
- WorkflowEngine telemetry events work unchanged
- LiveView workflow visualizations work with canonical workflows

### 4. DAGExecutor Integration

For complex graph-based execution, the orchestrator delegates to `DAGExecutor`.

#### Data Flow

```
PVMPlan
    │
    └─→ to_dag_plan(plan)
            │
            ├─→ DAG execution plan
            │       │
            │       └─→ DAGExecutor.create_execution_plan(dag_plan)
            │               │
            │               ├─→ Graph analysis
            │               ├─→ Topological sort
            │               ├─→ Parallel execution detection
            │               │
            │               └─→ Execute DAG
            │
            └─→ Results collected
```

#### DAG Plan Structure

```elixir
%{
  case_id: String.t(),
  nodes: [
    %{id: String.t(), kind: atom(), op: atom(), params: map(), outputs: [term()]}
  ],
  edges: [
    %{from: String.t(), to: String.t(), type: :data_flow | :control_flow}
  ]
}
```

#### PVM Plan → DAG Plan Conversion

```elixir
def to_dag_plan(%PVMPlan{} = plan) do
  %{
    case_id: plan.case_id,
    nodes: Enum.map(plan.jobs, &job_to_node/1),
    edges: build_edges_from_dependencies(plan.dependencies)
  }
end

defp job_to_node(%{id: id, type: type, operation: operation}) do
  %{
    id: id,
    kind: type,
    op: operation,
    params: %{},
    outputs: []
  }
end

defp build_edges_from_dependencies(dependencies) do
  Enum.flat_map(dependencies, fn {to_id, from_ids} ->
    Enum.map(from_ids, fn from_id ->
      %{from: from_id, to: to_id, type: :data_flow}
    end)
  end)
end
```

**Benefits**:
- Reuses DAGExecutor graph analysis algorithms
- Inherits parallel execution optimization
- Automatic cycle detection
- Proven execution strategies

### 5. Artifact Storage Integration

The canonical orchestrator bridges artifacts to dual storage backends.

#### Dual Storage Pattern

```
Artifact (canonical)
    │
    ├─→ route_to_ets()
    │       │
    │       └─→ Orchestration.Artifact.emit()
    │               │
    │               └─→ ETS [:artifacts, {session_id, artifact_id}, artifact]
    │
    └─→ route_to_postgresql()
            │
            └─→ Investigations.create_ir_result()
                    │
                    └─→ PostgreSQL [ir_results table]
```

#### ETS Storage (Hot Path)

**Existing API** (`Orchestration.Artifact`):
```elixir
# Emit artifact (canonical orchestrator uses this)
Artifact.emit(session_id, job_id, kind, payload, tags)

# Query artifacts
Artifact.list_for_session(session_id)
Artifact.get(session_id, artifact_id)

# Cleanup
Artifact.clear_session_artifacts(session_id)
```

**Canonical Artifact → ETS**:
```elixir
defp route_to_ets(artifact) do
  orchestration_artifact = %{
    id: artifact.artifact_id,
    session_id: artifact.session_id,
    job_id: artifact.job_id,
    kind: artifact.type,
    payload: artifact.payload,
    timestamp: artifact.created_at,
    tags: extract_tags(artifact)
  }

  Orchestration.Artifact.emit(
    orchestration_artifact.session_id,
    orchestration_artifact.job_id,
    orchestration_artifact.kind,
    orchestration_artifact.payload,
    orchestration_artifact.tags
  )
end
```

#### PostgreSQL Storage (Audit Trail)

**Existing API** (`Investigations`):
```elixir
# Create IR Result (canonical orchestrator uses this)
Investigations.create_ir_result(%{
  run_id: run_id,
  agent_id: agent_id,
  result_type: :osint_data | :analysis | :evidence,
  osint_data: map(),
  analysis: map(),
  evidence: map(),
  confidence_score: float(),
  metadata: map()
})
```

**Canonical Artifact → IRResult**:
```elixir
def to_ir_result(%Artifact{} = artifact, run_id) do
  %{
    run_id: run_id,
    agent_id: extract_agent_id(artifact),
    result_type: artifact.type,
    osint_data: extract_osint_data(artifact),
    analysis: extract_analysis(artifact),
    evidence: extract_evidence(artifact),
    confidence_score: extract_confidence(artifact),
    metadata: artifact.lineage
  }
end
```

**Benefits**:
- Fast ETS access for active sessions
- Persistent PostgreSQL for audit compliance
- Replay capability from either backend
- Automatic cleanup of ephemeral data

### 6. Agent Registry Integration

The canonical orchestrator maps operations to agents via the existing agent registry.

#### Operation → Agent Mapping

```elixir
# Email investigation
operation_to_agent(:email_breach_check)
  #=> "email-intelligence-specialist"

# Czech business investigation
operation_to_agent(:business_registry_lookup)
  #=> "czech-business-intelligence-specialist"

# Risk assessment
operation_to_agent(:risk_assessment)
  #=> "risk-intelligence-commander"
```

#### Agent Requirements in Steps

```elixir
%Step{
  id: "step-1",
  type: :agent,
  agent_requirements: ["email-intelligence-specialist"],
  data: %{operation: :email_breach_check}
}
```

**Benefits**:
- Uses existing agent registry
- Agents remain decoupled from orchestrator
- Agent selection can be dynamic
- Supports agent versioning and capabilities

## Data Flow Examples

### Complete Email Investigation Flow

```
1. User Input
   └─→ %{identifier: "test@example.com", identifier_type: :email, priority: :high}

2. Orchestrator.run()
   ├─→ Session.start()
   │   └─→ ETS: [:session, "sess-123", %Session{}]
   │
   ├─→ IRCase.from_input()
   │   └─→ %IRCase{
   │         entities: [%{type: :email, value: "test@example.com"}],
   │         tasks: [
   │           %{id: "task-1", operation: :email_breach_check},
   │           %{id: "task-2", operation: :risk_assessment, deps: ["task-1"]}
   │         ]
   │       }
   │
   ├─→ PVMPlan.from_ir_case()
   │   └─→ %PVMPlan{
   │         jobs: [
   │           %{id: "job-1", agent: "email-intelligence-specialist"},
   │           %{id: "job-2", agent: "risk-intelligence-commander", deps: ["job-1"]}
   │         ],
   │         execution_strategy: :sequential
   │       }
   │
   ├─→ PVMPlan.to_workflow()
   │   └─→ %Workflow{
   │         steps: [
   │           %Step{agent_requirements: ["email-intelligence-specialist"]},
   │           %Step{agent_requirements: ["risk-intelligence-commander"], dependencies: ["job-1"]}
   │         ]
   │       }
   │
   ├─→ WorkflowEngine.start_workflow()
   │   ├─→ Execute Step 1 (email-intelligence-specialist)
   │   │   └─→ Artifact: %{type: :osint_data, payload: %{breaches: [...]}}
   │   │
   │   └─→ Execute Step 2 (risk-intelligence-commander)
   │       └─→ Artifact: %{type: :analysis, payload: %{risk_level: :medium}}
   │
   ├─→ Storage.persist_artifacts()
   │   ├─→ ETS: [:artifacts, {"sess-123", "artifact-1"}, artifact_1]
   │   ├─→ ETS: [:artifacts, {"sess-123", "artifact-2"}, artifact_2]
   │   ├─→ PostgreSQL: INSERT INTO ir_results (artifact_1)
   │   └─→ PostgreSQL: INSERT INTO ir_results (artifact_2)
   │
   └─→ Return %{session, case, plan, artifacts, duration_ms}
```

### Replay Flow

```
1. Orchestrator.replay("sess-123")
   │
   ├─→ Session.load("sess-123")
   │   └─→ ETS: [:session, "sess-123"] → %Session{}
   │
   ├─→ Storage.load_ir_case("sess-123")
   │   └─→ PostgreSQL: SELECT * FROM ir_cases WHERE session_id = 'sess-123'
   │
   ├─→ Storage.load_plan("sess-123")
   │   └─→ PostgreSQL: SELECT * FROM pvm_plans WHERE session_id = 'sess-123'
   │
   ├─→ Storage.load_artifacts("sess-123")
   │   ├─→ Try ETS first: [:artifacts, "sess-123", *]
   │   │   (may be cleaned up)
   │   │
   │   └─→ Fallback to PostgreSQL: SELECT * FROM ir_results WHERE session_id = 'sess-123'
   │
   ├─→ validate_audit_trail()
   │   ├─→ Verify: ir_case.session_id == session.id
   │   ├─→ Verify: plan.case_id == ir_case.case_id
   │   └─→ Verify: all artifacts.session_id == session.id
   │
   └─→ Return %{session, case, plan, artifacts, duration_ms: 0}
```

## Migration Strategies

### Strategy 1: Greenfield (New Investigations)

**Use Case**: All new investigation types

**Steps**:
1. Define raw input format
2. Add IR Case builder for new type
3. Add task DAG template
4. Map operations to agents
5. Test with `Orchestrator.run/1`

**Example**: Adding phone number investigation

```elixir
# 1. Define input
%{identifier: "+420123456789", identifier_type: :phone, priority: :high}

# 2. Add IR Case builder
defp generate_hypotheses(%{identifier_type: :phone}) do
  ["Investigate phone number ownership and reputation"]
end

defp build_task_dag(%{identifier_type: :phone}, _entities) do
  [
    %{id: "task-1", type: :osint, operation: :phone_lookup, dependencies: []},
    %{id: "task-2", type: :analysis, operation: :spam_check, dependencies: ["task-1"]}
  ]
end

# 3. Map operations
defp operation_to_agent(:phone_lookup), do: "phone-intelligence-specialist"
defp operation_to_agent(:spam_check), do: "reputation-analyst"

# 4. Test
{:ok, result} = Orchestrator.run(%{
  identifier: "+420123456789",
  identifier_type: :phone,
  priority: :high
})
```

### Strategy 2: Coexistence (Parallel Systems)

**Use Case**: Gradual migration of existing investigations

**Architecture**:
```
┌─────────────────┐         ┌─────────────────┐
│ Old             │         │ Canonical       │
│ Investigation   │         │ Orchestrator    │
│ System          │         │                 │
│                 │         │                 │
│ (imperative)    │         │ (declarative)   │
└────────┬────────┘         └────────┬────────┘
         │                           │
         └───────────┬───────────────┘
                     │
              ┌──────▼──────┐
              │   Shared    │
              │  Resources  │
              │             │
              │ • Agents    │
              │ • Storage   │
              │ • Workflows │
              └─────────────┘
```

**Benefits**:
- Zero risk migration
- A/B testing capability
- Incremental adoption
- Easy rollback

**Implementation**:
```elixir
defmodule InvestigationRouter do
  def run_investigation(input) do
    case determine_orchestration_type(input) do
      :canonical ->
        Orchestrator.run(input)

      :legacy ->
        LegacyInvestigation.run(input)
    end
  end

  defp determine_orchestration_type(input) do
    # Route based on feature flag, identifier type, etc.
    if FeatureFlags.enabled?(:canonical_orchestrator, input) do
      :canonical
    else
      :legacy
    end
  end
end
```

### Strategy 3: Wrapper (Adapt Legacy)

**Use Case**: Wrap existing investigation logic in canonical interface

**Pattern**:
```elixir
defmodule LegacyInvestigationAdapter do
  def run_legacy_via_canonical(legacy_input) do
    # Convert legacy input to canonical format
    canonical_input = %{
      identifier: legacy_input.target,
      identifier_type: legacy_input.type,
      priority: legacy_input.priority
    }

    # Run through canonical orchestrator
    {:ok, result} = Orchestrator.run(canonical_input)

    # Convert result back to legacy format
    to_legacy_format(result)
  end

  defp to_legacy_format(canonical_result) do
    %LegacyResult{
      session_id: canonical_result.session.id,
      findings: extract_findings(canonical_result.artifacts),
      status: :complete
    }
  end
end
```

### Strategy 4: Full Migration

**Use Case**: Deprecate old system entirely

**Steps**:
1. **Phase 1**: Add canonical orchestrator alongside legacy (Coexistence)
2. **Phase 2**: Migrate high-value workflows (50% traffic)
3. **Phase 3**: Migrate remaining workflows (90% traffic)
4. **Phase 4**: Deprecate legacy system (100% canonical)
5. **Phase 5**: Remove legacy code

**Timeline**: 3-6 months per phase

## Testing Integration

### Unit Test Integration Points

```elixir
# Test Session integration
test "session created and tracked" do
  {:ok, result} = Orchestrator.run(input)
  assert result.session.id =~ ~r/^sess-/
  assert Session.load(result.session.id) == {:ok, result.session}
end

# Test WorkflowEngine integration
test "workflow executed via engine" do
  {:ok, result} = Orchestrator.run(input)
  # Verify workflow steps executed
end

# Test storage integration
test "artifacts persisted to dual storage" do
  {:ok, result} = Orchestrator.run(input)
  # Verify ETS storage
  assert length(Artifact.list_for_session(result.session.id)) > 0
  # Verify PostgreSQL storage (if implemented)
end
```

### Integration Test Scenarios

```elixir
# End-to-end email investigation
test "complete email investigation pipeline" do
  input = %{identifier: "test@example.com", identifier_type: :email}
  {:ok, result} = Orchestrator.run(input)

  # Verify all pipeline stages
  assert result.session
  assert result.case
  assert result.plan
  assert result.artifacts
  assert result.duration_ms > 0
end

# Replay integration
test "replay from storage" do
  {:ok, original} = Orchestrator.run(input)
  {:ok, replayed} = Orchestrator.replay(original.session.id)

  assert replayed.session.id == original.session.id
  assert replayed.case.case_id == original.case.case_id
end
```

## Performance Considerations

### Latency Optimization

**Session Creation** (< 10ms):
- ETS write is constant time
- No database roundtrip
- Minimal memory allocation

**IR Case Building** (< 50ms):
- Pure function, no I/O
- Pattern matching for type detection
- Minimal allocations

**Plan Compilation** (< 100ms):
- Dependency analysis is O(n) where n = task count
- No I/O operations
- In-memory graph construction

**Execution** (1-30 seconds):
- Depends on agent response times
- Parallelization reduces total time
- Timeout management prevents hangs

**Storage** (< 250ms total):
- ETS write: < 50ms
- PostgreSQL write: < 200ms
- Parallel writes when possible

### Scalability Patterns

**Concurrent Sessions**:
```elixir
# Run 1000 concurrent investigations
tasks = for i <- 1..1000 do
  Task.async(fn ->
    Orchestrator.run(%{
      identifier: "test-#{i}@example.com",
      identifier_type: :email
    })
  end)
end

results = Task.await_many(tasks, :infinity)
```

**Batch Processing**:
```elixir
# Process batch of investigations
defmodule BatchProcessor do
  def run_batch(inputs) do
    inputs
    |> Task.async_stream(&Orchestrator.run/1, max_concurrency: 50)
    |> Enum.map(fn {:ok, result} -> result end)
  end
end
```

## Monitoring Integration

### Telemetry Integration

```elixir
# Attach handlers for canonical orchestrator events
:telemetry.attach_many(
  "canonical-orchestrator-monitor",
  [
    [:prismatic, :orchestration, :canonical, :orchestration_started],
    [:prismatic, :orchestration, :canonical, :orchestration_completed],
    [:prismatic, :orchestration, :canonical, :orchestration_failed]
  ],
  &MetricsHandler.handle_event/4,
  nil
)

# Metrics handler
defmodule MetricsHandler do
  def handle_event([:prismatic, :orchestration, :canonical, :orchestration_completed], measurements, metadata, _config) do
    # Emit metrics
    :telemetry.execute([:app, :canonical_orchestrator, :duration], %{
      duration: measurements.duration_ms
    }, metadata)

    # Log structured
    Logger.info("Canonical orchestration completed",
      session_id: metadata.session_id,
      duration_ms: measurements.duration_ms,
      artifacts: metadata.artifacts_count
    )
  end
end
```

### Dashboard Integration

Canonical orchestrations appear in existing dashboards:

**Session Dashboard** (LiveView):
- Shows all sessions including canonical
- Filters: `orchestration_type: :canonical`
- Metrics: duration, artifacts, success rate

**Workflow Dashboard** (LiveView):
- Shows workflows from canonical orchestrator
- Real-time step execution progress
- Dependency visualization

## Troubleshooting Common Issues

### Issue: "WorkflowEngine not started"

**Symptoms**: Execution fails with `:workflow_engine_not_available`

**Diagnosis**:
```elixir
# Check if WorkflowEngine is supervised
Process.whereis(Prismatic.CrossDomain.WorkflowEngine)
```

**Solution**: Ensure WorkflowEngine is in application supervision tree

### Issue: "Artifacts not persisted to PostgreSQL"

**Symptoms**: Replay works from ETS but fails from PostgreSQL

**Diagnosis**:
```elixir
# Check PostgreSQL connection
Prismatic.Repo.query("SELECT 1")

# Check ir_results table exists
Prismatic.Repo.query("SELECT * FROM ir_results LIMIT 1")
```

**Solution**: Run migrations for Investigations domain

### Issue: "Agent not found"

**Symptoms**: Step execution fails with `:agent_not_available`

**Diagnosis**:
```elixir
# Check agent registry
PrismaticAgents.Registry.list_agents()
```

**Solution**: Ensure required agents are loaded via agent registry

## Summary

The Canonical Orchestrator integrates seamlessly with existing Prismatic infrastructure:

✅ **Session Module**: Uses existing lifecycle tracking
✅ **IR/PVM**: Bridges to existing compilation infrastructure
✅ **WorkflowEngine**: Delegates sequential/parallel execution
✅ **DAGExecutor**: Delegates graph-based execution
✅ **Storage**: Dual-backend routing (ETS + PostgreSQL)
✅ **Agent Registry**: Uses existing agent mapping

**Key Principle**: **Compose, don't rewrite**

The orchestrator acts as a thin coordination layer, leveraging battle-tested components for maximum reliability and minimal duplication.

---

*Last Updated: 2025-11-25*
*Version: 1.0.0*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
