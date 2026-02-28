# CLAUDE.md - Prismatic Logic Prolog (Pure Elixir)

## Overview

`prismatic_logic_prolog` is a **pure Elixir implementation** of a Prolog inference engine, providing logical reasoning capabilities as a first-class citizen of the Prismatic Platform. This implementation requires **no external dependencies** (no SWI-Prolog, no GNU Prolog) and integrates seamlessly with the platform's trait-based storage system.

## Purpose

This application provides:

- **Term representation** - Complete Prolog term system (atoms, variables, compounds, lists)
- **Unification algorithm** - Pattern matching with occurs check
- **Knowledge base** - GenServer-based fact and rule storage with ETS backing
- **SLD resolution** - Goal resolution with backtracking
- **Query engine** - Streaming solution generation with lazy evaluation
- **Storage integration** - Full integration with Prismatic Storage traits

## Architecture

### Key Components

#### 1. Term System (`PrismaticLogicProlog.Term`)

Representation of Prolog terms in Elixir:

```elixir
# Atoms
:tom, :bob, :parent

# Variables
{:var, "X"}, {:var, "Person"}

# Numbers
42, 3.14

# Compound terms
{:parent, [:tom, :bob]}
{:grandparent, [{:var, "X"}, {:var, "Z"}]}

# Lists
[1, 2, 3]
[{:var, "H"} | {:var, "T"}]  # List with tail
```

#### 2. Unification (`PrismaticLogicProlog.Unification`)

Classic unification algorithm with occurs check:

```elixir
# Unify variable with atom
{:ok, %{"X" => :tom}} = Unification.unify({:var, "X"}, :tom)

# Unify compound terms
{:ok, %{"X" => :tom, "Y" => :bob}} = Unification.unify(
  {:parent, [{:var, "X"}, {:var, "Y"}]},
  {:parent, [:tom, :bob]}
)

# Failed unification
{:error, :no_unification} = Unification.unify(:tom, :bob)

# Occurs check prevents infinite structures
{:error, :occurs_check} = Unification.unify({:var, "X"}, {:f, [{:var, "X"}]})
```

#### 3. Knowledge Base (`PrismaticLogicProlog.KnowledgeBase`)

GenServer managing facts and rules with ETS backing:

```elixir
# Start knowledge base
{:ok, kb} = KnowledgeBase.start_link()

# Assert facts
:ok = KnowledgeBase.assert_fact(kb, {:parent, [:tom, :bob]})
:ok = KnowledgeBase.assert_fact(kb, {:parent, [:tom, :ann]})

# Assert rules
:ok = KnowledgeBase.assert_rule(
  kb,
  {:grandparent, [{:var, "X"}, {:var, "Z"}]},  # Head
  [
    {:parent, [{:var, "X"}, {:var, "Y"}]},      # Body goal 1
    {:parent, [{:var, "Y"}, {:var, "Z"}]}       # Body goal 2
  ]
)

# Query
{:ok, stream} = KnowledgeBase.query(kb, {:parent, [:tom, {:var, "X"}]})
solutions = Enum.to_list(stream)
# => [%{"X" => :bob}, %{"X" => :ann}]
```

#### 4. Resolution Engine (`PrismaticLogicProlog.Resolution`)

SLD resolution with backtracking:

```elixir
# Resolve goals with backtracking
{:ok, stream} = Resolution.resolve(kb, goal, opts)

# Options:
#  max_depth: 1_000           # Maximum recursion depth
#  timeout: 5_000             # Query timeout (ms)
#  max_solutions: :infinity   # Solution limit
#  strategy: :depth_first     # :depth_first | :breadth_first
```

#### 5. Query Engine (`PrismaticLogicProlog.QueryEngine`)

Public API with streaming results:

```elixir
# Simple query
{:ok, stream} = PrismaticLogicProlog.query(kb, {:parent, [:tom, {:var, "X"}]})

# With options
{:ok, stream} = PrismaticLogicProlog.query(
  kb,
  {:ancestor, [:tom, {:var, "X"}]},
  max_solutions: 10,
  timeout: 5_000
)

# Count solutions
{:ok, 3} = PrismaticLogicProlog.count(kb, {:parent, [:tom, {:var, "X"}]})

# Check existence
{:ok, true} = PrismaticLogicProlog.exists?(kb, {:parent, [:tom, :bob]})
```

## Implementation Details

### Backtracking as Streaming

Prolog's backtracking is implemented using Elixir's Stream abstraction:

```elixir
# Solutions are generated lazily
stream = PrismaticLogicProlog.query(kb, goal)

# Only compute what you need
first_solution = Enum.at(stream, 0)
first_10 = Enum.take(stream, 10)

# Or process all solutions
Enum.each(stream, fn solution ->
  IO.inspect(solution, label: "Solution")
end)
```

### First-Argument Indexing

For performance, clauses are indexed by their first argument:

```elixir
# These facts are indexed:
parent(tom, bob).    # Index: {:parent, :tom}
parent(tom, ann).    # Index: {:parent, :tom}
parent(bob, pat).    # Index: {:parent, :bob}

# Query: parent(tom, ?X)
# → Only matches clauses with first argument = tom
# → Avoids scanning all parent/2 clauses
```

### ETS Backing Store

Knowledge base uses ETS for efficient in-memory storage:

- **Facts table**: `:set` type for unique facts
- **Rules table**: `:bag` type for multiple rule definitions
- **Index table**: First-argument indexing for fast lookups

## Performance Characteristics

### Latency Targets

