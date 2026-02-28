# IR/PVM Architecture - Intermediate Representation & Program Verifiable Model

**Status**: Step 1 Complete (IR Schema) | Wave 2 READY FOR EXECUTION (Epistemic OSINT MVP)
**Created**: 2025-11-14
**Architecture**: Separation of LLM Planning from Deterministic Execution

---

## Quick Navigation

### 🎯 Wave 2 Tactical Execution (CURRENT - READY TO EXECUTE)

| Document | Purpose | Size | Audience |
|----------|---------|------|----------|
| **[WAVE-2-TACTICAL-SUMMARY.md](WAVE-2-TACTICAL-SUMMARY.md)** | Executive overview | 9 KB | Stakeholders, leads |
| **[WAVE-2-TACTICAL-EXECUTION-PLAN.md](WAVE-2-TACTICAL-EXECUTION-PLAN.md)** | Complete tactical plan | 63 KB | Execution teams |
| **[WAVE-2-QUICK-REFERENCE.md](WAVE-2-QUICK-REFERENCE.md)** | Field guide | 6 KB | Active developers |
| **[WAVE-2-EXECUTION-DASHBOARD.md](WAVE-2-EXECUTION-DASHBOARD.md)** | Real-time status | 11 KB | Squad coordinators |

**Timeline**: 170 min (2.8 hours) | **Success Probability**: 95%+ | **Time Saved**: 140 min (44% vs sequential)

---

## Overview

This directory contains the IR/PVM (Intermediate Representation / Program Verifiable Model) architecture implementation, which fundamentally separates LLM reasoning from execution in the Prismatic Platform.

**Core Principle**: LLM generates declarative execution plans (IR), which are compiled to verifiable programs (PVM), then executed deterministically with full audit trails.

**Current Focus**: Wave 2 Epistemic OSINT MVP - Production-ready orchestration and UI for IR-based investigations.

---

## Architecture Layers

```
┌─────────────────────────────────────────────────────────────┐
│                    LLM PLANNING LAYER                        │
│  ┌─────────────────────────────────────────────────────┐   │
│  │  LLM generates IR (declarative execution plan)      │   │
│  │  - What to do (not how to execute)                  │   │
│  │  - DAG of operations with dependencies              │   │
│  │  - Constraints, guards, error handling              │   │
│  └─────────────────────────────────────────────────────┘   │
└─────────────────────────────────────────────────────────────┘
                           ↓
┌─────────────────────────────────────────────────────────────┐
│                    IR VALIDATION LAYER                       │
│  ┌─────────────────────────────────────────────────────┐   │
│  │  Validate IR correctness                            │   │
│  │  - Graph consistency (acyclicity, reachability)     │   │
│  │  - Artifact flow (inputs match outputs)             │   │
│  │  - Constraint sanity checks                         │   │
│  └─────────────────────────────────────────────────────┘   │
└─────────────────────────────────────────────────────────────┘
                           ↓
┌─────────────────────────────────────────────────────────────┐
│                    PVM COMPILATION LAYER                     │
│  ┌─────────────────────────────────────────────────────┐   │
│  │  Compile IR to PVM (verifiable bytecode)            │   │
│  │  - Linear/semi-linear instruction sequence          │   │
│  │  - Explicit parallelism and sequencing              │   │
│  │  - Guard compilation to conditional branches        │   │
│  └─────────────────────────────────────────────────────┘   │
└─────────────────────────────────────────────────────────────┘
                           ↓
┌─────────────────────────────────────────────────────────────┐
│                    EXECUTION LAYER                           │
│  ┌─────────────────────────────────────────────────────┐   │
│  │  Execute PVM instructions deterministically          │   │
│  │  - Call MCP wrappers and skills                     │   │
│  │  - Stream large artifacts efficiently               │   │
│  │  - Log all operations for audit trail               │   │
│  └─────────────────────────────────────────────────────┘   │
└─────────────────────────────────────────────────────────────┘
```

---

## Documents

### Specifications

- **[IR-SCHEMA-SPEC-V1.md](IR-SCHEMA-SPEC-V1.md)** (598 lines)
  - Complete IR schema specification
  - Pilot scenario: E2E OSINT investigation
  - Conceptual model and data structures
  - Concrete JSON examples
  - Elixir type definitions
  - Acceptance criteria

- **[STEP-1-COMPLETE.md](STEP-1-COMPLETE.md)** (370 lines)
  - Step 1 completion report
  - Deliverables summary
  - Implementation statistics
  - Next steps and open questions

### Implementation

**Location**: `apps/prismatic_ir_pvm/lib/ir/`

**Modules**:
- `IR.Case` - Complete workflow DAG representation
- `IR.Node` - Single execution step with constraints
- `IR.Edge` - Dependency and data flow
- `IR.Validator` - Comprehensive validation suite
- `IR.Examples.E2EOSINT` - Concrete E2E OSINT workflow

---

## Pilot Scenario: E2E OSINT Investigation

