# Writing Effective Rules

**Tutorial 3 of 4** | **Difficulty**: Intermediate | **Time**: 20 minutes

---

## Introduction

Rules are the heart of logical reasoning in Prolog. This tutorial teaches you how to write effective, maintainable, and performant rules for complex reasoning tasks.

## What You'll Learn

- Rule syntax and structure
- Common rule patterns
- Recursive rules
- Rule composition
- Best practices and anti-patterns
- Testing and debugging rules

## Prerequisites

- Complete [Tutorial 01](01_getting_started.md) and [Tutorial 02](02_advanced_queries.md)
- Understanding of logical implication
- Familiarity with recursion

## Part 1: Rule Fundamentals

### Rule Structure

A rule has the form: `head :- body`

```elixir
# In Prolog: grandparent(X, Z) :- parent(X, Y), parent(Y, Z).

# In PrismaticLogicProlog:
head = {:compound, :grandparent, [{:var, "X"}, {:var, "Z"}]}

body = [
  {:compound, :parent, [{:var, "X"}, {:var, "Y"}]},
  {:compound, :parent, [{:var, "Y"}, {:var, "Z"}]}
]

PrismaticLogicProlog.assert_rule(kb, head, body)
```

**Interpretation**: "X is a grandparent of Z if X is a parent of Y AND Y is a parent of Z"

### Variable Scope

Variables are scoped to the rule:

```elixir
# Rule 1: Uses Y as intermediate
PrismaticLogicProlog.assert_rule(
  kb,
  {:compound, :grandparent, [{:var, "X"}, {:var, "Z"}]},
  [
    {:compound, :parent, [{:var, "X"}, {:var, "Y"}]},
    {:compound, :parent, [{:var, "Y"}, {:var, "Z"}]}
  ]
)

# Rule 2: Can also use Y (different scope)
PrismaticLogicProlog.assert_rule(
  kb,
  {:compound, :sibling, [{:var, "X"}, {:var, "Y"}]},
  [
    {:compound, :parent, [{:var, "P"}, {:var, "X"}]},
    {:compound, :parent, [{:var, "P"}, {:var, "Y"}]}
  ]
)
```

### Multiple Rules for Same Predicate

Define alternative ways to satisfy a goal:

```elixir
# ancestor has two definitions (base case + recursive)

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
```

The engine tries each rule in order during backtracking.

## Part 2: Common Rule Patterns

### Pattern 1: Transitive Relationships

**Problem**: Define transitive closure

```elixir
{:ok, kb} = PrismaticLogicProlog.start_link()

# Facts: road connections
roads = [
  {:compound, :road, [{:atom, :a}, {:atom, :b}]},
  {:compound, :road, [{:atom, :b}, {:atom, :c}]},
  {:compound, :road, [{:atom, :c}, {:atom, :d}]}
]

Enum.each(roads, &PrismaticLogicProlog.assert(kb, &1))

# Base: can_reach(X, Y) :- road(X, Y)
PrismaticLogicProlog.assert_rule(
  kb,
  {:compound, :can_reach, [{:var, "X"}, {:var, "Y"}]},
  [{:compound, :road, [{:var, "X"}, {:var, "Y"}]}]
)

# Recursive: can_reach(X, Z) :- road(X, Y), can_reach(Y, Z)
PrismaticLogicProlog.assert_rule(
  kb,
  {:compound, :can_reach, [{:var, "X"}, {:var, "Z"}]},
  [
    {:compound, :road, [{:var, "X"}, {:var, "Y"}]},
    {:compound, :can_reach, [{:var, "Y"}, {:var, "Z"}]}
  ]
)

# Query: Can we reach d from a?
reachable = PrismaticLogicProlog.exists?(
  kb,
  {:compound, :can_reach, [{:atom, :a}, {:atom, :d}]},
  max_depth: 100
)
# => true
```

### Pattern 2: Symmetric Relationships

**Problem**: Define bidirectional relationships

```elixir
# Facts: married couples (only need one direction)
PrismaticLogicProlog.assert(kb, {:compound, :married_to, [{:atom, :alice}, {:atom, :bob}]})

# Rule: symmetric relationship
PrismaticLogicProlog.assert_rule(
  kb,
  {:compound, :spouse, [{:var, "X"}, {:var, "Y"}]},
  [{:compound, :married_to, [{:var, "X"}, {:var, "Y"}]}]
)

PrismaticLogicProlog.assert_rule(
  kb,
  {:compound, :spouse, [{:var, "X"}, {:var, "Y"}]},
  [{:compound, :married_to, [{:var, "Y"}, {:var, "X"}]}]
)

# Now queries work in both directions
PrismaticLogicProlog.exists?(kb, {:compound, :spouse, [{:atom, :alice}, {:atom, :bob}]})
# => true
PrismaticLogicProlog.exists?(kb, {:compound, :spouse, [{:atom, :bob}, {:atom, :alice}]})
# => true
```