| Operation | Target |
|-----------|--------|
| **Simple Query** (1-2 predicates) | <10ms p50, <100ms p95 |
| **Complex Query** (3-5 predicates) | <50ms p50, <500ms p95 |
| **Fact Assertion** | <5ms p50, <50ms p95 |
| **Unification** | <1ms p50, <10ms p95 |

### Throughput Targets

| Operation | Target |
|-----------|--------|
| **Simple Queries** | >10,000/sec |
| **Fact Assertions** | >50,000/sec |
| **Unifications** | >100,000/sec |

### Resource Limits

| Resource | Default Limit | Configurable |
|----------|---------------|--------------|
| **Max Recursion Depth** | 1,000 | Yes |
| **Max Backtracking Steps** | 100,000 | Yes |
| **Query Timeout** | 5,000ms | Yes |
| **Max Solutions** | 10,000 | Yes |

## Usage Examples

### Family Tree Reasoning

```elixir
# Setup knowledge base
{:ok, kb} = PrismaticLogicProlog.start_link()

# Assert facts
PrismaticLogicProlog.assert(kb, {:parent, [:tom, :bob]})
PrismaticLogicProlog.assert(kb, {:parent, [:tom, :ann]})
PrismaticLogicProlog.assert(kb, {:parent, [:bob, :pat]})

# Assert rules
PrismaticLogicProlog.assert_rule(
  kb,
  {:grandparent, [{:var, "X"}, {:var, "Z"}]},
  [
    {:parent, [{:var, "X"}, {:var, "Y"}]},
    {:parent, [{:var, "Y"}, {:var, "Z"}]}
  ]
)

# Query
{:ok, stream} = PrismaticLogicProlog.query(kb, {:grandparent, [:tom, {:var, "X"}]})
Enum.to_list(stream)
# => [%{"X" => :pat}]
```

### List Operations

```elixir
# Define append/3
PrismaticLogicProlog.assert(kb, {:append, [[], {:var, "L"}, {:var, "L"}]})
PrismaticLogicProlog.assert_rule(
  kb,
  {:append, [[{:var, "H"} | {:var, "T"}], {:var, "L"}, [{:var, "H"} | {:var, "R"}]]},
  [{:append, [{:var, "T"}, {:var, "L"}, {:var, "R"}]}]
)

# Query: append([1,2], [3,4], ?X)
{:ok, stream} = PrismaticLogicProlog.query(
  kb,
  {:append, [[1, 2], [3, 4], {:var, "X"}]}
)
[%{"X" => [1, 2, 3, 4]}] = Enum.to_list(stream)

# Query: append(?X, ?Y, [1,2,3])
# Generates all possible splits
{:ok, stream} = PrismaticLogicProlog.query(
  kb,
  {:append, [{:var, "X"}, {:var, "Y"}, [1, 2, 3]]}
)
solutions = Enum.to_list(stream)
# => [
#   %{"X" => [], "Y" => [1,2,3]},
#   %{"X" => [1], "Y" => [2,3]},
#   %{"X" => [1,2], "Y" => [3]},
#   %{"X" => [1,2,3], "Y" => []}
# ]
```

## Dependencies

- **prismatic_storage_core** - Core trait system (in umbrella)
- **propcheck** - Property-based testing
- **stream_data** - Test data generation
- **ex_doc** - Documentation generation
- **credo** - Code quality
- **dialyxir** - Static analysis

## Testing

### Unit Tests

```bash
# Run all tests
mix test

# Run with coverage
mix test --cover

# Run specific test file
mix test test/prismatic_logic_prolog/term_test.exs
```

### Property-Based Tests

```bash
# Run property tests
mix test test/prismatic_logic_prolog/property --only property

# Individual property tests
mix test test/prismatic_logic_prolog/property/unification_property_test.exs
```

### Contract Tests

```bash
# Verify trait compliance
mix test test/prismatic_logic_prolog/contract_test.exs
```

## Development Guidelines

### Adding New Built-in Predicates

1. Define predicate in `lib/prismatic_logic_prolog/builtins.ex`
2. Add tests in `test/prismatic_logic_prolog/builtins_test.exs`
3. Update documentation
4. Add property tests if applicable

### Performance Optimization

- Use first-argument indexing
- Limit recursion depth
- Enable query timeouts
- Use streaming for large result sets

### Error Handling

- **Graceful degradation** - Continue with partial results
- **Clear error messages** - Actionable information
- **Timeout protection** - Prevent infinite loops
- **Resource limits** - Prevent memory exhaustion

## Links

- **[Main Project Documentation](../../CLAUDE.md)** - Overall project architecture
- **[Architecture Design](.claude/architecture/prolog-integration/ARCHITECTURE.md)** - Strategic design
- **[Storage Design](.claude/architecture/prolog-integration/STORAGE-DESIGN.md)** - Trait integration
- **[Testing Strategy](.claude/architecture/prolog-integration/TESTING-STRATEGY.md)** - Test requirements

## Future Enhancements

### Planned Features

- **Cut operator (!)** - Prune search space
- **Negation as failure** - Classical negation
- **Arithmetic evaluation** - `is/2` operator
- **Constraint solving** - CLP(FD) integration
- **Tabling** - Memoization for recursive queries

### Performance Improvements

- **Compiled queries** - Pre-compile query plans
- **Parallel backtracking** - Explore search space in parallel
- **Incremental indexing** - Dynamic index updates
- **Query optimization** - Reorder goals for efficiency

---

_This documentation describes the pure Elixir Prolog engine implementation for the Prismatic Platform._

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