### Workflow (9 Nodes, 17 Edges)

```
n1_fetch_case (INPUT)
    │
    ├─────────────┬─────────────┐
    ↓             ↓             ↓
n2_email      n3_osint     n4_czech
    │             │             │ (conditional)
    │             │             │
    └──────┬──────┴──────┬──────┘
           ↓             ↓
       n5_risk      n6_identity
           │             │
           └──────┬──────┘
                  ↓
          n7_synthesize (AGGREGATE)
                  │
                  ├───────────┐
                  ↓           ↓
            n8_save    n9_export (SIDE EFFECTS)
```

### Agents Involved

**OSINT Collection** (3 parallel agents):
- `email-intelligence-specialist` - Breaches, reputation, WHOIS
- `osint-engines-specialist` - Multi-engine search, social profiles
- `czech-business-intelligence-specialist` - Czech registry (IČO lookup)

**IR Analysis** (2 parallel agents):
- `risk-intelligence-commander` - Risk assessment and scoring
- `identity-intelligence-commander` - Identity verification

**Report Synthesis**:
- `synthesize_report` operation - Aggregate all IRResults

---

## IR Schema Features

### Node Types

1. **`:input`** - Fetch external data or initial case information
   - Example: `fetch_case_data`, `fetch_external_api`

2. **`:transform`** - Process data through agents or functions (no side effects)
   - Example: `osint_email_intelligence`, `analyze_risk`

3. **`:aggregate`** - Combine multiple inputs into unified output
   - Example: `synthesize_report`, `merge_osint_results`

4. **`:side_effect`** - Persist data or trigger external actions
   - Example: `save_report`, `export_markdown`, `index_search`

5. **`:decision`** - Branch execution based on conditions (optional)
   - Example: `check_risk_threshold`, `validate_data_quality`

### Node Structure

```elixir
%IR.Node{
  id: "n2_email_intelligence",
  kind: :transform,
  name: "Email intelligence (breaches, reputation, WHOIS)",
  op: "osint_email_intelligence",
  params: %{check_breaches: true, check_reputation: true},
  inputs: [%{from: "n1_fetch_case", artifact: "case_identifier"}],
  outputs: [
    %{artifact: "email_breaches", type: :json},
    %{artifact: "email_reputation", type: :json}
  ],
  constraints: %{
    required: true,
    max_retries: 2,
    timeout_ms: 30000,
    idempotent: true
  },
  guards: nil,
  tags: ["agent:email-intelligence-specialist", "mcp:haveibeenpwned"]
}
```

### Validation Rules

**Structural Validation**:
- ✅ All node IDs are unique
- ✅ All edges reference existing nodes
- ✅ All outputs reference existing artifacts

**Artifact Consistency**:
- ✅ All input artifacts are produced by upstream nodes
- ✅ No undefined artifact references

**Graph Properties**:
- ✅ Acyclicity (no cycles in DAG)
- ✅ Reachability (no dead nodes)
- ✅ Source nodes exist (entry points)
- ✅ Sink nodes exist (exit points)

**Constraint Validation**:
- ✅ Timeout bounds (1s - 10min)
- ✅ Max retries bounds (0 - 10)
- ✅ Idempotency declarations

---

## Usage Examples

### Building an IR Case

```elixir
# Build E2E OSINT IR case
{:ok, ir_case} = IR.Examples.E2EOSINT.build()

# Validate IR
:ok = IR.Validator.validate(ir_case)

# Check acyclicity
:ok = IR.Validator.validate_acyclic(ir_case)

# Find source and sink nodes
source_nodes = IR.Validator.source_nodes(ir_case)
sink_nodes = IR.Validator.sink_nodes(ir_case)

# Display workflow graph
IR.Examples.E2EOSINT.workflow_graph() |> IO.puts()
```

### Creating Custom IR Nodes

```elixir
# Input node
input_node = IR.Node.new(
  id: "n1_fetch_data",
  kind: :input,
  name: "Fetch case data",
  op: "fetch_case_data",
  inputs: [],
  outputs: [%{artifact: "case_id", type: :id}],
  constraints: %{required: true, max_retries: 2, timeout_ms: 5000}
)

# Transform node
transform_node = IR.Node.new(
  id: "n2_process_data",
  kind: :transform,
  name: "Process data",
  op: "process_case_data",
  inputs: [%{from: "n1_fetch_data", artifact: "case_id"}],
  outputs: [%{artifact: "processed_data", type: :json}],
  constraints: %{required: true, max_retries: 1, timeout_ms: 30000}
)

# Edge connecting nodes
edge = IR.Edge.new(
  from: "n1_fetch_data",
  to: "n2_process_data",
  artifacts: ["case_id"],
  kind: :data
)
```

---

## Implementation Roadmap

### ✅ Step 1: IR Schema Definition (COMPLETE)

**Duration**: ~2 hours
**Status**: ✅ COMPLETE (2025-11-14)