### Pattern 3: Conditional Rules

**Problem**: Rules with multiple conditions

```elixir
# uncle(X, Y) :- brother(X, Z), parent(Z, Y)
PrismaticLogicProlog.assert_rule(
  kb,
  {:compound, :uncle, [{:var, "X"}, {:var, "Y"}]},
  [
    {:compound, :brother, [{:var, "X"}, {:var, "Z"}]},
    {:compound, :parent, [{:var, "Z"}, {:var, "Y"}]}
  ]
)

# brother(X, Y) :- male(X), sibling(X, Y), X != Y
PrismaticLogicProlog.assert_rule(
  kb,
  {:compound, :brother, [{:var, "X"}, {:var, "Y"}]},
  [
    {:compound, :male, [{:var, "X"}]},
    {:compound, :sibling, [{:var, "X"}, {:var, "Y"}]}
  ]
)
```

### Pattern 4: List Processing

**Problem**: Process lists recursively

```elixir
# append([], L, L).
PrismaticLogicProlog.assert(
  kb,
  {:compound, :append, [[], {:var, "L"}, {:var, "L"}]}
)

# append([H|T], L, [H|R]) :- append(T, L, R).
PrismaticLogicProlog.assert_rule(
  kb,
  {:compound, :append, [
    [{:var, "H"} | {:var, "T"}],
    {:var, "L"},
    [{:var, "H"} | {:var, "R"}]
  ]},
  [{:compound, :append, [{:var, "T"}, {:var, "L"}, {:var, "R"}]}]
)

# Query: append([1, 2], [3, 4], ?X)
solutions = PrismaticLogicProlog.find_all(
  kb,
  {:compound, :append, [
    [{:number, 1}, {:number, 2}],
    [{:number, 3}, {:number, 4}],
    {:var, "X"}
  ]},
  max_depth: 100
)
```

### Pattern 5: Aggregation via Helper Rules

**Problem**: Count or sum related entities

```elixir
# has_exactly_two_children(P) :- findall implementation
# In pure Prolog, we'd use findall/3
# Here, we can leverage Elixir:

defmodule RuleHelper do
  def assert_child_count_rules(kb) do
    # Define child_count/2 as a computed predicate
    # This is a hybrid approach using Elixir for aggregation

    # Get all parents and their child counts
    all_parents = PrismaticLogicProlog.find_all(
      kb,
      {:compound, :parent, [{:var, "P"}, {:var, "_"}]}
    )

    child_counts = all_parents
    |> Enum.group_by(fn %{"P" => p} -> p end)
    |> Enum.map(fn {parent, children} ->
      {parent, length(children)}
    end)

    # Assert count facts
    Enum.each(child_counts, fn {parent, count} ->
      PrismaticLogicProlog.assert(
        kb,
        {:compound, :child_count, [parent, {:number, count}]}
      )
    end)
  end
end
```

## Part 3: Recursive Rules

### Safe Recursion

**Key Principles**:
1. Always have a base case
2. Ensure progress toward base case
3. Use depth limits
4. Avoid circular dependencies

```elixir
# GOOD: Safe list recursion
# Base case
PrismaticLogicProlog.assert(
  kb,
  {:compound, :length, [[], {:number, 0}]}
)

# Recursive case
PrismaticLogicProlog.assert_rule(
  kb,
  {:compound, :length, [[{:var, "_"} | {:var, "T"}], {:var, "N"}]},
  [
    {:compound, :length, [{:var, "T"}, {:var, "N1"}]},
    {:compound, :plus, [{:var, "N1"}, {:number, 1}, {:var, "N"}]}
  ]
)
```

### Tail Recursion Optimization

While Prolog doesn't have automatic tail-call optimization, you can structure rules for efficiency:

