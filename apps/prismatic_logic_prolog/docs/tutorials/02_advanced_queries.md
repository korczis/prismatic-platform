# Advanced Queries and Backtracking

**Tutorial 2 of 4** | **Difficulty**: Intermediate | **Time**: 15 minutes

---

## Introduction

In this tutorial, we'll explore advanced query techniques, understand backtracking in depth, optimize query performance, and work with complex query patterns.

## What You'll Learn

- Stream-based backtracking
- Query options and limits
- Multi-goal conjunctions
- Query optimization strategies
- Recursive queries
- Performance profiling

## Prerequisites

- Complete [Tutorial 01: Getting Started](01_getting_started.md)
- Understanding of Elixir streams
- Basic Prolog knowledge

## Part 1: Understanding Backtracking

### The Backtracking Model

Prolog uses **backtracking** to explore all possible solutions. Our implementation uses Elixir's `Stream` for lazy evaluation:

```elixir
{:ok, kb} = PrismaticLogicProlog.start_link()

# Assert multiple facts
facts = [
  {:compound, :color, [{:atom, :ball1}, {:atom, :red}]},
  {:compound, :color, [{:atom, :ball2}, {:atom, :blue}]},
  {:compound, :color, [{:atom, :ball3}, {:atom, :red}]},
  {:compound, :size, [{:atom, :ball1}, {:atom, :small}]},
  {:compound, :size, [{:atom, :ball2}, {:atom, :large}]},
  {:compound, :size, [{:atom, :ball3}, {:atom, :small}]}
]

Enum.each(facts, &PrismaticLogicProlog.assert(kb, &1))

# Query generates solutions lazily
stream = PrismaticLogicProlog.query(
  kb,
  {:compound, :color, [{:var, "Ball"}, {:atom, :red}]}
)

# Solutions are computed only when consumed
IO.puts("Taking first solution...")
first = Enum.at(stream, 0)
# => %{"Ball" => {:atom, :ball1}}

IO.puts("Taking all solutions...")
all = Enum.to_list(stream)
# => [%{"Ball" => {:atom, :ball1}}, %{"Ball" => {:atom, :ball3}}]
```

### Backtracking with Multiple Goals

When you have multiple goals (conjunction), the engine backtracks through all combinations:

```elixir
# Find small red balls
goals = [
  {:compound, :color, [{:var, "Ball"}, {:atom, :red}]},
  {:compound, :size, [{:var, "Ball"}, {:atom, :small}]}
]

solutions = PrismaticLogicProlog.query_all(kb, goals) |> Enum.to_list()
# => [%{"Ball" => {:atom, :ball1}}, %{"Ball" => {:atom, :ball3}}]
```

**How it works**:
1. Try first goal: `color(Ball, red)` → finds `ball1`, `ball3`
2. For each solution, try second goal: `size(Ball, small)`
3. Only `ball1` and `ball3` satisfy both constraints
4. Return all valid combinations

## Part 2: Query Options

### Limiting Solutions

Control how many solutions to generate:

```elixir
# Limit to first 5 solutions
stream = PrismaticLogicProlog.query(
  kb,
  {:compound, :color, [{:var, "Ball"}, {:var, "Color"}]},
  limit: 5
)

solutions = Enum.to_list(stream)
# Returns at most 5 solutions
```

### Timeout Protection

Prevent infinite loops with timeouts:

```elixir
# Timeout after 5 seconds
stream = PrismaticLogicProlog.query(
  kb,
  {:compound, :infinite_rule, [{:var, "X"}]},
  timeout: 5_000
)

# Query will raise TimeoutError if it exceeds 5 seconds
```

### Depth Limiting

Control recursion depth:

```elixir
# Maximum depth of 100 recursive calls
stream = PrismaticLogicProlog.query(
  kb,
  {:compound, :ancestor, [{:atom, :root}, {:var, "X"}]},
  max_depth: 100
)
```

### Combined Options

```elixir
stream = PrismaticLogicProlog.query(
  kb,
  goal,
  limit: 100,
  timeout: 10_000,
  max_depth: 50
)
```

## Part 3: Recursive Queries

### Example: Ancestor Relationship

Recursive rules require careful handling:

```elixir
{:ok, kb} = PrismaticLogicProlog.start_link()

# Base facts
facts = [
  {:compound, :parent, [{:atom, :a}, {:atom, :b}]},
  {:compound, :parent, [{:atom, :b}, {:atom, :c}]},
  {:compound, :parent, [{:atom, :c}, {:atom, :d}]},
  {:compound, :parent, [{:atom, :d}, {:atom, :e}]}
]

Enum.each(facts, &PrismaticLogicProlog.assert(kb, &1))

# Base case: ancestor(X, Y) :- parent(X, Y)
PrismaticLogicProlog.assert_rule(
  kb,
  {:compound, :ancestor, [{:var, "X"}, {:var, "Y"}]},
  [{:compound, :parent, [{:var, "X"}, {:var, "Y"}]}]
)

# Recursive case: ancestor(X, Z) :- parent(X, Y), ancestor(Y, Z)
PrismaticLogicProlog.assert_rule(
  kb,
  {:compound, :ancestor, [{:var, "X"}, {:var, "Z"}]},
  [
    {:compound, :parent, [{:var, "X"}, {:var, "Y"}]},
    {:compound, :ancestor, [{:var, "Y"}, {:var, "Z"}]}
  ]
)

# Find all descendants of 'a'
descendants = PrismaticLogicProlog.find_all(
  kb,
  {:compound, :ancestor, [{:atom, :a}, {:var, "X"}]},
  max_depth: 100
)

# => [
#   %{"X" => {:atom, :b}},  # Direct child
#   %{"X" => {:atom, :c}},  # Grandchild
#   %{"X" => {:atom, :d}},  # Great-grandchild
#   %{"X" => {:atom, :e}}   # Great-great-grandchild
# ]
```

### Avoiding Infinite Recursion

**Problem**: Circular rules can cause infinite loops

```elixir
# DANGER: This can loop infinitely
# connected(X, Y) :- connected(Y, X)
PrismaticLogicProlog.assert_rule(
  kb,
  {:compound, :connected, [{:var, "X"}, {:var, "Y"}]},
  [{:compound, :connected, [{:var, "Y"}, {:var, "X"}]}]
)

# Query would loop forever without depth limit
```

**Solution**: Use depth limits and base cases

```elixir
# Safe version with base case
PrismaticLogicProlog.assert(kb, {:compound, :connected, [{:atom, :a}, {:atom, :b}]})

PrismaticLogicProlog.assert_rule(
  kb,
  {:compound, :connected, [{:var, "X"}, {:var, "Y"}]},
  [{:compound, :connected, [{:var, "Y"}, {:var, "X"}]}]
)

# Always use max_depth with potentially recursive queries
stream = PrismaticLogicProlog.query(
  kb,
  {:compound, :connected, [{:var, "X"}, {:var, "Y"}]},
  max_depth: 10
)
```

## Part 4: Query Optimization

### Strategy 1: Goal Ordering

**Order matters!** Place more restrictive goals first:

```elixir
# BAD: Generates many candidates, then filters
goals_bad = [
  {:compound, :person, [{:var, "X"}]},              # 10,000 people
  {:compound, :age, [{:var, "X"}, {:var, "Age"}]},  # All ages
  {:compound, :greater_than, [{:var, "Age"}, {:number, 65}]}  # Filter
]

# GOOD: Filter early
goals_good = [
  {:compound, :age, [{:var, "X"}, {:var, "Age"}]},  # All ages
  {:compound, :greater_than, [{:var, "Age"}, {:number, 65}]},  # Filter early
  {:compound, :person, [{:var, "X"}]}               # Only check seniors
]
```

### Strategy 2: Use First-Argument Indexing

The engine indexes clauses by their first argument:

```elixir
# FAST: Uses first-argument index
PrismaticLogicProlog.query(kb, {:compound, :parent, [{:atom, :tom}, {:var, "X"}]})

# SLOWER: Cannot use first-argument index (variable in first position)
PrismaticLogicProlog.query(kb, {:compound, :parent, [{:var, "X"}, {:atom, :bob}]})
```

**Best Practice**: Structure predicates with the most selective argument first.

### Strategy 3: Limit Solution Generation

Only compute what you need:

```elixir
# If you only need one solution
{:ok, solution} = PrismaticLogicProlog.find_first(kb, goal)

# If you need to check existence
exists = PrismaticLogicProlog.exists?(kb, goal)

# If you need count only
count = PrismaticLogicProlog.count(kb, goal)

# Don't do this if you only need count:
# BAD: count = PrismaticLogicProlog.find_all(kb, goal) |> length()
```

### Strategy 4: Stream Processing

Process solutions incrementally:

```elixir
# BAD: Loads all solutions into memory
all_solutions = PrismaticLogicProlog.query(kb, goal) |> Enum.to_list()
Enum.each(all_solutions, &process/1)

# GOOD: Process as stream
PrismaticLogicProlog.query(kb, goal)
|> Stream.take(1000)  # Limit if needed
|> Stream.each(&process/1)
|> Stream.run()
```

## Part 5: Complex Query Patterns

### Pattern 1: Negation via Failure

Check that something doesn't exist:

```elixir
# Find childless people
defmodule QueryHelper do
  def childless?(kb, person) do
    not PrismaticLogicProlog.exists?(
      kb,
      {:compound, :parent, [person, {:var, "X"}]}
    )
  end
end

# Get all people
people = PrismaticLogicProlog.find_all(kb, {:compound, :person, [{:var, "P"}]})

# Filter to childless
childless = Enum.filter(people, fn %{"P" => person} ->
  QueryHelper.childless?(kb, person)
end)
```