**Deliverables**:
- [x] IR schema specification document
- [x] Elixir type definitions (Case, Node, Edge)
- [x] IR.Validator module with comprehensive validation
- [x] Concrete E2E OSINT example
- [x] Zero compilation warnings

### ⏳ Step 2: IR Validator & Invariants (NEXT)

**Duration**: 3-4 hours (estimated)
**Status**: PENDING

**Deliverables**:
- [ ] Reachability analysis (dead nodes, unreachable outputs)
- [ ] Type consistency checks (artifact types match)
- [ ] Guard condition parsing and validation
- [ ] Property-based tests (PropCheck)
- [ ] Documentation of validation rules

### ⏳ Step 3: IR → PVM Compiler

**Duration**: 5-6 hours (estimated)
**Status**: PENDING

**Deliverables**:
- [ ] PVM instruction set definition
- [ ] PVM program structure
- [ ] IR → PVM compiler
- [ ] Parallelism and sequencing logic
- [ ] Guard compilation
- [ ] Test suite

### ⏳ Step 4: PVM → CodeExec Integration

**Duration**: 4-5 hours (estimated)
**Status**: PENDING

**Deliverables**:
- [ ] PVM interpreter/executor
- [ ] MCP wrapper integration
- [ ] Artifact streaming
- [ ] Audit logging
- [ ] E2E test with real agents

### ⏳ Step 5: LLM Integration

**Duration**: 3-4 hours (estimated)
**Status**: PENDING

**Deliverables**:
- [ ] Prompt engineering for IR generation
- [ ] Validation and correction loop
- [ ] Metrics collection
- [ ] Example LLM-generated IR cases

---

## Benefits

### 1. Deterministic Execution

**Problem**: LLM-based agents are non-deterministic and hard to debug.

**Solution**: IR + PVM provides deterministic, repeatable execution.
- Same IR + Same Data → Same Result (within reasonable bounds)
- Full audit trail for debugging and compliance

### 2. Separation of Concerns

**Problem**: LLM mixes planning and execution, making it hard to test.

**Solution**: Clear separation of planning (LLM → IR) from execution (PVM → Runtime).
- Test IR generation independently
- Test execution independently
- Optimize each layer separately

### 3. Auditability

**Problem**: LLM decision-making is opaque ("black box").

**Solution**: IR provides complete audit trail.
- Every decision documented in IR
- Every operation logged in execution
- Replay capability for debugging

### 4. Safety & Verification

**Problem**: LLM can generate unsafe operations.

**Solution**: IR validation catches errors before execution.
- Structural validation (graph consistency)
- Constraint validation (timeout, retry bounds)
- Type safety (artifact flow consistency)

### 5. Multi-LLM Support

**Problem**: Different LLMs have different strengths.

**Solution**: IR is LLM-agnostic.
- Use GPT-4 for planning, Claude for reasoning
- Switch LLMs without changing execution
- Benchmark LLMs on IR generation quality

---

## Integration Points

### Existing Prismatic Infrastructure

**Investigations Context** (`apps/prismatic/lib/prismatic/investigations.ex`):
- Orchestrates IR execution via `IR.Runtime.Executor`
- Stores IR cases alongside EpistemicRuns
- Tracks execution progress and artifacts

**MCP Server** (`apps/prismatic_mcp/lib/prismatic/mcp/exec/server.ex`):
- Provides primitives for PVM instruction execution
- Wraps external services (OSINT APIs, databases)
- Handles streaming and backpressure

**Agents** (`apps/prismatic_agents/`):
- Consume IRResults and produce new IRResults
- Coordinate via MCP Blackboard
- Execute OSINT collection and IR analysis

---

## Contributing

### Adding New Node Types

1. Update `IR.Node.kind` type
2. Document node semantics in `IR-SCHEMA-SPEC-V1.md`
3. Add validation rules in `IR.Validator`
4. Create example in `IR.Examples.*`
5. Add tests

### Adding New Validation Rules

1. Add function to `IR.Validator`
2. Integrate into `validate/1` pipeline
3. Add error messages
4. Document rule in spec
5. Add property-based tests

### Adding New IR Examples

1. Create module in `lib/ir/examples/`
2. Follow `IR.Examples.E2EOSINT` structure
3. Provide `build/1` function
4. Include `workflow_graph/0` visualization
5. Validate with `IR.Validator.validate/1`

---

## License

Part of the Prismatic Platform. See root LICENSE file.

---

## References

- **Main Project**: `../../CLAUDE.md`
- **Investigations Domain**: `../../apps/prismatic/lib/prismatic/investigations.ex`
- **MCP Server**: `../../apps/prismatic_mcp/lib/prismatic/mcp/exec/server.ex`
- **Agent Coordination**: `../../apps/prismatic_agents/lib/prismatic_agents/`

---

**Last Updated**: 2025-11-14
**Status**: Step 1 Complete, Step 2 Ready
**Next Command**: "Proceed implementation – Step 2: IR validator & invariants"

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
