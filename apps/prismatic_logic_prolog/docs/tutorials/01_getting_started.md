# Getting Started with Prolog Reasoning

**Tutorial 1 of 4** | **Difficulty**: Beginner | **Time**: 10 minutes

---

## Introduction

Welcome to PrismaticLogicProlog, a pure Elixir implementation of a Prolog inference engine. This tutorial will guide you through the basics of logical reasoning with Prolog, from setting up your first knowledge base to executing queries.

## What You'll Learn

- Creating and managing a knowledge base
- Asserting facts and rules
- Executing basic queries
- Understanding term representation
- Working with variables and substitutions

## Prerequisites

- Elixir 1.19+ installed
- Basic understanding of pattern matching
- Familiarity with Elixir processes (GenServer)

## Part 1: Your First Knowledge Base

### Step 1: Start a Knowledge Base

A knowledge base is a GenServer process that stores facts and rules. Let's create one:

```elixir
# Start an anonymous knowledge base
{:ok, kb} = PrismaticLogicProlog.start_link()

# Or start a named knowledge base
{:ok, kb} = PrismaticLogicProlog.start_link(name: :family_kb)
```

The knowledge base process manages all your logical facts and rules using ETS for efficient storage.

### Step 2: Understanding Term Representation

Prolog terms in this engine use tagged tuples for type safety:

```elixir
# Atoms - simple identifiers
{:atom, :tom}
{:atom, :parent}

# Variables - for pattern matching
{:var, "X"}
{:var, "Person"}

# Numbers - integers and floats
{:number, 42}
{:number, 3.14}

# Compounds - structured terms with a functor and arguments
{:compound, :parent, [{:atom, :tom}, {:atom, :bob}]}
{:compound, :grandparent, [{:var, "X"}, {:var, "Z"}]}

# Lists - standard Elixir lists
[{:number, 1}, {:number, 2}, {:number, 3}]
```

### Step 3: Assert Your First Fact

Facts are ground terms (no variables) that represent true statements:

```elixir
# Tom is the parent of Bob
PrismaticLogicProlog.assert(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
# => :ok

# Tom is the parent of Ann
PrismaticLogicProlog.assert(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :ann}]})
# => :ok

# Bob is the parent of Pat
PrismaticLogicProlog.assert(kb, {:compound, :parent, [{:atom, :bob}, {:atom, :pat}]})
# => :ok
```

## Part 2: Querying the Knowledge Base

### Step 4: Simple Queries

Queries use variables to find matching facts:

```elixir
# Who are Tom's children?
goal = {:compound, :parent, [{:atom, :tom}, {:var, "X"}]}
solutions = PrismaticLogicProlog.query(kb, goal) |> Enum.to_list()

# Results:
# [
#   %{"X" => {:atom, :bob}},
#   %{"X" => {:atom, :ann}}
# ]
```

The query returns a **stream of substitutions**. Each substitution is a map binding variables to values.

### Step 5: Working with Results

```elixir
# Count solutions
count = PrismaticLogicProlog.count(kb, goal)
# => 2

# Check existence
exists = PrismaticLogicProlog.exists?(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
# => true

# Find first solution
{:ok, first} = PrismaticLogicProlog.find_first(kb, goal)
# => {:ok, %{"X" => {:atom, :bob}}}

# Find all solutions
all = PrismaticLogicProlog.find_all(kb, goal)
# => [%{"X" => {:atom, :bob}}, %{"X" => {:atom, :ann}}]
```

## Part 3: Defining Rules

### Step 6: Your First Rule

Rules define relationships derived from other relationships:

```elixir
# Define: grandparent(X, Z) :- parent(X, Y), parent(Y, Z)
head = {:compound, :grandparent, [{:var, "X"}, {:var, "Z"}]}

body = [
  {:compound, :parent, [{:var, "X"}, {:var, "Y"}]},
  {:compound, :parent, [{:var, "Y"}, {:var, "Z"}]}
]

PrismaticLogicProlog.assert_rule(kb, head, body)
# => :ok
```

This rule says: "X is a grandparent of Z if X is a parent of Y AND Y is a parent of Z."

### Step 7: Query with Rules

Now query for grandparents:

```elixir
goal = {:compound, :grandparent, [{:atom, :tom}, {:var, "X"}]}
solutions = PrismaticLogicProlog.find_all(kb, goal)

# Results:
# [%{"X" => {:atom, :pat}}]
```

The engine automatically:
1. Finds the grandparent rule
2. Tries to satisfy both body goals
3. Uses backtracking to explore all possibilities
4. Returns all valid substitutions

## Part 4: Complete Example

Let's build a complete family tree:

