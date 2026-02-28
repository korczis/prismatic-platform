# Migration Guide: From SWI-Prolog to PrismaticLogicProlog

**Version**: 1.0.0
**Last Updated**: 2025-11-17

---

## Table of Contents

1. [Overview](#overview)
2. [Key Differences](#key-differences)
3. [Syntax Mapping](#syntax-mapping)
4. [Code Examples](#code-examples)
5. [Migration Checklist](#migration-checklist)
6. [Common Patterns](#common-patterns)
7. [Limitations](#limitations)
8. [Integration Strategies](#integration-strategies)

---

## Overview

This guide helps you migrate from traditional Prolog systems (SWI-Prolog, GNU Prolog) to PrismaticLogicProlog, a pure Elixir implementation.

### Why Migrate?

- **No external dependencies** - Pure Elixir implementation
- **Elixir ecosystem integration** - Seamless with Phoenix, Ecto, etc.
- **Modern concurrency** - Leverage BEAM/OTP capabilities
- **First-class streams** - Lazy backtracking with Elixir streams
- **Telemetry integration** - Built-in observability
- **Type safety** - Leverages Elixir's type system

### Migration Effort

| Complexity | Effort | Timeline |
|-----------|--------|----------|
| Simple rules/facts | Low | Hours |
| Complex logic | Medium | Days |
| Full system | High | Weeks |

---

## Key Differences

### 1. Term Representation

**SWI-Prolog**:
```prolog
% Atoms are bare identifiers
tom, bob, parent

% Variables start with uppercase
X, Person, _

% Compounds use functors
parent(tom, bob)
```

**PrismaticLogicProlog**:
```elixir
# Atoms are tagged tuples
{:atom, :tom}, {:atom, :bob}, {:atom, :parent}

# Variables are tagged with names
{:var, "X"}, {:var, "Person"}, {:var, "_"}

# Compounds are tagged tuples
{:compound, :parent, [{:atom, :tom}, {:atom, :bob}]}
```

### 2. Knowledge Base Management

**SWI-Prolog**:
```prolog
% Assert facts dynamically
?- assert(parent(tom, bob)).

% Assert rules
?- assert((grandparent(X, Z) :- parent(X, Y), parent(Y, Z))).

% Query
?- parent(tom, X).
```

**PrismaticLogicProlog**:
```elixir
# Start knowledge base
{:ok, kb} = PrismaticLogicProlog.start_link()

# Assert facts
PrismaticLogicProlog.assert(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})

# Assert rules
PrismaticLogicProlog.assert_rule(
  kb,
  {:compound, :grandparent, [{:var, "X"}, {:var, "Z"}]},
  [
    {:compound, :parent, [{:var, "X"}, {:var, "Y"}]},
    {:compound, :parent, [{:var, "Y"}, {:var, "Z"}]}
  ]
)

# Query
solutions = PrismaticLogicProlog.query(kb, {:compound, :parent, [{:atom, :tom}, {:var, "X"}]})
|> Enum.to_list()
```

### 3. Backtracking

**SWI-Prolog**:
```prolog
% Interactive backtracking with ';'
?- parent(tom, X).
X = bob ;
X = ann.
```

**PrismaticLogicProlog**:
```elixir
# Stream-based backtracking
stream = PrismaticLogicProlog.query(kb, {:compound, :parent, [{:atom, :tom}, {:var, "X"}]})

# Get all solutions
Enum.to_list(stream)
# => [%{"X" => {:atom, :bob}}, %{"X" => {:atom, :ann}}]

# Or process lazily
stream
|> Enum.take(1)  # Only first solution
|> Enum.each(fn solution -> IO.inspect(solution) end)
```

---

## Syntax Mapping

### Facts

| SWI-Prolog | PrismaticLogicProlog |
|-----------|---------------------|
| `parent(tom, bob).` | `{:compound, :parent, [{:atom, :tom}, {:atom, :bob}]}` |
| `male(tom).` | `{:compound, :male, [{:atom, :tom}]}` |
| `age(tom, 42).` | `{:compound, :age, [{:atom, :tom}, {:number, 42}]}` |

### Rules

**SWI-Prolog**:
```prolog
grandparent(X, Z) :- parent(X, Y), parent(Y, Z).
```

**PrismaticLogicProlog**:
```elixir
PrismaticLogicProlog.assert_rule(
  kb,
  {:compound, :grandparent, [{:var, "X"}, {:var, "Z"}]},
  [
    {:compound, :parent, [{:var, "X"}, {:var, "Y"}]},
    {:compound, :parent, [{:var, "Y"}, {:var, "Z"}]}
  ]
)
```

### Lists

| SWI-Prolog | PrismaticLogicProlog |
|-----------|---------------------|
| `[1, 2, 3]` | `[{:number, 1}, {:number, 2}, {:number, 3}]` |
| `[H\|T]` | `[{:var, "H"} \| {:var, "T"}]` |
| `[]` | `[]` |

### Queries

| SWI-Prolog | PrismaticLogicProlog |
|-----------|---------------------|
| `?- parent(tom, X).` | `PrismaticLogicProlog.query(kb, {:compound, :parent, [{:atom, :tom}, {:var, "X"}]})` |
| `?- parent(tom, X), male(X).` | `PrismaticLogicProlog.query_all(kb, [goal1, goal2])` |

---

## Code Examples

### Example 1: Family Tree

**SWI-Prolog**:
```prolog
% Facts
parent(tom, bob).
parent(tom, ann).
parent(bob, pat).

% Rules
grandparent(X, Z) :- parent(X, Y), parent(Y, Z).

% Query
?- grandparent(tom, X).
X = pat.
```

**PrismaticLogicProlog**:
```elixir
{:ok, kb} = PrismaticLogicProlog.start_link()

# Facts
PrismaticLogicProlog.assert(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
PrismaticLogicProlog.assert(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :ann}]})
PrismaticLogicProlog.assert(kb, {:compound, :parent, [{:atom, :bob}, {:atom, :pat}]})

# Rules
PrismaticLogicProlog.assert_rule(
  kb,
  {:compound, :grandparent, [{:var, "X"}, {:var, "Z"}]},
  [
    {:compound, :parent, [{:var, "X"}, {:var, "Y"}]},
    {:compound, :parent, [{:var, "Y"}, {:var, "Z"}]}
  ]
)

# Query
solutions = PrismaticLogicProlog.find_all(kb, {:compound, :grandparent, [{:atom, :tom}, {:var, "X"}]})
# => [%{"X" => {:atom, :pat}}]
```

### Example 2: List Operations

**SWI-Prolog**:
```prolog
% append/3
append([], L, L).
append([H|T], L, [H|R]) :- append(T, L, R).

% Query
?- append([1,2], [3,4], X).
X = [1, 2, 3, 4].
```

**PrismaticLogicProlog**:
```elixir
{:ok, kb} = PrismaticLogicProlog.start_link()

# Base case
PrismaticLogicProlog.assert(
  kb,
  {:compound, :append, [[], {:var, "L"}, {:var, "L"}]}
)

# Recursive case
PrismaticLogicProlog.assert_rule(
  kb,
  {:compound, :append, [
    [{:var, "H"} | {:var, "T"}],
    {:var, "L"},
    [{:var, "H"} | {:var, "R"}]
  ]},
  [{:compound, :append, [{:var, "T"}, {:var, "L"}, {:var, "R"}]}]
)

# Query
solutions = PrismaticLogicProlog.find_all(
  kb,
  {:compound, :append, [
    [{:number, 1}, {:number, 2}],
    [{:number, 3}, {:number, 4}],
    {:var, "X"}
  ]},
  max_depth: 100
)
# => [%{"X" => [{:number, 1}, {:number, 2}, {:number, 3}, {:number, 4}]}]
```

### Example 3: Recursive Rules

**SWI-Prolog**:
```prolog
% ancestor/2
ancestor(X, Y) :- parent(X, Y).
ancestor(X, Z) :- parent(X, Y), ancestor(Y, Z).

% Query
?- ancestor(tom, X).
X = bob ;
X = ann ;
X = pat.
```

**PrismaticLogicProlog**:
```elixir
{:ok, kb} = PrismaticLogicProlog.start_link()

# Facts
PrismaticLogicProlog.assert(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
PrismaticLogicProlog.assert(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :ann}]})
PrismaticLogicProlog.assert(kb, {:compound, :parent, [{:atom, :bob}, {:atom, :pat}]})

# Base case
PrismaticLogicProlog.assert_rule(
  kb,
  {:compound, :ancestor, [{:var, "X"}, {:var, "Y"}]},
  [{:compound, :parent, [{:var, "X"}, {:var, "Y"}]}]
)

# Recursive case
PrismaticLogicProlog.assert_rule(
  kb,
  {:compound, :ancestor, [{:var, "X"}, {:var, "Z"}]},
  [
    {:compound, :parent, [{:var, "X"}, {:var, "Y"}]},
    {:compound, :ancestor, [{:var, "Y"}, {:var, "Z"}]}
  ]
)

# Query
solutions = PrismaticLogicProlog.find_all(
  kb,
  {:compound, :ancestor, [{:atom, :tom}, {:var, "X"}]},
  max_depth: 100
)
# => [%{"X" => {:atom, :bob}}, %{"X" => {:atom, :ann}}, %{"X" => {:atom, :pat}}]
```

---

## Migration Checklist

### Phase 1: Preparation
- [ ] Inventory existing Prolog codebase
- [ ] Identify dependencies on SWI-specific features
- [ ] List arithmetic/built-in predicates used
- [ ] Document current query patterns
- [ ] Set up test cases

### Phase 2: Conversion
- [ ] Convert facts to tagged tuple format
- [ ] Convert rules to assert_rule calls
- [ ] Update variable naming (uppercase → strings)
- [ ] Translate queries to Elixir API
- [ ] Add max_depth to recursive queries

### Phase 3: Testing
- [ ] Verify fact assertions
- [ ] Test rule inference
- [ ] Compare query results
- [ ] Performance benchmarking
- [ ] Edge case testing

### Phase 4: Integration
- [ ] Integrate with Elixir application
- [ ] Add telemetry handlers
- [ ] Configure timeouts and limits
- [ ] Set up monitoring
- [ ] Document API usage

### Phase 5: Optimization
- [ ] Profile query performance
- [ ] Optimize goal ordering
- [ ] Add indexing hints
- [ ] Cache frequent queries
- [ ] Monitor memory usage

---

## Common Patterns

### Pattern 1: Loading from .pl Files

**Helper function to parse simple Prolog**:

```elixir
defmodule PrologLoader do
  def load_file(kb, path) do
    File.read!(path)
    |> String.split("\n")
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == "" or String.starts_with?(&1, "%")))
    |> Enum.each(&parse_and_assert(kb, &1))
  end

  defp parse_and_assert(kb, line) do
    # Simplified parser - extend as needed
    # This is a basic example
    # Full implementation would need proper parsing
  end
end
```

### Pattern 2: Hybrid Approach

Use Elixir for computation, Prolog for logic:

```elixir
defmodule HybridSystem do
  def run_query(kb, goal) do
    # Use Prolog for logical inference
    solutions = PrismaticLogicProlog.find_all(kb, goal)

    # Use Elixir for computation
    Enum.map(solutions, fn solution ->
      # Process solution with Elixir
      compute_result(solution)
    end)
  end

  defp compute_result(solution) do
    # Elixir computation here
    solution
  end
end
```

### Pattern 3: Gradual Migration

Migrate incrementally:

```elixir
defmodule Migration do
  # Phase 1: Simple facts
  def migrate_facts(kb) do
    legacy_facts()
    |> Enum.each(&PrismaticLogicProlog.assert(kb, &1))
  end

  # Phase 2: Simple rules
  def migrate_rules(kb) do
    legacy_rules()
    |> Enum.each(fn {head, body} ->
      PrismaticLogicProlog.assert_rule(kb, head, body)
    end)
  end

  # Phase 3: Complex logic
  def migrate_complex(kb) do
    # Handle complex cases
  end
end
```

---

## Limitations

### Current Limitations

1. **No arithmetic evaluation** - No `is/2` operator yet
2. **No cut operator** - No `!` for pruning search
3. **No negation as failure** - No `\+` operator
4. **No DCG support** - No grammar rules
5. **No assert/retract in rules** - No dynamic modification during queries
6. **No tabling** - No memoization built-in

### Workarounds

#### Arithmetic

```elixir
# Instead of: X is Y + 1
# Use Elixir:
result = compute_in_elixir(y_value) + 1
PrismaticLogicProlog.assert(kb, {:compound, :result, [{:var, "X"}, {:number, result}]})
```

#### Negation

```elixir
# Instead of: \+ parent(X, _)
# Use Elixir:
has_children = PrismaticLogicProlog.exists?(kb, {:compound, :parent, [x_value, {:var, "_"}]})
childless = not has_children
```

---

## Integration Strategies

### Strategy 1: Pure Prolog Core

Keep logic in Prolog, interface with Elixir:

```elixir
defmodule BusinessLogic do
  def initialize do
    {:ok, kb} = PrismaticLogicProlog.start_link()
    load_rules(kb)
    kb
  end

  def evaluate(kb, params) do
    goal = build_goal(params)
    PrismaticLogicProlog.find_all(kb, goal)
  end
end
```

### Strategy 2: Hybrid System

Mix Prolog and Elixir logic:

```elixir
defmodule HybridLogic do
  def process(data) do
    {:ok, kb} = PrismaticLogicProlog.start_link()

    # Use Prolog for logical inference
    facts = extract_facts(data)
    Enum.each(facts, &PrismaticLogicProlog.assert(kb, &1))

    # Use Elixir for computation
    solutions = PrismaticLogicProlog.find_all(kb, goal)
    Enum.map(solutions, &compute/1)
  end
end
```

### Strategy 3: Phoenix Integration

Use in Phoenix applications:

```elixir
defmodule MyAppWeb.ReasoningController do
  use MyAppWeb, :controller

  def query(conn, %{"goal" => goal_params}) do
    kb = Application.get_env(:my_app, :knowledge_base)

    goal = parse_goal(goal_params)
    solutions = PrismaticLogicProlog.find_all(kb, goal, limit: 100)

    json(conn, %{solutions: solutions})
  end
end
```

---

## See Also

- [API Reference](API_REFERENCE.md)
- [Tutorial 01: Getting Started](tutorials/01_getting_started.md)
- [Examples](../examples/)
- [CLAUDE.md](../CLAUDE.md)

---

**Last Updated**: 2025-11-17
**Version**: 1.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
