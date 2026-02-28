# Session IR Generator - Quick Start Guide

Convert Claude Code session context files into executable IR (Intermediate Representation) graphs.

---

## Installation

Already installed in `apps/prismatic_claude/lib/prismatic_claude/session_context/`.

No additional dependencies required (uses existing IR/PVM system).

---

## Quick Start

### Basic Usage

```elixir
alias PrismaticClaude.SessionContext.IRGenerator

# From markdown string
markdown = File.read!(".claude/session-context/2025-11-17-session.md")
{:ok, ir_case} = IRGenerator.from_markdown(markdown)

# From file path
{:ok, ir_case} = IRGenerator.from_file(".claude/session-context/2025-11-17-session.md")

# From compressed summary
{:ok, summary, _meta} = Compressor.compress(markdown)
{:ok, ir_case} = IRGenerator.from_summary(summary)

# Batch process multiple files
files = Path.wildcard(".claude/session-context/2025-11-*.md")
{:ok, ir_cases} = IRGenerator.batch_generate(files)
```

### Custom Options

```elixir
# Custom case ID
{:ok, ir_case} = IRGenerator.from_markdown(markdown,
  case_id: "custom-session-001"
)

# Custom pilot scenario
{:ok, ir_case} = IRGenerator.from_markdown(markdown,
  pilot_scenario: "custom_scenario_v1"
)

# Add custom tags
{:ok, ir_case} = IRGenerator.from_markdown(markdown,
  tags: ["production", "critical"]
)

# Skip validation (not recommended)
{:ok, ir_case} = IRGenerator.from_markdown(markdown,
  validate: false
)
```

---

## Output Structure

### IR.Case

```elixir
%IR.Case{
  case_id: "session-ir-2025-11-17-001",
  version: "1.0.0",
  pilot_scenario: "session_context_2025_11_17_test_mission",
  created_at: ~U[2025-11-17 12:00:00Z],
  metadata: %{
    author: :llm,
    source: "session_context",
    session_date: "2025-11-17",
    agent: "test-agent",
    mission: "Test Mission",
    status: "✅ COMPLETE",
    tags: ["session:context", "agent:test-agent"]
  },
  nodes: [...],
  edges: [...],
  outputs: [...]
}
```

### Nodes

```elixir
# Example session_start node
%IR.Node{
  id: "session_start",
  kind: :input,
  name: "Session Start: Test Mission",
  op: "session_context.session_start",
  params: %{
    date: "2025-11-17",
    mission: "Test Mission",
    agent: "test-agent"
  },
  inputs: [],
  outputs: [%{artifact: "session_start_result", type: :json}],
  constraints: %{
    required: true,
    max_retries: 0,
    timeout_ms: 1000,
    idempotent: true
  },
  tags: ["session:context", "phase:init"]
}

# Example action node
%IR.Node{
  id: "action_1",
  kind: :transform,
  name: "action: Created test file",
  op: "session_context.action",
  params: %{
    description: "Created test file",
    index: 1
  },
  inputs: [],
  outputs: [%{artifact: "action_result", type: :json}],
  constraints: %{
    required: true,
    max_retries: 0,
    timeout_ms: 5000,
    idempotent: false
  },
  tags: ["session:context", "execution:action"]
}
```

### Edges

```elixir
# Sequence edge (temporal ordering)
%IR.Edge{
  from: "session_start",
  to: "objective_1",
  artifacts: ["session_state"],
  kind: :control,
  conditions: nil
}

# Dependency edge (logical dependency)
%IR.Edge{
  from: "file_change_1",
  to: "quality_check_1",
  artifacts: ["prerequisite_data"],
  kind: :control,
  conditions: nil
}
```

---

## Node Types (14 types)

### Session Lifecycle

- **session_start** (input) - Session initialization
- **session_end** (input) - Session completion

### Mission Execution

- **objective** (input) - Mission objectives
- **action** (transform) - Actions taken
- **decision** (decision) - Strategic decisions

### Artifacts

- **file_change** (transform) - File modifications

### Tracking

- **ticket_create** (side_effect) - TODO/PLAT ticket creation
- **ticket_complete** (side_effect) - TODO/PLAT ticket completion

### Validation

- **quality_check** (transform) - Quality gates
- **benchmark** (transform) - Performance benchmarks
- **test_run** (transform) - Test suite execution

### Version Control

- **git_commit** (side_effect) - Git commit operations
- **git_push** (side_effect) - Git push operations

### Multi-Agent