```elixir
# Accumulator pattern for tail recursion
# sum_list(List, Sum) :- sum_list_acc(List, 0, Sum).

PrismaticLogicProlog.assert_rule(
  kb,
  {:compound, :sum_list, [{:var, "L"}, {:var, "Sum"}]},
  [{:compound, :sum_list_acc, [{:var, "L"}, {:number, 0}, {:var, "Sum"}]}]
)

# Base case
PrismaticLogicProlog.assert(
  kb,
  {:compound, :sum_list_acc, [[], {:var, "Acc"}, {:var, "Acc"}]}
)

# Recursive case
PrismaticLogicProlog.assert_rule(
  kb,
  {:compound, :sum_list_acc, [
    [{:var, "H"} | {:var, "T"}],
    {:var, "Acc"},
    {:var, "Result"}
  ]},
  [
    {:compound, :plus, [{:var, "Acc"}, {:var, "H"}, {:var, "NewAcc"}]},
    {:compound, :sum_list_acc, [{:var, "T"}, {:var, "NewAcc"}, {:var, "Result"}]}
  ]
)
```

### Left vs Right Recursion

```elixir
# LEFT recursion (can be problematic)
# path(X, Y) :- path(X, Z), edge(Z, Y).
PrismaticLogicProlog.assert_rule(
  kb,
  {:compound, :path, [{:var, "X"}, {:var, "Y"}]},
  [
    {:compound, :path, [{:var, "X"}, {:var, "Z"}]},  # Recursive call first
    {:compound, :edge, [{:var, "Z"}, {:var, "Y"}]}
  ]
)

# RIGHT recursion (usually better)
# path(X, Y) :- edge(X, Z), path(Z, Y).
PrismaticLogicProlog.assert_rule(
  kb,
  {:compound, :path, [{:var, "X"}, {:var, "Y"}]},
  [
    {:compound, :edge, [{:var, "X"}, {:var, "Z"}]},  # Base goal first
    {:compound, :path, [{:var, "Z"}, {:var, "Y"}]}   # Recursive call last
  ]
)
```

**Best Practice**: Use right recursion when possible for better performance.

## Part 4: Advanced Patterns

### Pattern 1: Guard Conditions

Implement guards using helper predicates:

```elixir
# adult(Person) :- person(Person), age(Person, Age), Age >= 18

# First, assert age comparison facts (in a real system, use arithmetic)
PrismaticLogicProlog.assert(kb, {:compound, :gte, [{:number, 18}, {:number, 18}]})
PrismaticLogicProlog.assert(kb, {:compound, :gte, [{:number, 25}, {:number, 18}]})
# ... etc

PrismaticLogicProlog.assert_rule(
  kb,
  {:compound, :adult, [{:var, "Person"}]},
  [
    {:compound, :person, [{:var, "Person"}]},
    {:compound, :age, [{:var, "Person"}, {:var, "Age"}]},
    {:compound, :gte, [{:var, "Age"}, {:number, 18}]}
  ]
)
```

### Pattern 2: Mutual Recursion

Two or more predicates calling each other:

```elixir
# even(0).
PrismaticLogicProlog.assert(kb, {:compound, :even, [{:number, 0}]})

# odd(1).
PrismaticLogicProlog.assert(kb, {:compound, :odd, [{:number, 1}]})

# even(N) :- N > 0, N1 is N - 1, odd(N1).
PrismaticLogicProlog.assert_rule(
  kb,
  {:compound, :even, [{:var, "N"}]},
  [
    {:compound, :gt, [{:var, "N"}, {:number, 0}]},
    {:compound, :minus, [{:var, "N"}, {:number, 1}, {:var, "N1"}]},
    {:compound, :odd, [{:var, "N1"}]}
  ]
)

# odd(N) :- N > 0, N1 is N - 1, even(N1).
PrismaticLogicProlog.assert_rule(
  kb,
  {:compound, :odd, [{:var, "N"}]},
  [
    {:compound, :gt, [{:var, "N"}, {:number, 0}]},
    {:compound, :minus, [{:var, "N"}, {:number, 1}, {:var, "N1"}]},
    {:compound, :even, [{:var, "N1"}]}
  ]
)
```

### Pattern 3: Higher-Order Patterns

Implement map, filter, fold patterns:

```elixir
# map([], _, []).
PrismaticLogicProlog.assert(
  kb,
  {:compound, :map, [[], {:var, "_"}, []]}
)

# map([H|T], Pred, [H2|T2]) :- call(Pred, H, H2), map(T, Pred, T2).
# Note: call/2 would need to be implemented as a built-in
```

## Part 5: Testing Rules

### Unit Testing Individual Rules

