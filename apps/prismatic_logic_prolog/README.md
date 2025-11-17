# PrismaticLogicProlog

A pure Elixir implementation of a Prolog inference engine providing logical reasoning capabilities for the Prismatic Platform.

## Quick Start

```elixir
# Start a knowledge base
{:ok, kb} = PrismaticLogicProlog.start_link()

# Assert facts
PrismaticLogicProlog.assert(kb, {:compound, :parent, [:tom, :bob]})
PrismaticLogicProlog.assert(kb, {:compound, :parent, [:tom, :ann]})
PrismaticLogicProlog.assert(kb, {:compound, :parent, [:bob, :pat]})

# Define rules
head = {:compound, :grandparent, [{:var, "X"}, {:var, "Z"}]}
body = [
  {:compound, :parent, [{:var, "X"}, {:var, "Y"}]},
  {:compound, :parent, [{:var, "Y"}, {:var, "Z"}]}
]
PrismaticLogicProlog.assert_rule(kb, head, body)

# Query
goal = {:compound, :grandparent, [:tom, {:var, "X"}]}
solutions = PrismaticLogicProlog.find_all(kb, goal)
# => [%{"X" => {:atom, :pat}}]
```

## Features

- **Pure Elixir** - No external Prolog dependencies
- **Stream-based backtracking** - Lazy evaluation for efficiency
- **ETS-backed storage** - High-performance in-memory KB
- **First-argument indexing** - Fast clause lookup
- **Telemetry integration** - Full observability
- **Comprehensive tests** - 100% test coverage

## Installation

Add to your `mix.exs`:

```elixir
def deps do
  [
    {:prismatic_logic_prolog, in_umbrella: true}
  ]
end
```

## API

### Knowledge Base Management

```elixir
{:ok, kb} = PrismaticLogicProlog.start_link()
:ok = PrismaticLogicProlog.assert(kb, fact)
:ok = PrismaticLogicProlog.assert_rule(kb, head, body)
:ok = PrismaticLogicProlog.retract(kb, term)
:ok = PrismaticLogicProlog.clear(kb)
```

### Queries

```elixir
# Stream of solutions
stream = PrismaticLogicProlog.query(kb, goal, limit: 10)

# Multiple goals (conjunction)
stream = PrismaticLogicProlog.query_all(kb, [goal1, goal2])

# Count solutions
count = PrismaticLogicProlog.count(kb, goal)

# Check existence
exists? = PrismaticLogicProlog.exists?(kb, goal)

# First solution
{:ok, solution} = PrismaticLogicProlog.find_first(kb, goal)

# All solutions
solutions = PrismaticLogicProlog.find_all(kb, goal)
```

## Term Construction

```elixir
alias PrismaticLogicProlog.Term

# Atoms
Term.atom(:tom)              # => {:atom, :tom}

# Variables
Term.variable("X")           # => {:var, "X"}

# Numbers
Term.number(42)              # => {:number, 42}

# Compounds
Term.compound(:parent, [:tom, :bob])
# => {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]}

# Lists
Term.list([1, 2, 3])         # => [1, 2, 3]
```

## Testing

```bash
# Run all tests
mix test

# With coverage
mix test --cover

# Quality gates
./verify_quality_gates.sh
```

## Documentation

- [CLAUDE.md](CLAUDE.md) - Comprehensive development guide
- [IMPLEMENTATION_SUMMARY.md](IMPLEMENTATION_SUMMARY.md) - Implementation details
- Generated docs: `mix docs`

## Performance

| Operation | Target Latency |
|-----------|---------------|
| Simple Query | <10ms p50 |
| Complex Query | <50ms p50 |
| Fact Assertion | <5ms p50 |
| Unification | <1ms p50 |

## License

See LICENSE file in repository root.
