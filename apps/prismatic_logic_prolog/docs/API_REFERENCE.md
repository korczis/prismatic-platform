# Prolog Engine API Reference

**Version**: 1.0.0
**Last Updated**: 2025-11-17

---

## Table of Contents

1. [Overview](#overview)
2. [PrismaticLogicProlog Module](#prismaticlogicprolog-module)
3. [Term Module](#term-module)
4. [Unification Module](#unification-module)
5. [KnowledgeBase Module](#knowledgebase-module)
6. [QueryEngine Module](#queryengine-module)
7. [Resolution Module](#resolution-module)
8. [Type Reference](#type-reference)
9. [Telemetry Events](#telemetry-events)

---

## Overview

The PrismaticLogicProlog API provides a complete Prolog inference engine in pure Elixir. All modules follow functional programming principles with immutable data structures and explicit state management via GenServer processes.

### Quick Example

```elixir
# Start a knowledge base
{:ok, kb} = PrismaticLogicProlog.start_link()

# Assert a fact
PrismaticLogicProlog.assert(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})

# Query
solutions = PrismaticLogicProlog.query(kb, {:compound, :parent, [{:atom, :tom}, {:var, "X"}]})
|> Enum.to_list()
```

---

## PrismaticLogicProlog Module

Main public API for the Prolog engine.

### Functions

#### start_link/1

```elixir
@spec start_link(keyword()) :: {:ok, knowledge_base()} | {:error, term()}
```

Starts a new knowledge base process.

**Parameters**:
- `opts` - Keyword list of options
  - `:name` - Optional name for the KB process (atom)

**Returns**:
- `{:ok, pid()}` - Knowledge base PID
- `{:error, reason}` - Error details

**Examples**:

```elixir
# Anonymous KB
{:ok, kb} = PrismaticLogicProlog.start_link()

# Named KB
{:ok, kb} = PrismaticLogicProlog.start_link(name: :my_kb)
```

---

#### assert/2

```elixir
@spec assert(knowledge_base(), term()) :: :ok
```

Asserts a fact into the knowledge base.

**Parameters**:
- `kb` - Knowledge base PID
- `fact` - Ground term (no variables)

**Returns**: `:ok`

**Examples**:

```elixir
PrismaticLogicProlog.assert(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
```

**See Also**: `assert_rule/3`, `retract/2`

---

#### assert_rule/3

```elixir
@spec assert_rule(knowledge_base(), term(), [term()]) :: :ok
```

Asserts a rule into the knowledge base.

**Parameters**:
- `kb` - Knowledge base PID
- `head` - Rule head term
- `body` - List of goal terms

**Returns**: `:ok`

**Examples**:

```elixir
head = {:compound, :grandparent, [{:var, "X"}, {:var, "Z"}]}
body = [
  {:compound, :parent, [{:var, "X"}, {:var, "Y"}]},
  {:compound, :parent, [{:var, "Y"}, {:var, "Z"}]}
]
PrismaticLogicProlog.assert_rule(kb, head, body)
```

**See Also**: `assert/2`

---

#### retract/2

```elixir
@spec retract(knowledge_base(), term()) :: :ok
```

Retracts a clause from the knowledge base.

**Parameters**:
- `kb` - Knowledge base PID
- `term` - Term to retract

**Returns**: `:ok`

**Examples**:

```elixir
fact = {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]}
PrismaticLogicProlog.retract(kb, fact)
```

---

#### clear/1

```elixir
@spec clear(knowledge_base()) :: :ok
```

Clears all clauses from the knowledge base.

**Parameters**:
- `kb` - Knowledge base PID

**Returns**: `:ok`

**Examples**:

```elixir
PrismaticLogicProlog.clear(kb)
```

---

#### query/3

```elixir
@spec query(knowledge_base(), term(), query_opts()) :: Stream.t()
```

Queries the knowledge base with a goal, returning a stream of substitutions.

**Parameters**:
- `kb` - Knowledge base PID
- `goal` - Query goal term
- `opts` - Query options (optional)
  - `:limit` - Maximum number of solutions (default: `:infinity`)
  - `:timeout` - Query timeout in ms (default: `5_000`)
  - `:max_depth` - Maximum recursion depth (default: `1_000`)

**Returns**: `Stream.t()` - Stream of substitution maps

**Examples**:

```elixir
# Simple query
stream = PrismaticLogicProlog.query(kb, {:compound, :parent, [{:atom, :tom}, {:var, "X"}]})

# With options
stream = PrismaticLogicProlog.query(
  kb,
  {:compound, :ancestor, [{:atom, :tom}, {:var, "X"}]},
  limit: 100,
  timeout: 10_000,
  max_depth: 50
)

# Consume stream
solutions = Enum.to_list(stream)
```

**See Also**: `find_all/3`, `find_first/3`, `query_all/3`

---

#### query_all/3

```elixir
@spec query_all(knowledge_base(), [term()], query_opts()) :: Stream.t()
```

Queries the knowledge base with multiple goals (conjunction).

**Parameters**:
- `kb` - Knowledge base PID
- `goals` - List of goal terms (all must be satisfied)
- `opts` - Query options (optional)

**Returns**: `Stream.t()` - Stream of substitution maps

**Examples**:

```elixir
goals = [
  {:compound, :parent, [{:atom, :tom}, {:var, "X"}]},
  {:compound, :male, [{:var, "X"}]}
]

stream = PrismaticLogicProlog.query_all(kb, goals)
solutions = Enum.to_list(stream)
```

---

#### count/3

```elixir
@spec count(knowledge_base(), term(), query_opts()) :: non_neg_integer()
```

Counts the number of solutions for a goal.

**Parameters**:
- `kb` - Knowledge base PID
- `goal` - Query goal term
- `opts` - Query options (optional)

**Returns**: Non-negative integer count

**Examples**:

```elixir
count = PrismaticLogicProlog.count(kb, {:compound, :parent, [{:atom, :tom}, {:var, "X"}]})
# => 2
```

**Performance Note**: More efficient than `find_all/3 |> length()`

---

#### exists?/3

```elixir
@spec exists?(knowledge_base(), term(), query_opts()) :: boolean()
```

Checks if a goal has at least one solution.

**Parameters**:
- `kb` - Knowledge base PID
- `goal` - Query goal term
- `opts` - Query options (optional)

**Returns**: `true` if at least one solution exists, `false` otherwise

**Examples**:

```elixir
exists = PrismaticLogicProlog.exists?(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
# => true
```

**Performance Note**: Stops after finding first solution

---

#### find_first/3

```elixir
@spec find_first(knowledge_base(), term(), query_opts()) :: {:ok, substitution()} | :error
```

Finds the first solution for a goal.

**Parameters**:
- `kb` - Knowledge base PID
- `goal` - Query goal term
- `opts` - Query options (optional)

**Returns**:
- `{:ok, substitution}` - First solution found
- `:error` - No solution found

**Examples**:

```elixir
{:ok, solution} = PrismaticLogicProlog.find_first(kb, {:compound, :parent, [{:atom, :tom}, {:var, "X"}]})
# => {:ok, %{"X" => {:atom, :bob}}}

:error = PrismaticLogicProlog.find_first(kb, {:compound, :parent, [{:atom, :unknown}, {:var, "X"}]})
```

---

#### find_all/3

```elixir
@spec find_all(knowledge_base(), term(), query_opts()) :: [substitution()]
```

Finds all solutions for a goal.

**Parameters**:
- `kb` - Knowledge base PID
- `goal` - Query goal term
- `opts` - Query options (optional)

**Returns**: List of substitution maps

**Examples**:

```elixir
solutions = PrismaticLogicProlog.find_all(kb, {:compound, :parent, [{:atom, :tom}, {:var, "X"}]})
# => [%{"X" => {:atom, :bob}}, %{"X" => {:atom, :ann}}]
```

**Performance Note**: Materializes all solutions in memory. Use `query/3` for streaming.

---

#### stats/1

```elixir
@spec stats(knowledge_base()) :: map()
```

Returns statistics about the knowledge base.

**Parameters**:
- `kb` - Knowledge base PID

**Returns**: Map with statistics
- `:clause_count` - Number of clauses (facts + rules)
- `:table_size` - ETS table size in bytes
- `:memory_bytes` - Total memory usage

**Examples**:

```elixir
stats = PrismaticLogicProlog.stats(kb)
# => %{
#   clause_count: 42,
#   table_size: 8192,
#   memory_bytes: 8192
# }
```

---

## Term Module

Term representation and manipulation.

**Module**: `PrismaticLogicProlog.Term`

### Types

```elixir
@type atom_term :: {:atom, atom()}
@type variable :: {:var, String.t()}
@type number_term :: {:number, number()}
@type compound :: {:compound, atom(), [t()]}
@type list_term :: [t()]
@type t :: atom_term() | variable() | number_term() | compound() | list_term() | atom() | number()
```

### Functions

#### atom/1

```elixir
@spec atom(atom()) :: atom_term()
```

Creates an atom term.

**Examples**:

```elixir
Term.atom(:tom)
# => {:atom, :tom}
```

---

#### variable/1

```elixir
@spec variable(String.t()) :: variable()
```

Creates a variable term.

**Examples**:

```elixir
Term.variable("X")
# => {:var, "X"}
```

---

#### number/1

```elixir
@spec number(number()) :: number_term()
```

Creates a number term.

**Examples**:

```elixir
Term.number(42)
# => {:number, 42}
```

---

#### compound/2

```elixir
@spec compound(atom(), [t()]) :: compound()
```

Creates a compound term.

**Examples**:

```elixir
Term.compound(:parent, [:tom, :bob])
# => {:compound, :parent, [:tom, :bob]}
```

---

#### is_variable?/1

```elixir
@spec is_variable?(t()) :: boolean()
```

Checks if a term is a variable.

**Examples**:

```elixir
Term.is_variable?({:var, "X"})
# => true

Term.is_variable?({:atom, :tom})
# => false
```

---

#### is_ground?/1

```elixir
@spec is_ground?(t()) :: boolean()
```

Checks if a term is ground (contains no variables).

**Examples**:

```elixir
Term.is_ground?({:atom, :tom})
# => true

Term.is_ground?({:compound, :parent, [{:var, "X"}, :bob]})
# => false
```

---

#### variables/1

```elixir
@spec variables(t()) :: [String.t()]
```

Extracts all variable names from a term.

**Examples**:

```elixir
Term.variables({:compound, :parent, [{:var, "X"}, {:var, "Y"}]})
# => ["X", "Y"]
```

---

## Unification Module

Unification algorithm with occurs check.

**Module**: `PrismaticLogicProlog.Unification`

### Types

```elixir
@type substitution :: %{String.t() => Term.t()}
@type unify_result :: {:ok, substitution()} | {:error, :no_unification | :occurs_check}
```

### Functions

#### unify/2

```elixir
@spec unify(Term.t(), Term.t()) :: unify_result()
```

Unifies two terms using Robinson's algorithm.

**Parameters**:
- `term1` - First term
- `term2` - Second term

**Returns**:
- `{:ok, substitution}` - Unification succeeded
- `{:error, :no_unification}` - Terms cannot unify
- `{:error, :occurs_check}` - Occurs check failed

**Examples**:

```elixir
# Variable with atom
Unification.unify({:var, "X"}, {:atom, :tom})
# => {:ok, %{"X" => {:atom, :tom}}}

# Compound terms
Unification.unify(
  {:compound, :parent, [{:var, "X"}, {:var, "Y"}]},
  {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]}
)
# => {:ok, %{"X" => {:atom, :tom}, "Y" => {:atom, :bob}}}

# Failed unification
Unification.unify({:atom, :tom}, {:atom, :bob})
# => {:error, :no_unification}

# Occurs check
Unification.unify({:var, "X"}, {:compound, :f, [{:var, "X"}]})
# => {:error, :occurs_check}
```

---

#### apply_substitution/2

```elixir
@spec apply_substitution(substitution(), Term.t()) :: Term.t()
```

Applies a substitution to a term.

**Examples**:

```elixir
sub = %{"X" => {:atom, :tom}}
Unification.apply_substitution(sub, {:var, "X"})
# => {:atom, :tom}
```

---

#### compose_substitutions/2

```elixir
@spec compose_substitutions(substitution(), substitution()) :: substitution()
```

Composes two substitutions.

**Examples**:

```elixir
sub1 = %{"X" => {:var, "Y"}}
sub2 = %{"Y" => {:atom, :tom}}
Unification.compose_substitutions(sub1, sub2)
# => %{"X" => {:atom, :tom}, "Y" => {:atom, :tom}}
```

---

## Type Reference

### Core Types

```elixir
@type knowledge_base :: pid()
@type term :: Term.t()
@type substitution :: %{String.t() => term()}
@type query_opts :: keyword()
```

### Query Options

```elixir
@type query_opts :: [
  limit: non_neg_integer() | :infinity,
  timeout: non_neg_integer(),
  max_depth: non_neg_integer()
]
```

**Defaults**:
- `limit: :infinity`
- `timeout: 5_000` (5 seconds)
- `max_depth: 1_000`

---

## Telemetry Events

The engine emits telemetry events for monitoring and observability.

### Event: `[:prismatic_logic_prolog, :query, :start]`

Emitted when a query starts.

**Measurements**: `%{system_time: integer()}`
**Metadata**: `%{kb: pid(), goal: term(), opts: keyword()}`

### Event: `[:prismatic_logic_prolog, :query, :stop]`

Emitted when a query completes.

**Measurements**: `%{duration: integer()}` (nanoseconds)
**Metadata**: `%{kb: pid(), goal: term(), solution_count: integer()}`

### Event: `[:prismatic_logic_prolog, :query, :exception]`

Emitted when a query fails with an exception.

**Measurements**: `%{duration: integer()}`
**Metadata**: `%{kb: pid(), goal: term(), reason: term()}`

### Example: Attaching Handlers

```elixir
:telemetry.attach(
  "my-query-logger",
  [:prismatic_logic_prolog, :query, :stop],
  fn _event, measurements, metadata, _config ->
    duration_ms = measurements.duration / 1_000_000
    IO.puts("Query completed in #{Float.round(duration_ms, 2)}ms")
  end,
  nil
)
```

---

## Error Handling

All API functions follow Elixir conventions:

- **Success**: Return values or `{:ok, result}`
- **Failure**: Return `{:error, reason}` or raise exceptions for programmer errors

Common error reasons:

- `:no_unification` - Terms cannot be unified
- `:occurs_check` - Variable occurs in term (would create infinite structure)
- `:timeout` - Query exceeded timeout limit
- `:max_depth_exceeded` - Recursion depth limit reached

---

## See Also

- [Tutorial 01: Getting Started](tutorials/01_getting_started.md)
- [Tutorial 02: Advanced Queries](tutorials/02_advanced_queries.md)
- [Tutorial 03: Writing Rules](tutorials/03_writing_rules.md)
- [Tutorial 04: Performance Tuning](tutorials/04_performance_tuning.md)
- [CLAUDE.md](../CLAUDE.md) - Development guide

---

**Last Updated**: 2025-11-17
**Version**: 1.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