- **squad_deploy** (aggregate) - Squad deployment coordination

---

## Edge Types (8 types)

### Control Flow

- **sequence** - Temporal ordering (A happened before B)
- **dependency** - Logical dependency (B requires A)
- **triggers** - Event triggering (A triggered B)
- **blocks** - Blocking relationship (A blocks B)

### Data Flow

- **impact** - Causal impact (A influenced B)
- **related** - Contextual relationship
- **validates** - Validation relationship
- **implements** - Implementation relationship

---

## Common Patterns

### Analyze Session Workflow

```elixir
{:ok, ir_case} = IRGenerator.from_file("session.md")

# Get all action nodes
actions = Enum.filter(ir_case.nodes, fn node ->
  String.starts_with?(node.id, "action_")
end)

# Get all quality check nodes
quality_checks = Enum.filter(ir_case.nodes, fn node ->
  String.starts_with?(node.id, "quality_check_")
end)

# Count node types
node_types = Enum.frequencies_by(ir_case.nodes, & &1.kind)
# => %{input: 3, transform: 8, side_effect: 2, decision: 1, aggregate: 0}
```

### Visualize Session Graph

```elixir
{:ok, ir_case} = IRGenerator.from_file("session.md")

# Export to DOT format (Graphviz)
dot = """
digraph session {
#{Enum.map(ir_case.nodes, fn node ->
  "  #{node.id} [label=\"#{node.name}\"];"
end) |> Enum.join("\n")}

#{Enum.map(ir_case.edges, fn edge ->
  "  #{edge.from} -> #{edge.to};"
end) |> Enum.join("\n")}
}
"""

File.write!("session.dot", dot)
# Then: dot -Tpng session.dot -o session.png
```

### Validate Session Graph

```elixir
{:ok, ir_case} = IRGenerator.from_file("session.md")

# Validate IR structure
case IR.Case.validate(ir_case) do
  :ok ->
    IO.puts("✅ Valid IR graph")
  {:error, errors} ->
    IO.puts("❌ Invalid IR: #{inspect(errors)}")
end

# Check for cycles
case has_cycle?(ir_case.nodes, ir_case.edges) do
  false -> IO.puts("✅ Acyclic graph (DAG)")
  true -> IO.puts("❌ Graph contains cycles")
end
```

### Compile to PVM

```elixir
{:ok, ir_case} = IRGenerator.from_file("session.md")

# Compile to PVM bytecode
{:ok, program} = PVM.Compiler.compile(ir_case)

# Execute through PVM
{:ok, runtime} = PVM.Runtime.new(program)
{:ok, result} = PVM.Runtime.execute(runtime)
```

---

## Session Markdown Format

The IR generator expects session markdown with these sections:

```markdown
# Session Title

**Date**: 2025-11-17
**Mission**: Mission description
**Agent**: agent-name
**Status**: ✅ COMPLETE

## Objective

Session objective description

## Actions

1. Action 1
2. Action 2
3. Action 3

## Decisions

- Decision 1
- Decision 2

## Files Modified

- path/to/file1.ex
- path/to/file2.exs

## Files Created

- path/to/new/file.ex

## Tickets Created

- PLAT-001: Description
- PLAT-002: Description

## Tickets Completed

- PLAT-001

## Quality Checks

- mix compile --warnings-as-errors
- mix test
- mix credo --strict

## Git Operations

- git commit -m "feat: Add feature X"

## Squad Deployments

- ECHO Squad
- QA Squad

## Benchmarks

- Performance benchmark
- Memory benchmark

## Test Runs

- Unit tests: 50 passing
- Integration tests: 12 passing

## Deliverables

- Deliverable 1
- Deliverable 2
```

---

## API Reference

### IRGenerator Module

#### from_markdown/2

Convert markdown string to IR.Case.

**Parameters**:
- `markdown` (String.t) - Session markdown content
- `opts` (Keyword.t) - Options (case_id, pilot_scenario, tags, validate)

**Returns**:
- `{:ok, IR.Case.t}` - Success
- `{:error, term}` - Failure

#### from_file/2

Load session file and generate IR.Case.

**Parameters**:
- `file_path` (String.t) - Path to session markdown file
- `opts` (Keyword.t) - Options

**Returns**:
- `{:ok, IR.Case.t}` - Success
- `{:error, term}` - Failure

#### from_summary/2

Generate IR.Case from compressed summary.

**Parameters**:
- `summary` (String.t) - Compressed session markdown
- `opts` (Keyword.t) - Options