```elixir
# Start fresh
{:ok, kb} = PrismaticLogicProlog.start_link()

# Assert facts - family relationships
facts = [
  {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]},
  {:compound, :parent, [{:atom, :tom}, {:atom, :ann}]},
  {:compound, :parent, [{:atom, :bob}, {:atom, :pat}]},
  {:compound, :parent, [{:atom, :bob}, {:atom, :kim}]},
  {:compound, :parent, [{:atom, :ann}, {:atom, :joe}]},
  {:compound, :male, [{:atom, :tom}]},
  {:compound, :male, [{:atom, :bob}]},
  {:compound, :male, [{:atom, :pat}]},
  {:compound, :male, [{:atom, :joe}]},
  {:compound, :female, [{:atom, :ann}]},
  {:compound, :female, [{:atom, :kim}]}
]

Enum.each(facts, fn fact -> PrismaticLogicProlog.assert(kb, fact) end)

# Define rules
# grandparent(X, Z) :- parent(X, Y), parent(Y, Z)
PrismaticLogicProlog.assert_rule(
  kb,
  {:compound, :grandparent, [{:var, "X"}, {:var, "Z"}]},
  [
    {:compound, :parent, [{:var, "X"}, {:var, "Y"}]},
    {:compound, :parent, [{:var, "Y"}, {:var, "Z"}]}
  ]
)

# grandson(X, Y) :- grandparent(Y, X), male(X)
PrismaticLogicProlog.assert_rule(
  kb,
  {:compound, :grandson, [{:var, "X"}, {:var, "Y"}]},
  [
    {:compound, :grandparent, [{:var, "Y"}, {:var, "X"}]},
    {:compound, :male, [{:var, "X"}]}
  ]
)

# Run queries
IO.puts("Tom's grandchildren:")
PrismaticLogicProlog.find_all(kb, {:compound, :grandparent, [{:atom, :tom}, {:var, "X"}]})
|> Enum.each(fn %{"X" => child} -> IO.inspect(child) end)

IO.puts("\nTom's grandsons:")
PrismaticLogicProlog.find_all(kb, {:compound, :grandson, [{:var, "X"}, {:atom, :tom}]})
|> Enum.each(fn %{"X" => grandson} -> IO.inspect(grandson) end)
```

Output:
```
Tom's grandchildren:
{:atom, :pat}
{:atom, :kim}
{:atom, :joe}

Tom's grandsons:
{:atom, :pat}
{:atom, :joe}
```

## Part 5: Knowledge Base Management

### Retracting Facts

Remove facts when relationships change:

```elixir
# Remove a fact
PrismaticLogicProlog.retract(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
# => :ok

# Verify removal
exists = PrismaticLogicProlog.exists?(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
# => false
```

### Clearing the Knowledge Base

Start fresh with an empty knowledge base:

```elixir
PrismaticLogicProlog.clear(kb)
# => :ok
```

### Statistics

Monitor your knowledge base:

```elixir
stats = PrismaticLogicProlog.stats(kb)
# => %{
#   clause_count: 15,
#   table_size: 1024,
#   memory_bytes: 8192
# }
```

## Key Concepts Review

1. **Knowledge Base**: A GenServer process managing facts and rules
2. **Facts**: Ground terms representing true statements
3. **Rules**: Logical implications (head :- body)
4. **Queries**: Goals with variables to find solutions
5. **Substitutions**: Variable bindings that satisfy queries
6. **Backtracking**: Exploring all possible solutions via streams

## Common Patterns

### Pattern 1: Checking Relationships
```elixir
# Does a relationship exist?
PrismaticLogicProlog.exists?(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
```

### Pattern 2: Finding All Related Entities
```elixir
# Who are all of Tom's children?
PrismaticLogicProlog.find_all(kb, {:compound, :parent, [{:atom, :tom}, {:var, "Child"}]})
```

### Pattern 3: Counting Relationships
```elixir
# How many children does Tom have?
PrismaticLogicProlog.count(kb, {:compound, :parent, [{:atom, :tom}, {:var, "Child"}]})
```

### Pattern 4: Multi-Goal Queries
```elixir
# Find Tom's male children
PrismaticLogicProlog.query_all(kb, [
  {:compound, :parent, [{:atom, :tom}, {:var, "X"}]},
  {:compound, :male, [{:var, "X"}]}
])
```

## Next Steps

Congratulations! You've learned the basics of Prolog reasoning. Continue with:

- **[Tutorial 02: Advanced Queries](02_advanced_queries.md)** - Complex queries and optimization
- **[Tutorial 03: Writing Rules](03_writing_rules.md)** - Advanced rule patterns
- **[Tutorial 04: Performance Tuning](04_performance_tuning.md)** - Optimization strategies

## Practice Exercises

Try building these knowledge bases:

1. **Book Library**: Books, authors, genres, loans
2. **Course Prerequisites**: Courses and their dependencies
3. **Organization Chart**: Employees, managers, departments
4. **Recipe System**: Ingredients, recipes, dietary restrictions

## Troubleshooting

**Problem**: Query returns no results
- Verify facts are asserted correctly
- Check term structure matches exactly
- Ensure variables use different names when intended

**Problem**: Query runs forever
- Check for infinite recursion in rules
- Use `:max_depth` option to limit recursion
- Add `:timeout` option to prevent hanging

**Problem**: Unexpected results
- Verify rule body goals are in correct order
- Check variable scoping in rules
- Use `IO.inspect/2` to debug substitutions

---

**Next**: [Tutorial 02: Advanced Queries →](02_advanced_queries.md)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