### Pattern 2: Aggregation

Count, sum, or aggregate results:

```elixir
# Count children per parent
defmodule Aggregation do
  def count_children(kb) do
    # Get all parent relationships
    PrismaticLogicProlog.find_all(kb, {:compound, :parent, [{:var, "Parent"}, {:var, "Child"}]})
    # Group by parent
    |> Enum.group_by(fn %{"Parent" => p} -> p end)
    # Count children
    |> Enum.map(fn {parent, children} -> {parent, length(children)} end)
    |> Map.new()
  end
end

child_counts = Aggregation.count_children(kb)
# => %{
#   {:atom, :tom} => 2,
#   {:atom, :bob} => 2
# }
```

### Pattern 3: Transitive Closure

Find all reachable nodes:

```elixir
defmodule TransitiveClosure do
  def reachable(kb, start) do
    goal = {:compound, :path, [start, {:var, "End"}]}

    PrismaticLogicProlog.find_all(kb, goal, max_depth: 100)
    |> Enum.map(fn %{"End" => endpoint} -> endpoint end)
    |> Enum.uniq()
  end
end

# Assuming path/2 is defined recursively
reachable_from_a = TransitiveClosure.reachable(kb, {:atom, :a})
```

### Pattern 4: Join Queries

Combine multiple relationships:

```elixir
# Find people who are both employees and managers
goals = [
  {:compound, :employee, [{:var, "Person"}, {:var, "Dept"}]},
  {:compound, :manager, [{:var, "Person"}, {:var, "Team"}]}
]

employee_managers = PrismaticLogicProlog.query_all(kb, goals)
|> Enum.to_list()
```

## Part 6: Performance Profiling

### Measure Query Time

```elixir
{time_microseconds, solutions} = :timer.tc(fn ->
  PrismaticLogicProlog.find_all(kb, goal)
end)

IO.puts("Query took #{time_microseconds / 1000}ms")
IO.puts("Found #{length(solutions)} solutions")
```

### Profile with Telemetry

The engine emits telemetry events for monitoring:

```elixir
:telemetry.attach(
  "prolog-query-profiler",
  [:prismatic_logic_prolog, :query, :stop],
  fn _event, measurements, _metadata, _config ->
    IO.puts("Query duration: #{measurements.duration / 1_000_000}ms")
  end,
  nil
)
```

### Benchmarking Queries

```elixir
# In test/bench/query_benchmark.exs
defmodule QueryBenchmark do
  def run(kb) do
    Benchee.run(%{
      "simple_query" => fn ->
        PrismaticLogicProlog.find_all(kb, {:compound, :parent, [{:atom, :tom}, {:var, "X"}]})
      end,
      "complex_query" => fn ->
        PrismaticLogicProlog.query_all(kb, [
          {:compound, :parent, [{:var, "GP"}, {:var, "P"}]},
          {:compound, :parent, [{:var, "P"}, {:var, "C"}]}
        ]) |> Enum.to_list()
      end
    })
  end
end
```

## Best Practices Summary

1. **Use streaming** - Don't materialize all solutions unless needed
2. **Order goals** - Most restrictive first
3. **Limit depth** - Always use `max_depth` with recursive queries
4. **Set timeouts** - Prevent runaway queries
5. **Index effectively** - Put selective arguments first
6. **Measure performance** - Profile before optimizing

## Common Anti-Patterns

### Anti-Pattern 1: Materializing Large Result Sets
```elixir
# BAD
all = PrismaticLogicProlog.find_all(kb, very_general_goal)

# GOOD
stream = PrismaticLogicProlog.query(kb, very_general_goal, limit: 1000)
```

### Anti-Pattern 2: Unbounded Recursion
```elixir
# BAD
PrismaticLogicProlog.query(kb, recursive_goal)

# GOOD
PrismaticLogicProlog.query(kb, recursive_goal, max_depth: 100, timeout: 5000)
```

### Anti-Pattern 3: Inefficient Goal Order
```elixir
# BAD: Generates all combinations first
[broad_goal, narrow_goal]

# GOOD: Filters early
[narrow_goal, broad_goal]
```

## Next Steps

Continue with:
- **[Tutorial 03: Writing Rules](03_writing_rules.md)** - Advanced rule patterns
- **[Tutorial 04: Performance Tuning](04_performance_tuning.md)** - Deep optimization

## Practice Exercises

1. **Graph Reachability**: Build a graph and find all reachable nodes
2. **Shortest Path**: Implement breadth-first search in Prolog
3. **Constraint Satisfaction**: Solve N-Queens with backtracking
4. **Query Optimization**: Compare different goal orderings

---

**Previous**: [← Tutorial 01: Getting Started](01_getting_started.md)
**Next**: [Tutorial 03: Writing Rules →](03_writing_rules.md)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