**Returns**:
- `{:ok, IR.Case.t}` - Success
- `{:error, term}` - Failure

#### batch_generate/2

Generate IR.Case for multiple files.

**Parameters**:
- `file_paths` ([String.t]) - List of session file paths
- `opts` (Keyword.t) - Options

**Returns**:
- `{:ok, [IR.Case.t]}` - Success (all files)
- `{:error, [{String.t, {:error, term}}]}` - Partial/complete failure

---

## Testing

### Run Tests

```bash
# All IR generator tests
mix test apps/prismatic_claude/test/prismatic_claude/session_context/ir_generator*

# Specific test module
mix test apps/prismatic_claude/test/prismatic_claude/session_context/ir_generator_test.exs

# With coverage
mix test --cover apps/prismatic_claude/test/prismatic_claude/session_context/ir_generator*
```

### Test Fixtures

Real session fixtures are used in tests:

```elixir
# Simple session
markdown = """
# Simple Session
**Date**: 2025-11-17
## Objective
Test objective
## Actions
1. Action 1
"""

# Complex multi-agent session
markdown = """
# Multi-Agent Session
**Date**: 2025-11-16
## Squad Deployments
- ECHO Squad
- QA Squad
## Benchmarks
- Performance validation
"""
```

---

## Troubleshooting

### Issue: Empty nodes/edges

**Problem**: Generated IR has no nodes or minimal edges

**Solution**: Ensure session markdown has proper section headers (## Objective, ## Actions, etc.)

### Issue: Validation failure

**Problem**: IR.Case.validate/1 returns error

**Solution**: Check that all nodes have unique IDs and all edges reference valid nodes

### Issue: Cycle detected

**Problem**: Topological sort fails with :graph_contains_cycle

**Solution**: Review edge creation logic - sessions should naturally form DAGs

### Issue: Missing node types

**Problem**: Some session elements not appearing in nodes

**Solution**: Check that session markdown sections match expected names (case-sensitive)

---

## Performance

### Benchmarks

- Simple session (5-10 nodes): <10ms
- Complex session (20-30 nodes): <50ms
- Batch generation (100 sessions): <5s

### Optimization Tips

1. Use `from_summary/2` for compressed sessions (10x smaller)
2. Use `batch_generate/2` for multiple files (parallel processing)
3. Disable validation for trusted inputs (validate: false)
4. Cache parsed IR for repeated analysis

---

## Integration

### With Session Compressor

```elixir
# Compress then generate IR
markdown = File.read!("large-session.md")
{:ok, summary, _meta} = Compressor.compress(markdown)
{:ok, ir_case} = IRGenerator.from_summary(summary)
```

### With PVM Compiler

```elixir
# Generate IR then compile to PVM
{:ok, ir_case} = IRGenerator.from_file("session.md")
{:ok, program} = PVM.Compiler.compile(ir_case)
{:ok, runtime} = PVM.Runtime.new(program)
```

### With IR Validator

```elixir
# Generate and validate
{:ok, ir_case} = IRGenerator.from_file("session.md")
:ok = IR.Case.validate(ir_case)
```

---

## Contributing

### Adding New Node Types

1. Add type to `NodeTypes.all/0`
2. Implement `to_ir_kind/1` mapping
3. Implement `to_operation/1` naming
4. Implement `default_constraints/1`
5. Implement `default_tags/1`
6. Update `GraphBuilder` to extract contexts
7. Add tests to `node_types_test.exs`

### Adding New Edge Types

1. Add type to `EdgeTypes.all/0`
2. Implement `to_ir_kind/1` mapping
3. Implement `weight/1`, `critical?/1`, `directionality/1`
4. Implement `default_artifact/1`, `description/1`
5. Update `GraphBuilder` edge inference
6. Add tests to `edge_types_test.exs`

---

## Resources

- **Implementation**: `apps/prismatic_claude/lib/prismatic_claude/session_context/ir_generator.ex`
- **Tests**: `apps/prismatic_claude/test/prismatic_claude/session_context/ir_generator_test.exs`
- **Session Context**: `.claude/session-context/2025-11-17-plat-102-session-ir-generator-phase1-session.md`
- **Report**: `.claude/reports/2025-11-17-plat-102-session-ir-generator-implementation-report.md`

---

## License

Part of Prismatic Platform. See main project LICENSE.

---

**Last Updated**: 2025-11-17
**Version**: 1.0.0 (Phase 1)
**Status**: Production Ready

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