```elixir
defmodule RulesTest do
  use ExUnit.Case

  setup do
    {:ok, kb} = PrismaticLogicProlog.start_link()

    # Assert base facts
    PrismaticLogicProlog.assert(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
    PrismaticLogicProlog.assert(kb, {:compound, :parent, [{:atom, :bob}, {:atom, :pat}]})

    # Assert rule under test
    PrismaticLogicProlog.assert_rule(
      kb,
      {:compound, :grandparent, [{:var, "X"}, {:var, "Z"}]},
      [
        {:compound, :parent, [{:var, "X"}, {:var, "Y"}]},
        {:compound, :parent, [{:var, "Y"}, {:var, "Z"}]}
      ]
    )

    {:ok, kb: kb}
  end

  test "grandparent rule finds correct relationships", %{kb: kb} do
    solutions = PrismaticLogicProlog.find_all(
      kb,
      {:compound, :grandparent, [{:atom, :tom}, {:var, "X"}]}
    )

    assert length(solutions) == 1
    assert hd(solutions)["X"] == {:atom, :pat}
  end

  test "grandparent rule returns no false positives", %{kb: kb} do
    exists = PrismaticLogicProlog.exists?(
      kb,
      {:compound, :grandparent, [{:atom, :bob}, {:atom, :tom}]}
    )

    assert exists == false
  end
end
```

### Property-Based Testing

```elixir
defmodule RulesPropertyTest do
  use ExUnit.Case
  use PropCheck

  property "append is associative" do
    forall {l1, l2, l3} <- {list(integer()), list(integer()), list(integer())} do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      # Assert append rules
      setup_append_rules(kb)

      # append(append(L1, L2), L3, R1)
      # append(L1, append(L2, L3), R2)
      # R1 should equal R2

      # Implementation here...
      true
    end
  end
end
```

## Best Practices

### DO:
1. ✅ Always include base cases
2. ✅ Use descriptive variable names
3. ✅ Order goals for efficiency
4. ✅ Document complex rules
5. ✅ Test rules independently
6. ✅ Use depth limits with recursion
7. ✅ Structure data for indexing

### DON'T:
1. ❌ Create circular rules without base cases
2. ❌ Use left recursion without care
3. ❌ Ignore performance implications
4. ❌ Mix concerns in single rules
5. ❌ Forget variable scoping
6. ❌ Skip testing edge cases

## Common Anti-Patterns

### Anti-Pattern 1: Unbounded Recursion
```elixir
# BAD: No base case
PrismaticLogicProlog.assert_rule(
  kb,
  {:compound, :loop, [{:var, "X"}]},
  [{:compound, :loop, [{:var, "X"}]}]
)
```

### Anti-Pattern 2: Inefficient Goal Order
```elixir
# BAD: Expensive goal first
body = [
  {:compound, :expensive_computation, [{:var, "X"}]},
  {:compound, :simple_filter, [{:var, "X"}]}
]

# GOOD: Filter first
body = [
  {:compound, :simple_filter, [{:var, "X"}]},
  {:compound, :expensive_computation, [{:var, "X"}]}
]
```

### Anti-Pattern 3: Overcomplex Rules
```elixir
# BAD: Too many goals in one rule
PrismaticLogicProlog.assert_rule(
  kb,
  {:compound, :complex_relationship, [{:var, "X"}, {:var, "Y"}]},
  [
    {:compound, :goal1, [{:var, "X"}]},
    {:compound, :goal2, [{:var, "X"}]},
    {:compound, :goal3, [{:var, "X"}, {:var, "Z"}]},
    {:compound, :goal4, [{:var, "Z"}]},
    {:compound, :goal5, [{:var, "Z"}, {:var, "Y"}]},
    # ... many more
  ]
)

# GOOD: Break into intermediate predicates
PrismaticLogicProlog.assert_rule(
  kb,
  {:compound, :complex_relationship, [{:var, "X"}, {:var, "Y"}]},
  [
    {:compound, :intermediate_step1, [{:var, "X"}, {:var, "Z"}]},
    {:compound, :intermediate_step2, [{:var, "Z"}, {:var, "Y"}]}
  ]
)
```

## Next Steps

- **[Tutorial 04: Performance Tuning](04_performance_tuning.md)** - Deep optimization techniques
- **[Examples](../../examples/)** - Complete working examples

## Practice Exercises

1. **Define `member/2`**: Check if element is in list
2. **Define `reverse/2`**: Reverse a list
3. **Define `nth/3`**: Get nth element of list
4. **Define `subset/2`**: Check if one list is subset of another
5. **Define shortest path**: Find shortest path in graph

---

**Previous**: [← Tutorial 02: Advanced Queries](02_advanced_queries.md)
**Next**: [Tutorial 04: Performance Tuning →](04_performance_tuning.md)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
