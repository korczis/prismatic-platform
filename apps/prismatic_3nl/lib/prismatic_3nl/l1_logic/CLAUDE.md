# CLAUDE.md - L1 Logic Layer

## Overview

The L1 Logic Layer provides formal reasoning capabilities for the Prismatic 3NL system through Prolog integration. It is the foundational layer in the three-tier architecture:

- **L1 Logic Layer** - Formal reasoning and symbolic processing (this layer)
- **L2 Learning Layer** - Deep learning and pattern recognition
- **L3 Language Layer** - Natural language understanding and generation

## Purpose

The L1 Logic Layer enables:

- **Logical Inference** - Prolog-style deductive reasoning
- **Fact Management** - High-performance ETS-backed storage (10K+ facts)
- **Rule Management** - Dynamic rule loading and validation
- **Backtracking** - Complete solution enumeration
- **Explanation Traces** - Human-readable inference explanations
- **Batch Processing** - Concurrent query execution

## Architecture

```
L1 Logic Layer Architecture
+----------------------------------------------------------+
|                    Prismatic3NL.L1Logic                   |
|                      (Main API)                          |
+----------------------------------------------------------+
                           |
           +---------------+---------------+
           |               |               |
+----------v----+ +--------v-------+ +-----v------------+
| PrologEngine  | | InferenceEngine| | RuleManager      |
| - SWI-Prolog  | | - Query        | | - Rule loading   |
| - Pure Elixir | |   processing   | | - Validation     |
+---------------+ | - Batch queries| | - Export         |
        |         | - Tracing      | +------------------+
        |         +----------------+          |
        |                  |                  |
        +--------+---------+---------+--------+
                 |                   |
          +------v------+     +------v------+
          | FactStore   |     | Result Cache|
          | (ETS)       |     | (ETS)       |
          +-------------+     +-------------+
```

## Components

### 1. PrologEngine (`prolog_engine.ex`)

The core Prolog execution engine supporting two backends:

- **Pure Elixir** (default): Uses `PrismaticLogicProlog` for zero external dependencies
- **SWI-Prolog Port**: Erlang port communication with SWI-Prolog

**Key Functions:**
- `assert/3` - Assert facts
- `assert_rule/4` - Assert rules
- `query/4` - Execute queries with backtracking
- `retract/3` - Remove facts/rules

### 2. FactStore (`fact_store.ex`)

ETS-backed high-performance fact storage:

- **First-argument indexing** for fast lookups
- **Concurrent read access** via `read_concurrency: true`
- **Memory limits** with configurable max_facts
- **Export to Prolog** format

**Key Functions:**
- `assert/3` - Store facts
- `get_all/2` - Retrieve all facts for predicate
- `get_by_first_arg/3` - Indexed lookup
- `export/1` - Export to Prolog format

### 3. RuleManager (`rule_manager.ex`)

Dynamic rule management with validation:

- **Rule parsing** from Prolog files
- **Module loading** for Elixir-defined rules
- **Validation** for consistency checking
- **Metadata tracking** including creation time and variables

**Key Functions:**
- `assert_rule/4` - Add rules
- `load/2` - Load from file/module
- `validate/1` - Check rule consistency
- `export/1` - Export to Prolog format

### 4. InferenceEngine (`inference_engine.ex`)

High-level query processing:

- **Backtracking support** for complete solutions
- **Explanation traces** for debugging
- **Batch queries** with parallel execution
- **Consistency verification**

**Key Functions:**
- `query/4` - Execute single query
- `evaluate_with_trace/4` - Query with explanation
- `batch_query/3` - Execute multiple queries
- `verify_consistency/1` - Check knowledge base

## Usage

### Basic Operations

```elixir
# Start the L1 Logic Layer
{:ok, l1} = Prismatic3NL.L1Logic.start_link()

# Assert facts
:ok = L1Logic.assert_fact(l1, :parent, [:tom, :bob])
:ok = L1Logic.assert_fact(l1, :parent, [:tom, :ann])
:ok = L1Logic.assert_fact(l1, :parent, [:bob, :pat])

# Assert rules
:ok = L1Logic.assert_rule(l1, :grandparent, [:X, :Z], [
  {:parent, [:X, :Y]},
  {:parent, [:Y, :Z]}
])

# Query
{:ok, result} = L1Logic.query(l1, :grandparent, [:tom, :X])
# => %{
#   solutions: [%{X: :pat}],
#   success: true,
#   execution_time_ms: 0.5
# }
```

