# Multi-Agent Coordination Protocol

**Version**: 1.0.0
**Created**: 2025-11-24
**Source**: Operation Type Inference Fix success pattern
**Success Rate**: 100% (proven in production)

---

## 🎯 Coordination Pattern

### Sequential + Parallel Hybrid Model

**Proven Pattern from Operation Type Inference Fix**:

```
Alpha Squad (Type System Specialists)
    ↓ SEQUENTIAL HANDOFF
Bravo Squad (Bug Detection & Verification)
    ↓ PARALLEL EXECUTION
Audit Team (Platform-Wide Validation)
```

**Result**: 100% success, zero regressions, 20-minute completion

---

## 📋 Coordination Standards

### 1. Sequential for Dependencies
**Rule**: ✅ **SEQUENTIAL** when operations depend on each other

**Example**:
- Alpha Squad fixes type inference
- Bravo Squad verifies fixes AND discovers new bugs (depends on Alpha's work)
- Cannot run Bravo until Alpha completes

---

### 2. Parallel for Independence
**Rule**: ✅ **PARALLEL** when operations are independent

**Example**:
- Audit Team validates platform-wide (independent of Alpha/Bravo details)
- Can run in parallel with Bravo Squad
- Significantly reduces total time

---

### 3. MCP Blackboard for Communication
**Rule**: ✅ **USE** MCP blackboard for inter-agent state sharing

**Implementation**:
```elixir
# Alpha Squad writes completion status
PrismaticMcp.Blackboard.write("alpha_status", %{
  status: "complete",
  fixes: 4,
  files_modified: ["llm_client.ex"],
  timestamp: DateTime.utc_now()
})

# Bravo Squad reads and proceeds
case PrismaticMcp.Blackboard.read("alpha_status") do
  %{status: "complete"} = data ->
    start_verification(data.files_modified)
  _ ->
    wait_for_alpha()
end
```

---

### 4. Clear Handoff Protocol
**Rule**: ✅ **EXPLICIT** handoff points between agents

**Handoff Checklist**:
- [ ] Previous agent completes successfully
- [ ] Results documented in blackboard
- [ ] Files modified list provided
- [ ] Success criteria met
- [ ] Next agent notified

---

### 5. Comprehensive Operation Documentation
**Rule**: ✅ **DOCUMENT** entire multi-agent operation

**Required Documentation**:
1. Problem description
2. Agent selection rationale
3. Coordination pattern chosen
4. Execution timeline
5. Each agent's contributions
6. Handoff points
7. Verification results
8. Final aggregated report

---

## 🚀 Implementation Workflow

### Phase 1: Problem Analysis
```
INPUT: Complex problem description
OUTPUT: Complexity assessment, required specialist domains
```

### Phase 2: Agent Selection
```
INPUT: Problem domains
OUTPUT: Alpha Squad (P0), Bravo Squad (P1), Audit Team (P2)
```

### Phase 3: Coordination Planning
```
INPUT: Selected agents, problem complexity
OUTPUT: Sequential dependencies, parallel opportunities
```

### Phase 4: Execution
```
FOR EACH agent IN sequential_agents:
  - Launch agent
  - Monitor via MCP blackboard
  - Wait for completion
  - Handoff to next

PARALLEL:
  - Launch all parallel agents
  - Monitor all via MCP
  - Wait for all to complete
```

### Phase 5: Aggregation
```
INPUT: All agent outputs
OUTPUT: Unified report, success verification, regression check
```

---

## ✅ Success Criteria

Every multi-agent operation MUST achieve:

- [ ] All agents complete successfully
- [ ] Sequential dependencies respected
- [ ] Parallel operations synchronized
- [ ] Zero regressions introduced
- [ ] Complete documentation generated
- [ ] All quality gates pass
- [ ] Comprehensive audit trail

---

## 🎯 Usage via /coordinate Command

```bash
/coordinate "Fix type inference + pattern matching bugs"
```

See: `.aiad/commands/coordinate.cmd.md` for complete usage

---

**Status**: ✅ Validation Phase
**Proven**: Operation Type Inference Fix (2025-11-24)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
