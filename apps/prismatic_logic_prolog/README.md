# Prismatic Logic Prolog

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)]()
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)]()

**A pure Elixir implementation of a Prolog inference engine providing logical reasoning capabilities for the Prismatic Platform.**

## Navigation

- **[Apps Overview](../README.md)** - All applications
- **[Platform Root](../../README.md)** - Main documentation
- **[CLAUDE.md](./CLAUDE.md)** - Architecture & development guide
- **[IR/PVM](../prismatic_ir_pvm/README.md)** - Workflow compilation
- **[Lean4](../prismatic_lean4/README.md)** - Formal verification

---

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

## AIAD Integration

### Related Agents
- **[prolog-reasoning-specialist](.aiad/agents/)** - Logical inference expertise
- **[trinity-bridge-coordinator](.aiad/agents/)** - Cross-system verification

### Related Commands
- **/prolog** - Execute Prolog queries

### Doctrine Compliance
- **NO MERCY, NO DOUBTS** - Zero-tolerance quality enforcement
- **Trinity Bridge** - Part of formal verification framework
- **NABLA Integration** - Epistemic reasoning support

## Links

- **[CLAUDE.md](./CLAUDE.md)** - Detailed architecture
- **[IR/PVM](../prismatic_ir_pvm/README.md)** - Workflow engine
- **[Lean4](../prismatic_lean4/README.md)** - Theorem proving
- **[Agent Registry](../../.claude/AGENT_REGISTRY.md)** - All 393 agents
- **[Command Registry](../../.claude/COMMAND_REGISTRY.md)** - All 189 commands

---

*Part of [Prismatic Platform](../../README.md) - Enterprise-grade AI Infrastructure*

## License

See LICENSE file in repository root.