### Rule Evaluation with Traces

```elixir
{:ok, result} = L1Logic.rule_evaluation(l1, :grandparent, [:tom, :pat])
# => %{
#   satisfied: true,
#   explanation: [
#     "grandparent(tom, pat) evaluation:",
#     "  Rule: grandparent(X, Z) :- parent(X, Y), parent(Y, Z)",
#     "  Solutions: X=tom, Y=bob, Z=pat"
#   ]
# }
```

### Batch Inference

```elixir
queries = [
  {:parent, [:tom, :X]},
  {:grandparent, [:tom, :Y]},
  {:sibling, [:bob, :Z]}
]

{:ok, results} = L1Logic.batch_inference(l1, queries, parallel: true)
```

## Performance Requirements

| Metric | Target | Implementation |
|--------|--------|----------------|
| Query Response Time | < 100ms | ETS caching, first-arg indexing |
| Facts in Memory | 10K+ | Configurable max_facts limit |
| Concurrent Queries | Yes | GenServer + ETS read_concurrency |
| Backtracking | Full | Streaming via Elixir Stream |

## Integration Points

### Holy Trinity Integration

The L1 Logic Layer integrates with the Holy Trinity formal verification system:

```elixir
# Via Prismatic.Formal.TrinityBridge
trinity_bridge = TrinityBridge.start_link()

# Prolog inference feeds into Lean4 verification
TrinityBridge.verify_trinity(bridge, %{
  logic_rules: rules,
  theorem_requirements: ["data_integrity_theorem"]
})
```

### NABLA Integration

Connects with NABLA cognitive architecture via `PrismaticNabla.PrologBridge`:

```elixir
# Assert NABLA beliefs as Prolog facts
{:ok, bridge} = PrologBridge.init()
{:ok, bridge} = PrologBridge.assert_beliefs(bridge, beliefs)

# Query for logical contradictions
{:ok, contradictions} = PrologBridge.detect_logical_contradictions(bridge)
```

## Telemetry Events

The L1 Logic Layer emits telemetry events for monitoring:

```elixir
# Query execution
[:prismatic_3nl, :l1_logic, :prolog_engine, :query]
[:prismatic_3nl, :l1_logic, :inference_engine, :query]
[:prismatic_3nl, :l1_logic, :inference_engine, :batch_query]

# Fact/Rule operations
[:prismatic_3nl, :l1_logic, :prolog_engine, :assert]
[:prismatic_3nl, :l1_logic, :prolog_engine, :assert_rule]
[:prismatic_3nl, :l1_logic, :fact_store, :assert]
[:prismatic_3nl, :l1_logic, :rule_manager, :assert_rule]
```

## Configuration

```elixir
# In application.ex
{Prismatic3NL.L1Logic.Supervisor, [
  name: Prismatic3NL.L1Logic.Supervisor,
  prolog_backend: :pure_elixir,  # or :swi_port
  max_facts: 100_000,
  query_timeout: 5_000,
  max_depth: 1_000
]}
```

## Testing

```bash
# Run L1 Logic tests
mix test test/prismatic_3nl/l1_logic/

# Run with alias
mix test.l1

# Run performance tests
mix test --only performance
```

## Files

| File | Purpose |
|------|---------|
| `l1_logic.ex` | Main API module |
| `l1_logic/supervisor.ex` | Supervision tree |
| `l1_logic/prolog_engine.ex` | Prolog backend integration |
| `l1_logic/fact_store.ex` | ETS-backed fact storage |
| `l1_logic/rule_manager.ex` | Rule loading and validation |
| `l1_logic/inference_engine.ex` | Query processing |

## Dependencies

- `prismatic_logic_prolog` - Pure Elixir Prolog engine
- `prismatic_core` - Core platform utilities
- `telemetry` - Observability

## Related Documentation

- **[PrismaticLogicProlog](../../prismatic_logic_prolog/CLAUDE.md)** - Prolog engine implementation
- **[TrinityBridge](../../prismatic/lib/prismatic/formal/trinity_bridge.ex)** - Holy Trinity integration
- **[PrologBridge](../../prismatic_nabla/lib/prismatic_nabla/prolog_bridge.ex)** - NABLA integration

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
